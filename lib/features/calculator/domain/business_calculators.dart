import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';
import 'calculator_engine.dart';
import 'units.dart';

class DiscountResult {
  const DiscountResult({
    required this.mrp,
    required this.sellingPrice,
    required this.discountAmount,
    required this.discountPercent,
  });

  final Decimal mrp;
  final Decimal sellingPrice;
  final Decimal discountAmount;
  final Decimal discountPercent;
}

class ProfitResult {
  const ProfitResult({
    required this.totalCost,
    required this.totalRevenue,
    required this.profit,
    required this.markupPercent,
    required this.marginPercent,
  });

  final Decimal totalCost;
  final Decimal totalRevenue;
  final Decimal profit;

  /// Profit as a percentage of **cost**. ₹50 → ₹65 is a 30% markup.
  final Decimal markupPercent;

  /// Profit as a percentage of **selling price**. The same ₹50 → ₹65 is a
  /// 23.08% margin. These are different numbers and are never interchanged.
  final Decimal marginPercent;
}

class ComparisonResult {
  const ComparisonResult({
    required this.pricePerBaseA,
    required this.pricePerBaseB,
    required this.cheaper,
    required this.savingPercent,
  });

  final Decimal pricePerBaseA;
  final Decimal pricePerBaseB;

  /// 'A', 'B', or 'equal'.
  final String cheaper;
  final Decimal savingPercent;
}

class ChangeResult {
  const ChangeResult({
    required this.billAmount,
    required this.received,
    required this.balance,
  });

  final Decimal billAmount;
  final Decimal received;

  /// Positive: return this much to the customer.
  /// Negative: this much is still owed.
  final Decimal balance;

  bool get isShort => balance < Decimal.zero;
  bool get isSettled => balance == Decimal.zero;
  Decimal get magnitude => balance.abs();
}

class BusinessCalculators {
  const BusinessCalculators();

  DiscountResult discountFromPrices({
    required Decimal mrp,
    required Decimal sellingPrice,
  }) {
    if (mrp <= Decimal.zero) {
      throw CalculationException('MRP must be greater than zero.');
    }
    if (sellingPrice > mrp) {
      throw CalculationException('Selling price is higher than MRP.');
    }
    final amount = mrp - sellingPrice;
    return DiscountResult(
      mrp: mrp,
      sellingPrice: sellingPrice,
      discountAmount: Dec.money(amount),
      discountPercent: Dec.round(Dec.div(amount, mrp) * Dec.hundred, 2),
    );
  }

  DiscountResult discountFromPercent({
    required Decimal mrp,
    required Decimal percent,
  }) {
    if (percent < Decimal.zero || percent > Dec.hundred) {
      throw CalculationException('Discount % must be between 0 and 100.');
    }
    final amount = Dec.div(mrp * percent, Dec.hundred);
    return DiscountResult(
      mrp: mrp,
      sellingPrice: Dec.money(mrp - amount),
      discountAmount: Dec.money(amount),
      discountPercent: percent,
    );
  }

  ProfitResult profit({
    required Decimal purchasePrice,
    required Decimal sellingPrice,
    Decimal? quantity,
  }) {
    final qty = quantity ?? Decimal.one;
    final cost = purchasePrice * qty;
    final revenue = sellingPrice * qty;
    final gain = revenue - cost;

    final markup = cost == Decimal.zero
        ? Decimal.zero
        : Dec.round(Dec.div(gain, cost) * Dec.hundred, 2);
    final margin = revenue == Decimal.zero
        ? Decimal.zero
        : Dec.round(Dec.div(gain, revenue) * Dec.hundred, 2);

    return ProfitResult(
      totalCost: Dec.money(cost),
      totalRevenue: Dec.money(revenue),
      profit: Dec.money(gain),
      markupPercent: markup,
      marginPercent: margin,
    );
  }

  /// 25 kg of rice bought for ₹1250 -> ₹50/kg.
  Rate purchaseRate({
    required Decimal totalCost,
    required Decimal quantity,
    required MeasurementUnit unit,
  }) {
    if (quantity <= Decimal.zero) {
      throw CalculationException('Quantity must be greater than zero.');
    }
    return Rate(price: Dec.money(Dec.div(totalCost, quantity)), unit: unit);
  }

  /// Selling rate that achieves a target **margin** (share of selling price).
  /// A 15% margin on a ₹50 cost is ₹58.82, not ₹57.50 — the distinction that
  /// quietly erodes a shop's earnings when it is got wrong.
  Decimal sellingRateForMargin({
    required Decimal costPerUnit,
    required Decimal marginPercent,
  }) {
    if (marginPercent >= Dec.hundred) {
      throw CalculationException('Margin must be below 100%.');
    }
    final divisor = Dec.div(Dec.hundred - marginPercent, Dec.hundred);
    return Dec.money(Dec.div(costPerUnit, divisor));
  }

  Decimal sellingRateForMarkup({
    required Decimal costPerUnit,
    required Decimal markupPercent,
  }) {
    final multiplier = Dec.div(Dec.hundred + markupPercent, Dec.hundred);
    return Dec.money(costPerUnit * multiplier);
  }

  /// 24 packets × ₹12 = ₹288.
  Decimal bulkTotal({required Decimal count, required Decimal pricePerUnit}) =>
      Dec.money(count * pricePerUnit);

  /// Normalises two rates to the same base unit before comparing, so
  /// ₹120/kg vs ₹32/250g is decided correctly (₹120 vs ₹128 per kg).
  ComparisonResult compare({required Rate a, required Rate b}) {
    if (!a.unit.isCompatibleWith(b.unit)) {
      throw IncompatibleUnitException(a.unit, b.unit);
    }
    final pa = a.pricePerBase;
    final pb = b.pricePerBase;

    if (pa == pb) {
      return ComparisonResult(
        pricePerBaseA: pa,
        pricePerBaseB: pb,
        cheaper: 'equal',
        savingPercent: Decimal.zero,
      );
    }
    final cheaperIsA = pa < pb;
    final low = cheaperIsA ? pa : pb;
    final high = cheaperIsA ? pb : pa;
    return ComparisonResult(
      pricePerBaseA: pa,
      pricePerBaseB: pb,
      cheaper: cheaperIsA ? 'A' : 'B',
      savingPercent: Dec.round(Dec.div(high - low, high) * Dec.hundred, 2),
    );
  }

  ChangeResult change({
    required Decimal billAmount,
    required Decimal received,
  }) =>
      ChangeResult(
        billAmount: Dec.money(billAmount),
        received: Dec.money(received),
        balance: Dec.money(received - billAmount),
      );

  /// Cash drawer total from note/coin counts.
  Decimal denominationTotal(Map<int, int> counts) {
    var total = Decimal.zero;
    counts.forEach((denomination, count) {
      total += Decimal.fromInt(denomination) * Decimal.fromInt(count);
    });
    return total;
  }
}
