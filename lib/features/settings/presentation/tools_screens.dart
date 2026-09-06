import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/utils/safe_dispose.dart';
import '../../../database/app_database.dart';
import '../../calculator/domain/units.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../../core/widgets/app_widgets.dart';

class CustomUnitScreen extends ConsumerStatefulWidget {
  const CustomUnitScreen({super.key});

  @override
  ConsumerState<CustomUnitScreen> createState() => _CustomUnitScreenState();
}

class _CustomUnitScreenState extends ConsumerState<CustomUnitScreen> {
  List<CustomUnit> _units = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final units = await ref.read(databaseProvider).productDao.allCustomUnits();
    if (mounted) {
      setState(() {
        _units = units;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.customUnitsTitle)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_custom_unit',
        onPressed: _define,
        icon: const Icon(Icons.add),
        label: Text(s.unit),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  96,
                ),
                children: [
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      s.defineUnitsHint,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (_units.isEmpty)
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: ListTile(title: Text(s.noCustomUnitsYet)),
                    )
                  else
                    for (final u in _units)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: AppCard(
                          padding: EdgeInsets.zero,
                          child: ListTile(
                            title: Text(u.code),
                            subtitle: Text(
                              '1 ${u.code} = ${Dec.trim(u.containsQuantity)} ${u.baseUnitId}',
                            ),
                            trailing: Text(
                              u.dimension,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        ),
                      ),
                ],
              ),
      ),
    );
  }

  Future<void> _define() async {
    final s = context.s;
    final registry = ref.read(unitRegistryProvider);
    final code = TextEditingController();
    final quantity = TextEditingController();
    var baseUnitId = Units.piece.id;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: StatefulBuilder(
          builder: (ctx, setSheetState) => Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.newUnit,
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  controller: code,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: s.unitName,
                    hintText: 'carton',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: quantity,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: s.contains,
                          hintText: '24',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: baseUnitId,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: s.ofUnit),
                        items: [
                          for (final u in Units.all)
                            DropdownMenuItem(
                              value: u.id,
                              child: Text(u.code),
                            ),
                        ],
                        onChanged: (v) => setSheetState(() => baseUnitId = v!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  onPressed: () async {
                    final qty = Dec.tryParse(quantity.text);
                    if (code.text.trim().isEmpty ||
                        qty == null ||
                        qty <= Decimal.zero) {
                      return;
                    }

                    final base = registry.require(baseUnitId);
                    final now = DateTime.now();

                    await ref
                        .read(databaseProvider)
                        .productDao
                        .insertCustomUnit(
                          CustomUnitsCompanion.insert(
                            id: 'unit_${now.microsecondsSinceEpoch}',
                            code: code.text.trim(),
                            dimension: base.dimension.name,
                            // Resolved to the base unit now, not at use time.
                            factorToBase: qty * base.factor,
                            baseUnitId: baseUnitId,
                            containsQuantity: qty,
                            createdAt: now,
                          ),
                        );

                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: Text(s.saveUnit),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );

    disposeAfterClose([code, quantity]);
    // The engine's registry is built at startup, so a new unit needs a
    // restart to appear in pickers. Said plainly rather than silently.
    if (mounted) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.savedRestartHint)),
        );
      }
    }
  }
}

/// Price history for one product.
class RateHistoryScreen extends ConsumerWidget {
  const RateHistoryScreen({
    super.key,
    required this.productId,
    required this.productName,
  });

  final String productId;
  final String productName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final db = ref.watch(databaseProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.priceHistoryFor(productName))),
      body: SafeArea(
        child: StreamBuilder<List<ProductRateHistoryData>>(
          stream: db.productDao.watchRateHistory(productId),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final history = snapshot.data!;
            if (history.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Text(s.priceNotChangedYet),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: history.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) {
                final h = history[i];
                final increased = h.newPrice > h.oldPrice;

                return AppCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.md,
                    ),
                    leading: Icon(
                      increased ? Icons.trending_up : Icons.trending_down,
                      color: context.tone.content(
                        increased ? AppTone.danger : AppTone.success,
                      ),
                    ),
                    title: Text(
                      '₹${Dec.moneyString(h.oldPrice)}  →  '
                      '₹${Dec.moneyString(h.newPrice)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${h.changedAt.day}/${h.changedAt.month}/${h.changedAt.year}'
                      '  ${s.perUnitCode(h.unitId)}',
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
}

/// Offline help. Static content, no network, available before the shopkeeper
/// has any data to experiment on.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.help)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            for (final topic in s.helpTopics)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppCard(
                  padding: EdgeInsets.zero,
                  child: ExpansionTile(
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.md,
                    ),
                    title: Text(
                      topic.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.lg,
                    ),
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          topic.body,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
