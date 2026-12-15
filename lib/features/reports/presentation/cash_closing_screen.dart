import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../database/app_database.dart';
import '../../calculator/domain/business_calculators.dart';
import '../../inventory/domain/inventory_service.dart';
import '../domain/report_service.dart';
import 'reports_screen.dart';
import '../../../core/widgets/app_widgets.dart';

/// Notes and coins in circulation, largest first — the order a drawer is
/// actually counted in.
const denominations = [500, 200, 100, 50, 20, 10, 5, 2, 1];

final cashClosingReportProvider = FutureProvider.autoDispose(
    (ref) => ref.watch(reportRepositoryProvider).bundle(ReportRange.today()));

class CashClosingScreen extends ConsumerStatefulWidget {
  const CashClosingScreen({super.key});

  @override
  ConsumerState<CashClosingScreen> createState() => _CashClosingScreenState();
}

class _CashClosingScreenState extends ConsumerState<CashClosingScreen> {
  final _opening = TextEditingController(text: '0');
  final _counts = <int, int>{};
  bool _saving = false;

  static const _calc = BusinessCalculators();

  @override
  void dispose() {
    _opening.dispose();
    super.dispose();
  }

  String get _dayKey {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _save(CashClosing closing) async {
    final s = context.s;
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      await ref.read(databaseProvider).inventoryDao.saveClosing(
            CashClosingsCompanion.insert(
              // Keyed by day so re-closing the same evening overwrites rather
              // than stacking a second row for the same date.
              id: 'close_$_dayKey',
              dayKey: _dayKey,
              openingCash: closing.openingCash,
              cashSales: closing.cashSales,
              cashExpenses: closing.cashExpenses,
              cashRefunds: closing.cashRefunds,
              expectedCash: closing.expectedCash,
              actualCash: closing.actualCash,
              difference: closing.difference,
              denominationsJson: Value(_counts.toString()),
              closedAt: now,
            ),
          );

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.cashClosingSaved)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotSaveClosing)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final async = ref.watch(cashClosingReportProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.cashClosing)),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(child: Text(s.couldNotLoadTodaysFigures)),
          data: (bundle) {
            // Only cash matters here. UPI never entered the drawer and khata
            // has not been paid yet, so including either would guarantee a
            // shortfall every single evening.
            final summary = bundle.summary;
            final cashRefunds = summary.cashRefunds ?? Decimal.zero;

            final closing = CashClosing(
              openingCash: Dec.tryParse(_opening.text) ?? Decimal.zero,
              cashSales: summary.cashSales + cashRefunds,
              cashExpenses: summary.expenses,
              cashRefunds: cashRefunds,
              actualCash: _calc.denominationTotal(_counts),
            );

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                TextField(
                  controller: _opening,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: s.openingCash,
                    prefixText: '₹ ',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _Row(label: s.cashSales, value: closing.cashSales),
                      const Divider(height: 1),
                      _Row(
                        label: s.cashExpenses,
                        value: summary.expenses,
                        negative: true,
                      ),
                      const Divider(height: 1),
                      if (cashRefunds > Decimal.zero) ...[
                        _Row(
                            label: s.cashRefunds,
                            value: cashRefunds,
                            negative: true),
                        const Divider(height: 1),
                      ],
                      _Row(
                        label: s.expectedInDrawer,
                        value: closing.expectedCash,
                        bold: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  s.countTheDrawer,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    children: [
                      for (final note in denominations)
                        _DenominationRow(
                          denomination: note,
                          count: _counts[note] ?? 0,
                          onChanged: (v) => setState(() {
                            if (v <= 0) {
                              _counts.remove(note);
                            } else {
                              _counts[note] = v;
                            }
                          }),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  decoration: BoxDecoration(
                    color: closing.isBalanced
                        ? context.tone.surface(AppTone.success)
                        : closing.isShort
                            ? context.tone.surface(AppTone.danger)
                            : context.tone.surface(AppTone.warning),
                    borderRadius: AppRadius.lg,
                  ),
                  child: Column(
                    children: [
                      Text(
                        s.countedAmount(Dec.moneyString(closing.actualCash)),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      FittedBox(
                        child: Text(
                          closing.isBalanced
                              ? s.balanced
                              : '₹${Dec.moneyString(closing.difference.abs())} '
                                  '${closing.isShort ? s.shortLabel : s.extraLabel}',
                          style: Theme.of(context)
                              .textTheme
                              .displayMedium
                              ?.copyWith(
                                color: closing.isBalanced
                                    ? context.tone.content(AppTone.success)
                                    : closing.isShort
                                        ? context.tone.content(AppTone.danger)
                                        : context.tone.content(AppTone.warning),
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  onPressed: _saving ? null : () => _save(closing),
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.4),
                        )
                      : Text(s.saveClosing),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
    this.negative = false,
    this.bold = false,
  });

  final String label;
  final Decimal value;
  final bool negative;
  final bool bold;

  @override
  Widget build(BuildContext context) => ListTile(
        dense: !bold,
        title: Text(
          label,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
          ),
        ),
        trailing: Text(
          '${negative ? '- ' : ''}₹${Dec.moneyString(value)}',
          style: TextStyle(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            fontSize: bold ? 18 : 15,
          ),
        ),
      );
}

class _DenominationRow extends StatelessWidget {
  const _DenominationRow({
    required this.denomination,
    required this.count,
    required this.onChanged,
  });

  final int denomination;
  final int count;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final subtotal = denomination * count;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Text('₹$denomination'),
          ),
          IconButton(
            onPressed: count == 0 ? null : () => onChanged(count - 1),
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
            width: 40,
            child: Text(
              '$count',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17),
            ),
          ),
          IconButton(
            onPressed: () => onChanged(count + 1),
            icon: const Icon(Icons.add_circle_outline),
          ),
          Expanded(
            child: Text(
              subtotal == 0 ? '' : '₹$subtotal',
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
