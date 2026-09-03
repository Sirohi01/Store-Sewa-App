import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../home/presentation/home_screen.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/decimal_x.dart';
import '../../calculator/domain/units.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../../database/app_database.dart';
import '../../settings/presentation/tools_screens.dart';
import '../domain/product.dart';

/// Add or edit a product.
///
/// Only name, price and unit are required. A shopkeeper adding "Sugar 70 kg"
/// while a customer waits must not be blocked by category, barcode or stock
/// fields — those live behind an expander.
class ProductEditScreen extends ConsumerStatefulWidget {
  const ProductEditScreen({super.key, this.existing, this.prefilledBarcode});

  final Product? existing;
  final String? prefilledBarcode;

  @override
  ConsumerState<ProductEditScreen> createState() => _ProductEditScreenState();
}

class _ProductEditScreenState extends ConsumerState<ProductEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _localName;
  late final TextEditingController _aliases;
  late final TextEditingController _price;
  late final TextEditingController _purchasePrice;
  late final TextEditingController _stock;
  late final TextEditingController _minStock;
  late final TextEditingController _barcode;

  late UnitDimension _dimension;
  late String _unitId;
  bool _trackStock = false;
  String? _categoryId;
  bool _showAdvanced = false;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    final registry = ref.read(unitRegistryProvider);

    _name = TextEditingController(text: p?.name ?? '');
    _localName = TextEditingController(text: p?.localName ?? '');
    _aliases = TextEditingController(text: p?.aliases.join(', ') ?? '');
    _price = TextEditingController(text: p?.sellingPrice.toString() ?? '');
    _purchasePrice =
        TextEditingController(text: p?.purchasePrice?.toString() ?? '');
    _barcode =
        TextEditingController(text: p?.barcode ?? widget.prefilledBarcode ?? '');

    _unitId = p?.priceUnitId ?? Units.kilogram.id;
    _dimension = registry.require(_unitId).dimension;
    _trackStock = p?.trackStock ?? false;
    _categoryId = p?.categoryId;

    // Stock is stored in base units but shown in the price unit, which is what
    // the shopkeeper thinks in ("25 kg", not "25000 g").
    final unit = registry.require(_unitId);
    _stock = TextEditingController(
      text: p?.currentBaseStock == null
          ? ''
          : Dec.trim(Dec.div(p!.currentBaseStock!, unit.factor)),
    );
    _minStock = TextEditingController(
      text: p?.minimumBaseStock == null
          ? ''
          : Dec.trim(Dec.div(p!.minimumBaseStock!, unit.factor)),
    );

    _showAdvanced = _trackStock || (p?.barcode?.isNotEmpty ?? false);
  }

  @override
  void dispose() {
    for (final c in [
      _name, _localName, _aliases, _price, _purchasePrice,
      _stock, _minStock, _barcode,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final registry = ref.read(unitRegistryProvider);
      final repo = ref.read(productRepositoryProvider);
      final unit = registry.require(_unitId);
      final now = DateTime.now();
      final newPrice = Dec.parse(_price.text);

      final aliases = _aliases.text
          .split(',')
          .map((a) => a.trim())
          .where((a) => a.isNotEmpty)
          .toList();

      Decimal? toBase(TextEditingController c) {
        final v = Dec.tryParse(c.text);
        return v == null ? null : v * unit.factor;
      }

      final product = Product(
        id: widget.existing?.id ??
            'prod_${now.microsecondsSinceEpoch}',
        name: _name.text.trim(),
        localName:
            _localName.text.trim().isEmpty ? null : _localName.text.trim(),
        aliases: aliases,
        sellingPrice: newPrice,
        priceUnitId: _unitId,
        purchasePrice: Dec.tryParse(_purchasePrice.text),
        trackStock: _trackStock,
        currentBaseStock: _trackStock ? toBase(_stock) : null,
        minimumBaseStock: _trackStock ? toBase(_minStock) : null,
        barcode: _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
        isFavorite: widget.existing?.isFavorite ?? false,
        categoryId: _categoryId,
        createdAt: widget.existing?.createdAt ?? now,
        updatedAt: now,
      );

      await repo.save(product);

      // A price change on an existing product goes through changeRate so the
      // old price is recorded in history rather than silently overwritten.
      final oldPrice = widget.existing?.sellingPrice;
      if (oldPrice != null && oldPrice != newPrice) {
        await repo.changeRate(product.id, newPrice);
      }

      // Home's favourite and recent strips are streams and update on their
      // own, but anything cached needs telling.
      ref.invalidate(allProductsProvider);

      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: const Text('Could not save the product. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final registry = ref.watch(unitRegistryProvider);
    final unit = registry.require(_unitId);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit product' : 'New product'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              TextFormField(
                controller: _name,
                autofocus: !_isEditing,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Product name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name is required' : null,
              ),
              const SizedBox(height: AppSpacing.md),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _price,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Selling price',
                        prefixText: '₹ ',
                      ),
                      validator: (v) {
                        final d = Dec.tryParse(v ?? '');
                        if (d == null) return 'Enter a price';
                        if (d <= Decimal.zero) return 'Must be above zero';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: _UnitField(
                      unit: unit,
                      onTap: _pickUnit,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text('Price is per 1 ${unit.code}').textTheme.bodyMedium,
              ),

              const SizedBox(height: AppSpacing.lg),
              TextFormField(
                controller: _localName,
                decoration: const InputDecoration(
                  labelText: 'Local name (optional)',
                  hintText: 'चीनी',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _aliases,
                decoration: const InputDecoration(
                  labelText: 'Other names (optional)',
                  hintText: 'Cheeni, Sakkar',
                  helperText: 'Comma separated. Search will match any of them.',
                ),
              ),

              const SizedBox(height: AppSpacing.md),
              _CategoryField(
                categoryId: _categoryId,
                onPicked: (id) => setState(() => _categoryId = id),
              ),

              if (_isEditing) ...[
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => RateHistoryScreen(
                        productId: widget.existing!.id,
                        productName: widget.existing!.name,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.history),
                  label: const Text('Price history'),
                ),
              ],

              const SizedBox(height: AppSpacing.lg),
              // Everything below is optional, so it starts collapsed.
              Card(
                child: ExpansionTile(
                  initiallyExpanded: _showAdvanced,
                  title: const Text('Stock, purchase price, barcode'),
                  shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.md,),
                  childrenPadding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0,
                      AppSpacing.lg, AppSpacing.lg,),
                  children: [
                    TextFormField(
                      controller: _purchasePrice,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,),
                      decoration: InputDecoration(
                        labelText: 'Purchase price per ${unit.code} (optional)',
                        prefixText: '₹ ',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _trackStock,
                      onChanged: (v) => setState(() => _trackStock = v),
                      title: const Text('Track stock'),
                      subtitle:
                          const Text('Deducts automatically on every sale'),
                    ),
                    if (_trackStock) ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _stock,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true,),
                              decoration: InputDecoration(
                                labelText: 'Current stock',
                                suffixText: unit.code,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: TextFormField(
                              controller: _minStock,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true,),
                              decoration: InputDecoration(
                                labelText: 'Low'StockAlert,
                                suffixText: unit.code,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    TextFormField(
                      controller: _barcode,
                      decoration: const InputDecoration(
                        labelText: 'Barcode (optional)',
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : const Text('Save product'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickUnit() async {
    final registry = ref.read(unitRegistryProvider);

    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            final units = registry.forDimension(_dimension);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: SegmentedButton<UnitDimension>(
                    segments: const [
                      ButtonSegment(
                          value: UnitDimension.weight, label: const Text('Weight'),),
                      ButtonSegment(
                          value: UnitDimension.volume, label: const Text('Volume'),),
                      ButtonSegment(
                          value: UnitDimension.count, label: const Text('Count'),),
                      ButtonSegment(
                          value: UnitDimension.length, label: const Text('Length'),),
                    ],
                    selected: {_dimension},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) =>
                        setSheetState(() => _dimension = v.first),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final u in units)
                        ListTile(
                          title: Text(u.code),
                          subtitle: u.isCustom
                              ? const Text('Custom - ${u.factorToBase} base units')
                              : null,
                          trailing: u.id == _unitId
                              ? const Icon(Icons.check,
                                  color: AppColors.primary,)
                              : null,
                          onTap: () {
                            setState(() => _unitId = u.id);
                            Navigator.pop(sheetContext);
                          },
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }
}

class _CategoryField extends ConsumerWidget {
  const _CategoryField({required this.categoryId, required this.onPicked});

  final String? categoryId;
  final ValueChanged<String?> onPicked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);

    return StreamBuilder<List<Category>>(
      stream: db.productDao.watchCategories(),
      builder: (context, snapshot) {
        final categories = snapshot.data ?? const <Category>[];
        final current = categories.where((c) => c.id == categoryId).firstOrNull;

        return InkWell(
          borderRadius: AppRadius.md,
          onTap: categories.isEmpty
              ? null
              : () async {
                  final picked = await showModalBottomSheet<String?>(
                    context: context,
                    builder: (ctx) => SafeArea(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          ListTile(
                            title: const Text('No category'),
                            onTap: () => Navigator.pop(ctx, ''),
                          ),
                          for (final c in categories)
                            ListTile(
                              title: Text(c.name),
                              trailing: c.id == categoryId
                                  ? const Icon(Icons.check)
                                  : null,
                              onTap: () => Navigator.pop(ctx, c.id),
                            ),
                        ],
                      ),
                    ),
                  );
                  if (picked != null) {
                    onPicked(picked.isEmpty ? null : picked);
                  }
                },
          child: InputDecorator(
            decoration: const InputDecoration(labelText: 'Category'),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(current?.name ?? 'None'),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _UnitField extends StatelessWidget {
  const _UnitField({required this.unit, required this.onTap});

  final MeasurementUnit unit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: AppRadius.md,
        child: InputDecorator(
          decoration: const InputDecoration(labelText: 'Per unit'),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(unit.code,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600,),),
              const Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
      );
}
