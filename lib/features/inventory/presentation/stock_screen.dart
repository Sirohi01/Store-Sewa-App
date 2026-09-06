import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../database/app_database.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/utils/safe_dispose.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../products/domain/product.dart';
import '../domain/inventory_service.dart';
import '../../../core/widgets/app_widgets.dart';

final trackedProductsProvider = StreamProvider.autoDispose<List<Product>>(
  (ref) => ref.watch(productRepositoryProvider).watchActive().map(
        (products) => products.where((p) => p.trackStock).toList(),
      ),
);

class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({super.key});

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  bool _lowOnly = false;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final async = ref.watch(trackedProductsProvider);
    final registry = ref.watch(unitRegistryProvider);
    const service = InventoryService();

    return Scaffold(
      appBar: AppBar(title: Text(s.stock)),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(child: Text(s.couldNotLoadStock)),
          data: (all) {
            final low = all
                .where(
                  (p) => service.isLowStock(
                    currentBaseQuantity: p.currentBaseStock ?? Decimal.zero,
                    minimumBaseQuantity: p.minimumBaseStock,
                  ),
                )
                .toList();

            final shown = _lowOnly ? low : all;

            if (all.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Text(
                    s.noStockTrackingHint,
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppCard(
                          padding: EdgeInsets.zero,
                          color: low.isEmpty
                              ? context.tone.surface(AppTone.success)
                              : context.tone.surface(AppTone.danger),
                          child: ListTile(
                            title: Text(
                              low.isEmpty
                                  ? s.allStockFine
                                  : s.itemsLow(low.length),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: low.isEmpty
                                    ? context.tone.content(AppTone.success)
                                    : context.tone.content(AppTone.danger),
                              ),
                            ),
                            trailing: low.isEmpty
                                ? null
                                : Switch(
                                    value: _lowOnly,
                                    onChanged: (v) =>
                                        setState(() => _lowOnly = v),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.xl,
                    ),
                    itemCount: shown.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final p = shown[i];
                      final unit = registry.require(p.priceUnitId);
                      final stock = p.currentBaseStock ?? Decimal.zero;
                      final isLow = service.isLowStock(
                        currentBaseQuantity: stock,
                        minimumBaseQuantity: p.minimumBaseStock,
                      );

                      return AppCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppRadius.md,
                          ),
                          title: Text(p.name),
                          subtitle: p.minimumBaseStock == null
                              ? null
                              : Text(
                                  s.alertBelow(
                                    '${Dec.trim(Dec.div(p.minimumBaseStock!, unit.factor))} ${unit.code}',
                                  ),
                                ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                // Shown in the unit the shopkeeper thinks in,
                                // even though it is stored in base units.
                                '${Dec.trim(Dec.div(stock, unit.factor))} ${unit.code}',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: isLow
                                      ? context.tone.content(AppTone.danger)
                                      : null,
                                ),
                              ),
                              if (isLow)
                                Text(
                                  s.low,
                                  style: const TextStyle(fontSize: 12),
                                ),
                            ],
                          ),
                          onTap: () => _adjust(
                            context,
                            p,
                            unit.factor,
                            unit.code,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _adjust(
    BuildContext context,
    Product product,
    Decimal unitFactor,
    String unitCode,
  ) async {
    final s = context.s;
    final quantity = TextEditingController();
    var type = StockMovementType.purchase;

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
                  product.name,
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.lg),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final t in [
                      StockMovementType.purchase,
                      StockMovementType.damage,
                      StockMovementType.wastage,
                      StockMovementType.personalUse,
                      StockMovementType.saleReturn,
                    ])
                      ChoiceChip(
                        label: Text(_label(s, t)),
                        selected: type == t,
                        onSelected: (_) => setSheetState(() => type = t),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  controller: quantity,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: s.quantity,
                    suffixText: unitCode,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  onPressed: () async {
                    final value = Dec.tryParse(quantity.text);
                    if (value == null || value <= Decimal.zero) return;

                    final now = DateTime.now();
                    final base = value * unitFactor;

                    await ref.read(databaseProvider).inventoryDao.record(
                          StockMovementsCompanion.insert(
                            id: 'stk_${now.microsecondsSinceEpoch}',
                            productId: product.id,
                            type: type.name,
                            signedBaseQuantity:
                                base * Decimal.fromInt(type.sign),
                            occurredAt: now,
                            note: Value(_label(s, type)),
                          ),
                        );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: Text(s.record),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );

    disposeAfterClose([quantity]);
  }

  String _label(AppStrings s, StockMovementType t) => switch (t) {
        StockMovementType.purchase => s.stockIn,
        StockMovementType.damage => s.damaged,
        StockMovementType.wastage => s.wastage,
        StockMovementType.personalUse => s.personalUse,
        StockMovementType.saleReturn => s.returnMovement,
        _ => t.name,
      };
}
