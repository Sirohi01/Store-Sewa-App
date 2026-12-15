import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

import '../../../core/utils/decimal_x.dart';
import '../../../database/app_database.dart';
import '../../billing/data/bill_payment.dart';
import '../domain/report_service.dart';

/// Feeds the pure [ReportService] with records from SQLite.
///
/// Aggregation happens in Dart over `Decimal`, not in SQL. The money columns
/// are TEXT precisely so exact values survive storage; a `SUM()` over them
/// would make SQLite coerce every row to a float and reintroduce the rounding
/// error the schema was designed to avoid. Filtering is still done in SQL, so
/// only the rows inside the range are ever loaded.
class ReportRepository {
  const ReportRepository(this._db);

  final AppDatabase _db;

  Future<List<SaleRecord>> sales(ReportRange range) async {
    final rows = await (_db.select(_db.bills)
          ..where(
            (b) =>
                b.createdAt.isBiggerOrEqualValue(range.start) &
                b.createdAt.isSmallerThanValue(range.end),
          ))
        .get();

    return [
      for (final b in rows)
        SaleRecord(
          total: b.total,
          paymentMethod: b.method,
          payment: b.payment,
          occurredAt: b.createdAt,
          isVoided: b.isVoided,
        ),
    ];
  }

  Future<List<SoldItemRecord>> soldItems(ReportRange range) async {
    final query = _db.select(_db.billItems).join([
      innerJoin(_db.bills, _db.bills.id.equalsExp(_db.billItems.billId)),
    ])
      ..where(
        _db.bills.createdAt.isBiggerOrEqualValue(range.start) &
            _db.bills.createdAt.isSmallerThanValue(range.end) &
            _db.bills.isVoided.equals(false),
      )
      ..orderBy([OrderingTerm.asc(_db.billItems.position)]);

    final itemsByBill = <DbBill, List<DbBillItem>>{};
    for (final row in await query.get()) {
      itemsByBill
          .putIfAbsent(row.readTable(_db.bills), () => [])
          .add(row.readTable(_db.billItems));
    }

    final result = <SoldItemRecord>[];
    for (final MapEntry(key: bill, value: items) in itemsByBill.entries) {
      final lineSum =
          items.fold(Decimal.zero, (sum, item) => sum + item.lineTotal);
      var runningLineTotal = Decimal.zero;
      var allocated = Decimal.zero;
      for (final item in items) {
        runningLineTotal += item.lineTotal;
        final taxable = lineSum == Decimal.zero
            ? Decimal.zero
            : Dec.money(Dec.div(bill.taxableValue * runningLineTotal, lineSum));
        final cost = item.costPerBase;
        result.add(SoldItemRecord(
          productId: item.productId,
          productName: item.productName,
          baseQuantity: item.baseQuantity,
          lineTotal: item.lineTotal,
          taxableRevenue: taxable - allocated,
          occurredAt: bill.createdAt,
          costTotal: cost == null ? null : cost * item.baseQuantity,
        ));
        allocated = taxable;
      }
    }
    return result;
  }

  Future<List<ExpenseRecord>> expenses(ReportRange range) async {
    final rows = await (_db.select(_db.expenses)
          ..where(
            (e) =>
                e.occurredAt.isBiggerOrEqualValue(range.start) &
                e.occurredAt.isSmallerThanValue(range.end),
          ))
        .get();

    return [
      for (final e in rows)
        ExpenseRecord(
          amount: e.amount,
          category: e.category,
          occurredAt: e.occurredAt,
        ),
    ];
  }

  /// Customers ranked by what they spent in the range.
  ///
  /// Walk-in sales have no customer attached and are simply left out — a
  /// bucket called "unknown" at the top of the list tells nobody anything.
  Future<List<CustomerSales>> topCustomers(
    ReportRange range, {
    int limit = 10,
  }) async {
    final query = _db.select(_db.bills).join([
      innerJoin(
        _db.customers,
        _db.customers.id.equalsExp(_db.bills.customerId),
      ),
    ])
      ..where(
        _db.bills.createdAt.isBiggerOrEqualValue(range.start) &
            _db.bills.createdAt.isSmallerThanValue(range.end) &
            _db.bills.isVoided.equals(false),
      );

    final grouped = <String, ({Decimal spent, int count})>{};
    for (final row in await query.get()) {
      final bill = row.readTable(_db.bills);
      final customer = row.readTable(_db.customers);
      final existing = grouped[customer.name];
      grouped[customer.name] = existing == null
          ? (spent: bill.total, count: 1)
          : (spent: existing.spent + bill.total, count: existing.count + 1);
    }

    final list = [
      for (final e in grouped.entries)
        CustomerSales(
          name: e.key,
          spent: e.value.spent,
          billCount: e.value.count,
        ),
    ]..sort((a, b) => b.spent.compareTo(a.spent));

    return list.take(limit).toList();
  }

  /// Everything one report screen needs, in three queries rather than three
  /// round trips per widget rebuild.
  Future<ReportBundle> bundle(ReportRange range) async {
    final results = await Future.wait([
      sales(range),
      soldItems(range),
      expenses(range),
    ]);

    return ReportBundle(
      range: range,
      sales: results[0] as List<SaleRecord>,
      items: results[1] as List<SoldItemRecord>,
      expenses: results[2] as List<ExpenseRecord>,
    );
  }
}

class CustomerSales {
  const CustomerSales({
    required this.name,
    required this.spent,
    required this.billCount,
  });

  final String name;
  final Decimal spent;
  final int billCount;
}

class ReportBundle {
  const ReportBundle({
    required this.range,
    required this.sales,
    required this.items,
    required this.expenses,
  });

  final ReportRange range;
  final List<SaleRecord> sales;
  final List<SoldItemRecord> items;
  final List<ExpenseRecord> expenses;

  static const _service = ReportService();

  SalesSummary get summary =>
      _service.summarise(range: range, sales: sales, expenses: expenses);

  List<ProductSales> get topProducts => _service.topProducts(items, range);

  List<({String category, Decimal amount})> get expenseBreakdown =>
      _service.expensesByCategory(expenses, range);

  List<DailyPoint> get daily => _service.dailySales(sales, range);

  List<HourlyPoint> get hourly => _service.hourlySales(sales, range);

  EstimatedMargin get estimatedMargin => _service.estimatedMargin(items, range);
}
