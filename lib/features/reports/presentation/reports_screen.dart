import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../data/report_repository.dart';
import '../domain/report_service.dart';
import '../../../core/widgets/app_widgets.dart';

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

/// Same shape as [reportBundleProvider], one period earlier — feeds the
/// "vs last period" comparison without the UI knowing how ranges are diffed.
final previousPeriodBundleProvider = FutureProvider.autoDispose<ReportBundle>(
  (ref) => ref
      .watch(reportRepositoryProvider)
      .bundle(ref.watch(selectedRangeProvider).previousPeriod),
);

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final range = ref.watch(selectedRangeProvider);
    final async = ref.watch(reportBundleProvider);
    // Best-effort: the comparison card just hides itself while this loads or
    // if it fails, since it's a bonus insight, not the primary report.
    final previousAsync = ref.watch(previousPeriodBundleProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.reports)),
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
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => Center(child: Text(s.couldNotBuildReport)),
                data: (bundle) => _ReportBody(
                  bundle: bundle,
                  previous: previousAsync.asData?.value,
                ),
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
    final s = context.s;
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
                right: AppSpacing.sm,
                top: AppSpacing.sm,
              ),
              child: ChoiceChip(
                label: Text(s.rangeLabel(option.label)),
                selected: selected.label == option.label,
                onSelected: (_) => onSelected(option),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: ActionChip(
              avatar: const Icon(Icons.date_range, size: 18),
              label: Text(s.customRange),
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
  const _ReportBody({required this.bundle, this.previous});

  final ReportBundle bundle;
  final ReportBundle? previous;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final summary = bundle.summary;

    if (summary.billCount == 0 && summary.expenses == Decimal.zero) {
      return AppEmptyState(
        icon: Icons.insights_outlined,
        title: s.nothingRecordedInPeriod,
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.page),
      children: [
        // The headline figure of the whole screen, on the brand gradient so
        // it is read before any of the breakdowns below it.
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.xl),
          decoration: BoxDecoration(
            gradient: isDark ? AppGradients.brandDark : AppGradients.brand,
            borderRadius: AppRadius.lg,
            boxShadow: AppShadows.raised(isDark),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.totalSales.toUpperCase(),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '₹${Dec.moneyString(summary.totalSales)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 46,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.5,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${s.billsCount(summary.billCount)}'
                '  ·  ${s.averageAmount(Dec.moneyString(summary.averageBill))}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 13.5,
                ),
              ),
              if (previous != null) ...[
                const SizedBox(height: AppSpacing.md),
                _ComparisonChip(
                  comparison: PeriodComparison(
                    current: summary.totalSales,
                    previous: previous!.summary.totalSales,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _SectionTitle(s.payments),
        _BreakdownBars(
          entries: [
            (
              label: s.cash,
              amount: summary.cashSales,
              color: context.tone.content(AppTone.success)
            ),
            (label: s.upi, amount: summary.upiSales, color: AppColors.primary),
            (
              label: s.khata,
              amount: summary.khataSales,
              color: context.tone.content(AppTone.danger)
            ),
            if (summary.otherSales > Decimal.zero)
              (
                label: s.other,
                amount: summary.otherSales,
                color: context.tone.content(AppTone.warning)
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ListTile(
                title: Text(s.expenses),
                trailing: Text(
                  '₹${Dec.moneyString(summary.expenses)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.tone.content(AppTone.warning),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                title: Text(s.salesMinusExpenses),
                // Named for exactly what it is. Without a purchase price on
                // every product this is cash movement, not profit, and calling
                // it profit would overstate how the shop is doing.
                subtitle: Text(s.notProfitHint),
                trailing: Text(
                  '₹${Dec.moneyString(summary.netCashFlow)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (bundle.estimatedMargin.knownRevenue != Decimal.zero ||
            bundle.estimatedMargin.knownCost != Decimal.zero ||
            bundle.estimatedMargin.hasUnknownRevenue) ...[
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      s.grossMargin,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (bundle.estimatedMargin.knownRevenue != Decimal.zero ||
                        bundle.estimatedMargin.knownCost != Decimal.zero)
                      Text(
                        '₹${Dec.moneyString(bundle.estimatedMargin.margin)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                          color: bundle.estimatedMargin.margin >= Decimal.zero
                              ? context.tone.content(AppTone.success)
                              : context.tone.content(AppTone.danger),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                if (bundle.estimatedMargin.knownRevenue > Decimal.zero)
                  Text(
                    s.marginOfRevenue(
                      bundle.estimatedMargin.marginPercent.toStringAsFixed(1),
                    ),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  s.historicalMarginHint,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (bundle.estimatedMargin.hasUnknownRevenue) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    s.unknownCostHint(
                      Dec.moneyString(bundle.estimatedMargin.unknownRevenue),
                    ),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.tone.content(AppTone.warning),
                        ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (bundle.range.dayCount > 1) ...[
          const SizedBox(height: AppSpacing.lg),
          _SectionTitle(s.dailySales),
          _DailyChart(points: bundle.daily),
        ],
        const SizedBox(height: AppSpacing.lg),
        _SectionTitle(s.salesByHour),
        _HourlyChart(points: bundle.hourly),
        if (bundle.topProducts.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _SectionTitle(s.topProductsByRevenue),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < bundle.topProducts.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    leading: CircleAvatar(
                      radius: 15,
                      backgroundColor: context.tone.surface(AppTone.brand),
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    title: Text(bundle.topProducts[i].productName),
                    subtitle:
                        Text(s.soldTimes(bundle.topProducts[i].timesSold)),
                    trailing: Text(
                      '₹${Dec.moneyString(bundle.topProducts[i].revenue)}',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (bundle.expenseBreakdown.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _SectionTitle(s.expensesByCategory),
          _BreakdownBars(
            entries: [
              for (final e in bundle.expenseBreakdown)
                (
                  label: s.categoryLabel(e.category),
                  amount: e.amount,
                  color: context.tone.content(AppTone.warning)
                ),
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
  Widget build(BuildContext context) => SectionHeader(
        title: text,
        padding: const EdgeInsets.only(
          left: AppSpacing.xs,
          bottom: AppSpacing.sm,
        ),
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

    return AppCard(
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
                      Text(
                        '₹${Dec.moneyString(entry.amount)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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
                      valueColor: AlwaysStoppedAnimation<Color>(entry.color),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ComparisonChip extends StatelessWidget {
  const _ComparisonChip({required this.comparison});

  final PeriodComparison comparison;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final percent = comparison.changePercent;
    if (percent == null) return const SizedBox.shrink();

    final up = percent >= 0;
    final tone = up ? AppTone.success : AppTone.danger;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          up ? Icons.trending_up : Icons.trending_down,
          size: 16,
          color: context.tone.content(tone),
        ),
        const SizedBox(width: 2),
        Text(
          '${percent.abs().toStringAsFixed(1)}%  ${s.vsLastPeriod}',
          style: TextStyle(
            color: context.tone.content(tone),
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class _HourlyChart extends StatelessWidget {
  const _HourlyChart({required this.points});

  final List<HourlyPoint> points;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    var max = Decimal.zero;
    for (final p in points) {
      if (p.value > max) max = p.value;
    }

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: SizedBox(
        height: 140,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final point in points)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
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
                            top: Radius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      if (point.hour % 6 == 0)
                        Text(
                          s.hourLabel(point.hour),
                          style: const TextStyle(fontSize: 8),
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

class _DailyChart extends StatelessWidget {
  const _DailyChart({required this.points});

  final List<DailyPoint> points;

  @override
  Widget build(BuildContext context) {
    var max = Decimal.zero;
    for (final p in points) {
      if (p.value > max) max = p.value;
    }

    return AppCard(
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
                            top: Radius.circular(3),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      if (points.length <= 10)
                        Text(
                          '${point.day.day}',
                          style: const TextStyle(fontSize: 10),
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
