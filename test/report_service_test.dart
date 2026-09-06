import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pramod_kirana_sahayak/features/billing/domain/billing_service.dart';
import 'package:pramod_kirana_sahayak/features/reports/domain/report_service.dart';

Decimal d(String s) => Decimal.parse(s);

void main() {
  const service = ReportService();
  final now = DateTime(2026, 9, 3, 14, 30);

  SaleRecord sale(
    String total, {
    PaymentMethod method = PaymentMethod.cash,
    int daysAgo = 0,
    bool voided = false,
  }) =>
      SaleRecord(
        total: d(total),
        paymentMethod: method,
        occurredAt: now.subtract(Duration(days: daysAgo)),
        isVoided: voided,
      );

  ExpenseRecord expense(String amount, String category, {int daysAgo = 0}) =>
      ExpenseRecord(
        amount: d(amount),
        category: category,
        occurredAt: now.subtract(Duration(days: daysAgo)),
      );

  group('report ranges', () {
    test('today covers midnight to midnight, half-open', () {
      final range = ReportRange.today(now);

      expect(range.contains(DateTime(2026, 9, 3, 0, 0)), isTrue);
      expect(range.contains(DateTime(2026, 9, 3, 23, 59, 59)), isTrue);
      // Midnight of the next day belongs to tomorrow, not today.
      expect(range.contains(DateTime(2026, 9, 4, 0, 0)), isFalse);
      expect(range.contains(DateTime(2026, 9, 2, 23, 59)), isFalse);
      expect(range.dayCount, 1);
    });

    test('yesterday and today do not overlap', () {
      final yesterday = ReportRange.yesterday(now);
      final today = ReportRange.today(now);

      expect(yesterday.end, today.start);
      final boundary = DateTime(2026, 9, 3);
      expect(yesterday.contains(boundary), isFalse);
      expect(today.contains(boundary), isTrue);
    });

    test('7 days includes today, so it spans 7 calendar days', () {
      final range = ReportRange.lastDays(7, now);
      expect(range.dayCount, 7);
      expect(range.contains(now), isTrue);
      expect(range.contains(now.subtract(const Duration(days: 6))), isTrue);
      expect(range.contains(now.subtract(const Duration(days: 7))), isFalse);
    });

    test('a custom range includes the whole end day', () {
      final range =
          ReportRange.custom(DateTime(2026, 9, 1), DateTime(2026, 9, 3));
      expect(range.contains(DateTime(2026, 9, 3, 23, 0)), isTrue);
      expect(range.dayCount, 3);
    });
  });

  group('sales summary', () {
    test('splits takings by payment method', () {
      final summary = service.summarise(
        range: ReportRange.today(now),
        sales: [
          sale('100'),
          sale('250', method: PaymentMethod.upi),
          sale('80', method: PaymentMethod.khata),
          sale('20'),
        ],
        expenses: const [],
      );

      expect(summary.totalSales, d('450.00'));
      expect(summary.cashSales, d('120.00'));
      expect(summary.upiSales, d('250.00'));
      expect(summary.khataSales, d('80.00'));
      expect(summary.billCount, 4);
    });

    test('a voided bill is excluded from totals and from the bill count', () {
      final summary = service.summarise(
        range: ReportRange.today(now),
        sales: [sale('100'), sale('500', voided: true)],
        expenses: const [],
      );

      expect(summary.totalSales, d('100.00'));
      expect(summary.billCount, 1);
      // The average must not be dragged by a bill that never happened.
      expect(summary.averageBill, d('100.00'));
    });

    test('sales outside the range are ignored', () {
      final summary = service.summarise(
        range: ReportRange.today(now),
        sales: [sale('100'), sale('900', daysAgo: 3)],
        expenses: const [],
      );

      expect(summary.totalSales, d('100.00'));
    });

    test('average bill divides exactly, not by float', () {
      final summary = service.summarise(
        range: ReportRange.today(now),
        sales: [sale('100'), sale('100'), sale('100')],
        expenses: const [],
      );
      expect(summary.averageBill, d('100.00'));
    });

    test('an empty period reports zeros rather than dividing by zero', () {
      final summary = service.summarise(
        range: ReportRange.today(now),
        sales: const [],
        expenses: const [],
      );

      expect(summary.totalSales, Decimal.zero);
      expect(summary.billCount, 0);
      expect(summary.averageBill, Decimal.zero);
    });

    test('net cash flow is sales minus expenses, and is not called profit', () {
      final summary = service.summarise(
        range: ReportRange.today(now),
        sales: [sale('7850')],
        expenses: [expense('650', 'Transport')],
      );

      expect(summary.expenses, d('650.00'));
      expect(summary.netCashFlow, d('7200.00'));
    });
  });

  group('top products', () {
    SoldItemRecord item(
      String name,
      String qty,
      String total, {
      int daysAgo = 0,
    }) =>
        SoldItemRecord(
          productId: name,
          productName: name,
          baseQuantity: d(qty),
          lineTotal: d(total),
          occurredAt: now.subtract(Duration(days: daysAgo)),
        );

    test('groups repeat sales of the same product', () {
      final top = service.topProducts(
        [
          item('Sugar', '1000', '70'),
          item('Sugar', '500', '35'),
          item('Rice', '2000', '120'),
        ],
        ReportRange.today(now),
      );

      expect(top.first.productName, 'Rice');
      expect(top[1].productName, 'Sugar');
      expect(top[1].revenue, d('105'));
      expect(top[1].baseQuantity, d('1500'));
      expect(top[1].timesSold, 2);
    });

    test('can rank by quantity instead of revenue', () {
      final top = service.topProducts(
        [
          item('Sugar', '5000', '350'),
          item('Saffron', '10', '900'),
        ],
        ReportRange.today(now),
        byQuantity: true,
      );

      expect(top.first.productName, 'Sugar');
    });

    test('respects the limit', () {
      final top = service.topProducts(
        [
          for (var i = 0; i < 20; i++) item('P$i', '1', '${i + 1}'),
        ],
        ReportRange.today(now),
        limit: 5,
      );
      expect(top.length, 5);
    });
  });

  group('expense breakdown', () {
    test('totals per category, largest first', () {
      final breakdown = service.expensesByCategory(
        [
          expense('200', 'Transport'),
          expense('100', 'Tea/Food'),
          expense('450', 'Transport'),
          expense('300', 'Rent'),
        ],
        ReportRange.today(now),
      );

      expect(breakdown.first.category, 'Transport');
      expect(breakdown.first.amount, d('650.00'));
      expect(breakdown[1].category, 'Rent');
      expect(breakdown.length, 3);
    });
  });

  group('daily series', () {
    test('emits one point per day, including days with no sales', () {
      final points = service.dailySales(
        [sale('100'), sale('200', daysAgo: 2)],
        ReportRange.lastDays(3, now),
      );

      expect(points.length, 3);
      expect(points[0].value, d('200')); // two days ago
      expect(points[1].value, Decimal.zero); // the quiet day, still shown
      expect(points[2].value, d('100')); // today
    });

    test('same-day sales are added together', () {
      final points = service.dailySales(
        [sale('100'), sale('50'), sale('25')],
        ReportRange.today(now),
      );

      expect(points.length, 1);
      expect(points.first.value, d('175'));
    });

    test('voided bills do not appear in the series', () {
      final points = service.dailySales(
        [sale('100'), sale('9999', voided: true)],
        ReportRange.today(now),
      );
      expect(points.first.value, d('100'));
    });
  });
}
