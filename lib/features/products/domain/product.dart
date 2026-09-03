import 'package:decimal/decimal.dart';

import '../../calculator/domain/calculator_engine.dart';
import '../../calculator/domain/units.dart';

/// A sellable item.
///
/// Only [name], [sellingPrice] and [priceUnitId] are required — a shopkeeper
/// adding "Sugar ₹70/kg" mid-transaction must not be stopped by a form.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.sellingPrice,
    required this.priceUnitId,
    this.localName,
    this.aliases = const [],
    this.categoryId,
    this.purchasePrice,
    this.mrp,
    this.trackStock = false,
    this.currentBaseStock,
    this.minimumBaseStock,
    this.barcode,
    this.imagePath,
    this.gstPercent,
    this.trackExpiry = false,
    this.notes,
    this.isFavorite = false,
    this.isActive = true,
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;

  /// Name in the shop's own language, e.g. चीनी.
  final String? localName;

  /// Alternate names the search should match: Sugar / Cheeni / चीनी.
  final List<String> aliases;

  final String? categoryId;
  final Decimal sellingPrice;

  /// The unit the price is quoted against, e.g. `kg`, `dozen`, a custom carton.
  final String priceUnitId;

  final Decimal? purchasePrice;
  final Decimal? mrp;

  final bool trackStock;

  /// Stock is always held in the dimension's base unit (g / ml / pc / mm) so a
  /// loose sale can deduct a fractional amount without a unit round-trip.
  final Decimal? currentBaseStock;
  final Decimal? minimumBaseStock;

  final String? barcode;
  final String? imagePath;
  final Decimal? gstPercent;
  final bool trackExpiry;
  final String? notes;
  final bool isFavorite;
  final bool isActive;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  Rate rate(UnitRegistry registry) =>
      Rate(price: sellingPrice, unit: registry.require(priceUnitId));

  /// Lowercased haystack used by the search index. Built once at save time
  /// rather than per keystroke.
  String get searchIndex => [
        name,
        if (localName != null) localName!,
        ...aliases,
        if (barcode != null) barcode!,
      ].join(' ').toLowerCase();

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return q.isEmpty || searchIndex.contains(q);
  }
}

/// Append-only log of price changes, so a shopkeeper can see that sugar went
/// ₹65 → ₹68 → ₹70 and when.
class ProductRateChange {
  const ProductRateChange({
    required this.productId,
    required this.oldPrice,
    required this.newPrice,
    required this.unitId,
    required this.changedAt,
  });

  final String productId;
  final Decimal oldPrice;
  final Decimal newPrice;
  final String unitId;
  final DateTime changedAt;

  bool get isIncrease => newPrice > oldPrice;
}

/// Sample catalogue offered during setup. Clearly removable in one action.
class DemoProducts {
  const DemoProducts._();

  static const entries = <({String name, String localName, String price, String unitId})>[
    (name: 'Sugar', localName: 'चीनी', price: '70', unitId: 'kg'),
    (name: 'Rice', localName: 'चावल', price: '60', unitId: 'kg'),
    (name: 'Atta', localName: 'आटा', price: '40', unitId: 'kg'),
    (name: 'Arhar Dal', localName: 'अरहर दाल', price: '130', unitId: 'kg'),
    (name: 'Mustard Oil', localName: 'सरसों तेल', price: '170', unitId: 'l'),
    (name: 'Salt', localName: 'नमक', price: '25', unitId: 'kg'),
    (name: 'Maggi', localName: 'मैगी', price: '14', unitId: 'pc'),
    (name: 'Eggs', localName: 'अंडे', price: '72', unitId: 'dozen'),
  ];
}
