import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

import '../../../database/app_database.dart';
import '../../../core/utils/decimal_x.dart';
import '../../calculator/domain/units.dart';
import '../../inventory/domain/inventory_service.dart';
import '../domain/purchase_service.dart';

class SupplierWithDue {
  const SupplierWithDue({required this.supplier, required this.due});

  final Supplier supplier;
  final Decimal due;

  bool get owes => due > Decimal.zero;
}

abstract interface class PurchaseRepository {
  Stream<List<Supplier>> watchSuppliers();
  Future<List<SupplierWithDue>> suppliersWithDues();
  Future<String> saveSupplier({
    String? id,
    required String name,
    String? phone,
    String? company,
  });
  Stream<List<Purchase>> watchPurchases({String? supplierId});
  Future<List<PurchaseItem>> itemsFor(String purchaseId);
  Future<String> recordPurchase({
    String? supplierId,
    String? invoiceNumber,
    required List<PurchaseLine> lines,
    required Decimal amountPaid,
    bool updatePurchasePrices = true,
    String? notes,
  });
}

class LocalPurchaseRepository implements PurchaseRepository {
  LocalPurchaseRepository(
    this._db, {
    required this.registry,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final AppDatabase _db;

  /// Needed to convert a buying unit into the product's pricing unit.
  final UnitRegistry registry;

  final DateTime Function() _now;

  static const _service = PurchaseService();

  @override
  Stream<List<Supplier>> watchSuppliers() => (_db.select(_db.suppliers)
        ..orderBy([(s) => OrderingTerm(expression: s.name)]))
      .watch();

  @override
  Future<List<SupplierWithDue>> suppliersWithDues() async {
    final suppliers = await _db.select(_db.suppliers).get();
    final purchases = await _db.select(_db.purchases).get();

    final bySupplier = <String, ({List<Decimal> totals, List<Decimal> paid})>{};
    for (final p in purchases) {
      final id = p.supplierId;
      if (id == null) continue;
      final entry = bySupplier.putIfAbsent(
          id, () => (totals: <Decimal>[], paid: <Decimal>[]),);
      entry.totals.add(p.total);
      entry.paid.add(p.amountPaid);
    }

    final list = [
      for (final s in suppliers)
        SupplierWithDue(
          supplier: s,
          due: _service.supplierBalance(
            invoiceTotals: bySupplier[s.id]?.totals ?? const [],
            amountsPaid: bySupplier[s.id]?.paid ?? const [],
          ),
        ),
    ]..sort((a, b) => b.due.compareTo(a.due));

    return list;
  }

  @override
  Future<String> saveSupplier({
    String? id,
    required String name,
    String? phone,
    String? company,
  }) async {
    final now = _now();
    final supplierId = id ?? 'sup_${now.microsecondsSinceEpoch}';

    await _db.into(_db.suppliers).insertOnConflictUpdate(
          SuppliersCompanion.insert(
            id: supplierId,
            name: name.trim(),
            phone: Value(phone?.trim()),
            company: Value(company?.trim()),
            searchIndex: '$name ${phone ?? ''} ${company ?? ''}'.toLowerCase(),
            createdAt: now,
          ),
        );
    return supplierId;
  }

  @override
  Stream<List<Purchase>> watchPurchases({String? supplierId}) {
    final query = _db.select(_db.purchases)
      ..orderBy([
        (p) => OrderingTerm(expression: p.purchasedAt, mode: OrderingMode.desc),
      ]);
    if (supplierId != null) {
      query.where((p) => p.supplierId.equals(supplierId));
    }
    return query.watch();
  }

  @override
  Future<List<PurchaseItem>> itemsFor(String purchaseId) =>
      (_db.select(_db.purchaseItems)
            ..where((i) => i.purchaseId.equals(purchaseId)))
          .get();

  /// Records a purchase and everything that follows from it in one transaction:
  /// the invoice, its lines, the stock coming in, and the refreshed purchase
  /// price on each product.
  ///
  /// Atomic for the same reason checkout is. A purchase that saved while its
  /// stock movements failed would leave the shop believing it has 50 kg less
  /// sugar than sits in the storeroom.
  @override
  Future<String> recordPurchase({
    String? supplierId,
    String? invoiceNumber,
    required List<PurchaseLine> lines,
    required Decimal amountPaid,
    bool updatePurchasePrices = true,
    String? notes,
  }) async {
    if (lines.isEmpty) {
      throw StateError('A purchase needs at least one item.');
    }

    final now = _now();
    final purchaseId = 'pur_${now.microsecondsSinceEpoch}';
    final totals = _service.totals(lines: lines, amountPaid: amountPaid);

    await _db.transaction(() async {
      await _db.into(_db.purchases).insert(
            PurchasesCompanion.insert(
              id: purchaseId,
              supplierId: Value(supplierId),
              invoiceNumber: Value(invoiceNumber),
              total: totals.total,
              amountPaid: totals.amountPaid,
              notes: Value(notes),
              purchasedAt: now,
              createdAt: now,
            ),
          );

      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];

        await _db.into(_db.purchaseItems).insert(
              PurchaseItemsCompanion.insert(
                id: '${purchaseId}_item_$i',
                purchaseId: purchaseId,
                productId: Value(line.productId),
                productName: line.productName,
                baseQuantity: line.baseQuantity,
                displayUnitId: line.unit.id,
                lineTotal: line.lineTotal,
                costPerBase: line.costPerBase,
              ),
            );

        final productId = line.productId;
        if (productId == null) continue;

        final product = await (_db.select(_db.products)
              ..where((p) => p.id.equals(productId)))
            .getSingleOrNull();
        if (product == null) continue;

        if (product.trackStock) {
          await _db.into(_db.stockMovements).insert(
                StockMovementsCompanion.insert(
                  id: '${purchaseId}_stock_$i',
                  productId: productId,
                  type: StockMovementType.purchase.name,
                  signedBaseQuantity: line.baseQuantity,
                  reference: Value(purchaseId),
                  occurredAt: now,
                ),
              );

          await (_db.update(_db.products)
                ..where((p) => p.id.equals(productId)))
              .write(
            ProductsCompanion(
              currentBaseStock: Value(
                  (product.currentBaseStock ?? Decimal.zero) + line.baseQuantity,),
            ),
          );
        }

        // The purchase price is stored against the product's *own* price
        // unit, not the unit it was bought in. Buying a 50 kg sack of a
        // product priced per kg must record Rs 60/kg, not Rs 3000/sack —
        // otherwise every margin calculation afterwards is off by 50x.
        if (updatePurchasePrices) {
          final priceUnit = registry.lookup(product.priceUnitId);
          if (priceUnit != null &&
              priceUnit.dimension == line.unit.dimension) {
            final costPerPriceUnit =
                Dec.money(line.costPerBase * priceUnit.factor);
            await (_db.update(_db.products)
                  ..where((p) => p.id.equals(productId)))
                .write(
              ProductsCompanion(
                purchasePrice: Value(costPerPriceUnit),
                updatedAt: Value(now),
              ),
            );
          }
        }
      }
    });

    return purchaseId;
  }
}
