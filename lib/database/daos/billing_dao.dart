import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/catalog_tables.dart';
import '../tables/transaction_tables.dart';

part 'billing_dao.g.dart';

@DriftAccessor(
  tables: [Bills, BillItems, HeldBills, KhataEntries, StockMovements, Products],
)
class BillingDao extends DatabaseAccessor<AppDatabase> with _$BillingDaoMixin {
  BillingDao(super.db);
  Future<void> saveBill({
    required BillsCompanion bill,
    required List<BillItemsCompanion> items,
    List<StockMovementsCompanion> stockMovements = const [],
    KhataEntriesCompanion? khataEntry,
    required DateTime now,
  }) async {
    await transaction(() async {
      await into(bills).insert(bill);
      await batch((b) => b.insertAll(billItems, items));

      if (stockMovements.isNotEmpty) {
        await batch((b) => b.insertAll(this.stockMovements, stockMovements));
        for (final m in stockMovements) {
          await _applyCachedStockDelta(
            m.productId.value,
            m.signedBaseQuantity.value,
          );
        }
      }

      if (khataEntry != null) {
        await into(khataEntries).insert(khataEntry);
      }

      for (final item in items) {
        final productId = item.productId.value;
        if (productId != null) {
          await (update(products)..where((p) => p.id.equals(productId)))
              .write(ProductsCompanion(lastUsedAt: Value(now)));
        }
      }
    });
  }

  Future<void> _applyCachedStockDelta(String productId, Decimal delta) async {
    final product = await (select(products)
          ..where((p) => p.id.equals(productId)))
        .getSingleOrNull();
    if (product == null || !product.trackStock) return;

    final current = product.currentBaseStock ?? Decimal.zero;
    await (update(products)..where((p) => p.id.equals(productId)))
        .write(ProductsCompanion(currentBaseStock: Value(current + delta)));
  }

  /// The day's sequence number for `nextBillNumber`. Counts voided bills too,
  /// so a number is never reused after a void.
  Future<int> billCountForDay(DateTime day) async {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));

    final rows = await (select(bills)
          ..where(
            (b) =>
                b.createdAt.isBiggerOrEqualValue(start) &
                b.createdAt.isSmallerThanValue(end),
          ))
        .get();

    return rows.length;
  }

  /// Every bill from [from] onwards, unbounded.
  ///
  /// Deliberately not [watchBills]: that caps at 100 rows, and a busy shop's
  /// month can exceed it — which would silently understate a dashboard total
  /// rather than just shortening a list.
  Stream<List<DbBill>> watchBillsSince(DateTime from) => (select(bills)
        ..where(
          (b) =>
              b.isVoided.equals(false) & b.createdAt.isBiggerOrEqualValue(from),
        )
        ..orderBy([
          (b) => OrderingTerm(expression: b.createdAt, mode: OrderingMode.desc),
        ]))
      .watch();

  Stream<List<DbBill>> watchBills({
    DateTime? from,
    DateTime? to,
    int limit = 100,
  }) {
    final query = select(bills)
      ..where((b) => b.isVoided.equals(false))
      ..orderBy([
        (b) => OrderingTerm(expression: b.createdAt, mode: OrderingMode.desc),
      ])
      ..limit(limit);

    if (from != null) {
      query.where((b) => b.createdAt.isBiggerOrEqualValue(from));
    }
    if (to != null) {
      query.where((b) => b.createdAt.isSmallerThanValue(to));
    }
    return query.watch();
  }

  Future<List<DbBillItem>> itemsFor(String billId) => (select(billItems)
        ..where((i) => i.billId.equals(billId))
        ..orderBy([(i) => OrderingTerm(expression: i.position)]))
      .get();

  Future<DbBill?> findById(String id) =>
      (select(bills)..where((b) => b.id.equals(id))).getSingleOrNull();

  Future<List<DbBill>> activeReturnsFor(String billId) => (select(bills)
        ..where(
            (b) => b.returnOfBillId.equals(billId) & b.isVoided.equals(false)))
      .get();

  Future<DbBill?> findByNumber(String billNumber) =>
      (select(bills)..where((b) => b.billNumber.equals(billNumber)))
          .getSingleOrNull();

  /// Voids rather than deletes, and reverses the stock in the same transaction.
  Future<void> voidBill(String billId, DateTime now) async {
    await transaction(() async {
      final movements = await (select(stockMovements)
            ..where((m) => m.reference.equals(billId)))
          .get();

      for (final m in movements) {
        await _applyCachedStockDelta(m.productId, -m.signedBaseQuantity);
      }

      await (update(bills)..where((b) => b.id.equals(billId)))
          .write(const BillsCompanion(isVoided: Value(true)));
    });
  }

  // --- Held bills ---

  Stream<List<DbHeldBill>> watchHeldBills() => (select(heldBills)
        ..orderBy([
          (h) => OrderingTerm(expression: h.heldAt, mode: OrderingMode.desc),
        ]))
      .watch();

  Future<void> holdBill(HeldBillsCompanion held) =>
      into(heldBills).insertOnConflictUpdate(held);

  Future<void> releaseHeldBill(String id) =>
      (delete(heldBills)..where((h) => h.id.equals(id))).go();
}
