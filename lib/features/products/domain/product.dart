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

  static const entries =
      <({String name, String localName, String price, String unitId})>[
    // Staples
    (name: 'Sugar', localName: 'चीनी', price: '70', unitId: 'kg'),
    (name: 'Rice', localName: 'चावल', price: '60', unitId: 'kg'),
    (name: 'Atta', localName: 'आटा', price: '40', unitId: 'kg'),
    (
      name: 'Basmati Rice',
      localName: 'बासमती चावल',
      price: '110',
      unitId: 'kg'
    ),
    (name: 'Maida', localName: 'मैदा', price: '42', unitId: 'kg'),
    (name: 'Suji', localName: 'सूजी', price: '45', unitId: 'kg'),
    (name: 'Poha', localName: 'पोहा', price: '55', unitId: 'kg'),
    (name: 'Besan', localName: 'बेसन', price: '90', unitId: 'kg'),
    // Dals & pulses
    (name: 'Arhar Dal', localName: 'अरहर दाल', price: '130', unitId: 'kg'),
    (name: 'Moong Dal', localName: 'मूंग दाल', price: '120', unitId: 'kg'),
    (name: 'Chana Dal', localName: 'चना दाल', price: '95', unitId: 'kg'),
    (name: 'Urad Dal', localName: 'उड़द दाल', price: '135', unitId: 'kg'),
    (name: 'Masoor Dal', localName: 'मसूर दाल', price: '100', unitId: 'kg'),
    (name: 'Rajma', localName: 'राजमा', price: '140', unitId: 'kg'),
    (
      name: 'Chana (Kabuli)',
      localName: 'काबुली चना',
      price: '110',
      unitId: 'kg'
    ),
    // Oils & ghee
    (name: 'Mustard Oil', localName: 'सरसों तेल', price: '170', unitId: 'l'),
    (
      name: 'Sunflower Oil',
      localName: 'सूरजमुखी तेल',
      price: '150',
      unitId: 'l'
    ),
    (name: 'Refined Oil', localName: 'रिफाइंड तेल', price: '145', unitId: 'l'),
    (name: 'Ghee', localName: 'घी', price: '580', unitId: 'kg'),
    // Spices & masala
    (name: 'Salt', localName: 'नमक', price: '25', unitId: 'kg'),
    (
      name: 'Turmeric Powder',
      localName: 'हल्दी पाउडर',
      price: '220',
      unitId: 'kg'
    ),
    (
      name: 'Red Chilli Powder',
      localName: 'लाल मिर्च पाउडर',
      price: '260',
      unitId: 'kg'
    ),
    (
      name: 'Coriander Powder',
      localName: 'धनिया पाउडर',
      price: '180',
      unitId: 'kg'
    ),
    (name: 'Garam Masala', localName: 'गरम मसाला', price: '400', unitId: 'kg'),
    (name: 'Jeera', localName: 'जीरा', price: '380', unitId: 'kg'),
    // Dairy & bakery
    (name: 'Milk', localName: 'दूध', price: '32', unitId: 'l'),
    (name: 'Paneer', localName: 'पनीर', price: '90', unitId: 'pc'),
    (name: 'Curd', localName: 'दही', price: '30', unitId: 'pc'),
    (name: 'Bread', localName: 'ब्रेड', price: '35', unitId: 'pc'),
    (name: 'Eggs', localName: 'अंडे', price: '72', unitId: 'dozen'),
    (name: 'Butter', localName: 'मक्खन', price: '55', unitId: 'pc'),
    // Snacks & instant food
    (name: 'Maggi', localName: 'मैगी', price: '14', unitId: 'pc'),
    (
      name: 'Parle-G Biscuit',
      localName: 'पार्ले-जी बिस्कुट',
      price: '10',
      unitId: 'pc'
    ),
    (name: 'Namkeen', localName: 'नमकीन', price: '25', unitId: 'pc'),
    (name: 'Tea', localName: 'चाय पत्ती', price: '250', unitId: 'kg'),
    (name: 'Coffee', localName: 'कॉफी', price: '180', unitId: 'pc'),
    // Beverages
    (
      name: 'Soft Drink',
      localName: 'कोल्ड ड्रिंक',
      price: '40',
      unitId: 'bottle'
    ),
    (
      name: 'Mineral Water',
      localName: 'पानी की बोतल',
      price: '20',
      unitId: 'bottle'
    ),
    // Household & personal care
    (
      name: 'Detergent Powder',
      localName: 'डिटर्जेंट पाउडर',
      price: '110',
      unitId: 'kg'
    ),
    (
      name: 'Dish Soap Bar',
      localName: 'बर्तन साबुन',
      price: '15',
      unitId: 'pc'
    ),
    (
      name: 'Bathing Soap',
      localName: 'नहाने का साबुन',
      price: '35',
      unitId: 'pc'
    ),
    (
      name: 'Shampoo Sachet',
      localName: 'शैम्पू पाउच',
      price: '2',
      unitId: 'pouch'
    ),
    (name: 'Toothpaste', localName: 'टूथपेस्ट', price: '55', unitId: 'pc'),
    (name: 'Matchbox', localName: 'माचिस', price: '2', unitId: 'pc'),
    (name: 'Agarbatti', localName: 'अगरबत्ती', price: '30', unitId: 'packet'),
  ];
}
