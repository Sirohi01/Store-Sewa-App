import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';

/// The four measurement families the app understands. Units may only be
/// converted within a single dimension unless a product defines an explicit
/// bridge (see `ProductConversion`).
enum UnitDimension { weight, volume, count, length }

/// Base unit per dimension. Everything is stored internally in these:
///   weight -> gram, volume -> millilitre, count -> piece, length -> millimetre
///
/// Chosen so that every common Indian retail unit has an exact decimal factor
/// (mg = 0.001 g is exact in decimal; it would not be in binary floating point).
class MeasurementUnit {
  const MeasurementUnit({
    required this.id,
    required this.dimension,
    required this.code,
    required this.factorToBase,
    this.isCustom = false,
    this.customBaseUnitId,
  });

  /// Stable identifier persisted in the database. Never renumber these.
  final String id;
  final UnitDimension dimension;

  /// Short display code shown next to numbers: `kg`, `ml`, `pc`.
  final String code;

  /// How many base units one of this unit contains, as an exact decimal
  /// string, e.g. kg -> "1000", inch -> "25.4", dozen -> "12".
  final String factorToBase;

  final bool isCustom;

  /// For custom units only: the unit the user defined this one against,
  /// e.g. carton -> packet. Kept for display ("1 carton = 24 packet").
  final String? customBaseUnitId;

  Decimal get factor => Dec.parse(factorToBase);

  bool isCompatibleWith(MeasurementUnit other) => dimension == other.dimension;

  @override
  String toString() => code;

  @override
  bool operator ==(Object other) =>
      other is MeasurementUnit &&
      other.id == id &&
      other.factorToBase == factorToBase;

  @override
  int get hashCode => Object.hash(id, factorToBase);
}

/// Built-in unit catalogue. Custom units live in the database and are merged
/// with these by [UnitRegistry].
class Units {
  const Units._();

  // ---- Weight (base: gram) ----
  static const milligram = MeasurementUnit(
    id: 'mg',
    dimension: UnitDimension.weight,
    code: 'mg',
    factorToBase: '0.001',
  );
  static const gram = MeasurementUnit(
    id: 'g',
    dimension: UnitDimension.weight,
    code: 'g',
    factorToBase: '1',
  );
  static const kilogram = MeasurementUnit(
    id: 'kg',
    dimension: UnitDimension.weight,
    code: 'kg',
    factorToBase: '1000',
  );
  static const quintal = MeasurementUnit(
    id: 'qtl',
    dimension: UnitDimension.weight,
    code: 'qtl',
    factorToBase: '100000',
  );
  static const tonne = MeasurementUnit(
    id: 't',
    dimension: UnitDimension.weight,
    code: 't',
    factorToBase: '1000000',
  );

  // ---- Volume (base: millilitre) ----
  static const millilitre = MeasurementUnit(
    id: 'ml',
    dimension: UnitDimension.volume,
    code: 'ml',
    factorToBase: '1',
  );
  static const centilitre = MeasurementUnit(
    id: 'cl',
    dimension: UnitDimension.volume,
    code: 'cl',
    factorToBase: '10',
  );
  static const litre = MeasurementUnit(
    id: 'l',
    dimension: UnitDimension.volume,
    code: 'L',
    factorToBase: '1000',
  );

  // ---- Count (base: piece) ----
  static const piece = MeasurementUnit(
    id: 'pc',
    dimension: UnitDimension.count,
    code: 'pc',
    factorToBase: '1',
  );
  static const pair = MeasurementUnit(
    id: 'pair',
    dimension: UnitDimension.count,
    code: 'pair',
    factorToBase: '2',
  );
  static const halfDozen = MeasurementUnit(
    id: 'half_dozen',
    dimension: UnitDimension.count,
    code: '½ dz',
    factorToBase: '6',
  );
  static const dozen = MeasurementUnit(
    id: 'dozen',
    dimension: UnitDimension.count,
    code: 'dz',
    factorToBase: '12',
  );

  /// Container-style count units default to 1 piece. A shop that wants
  /// "1 packet = 12 pieces" defines a *custom* unit instead of overriding
  /// these, so two shops never disagree about what `packet` means globally.
  static const packet = MeasurementUnit(
    id: 'packet',
    dimension: UnitDimension.count,
    code: 'pkt',
    factorToBase: '1',
  );
  static const pouch = MeasurementUnit(
    id: 'pouch',
    dimension: UnitDimension.count,
    code: 'pouch',
    factorToBase: '1',
  );
  static const bottle = MeasurementUnit(
    id: 'bottle',
    dimension: UnitDimension.count,
    code: 'btl',
    factorToBase: '1',
  );
  static const box = MeasurementUnit(
    id: 'box',
    dimension: UnitDimension.count,
    code: 'box',
    factorToBase: '1',
  );
  static const carton = MeasurementUnit(
    id: 'carton',
    dimension: UnitDimension.count,
    code: 'ctn',
    factorToBase: '1',
  );
  static const bundle = MeasurementUnit(
    id: 'bundle',
    dimension: UnitDimension.count,
    code: 'bdl',
    factorToBase: '1',
  );
  static const setUnit = MeasurementUnit(
    id: 'set',
    dimension: UnitDimension.count,
    code: 'set',
    factorToBase: '1',
  );
  static const strip = MeasurementUnit(
    id: 'strip',
    dimension: UnitDimension.count,
    code: 'strip',
    factorToBase: '1',
  );
  static const tray = MeasurementUnit(
    id: 'tray',
    dimension: UnitDimension.count,
    code: 'tray',
    factorToBase: '1',
  );
  static const crate = MeasurementUnit(
    id: 'crate',
    dimension: UnitDimension.count,
    code: 'crate',
    factorToBase: '1',
  );
  static const bag = MeasurementUnit(
    id: 'bag',
    dimension: UnitDimension.count,
    code: 'bag',
    factorToBase: '1',
  );
  static const sack = MeasurementUnit(
    id: 'sack',
    dimension: UnitDimension.count,
    code: 'sack',
    factorToBase: '1',
  );

  // ---- Length (base: millimetre) ----
  static const millimetre = MeasurementUnit(
    id: 'mm',
    dimension: UnitDimension.length,
    code: 'mm',
    factorToBase: '1',
  );
  static const centimetre = MeasurementUnit(
    id: 'cm',
    dimension: UnitDimension.length,
    code: 'cm',
    factorToBase: '10',
  );
  static const metre = MeasurementUnit(
    id: 'm',
    dimension: UnitDimension.length,
    code: 'm',
    factorToBase: '1000',
  );
  static const inch = MeasurementUnit(
    id: 'in',
    dimension: UnitDimension.length,
    code: 'in',
    factorToBase: '25.4',
  );
  static const foot = MeasurementUnit(
    id: 'ft',
    dimension: UnitDimension.length,
    code: 'ft',
    factorToBase: '304.8',
  );
  static const yard = MeasurementUnit(
    id: 'yd',
    dimension: UnitDimension.length,
    code: 'yd',
    factorToBase: '914.4',
  );

  static const List<MeasurementUnit> all = [
    milligram,
    gram,
    kilogram,
    quintal,
    tonne,
    millilitre,
    centilitre,
    litre,
    piece,
    pair,
    halfDozen,
    dozen,
    packet,
    pouch,
    bottle,
    box,
    carton,
    bundle,
    setUnit,
    strip,
    tray,
    crate,
    bag,
    sack,
    millimetre,
    centimetre,
    metre,
    inch,
    foot,
    yard,
  ];

  static MeasurementUnit baseOf(UnitDimension d) => switch (d) {
        UnitDimension.weight => gram,
        UnitDimension.volume => millilitre,
        UnitDimension.count => piece,
        UnitDimension.length => millimetre,
      };

  /// Units a shopkeeper actually taps, per dimension. The long tail
  /// (microgram, centilitre, yard) stays available but out of the way.
  static List<MeasurementUnit> commonFor(UnitDimension d) => switch (d) {
        UnitDimension.weight => const [gram, kilogram, quintal],
        UnitDimension.volume => const [millilitre, litre],
        UnitDimension.count => const [piece, dozen, packet, box],
        UnitDimension.length => const [centimetre, metre, foot],
      };
}

/// Merges built-in units with the shop's custom units and resolves ids.
class UnitRegistry {
  UnitRegistry({List<MeasurementUnit> customUnits = const []}) {
    for (final u in Units.all) {
      _byId[u.id] = u;
    }
    for (final u in customUnits) {
      _byId[u.id] = u;
    }
  }

  final Map<String, MeasurementUnit> _byId = {};

  MeasurementUnit? lookup(String id) => _byId[id];

  MeasurementUnit require(String id) {
    final u = _byId[id];
    if (u == null) throw UnknownUnitException(id);
    return u;
  }

  List<MeasurementUnit> forDimension(UnitDimension d) =>
      _byId.values.where((u) => u.dimension == d).toList();

  /// Builds a custom unit such as "1 carton = 24 packet".
  ///
  /// The factor is resolved all the way down to the dimension's base unit at
  /// creation time, so nested definitions (carton -> packet -> piece) collapse
  /// into a single multiplication at calculation time.
  MeasurementUnit defineCustom({
    required String id,
    required String code,
    required String baseUnitId,
    required Decimal containsQuantity,
  }) {
    if (containsQuantity <= Decimal.zero) {
      throw InvalidUnitDefinitionException(
        'Conversion value must be greater than zero.',
      );
    }
    final base = require(baseUnitId);
    final unit = MeasurementUnit(
      id: id,
      dimension: base.dimension,
      code: code,
      factorToBase: (containsQuantity * base.factor).toString(),
      isCustom: true,
      customBaseUnitId: baseUnitId,
    );
    _byId[id] = unit;
    return unit;
  }
}

class UnknownUnitException implements Exception {
  UnknownUnitException(this.unitId);
  final String unitId;
  @override
  String toString() => 'Unknown unit: $unitId';
}

class InvalidUnitDefinitionException implements Exception {
  InvalidUnitDefinitionException(this.message);
  final String message;
  @override
  String toString() => message;
}

class IncompatibleUnitException implements Exception {
  IncompatibleUnitException(this.from, this.to);
  final MeasurementUnit from;
  final MeasurementUnit to;
  @override
  String toString() =>
      'Cannot convert ${from.code} (${from.dimension.name}) to '
      '${to.code} (${to.dimension.name}) without a product-specific conversion.';
}
