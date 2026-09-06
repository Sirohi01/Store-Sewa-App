import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pramod_kirana_sahayak/features/backup/data/csv_service.dart';
import 'package:pramod_kirana_sahayak/features/backup/domain/backup_manifest.dart';

Decimal d(String s) => Decimal.parse(s);

void main() {
  group('CSV encoding', () {
    test('plain values are written unquoted', () {
      expect(
        Csv.encode([
          ['Sugar', '70', 'kg'],
        ]),
        'Sugar,70,kg',
      );
    });

    test('a comma inside a value is quoted, not left to split the row', () {
      expect(Csv.escapeField('Atta, Chakki'), '"Atta, Chakki"');
    });

    test('embedded quotes are doubled', () {
      expect(Csv.escapeField('5" pipe'), '"5"" pipe"');
    });

    test('newlines inside a value are quoted', () {
      expect(Csv.escapeField('line1\nline2'), '"line1\nline2"');
    });
  });

  group('CSV parsing', () {
    test('splits simple rows', () {
      final rows = Csv.parse('a,b,c\r\nd,e,f');
      expect(rows, [
        ['a', 'b', 'c'],
        ['d', 'e', 'f'],
      ]);
    });

    test('a quoted comma stays inside its field', () {
      final rows = Csv.parse('"Atta, Chakki",40,kg');
      expect(rows.first, ['Atta, Chakki', '40', 'kg']);
    });

    test('doubled quotes decode to one quote', () {
      final rows = Csv.parse('"5"" pipe",120,pc');
      expect(rows.first.first, '5" pipe');
    });

    test('a newline inside quotes does not start a new row', () {
      final rows = Csv.parse('"note\nline two",5');
      expect(rows.length, 1);
      expect(rows.first.first, 'note\nline two');
    });

    test('handles LF, CRLF and a trailing newline without phantom rows', () {
      expect(Csv.parse('a,b\nc,d\n').length, 2);
      expect(Csv.parse('a,b\r\nc,d\r\n').length, 2);
    });

    test('empty fields are preserved', () {
      expect(Csv.parse('a,,c').first, ['a', '', 'c']);
    });
  });

  group('CSV round trip', () {
    test('awkward values survive encode then parse', () {
      final original = [
        ['Atta, Chakki', 'गेहूं का आटा', 'note "quoted"'],
        ['Multi\nline', '', 'plain'],
      ];

      final decoded = Csv.parse(Csv.encode(original));
      expect(decoded, original);
    });
  });

  group('product import', () {
    const parser = ProductCsvParser(
      knownUnitIds: {'kg', 'g', 'l', 'ml', 'pc', 'dozen'},
    );

    test('imports valid rows and reports the count', () {
      final result = parser.parse(
        'name,local_name,aliases,selling_price,unit\n'
        'Sugar,चीनी,Cheeni|Sakkar,70,kg\n'
        'Rice,चावल,,60,kg\n',
      );

      expect(result.report.imported, 2);
      expect(result.report.failed, 0);
      expect(result.rows.first.name, 'Sugar');
      expect(result.rows.first.sellingPrice, d('70'));
      expect(result.rows.first.aliases, ['Cheeni', 'Sakkar']);
    });

    test('works without a header line', () {
      final result = parser.parse('Sugar,,,70,kg\n');
      expect(result.report.imported, 1);
    });

    test('one bad row does not stop the rest of the file', () {
      final result = parser.parse(
        'name,local_name,aliases,selling_price,unit\n'
        'Sugar,,,70,kg\n'
        'Broken,,,abc,kg\n'
        'Rice,,,60,kg\n',
      );

      expect(result.report.imported, 2);
      expect(result.report.failed, 1);
      expect(result.report.failures.first, contains('Line 3'));
      expect(result.report.failures.first, contains('not a number'));
    });

    test('rejects an unknown unit rather than creating an unpriceable product',
        () {
      final result = parser.parse('Sugar,,,70,kilogram\n');
      expect(result.report.imported, 0);
      expect(result.report.failures.first, contains('unknown unit'));
    });

    test('rejects a zero or negative price', () {
      final result = parser.parse('Sugar,,,0,kg\nRice,,,-5,kg\n');
      expect(result.report.imported, 0);
      expect(result.report.failed, 2);
    });

    test('rejects a duplicate name within the same file', () {
      final result = parser.parse('Sugar,,,70,kg\nSugar,,,72,kg\n');
      expect(result.report.imported, 1);
      expect(result.report.failures.first, contains('duplicate'));
    });

    test('blank lines are skipped, not failed', () {
      final result = parser.parse('Sugar,,,70,kg\n\nRice,,,60,kg\n');
      expect(result.report.imported, 2);
      expect(result.report.failed, 0);
    });

    test('a short row is reported with its column count', () {
      final result = parser.parse('Sugar,70\n');
      expect(result.report.failures.first, contains('found 2'));
    });

    test('an empty file yields an empty report rather than throwing', () {
      final result = parser.parse('');
      expect(result.report.total, 0);
      expect(result.rows, isEmpty);
    });
  });

  group('backup manifest', () {
    BackupManifest sample({
      int formatVersion = 1,
      int schemaVersion = 1,
      String sha = 'abc123',
      int bytes = 1024,
    }) =>
        BackupManifest(
          backupFormatVersion: formatVersion,
          databaseSchemaVersion: schemaVersion,
          appVersion: '0.1.0',
          createdAt: DateTime(2026, 9, 3, 18, 30),
          shopName: 'Pramod Kirana Store',
          rowCounts: const {'products': 214, 'bills': 3820},
          databaseSha256: sha,
          databaseBytes: bytes,
        );

    test('survives an encode and decode round trip', () {
      final decoded = BackupManifest.decode(sample().encode());

      expect(decoded.databaseSha256, 'abc123');
      expect(decoded.rowCounts['bills'], 3820);
      expect(decoded.createdAt, DateTime(2026, 9, 3, 18, 30));
      expect(decoded.totalRows, 4034);
    });

    test('a matching checksum and size validates', () {
      expect(
        () => sample().validateForRestore(
          currentSchemaVersion: 1,
          actualSha256: 'abc123',
          actualBytes: 1024,
        ),
        returnsNormally,
      );
    });

    test('a mismatched checksum is refused', () {
      expect(
        () => sample().validateForRestore(
          currentSchemaVersion: 1,
          actualSha256: 'deadbeef',
          actualBytes: 1024,
        ),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('a truncated file is caught by the size check', () {
      expect(
        () => sample().validateForRestore(
          currentSchemaVersion: 1,
          actualSha256: 'abc123',
          actualBytes: 512,
        ),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('a backup from a newer schema is refused, not attempted', () {
      // Migrations only run forward, so a newer archive holds tables this
      // build cannot read.
      expect(
        () => sample(schemaVersion: 5).validateForRestore(
          currentSchemaVersion: 1,
          actualSha256: 'abc123',
          actualBytes: 1024,
        ),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('an older schema is accepted, to be migrated forward after restore',
        () {
      expect(
        () => sample(schemaVersion: 1).validateForRestore(
          currentSchemaVersion: 3,
          actualSha256: 'abc123',
          actualBytes: 1024,
        ),
        returnsNormally,
      );
    });

    test('a newer archive format is refused', () {
      expect(
        () => sample(formatVersion: 99).validateForRestore(
          currentSchemaVersion: 1,
          actualSha256: 'abc123',
          actualBytes: 1024,
        ),
        throwsA(isA<BackupValidationException>()),
      );
    });

    test('a manifest missing a required field fails with a clear message', () {
      expect(
        () => BackupManifest.decode('{"appVersion":"0.1.0"}'),
        throwsA(
          predicate(
            (e) =>
                e is BackupValidationException && e.message.contains('missing'),
          ),
        ),
      );
    });

    test('garbage input is rejected rather than half-parsed', () {
      expect(
        () => BackupManifest.decode('not json at all'),
        throwsA(isA<Object>()),
      );
    });
  });
}
