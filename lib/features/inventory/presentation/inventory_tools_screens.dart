import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../database/app_database.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../products/domain/product.dart';
import '../domain/inventory_service.dart';
import 'stock_screen.dart';

class StockCountScreen extends ConsumerStatefulWidget {
  const StockCountScreen({super.key});

  @override
  ConsumerState<StockCountScreen> createState() => _StockCountScreenState();
}

class _StockCountScreenState extends ConsumerState<StockCountScreen> {
  final _counted = <String, Decimal>{};
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(trackedProductsProvider);
    final registry = ref.watch(unitRegistryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Stock count')),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const Center(child: const Text('Could not load stock.')),
          data: (products) {
            if (products.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: const Text('No product has stock tracking on.'),
                ),
              );
            }

            final differences = <String, Decimal>{};
            for (final p in products) {
              final counted = _counted[p.id];
              if (counted == null) continue;
              differences[p.id] =
                  counted - (p.currentBaseStock ?? Decimal.zero);
            }

            return Column(
              children: [
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: products.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final p = products[i];
                      final unit = registry.require(p.priceUnitId);
                      final system = Dec.div(
                        p.currentBaseStock ?? Decimal.zero,
                        unit.factor,
                      );
                      final difference = differences[p.id];

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const Text('App says ${Dec.trim(system)} ${unit.code}')
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                    if (difference != null &&
                                        difference != Decimal.zero)
                                      Text(
                                        '${difference > Decimal.zero ? '+' : ''}'
                                        '${Dec.trim(Dec.div(difference, unit.factor))} ${unit.code}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: context.tone.content(
                                            difference < Decimal.zero
                                                ? AppTone.danger
                                                : AppTone.success,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 110,
                                child: TextField(
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textAlign: TextAlign.right,
                                  decoration: InputDecoration(
                                    labelText: 'Actual',
                                    suffixText: unit.code,
                                    isDense: true,
                                  ),
                                  onChanged: (v) {
                                    final parsed = Dec.tryParse(v);
                                    setState(() {
                                      if (parsed == null) {
                                        _counted.remove(p.id);
                                      } else {
                                        _counted[p.id] = parsed * unit.factor;
                                      }
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardTheme.color,
                    border: Border(
                      top: BorderSide(
                        color: Theme.of(context).dividerColor,
                      ),
                    ),
                  ),
                  child: FilledButton(
                    onPressed: (_saving ||
                            differences.values.every((d) => d == Decimal.zero))
                        ? null
                        : () => _apply(products, differences),
                    child: _saving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          )
                        : Text(
                            'Adjust ${differences.values.where((d) => d != Decimal.zero).length} product(s)',
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _apply(
    List<Product> products,
    Map<String, Decimal> differences,
  ) async {
    setState(() => _saving = true);
    try {
      final dao = ref.read(databaseProvider).inventoryDao;
      final now = DateTime.now();

      for (final entry in differences.entries) {
        if (entry.value == Decimal.zero) continue;
        await dao.record(
          StockMovementsCompanion.insert(
            id: 'count_${now.microsecondsSinceEpoch}_${entry.key}',
            productId: entry.key,
            type: StockMovementType.manualAdjustment.name,
            signedBaseQuantity: entry.value,
            note: const Value('Physical stock count'),
            occurredAt: now,
          ),
        );
      }

      ref.invalidate(trackedProductsProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: const Text('Stock adjusted from your count.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: const Text('Could not save the count.')),
      );
    }
  }
}

/// Shopping list built from what has run low, shareable to whoever buys.
class RestockListScreen extends ConsumerStatefulWidget {
  const RestockListScreen({super.key});

  @override
  ConsumerState<RestockListScreen> createState() => _RestockListScreenState();
}

class _RestockListScreenState extends ConsumerState<RestockListScreen> {
  final _extra = <String>[];
  final _excluded = <String>{};

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(trackedProductsProvider);
    final registry = ref.watch(unitRegistryProvider);
    const service = InventoryService();

    return Scaffold(
      appBar: AppBar(title: const Text('Restock list')),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const Center(child: const Text('Could not load stock.')),
          data: (products) {
            final low = products
                .where(
                  (p) => service.isLowStock(
                    currentBaseQuantity: p.currentBaseStock ?? Decimal.zero,
                    minimumBaseQuantity: p.minimumBaseStock,
                  ),
                )
                .toList();

            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      if (low.isEmpty && _extra.isEmpty)
                        Card(
                          color: context.tone.surface(AppTone.success),
                          child: ListTile(
                            leading: Icon(
                              Icons.check_circle_outline,
                              color: context.tone.content(AppTone.success),
                            ),
                            title: const Text('Everything is well stocked.'),
                          ),
                        ),
                      for (final p in low)
                        Card(
                          child: CheckboxListTile(
                            value: !_excluded.contains(p.id),
                            onChanged: (v) => setState(() {
                              if (v ?? false) {
                                _excluded.remove(p.id);
                              } else {
                                _excluded.add(p.id);
                              }
                            }),
                            title: Text(p.name),
                            subtitle: Text(
                              'only ${Dec.trim(Dec.div(p.currentBaseStock ?? Decimal.zero, registry.require(p.priceUnitId).factor))} '
                              '${registry.require(p.priceUnitId).code} left',
                            ),
                          ),
                        ),
                      for (var i = 0; i < _extra.length; i++)
                        Card(
                          child: ListTile(
                            title: Text(_extra[i]),
                            trailing: IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () =>
                                  setState(() => _extra.removeAt(i)),
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpacing.md),
                      OutlinedButton.icon(
                        onPressed: _addExtra,
                        icon: const Icon(Icons.add),
                        label: const Text('Add something else'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: FilledButton.icon(
                    onPressed: (low.isEmpty && _extra.isEmpty)
                        ? null
                        : () => _share(low, registry),
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Share list'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _addExtra() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add to the list'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null && value.isNotEmpty) setState(() => _extra.add(value));
  }

  Future<void> _share(List<Product> low, dynamic registry) async {
    final shopName = ref.read(preferencesProvider).shopName ?? '';
    final lines = <String>[
      'Restock list',
      for (final p in low)
        if (!_excluded.contains(p.id)) '- ${p.name}',
      for (final e in _extra) '- $e',
      if (shopName.isNotEmpty) '',
      if (shopName.isNotEmpty) shopName,
    ];
    await Share.share(lines.join('\n'));
  }
}

/// Batches with an expiry date, nearest first.
class ExpiryScreen extends ConsumerWidget {
  const ExpiryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    // A generous window: anything already expired plus the next 90 days.
    final cutoff = DateTime.now().add(const Duration(days: 90));

    return Scaffold(
      appBar: AppBar(title: const Text('Expiry')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_expiry',
        onPressed: () => _addBatch(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Batch'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<ExpiryBatche>>(
          stream: db.inventoryDao.watchExpiringBefore(cutoff),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final batches = snapshot.data!;
            if (batches.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: const Text('Nothing expiring in the next 90 days.'),
                ),
              );
            }

            final now = DateTime.now();
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                96,
              ),
              itemCount: batches.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) {
                final batch = batches[i];
                final days = batch.expiresOn.difference(now).inDays;
                final expired = days < 0;

                return Card(
                  color: expired
                      ? context.tone.surface(AppTone.danger)
                      : days <= 30
                          ? context.tone.surface(AppTone.warning)
                          : null,
                  child: ListTile(
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.md,
                    ),
                    title: Text(batch.batchNumber ?? 'Batch'),
                    subtitle: Text(
                      '${batch.expiresOn.day}/${batch.expiresOn.month}/${batch.expiresOn.year}',
                    ),
                    trailing: Text(
                      expired ? 'EXPIRED' : '$days days',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.tone.content(
                          expired ? AppTone.danger : AppTone.warning,
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _addBatch(BuildContext context, WidgetRef ref) async {
    final products = await ref.read(productRepositoryProvider).search('');
    if (!context.mounted) return;

    final product = await showModalBottomSheet<Product>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final p in products)
              ListTile(
                title: Text(p.name),
                onTap: () => Navigator.pop(ctx, p),
              ),
          ],
        ),
      ),
    );
    if (product == null || !context.mounted) return;

    final date = await showDatePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
      initialDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (date == null || !context.mounted) return;

    final batchNumber = TextEditingController(text: product.name);
    final quantity = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batch details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: batchNumber,
              decoration: const InputDecoration(labelText: 'Batch'Label),
            ),
            TextField(
              controller: quantity,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Quantity'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final now = DateTime.now();
              await ref.read(databaseProvider).inventoryDao.addExpiryBatch(
                    ExpiryBatchesCompanion.insert(
                      id: 'exp_${now.microsecondsSinceEpoch}',
                      productId: product.id,
                      batchNumber: Value(batchNumber.text.trim()),
                      baseQuantity: Dec.tryParse(quantity.text) ?? Decimal.zero,
                      expiresOn: date,
                      createdAt: now,
                    ),
                  );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    batchNumber.dispose();
    quantity.dispose();
  }
}
