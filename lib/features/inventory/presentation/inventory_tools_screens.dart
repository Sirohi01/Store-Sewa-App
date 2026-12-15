import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/expiry_alerts.dart';
import 'expiry_banner.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/utils/safe_dispose.dart';
import '../../../database/app_database.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../products/domain/product.dart';
import '../domain/inventory_service.dart';
import 'stock_screen.dart';
import '../../../core/widgets/app_widgets.dart';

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
    final s = context.s;
    final async = ref.watch(trackedProductsProvider);
    final registry = ref.watch(unitRegistryProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.stockCount)),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(child: Text(s.couldNotLoadStock)),
          data: (products) {
            if (products.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Text(s.noStockTrackingOn),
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

                      return AppCard(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  Text(
                                    s.appSays(
                                      '${Dec.trim(system)} ${unit.code}',
                                    ),
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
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
                                  labelText: s.actual,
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
                            s.adjustProducts(
                              differences.values
                                  .where((d) => d != Decimal.zero)
                                  .length,
                            ),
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
    final s = context.s;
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
            note: Value(s.physicalStockCount),
            occurredAt: now,
          ),
        );
      }

      ref.invalidate(trackedProductsProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.stockAdjustedFromCount)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotSaveCount)),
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
    final s = context.s;
    final async = ref.watch(trackedProductsProvider);
    final registry = ref.watch(unitRegistryProvider);
    const service = InventoryService();

    return Scaffold(
      appBar: AppBar(title: Text(s.restockList)),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(child: Text(s.couldNotLoadStock)),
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
                        AppCard(
                          padding: EdgeInsets.zero,
                          color: context.tone.surface(AppTone.success),
                          child: ListTile(
                            leading: Icon(
                              Icons.check_circle_outline,
                              color: context.tone.content(AppTone.success),
                            ),
                            title: Text(s.everythingWellStocked),
                          ),
                        ),
                      for (final p in low)
                        AppCard(
                          padding: EdgeInsets.zero,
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
                              s.onlyLeft(
                                '${Dec.trim(Dec.div(p.currentBaseStock ?? Decimal.zero, registry.require(p.priceUnitId).factor))} '
                                '${registry.require(p.priceUnitId).code}',
                              ),
                            ),
                          ),
                        ),
                      for (var i = 0; i < _extra.length; i++)
                        AppCard(
                          padding: EdgeInsets.zero,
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
                        label: Text(s.addSomethingElse),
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
                    label: Text(s.shareList),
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
    final s = context.s;
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.addToList),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(s.add),
          ),
        ],
      ),
    );
    disposeAfterClose([controller]);
    if (value != null && value.isNotEmpty) setState(() => _extra.add(value));
  }

  Future<void> _share(List<Product> low, dynamic registry) async {
    final shopName = ref.read(preferencesProvider).shopName ?? '';
    final lines = <String>[
      context.s.restockList,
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
    final s = context.s;
    final batches = ref.watch(expiryStockProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.expiry)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_expiry',
        onPressed: () => _addBatch(context, ref),
        icon: const Icon(Icons.add),
        label: Text(s.batch),
      ),
      body: SafeArea(
        child: batches.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(child: Text(s.couldNotLoadStock)),
          data: (batches) {
            if (batches.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Text(s.nothingExpiring),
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
                final (:batch, :product) = batches[i];
                final days = expiryDaysLeft(batch.expiresOn, now);
                final expired = days < 0;

                return AppCard(
                  padding: EdgeInsets.zero,
                  color: expired
                      ? context.tone.surface(AppTone.danger)
                      : days <= 30
                          ? context.tone.surface(AppTone.warning)
                          : null,
                  child: ListTile(
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.md,
                    ),
                    title: Text(product.name),
                    subtitle: Text([
                      if (batch.batchNumber?.isNotEmpty == true)
                        batch.batchNumber!,
                      MaterialLocalizations.of(context)
                          .formatShortDate(batch.expiresOn),
                      expired ? s.expired : s.daysLeft(days),
                    ].join(' · ')),
                    trailing: IconButton(
                      tooltip: s.removeBatch,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _removeBatch(context, ref, batch.id),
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

  Future<void> _removeBatch(
      BuildContext context, WidgetRef ref, String id) async {
    final s = context.s;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.removeBatch),
        content: Text(s.removeBatchHint),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(databaseProvider).inventoryDao.removeExpiryBatch(id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.couldNotSave)),
        );
      }
    }
  }

  Future<void> _addBatch(BuildContext context, WidgetRef ref) async {
    final s = context.s;
    final products =
        await ref.read(productRepositoryProvider).watchActive().first;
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

    final unit = ref.read(unitRegistryProvider).lookup(product.priceUnitId);
    final batchNumber = TextEditingController();
    final quantity = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final data = await showDialog<(String, Decimal)>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.batchDetails),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: batchNumber,
                decoration: InputDecoration(labelText: s.batchLabel),
              ),
              TextFormField(
                controller: quantity,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText:
                        '${s.quantity} (${unit?.code ?? product.priceUnitId})'),
                validator: (text) {
                  final amount = Dec.tryParse(text ?? '');
                  return amount == null || amount <= Decimal.zero
                      ? s.enterPositiveQuantity
                      : null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(
                  ctx, (batchNumber.text.trim(), Dec.parse(quantity.text)));
            },
            child: Text(s.save),
          ),
        ],
      ),
    );
    disposeAfterClose([batchNumber, quantity]);
    if (data == null || !context.mounted) return;
    final (label, amount) = data;
    final now = DateTime.now();
    try {
      await ref.read(databaseProvider).inventoryDao.addExpiryBatch(
            ExpiryBatchesCompanion.insert(
              id: 'exp_${now.microsecondsSinceEpoch}',
              productId: product.id,
              batchNumber: Value(label.isEmpty ? null : label),
              baseQuantity: amount * (unit?.factor ?? Decimal.one),
              expiresOn: date,
              createdAt: now,
            ),
          );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.couldNotSave)),
        );
      }
    }
  }
}
