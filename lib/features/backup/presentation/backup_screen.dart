import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../data/backup_service.dart';
import '../data/csv_service.dart';
import '../data/export_service.dart';
import '../domain/backup_manifest.dart';
import '../../../core/widgets/app_widgets.dart';

final backupServiceProvider = Provider<BackupService>((ref) {
  final prefs = ref.watch(preferencesProvider);
  return BackupService(
    ref.watch(databaseProvider),
    appVersion: '0.1.0',
    shopName: prefs.shopName ?? '',
  );
});

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  List<File> _backups = [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final files = await ref.read(backupServiceProvider).listLocalBackups();
    if (mounted) setState(() => _backups = files);
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createBackup() async {
    final s = context.s;
    setState(() => _busy = true);
    try {
      final result = await ref.read(backupServiceProvider).create();
      await _refresh();
      _toast(s.backupCreated(result.manifest.totalRows));
    } on BackupValidationException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast(s.couldNotCreateBackup);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Restore asks twice: once to show what is in the archive, once to confirm
  /// the overwrite. It replaces every record in the app, and there is no
  /// server copy to fall back on.
  Future<void> _restore(File file) async {
    final s = context.s;
    final service = ref.read(backupServiceProvider);

    BackupManifest manifest;
    try {
      manifest = await service.inspect(file);
    } on BackupValidationException catch (e) {
      _toast(e.message);
      return;
    }

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.restoreThisBackupTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.madeAt(_when(manifest.createdAt))),
            const SizedBox(height: AppSpacing.sm),
            Text(
              s.rowCountsSummary(
                manifest.rowCounts['products'] ?? 0,
                manifest.rowCounts['bills'] ?? 0,
                manifest.rowCounts['khata_entries'] ?? 0,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              s.everythingWillBeReplaced,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.replaceMyData),
          ),
        ],
      ),
    );

    if (!(confirmed ?? false)) return;

    setState(() => _busy = true);
    try {
      await service.restore(file);
      if (!mounted) return;
      // The database was closed and swapped underneath the app, so the only
      // safe next step is a fresh start rather than reusing stale handles.
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: Text(s.restoreComplete),
          content: Text(s.closeReopenHint),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.ok),
            ),
          ],
        ),
      );
    } on BackupValidationException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast(s.restoreFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportProductsCsv() async {
    final s = context.s;
    setState(() => _busy = true);
    try {
      final products = await ref.read(productRepositoryProvider).search('');

      final rows = <List<String>>[
        ProductCsvRow.header,
        for (final product in products)
          ProductCsvRow(
            name: product.name,
            localName: product.localName,
            aliases: product.aliases,
            sellingPrice: product.sellingPrice,
            unitId: product.priceUnitId,
            purchasePrice: product.purchasePrice,
            barcode: product.barcode,
          ).toCsvRow(),
      ];

      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'products.csv'));
      await file.writeAsString(Csv.encode(rows));

      await Share.shareXFiles(
        [XFile(file.path)],
        text: s.productsExportText,
      );
    } catch (_) {
      _toast(s.couldNotExportProducts);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Writes one CSV per table and hands the whole set to the share sheet.
  Future<void> _exportEverything() async {
    final s = context.s;
    setState(() => _busy = true);
    try {
      final exports =
          await ExportService(ref.read(databaseProvider)).everything();
      final dir = await getApplicationDocumentsDirectory();

      final files = <XFile>[];
      for (final entry in exports.entries) {
        final file = File(p.join(dir.path, entry.key));
        await file.writeAsString(entry.value);
        files.add(XFile(file.path));
      }

      await Share.shareXFiles(
        files,
        text: s.shopDataExportText,
      );
    } catch (_) {
      _toast(s.couldNotExportData);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _when(DateTime at) => '${at.day}/${at.month}/${at.year} at '
      '${at.hour.toString().padLeft(2, '0')}:'
      '${at.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.backupAndData)),
      body: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                AppCard(
                  color: context.tone.surface(AppTone.warning),
                  child: Padding(
                    padding: EdgeInsets.zero,
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_off_outlined,
                          color: context.tone.content(AppTone.warning),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(s.phoneOnlyWarning),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  onPressed: _busy ? null : _createBackup,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(s.createBackupNow),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _exportProductsCsv,
                  icon: const Icon(Icons.table_view_outlined),
                  label: Text(s.exportProductsAsCsv),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _exportEverything,
                  icon: const Icon(Icons.folder_open_outlined),
                  label: Text(s.exportAllDataAsCsv),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  s.savedBackups,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_backups.isEmpty)
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      title: Text(s.noBackupsYet),
                      subtitle: Text(s.createOneShareHint),
                    ),
                  )
                else
                  for (final file in _backups)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: AppCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          leading: const Icon(Icons.folder_zip_outlined),
                          title: Text(p.basename(file.path)),
                          subtitle: Text(
                            s.kbSize(
                              (file.lengthSync() / 1024).toStringAsFixed(0),
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.share_outlined),
                                onPressed: _busy
                                    ? null
                                    : () => Share.shareXFiles(
                                          [XFile(file.path)],
                                          text: s.backupShareText(s.appName),
                                        ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.restore),
                                onPressed: _busy ? null : () => _restore(file),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
              ],
            ),
            if (_busy)
              const Positioned.fill(
                child: ColoredBox(
                  color: Color(0x66000000),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
