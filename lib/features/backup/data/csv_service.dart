import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';

/// RFC 4180 style CSV, written by hand rather than pulled in as a package.
///
/// The rules are short and the failure modes matter: a product named
/// `Atta, Chakki` or a note containing a newline must survive a round trip,
/// or an export silently corrupts the shop's data the moment it is reopened.
class Csv {
  const Csv._();

  static String encode(List<List<String>> rows) =>
      rows.map((row) => row.map(escapeField).join(',')).join('\r\n');

  static String escapeField(String value) {
    final needsQuotes = value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuotes) return value;
    return '"${value.replaceAll('"', '""')}"';
  }

  /// Parses CSV text into rows, honouring quoted fields, escaped quotes and
  /// newlines inside quotes.
  static List<List<String>> parse(String source) {
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();

    var inQuotes = false;
    var i = 0;

    void endField() {
      row.add(field.toString());
      field.clear();
    }

    void endRow() {
      endField();
      // A trailing newline should not produce a phantom empty row.
      if (row.length > 1 || row.first.isNotEmpty) rows.add(row);
      row = <String>[];
    }

    while (i < source.length) {
      final char = source[i];

      if (inQuotes) {
        if (char == '"') {
          if (i + 1 < source.length && source[i + 1] == '"') {
            field.write('"');
            i += 2;
            continue;
          }
          inQuotes = false;
          i++;
          continue;
        }
        field.write(char);
        i++;
        continue;
      }

      switch (char) {
        case '"':
          inQuotes = true;
          i++;
        case ',':
          endField();
          i++;
        case '\r':
          // Handles CRLF and a lone CR.
          if (i + 1 < source.length && source[i + 1] == '\n') i++;
          endRow();
          i++;
        case '\n':
          endRow();
          i++;
        default:
          field.write(char);
          i++;
      }
    }

    if (field.isNotEmpty || row.isNotEmpty) endRow();
    return rows;
  }
}

/// Outcome of importing a file. Reported per row so one bad line never stops
/// the rest of the import, and the user learns exactly which lines failed.
class ImportReport {
  ImportReport();

  int imported = 0;
  int skipped = 0;
  final List<String> failures = [];

  int get failed => failures.length;
  int get total => imported + skipped + failed;

  void recordFailure(int lineNumber, String reason) =>
      failures.add('Line $lineNumber: $reason');

  String get summary =>
      '$imported imported, $skipped skipped, $failed failed';
}

/// A product row as it appears in a CSV file.
class ProductCsvRow {
  const ProductCsvRow({
    required this.name,
    required this.sellingPrice,
    required this.unitId,
    this.localName,
    this.aliases = const [],
    this.purchasePrice,
    this.barcode,
  });

  final String name;
  final Decimal sellingPrice;
  final String unitId;
  final String? localName;
  final List<String> aliases;
  final Decimal? purchasePrice;
  final String? barcode;

  static const header = [
    'name',
    'local_name',
    'aliases',
    'selling_price',
    'unit',
    'purchase_price',
    'barcode',
  ];

  List<String> toCsvRow() => [
        name,
        localName ?? '',
        aliases.join('|'),
        sellingPrice.toString(),
        unitId,
        purchasePrice?.toString() ?? '',
        barcode ?? '',
      ];
}

/// Validates and converts CSV rows into products.
class ProductCsvParser {
  const ProductCsvParser({required this.knownUnitIds});

  /// Unit ids the app recognises, so a typo in the unit column is caught at
  /// import time rather than producing a product nobody can price.
  final Set<String> knownUnitIds;

  ({List<ProductCsvRow> rows, ImportReport report}) parse(String source) {
    final report = ImportReport();
    final parsed = Csv.parse(source);
    final rows = <ProductCsvRow>[];

    if (parsed.isEmpty) return (rows: rows, report: report);

    // Accept files with or without a header line.
    final first = parsed.first.map((c) => c.trim().toLowerCase()).toList();
    final hasHeader = first.contains('name');
    final dataRows = hasHeader ? parsed.skip(1).toList() : parsed;
    final startLine = hasHeader ? 2 : 1;

    final seenNames = <String>{};

    for (var i = 0; i < dataRows.length; i++) {
      final line = startLine + i;
      final cells = dataRows[i];

      if (cells.every((c) => c.trim().isEmpty)) {
        report.skipped++;
        continue;
      }

      if (cells.length < 5) {
        report.recordFailure(line,
            'expected at least 5 columns, found ${cells.length}',);
        continue;
      }

      final name = cells[0].trim();
      if (name.isEmpty) {
        report.recordFailure(line, 'name is empty');
        continue;
      }

      // A duplicate inside one file is almost always a mistake, and importing
      // both would leave two products the search cannot tell apart.
      if (!seenNames.add(name.toLowerCase())) {
        report.recordFailure(line, 'duplicate name "$name" in this file');
        continue;
      }

      final price = Dec.tryParse(cells[3]);
      if (price == null) {
        report.recordFailure(line, 'price "${cells[3]}" is not a number');
        continue;
      }
      if (price <= Decimal.zero) {
        report.recordFailure(line, 'price must be greater than zero');
        continue;
      }

      final unitId = cells[4].trim();
      if (!knownUnitIds.contains(unitId)) {
        report.recordFailure(line, 'unknown unit "$unitId"');
        continue;
      }

      rows.add(
        ProductCsvRow(
          name: name,
          localName: cells[1].trim().isEmpty ? null : cells[1].trim(),
          aliases: cells[2]
              .split('|')
              .map((a) => a.trim())
              .where((a) => a.isNotEmpty)
              .toList(),
          sellingPrice: price,
          unitId: unitId,
          purchasePrice:
              cells.length > 5 ? Dec.tryParse(cells[5]) : null,
          barcode: cells.length > 6 && cells[6].trim().isNotEmpty
              ? cells[6].trim()
              : null,
        ),
      );
      report.imported++;
    }

    return (rows: rows, report: report);
  }
}
