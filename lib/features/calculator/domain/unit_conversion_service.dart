import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';
import 'units.dart';

/// A product-specific bridge between two dimensions, e.g. milk sold by volume
/// but stocked by weight. Without one of these, cross-dimension conversion is
/// refused — `kg` never silently becomes `L`.
class ProductConversion {
  const ProductConversion({
    required this.fromUnitId,
    required this.toUnitId,
    required this.factor,
  });

  final String fromUnitId;
  final String toUnitId;

  /// How many `toUnit` one `fromUnit` equals.
  final String factor;

  Decimal get value => Dec.parse(factor);
}

/// The only class permitted to convert between units. Screens, widgets and
/// repositories call this; they never multiply factors themselves.
class UnitConversionService {
  UnitConversionService(
    this.registry, {
    List<ProductConversion> bridges = const [],
  }) : _bridges = bridges;

  final UnitRegistry registry;
  final List<ProductConversion> _bridges;

  /// Converts [value] from one unit to another within the same dimension.
  ///
  /// Both directions route through the dimension's base unit, so adding a new
  /// unit only requires stating its factor once.
  Decimal convert(Decimal value, MeasurementUnit from, MeasurementUnit to) {
    if (from == to) return value;
    if (!from.isCompatibleWith(to)) {
      final bridged = _tryBridge(value, from, to);
      if (bridged != null) return bridged;
      throw IncompatibleUnitException(from, to);
    }
    final inBase = value * from.factor;
    return Dec.div(inBase, to.factor);
  }

  Decimal convertById(Decimal value, String fromId, String toId) =>
      convert(value, registry.require(fromId), registry.require(toId));

  /// Converts a value into its dimension's base unit (g / ml / pc / mm).
  /// This is the form everything is persisted in.
  Decimal toBase(Decimal value, MeasurementUnit from) => value * from.factor;

  Decimal fromBase(Decimal baseValue, MeasurementUnit to) =>
      Dec.div(baseValue, to.factor);

  Decimal? _tryBridge(Decimal value, MeasurementUnit from, MeasurementUnit to) {
    for (final b in _bridges) {
      final bFrom = registry.lookup(b.fromUnitId);
      final bTo = registry.lookup(b.toUnitId);
      if (bFrom == null || bTo == null) continue;

      if (bFrom.dimension == from.dimension && bTo.dimension == to.dimension) {
        final inBridgeFrom = convert(value, from, bFrom);
        return convert(inBridgeFrom * b.value, bTo, to);
      }
      if (bTo.dimension == from.dimension && bFrom.dimension == to.dimension) {
        final inBridgeTo = convert(value, from, bTo);
        return convert(Dec.div(inBridgeTo, b.value), bFrom, to);
      }
    }
    return null;
  }

  /// Picks the friendliest unit for displaying a base-unit quantity.
  /// 285.714 g stays grams; 24714.28 g becomes 24.714 kg.
  MeasurementUnit bestDisplayUnit(Decimal baseValue, UnitDimension dimension) {
    final abs = baseValue.abs();
    switch (dimension) {
      case UnitDimension.weight:
        if (abs >= Dec.of(100000)) return Units.quintal;
        if (abs >= Dec.thousand) return Units.kilogram;
        return Units.gram;
      case UnitDimension.volume:
        if (abs >= Dec.thousand) return Units.litre;
        return Units.millilitre;
      case UnitDimension.length:
        if (abs >= Dec.thousand) return Units.metre;
        if (abs >= Dec.of(10)) return Units.centimetre;
        return Units.millimetre;
      case UnitDimension.count:
        return Units.piece;
    }
  }
}
