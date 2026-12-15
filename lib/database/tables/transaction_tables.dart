import 'package:drift/drift.dart';

import '../converters/decimal_converter.dart';
import 'catalog_tables.dart';

mixin _Identified on Table {
  TextColumn get id => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('DbBill')
class Bills extends Table with _Identified {
  TextColumn get billNumber => text()();

  TextColumn get customerId => text()
      .nullable()
      .references(Customers, #id, onDelete: KeyAction.setNull)();

  TextColumn get subtotal => text().map(const DecimalConverter())();
  TextColumn get discount => text().map(const DecimalConverter())();
  TextColumn get taxableValue => text().map(const DecimalConverter())();
  TextColumn get gst => text().map(const DecimalConverter())();
  TextColumn get total => text().map(const DecimalConverter())();

  TextColumn get paymentMethod =>
      text()(); // cash | upi | khata | split | other
  TextColumn get cashAmount =>
      text().nullable().map(const NullableDecimalConverter())();
  TextColumn get upiAmount =>
      text().nullable().map(const NullableDecimalConverter())();
  TextColumn get khataAmount =>
      text().nullable().map(const NullableDecimalConverter())();
  TextColumn get amountReceived =>
      text().nullable().map(const NullableDecimalConverter())();
  TextColumn get changeGiven =>
      text().nullable().map(const NullableDecimalConverter())();

  TextColumn get notes => text().nullable()();

  /// Set when this bill is a return/refund against an earlier one.
  TextColumn get returnOfBillId => text().nullable()();

  /// Soft delete. A hard DELETE would orphan the stock movements and khata
  /// entries that reference this bill, silently corrupting both ledgers.
  BoolColumn get isVoided => boolean().withDefault(const Constant(false))();

  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('DbBillItem')
class BillItems extends Table with _Identified {
  TextColumn get billId =>
      text().references(Bills, #id, onDelete: KeyAction.cascade)();
  TextColumn get productId => text().nullable()();

  /// Denormalised on purpose: the bill must still print correctly years later
  /// even if the product was renamed, repriced or deleted.
  TextColumn get productName => text()();

  TextColumn get baseQuantity => text().map(const DecimalConverter())();
  TextColumn get displayUnitId => text()();
  TextColumn get pricePerBase => text().map(const DecimalConverter())();
  TextColumn get costPerBase =>
      text().nullable().map(const NullableDecimalConverter())();
  TextColumn get returnOfItemId => text().nullable()();
  TextColumn get lineDiscount =>
      text().nullable().map(const NullableDecimalConverter())();

  /// Present when the shopkeeper typed a final figure for the row (the
  /// "20 rupaye ki cheeni" case), so the printed total stays exactly Rs 20.
  TextColumn get overriddenTotal =>
      text().nullable().map(const NullableDecimalConverter())();

  TextColumn get lineTotal => text().map(const DecimalConverter())();
  IntColumn get position => integer()();
}

/// A cart parked mid-sale, serialised as JSON so it survives an app kill.
@DataClassName('DbHeldBill')
class HeldBills extends Table with _Identified {
  TextColumn get label => text()();
  TextColumn get customerId => text().nullable()();
  TextColumn get payloadJson => text()();
  TextColumn get itemCountLabel => text()();
  TextColumn get totalPreview => text().map(const DecimalConverter())();
  DateTimeColumn get heldAt => dateTime()();
}

@DataClassName('DbKhataEntry')
class KhataEntries extends Table with _Identified {
  TextColumn get customerId =>
      text().references(Customers, #id, onDelete: KeyAction.cascade)();

  /// creditGiven | paymentReceived | adjustment
  TextColumn get type => text()();

  TextColumn get amount => text().map(const DecimalConverter())();
  TextColumn get billId => text().nullable()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('DbStockMovement')
class StockMovements extends Table with _Identified {
  TextColumn get productId =>
      text().references(Products, #id, onDelete: KeyAction.cascade)();
  TextColumn get type => text()();

  /// Signed, in base units, at full precision. A Rs 20 sale of Rs 70/kg sugar
  /// records -285.714286, never -286.
  TextColumn get signedBaseQuantity => text().map(const DecimalConverter())();

  TextColumn get reference => text().nullable()(); // bill id, purchase id
  TextColumn get note => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
}

@DataClassName('DbPurchase')
class Purchases extends Table with _Identified {
  TextColumn get supplierId => text()
      .nullable()
      .references(Suppliers, #id, onDelete: KeyAction.setNull)();
  TextColumn get invoiceNumber => text().nullable()();
  TextColumn get total => text().map(const DecimalConverter())();
  TextColumn get amountPaid => text().map(const DecimalConverter())();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get purchasedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('DbPurchaseItem')
class PurchaseItems extends Table with _Identified {
  TextColumn get purchaseId =>
      text().references(Purchases, #id, onDelete: KeyAction.cascade)();
  TextColumn get productId => text().nullable()();
  TextColumn get productName => text()();
  TextColumn get baseQuantity => text().map(const DecimalConverter())();
  TextColumn get displayUnitId => text()();
  TextColumn get lineTotal => text().map(const DecimalConverter())();

  /// Derived cost per base unit, kept so purchase-rate reporting does not have
  /// to redo the division for every historical row.
  TextColumn get costPerBase => text().map(const DecimalConverter())();
}

/// A payment made toward a supplier's running balance, separate from any one
/// purchase — mirrors [KhataEntries] but for money owed *to* a supplier
/// rather than *by* a customer.
@DataClassName('DbSupplierPayment')
class SupplierPayments extends Table with _Identified {
  TextColumn get supplierId =>
      text().references(Suppliers, #id, onDelete: KeyAction.cascade)();
  TextColumn get amount => text().map(const DecimalConverter())();
  TextColumn get note => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('DbExpense')
class Expenses extends Table with _Identified {
  TextColumn get amount => text().map(const DecimalConverter())();
  TextColumn get category => text()();
  TextColumn get note => text().nullable()();
  TextColumn get paymentMethod => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
}

/// One row per calendar day. [dayKey] is yyyy-MM-dd so a day can be looked up
/// without a range scan across timezones.
@DataClassName('DbCashClosing')
class CashClosings extends Table with _Identified {
  TextColumn get dayKey => text()();
  TextColumn get openingCash => text().map(const DecimalConverter())();
  TextColumn get cashSales => text().map(const DecimalConverter())();
  TextColumn get cashExpenses => text().map(const DecimalConverter())();
  TextColumn get cashRefunds => text().map(const DecimalConverter())();
  TextColumn get expectedCash => text().map(const DecimalConverter())();
  TextColumn get actualCash => text().map(const DecimalConverter())();
  TextColumn get difference => text().map(const DecimalConverter())();
  TextColumn get denominationsJson => text().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get closedAt => dateTime()();
}

@DataClassName('DbExpiryBatch')
class ExpiryBatches extends Table with _Identified {
  TextColumn get productId =>
      text().references(Products, #id, onDelete: KeyAction.cascade)();
  TextColumn get batchNumber => text().nullable()();
  TextColumn get baseQuantity => text().map(const DecimalConverter())();
  DateTimeColumn get manufacturedOn => dateTime().nullable()();
  DateTimeColumn get expiresOn => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
}

class CalculatorHistory extends Table with _Identified {
  TextColumn get productId => text().nullable()();
  TextColumn get productName => text().nullable()();
  TextColumn get mode => text()(); // amountToQuantity | quantityToAmount
  TextColumn get inputValue => text().map(const DecimalConverter())();
  TextColumn get ratePrice => text().map(const DecimalConverter())();
  TextColumn get rateUnitId => text()();
  TextColumn get resultBaseQuantity => text().map(const DecimalConverter())();
  TextColumn get resultLabel => text()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
}
