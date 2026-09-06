import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../database/app_database.dart';
import '../../billing/presentation/bill_history_screen.dart';
import '../../billing/presentation/cart_screen.dart';
import '../../billing/presentation/payment_screen.dart'
    show billRepositoryProvider;
import '../../calculator/presentation/calculator_controller.dart';
import '../../calculator/presentation/calculator_screen.dart';
import '../../calculator/presentation/quick_calculator_screen.dart';
import '../../customer_corner/presentation/customer_corner_screen.dart';
import '../../customer_corner/presentation/todays_offer_screen.dart';
import '../../expenses/presentation/expenses_screen.dart';
import '../../inventory/domain/inventory_service.dart';
import '../../inventory/presentation/inventory_tools_screens.dart';
import '../../inventory/presentation/stock_screen.dart';
import '../../khata/presentation/khata_screen.dart';
import '../../products/domain/product.dart';
import '../../products/presentation/product_list_screen.dart';
import '../../purchases/presentation/purchases_screen.dart';
import '../../reports/presentation/reports_screen.dart';

final favoriteProductsProvider = StreamProvider<List<Product>>(
  (ref) => ref.watch(productRepositoryProvider).watchFavorites(),
);

final recentProductsProvider = StreamProvider<List<Product>>(
  (ref) => ref.watch(productRepositoryProvider).watchRecent(limit: 8),
);

final allProductsProvider = StreamProvider<List<Product>>(
  (ref) => ref.watch(productRepositoryProvider).watchActive(),
);

typedef DayTotal = ({DateTime day, Decimal total});

/// Everything the dashboard shows about money, folded from one bill stream so
/// the whole screen updates together the moment a sale is saved.
class DashboardData {
  const DashboardData({
    required this.todayTotal,
    required this.todayCount,
    required this.yesterdayTotal,
    required this.monthTotal,
    required this.week,
    required this.recent,
  });

  final Decimal todayTotal;
  final int todayCount;
  final Decimal yesterdayTotal;
  final Decimal monthTotal;

  /// Seven entries, oldest first, one per day including days with no sales.
  final List<DayTotal> week;

  /// The last few bills, newest first.
  final List<DbBill> recent;

  /// Percent change against yesterday, or null when yesterday had no sales —
  /// "up 100%" from zero says nothing useful.
  double? get changeVsYesterday {
    if (yesterdayTotal <= Decimal.zero) return null;
    final diff = todayTotal - yesterdayTotal;
    return (Dec.div(diff, yesterdayTotal) * Decimal.fromInt(100)).toDouble();
  }
}

final dashboardProvider = StreamProvider.autoDispose<DashboardData>((ref) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final weekStart = today.subtract(const Duration(days: 6));
  final monthStart = DateTime(now.year, now.month);
  // One window wide enough for both the chart and the month figure.
  final from = weekStart.isBefore(monthStart) ? weekStart : monthStart;

  return ref.watch(billRepositoryProvider).watchBillsSince(from).map((bills) {
    final yesterday = today.subtract(const Duration(days: 1));
    final week = <DateTime, Decimal>{
      for (var i = 6; i >= 0; i--)
        today.subtract(Duration(days: i)): Decimal.zero,
    };

    var todayTotal = Decimal.zero;
    var todayCount = 0;
    var yesterdayTotal = Decimal.zero;
    var monthTotal = Decimal.zero;

    for (final b in bills) {
      final at = b.createdAt;
      final day = DateTime(at.year, at.month, at.day);

      if (week.containsKey(day)) week[day] = week[day]! + b.total;
      if (day == today) {
        todayTotal += b.total;
        todayCount++;
      } else if (day == yesterday) {
        yesterdayTotal += b.total;
      }
      if (at.year == now.year && at.month == now.month) monthTotal += b.total;
    }

    return DashboardData(
      todayTotal: todayTotal,
      todayCount: todayCount,
      yesterdayTotal: yesterdayTotal,
      monthTotal: monthTotal,
      week: [
        for (final e in week.entries) (day: e.key, total: e.value),
      ],
      recent: bills.take(3).toList(),
    );
  });
});

final lowStockCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final products =
      await ref.watch(productRepositoryProvider).watchActive().first;
  const inventory = InventoryService();
  return products.where((p) {
    if (!p.trackStock) return false;
    return inventory.isLowStock(
      currentBaseQuantity: p.currentBaseStock ?? Decimal.zero,
      minimumBaseQuantity: p.minimumBaseStock,
    );
  }).length;
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final settings = ref.watch(settingsProvider);
    final todaysOffer = ref.watch(preferencesProvider).todaysOffer;
    final lowStock = ref.watch(lowStockCountProvider).maybeWhen(
          data: (n) => n,
          orElse: () => 0,
        );

    return Scaffold(
      // No SafeArea at the top: the gradient runs behind the status bar,
      // which is what makes it read as a masthead and not a coloured strip.
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardProvider);
          ref.invalidate(lowStockCountProvider);
          ref.invalidate(customersWithBalancesProvider);
        },
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _Hero(
              greeting: _greeting(s),
              shopName:
                  settings.shopName.isEmpty ? s.appName : settings.shopName,
              lowStock: lowStock,
            ),

            const SizedBox(height: AppSpacing.lg),

            // The calculator is the reason the app is open, so it leads the
            // scrolling content with the only raised card on the screen.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
              child: _CalculatorCta(onTap: () => _pickProduct(context, ref)),
            ),
            const SizedBox(height: AppSpacing.md),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
              child: OutlinedButton.icon(
                onPressed: () => _push(context, const QuickCalculatorScreen()),
                icon: const Icon(Icons.bolt_outlined, size: 20),
                label: Text(s.quickCalcHint),
              ),
            ),

            if (lowStock > 0) ...[
              const SizedBox(height: AppSpacing.md),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.page),
                child: AppBanner(
                  icon: Icons.inventory_2_outlined,
                  tone: AppTone.warning,
                  title: s.itemsLow(lowStock),
                  subtitle: s.lowStockBannerHint,
                  onTap: () => _push(context, const RestockListScreen()),
                ),
              ),
            ],

            if (todaysOffer != null && todaysOffer.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.page),
                child: AppBanner(
                  icon: Icons.local_offer_outlined,
                  tone: AppTone.success,
                  title: s.todaysOffer,
                  subtitle: todaysOffer,
                  onTap: () => _push(context, const TodaysOfferScreen()),
                ),
              ),
            ],

            SectionHeader(title: s.quickActions),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
              child: _QuickActionGrid(
                actions: [
                  (
                    icon: Icons.shopping_basket_outlined,
                    label: s.bill,
                    tone: AppTone.brand,
                    screen: const CartScreen(),
                  ),
                  (
                    icon: Icons.menu_book_outlined,
                    label: s.khata,
                    tone: AppTone.danger,
                    screen: const KhataScreen(),
                  ),
                  (
                    icon: Icons.inventory_2_outlined,
                    label: s.products,
                    tone: AppTone.warning,
                    screen: const ProductListScreen(),
                  ),
                  (
                    icon: Icons.fact_check_outlined,
                    label: s.stock,
                    tone: AppTone.success,
                    screen: const StockScreen(),
                  ),
                  (
                    icon: Icons.insights_outlined,
                    label: s.reports,
                    tone: AppTone.brand,
                    screen: const ReportsScreen(),
                  ),
                  (
                    icon: Icons.local_shipping_outlined,
                    label: s.purchasesAndSuppliers,
                    tone: AppTone.neutral,
                    screen: const PurchasesScreen(),
                  ),
                  (
                    icon: Icons.account_balance_wallet_outlined,
                    label: s.expenses,
                    tone: AppTone.danger,
                    screen: const ExpensesScreen(),
                  ),
                  (
                    icon: Icons.storefront_outlined,
                    label: s.customerCorner,
                    tone: AppTone.success,
                    screen: const CustomerCornerScreen(),
                  ),
                ],
              ),
            ),

            const _WeekChartSection(),
            const _RecentActivitySection(),

            _ProductStrip(
              title: s.favourites,
              provider: favoriteProductsProvider,
              emptyHint: s.pick(
                'सामान को यहाँ जोड़ने के लिए उसे दबाकर रखें।',
                'Long-press a product to add it here.',
              ),
              onTap: (p) => _openCalculator(context, ref, p),
            ),

            _ProductStrip(
              title: s.recent,
              provider: recentProductsProvider,
              onTap: (p) => _openCalculator(context, ref, p),
            ),

            _EmptyCatalogueNote(
              onAdd: () => _push(context, const ProductListScreen()),
            ),

            const SizedBox(height: AppSpacing.xxl),
          ],
        ),
      ),
    );
  }

  static void _push(BuildContext context, Widget screen) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => screen),
      );

  String _greeting(AppStrings s) {
    final hour = DateTime.now().hour;
    if (hour < 12) return s.goodMorning;
    if (hour < 17) return s.goodAfternoon;
    return s.goodEvening;
  }

  Future<void> _pickProduct(BuildContext context, WidgetRef ref) async {
    final products = await ref.read(productRepositoryProvider).search('');
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, scrollController) => ListView.builder(
          controller: scrollController,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          itemCount: products.length,
          itemBuilder: (_, i) => ListTile(
            title: Text(products[i].name),
            subtitle: products[i].localName == null
                ? null
                : Text(products[i].localName!),
            trailing: TonePill(label: '₹${products[i].sellingPrice}'),
            onTap: () {
              Navigator.pop(sheetContext);
              _openCalculator(context, ref, products[i]);
            },
          ),
        ),
      ),
    );
  }

  void _openCalculator(BuildContext context, WidgetRef ref, Product product) {
    final registry = ref.read(unitRegistryProvider);
    final rate = product.rate(registry);

    ref.read(activeRateProvider.notifier).state = rate;
    ref.read(calculatorControllerProvider.notifier).clear();
    unawaited(ref.read(productRepositoryProvider).markUsed(product.id));

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CalculatorScreen(
          rate: rate,
          productName: product.name,
          product: product,
        ),
      ),
    );
  }
}

/// Gradient masthead running behind the status bar. Carries the shop
/// identity, today's takings as the screen's largest figure, and the three
/// counts a shopkeeper glances at between customers.
class _Hero extends ConsumerWidget {
  const _Hero({
    required this.greeting,
    required this.shopName,
    required this.lowStock,
  });

  final String greeting;
  final String shopName;
  final int lowStock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final topInset = MediaQuery.paddingOf(context).top;
    final data = ref.watch(dashboardProvider).valueOrNull;

    final khata = ref.watch(customersWithBalancesProvider).maybeWhen(
          data: (customers) {
            var total = Decimal.zero;
            for (final c in customers) {
              if (c.owes) total += c.balance;
            }
            return total;
          },
          orElse: () => null,
        );

    return GradientHeader(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.page,
        topInset + AppSpacing.lg,
        AppSpacing.page,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      greeting,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      shopName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: Image.asset(
                  'assets/branding/app_logo.png',
                  width: 32,
                  height: 32,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.storefront,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.xl),

          // Today's takings: the one number worth the biggest type on screen.
          Text(
            s.todaysSales.toUpperCase(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    data == null ? '—' : '₹${Dec.moneyString(data.todayTotal)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 42,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.6,
                      height: 1.05,
                    ),
                  ),
                ),
              ),
              if (data != null && data.changeVsYesterday != null) ...[
                const SizedBox(width: AppSpacing.md),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _ChangeChip(percent: data.changeVsYesterday!),
                ),
              ],
            ],
          ),

          const SizedBox(height: AppSpacing.lg),

          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  icon: Icons.receipt_long_outlined,
                  label: s.bill,
                  value: data == null ? '—' : '${data.todayCount}',
                  onTap: () => HomeScreen._push(
                    context,
                    const BillHistoryScreen(),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _MiniStat(
                  icon: Icons.account_balance_wallet_outlined,
                  label: s.khataDueTitle,
                  value: khata == null ? '—' : '₹${Dec.moneyString(khata)}',
                  onTap: () => HomeScreen._push(context, const KhataScreen()),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _MiniStat(
                  icon: Icons.inventory_2_outlined,
                  label: s.lowStock,
                  value: '$lowStock',
                  onTap: () => HomeScreen._push(
                    context,
                    const RestockListScreen(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Up/down percentage against yesterday, styled for the gradient it sits on.
class _ChangeChip extends StatelessWidget {
  const _ChangeChip({required this.percent});

  final double percent;

  @override
  Widget build(BuildContext context) {
    final up = percent >= 0;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: AppRadius.pill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
            size: 13,
            color: Colors.white,
          ),
          const SizedBox(width: 2),
          Text(
            '${percent.abs().toStringAsFixed(0)}%',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Translucent tile on the gradient — reads as glass rather than a white
/// block, which would fight the masthead.
class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: AppRadius.md,
        child: InkWell(
          borderRadius: AppRadius.md,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              borderRadius: AppRadius.md,
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
                const SizedBox(height: AppSpacing.sm),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _WeekChartSection extends ConsumerWidget {
  const _WeekChartSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final data = ref.watch(dashboardProvider).valueOrNull;
    if (data == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: s.last7Days,
          action: TonePill(
            label: '${s.thisMonth}  ₹${Dec.moneyString(data.monthTotal)}',
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: AppCard(child: _WeekChart(week: data.week)),
        ),
      ],
    );
  }
}

/// Seven bars, drawn by hand rather than pulled from a charting package —
/// one week of totals needs no dependency, and this keeps the app's look.
class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.week});

  final List<DayTotal> week;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    var max = Decimal.zero;
    for (final d in week) {
      if (d.total > max) max = d.total;
    }

    if (max <= Decimal.zero) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Center(
          child: Text(
            s.noSalesThisWeek,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }

    final today = week.last.day;

    return SizedBox(
      height: 156,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final point in week)
            Expanded(
              child: _Bar(
                fraction:
                    (Dec.div(point.total, max).toDouble()).clamp(0.0, 1.0),
                label: s.weekdayShort(point.day.weekday),
                amount: point.total,
                isToday: point.day == today,
              ),
            ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.fraction,
    required this.label,
    required this.amount,
    required this.isToday,
  });

  final double fraction;
  final String label;
  final Decimal amount;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final tone = context.tone;
    final barColor =
        isToday ? tone.content(AppTone.brand) : tone.surface(AppTone.brand);

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (amount > Decimal.zero)
          Text(
            Dec.moneyString(amount),
            maxLines: 1,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: isToday ? tone.content(AppTone.brand) : tone.faint,
            ),
          ),
        const SizedBox(height: 4),
        // A hairline minimum so an empty day still reads as a day, not a gap.
        Expanded(
          child: FractionallySizedBox(
            heightFactor: fraction < 0.02 ? 0.02 : fraction,
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(6),
                  bottom: Radius.circular(2),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
            color: isToday ? tone.content(AppTone.brand) : tone.muted,
          ),
        ),
      ],
    );
  }
}

class _RecentActivitySection extends ConsumerWidget {
  const _RecentActivitySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final recent = ref.watch(dashboardProvider).valueOrNull?.recent;
    if (recent == null || recent.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: s.recentActivity,
          action: TextButton(
            onPressed: () =>
                HomeScreen._push(context, const BillHistoryScreen()),
            child: Text(s.viewAll),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: AppRowGroup(
            children: [
              for (final bill in recent)
                AppListRow(
                  icon: Icons.receipt_long_outlined,
                  title: bill.billNumber,
                  subtitle: '${_time(bill.createdAt)}  ·  '
                      '${s.paymentMethodLabel(bill.paymentMethod)}',
                  trailing: Text(
                    '₹${Dec.moneyString(bill.total)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  onTap: () =>
                      HomeScreen._push(context, const BillHistoryScreen()),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _time(DateTime dt) => '${dt.hour.toString().padLeft(2, '0')}:'
      '${dt.minute.toString().padLeft(2, '0')}';
}

/// The app's primary action, styled as the one card that clearly leads.
class _CalculatorCta extends StatelessWidget {
  const _CalculatorCta({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;

    return AppCard(
      raised: true,
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          const ToneIcon(
            icon: Icons.calculate_rounded,
            tone: AppTone.brand,
            size: 28,
            padding: AppSpacing.lg,
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.amountToQuantity,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  s.selectProduct,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          Icon(Icons.arrow_forward_rounded, color: context.tone.faint),
        ],
      ),
    );
  }
}

typedef _Action = ({
  IconData icon,
  String label,
  AppTone tone,
  Widget screen,
});

class _QuickActionGrid extends StatelessWidget {
  const _QuickActionGrid({required this.actions});

  final List<_Action> actions;

  @override
  Widget build(BuildContext context) => GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,
        childAspectRatio: 0.78,
        children: [
          for (final a in actions)
            _QuickAction(
              icon: a.icon,
              label: a.label,
              tone: a.tone,
              onTap: () => HomeScreen._push(context, a.screen),
            ),
        ],
      );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.tone,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final AppTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: AppRadius.md,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ToneIcon(icon: icon, tone: tone),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).textTheme.titleMedium?.color,
                    ),
              ),
            ),
          ],
        ),
      );
}

class _ProductStrip extends ConsumerWidget {
  const _ProductStrip({
    required this.title,
    required this.provider,
    required this.onTap,
    this.emptyHint,
  });

  final String title;
  final ProviderListenable<AsyncValue<List<Product>>> provider;
  final ValueChanged<Product> onTap;
  final String? emptyHint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(provider).maybeWhen(
          data: (products) {
            if (products.isEmpty && emptyHint == null) {
              return const SizedBox.shrink();
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(title: title),
                if (products.isEmpty)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.page),
                    child: Text(
                      emptyHint!,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                else
                  SizedBox(
                    // Scales with the user's text size. A fixed height clips
                    // the price line entirely at Extra Large, which is exactly
                    // the setting an older shopkeeper turns on.
                    height: 104 * MediaQuery.textScalerOf(context).scale(1),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.page,
                      ),
                      itemCount: products.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: AppSpacing.md),
                      itemBuilder: (_, i) => _ProductCard(
                        product: products[i],
                        onTap: () => onTap(products[i]),
                      ),
                    ),
                  ),
              ],
            );
          },
          orElse: () => const SizedBox.shrink(),
        );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 142,
        child: AppCard(
          onTap: onTap,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              TonePill(label: '₹${product.sellingPrice}'),
            ],
          ),
        ),
      );
}

/// Shown only while the shop has no catalogue at all — the one moment Home
/// has nothing useful to offer.
class _EmptyCatalogueNote extends ConsumerWidget {
  const _EmptyCatalogueNote({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;

    return ref.watch(allProductsProvider).maybeWhen(
          data: (products) => products.isEmpty
              ? Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xl),
                  child: AppEmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: s.noProducts,
                    hint: s.noProductsHint,
                    action: FilledButton.icon(
                      onPressed: onAdd,
                      icon: const Icon(Icons.add),
                      label: Text(s.newProduct),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
          orElse: () => const SizedBox.shrink(),
        );
  }
}
