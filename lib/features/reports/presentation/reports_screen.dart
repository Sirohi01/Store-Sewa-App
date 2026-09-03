import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../data/report_repository.dart';
import '../domain/report_service.dart';

final reportRepositoryProvider = Provider<ReportRepository>(
  (ref) => ReportRepository(ref.watch(databaseProvider)),
);

final selectedRangeProvider =
    StateProvider<ReportRange>((ref) => ReportRange.today());

final reportBundleProvider = FutureProvider.autoDispose<ReportBundle>(
  (ref) => ref
      .watch(reportRepositoryProvider)
      .bundle(ref.watch(selectedRangeProvider)),
);

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(selectedRangeProvider);
    final async = ref.watch(reportBundleProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: SafeArea(
        child: Column(
          children: [
            _RangePicker(
              selected: range,
              onSelected: (r) =>
                  ref.read(selectedRangeProvider.notifier).state = r,
            ),
            Expanded(
              child: async.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (_, __) =>
                    const Center(child: const Text('Could not build the report.')),
                data: (bundle) => _ReportBody(bundle: bundle),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RangePicker extends StatelessWidget {
  const _RangePicker({required this.selected, required this.onSelected});

  final ReportRange selected;
  final ValueChanged<ReportRange> onSelected;

  @override
  Widget build(BuildContext context) {
    final options = [
      ReportRange.today(),
      ReportRange.yesterday(),
      ReportRange.lastDays(7),
      ReportRange.lastDays(30),
    ];

    return SizedBox(
      height: 60 * MediaQuery.textScalerOf(context).scale(1),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        children: [
          for (final option in options)
            Padding(
              padding: const EdgeInsets.only(
                  right: AppSpacing.sm, top: AppSpacing.sm,),
              child: ChoiceChip(
                label: Text(option.label),
                selected: selected.label == option.label,
                onSelected: (_) => onSelected(option),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: ActionChip(
              avatar: const Icon(Icons.date_range, size: 18),
              label: const Text('Custom'),
              onPressed: () async {
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (picked != null) {
                  onSelected(ReportRange.custom(picked.start, picked.end));
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.bundle});

  final ReportBundle bundle;

  @override
  Widget build(BuildContext context) {
    final summary = bundle.summary;

    if (summary.billCount == 0 && summary.expenses == Decimal.zero) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.insights_outlined,
                  size: 56, color: context.tone.faint,),
              const SizedBox(height: AppSpacing.lg),
              const Text('Nothing recorded in this period.'),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Total sales').textTheme.labelLarge,),
                const SizedBox(height: AppSpacing.xs),
                FittedBox(
                  child: const Text('₹${Dec.moneyString(summary.totalSales)}').textTheme.displayLarge,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${summary.billCount} bill${summary.billCount == 1 ? '' : 's'}'
                  '  ·  average ₹${Dec.moneyString(summary.averageBill)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: AppSpacing.lg),
        const _SectionTitle('Payments'),
        _BreakdownBars(
          entries: [
            (label: 'Cash', amount: summary.cashSales, color: context.tone.content(AppTone.success)),
            (label: 'UPI', amount: summary.upiSales, color: AppColors.primary),
            (label: 'Khata', amount: summary.khataSales, color: context.tone.content(AppTone.danger)),
            if (summary.otherSales > Decimal.zero)
              (label: 'Other', amount: summary.otherSales, color: context.tone.content(AppTone.warning)),
          ],
        ),

        const SizedBox(height: AppSpacing.lg),
        Card(
          child: Column(
            children: [
              ListTile(
                title: const Text('Expenses'),
                trailing: Text(
                  '₹${Dec.moneyString(summary.expenses)}',
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: context.tone.content(AppTone.warning),),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                title: const Text('Sales minus expenses'),
                // Named for exactly what it is. Without a purchase price on
                // every product this is cash movement, not profit, and calling
                // it profit would overstate how the shop is doing.
                subtitle: const Text('Not profit — purchase costs not included'),
                trailing: Text(
                  '₹${Dec.moneyString(summary.netCashFlow)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 16,),
                ),
              ),
            ],
          ),
        ),

        if (bundle.range.dayCount > 1) ...[
          const SizedBox(height: AppSpacing.lg),
          const _SectionTitle('Daily sales'),
          _DailyChart(points: bundle.daily),
        ],

        if (bundle.topProducts.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          const _SectionTitle('Top products by revenue'),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < bundle.topProducts.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    leading: CircleAvatar(
                      radius: 15,
                      backgroundColor: context.tone.surface(AppTone.brand),
                      child: Text('${i + 1}',
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,),),
                    ),
                    title: Text(bundle.topProducts[i].productName),
                    subtitle: Text(
                        'sold ${bundle.topProducts[i].timesSold} time'
                        '${bundle.topProducts[i].timesSold == 1 ? '' : 's'}'),
                    trailing: const Text('₹${Dec.moneyString(bundle.topProducts[i].revenue)}'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],

        if (bundle.expenseBreakdown.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          const _SectionTitle('Expenses by category'),
          _BreakdownBars(
            entries: [
              for (final e in bundle.expenseBreakdown)
                (label: e.category, amount: e.amount, color: context.tone.content(AppTone.warning)),
            ],
          ),
        ],

        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(
            left: AppSpacing.xs, bottom: AppSpacing.sm,),
        child: Text(text, style: Theme.of(context).textTheme.labelLarge),
      );
}

/// Proportional bars instead of a charting package.
///
/// A pie chart of four payment methods is harder to read than four labelled
/// bars, and this adds no dependency that would need verifying on device.
class _BreakdownBars extends StatelessWidget {
  const _BreakdownBars({required this.entries});

  final List<({String label, Decimal amount, Color color})> entries;

  @override
  Widget build(BuildContext context) {
    var max = Decimal.zero;
    for (final e in entries) {
      if (e.amount > max) max = e.amount;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            for (final entry in entries)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(entry.label),
                        Text('₹${Dec.moneyString(entry.amount)}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,),),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ClipRRect(
                      borderRadius: AppRadius.sm,
                      child: LinearProgressIndicator(
                        value: max == Decimal.zero
                            ? 0
                            : (Dec.div(entry.amount, max).toDouble())
                                .clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: Theme.of(context).dividerColor,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(entry.color),
                      ),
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

class _DailyChart extends StatelessWidget {
  const _DailyChart({required this.points});

  final List<DailyPoint> points;

  @override
  Widget build(BuildContext context) {
    var max = Decimal.zero;
    for (final p in points) {
      if (p.value > max) max = p.value;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: SizedBox(
          height: 140,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final point in points)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        // Empty days render as a visible sliver rather than
                        // nothing, so a quiet day reads as quiet, not missing.
                        Container(
                          height: max == Decimal.zero
                              ? 2
                              : (Dec.div(point.value, max).toDouble() * 110)
                                  .clamp(2.0, 110.0),
                          decoration: BoxDecoration(
                            color: point.value == Decimal.zero
                                ? Theme.of(context).dividerColor
                                : AppColors.primary,
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(3),),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        if (points.length <= 10)
                          Text('${point.day.day}',
                              style: const TextStyle(fontSize: 10),),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
