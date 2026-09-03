import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../calculator/domain/units.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../products/domain/product.dart';
import '../data/csv_service.dart';

/// Imports products from a CSV file.
///
/// Parses and reports first, writes only on confirmation. Showing the user
/// what will happen before touching the database is the difference between a
/// useful import and a destructive one.
class CsvImportScreen extends ConsumerStatefulWidget {
  const CsvImportScreen({super.key});

  @override
  ConsumerState<CsvImportScreen> createState() => _CsvImportScreenState();
}

class _CsvImportScreenState extends ConsumerState<CsvImportScreen> {
  List<ProductCsvRow>? _parsed;
  ImportReport? _report;
  String? _fileName;
  bool _busy = false;

  Future<void> _pickFile() async {
    setState(() => _busy = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'txt'],
      );
      final path = result?.files.single.path;
      if (path == null) return;

      final source = await File(path).readAsString();
      final registry = ref.read(unitRegistryProvider);

      // Unit ids are validated against what this shop actually has, including
      // its custom units, so a typo is caught here rather than producing a
      // product nobody can price.
      final parser = ProductCsvParser(
        knownUnitIds: {
          for (final dimension in UnitDimension.values)
            ...registry.forDimension(dimension).map((u) => u.id),
        },
      );

      final outcome = parser.parse(source);
      if (!mounted) return;
      setState(() {
        _parsed = outcome.rows;
        _report = outcome.report;
        _fileName = result!.files.single.name;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: const Text('Could not read that file.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmImport() async {
    final rows = _parsed;
    if (rows == null || rows.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import ${rows.length} products?'),
        content: const Text(
          'Products with the same name will be updated. '
          'Nothing already in your list is deleted.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Import'),),
        ],
      ),
    );

    if (!(confirmed ?? false)) return;

    setState(() => _busy = true);
    try {
      final repo = ref.read(productRepositoryProvider);
      final now = DateTime.now();

      for (final row in rows) {
        await repo.save(
          Product(
            // Derived from the name so a re-import updates the same product
            // instead of creating a duplicate every time.
            id: 'csv_${row.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}',
            name: row.name,
            localName: row.localName,
            aliases: row.aliases,
            sellingPrice: row.sellingPrice,
            priceUnitId: row.unitId,
            purchasePrice: row.purchasePrice,
            barcode: row.barcode,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${rows.length} products imported.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: const Text('Import failed partway. Check your list.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;

    return Scaffold(
      appBar: AppBar(title: const Text('Import products')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Expected columns').textTheme.titleMedium,),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      ProductCsvRow.header.join(', '),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'A header row is optional. Separate multiple aliases '
                      'with a | character. Export your products first to see '
                      'the exact format.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            FilledButton.icon(
              onPressed: _busy ? null : _pickFile,
              icon: const Icon(Icons.upload_file_outlined),
              label: Text(_fileName ?? 'Choose a CSV file'),
            ),

            if (report != null) ...[
              const SizedBox(height: AppSpacing.xl),
              Card(
                color: report.failed == 0
                    ? context.tone.surface(AppTone.success)
                    : context.tone.surface(AppTone.warning),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.summary,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: context.tone.content(report.failed == 0
                              ? AppTone.success
                              : AppTone.warning,),
                        ),
                      ),
                      if (report.failures.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        // Every rejected line is named with its reason. One
                        // bad row never stops the rest of the file.
                        for (final failure in report.failures.take(20))
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.xs),
                            child: Text(failure,
                                style:
                                    Theme.of(context).textTheme.bodyMedium,),
                          ),
                        if (report.failures.length > 20)
                          const Text('...and ${report.failures.length - 20} more').textTheme.bodyMedium,),
                      ],
                    ],
                  ),
                ),
              ),

              if (_parsed != null && _parsed!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                const Text('Preview').textTheme.labelLarge,),
                const SizedBox(height: AppSpacing.sm),
                for (final row in _parsed!.take(8))
                  Card(
                    child: ListTile(
                      dense: true,
                      title: Text(row.name),
                      subtitle: row.localName == null
                          ? null
                          : Text(row.localName!),
                      trailing:
                          const Text('₹${row.sellingPrice}/${row.unitId}'),
                    ),
                  ),
                if (_parsed!.length > 8)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: const Text('...and ${_parsed!.length - 8} more').textTheme.bodyMedium,),
                  ),

                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  onPressed: _busy ? null : _confirmImport,
                  child: const Text('Import ${_parsed!.length} products'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
