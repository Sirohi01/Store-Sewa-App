import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';

enum StockMovementType {
  openingStock,
  purchase,
  sale,
  saleReturn,
  purchaseReturn,
  damage,
  wastage,
  personalUse,
  manualAdjustment,
}

extension StockMovementDirection on StockMovementType {
  /// +1 adds to stock, -1 removes. Manual adjustment carries its own sign.
  int get sign => switch (this) {
        StockMovementType.openingStock => 1,
        StockMovementType.purchase => 1,
        StockMovementType.saleReturn => 1,
        StockMovementType.sale => -1,
        StockMovementType.purchaseReturn => -1,
        StockMovementType.damage => -1,
        StockMovementType.wastage => -1,
        StockMovementType.personalUse => -1,
        StockMovementType.manualAdjustment => 1,
      };

  /// Goods that left without being sold. Excluded from sales reporting so a
  /// broken crate never looks like revenue.
  bool get isLoss =>
      this == StockMovementType.damage || this == StockMovementType.wastage;
}

class StockMovement {
  const StockMovement({
    required this.productId,
    required this.type,
    required this.baseQuantity,
    required this.occurredAt,
    this.reference,
    this.note,
  });

  final String productId;
  final StockMovementType type;

  /// Always in the product's base unit and always at full precision.
  /// A ₹20 sale of ₹70/kg sugar records 285.714286 g.
  final Decimal baseQuantity;

  final DateTime occurredAt;
  final String? reference;
  final String? note;

  Decimal get signedQuantity => type == StockMovementType.manualAdjustment
      ? baseQuantity
      : baseQuantity * Decimal.fromInt(type.sign);
}

class StockCountResult {
  const StockCountResult({
    required this.systemQuantity,
    required this.countedQuantity,
    required this.difference,
  });

  final Decimal systemQuantity;
  final Decimal countedQuantity;

  /// Negative means physical stock is short of what the app expected.
  final Decimal difference;
}

class InventoryService {
  const InventoryService();

  /// Current stock in base units, folded from the movement log.
  Decimal currentStock(List<StockMovement> movements) {
    var total = Decimal.zero;
    for (final m in movements) {
      total += m.signedQuantity;
    }
    return total;
  }

  bool isLowStock({
    required Decimal currentBaseQuantity,
    required Decimal? minimumBaseQuantity,
  }) {
    if (minimumBaseQuantity == null || minimumBaseQuantity <= Decimal.zero) {
      return false;
    }
    return currentBaseQuantity <= minimumBaseQuantity;
  }

  StockCountResult reconcile({
    required Decimal systemQuantity,
    required Decimal countedQuantity,
  }) =>
      StockCountResult(
        systemQuantity: systemQuantity,
        countedQuantity: countedQuantity,
        difference: countedQuantity - systemQuantity,
      );

  /// Adjustment movement that makes system stock match a physical count.
  StockMovement adjustmentFor(
    StockCountResult result, {
    required String productId,
    required DateTime at,
    String? note,
  }) =>
      StockMovement(
        productId: productId,
        type: StockMovementType.manualAdjustment,
        baseQuantity: result.difference,
        occurredAt: at,
        note: note ?? 'Physical stock count',
      );

  /// Inventory valuation from on-hand base quantities and per-base rates.
  Decimal stockValue(
    Map<String, Decimal> baseQuantities,
    Map<String, Decimal> pricePerBase,
  ) {
    var total = Decimal.zero;
    baseQuantities.forEach((productId, qty) {
      final rate = pricePerBase[productId];
      if (rate != null) total += qty * rate;
    });
    return Dec.money(total);
  }
}

class CashClosing {
  const CashClosing({
    required this.openingCash,
    required this.cashSales,
    required this.cashExpenses,
    required this.cashRefunds,
    required this.actualCash,
  });

  final Decimal openingCash;
  final Decimal cashSales;
  final Decimal cashExpenses;
  final Decimal cashRefunds;
  final Decimal actualCash;

  Decimal get expectedCash =>
      Dec.money(openingCash + cashSales - cashExpenses - cashRefunds);

  /// Negative: drawer is short. Positive: extra cash on hand.
  Decimal get difference => Dec.money(actualCash - expectedCash);

  bool get isShort => difference < Decimal.zero;
  bool get isBalanced => difference == Decimal.zero;
}
