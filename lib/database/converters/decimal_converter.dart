import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

/// Stores [Decimal] as TEXT.
///
/// This is the single most important decision in the schema. SQLite's REAL is
/// a 64-bit binary float: writing 285.714286 to a REAL column and reading it
/// back gives 285.71428599999998, which reintroduces exactly the error the
/// whole domain layer exists to avoid. TEXT round-trips the digits untouched.
///
/// The cost is that SQL cannot SUM() these columns directly. That is
/// deliberate — aggregation happens in Dart over Decimal, or via CAST in a
/// reporting query where a paisa of drift is acceptable and documented.
class DecimalConverter extends TypeConverter<Decimal, String> {
  const DecimalConverter();

  @override
  Decimal fromSql(String fromDb) => Decimal.parse(fromDb);

  @override
  String toSql(Decimal value) => value.toString();
}

/// Nullable variant for optional money columns (purchase price, MRP).
class NullableDecimalConverter extends TypeConverter<Decimal?, String?> {
  const NullableDecimalConverter();

  @override
  Decimal? fromSql(String? fromDb) =>
      fromDb == null ? null : Decimal.parse(fromDb);

  @override
  String? toSql(Decimal? value) => value?.toString();
}

/// Stores a `List<String>` as a newline-joined blob. Used only for product
/// aliases, where the list is short, always read whole, and never queried by
/// element — a join table would cost more than it returns.
class StringListConverter extends TypeConverter<List<String>, String> {
  const StringListConverter();

  @override
  List<String> fromSql(String fromDb) =>
      fromDb.isEmpty ? const [] : fromDb.split('\n');

  @override
  String toSql(List<String> value) => value.join('\n');
}
