import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../products/domain/product.dart';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;

import '../../../database/app_database.dart';
import 'cart_controller.dart';
import 'held_and_returns_screen.dart';
import 'payment_screen.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final cart = ref.watch(cartControllerProvider);
    final controller = ref.read(cartControllerProvider.notifier);
    final totals = cart.totals();

    return Scaffold(
      appBar: AppBar(
        title: Text(s.bill),
        automaticallyImplyLeading: !embedded,
        actions: [
          IconButton(
            tooltip: 'Held bills',
            icon: const Icon(Icons.pause_circle_outline),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HeldBillsScreen()),
            ),
          ),
          if (!cart.isEmpty)
            TextButton(
              onPressed: () => _confirmClear(context, controller),
              child: Text(s.clear),
            ),
        ],
      ),
      body: SafeArea(
        child: cart.isEmpty
            ? _EmptyCart(onAdd: () => _addProduct(context, ref))
            : Column(
                children: [
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      itemCount: cart.entries.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, i) {
                        final entry = cart.entries[i];
                        return Dismissible(
                          key: ValueKey('${entry.line.productId}_$i'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(
                                right: AppSpacing.lg,),
                            decoration: BoxDecoration(
                              color: context.tone.surface(AppTone.danger),
                              borderRadius: AppRadius.md,
                            ),
                            child: Icon(Icons.delete_outline,
                                color: context.tone.content(AppTone.danger),),
                          ),
                          onDismissed: (_) => controller.removeAt(i),
                          child: _CartRow(
                            entry: entry,
                            onEdit: () =>
                                _editQuantity(context, ref, i, entry),
                          ),
                        );
                      },
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,),
                    child: OutlinedButton.icon(
                      onPressed: () => _hold(context, ref),
                      icon: const Icon(Icons.pause_outlined),
                      label: const Text('Hold this bill'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  _TotalsBar(
                    itemCount: totals.itemCount,
                    total: totals.total,
                    discount: totals.discount,
                    onAddMore: () => _addProduct(context, ref),
                    onCheckout: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PaymentScreen(),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// Parks the cart so another customer can be served, then clears it.
  Future<void> _hold(BuildContext context, WidgetRef ref) async {
    final cart = ref.read(cartControllerProvider);
    if (cart.isEmpty) return;

    final label = TextEditingController(
      text: 'Bill ${DateTime.now().hour}:'
          '${DateTime.now().minute.toString().padLeft(2, '0')}',
    );

    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Name this held bill'),
        content: TextField(
          controller: label,
          autofocus: true,
          decoration: const InputDecoration(
              hintText: 'e.g. Blue shirt customer',),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),),
          FilledButton(
            onPressed: () => Navigator.pop(
                ctx, label.text.trim().isEmpty ? 'Held bill' : label.text.trim(),),
            child: const Text('Hold'),
          ),
        ],
      ),
    );

    label.dispose();
    if (name == null || !context.mounted) return;

    final controller = ref.read(cartControllerProvider.notifier);
    final totals = cart.totals();
    final now = DateTime.now();

    await ref.read(databaseProvider).billingDao.holdBill(
          HeldBillsCompanion.insert(
            id: 'held_${now.microsecondsSinceEpoch}',
            label: name,
            customerId: Value(cart.customerId),
            payloadJson: jsonEncode(controller.toJson()),
            itemCountLabel:
                '${totals.itemCount} item${totals.itemCount == 1 ? '' : 's'}',
            totalPreview: totals.total,
            heldAt: now,
          ),
        );

    controller.clear();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$name held. Start the next bill.')),
    );
  }

  Future<void> _confirmClear(
      BuildContext context, CartController controller,) async {
    // A populated cart is real work; losing it to a stray tap is not
    // recoverable, so this one asks.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear the cart?'),
        content: const Text('All items in this bill will be removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Clear'),),
        ],
      ),
    );
    if (confirmed ?? false) controller.clear();
  }

  Future<void> _addProduct(BuildContext context, WidgetRef ref) async {
    final products = await ref.read(productRepositoryProvider).search('');
    if (!context.mounted) return;

    final selected = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, scrollController) => ListView.builder(
          controller: scrollController,
          itemCount: products.length,
          itemBuilder: (_, i) => ListTile(
            title: Text(products[i].name),
            subtitle: products[i].localName == null
                ? null
                : Text(products[i].localName!),
            trailing: const Text('₹${products[i].sellingPrice}'),
            onTap: () => Navigator.pop(ctx, products[i]),
          ),
        ),
      ),
    );

    if (selected == null || !context.mounted) return;
    await _enterQuantity(context, ref, selected);
  }

  /// Asks for either a rupee amount or a quantity, whichever the customer
  /// said. Both paths end in the same cart line.
  Future<void> _enterQuantity(
      BuildContext context, WidgetRef ref, Product product,) async {
    final registry = ref.read(unitRegistryProvider);
    final engine = ref.read(calculatorEngineProvider);
    final rate = product.rate(registry);
    final rounding = ref.read(settingsProvider).rounding;

    final amountController = TextEditingController();
    final quantityController = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(product.name,
                  style: Theme.of(ctx).textTheme.titleLarge,),
              const Text('₹${product.sellingPrice} per ${rate.unit.code}').textTheme.bodyMedium,),
              const SizedBox(height: AppSpacing.lg),

              TextField(
                controller: amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Amount the customer wants',
                  prefixText: '₹ ',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: () {
                  final amount = Dec.tryParse(amountController.text);
                  if (amount == null || amount <= Decimal.zero) return;

                  final result = engine.quantityForAmount(
                    amount: amount,
                    rate: rate,
                    roundingMode: rounding,
                  );

                  ref.read(cartControllerProvider.notifier).addLooseByAmount(
                        product: product,
                        // The rounded quantity is what actually leaves the
                        // shop, so that is what gets deducted from stock.
                        baseQuantity: result.roundedQuantity *
                            result.displayUnit.factor,
                        amount: amount,
                      );
                  Navigator.pop(ctx);
                },
                child: const Text('Add by amount'),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Divider(),
              ),

              TextField(
                controller: quantityController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Or enter quantity',
                  suffixText: rate.unit.code,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: () {
                  final qty = Dec.tryParse(quantityController.text);
                  if (qty == null || qty <= Decimal.zero) return;

                  ref.read(cartControllerProvider.notifier).addByQuantity(
                        product: product,
                        quantity: qty,
                        quantityUnit: rate.unit,
                      );
                  Navigator.pop(ctx);
                },
                child: const Text('Add by quantity'),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );

    amountController.dispose();
    quantityController.dispose();
  }

  Future<void> _editQuantity(BuildContext context, WidgetRef ref, int index,
      CartEntry entry,) async {
    final controller = TextEditingController(
      text: Dec.trim(entry.line.displayQuantity),
    );

    final result = await showDialog<Decimal>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(entry.line.name),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Quantity',
            suffixText: entry.line.displayUnit.code,
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),),
          FilledButton(
            onPressed: () {
              final v = Dec.tryParse(controller.text);
              Navigator.pop(ctx, v);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );

    controller.dispose();
    if (result != null) {
      ref
          .read(cartControllerProvider.notifier)
          .updateQuantity(index, result * entry.line.displayUnit.factor);
    }
  }
}

class _CartRow extends StatelessWidget {
  const _CartRow({required this.entry, required this.onEdit});

  final CartEntry entry;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final line = entry.line;
    return Card(
      child: InkWell(
        borderRadius: AppRadius.md,
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(line.name,
                        style: Theme.of(context).textTheme.titleMedium,),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${Dec.trim(line.displayQuantity)} ${line.displayUnit.code}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              Text(
                '₹${Dec.moneyString(line.netTotal)}',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700,),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TotalsBar extends StatelessWidget {
  const _TotalsBar({
    required this.itemCount,
    required this.total,
    required this.discount,
    required this.onAddMore,
    required this.onCheckout,
  });

  final int itemCount;
  final Decimal total;
  final Decimal discount;
  final VoidCallback onAddMore;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text('$itemCount item${itemCount == 1 ? '' : 's'}',
                    style: Theme.of(context).textTheme.bodyMedium,),
              ),
              const Text('₹${Dec.moneyString(total)}')
                    .textTheme
                    .displayMedium
                    ?.copyWith(fontSize: 34),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onAddMore,
                  icon: const Icon(Icons.add),
                  label: const Text('Add item'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: onCheckout,
                  child: const Text('Payment'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shopping_basket_outlined,
                size: 60, color: context.tone.faint,),
            const SizedBox(height: AppSpacing.lg),
            Text(s.noBills,
                style: Theme.of(context).textTheme.titleMedium,),
            const SizedBox(height: AppSpacing.xs),
            Text(s.noBillsHint,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,),
            const SizedBox(height: AppSpacing.xl),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Add first item'),
            ),
          ],
        ),
      ),
    );
  }
}
