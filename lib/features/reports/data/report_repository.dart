import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

import '../../../core/utils/decimal_x.dart';
import '../../../database/app_database.dart';
import '../../billing/domain/billing_service.dart';
import '../../calculator/domain/units.dart';
import '../domain/report_service.dart';

/// Feeds the pure [ReportService] with records from SQLite.
///
/// Aggregation happens in Dart over `Decimal`, not in SQL. The money columns
/// are TEXT precisely so exact values survive storage; a `SUM()` over them
/// would make SQLite coerce every row to a float and reintroduce the rounding
/// error the schema was designed to avoid. Filtering is still done in SQL, so
/// only the rows inside the range are ever loaded.
class ReportRepository {
  const ReportRepository(this._db, {required this.registry});

  final AppDatabase _db;

  /// Needed to convert a product's purchase price (per its price unit) into
  /// a cost per base unit, so it can be compared against a bill line's
  /// quantity — which is always stored in base units.
  final UnitRegistry registry;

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
          paymentMethod: PaymentMethod.values.firstWhere(
            (m) => m.name == b.paymentMethod,
            orElse: () => PaymentMethod.other,
          ),
          occurredAt: b.createdAt,
          isVoided: b.isVoided,
        ),
    ];
  }

  /// Sold items joined to their bill, so each line carries the bill's date and
  /// voided bills can be excluded. Also left-joined to the product's *current*
  /// record so an estimated cost can be attached — see [SoldItemRecord.costTotal].
  Future<List<SoldItemRecord>> soldItems(ReportRange range) async {
    final query = _db.select(_db.billItems).join([
      innerJoin(_db.bills, _db.bills.id.equalsExp(_db.billItems.billId)),
      leftOuterJoin(
        _db.products,
        _db.products.id.equalsExp(_db.billItems.productId),
      ),
    ])
      ..where(
        _db.bills.createdAt.isBiggerOrEqualValue(range.start) &
            _db.bills.createdAt.isSmallerThanValue(range.end) &
            _db.bills.isVoided.equals(false),
      );

    final rows = await query.get();

    return [
      for (final row in rows)
        () {
          final item = row.readTable(_db.billItems);
          final bill = row.readTable(_db.bills);
          final product = row.readTableOrNull(_db.products);

          Decimal? costTotal;
          final purchasePrice = product?.purchasePrice;
          if (purchasePrice != null) {
            final priceUnit = registry.lookup(product!.priceUnitId);
            if (priceUnit != null) {
              final costPerBase = Dec.div(purchasePrice, priceUnit.factor);
              costTotal = Dec.money(costPerBase * item.baseQuantity);
            }
          }

          return SoldItemRecord(
            productId: item.productId,
            productName: item.productName,
            baseQuantity: item.baseQuantity,
            lineTotal: item.lineTotal,
            occurredAt: bill.createdAt,
            costTotal: costTotal,
          );
        }(),
    ];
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
