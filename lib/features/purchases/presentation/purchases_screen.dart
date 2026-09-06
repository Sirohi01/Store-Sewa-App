import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/utils/safe_dispose.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../products/domain/product.dart';
import '../data/purchase_repository.dart';
import '../domain/purchase_service.dart';
import '../../../core/widgets/app_widgets.dart';

final purchaseRepositoryProvider = Provider<PurchaseRepository>(
  (ref) => throw UnimplementedError(
    'purchaseRepositoryProvider is overridden in bootstrap',
  ),
);

final suppliersWithDuesProvider =
    FutureProvider.autoDispose<List<SupplierWithDue>>(
  (ref) => ref.watch(purchaseRepositoryProvider).suppliersWithDues(),
);

class PurchasesScreen extends ConsumerWidget {
  const PurchasesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final repo = ref.watch(purchaseRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.purchases),
        actions: [
          IconButton(
            tooltip: s.suppliers,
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
        label: Text(s.purchase),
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
              return AppEmptyState(
                icon: Icons.inventory_outlined,
                title: s.noPurchasesYet,
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                96,
              ),
              itemCount: purchases.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) {
                final p = purchases[i];
                final outstanding = p.total - p.amountPaid;

                return AppCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.md,
                    ),
                    title: Text(p.invoiceNumber ?? s.purchase),
                    subtitle: Text(
                      '${p.purchasedAt.day}/${p.purchasedAt.month}/${p.purchasedAt.year}'
                      '${outstanding > Decimal.zero ? '  ·  ${s.dueAmount(Dec.moneyString(outstanding))}' : '  ·  ${s.paidLabel}'}',
                      style: TextStyle(
                        color: outstanding > Decimal.zero
                            ? context.tone.content(AppTone.danger)
                            : null,
                      ),
                    ),
                    trailing: Text(
                      '₹${Dec.moneyString(p.total)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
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
    final s = context.s;
    final async = ref.watch(suppliersWithDuesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.suppliers)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_supplier',
        onPressed: () => _addSupplier(context, ref),
        icon: const Icon(Icons.add),
        label: Text(s.supplier),
      ),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(child: Text(s.couldNotLoadSuppliers)),
          data: (suppliers) {
            if (suppliers.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Text(s.noSuppliersYet),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                96,
              ),
              itemCount: suppliers.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) {
                final entry = suppliers[i];
                return AppCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.md,
                    ),
                    title: Text(entry.supplier.name),
                    subtitle: Text(
                      entry.supplier.company ?? entry.supplier.phone ?? '',
                    ),
                    trailing: entry.owes
                        ? Text(
                            s.dueAmount(Dec.moneyString(entry.due)),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: context.tone.content(AppTone.danger),
                            ),
                          )
                        : Text(s.settled),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SupplierLedgerScreen(
                          supplierId: entry.supplier.id,
                          supplierName: entry.supplier.name,
                        ),
                      ),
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

  Future<void> _addSupplier(BuildContext context, WidgetRef ref) async {
    final s = context.s;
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
              Text(
                s.newSupplier,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: s.name),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: company,
                decoration: InputDecoration(labelText: s.companyOptional),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: s.phoneOptional),
              ),
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: () async {
                  if (name.text.trim().isEmpty) return;
                  await ref.read(purchaseRepositoryProvider).saveSupplier(
                        name: name.text,
                        phone: phone.text.isEmpty ? null : phone.text,
                        company: company.text.isEmpty ? null : company.text,
                      );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
                child: Text(s.save),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );

    disposeAfterClose([name, phone, company]);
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
    final s = context.s;
    final totals = _service.totals(
      lines: _lines,
      amountPaid: Dec.tryParse(_paid.text) ?? Decimal.zero,
    );

    return Scaffold(
      appBar: AppBar(title: Text(s.newPurchase)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      leading: const Icon(Icons.local_shipping_outlined),
                      title: Text(_supplierName ?? s.chooseASupplier),
                      subtitle: Text(s.optional),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _pickSupplier,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _invoice,
                    decoration: InputDecoration(
                      labelText: s.invoiceNumberOptional,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        s.itemsLabel,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      TextButton.icon(
                        onPressed: _addLine,
                        icon: const Icon(Icons.add),
                        label: Text(s.addItem),
                      ),
                    ],
                  ),
                  if (_lines.isEmpty)
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        title: Text(s.noItemsYet),
                        subtitle: Text(s.addWhatYouBought),
                      ),
                    )
                  else
                    for (var i = 0; i < _lines.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: AppCard(
                          padding: EdgeInsets.zero,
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
                                    fontWeight: FontWeight.w700,
                                  ),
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
                    decoration: InputDecoration(
                      labelText: s.amountPaidNow,
                      prefixText: '₹ ',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      ActionChip(
                        label: Text(s.paidInFull),
                        onPressed: () => setState(
                          () => _paid.text = Dec.moneyString(totals.total),
                        ),
                      ),
                      ActionChip(
                        label: Text(s.allOnCredit),
                        onPressed: () => setState(() => _paid.text = '0'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: SwitchListTile(
                      value: _updatePrices,
                      onChanged: (v) => setState(() => _updatePrices = v),
                      title: Text(s.updatePurchasePrices),
                      subtitle: Text(s.recordsWhatEachItemCost),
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
                  top: BorderSide(color: Theme.of(context).dividerColor),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        s.total,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '₹${Dec.moneyString(totals.total)}',
                        style: Theme.of(context)
                            .textTheme
                            .displayMedium
                            ?.copyWith(fontSize: 30),
                      ),
                    ],
                  ),
                  if (totals.isOnCredit) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      s.willStayDueToSupplier(
                        Dec.moneyString(totals.outstanding),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(
                    onPressed: (_saving || _lines.isEmpty) ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          )
                        : Text(s.savePurchase),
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
    final s = context.s;
    final suppliers =
        await ref.read(purchaseRepositoryProvider).suppliersWithDues();
    if (!mounted) return;

    final picked = await showModalBottomSheet<SupplierWithDue>(
      context: context,
      builder: (ctx) => SafeArea(
        child: suppliers.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Text(s.noSuppliersAddFromList),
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

  Future<void> _addLine() async {
    final s = context.s;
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
            trailing: Text('₹${products[i].sellingPrice}'),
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
                  Text(
                    product.name,
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: quantity,
                          autofocus: true,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setSheetState(() {}),
                          decoration: InputDecoration(
                            labelText: s.quantity,
                            suffixText: unit.code,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: TextField(
                          controller: total,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setSheetState(() {}),
                          decoration: InputDecoration(
                            labelText: s.total,
                            prefixText: '₹ ',
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (perUnit != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      s.worksOutTo(Dec.moneyString(perUnit), unit.code),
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
                        _lines.add(
                          PurchaseLine(
                            productId: product.id,
                            productName: product.name,
                            quantity: q,
                            unit: unit,
                            lineTotal: t,
                          ),
                        );
                      });
                      Navigator.pop(ctx);
                    },
                    child: Text(s.add),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
            );
          },
        ),
      ),
    );

    disposeAfterClose([quantity, total]);
  }

  Future<void> _save() async {
    final s = context.s;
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
        SnackBar(content: Text(s.purchaseSavedStockUpdated)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.couldNotSave),
        ),
      );
    }
  }
}

final supplierLedgerProvider =
    FutureProvider.autoDispose.family<List<SupplierLedgerEntry>, String>(
  (ref, supplierId) =>
      ref.watch(purchaseRepositoryProvider).supplierLedger(supplierId),
);

/// Purchases and payments for one supplier, in one timeline — the same
/// "walk the history together" idea as the customer khata ledger.
class SupplierLedgerScreen extends ConsumerWidget {
  const SupplierLedgerScreen({
    super.key,
    required this.supplierId,
    required this.supplierName,
  });

  final String supplierId;
  final String supplierName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(supplierLedgerProvider(supplierId));

    return Scaffold(
      appBar: AppBar(title: Text(supplierName)),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(child: Text(s.couldNotLoadSuppliers)),
          data: (entries) => Column(
            children: [
              Expanded(
                child: entries.isEmpty
                    ? Center(child: Text(s.noTransactionsWithSupplier))
                    : ListView.separated(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        itemCount: entries.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, i) {
                          final entry = entries[i];
                          return AppCard(
                            padding: EdgeInsets.zero,
                            child: ListTile(
                              shape: const RoundedRectangleBorder(
                                borderRadius: AppRadius.md,
                              ),
                              leading: Icon(
                                entry.isPayment
                                    ? Icons.arrow_upward
                                    : Icons.arrow_downward,
                                color: entry.isPayment
                                    ? context.tone.content(AppTone.success)
                                    : context.tone.content(AppTone.danger),
                              ),
                              title: Text(
                                entry.isPayment
                                    ? s.paymentLabel
                                    : (entry.invoiceNumber ?? s.invoiceLabel),
                              ),
                              subtitle: Text(
                                entry.isPayment
                                    ? '${entry.occurredAt.day}/${entry.occurredAt.month}/${entry.occurredAt.year}'
                                        '${entry.note == null ? '' : '  ·  ${entry.note}'}'
                                    : '${entry.occurredAt.day}/${entry.occurredAt.month}/${entry.occurredAt.year}'
                                        '  ·  ${s.amountPaidThen} ₹${Dec.moneyString(entry.amountPaidOnInvoice ?? Decimal.zero)}',
                              ),
                              trailing: Text(
                                '${entry.isPayment ? '-' : ''}₹${Dec.moneyString(entry.amount)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: entry.isPayment
                                      ? context.tone.content(AppTone.success)
                                      : context.tone.content(AppTone.danger),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: FilledButton.icon(
                  onPressed: () => _payDialog(context, ref),
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(s.paySupplier),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _payDialog(BuildContext context, WidgetRef ref) async {
    final s = context.s;
    final amount = TextEditingController();
    final note = TextEditingController();

    await showModalBottomSheet<void>(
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
              Text(s.paySupplier, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: amount,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: s.payAmount,
                  prefixText: '₹ ',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: note,
                decoration: InputDecoration(labelText: s.noteOptional),
              ),
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: () async {
                  final value = Dec.tryParse(amount.text);
                  if (value == null || value <= Decimal.zero) return;

                  await ref.read(purchaseRepositoryProvider).paySupplier(
                        supplierId: supplierId,
                        amount: value,
                        note:
                            note.text.trim().isEmpty ? null : note.text.trim(),
                      );
                  ref.invalidate(supplierLedgerProvider(supplierId));
                  ref.invalidate(suppliersWithDuesProvider);

                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(s.recordPayment),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );

    disposeAfterClose([amount, note]);
  }
}
