import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../products/domain/product.dart';
import '../data/purchase_repository.dart';
import '../domain/purchase_service.dart';

final purchaseRepositoryProvider = Provider<PurchaseRepository>((ref) =>
    throw UnimplementedError(
        'purchaseRepositoryProvider is overridden in bootstrap',),);

final suppliersWithDuesProvider =
    FutureProvider.autoDispose<List<SupplierWithDue>>(
  (ref) => ref.watch(purchaseRepositoryProvider).suppliersWithDues(),
);

/// Purchase history plus the entry point for a new one.
class PurchasesScreen extends ConsumerWidget {
  const PurchasesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(purchaseRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Purchases'),
        actions: [
          IconButton(
            tooltip: 'Suppliers',
            icon: const Icon(Icons.local_shipping_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SuppliersScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_purchase',
        onPressed: () async {
          final saved = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => const NewPurchaseScreen()),
          );
          if (saved ?? false) ref.invalidate(suppliersWithDuesProvider);
        },
        icon: const Icon(Icons.add),
        label: const Text('Purchase'),
      ),
      body: SafeArea(
        child: StreamBuilder(
          stream: repo.watchPurchases(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final purchases = snapshot.data!;
            if (purchases.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.inventory_outlined,
                          size: 56, color: context.tone.faint,),
                      const SizedBox(height: AppSpacing.lg),
                      const Text('No purchases recorded yet.'),
                    ],
                  ),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, 96,),
              itemCount: purchases.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) {
                final p = purchases[i];
                final outstanding = p.total - p.amountPaid;

                return Card(
                  child: ListTile(
                    shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.md,),
                    title: Text(p.invoiceNumber ?? 'Purchase'),
                    subtitle: Text(
                      '${p.purchasedAt.day}/${p.purchasedAt.month}/${p.purchasedAt.year}'
                      '${outstanding > Decimal.zero ? '  ·  ₹${Dec.moneyString(outstanding)} due' : '  ·  paid'}',
                      style: TextStyle(
                        color: outstanding > Decimal.zero
                            ? context.tone.content(AppTone.danger)
                            : null,
                      ),
                    ),
                    trailing: Text(
                      '₹${Dec.moneyString(p.total)}',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700,),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class SuppliersScreen extends ConsumerWidget {
  const SuppliersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(suppliersWithDuesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Suppliers')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_supplier',
        onPressed: () => _addSupplier(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Supplier'),
      ),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) =>
              const Center(child: const Text('Could not load suppliers.')),
          data: (suppliers) {
            if (suppliers.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: const Text('No suppliers yet.'),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, 96,),
              itemCount: suppliers.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) {
                final entry = suppliers[i];
                return Card(
                  child: ListTile(
                    shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.md,),
                    title: Text(entry.supplier.name),
                    subtitle: Text(entry.supplier.company ??
                        entry.supplier.phone ??
                        '',),
                    trailing: entry.owes
                        ? Text(
                            '₹${Dec.moneyString(entry.due)} due',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: context.tone.content(AppTone.danger),
                            ),
                          )
                        : const Text('Settled'),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _addSupplier(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final company = TextEditingController();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('New supplier').textTheme.titleLarge,),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: company,
                decoration:
                    const InputDecoration(labelText: 'Company (optional)'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration:
                    const InputDecoration(labelText: 'Phone (optional)'),
              ),
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: () async {
                  if (name.text.trim().isEmpty) return;
                  await ref.read(purchaseRepositoryProvider).saveSupplier(
                        name: name.text,
                        phone: phone.text.isEmpty ? null : phone.text,
                        company:
                            company.text.isEmpty ? null : company.text,
                      );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
                child: const Text('Save'),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );

    name.dispose();
    phone.dispose();
    company.dispose();
    if (saved ?? false) ref.invalidate(suppliersWithDuesProvider);
  }
}

class NewPurchaseScreen extends ConsumerStatefulWidget {
  const NewPurchaseScreen({super.key});

  @override
  ConsumerState<NewPurchaseScreen> createState() => _NewPurchaseScreenState();
}

class _NewPurchaseScreenState extends ConsumerState<NewPurchaseScreen> {
  final _lines = <PurchaseLine>[];
  final _invoice = TextEditingController();
  final _paid = TextEditingController();

  String? _supplierId;
  String? _supplierName;
  bool _updatePrices = true;
  bool _saving = false;

  static const _service = PurchaseService();

  @override
  void dispose() {
    _invoice.dispose();
    _paid.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totals = _service.totals(
      lines: _lines,
      amountPaid: Dec.tryParse(_paid.text) ?? Decimal.zero,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('New purchase')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.local_shipping_outlined),
                      title: Text(_supplierName ?? 'Choose a supplier'),
                      subtitle: const Text('Optional'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _pickSupplier,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _invoice,
                    decoration: const InputDecoration(
                        labelText: 'Invoice number (optional)',),
                  ),

                  const SizedBox(height: AppSpacing.xl),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Items').textTheme.labelLarge,),
                      TextButton.icon(
                        onPressed: _addLine,
                        icon: const Icon(Icons.add),
                        label: const Text('Add item'),
                      ),
                    ],
                  ),

                  if (_lines.isEmpty)
                    const Card(
                      child: ListTile(
                        title: const Text('No items yet'),
                        subtitle: const Text('Add what you bought.'),
                      ),
                    )
                  else
                    for (var i = 0; i < _lines.length; i++)
                      Padding(
                        padding:
                            const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Card(
                          child: ListTile(
                            title: Text(_lines[i].productName),
                            subtitle: Text(
                              '${Dec.trim(_lines[i].quantity)} ${_lines[i].unit.code}'
                              '  ·  ₹${Dec.moneyString(_lines[i].costPerUnit())}'
                              '/${_lines[i].unit.code}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '₹${Dec.moneyString(_lines[i].lineTotal)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () =>
                                      setState(() => _lines.removeAt(i)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                  const SizedBox(height: AppSpacing.lg),
                  TextField(
                    controller: _paid,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Amount'PaidNow,
                      prefixText: '₹ ',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      ActionChip(
                        label: const Text('Paid in full'),
                        onPressed: () => setState(
                            () => _paid.text = Dec.moneyString(totals.total),),
                      ),
                      ActionChip(
                        label: const Text('All on credit'),
                        onPressed: () => setState(() => _paid.text = '0'),
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.lg),
                  Card(
                    child: SwitchListTile(
                      value: _updatePrices,
                      onChanged: (v) => setState(() => _updatePrices = v),
                      title: const Text('Update purchase prices'),
                      subtitle: const Text(
                          'Records what each item cost per its selling unit',),
                    ),
                  ),
                ],
              ),
            ),

            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: Theme.of(context).cardTheme.color,
                border: Border(
                    top: BorderSide(color: Theme.of(context).dividerColor),),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total').textTheme.titleMedium,),
                      const Text('₹${Dec.moneyString(totals.total)}')
                              .textTheme
                              .displayMedium
                              ?.copyWith(fontSize: 30),),
                    ],
                  ),
                  if (totals.isOnCredit) ...[
                    const SizedBox(height: AppSpacing.xs),
                    const Text('₹${Dec.moneyString(totals.outstanding)} will stay due to the supplier'),),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(
                    onPressed:
                        (_saving || _lines.isEmpty) ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child:
                                CircularProgressIndicator(strokeWidth: 2.4),
                          )
                        : const Text('Save purchase'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickSupplier() async {
    final suppliers =
        await ref.read(purchaseRepositoryProvider).suppliersWithDues();
    if (!mounted) return;

    final picked = await showModalBottomSheet<SupplierWithDue>(
      context: context,
      builder: (ctx) => SafeArea(
        child: suppliers.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: const Text('No suppliers yet. Add one from the Suppliers list.'),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final s in suppliers)
                    ListTile(
                      title: Text(s.supplier.name),
                      subtitle: Text(s.supplier.company ?? ''),
                      onTap: () => Navigator.pop(ctx, s),
                    ),
                ],
              ),
      ),
    );

    if (picked == null) return;
    setState(() {
      _supplierId = picked.supplier.id;
      _supplierName = picked.supplier.name;
    });
  }

  /// Adds a line as the invoice states it: a quantity and a total, from which
  /// the per-unit cost is derived. Shopkeepers read invoices this way round —
  /// "50 kg, Rs 3000" — not as a rate.
  Future<void> _addLine() async {
    final products = await ref.read(productRepositoryProvider).search('');
    if (!mounted) return;

    final product = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, controller) => ListView.builder(
          controller: controller,
          itemCount: products.length,
          itemBuilder: (_, i) => ListTile(
            title: Text(products[i].name),
            trailing: const Text('₹${products[i].sellingPrice}'),
            onTap: () => Navigator.pop(ctx, products[i]),
          ),
        ),
      ),
    );

    if (product == null || !mounted) return;

    final registry = ref.read(unitRegistryProvider);
    final unit = registry.require(product.priceUnitId);
    final quantity = TextEditingController();
    final total = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: StatefulBuilder(
          builder: (ctx, setSheetState) {
            final q = Dec.tryParse(quantity.text);
            final t = Dec.tryParse(total.text);
            final perUnit = (q != null && t != null && q > Decimal.zero)
                ? Dec.money(Dec.div(t, q))
                : null;

            return Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.name,
                      style: Theme.of(ctx).textTheme.titleLarge,),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: quantity,
                          autofocus: true,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,),
                          onChanged: (_) => setSheetState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Quantity',
                            suffixText: unit.code,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: TextField(
                          controller: total,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,),
                          onChanged: (_) => setSheetState(() {}),
                          decoration: const InputDecoration(
                              labelText: 'Total'Paid, prefixText: '₹ ',),
                        ),
                      ),
                    ],
                  ),
                  if (perUnit != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Works out to ₹${Dec.moneyString(perUnit)} per ${unit.code}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.tone.content(AppTone.brand),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  FilledButton(
                    onPressed: () {
                      if (q == null || t == null || q <= Decimal.zero) return;
                      setState(() {
                        _lines.add(PurchaseLine(
                          productId: product.id,
                          productName: product.name,
                          quantity: q,
                          unit: unit,
                          lineTotal: t,
                        ),);
                      });
                      Navigator.pop(ctx);
                    },
                    child: const Text('Add'),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
            );
          },
        ),
      ),
    );

    quantity.dispose();
    total.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(purchaseRepositoryProvider).recordPurchase(
            supplierId: _supplierId,
            invoiceNumber:
                _invoice.text.trim().isEmpty ? null : _invoice.text.trim(),
            lines: _lines,
            amountPaid: Dec.tryParse(_paid.text) ?? Decimal.zero,
            updatePurchasePrices: _updatePrices,
          );

      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: const Text('Purchase saved and stock updated.')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: const Text('Could not save. Nothing was changed.'),),
      );
    }
  }
}
