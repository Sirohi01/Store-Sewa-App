import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../../database/app_database.dart';
import '../../inventory/domain/inventory_service.dart';
import 'cart_controller.dart';

class HeldBillsScreen extends ConsumerWidget {
  const HeldBillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Held bills')),
      body: SafeArea(
        child: StreamBuilder<List<HeldBill>>(
          stream: db.billingDao.watchHeldBills(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final held = snapshot.data!;
            if (held.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.pause_circle_outline,
                        size: 56,
                        color: context.tone.faint,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const Text('No bills are on hold.'),
                    ],
                  ),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: held.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) {
                final bill = held[i];
                return Card(
                  child: ListTile(
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.md,
                    ),
                    leading: const Icon(Icons.pause_circle_outline),
                    title: Text(bill.label),
                    subtitle: Text(
                      '${bill.itemCountLabel}  ·  held at '
                      '${bill.heldAt.hour.toString().padLeft(2, '0')}:'
                      '${bill.heldAt.minute.toString().padLeft(2, '0')}',
                    ),
                    trailing: Text(
                      '₹${Dec.moneyString(bill.totalPreview)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () => _restore(context, ref, bill),
                    onLongPress: () => _discard(context, ref, bill),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _restore(
    BuildContext context,
    WidgetRef ref,
    HeldBill bill,
  ) async {
    final cart = ref.read(cartControllerProvider);

    // Restoring replaces whatever is in the cart, so an active sale must not
    // be thrown away without asking.
    if (!cart.isEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace the current bill?'),
          content: const Text(
            'The items in your cart right now will be discarded.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (!(confirmed ?? false)) return;
    }

    final repo = ref.read(productRepositoryProvider);
    await ref.read(cartControllerProvider.notifier).restoreFromJson(
          jsonDecode(bill.payloadJson) as Map<String, Object?>,
          repo.findById,
        );
    await ref.read(databaseProvider).billingDao.releaseHeldBill(bill.id);

    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${bill.label} restored.')),
    );
  }

  Future<void> _discard(
    BuildContext context,
    WidgetRef ref,
    HeldBill bill,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard ${bill.label}?'),
        content: const Text('The held items will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await ref.read(databaseProvider).billingDao.releaseHeldBill(bill.id);
    }
  }
}

/// Records a return against a past bill.
///
/// Kept deliberately simple: pick the items coming back, and the refund plus
/// the stock correction follow. Full double-entry accounting would be more
/// correct and less usable behind a counter.
class ReturnScreen extends ConsumerStatefulWidget {
  const ReturnScreen({super.key, required this.bill});

  final Bill bill;

  @override
  ConsumerState<ReturnScreen> createState() => _ReturnScreenState();
}

class _ReturnScreenState extends ConsumerState<ReturnScreen> {
  final _selected = <String, Decimal>{};
  List<BillItem> _items = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items =
        await ref.read(databaseProvider).billingDao.itemsFor(widget.bill.id);
    if (mounted) {
      setState(() {
        _items = items;
        _loading = false;
      });
    }
  }

  Decimal get _refund {
    var total = Decimal.zero;
    for (final item in _items) {
      final qty = _selected[item.id];
      if (qty == null || qty <= Decimal.zero) continue;
      // Refund the same rate the customer paid, pro-rated by how much is
      // coming back. Using today's price would refund the wrong amount after
      // any price change.
      final ratio = item.baseQuantity == Decimal.zero
          ? Decimal.zero
          : Dec.div(qty, item.baseQuantity);
      total += item.lineTotal * ratio;
    }
    return Dec.money(total);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      final now = DateTime.now();
      final returnId = 'ret_${now.microsecondsSinceEpoch}';

      final returnedItems = <BillItemsCompanion>[];
      final movements = <StockMovementsCompanion>[];
      var index = 0;

      for (final item in _items) {
        final qty = _selected[item.id];
        if (qty == null || qty <= Decimal.zero) continue;

        final ratio = item.baseQuantity == Decimal.zero
            ? Decimal.zero
            : Dec.div(qty, item.baseQuantity);

        returnedItems.add(
          BillItemsCompanion.insert(
            id: '${returnId}_item_$index',
            billId: returnId,
            productId: Value(item.productId),
            productName: item.productName,
            // Negative, so the return bill reads as the mirror of the sale.
            baseQuantity: -qty,
            displayUnitId: item.displayUnitId,
            pricePerBase: item.pricePerBase,
            lineTotal: Dec.money(-(item.lineTotal * ratio)),
            position: index,
          ),
        );

        final productId = item.productId;
        if (productId != null) {
          final product =
              await ref.read(productRepositoryProvider).findById(productId);
          if (product?.trackStock ?? false) {
            movements.add(
              StockMovementsCompanion.insert(
                id: '${returnId}_stock_$index',
                productId: productId,
                type: StockMovementType.saleReturn.name,
                signedBaseQuantity: qty,
                reference: Value(returnId),
                note: const Value('Return'),
                occurredAt: now,
              ),
            );
          }
        }
        index++;
      }

      if (returnedItems.isEmpty) {
        setState(() => _saving = false);
        return;
      }

      final refund = _refund;
      final sequence = await db.billingDao.billCountForDay(now) + 1;

      await db.billingDao.saveBill(
        bill: BillsCompanion.insert(
          id: returnId,
          billNumber: 'R-${now.year}${now.month.toString().padLeft(2, '0')}'
              '${now.day.toString().padLeft(2, '0')}-'
              '${sequence.toString().padLeft(4, '0')}',
          customerId: Value(widget.bill.customerId),
          subtotal: -refund,
          discount: Decimal.zero,
          taxableValue: -refund,
          gst: Decimal.zero,
          total: -refund,
          paymentMethod: widget.bill.paymentMethod,
          // The original bill is linked, so a refund can always be traced
          // back to the sale it came from.
          returnOfBillId: Value(widget.bill.id),
          notes: Value('Return of ${widget.bill.billNumber}'),
          createdAt: now,
        ),
        items: returnedItems,
        stockMovements: movements,
        now: now,
      );

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: const Text('Refund ₹${Dec.moneyString(refund)} recorded.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: const Text('Could not save. Nothing was changed.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final registry = ref.watch(unitRegistryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Return ${widget.bill.billNumber}')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      itemCount: _items.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, i) {
                        final item = _items[i];
                        final unit = registry.lookup(item.displayUnitId);
                        final sold = unit == null
                            ? item.baseQuantity
                            : Dec.div(item.baseQuantity, unit.factor);
                        final returning = _selected[item.id] ?? Decimal.zero;

                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.productName,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                    ),
                                    Text(
                                      'sold ${Dec.trim(sold)} '
                                      '${unit?.code ?? ''}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Slider(
                                        value: (returning / item.baseQuantity)
                                            .toDouble()
                                            .clamp(0.0, 1.0),
                                        onChanged:
                                            item.baseQuantity == Decimal.zero
                                                ? null
                                                : (v) => setState(() {
                                                      _selected[item.id] =
                                                          Dec.round(
                                                        item.baseQuantity *
                                                            Dec.of(v),
                                                        3,
                                                      );
                                                    }),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 84,
                                      child: Text(
                                        returning == Decimal.zero
                                            ? '—'
                                            : '${Dec.trim(unit == null ? returning : Dec.div(returning, unit.factor))} ${unit?.code ?? ''}',
                                        textAlign: TextAlign.right,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () => setState(
                                      () => _selected[item.id] =
                                          item.baseQuantity,
                                    ),
                                    child: const Text('Return all'),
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
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Refund'),
                            ),
                            const Text('₹${Dec.moneyString(_refund)}')
                                  .textTheme
                                  .displayMedium
                                  ?.copyWith(
                                    fontSize: 32,
                                    color: context.tone.content(AppTone.danger),
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        FilledButton(
                          onPressed: (_saving || _refund == Decimal.zero)
                              ? null
                              : _save,
                          child: _saving
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                  ),
                                )
                              : const Text('Record return'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
