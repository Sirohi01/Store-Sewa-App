import 'package:drift/drift.dart';

import '../converters/decimal_converter.dart';

mixin _Identified on Table {
  TextColumn get id => text()();

  @override
  Set<Column> get primaryKey => {id};
}

class Categories extends Table with _Identified {
  TextColumn get name => text()();
  TextColumn get localName => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isBuiltIn => boolean().withDefault(const Constant(false))();
}

class CustomUnits extends Table with _Identified {
  TextColumn get code => text()();
  TextColumn get dimension => text()(); // weight | volume | count | length
  TextColumn get factorToBase => text().map(const DecimalConverter())();
  TextColumn get baseUnitId => text()();
  TextColumn get containsQuantity => text().map(const DecimalConverter())();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('DbProduct')
class Products extends Table with _Identified {
  TextColumn get name => text()();
  TextColumn get localName => text().nullable()();
  TextColumn get aliases =>
      text().map(const StringListConverter()).withDefault(const Constant(''))();
  TextColumn get searchIndex => text()();

  TextColumn get categoryId => text()
      .nullable()
      .references(Categories, #id, onDelete: KeyAction.setNull)();

  TextColumn get sellingPrice => text().map(const DecimalConverter())();
  TextColumn get priceUnitId => text()();
  TextColumn get purchasePrice =>
      text().nullable().map(const NullableDecimalConverter())();
  TextColumn get mrp =>
      text().nullable().map(const NullableDecimalConverter())();

  BoolColumn get trackStock => boolean().withDefault(const Constant(false))();

  /// Always in the dimension's base unit (g / ml / pc / mm).
  TextColumn get currentBaseStock =>
      text().nullable().map(const NullableDecimalConverter())();
  TextColumn get minimumBaseStock =>
      text().nullable().map(const NullableDecimalConverter())();

  TextColumn get barcode => text().nullable()();
  TextColumn get imagePath => text().nullable()();
  TextColumn get gstPercent =>
      text().nullable().map(const NullableDecimalConverter())();
  BoolColumn get trackExpiry => boolean().withDefault(const Constant(false))();
  TextColumn get notes => text().nullable()();

  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get lastUsedAt => dateTime().nullable()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

class ProductRateHistory extends Table with _Identified {
  TextColumn get productId =>
      text().references(Products, #id, onDelete: KeyAction.cascade)();
  TextColumn get oldPrice => text().map(const DecimalConverter())();
  TextColumn get newPrice => text().map(const DecimalConverter())();
  TextColumn get unitId => text()();
  DateTimeColumn get changedAt => dateTime()();
}

class Customers extends Table with _Identified {
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get searchIndex => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
}

class Suppliers extends Table with _Identified {
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get company => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get searchIndex => text()();
  DateTimeColumn get createdAt => dateTime()();
}
