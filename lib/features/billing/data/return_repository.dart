import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' show Value;

import '../../../core/utils/decimal_x.dart';
import '../../../database/app_database.dart';
import '../../inventory/domain/inventory_service.dart';
import '../../khata/domain/khata_service.dart';
import '../domain/billing_service.dart';
import 'bill_payment.dart';

class ReturnOrder {
  const ReturnOrder(this.bill, this.items, this.remaining, this.previous);

  final DbBill bill;
  final List<DbBillItem> items;
  final Map<String, Decimal> remaining;
  final List<DbBill> previous;

  Decimal get remainingRefund =>
      previous.fold(bill.total, (amount, refund) => amount + refund.total);

  PaymentAllocation refundPayment(Decimal amount) => previous
      .fold(bill.payment, (payment, refund) => payment + refund.payment)
      .refund(amount);

  Decimal refundFor(Map<String, Decimal> selected) {
    if (remainingRefund <= Decimal.zero) return Decimal.zero;
    final lineSum =
        items.fold(Decimal.zero, (sum, item) => sum + item.lineTotal);
    if (lineSum <= Decimal.zero) return Decimal.zero;
    var subtotal = Decimal.zero;
    var allRemaining = true;
    for (final item in items) {
      final quantity = selected[item.id] ?? Decimal.zero;
      if (quantity != remaining[item.id]) allRemaining = false;
      if (quantity <= Decimal.zero || item.baseQuantity <= Decimal.zero)
        continue;
      subtotal += Dec.div(quantity * item.lineTotal, item.baseQuantity);
    }
    if (allRemaining) return remainingRefund;
    final amount = Dec.money(Dec.div(bill.total * subtotal, lineSum));
    return amount > remainingRefund ? remainingRefund : amount;
  }
}

class ReturnRepository {
  const ReturnRepository(this._db);

  final AppDatabase _db;

  Future<ReturnOrder> order(String billId) async {
    final dao = _db.billingDao;
    final bill = await dao.findById(billId);
    if (bill == null || bill.isVoided || bill.returnOfBillId != null) {
      throw StateError('Bill cannot be returned.');
    }
    final items = await dao.itemsFor(billId);
    final previous = await dao.activeReturnsFor(billId);
    final remaining = {for (final item in items) item.id: item.baseQuantity};
    for (final refund in previous) {
      for (final line in await dao.itemsFor(refund.id)) {
        final originalId = line.returnOfItemId;
        if (originalId != null && remaining.containsKey(originalId)) {
          remaining[originalId] = remaining[originalId]! + line.baseQuantity;
          continue;
        }
        // Older returns only stored the item details. Consume the matching
        // lines in order so the same quantity cannot be refunded twice.
        var returned = -line.baseQuantity;
        for (final original in items.where((item) =>
            item.productId == line.productId &&
            item.productName == line.productName &&
            item.displayUnitId == line.displayUnitId &&
            item.pricePerBase == line.pricePerBase)) {
          final available = remaining[original.id]!;
          final used = available < returned ? available : returned;
          remaining[original.id] = available - used;
          returned -= used;
          if (returned <= Decimal.zero) break;
        }
        if (returned > Decimal.zero) {
          throw StateError('Previous returns exceed the original sale.');
        }
      }
    }
    return ReturnOrder(bill, items, remaining, previous);
  }

  Future<Decimal> save(String billId, Map<String, Decimal> selected) =>
      _db.transaction(() async {
        final order = await this.order(billId);
        final original = order.bill;
        final quantities = Map.of(selected)
          ..removeWhere((id, qty) => qty == Decimal.zero);
        if (quantities.isEmpty ||
            quantities.entries.any((entry) =>
                entry.value < Decimal.zero ||
                entry.value > (order.remaining[entry.key] ?? Decimal.zero))) {
          throw StateError('Invalid or already returned quantities.');
        }

        final refund = order.refundFor(quantities);
        final payment = order.refundPayment(refund);
        final taxableLeft = order.previous.fold(
          original.taxableValue,
          (amount, refund) => amount + refund.taxableValue,
        );
        var taxable = refund == order.remainingRefund
            ? taxableLeft
            : Dec.money(
                Dec.div(refund * original.taxableValue, original.total));
        if (taxable < Decimal.zero) taxable = Decimal.zero;
        if (taxable > refund) taxable = refund;

        final now = DateTime.now();
        final dao = _db.billingDao;
        final sequence = await dao.billCountForDay(now) + 1;
        final id = 'ret_${now.microsecondsSinceEpoch}_$sequence';
        final number = 'R-${now.year}${now.month.toString().padLeft(2, '0')}'
            '${now.day.toString().padLeft(2, '0')}-${sequence.toString().padLeft(4, '0')}';
        final items = <BillItemsCompanion>[];
        final movements = <StockMovementsCompanion>[];

        for (final line in order.items) {
          final quantity = quantities[line.id];
          if (quantity == null) continue;
          final index = items.length;
          items.add(BillItemsCompanion.insert(
            id: '${id}_item_$index',
            billId: id,
            productId: Value(line.productId),
            productName: line.productName,
            baseQuantity: -quantity,
            displayUnitId: line.displayUnitId,
            pricePerBase: line.pricePerBase,
            costPerBase: Value(line.costPerBase),
            returnOfItemId: Value(line.id),
            lineTotal: -Dec.money(
                Dec.div(line.lineTotal * quantity, line.baseQuantity)),
            position: index,
          ));
          final productId = line.productId;
          if (productId != null &&
              (await _db.productDao.findById(productId))?.trackStock == true) {
            movements.add(StockMovementsCompanion.insert(
              id: '${id}_stock_$index',
              productId: productId,
              type: StockMovementType.saleReturn.name,
              signedBaseQuantity: quantity,
              reference: Value(id),
              occurredAt: now,
            ));
          }
        }

        final customerId = original.customerId;
        await dao.saveBill(
          bill: BillsCompanion.insert(
            id: id,
            billNumber: number,
            customerId: Value(customerId),
            subtotal: -refund,
            discount: Decimal.zero,
            taxableValue: -taxable,
            gst: taxable - refund,
            total: -refund,
            paymentMethod: original.paymentMethod,
            cashAmount: Value(payment.cash),
            upiAmount: Value(payment.upi),
            khataAmount: Value(payment.khata),
            returnOfBillId: Value(billId),
            notes: Value('Return of ${original.billNumber}'),
            createdAt: now,
          ),
          items: items,
          stockMovements: movements,
          khataEntry: customerId == null || payment.khata == Decimal.zero
              ? null
              : KhataEntriesCompanion.insert(
                  id: '${id}_khata',
                  customerId: customerId,
                  type: KhataEntryType.adjustment.name,
                  amount: payment.khata,
                  billId: Value(id),
                  occurredAt: now,
                  createdAt: now,
                ),
          now: now,
        );
        return refund;
      });
}
