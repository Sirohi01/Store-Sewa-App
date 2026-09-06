import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/catalog_tables.dart';

part 'product_dao.g.dart';

@DriftAccessor(tables: [Products, ProductRateHistory, Categories, CustomUnits])
class ProductDao extends DatabaseAccessor<AppDatabase> with _$ProductDaoMixin {
  ProductDao(super.db);

  /// Live product list. Returns a stream so the UI updates itself after any
  /// write, without a manual refresh call at every mutation site.
  Stream<List<DbProduct>> watchActive() => (select(products)
        ..where((p) => p.isActive.equals(true))
        ..orderBy([(p) => OrderingTerm(expression: p.name)]))
      .watch();

  Stream<List<DbProduct>> watchFavorites() => (select(products)
        ..where((p) => p.isFavorite.equals(true) & p.isActive.equals(true))
        ..orderBy([(p) => OrderingTerm(expression: p.sortOrder)]))
      .watch();

  Stream<List<DbProduct>> watchRecent({int limit = 8}) => (select(products)
        ..where((p) => p.lastUsedAt.isNotNull() & p.isActive.equals(true))
        ..orderBy([
          (p) =>
              OrderingTerm(expression: p.lastUsedAt, mode: OrderingMode.desc),
        ])
        ..limit(limit))
      .watch();
  Future<List<DbProduct>> search(String query, {int limit = 40}) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return (select(products)
            ..where((p) => p.isActive.equals(true))
            ..orderBy([(p) => OrderingTerm(expression: p.name)])
            ..limit(limit))
          .get();
    }

    return (select(products)
          ..where((p) => p.searchIndex.like('%$q%') & p.isActive.equals(true))
          ..limit(limit))
        .get();
  }

  Future<DbProduct?> findByBarcode(String barcode) =>
      (select(products)..where((p) => p.barcode.equals(barcode)))
          .getSingleOrNull();

  Future<DbProduct?> findById(String id) =>
      (select(products)..where((p) => p.id.equals(id))).getSingleOrNull();

  Future<void> upsert(ProductsCompanion product) =>
      into(products).insertOnConflictUpdate(product);

  /// Changes a price and records the change in one transaction.
  ///
  /// If the history insert fails the price update must roll back too,
  /// otherwise the shop ends up with a new rate and no record of the old one.
  Future<void> changeRate({
    required String id,
    required Decimal newPrice,
    required String historyId,
    required DateTime now,
  }) async {
    await transaction(() async {
      final current = await findById(id);
      if (current == null) return;
      if (current.sellingPrice == newPrice) return;

      await (update(products)..where((p) => p.id.equals(id))).write(
        ProductsCompanion(
          sellingPrice: Value(newPrice),
          updatedAt: Value(now),
        ),
      );

      await into(productRateHistory).insert(
        ProductRateHistoryCompanion.insert(
          id: historyId,
          productId: id,
          oldPrice: current.sellingPrice,
          newPrice: newPrice,
          unitId: current.priceUnitId,
          changedAt: now,
        ),
      );
    });
  }

  Stream<List<ProductRateHistoryData>> watchRateHistory(String productId) =>
      (select(productRateHistory)
            ..where((h) => h.productId.equals(productId))
            ..orderBy([
              (h) => OrderingTerm(
                    expression: h.changedAt,
                    mode: OrderingMode.desc,
                  ),
            ]))
          .watch();

  Future<void> markUsed(String id, DateTime now) =>
      (update(products)..where((p) => p.id.equals(id)))
          .write(ProductsCompanion(lastUsedAt: Value(now)));

  Future<void> setFavorite(String id, bool value) =>
      (update(products)..where((p) => p.id.equals(id)))
          .write(ProductsCompanion(isFavorite: Value(value)));
  Future<void> deactivate(String id) =>
      (update(products)..where((p) => p.id.equals(id)))
          .write(const ProductsCompanion(isActive: Value(false)));

  Stream<List<Category>> watchCategories() => (select(categories)
        ..orderBy([(c) => OrderingTerm(expression: c.sortOrder)]))
      .watch();

  Future<List<CustomUnit>> allCustomUnits() => select(customUnits).get();

  Future<void> insertCustomUnit(CustomUnitsCompanion unit) =>
      into(customUnits).insertOnConflictUpdate(unit);
  Future<int> deleteDemoProducts() =>
      (delete(products)..where((p) => p.id.like('demo\\_%'))).go();
}
