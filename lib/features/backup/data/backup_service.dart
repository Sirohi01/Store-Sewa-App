import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../database/app_database.dart';
import '../domain/backup_manifest.dart';

class BackupResult {
  const BackupResult({required this.file, required this.manifest});

  final File file;
  final BackupManifest manifest;
}

/// Creates and restores full local backups.
///
/// This is the only safety net the shopkeeper has. There is no server, so a
/// lost phone is lost data unless a backup exists somewhere else. Every step
/// here is written to fail safely rather than to fail quietly.
class BackupService {
  BackupService(this._db, {required this.appVersion, this.shopName = ''});

  final AppDatabase _db;
  final String appVersion;
  final String shopName;

  static const _manifestName = 'manifest.json';
  static const _databaseName = 'database.sqlite';
  static const _preferencesName = 'preferences.json';

  /// Writes a versioned archive containing the database and preferences.
  Future<BackupResult> create({
    Map<String, Object?> preferences = const {},
  }) async {
    // Without this, the copied file can be missing every transaction still
    // sitting in the write-ahead log — a backup that opens fine and silently
    // lacks today's sales.
    await _db.checkpointForBackup();

    final dbFile = await AppDatabase.databaseFile();
    if (!dbFile.existsSync()) {
      throw const BackupValidationException('No database to back up yet.');
    }

    final bytes = await dbFile.readAsBytes();
    final digest = sha256.convert(bytes).toString();

    final manifest = BackupManifest(
      backupFormatVersion: BackupManifest.currentFormatVersion,
      databaseSchemaVersion: _db.schemaVersion,
      appVersion: appVersion,
      createdAt: DateTime.now(),
      shopName: shopName,
      rowCounts: await _rowCounts(),
      databaseSha256: digest,
      databaseBytes: bytes.length,
    );

    final archive = Archive()
      ..addFile(
        ArchiveFile(
          _manifestName,
          manifest.encode().length,
          utf8.encode(manifest.encode()),
        ),
      )
      ..addFile(ArchiveFile(_databaseName, bytes.length, bytes));

    final prefsJson = jsonEncode(preferences);
    archive.addFile(
      ArchiveFile(
        _preferencesName,
        prefsJson.length,
        utf8.encode(prefsJson),
      ),
    );

    final outDir = await getApplicationDocumentsDirectory();
    final file = File(p.join(outDir.path, _fileName(manifest.createdAt)));
    await file.writeAsBytes(ZipEncoder().encode(archive)!);

    return BackupResult(file: file, manifest: manifest);
  }

  /// Reads a manifest without restoring, so the UI can show the user what
  /// they are about to overwrite before they confirm.
  Future<BackupManifest> inspect(File archiveFile) async {
    final archive = ZipDecoder().decodeBytes(await archiveFile.readAsBytes());
    final manifestEntry = _entry(archive, _manifestName);
    return BackupManifest.decode(
      utf8.decode(manifestEntry.content as List<int>),
    );
  }

  /// Validates, then replaces the live database.
  ///
  /// The current database is copied aside first. If anything fails partway
  /// through the swap, the copy is put back, so a failed restore leaves the
  /// shop exactly where it started rather than with no data at all.
  Future<BackupManifest> restore(File archiveFile) async {
    final archive = ZipDecoder().decodeBytes(await archiveFile.readAsBytes());

    final manifest = BackupManifest.decode(
      utf8.decode(_entry(archive, _manifestName).content as List<int>),
    );
    final dbBytes = _entry(archive, _databaseName).content as List<int>;

    manifest.validateForRestore(
      currentSchemaVersion: _db.schemaVersion,
      actualSha256: sha256.convert(dbBytes).toString(),
      actualBytes: dbBytes.length,
    );

    final liveFile = await AppDatabase.databaseFile();
    final rollback = File('${liveFile.path}.rollback');

    // Close before swapping. Overwriting an open SQLite file leaves the
    // running connection pointing at bytes that no longer belong to it.
    await _db.close();

    try {
      if (liveFile.existsSync()) {
        await liveFile.copy(rollback.path);
      }

      await liveFile.writeAsBytes(dbBytes, flush: true);

      // The WAL and shared-memory files belong to the replaced database.
      // Leaving them would let SQLite replay the old log over the new file.
      for (final suffix in ['-wal', '-shm']) {
        final sidecar = File('${liveFile.path}$suffix');
        if (sidecar.existsSync()) await sidecar.delete();
      }

      if (rollback.existsSync()) await rollback.delete();
      return manifest;
    } catch (e) {
      if (rollback.existsSync()) {
        await rollback.copy(liveFile.path);
        await rollback.delete();
      }
      throw BackupValidationException(
        'Restore failed and your original data was put back. ($e)',
      );
    }
  }

  Future<List<File>> listLocalBackups() async {
    final dir = await getApplicationDocumentsDirectory();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => p.basename(f.path).startsWith('pramod_kirana_backup_'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  ArchiveFile _entry(Archive archive, String name) {
    for (final file in archive.files) {
      if (file.name == name) return file;
    }
    throw BackupValidationException(
      'This file is not a Pramod Kirana backup ("$name" is missing).',
    );
  }

  Future<Map<String, int>> _rowCounts() async {
    Future<int> count(String table) async {
      final result = await _db
          .customSelect('SELECT COUNT(*) AS c FROM $table')
          .getSingle();
      return result.read<int>('c');
    }

    return {
      'products': await count('products'),
      'customers': await count('customers'),
      'bills': await count('bills'),
      'bill_items': await count('bill_items'),
      'khata_entries': await count('khata_entries'),
      'stock_movements': await count('stock_movements'),
      'expenses': await count('expenses'),
    };
  }

  static String _fileName(DateTime at) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'pramod_kirana_backup_${at.year}_${two(at.month)}_${two(at.day)}'
        '_${two(at.hour)}${two(at.minute)}.zip';
  }
}
