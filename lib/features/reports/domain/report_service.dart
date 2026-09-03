import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';
import '../../billing/domain/billing_service.dart';

/// A named date window. Ranges are half-open [start, end) so a bill created at
/// 23:59:59.999 on the last day is included and midnight of the next day is
/// not — the off-by-one that quietly double-counts a day's sales.
class ReportRange {
  const ReportRange({required this.start, required this.end, required this.label});

  final DateTime start;
  final DateTime end;
  final String label;

  static DateTime _startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

  factory ReportRange.today([DateTime? now]) {
    final today = _startOfDay(now ?? DateTime.now());
    return ReportRange(
      start: today,
      end: today.add(const Duration(days: 1)),
      label: 'Today',
    );
  }

  factory ReportRange.yesterday([DateTime? now]) {
    final today = _startOfDay(now ?? DateTime.now());
    return ReportRange(
      start: today.subtract(const Duration(days: 1)),
      end: today,
      label: 'Yesterday',
    );
  }

  /// Last [days] days including today.
  factory ReportRange.lastDays(int days, [DateTime? now]) {
    final today = _startOfDay(now ?? DateTime.now());
    return ReportRange(
      start: today.subtract(Duration(days: days - 1)),
      end: today.add(const Duration(days: 1)),
      label: '$days days',
    );
  }

  factory ReportRange.custom(DateTime from, DateTime to) => ReportRange(
        start: _startOfDay(from),
        end: _startOfDay(to).add(const Duration(days: 1)),
        label: 'Custom',
      );

  bool contains(DateTime moment) =>
      !moment.isBefore(start) && moment.isBefore(end);

  int get dayCount => end.difference(start).inDays;
}

/// One sale, reduced to what reporting needs.
class SaleRecord {
  const SaleRecord({
    required this.total,
    required this.paymentMethod,
    required this.occurredAt,
    this.isVoided = false,
  });

  final Decimal total;
  final PaymentMethod paymentMethod;
  final DateTime occurredAt;
  final bool isVoided;
}

class SoldItemRecord {
  const SoldItemRecord({
    required this.productId,
    required this.productName,
    required this.baseQuantity,
    required this.lineTotal,
    required this.occurredAt,
  });

  final String? productId;
  final String productName;
  final Decimal baseQuantity;
  final Decimal lineTotal;
  final DateTime occurredAt;
}

class ExpenseRecord {
  const ExpenseRecord({
    required this.amount,
    required this.category,
    required this.occurredAt,
  });

  final Decimal amount;
  final String category;
  final DateTime occurredAt;
}

class SalesSummary {
  const SalesSummary({
    required this.range,
    required this.totalSales,
    required this.billCount,
    required this.cashSales,
    required this.upiSales,
    required this.khataSales,
    required this.otherSales,
    required this.expenses,
    required this.averageBill,
  });

  final ReportRange range;
  final Decimal totalSales;
  final int billCount;
  final Decimal cashSales;
  final Decimal upiSales;
  final Decimal khataSales;
  final Decimal otherSales;
  final Decimal expenses;
  final Decimal averageBill;

  /// Sales minus expenses. Deliberately **not** called profit: without a
  /// purchase price on every product this is cash movement, not margin.
  /// Labelling it profit would flatter the number and mislead the shopkeeper.
  Decimal get netCashFlow => Dec.money(totalSales - expenses);
}

class ProductSales {
  const ProductSales({
    required this.productName,
    required this.baseQuantity,
    required this.revenue,
    required this.timesSold,
  });

  final String productName;
  final Decimal baseQuantity;
  final Decimal revenue;
  final int timesSold;
}

class DailyPoint {
  const DailyPoint({required this.day, required this.value});

  final DateTime day;
  final Decimal value;
}

/// Pure aggregation. Takes plain records, returns plain summaries — no
/// database, no widgets, so every figure on the reports screen is testable.
class ReportService {
  const ReportService();

  SalesSummary summarise({
    required ReportRange range,
    required List<SaleRecord> sales,
    required List<ExpenseRecord> expenses,
  }) {
    var total = Decimal.zero;
    var cash = Decimal.zero;
    var upi = Decimal.zero;
    var khata = Decimal.zero;
    var other = Decimal.zero;
    var count = 0;

    for (final s in sales) {
      // A voided bill never happened. Counting it would inflate both the
      // day's takings and the average bill value.
      if (s.isVoided || !range.contains(s.occurredAt)) continue;

      total += s.total;
      count++;

      switch (s.paymentMethod) {
        case PaymentMethod.cash:
          cash += s.total;
        case PaymentMethod.upi:
          upi += s.total;
        case PaymentMethod.khata:
          khata += s.total;
        case PaymentMethod.other:
          other += s.total;
      }
    }

    var expenseTotal = Decimal.zero;
    for (final e in expenses) {
      if (range.contains(e.occurredAt)) expenseTotal += e.amount;
    }

    return SalesSummary(
      range: range,
      totalSales: Dec.money(total),
      billCount: count,
      cashSales: Dec.money(cash),
      upiSales: Dec.money(upi),
      khataSales: Dec.money(khata),
      otherSales: Dec.money(other),
      expenses: Dec.money(expenseTotal),
      averageBill:
          count == 0 ? Decimal.zero : Dec.money(Dec.div(total, Decimal.fromInt(count))),
    );
  }

  /// Products ranked by revenue. Quantity is summed in base units, so a
  /// product sold sometimes by weight and sometimes loose still totals
  /// correctly instead of adding kilograms to grams.
  List<ProductSales> topProducts(
    List<SoldItemRecord> items,
    ReportRange range, {
    int limit = 10,
    bool byQuantity = false,
  }) {
    final grouped = <String, ProductSales>{};

    for (final item in items) {
      if (!range.contains(item.occurredAt)) continue;

      final existing = grouped[item.productName];
      grouped[item.productName] = existing == null
          ? ProductSales(
              productName: item.productName,
              baseQuantity: item.baseQuantity,
              revenue: item.lineTotal,
              timesSold: 1,
            )
          : ProductSales(
              productName: item.productName,
              baseQuantity: existing.baseQuantity + item.baseQuantity,
              revenue: existing.revenue + item.lineTotal,
              timesSold: existing.timesSold + 1,
            );
    }

    final list = grouped.values.toList()
      ..sort((a, b) => byQuantity
          ? b.baseQuantity.compareTo(a.baseQuantity)
          : b.revenue.compareTo(a.revenue),);

    return list.take(limit).toList();
  }

  /// Expense totals per category, largest first.
  List<({String category, Decimal amount})> expensesByCategory(
    List<ExpenseRecord> expenses,
    ReportRange range,
  ) {
    final grouped = <String, Decimal>{};
    for (final e in expenses) {
      if (!range.contains(e.occurredAt)) continue;
      grouped.update(e.category, (v) => v + e.amount, ifAbsent: () => e.amount);
    }

    final list = [
      for (final entry in grouped.entries)
        (category: entry.key, amount: Dec.money(entry.value)),
    ]..sort((a, b) => b.amount.compareTo(a.amount));

    return list;
  }

  /// One point per day across the range, including days with no sales.
  ///
  /// Skipping empty days would make a quiet Tuesday invisible and turn the
  /// chart into a lie about which days the shop is busy.
  List<DailyPoint> dailySales(List<SaleRecord> sales, ReportRange range) {
    final byDay = <String, Decimal>{};

    for (final s in sales) {
      if (s.isVoided || !range.contains(s.occurredAt)) continue;
      final key = _dayKey(s.occurredAt);
      byDay.update(key, (v) => v + s.total, ifAbsent: () => s.total);
    }

    return [
      for (var i = 0; i < range.dayCount; i++)
        () {
          final day = range.start.add(Duration(days: i));
          return DailyPoint(
            day: day,
            value: byDay[_dayKey(day)] ?? Decimal.zero,
          );
        }(),
    ];
  }

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
