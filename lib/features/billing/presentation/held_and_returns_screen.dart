import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../../database/app_database.dart';
import '../../inventory/presentation/stock_screen.dart';
import '../../khata/presentation/khata_screen.dart';
import '../../reports/presentation/cash_closing_screen.dart';
import '../../reports/presentation/reports_screen.dart';
import '../data/return_repository.dart';
import '../data/bill_payment.dart';
import '../domain/billing_service.dart';
import 'cart_controller.dart';
import '../../../core/widgets/app_widgets.dart';

class HeldBillsScreen extends ConsumerWidget {
  const HeldBillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final db = ref.watch(databaseProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.heldBills)),
      body: SafeArea(
        child: StreamBuilder<List<DbHeldBill>>(
          stream: db.billingDao.watchHeldBills(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final held = snapshot.data!;
            if (held.isEmpty) {
              return AppEmptyState(
                icon: Icons.pause_circle_outline,
                title: s.noBillsOnHold,
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: held.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) {
                final bill = held[i];
                return AppCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.md,
                    ),
                    leading: const Icon(Icons.pause_circle_outline),
                    title: Text(bill.label),
                    subtitle: Text(
                      s.heldAtTime(
                        bill.itemCountLabel,
                        '${bill.heldAt.hour.toString().padLeft(2, '0')}:'
                        '${bill.heldAt.minute.toString().padLeft(2, '0')}',
                      ),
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
    DbHeldBill bill,
  ) async {
    final s = context.s;
    final cart = ref.read(cartControllerProvider);

    // Restoring replaces whatever is in the cart, so an active sale must not
    // be thrown away without asking.
    if (!cart.isEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.replaceBillTitle),
          content: Text(s.replaceBillBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.replace),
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
      SnackBar(content: Text(s.restoredMessage(bill.label))),
    );
  }

  Future<void> _discard(
    BuildContext context,
    WidgetRef ref,
    DbHeldBill bill,
  ) async {
    final s = context.s;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.discardTitle(bill.label)),
        content: Text(s.heldItemsWillBeLost),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.discard),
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

  final DbBill bill;

  @override
  ConsumerState<ReturnScreen> createState() => _ReturnScreenState();
}

class _ReturnScreenState extends ConsumerState<ReturnScreen> {
  final _selected = <String, Decimal>{};
  ReturnOrder? _order;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  ReturnRepository get _repository =>
      ReturnRepository(ref.read(databaseProvider));

  Future<void> _load() async {
    try {
      final order = await _repository.order(widget.bill.id);
      if (mounted) setState(() => _order = order);
    } catch (_) {
      if (mounted) setState(() => _order = null);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final s = context.s;
    setState(() => _saving = true);
    try {
      final refund = await _repository.save(widget.bill.id, _selected);
      if (!mounted) return;
      ref.invalidate(customersWithBalancesProvider);
      ref.invalidate(trackedProductsProvider);
      ref.invalidate(reportBundleProvider);
      ref.invalidate(previousPeriodBundleProvider);
      ref.invalidate(cashClosingReportProvider);
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(content: Text(s.refundRecorded(Dec.moneyString(refund)))),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _selected.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotSave)),
      );
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final registry = ref.watch(unitRegistryProvider);

    final order = _order;
    final items = order?.items ?? [];
    final refund = order?.refundFor(_selected) ?? Decimal.zero;
    final refundParts = order?.refundPayment(refund).parts ?? [];

    return Scaffold(
      appBar: AppBar(title: Text(s.returnTitle(widget.bill.billNumber))),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : order == null
                ? Center(child: Text(s.couldNotSave))
                : Column(
                    children: [
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, i) {
                            final item = items[i];
                            final available =
                                order.remaining[item.id] ?? Decimal.zero;
                            final unit = registry.lookup(item.displayUnitId);
                            final sold = unit == null
                                ? item.baseQuantity
                                : Dec.div(item.baseQuantity, unit.factor);
                            final returning =
                                _selected[item.id] ?? Decimal.zero;

                            return AppCard(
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
                                        '${s.soldLabel} ${Dec.trim(sold)} '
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
                                          value: available <= Decimal.zero
                                              ? 0
                                              : (returning / available)
                                                  .toDouble()
                                                  .clamp(0.0, 1.0),
                                          onChanged: _saving ||
                                                  available <= Decimal.zero
                                              ? null
                                              : (v) => setState(() {
                                                    final quantity = Dec.round(
                                                        available * Dec.of(v),
                                                        3);
                                                    _selected[item.id] =
                                                        quantity > available
                                                            ? available
                                                            : quantity;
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
                                      onPressed:
                                          _saving || available <= Decimal.zero
                                              ? null
                                              : () => setState(
                                                    () => _selected[item.id] =
                                                        available,
                                                  ),
                                      child: Text(s.returnAll),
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
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  s.refund,
                                  style: const TextStyle(fontSize: 16),
                                ),
                                Text(
                                  '₹${Dec.moneyString(refund)}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .displayMedium
                                      ?.copyWith(
                                        fontSize: 32,
                                        color: context.tone
                                            .content(AppTone.danger),
                                      ),
                                ),
                              ],
                            ),
                            if (widget.bill.method == PaymentMethod.split)
                              Wrap(
                                spacing: AppSpacing.md,
                                children: [
                                  for (final (method, amount) in refundParts)
                                    Text(
                                        '${s.paymentMethodLabel(method.name)}  ₹${Dec.moneyString(amount.abs())}'),
                                ],
                              ),
                            const SizedBox(height: AppSpacing.md),
                            FilledButton(
                              onPressed: (_saving ||
                                      !_selected.values.any((quantity) =>
                                          quantity > Decimal.zero))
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
                                  : Text(s.recordReturn),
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
