import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' show Value;

import '../../../database/app_database.dart';
import '../../../database/daos/product_dao.dart';
import '../../calculator/domain/units.dart';
import '../domain/product.dart' as domain;

abstract interface class ProductRepository {
  Stream<List<domain.Product>> watchActive();
  Stream<List<domain.Product>> watchFavorites();
  Stream<List<domain.Product>> watchRecent({int limit});
  Future<List<domain.Product>> search(String query);
  Future<domain.Product?> findByBarcode(String barcode);
  Future<domain.Product?> findById(String id);
  Future<void> save(domain.Product product);
  Future<void> changeRate(String id, Decimal newPrice);
  Future<void> setFavorite(String id, bool value);
  Future<void> markUsed(String id);
  Future<void> deactivate(String id);
  Future<void> addDemoProducts();
  Future<int> removeDemoProducts();
}

class LocalProductRepository implements ProductRepository {
  LocalProductRepository(this._db, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  ProductDao get _dao => _db.productDao;

  @override
  Stream<List<domain.Product>> watchActive() =>
      _dao.watchActive().map((rows) => rows.map(_toDomain).toList());

  @override
  Stream<List<domain.Product>> watchFavorites() =>
      _dao.watchFavorites().map((rows) => rows.map(_toDomain).toList());

  @override
  Stream<List<domain.Product>> watchRecent({int limit = 8}) => _dao
      .watchRecent(limit: limit)
      .map((rows) => rows.map(_toDomain).toList());

  @override
  Future<List<domain.Product>> search(String query) async =>
      (await _dao.search(query)).map(_toDomain).toList();

  @override
  Future<domain.Product?> findByBarcode(String barcode) async {
    final row = await _dao.findByBarcode(barcode);
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<domain.Product?> findById(String id) async {
    final row = await _dao.findById(id);
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<void> save(domain.Product p) => _dao.upsert(_toCompanion(p));

  @override
  Future<void> changeRate(String id, Decimal newPrice) => _dao.changeRate(
        id: id,
        newPrice: newPrice,
        historyId: 'rate_${_now().microsecondsSinceEpoch}',
        now: _now(),
      );

  @override
  Future<void> setFavorite(String id, bool value) =>
      _dao.setFavorite(id, value);

  @override
  Future<void> markUsed(String id) => _dao.markUsed(id, _now());

  @override
  Future<void> deactivate(String id) => _dao.deactivate(id);

  @override
  Future<void> addDemoProducts() async {
    final now = _now();
    for (final e in domain.DemoProducts.entries) {
      // The `demo_` id prefix is what makes these removable in one query
      // later, without guessing from names.
      final id = 'demo_${e.name.toLowerCase().replaceAll(' ', '_')}';
      await _dao.upsert(
        ProductsCompanion.insert(
          id: id,
          name: e.name,
          localName: Value(e.localName),
          searchIndex: '${e.name} ${e.localName}'.toLowerCase(),
          sellingPrice: Decimal.parse(e.price),
          priceUnitId: e.unitId,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }

  @override
  Future<int> removeDemoProducts() => _dao.deleteDemoProducts();

  domain.Product _toDomain(DbProduct row) => domain.Product(
        id: row.id,
        name: row.name,
        localName: row.localName,
        aliases: row.aliases,
        categoryId: row.categoryId,
        sellingPrice: row.sellingPrice,
        priceUnitId: row.priceUnitId,
        purchasePrice: row.purchasePrice,
        mrp: row.mrp,
        trackStock: row.trackStock,
        currentBaseStock: row.currentBaseStock,
        minimumBaseStock: row.minimumBaseStock,
        barcode: row.barcode,
        imagePath: row.imagePath,
        gstPercent: row.gstPercent,
        trackExpiry: row.trackExpiry,
        notes: row.notes,
        isFavorite: row.isFavorite,
        isActive: row.isActive,
        sortOrder: row.sortOrder,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );

  ProductsCompanion _toCompanion(domain.Product p) => ProductsCompanion.insert(
        id: p.id,
        name: p.name,
        localName: Value(p.localName),
        aliases: Value(p.aliases),
        searchIndex: p.searchIndex,
        categoryId: Value(p.categoryId),
        sellingPrice: p.sellingPrice,
        priceUnitId: p.priceUnitId,
        purchasePrice: Value(p.purchasePrice),
        mrp: Value(p.mrp),
        trackStock: Value(p.trackStock),
        currentBaseStock: Value(p.currentBaseStock),
        minimumBaseStock: Value(p.minimumBaseStock),
        barcode: Value(p.barcode),
        imagePath: Value(p.imagePath),
        gstPercent: Value(p.gstPercent),
        trackExpiry: Value(p.trackExpiry),
        notes: Value(p.notes),
        isFavorite: Value(p.isFavorite),
        isActive: Value(p.isActive),
        sortOrder: Value(p.sortOrder),
        createdAt: p.createdAt,
        updatedAt: p.updatedAt,
      );
}

class UnitRegistryLoader {
  const UnitRegistryLoader(this._db);

  final AppDatabase _db;

  Future<UnitRegistry> load() async {
    final rows = await _db.productDao.allCustomUnits();
    return UnitRegistry(
      customUnits: [
        for (final r in rows)
          MeasurementUnit(
            id: r.id,
            dimension: UnitDimension.values.firstWhere(
              (d) => d.name == r.dimension,
              orElse: () => UnitDimension.count,
            ),
            code: r.code,
            factorToBase: r.factorToBase.toString(),
            isCustom: true,
            customBaseUnitId: r.baseUnitId,
          ),
      ],
    );
  }
}
