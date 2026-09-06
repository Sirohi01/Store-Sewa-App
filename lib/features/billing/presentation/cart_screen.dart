import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/utils/safe_dispose.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../products/domain/product.dart';
import '../../products/presentation/barcode_scanner_screen.dart';
import '../../products/presentation/product_edit_screen.dart';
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
            tooltip: s.scanBarcode,
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => _scanToAdd(context, ref),
          ),
          if (!cart.isEmpty)
            IconButton(
              tooltip: s.discount,
              icon: const Icon(Icons.sell_outlined),
              onPressed: () => _editDiscount(context, ref, cart.billDiscount),
            ),
          IconButton(
            tooltip: s.heldBills,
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
                              right: AppSpacing.lg,
                            ),
                            decoration: BoxDecoration(
                              color: context.tone.surface(AppTone.danger),
                              borderRadius: AppRadius.md,
                            ),
                            child: Icon(
                              Icons.delete_outline,
                              color: context.tone.content(AppTone.danger),
                            ),
                          ),
                          onDismissed: (_) => controller.removeAt(i),
                          child: _CartRow(
                            entry: entry,
                            onEdit: () => _editQuantity(context, ref, i, entry),
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    child: OutlinedButton.icon(
                      onPressed: () => _hold(context, ref),
                      icon: const Icon(Icons.pause_outlined),
                      label: Text(s.holdThisBill),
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

  Future<void> _editDiscount(
    BuildContext context,
    WidgetRef ref,
    Decimal? current,
  ) async {
    final s = context.s;
    final controller = TextEditingController(
      text: (current == null || current == Decimal.zero)
          ? ''
          : Dec.moneyString(current),
    );

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.addDiscount),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: s.discountAmount,
            prefixText: '₹ ',
          ),
        ),
        actions: [
          if (current != null && current != Decimal.zero)
            TextButton(
              onPressed: () => Navigator.pop(ctx, ''),
              child: Text(s.removeDiscount),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(s.apply),
          ),
        ],
      ),
    );

    disposeAfterClose([controller]);
    if (result == null) return;

    final value = Dec.tryParse(result);
    ref.read(cartControllerProvider.notifier).setBillDiscount(
          (value == null || value <= Decimal.zero) ? null : value,
        );
  }

  /// Parks the cart so another customer can be served, then clears it.
  Future<void> _hold(BuildContext context, WidgetRef ref) async {
    final s = context.s;
    final cart = ref.read(cartControllerProvider);
    if (cart.isEmpty) return;

    final label = TextEditingController(
      text: 'Bill ${DateTime.now().hour}:'
          '${DateTime.now().minute.toString().padLeft(2, '0')}',
    );

    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.nameThisHeldBill),
        content: TextField(
          controller: label,
          autofocus: true,
          decoration: InputDecoration(hintText: s.heldBillHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              ctx,
              label.text.trim().isEmpty ? s.heldBillDefault : label.text.trim(),
            ),
            child: Text(s.hold),
          ),
        ],
      ),
    );

    disposeAfterClose([label]);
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
      SnackBar(content: Text(s.heldStartNext(name))),
    );
  }

  Future<void> _confirmClear(
    BuildContext context,
    CartController controller,
  ) async {
    final s = context.s;
    // A populated cart is real work; losing it to a stray tap is not
    // recoverable, so this one asks.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.clearCartTitle),
        content: Text(s.clearCartBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.clear),
          ),
        ],
      ),
    );
    if (confirmed ?? false) controller.clear();
  }

  Future<void> _scanToAdd(BuildContext context, WidgetRef ref) async {
    final s = context.s;
    final barcode = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const BarcodeScannerScreen()),
    );
    if (barcode == null || !context.mounted) return;

    final product =
        await ref.read(productRepositoryProvider).findByBarcode(barcode);
    if (!context.mounted) return;

    if (product != null) {
      await _enterQuantity(context, ref, product);
      return;
    }

    final add = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.productNotFoundForBarcode),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.addProductWithThisBarcode),
          ),
        ],
      ),
    );
    if (add == true && context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProductEditScreen(prefilledBarcode: barcode),
        ),
      );
    }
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
        builder: (_, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      ctx.s.selectProduct,
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                  ),
                  TonePill(label: ctx.s.itemsCount(products.length)),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                itemCount: products.length,
                itemBuilder: (_, i) => ListTile(
                  title: Text(products[i].name),
                  subtitle: products[i].localName == null
                      ? null
                      : Text(products[i].localName!),
                  trailing: TonePill(label: '₹${products[i].sellingPrice}'),
                  onTap: () => Navigator.pop(ctx, products[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (selected == null || !context.mounted) return;
    await _enterQuantity(context, ref, selected);
  }

  /// Asks for either a rupee amount or a quantity, whichever the customer
  /// said. Both paths end in the same cart line.
  Future<void> _enterQuantity(
    BuildContext context,
    WidgetRef ref,
    Product product,
  ) async {
    final s = context.s;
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
              Row(
                children: [
                  const ToneIcon(
                    icon: Icons.inventory_2_outlined,
                    size: 20,
                    padding: AppSpacing.sm,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: Theme.of(ctx).textTheme.titleLarge,
                        ),
                        Text(
                          '₹${product.sellingPrice} per ${rate.unit.code}',
                          style: Theme.of(ctx).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: s.amountCustomerWants,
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
                        baseQuantity:
                            result.roundedQuantity * result.displayUnit.factor,
                        amount: amount,
                      );
                  Navigator.pop(ctx);
                },
                child: Text(s.addByAmount),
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
                  labelText: s.orEnterQuantity,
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
                child: Text(s.addByQuantity),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );

    disposeAfterClose([amountController, quantityController]);
  }

  Future<void> _editQuantity(
    BuildContext context,
    WidgetRef ref,
    int index,
    CartEntry entry,
  ) async {
    final s = context.s;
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
            labelText: s.quantity,
            suffixText: entry.line.displayUnit.code,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () {
              final v = Dec.tryParse(controller.text);
              Navigator.pop(ctx, v);
            },
            child: Text(s.update),
          ),
        ],
      ),
    );

    disposeAfterClose([controller]);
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
    return AppCard(
      onTap: onEdit,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                TonePill(
                  label: '${Dec.trim(line.displayQuantity)} '
                      '${line.displayUnit.code}',
                  icon: Icons.edit_outlined,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            '₹${Dec.moneyString(line.netTotal)}',
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
        ],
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
    final s = context.s;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: AppShadows.raised(isDark),
      ),
      child: Column(
        children: [
          if (discount > Decimal.zero)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    s.discount,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  Text(
                    '-₹${Dec.moneyString(discount)}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: context.tone.content(AppTone.success),
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.total.toUpperCase(),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    Text(
                      s.itemsCount(itemCount),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '₹${Dec.moneyString(total)}',
                  style: Theme.of(context)
                      .textTheme
                      .displayMedium
                      ?.copyWith(fontSize: 34),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onAddMore,
                  icon: const Icon(Icons.add),
                  label: Text(s.addItem),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: onCheckout,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text(s.payment),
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
    return AppEmptyState(
      icon: Icons.shopping_basket_outlined,
      title: s.noBills,
      hint: s.noBillsHint,
      action: FilledButton.icon(
        onPressed: onAdd,
        icon: const Icon(Icons.add),
        label: Text(s.addFirstItem),
      ),
    );
  }
}
