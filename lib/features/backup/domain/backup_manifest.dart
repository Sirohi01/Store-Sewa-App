import 'dart:convert';

/// Describes a backup archive.
///
/// Written first and read first. A restore validates this before touching a
/// single byte of the user's data, so a truncated or foreign archive fails
/// while the existing database is still intact.
class BackupManifest {
  const BackupManifest({
    required this.backupFormatVersion,
    required this.databaseSchemaVersion,
    required this.appVersion,
    required this.createdAt,
    required this.shopName,
    required this.rowCounts,
    required this.databaseSha256,
    required this.databaseBytes,
  });

  /// Bumped when the archive *layout* changes. Independent of the database
  /// schema version, because either can change without the other.
  static const currentFormatVersion = 1;

  final int backupFormatVersion;
  final int databaseSchemaVersion;
  final String appVersion;
  final DateTime createdAt;
  final String shopName;
  final Map<String, int> rowCounts;
  final String databaseSha256;
  final int databaseBytes;

  Map<String, dynamic> toJson() => {
        'backupFormatVersion': backupFormatVersion,
        'databaseSchemaVersion': databaseSchemaVersion,
        'appVersion': appVersion,
        'createdAt': createdAt.toIso8601String(),
        'shopName': shopName,
        'rowCounts': rowCounts,
        'databaseSha256': databaseSha256,
        'databaseBytes': databaseBytes,
      };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  static BackupManifest decode(String source) {
    final Object? raw = jsonDecode(source);
    if (raw is! Map<String, dynamic>) {
      throw const BackupValidationException('The manifest is not readable.');
    }

    Object? require(String key) {
      final value = raw[key];
      if (value == null) {
        throw BackupValidationException('The manifest is missing "$key".');
      }
      return value;
    }

    try {
      return BackupManifest(
        backupFormatVersion: require('backupFormatVersion')! as int,
        databaseSchemaVersion: require('databaseSchemaVersion')! as int,
        appVersion: require('appVersion')! as String,
        createdAt: DateTime.parse(require('createdAt')! as String),
        shopName: (raw['shopName'] as String?) ?? '',
        rowCounts: {
          for (final entry
              in ((raw['rowCounts'] as Map?) ?? const {}).entries)
            entry.key.toString(): (entry.value as num).toInt(),
        },
        databaseSha256: require('databaseSha256')! as String,
        databaseBytes: require('databaseBytes')! as int,
      );
    } on BackupValidationException {
      rethrow;
    } catch (_) {
      throw const BackupValidationException(
          'The manifest is damaged or from an unsupported version.',);
    }
  }

  /// Checks this backup can be restored by the running app.
  ///
  /// Throws rather than returning a bool so a caller cannot accidentally
  /// ignore the result and proceed with a bad archive.
  void validateForRestore({
    required int currentSchemaVersion,
    required String actualSha256,
    required int actualBytes,
  }) {
    if (backupFormatVersion > currentFormatVersion) {
      throw const BackupValidationException(
        'This backup was made by a newer version of the app. '
        'Please update the app and try again.',
      );
    }

    // A newer schema means the archive holds tables and columns this build
    // does not know about. Migrations only run forward.
    if (databaseSchemaVersion > currentSchemaVersion) {
      throw const BackupValidationException(
        'This backup is from a newer version of the app. '
        'Please update the app and try again.',
      );
    }

    if (actualBytes != databaseBytes) {
      throw const BackupValidationException(
        'The backup file is incomplete. Nothing was changed.',
      );
    }

    if (actualSha256.toLowerCase() != databaseSha256.toLowerCase()) {
      // A backup that opens but is silently missing recent transactions is
      // the worst outcome, because it looks like it worked. Fail loudly.
      throw const BackupValidationException(
        'The backup file is damaged. Nothing was changed.',
      );
    }
  }

  int get totalRows =>
      rowCounts.values.fold(0, (sum, count) => sum + count);
}

class BackupValidationException implements Exception {
  const BackupValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}
