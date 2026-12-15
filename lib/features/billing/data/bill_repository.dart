import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' show Value;

import '../../../core/utils/decimal_x.dart';
import '../../../database/app_database.dart';
import '../../calculator/domain/units.dart';
import '../../inventory/domain/inventory_service.dart';
import '../../khata/domain/khata_service.dart';
import '../domain/billing_service.dart';
import '../presentation/cart_controller.dart';

abstract interface class BillRepository {
  Future<String> checkout({
    required CartState cart,
    required BillTotals totals,
    PaymentAllocation? splitPayment,
    Decimal? amountReceived,
    Decimal? changeGiven,
    String? notes,
  });

  Stream<List<DbBill>> watchBills({DateTime? from, DateTime? to});
  Stream<List<DbBill>> watchBillsSince(DateTime from);
  Future<DbBill?> findById(String billId);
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
    PaymentAllocation? splitPayment,
    Decimal? amountReceived,
    Decimal? changeGiven,
    String? notes,
  }) =>
      _db.transaction(() async {
        if (cart.isEmpty) {
          throw StateError('Cannot check out an empty cart.');
        }

        final now = _now();
        final sequence = await _db.billingDao.billCountForDay(now) + 1;
        final billId = 'bill_${now.microsecondsSinceEpoch}_$sequence';
        final payment = splitPayment ??
            PaymentAllocation.single(cart.paymentMethod, totals.total);
        if (totals.total < Decimal.zero ||
            (cart.paymentMethod == PaymentMethod.split
                ? !payment.isValidSplitFor(totals.total)
                : splitPayment != null)) {
          throw StateError('Invalid payment allocation.');
        }

        if (cart.paymentMethod == PaymentMethod.cash &&
            (amountReceived != null || changeGiven != null) &&
            (amountReceived == null ||
                amountReceived < payment.cash ||
                changeGiven != Dec.money(amountReceived - payment.cash))) {
          throw StateError('Cash received and change do not match the bill.');
        }
        if (cart.paymentMethod != PaymentMethod.cash &&
            (amountReceived != null || changeGiven != null)) {
          throw StateError('Cash received is tracked for cash checkout.');
        }

        final registry = UnitRegistry(customUnits: [
          for (final unit in await _db.productDao.allCustomUnits())
            MeasurementUnit(
              id: unit.id,
              code: unit.code,
              dimension: UnitDimension.values.byName(unit.dimension),
              factorToBase: unit.factorToBase.toString(),
              isCustom: true,
              customBaseUnitId: unit.baseUnitId,
            ),
        ]);
        final billNumber = _billing.nextBillNumber(now, sequence);

        final items = <BillItemsCompanion>[];
        final movements = <StockMovementsCompanion>[];

        for (var i = 0; i < cart.entries.length; i++) {
          final entry = cart.entries[i];
          final line = entry.line;
          final product = entry.product == null
              ? null
              : await _db.productDao.findById(line.productId);
          final cost = product?.purchasePrice;
          final priceUnit =
              product == null ? null : registry.lookup(product.priceUnitId);
          final costPerBase = cost == null || priceUnit == null
              ? null
              : Dec.div(cost, priceUnit.factor);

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
              costPerBase: Value(costPerBase),
              lineDiscount: Value(line.lineDiscount),
              overriddenTotal: Value(line.overriddenTotal),
              lineTotal: line.netTotal,
              position: i,
            ),
          );

          // Only tracked products generate movements, and the exact base quantity
          // is deducted — 285.714286 g, never the rounded 286 g shown on screen.
          if (product?.trackStock ?? false) {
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
        if (payment.khata > Decimal.zero) {
          final customerId = cart.customerId;
          if (customerId == null) {
            throw StateError('A khata sale needs a customer.');
          }
          khataEntry = KhataEntriesCompanion.insert(
            id: '${billId}_khata',
            customerId: customerId,
            type: KhataEntryType.creditGiven.name,
            amount: payment.khata,
            billId: Value(billId),
            occurredAt: now,
            createdAt: now,
          );
        }

        await _db.billingDao.saveBill(
          bill: BillsCompanion.insert(
            id: billId,
            billNumber: billNumber,
            customerId:
                Value(payment.khata > Decimal.zero ? cart.customerId : null),
            subtotal: totals.subtotal,
            discount: totals.discount,
            taxableValue: totals.taxableValue,
            gst: totals.gst,
            total: totals.total,
            paymentMethod: cart.paymentMethod.name,
            cashAmount: Value(payment.cash),
            upiAmount: Value(payment.upi),
            khataAmount: Value(payment.khata),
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
      });

  @override
  Stream<List<DbBill>> watchBills({DateTime? from, DateTime? to}) =>
      _db.billingDao.watchBills(from: from, to: to);

  @override
  Stream<List<DbBill>> watchBillsSince(DateTime from) =>
      _db.billingDao.watchBillsSince(from);

  @override
  Future<DbBill?> findById(String billId) => _db.billingDao.findById(billId);

  @override
  Future<List<DbBillItem>> itemsFor(String billId) =>
      _db.billingDao.itemsFor(billId);

  @override
  Future<void> voidBill(String billId) =>
      _db.billingDao.voidBill(billId, _now());
}
