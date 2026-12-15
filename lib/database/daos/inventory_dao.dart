import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

import '../../features/inventory/domain/inventory_service.dart';
import '../app_database.dart';
import '../tables/catalog_tables.dart';
import '../tables/transaction_tables.dart';

part 'inventory_dao.g.dart';

@DriftAccessor(
  tables: [StockMovements, Products, Expenses, CashClosings, ExpiryBatches],
)
class InventoryDao extends DatabaseAccessor<AppDatabase>
    with _$InventoryDaoMixin {
  InventoryDao(super.db);

  Future<void> record(StockMovementsCompanion movement) async {
    await transaction(() async {
      await into(stockMovements).insert(movement);

      final product = await (select(products)
            ..where((p) => p.id.equals(movement.productId.value)))
          .getSingleOrNull();
      if (product == null || !product.trackStock) return;

      final current = product.currentBaseStock ?? Decimal.zero;
      await (update(products)..where((p) => p.id.equals(product.id))).write(
        ProductsCompanion(
          currentBaseStock: Value(current + movement.signedBaseQuantity.value),
        ),
      );
    });
  }

  Stream<List<DbStockMovement>> watchMovements(
    String productId, {
    int limit = 100,
  }) =>
      (select(stockMovements)
            ..where((m) => m.productId.equals(productId))
            ..orderBy([
              (m) => OrderingTerm(
                    expression: m.occurredAt,
                    mode: OrderingMode.desc,
                  ),
            ])
            ..limit(limit))
          .watch();
  Future<Decimal> recomputeStock(String productId) async {
    final rows = await (select(stockMovements)
          ..where((m) => m.productId.equals(productId)))
        .get();

    var total = Decimal.zero;
    for (final r in rows) {
      total += r.signedBaseQuantity;
    }
    return total;
  }

  Future<int> reconcileAllCachedStock() async {
    final tracked =
        await (select(products)..where((p) => p.trackStock.equals(true))).get();

    var repaired = 0;
    await transaction(() async {
      for (final p in tracked) {
        final actual = await recomputeStock(p.id);
        if ((p.currentBaseStock ?? Decimal.zero) != actual) {
          await (update(products)..where((row) => row.id.equals(p.id)))
              .write(ProductsCompanion(currentBaseStock: Value(actual)));
          repaired++;
        }
      }
    });
    return repaired;
  }

  Stream<List<DbProduct>> watchLowStock() {
    return (select(products)
          ..where(
            (p) =>
                p.trackStock.equals(true) &
                p.isActive.equals(true) &
                p.minimumBaseStock.isNotNull(),
          ))
        .watch()
        .map(
          (rows) => rows
              .where(
                (p) => const InventoryService().isLowStock(
                  currentBaseQuantity: p.currentBaseStock ?? Decimal.zero,
                  minimumBaseQuantity: p.minimumBaseStock,
                ),
              )
              .toList(),
        );
  }

  Stream<List<({DbExpiryBatch batch, DbProduct product})>> watchExpiryStock() =>
      (select(expiryBatches).join([
        innerJoin(products, products.id.equalsExp(expiryBatches.productId)),
      ])
            ..where(products.isActive.equals(true))
            ..orderBy([OrderingTerm.asc(expiryBatches.expiresOn)]))
          .watch()
          .map((rows) => [
                for (final row in rows)
                  (
                    batch: row.readTable(expiryBatches),
                    product: row.readTable(products)
                  ),
              ]);

  Future<void> removeExpiryBatch(String id) =>
      (delete(expiryBatches)..where((batch) => batch.id.equals(id))).go();

  Future<void> addExpiryBatch(ExpiryBatchesCompanion batch) =>
      into(expiryBatches).insert(batch);

  // --- Expenses ---

  Stream<List<DbExpense>> watchExpenses({DateTime? from, DateTime? to}) {
    final query = select(expenses)
      ..orderBy([
        (e) => OrderingTerm(expression: e.occurredAt, mode: OrderingMode.desc),
      ]);
    if (from != null) {
      query.where((e) => e.occurredAt.isBiggerOrEqualValue(from));
    }
    if (to != null) query.where((e) => e.occurredAt.isSmallerThanValue(to));
    return query.watch();
  }

  Future<void> addExpense(ExpensesCompanion expense) =>
      into(expenses).insert(expense);

  Future<void> deleteExpense(String id) =>
      (delete(expenses)..where((e) => e.id.equals(id))).go();

  // --- Cash closing ---

  Future<DbCashClosing?> closingForDay(String dayKey) =>
      (select(cashClosings)..where((c) => c.dayKey.equals(dayKey)))
          .getSingleOrNull();

  Future<void> saveClosing(CashClosingsCompanion closing) =>
      into(cashClosings).insertOnConflictUpdate(closing);
}
