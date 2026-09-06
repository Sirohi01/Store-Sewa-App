import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';
import 'rounding_service.dart';
import 'unit_conversion_service.dart';
import 'units.dart';

/// A price expressed against a unit, e.g. ₹70 per kg, ₹72 per dozen.
class Rate {
  const Rate({required this.price, required this.unit});

  final Decimal price;
  final MeasurementUnit unit;

  UnitDimension get dimension => unit.dimension;

  /// Price of exactly one base unit (one gram, one ml, one piece, one mm).
  /// Kept unrounded: rounding here would compound across a bill.
  Decimal get pricePerBase => Dec.div(price, unit.factor);

  @override
  String toString() => '₹$price/${unit.code}';
}

/// Result of "₹15 ki sugar" — how much to hand over.
class QuantityResult {
  const QuantityResult({
    required this.amount,
    required this.rate,
    required this.exactBaseQuantity,
    required this.displayUnit,
    required this.exactQuantity,
    required this.roundedQuantity,
    required this.priceOfRounded,
    required this.difference,
  });

  final Decimal amount;
  final Rate rate;

  /// Authoritative value, in grams / ml / pieces / mm. Inventory deducts this,
  /// not the rounded display figure.
  final Decimal exactBaseQuantity;

  final MeasurementUnit displayUnit;
  final Decimal exactQuantity;
  final Decimal roundedQuantity;

  /// What the rounded quantity is actually worth, so the shopkeeper can see
  /// the give-away or gain before deciding.
  final Decimal priceOfRounded;

  /// priceOfRounded - amount. Positive means the customer receives more
  /// value than they paid for.
  final Decimal difference;

  bool get isExact => exactQuantity == roundedQuantity;

  String get headline => '${Dec.trim(roundedQuantity)} ${displayUnit.code}';
}

/// Result of "350 g of this" — what to charge.
class PriceResult {
  const PriceResult({
    required this.quantity,
    required this.quantityUnit,
    required this.rate,
    required this.exactPrice,
    required this.roundedPrice,
    required this.difference,
  });

  final Decimal quantity;
  final MeasurementUnit quantityUnit;
  final Rate rate;
  final Decimal exactPrice;
  final Decimal roundedPrice;
  final Decimal difference;

  bool get isExact => exactPrice == roundedPrice;

  String get headline => '₹${Dec.moneyString(roundedPrice)}';
}

/// Pure calculation. No database, no widgets, no formatting decisions beyond
/// choosing a display unit. Everything else in the app depends on this being
/// right, so it is deliberately small and fully covered by tests.
class CalculatorEngine {
  CalculatorEngine({
    required this.conversions,
    this.rounding = const RoundingService(),
  });

  final UnitConversionService conversions;
  final RoundingService rounding;

  /// ₹ → quantity.
  ///
  /// ₹15 at ₹70/kg  ->  15 × 1000 ÷ 70  =  214.285714 g
  QuantityResult quantityForAmount({
    required Decimal amount,
    required Rate rate,
    MeasurementUnit? displayUnit,
    RoundingMode roundingMode = RoundingMode.nearest1,
  }) {
    _requirePositive(rate.price, 'Rate');
    if (amount < Decimal.zero) {
      throw CalculationException('Amount cannot be negative.');
    }

    final baseQuantity = Dec.div(amount, rate.pricePerBase);
    final unit = displayUnit ??
        conversions.bestDisplayUnit(baseQuantity, rate.dimension);

    if (!unit.isCompatibleWith(rate.unit)) {
      throw IncompatibleUnitException(rate.unit, unit);
    }

    final exact = conversions.fromBase(baseQuantity, unit);
    final rounded = rounding.apply(exact, roundingMode, exactScale: 3);
    final priceOfRounded =
        Dec.money(conversions.toBase(rounded, unit) * rate.pricePerBase);

    return QuantityResult(
      amount: amount,
      rate: rate,
      exactBaseQuantity: baseQuantity,
      displayUnit: unit,
      exactQuantity: exact,
      roundedQuantity: rounded,
      priceOfRounded: priceOfRounded,
      difference: Dec.money(priceOfRounded - amount),
    );
  }

  /// Quantity → ₹.
  ///
  /// 350 g at ₹70/kg  ->  350 × (70 ÷ 1000)  =  ₹24.50
  PriceResult priceForQuantity({
    required Decimal quantity,
    required MeasurementUnit quantityUnit,
    required Rate rate,
    RoundingMode roundingMode = RoundingMode.exact,
  }) {
    _requirePositive(rate.price, 'Rate');
    if (quantity < Decimal.zero) {
      throw CalculationException('Quantity cannot be negative.');
    }
    if (!quantityUnit.isCompatibleWith(rate.unit)) {
      throw IncompatibleUnitException(quantityUnit, rate.unit);
    }

    final base = conversions.toBase(quantity, quantityUnit);
    final exact = Dec.money(base * rate.pricePerBase);
    final rounded = rounding.applyToMoney(exact, roundingMode);

    return PriceResult(
      quantity: quantity,
      quantityUnit: quantityUnit,
      rate: rate,
      exactPrice: exact,
      roundedPrice: rounded,
      difference: Dec.money(rounded - exact),
    );
  }

  /// Gross − tare, returned in base units plus an optional price.
  TareResult netWeight({
    required Decimal gross,
    required MeasurementUnit grossUnit,
    required Decimal tare,
    required MeasurementUnit tareUnit,
    Rate? rate,
  }) {
    if (!grossUnit.isCompatibleWith(tareUnit)) {
      throw IncompatibleUnitException(grossUnit, tareUnit);
    }
    final netBase = conversions.toBase(gross, grossUnit) -
        conversions.toBase(tare, tareUnit);
    if (netBase < Decimal.zero) {
      throw CalculationException('Container weight is more than gross weight.');
    }
    final unit = conversions.bestDisplayUnit(netBase, grossUnit.dimension);
    return TareResult(
      netBaseQuantity: netBase,
      displayUnit: unit,
      netQuantity: conversions.fromBase(netBase, unit),
      price: rate == null ? null : Dec.money(netBase * rate.pricePerBase),
    );
  }

  void _requirePositive(Decimal v, String what) {
    if (v <= Decimal.zero) {
      throw CalculationException('$what must be greater than zero.');
    }
  }
}

class TareResult {
  const TareResult({
    required this.netBaseQuantity,
    required this.displayUnit,
    required this.netQuantity,
    this.price,
  });

  final Decimal netBaseQuantity;
  final MeasurementUnit displayUnit;
  final Decimal netQuantity;
  final Decimal? price;
}

class CalculationException implements Exception {
  CalculationException(this.message);
  final String message;
  @override
  String toString() => message;
}
