import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' show Value;

import '../../../database/app_database.dart';
import '../../inventory/domain/inventory_service.dart';
import '../../khata/domain/khata_service.dart';
import '../domain/billing_service.dart';
import '../presentation/cart_controller.dart';

abstract interface class BillRepository {
  Future<String> checkout({
    required CartState cart,
    required BillTotals totals,
    Decimal? amountReceived,
    Decimal? changeGiven,
    String? notes,
  });

  Stream<List<DbBill>> watchBills({DateTime? from, DateTime? to});
  Stream<List<DbBill>> watchBillsSince(DateTime from);
  Future<List<DbBillItem>> itemsFor(String billId);
  Future<void> voidBill(String billId);
}

class LocalBillRepository implements BillRepository {
  LocalBillRepository(this._db, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  static const _billing = BillingService();

  /// Turns a cart into a bill, its items, its stock movements and (for credit
  /// sales) a khata entry — all inside one transaction.
  ///
  /// Everything a completed sale implies is written together or not at all.
  /// A bill that saved while its stock movements failed would leave the shop's
  /// inventory permanently wrong with nothing to indicate it.
  @override
  Future<String> checkout({
    required CartState cart,
    required BillTotals totals,
    Decimal? amountReceived,
    Decimal? changeGiven,
    String? notes,
  }) async {
    if (cart.isEmpty) {
      throw StateError('Cannot check out an empty cart.');
    }

    final now = _now();
    final billId = 'bill_${now.microsecondsSinceEpoch}';
    final sequence = await _db.billingDao.billCountForDay(now) + 1;
    final billNumber = _billing.nextBillNumber(now, sequence);

    final items = <BillItemsCompanion>[];
    final movements = <StockMovementsCompanion>[];

    for (var i = 0; i < cart.entries.length; i++) {
      final entry = cart.entries[i];
      final line = entry.line;

      items.add(
        BillItemsCompanion.insert(
          id: '${billId}_item_$i',
          billId: billId,
          // Quick-calculator items carry a synthetic id that matches no
          // product row, so the foreign key is left null rather than dangling.
          productId: Value(entry.product == null ? null : line.productId),
          // Denormalised so an old bill still prints correctly even if the
          // product is later renamed, repriced or deactivated.
          productName: line.name,
          baseQuantity: line.baseQuantity,
          displayUnitId: line.displayUnit.id,
          pricePerBase: line.pricePerBase,
          lineDiscount: Value(line.lineDiscount),
          overriddenTotal: Value(line.overriddenTotal),
          lineTotal: line.netTotal,
          position: i,
        ),
      );

      // Only tracked products generate movements, and the exact base quantity
      // is deducted — 285.714286 g, never the rounded 286 g shown on screen.
      if (entry.product?.trackStock ?? false) {
        movements.add(
          StockMovementsCompanion.insert(
            id: '${billId}_stock_$i',
            productId: line.productId,
            type: StockMovementType.sale.name,
            signedBaseQuantity: -line.baseQuantity,
            reference: Value(billId),
            occurredAt: now,
          ),
        );
      }
    }

    // A khata sale is money owed, so it must land in the ledger in the same
    // transaction as the bill. Recording one without the other would silently
    // lose the debt or invent one.
    KhataEntriesCompanion? khataEntry;
    if (cart.paymentMethod == PaymentMethod.khata) {
      final customerId = cart.customerId;
      if (customerId == null) {
        throw StateError('A khata sale needs a customer.');
      }
      khataEntry = KhataEntriesCompanion.insert(
        id: '${billId}_khata',
        customerId: customerId,
        type: KhataEntryType.creditGiven.name,
        amount: totals.total,
        billId: Value(billId),
        occurredAt: now,
        createdAt: now,
      );
    }

    await _db.billingDao.saveBill(
      bill: BillsCompanion.insert(
        id: billId,
        billNumber: billNumber,
        customerId: Value(cart.customerId),
        subtotal: totals.subtotal,
        discount: totals.discount,
        taxableValue: totals.taxableValue,
        gst: totals.gst,
        total: totals.total,
        paymentMethod: cart.paymentMethod.name,
        amountReceived: Value(amountReceived),
        changeGiven: Value(changeGiven),
        notes: Value(notes),
        createdAt: now,
      ),
      items: items,
      stockMovements: movements,
      khataEntry: khataEntry,
      now: now,
    );

    return billId;
  }

  @override
  Stream<List<DbBill>> watchBills({DateTime? from, DateTime? to}) =>
      _db.billingDao.watchBills(from: from, to: to);

  @override
  Stream<List<DbBill>> watchBillsSince(DateTime from) =>
      _db.billingDao.watchBillsSince(from);

  @override
  Future<List<DbBillItem>> itemsFor(String billId) =>
      _db.billingDao.itemsFor(billId);

  @override
  Future<void> voidBill(String billId) =>
      _db.billingDao.voidBill(billId, _now());
}
