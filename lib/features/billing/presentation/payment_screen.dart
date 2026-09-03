import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../calculator/domain/business_calculators.dart';
import '../../khata/data/khata_repository.dart';
import '../../inventory/presentation/stock_screen.dart';
import '../../khata/presentation/khata_screen.dart';
import '../../reports/presentation/reports_screen.dart';
import '../data/bill_repository.dart';
import '../domain/billing_service.dart';
import 'cart_controller.dart';

final billRepositoryProvider = Provider<BillRepository>(
  (ref) => throw UnimplementedError(
    'billRepositoryProvider is overridden in bootstrap',
  ),
);

/// Payment and change.
///
/// The change figure is the number the shopkeeper reads while a customer waits
/// with a note in hand, so it gets the largest type on the screen.
class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({super.key});

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  final _received = TextEditingController();
  bool _saving = false;
  String? _customerName;

  static const _quickNotes = ['100', '200', '500', '1000', '2000'];
  static const _calc = BusinessCalculators();

  @override
  void dispose() {
    _received.dispose();
    super.dispose();
  }

  /// Picks the customer whose khata this bill goes onto. A credit sale without
  /// a customer would be a debt with nobody attached to it, so the Complete
  /// button stays disabled until one is chosen.
  Future<void> _pickCustomer(BuildContext context) async {
    final customers =
        await ref.read(khataRepositoryProvider).customersWithBalances();
    if (!context.mounted) return;

    final picked = await showModalBottomSheet<CustomerWithBalance>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (_, scrollController) => customers.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: const Text('No customers yet. Add one from the Khata tab.'),
                ),
              )
            : ListView.builder(
                controller: scrollController,
                itemCount: customers.length,
                itemBuilder: (_, i) => ListTile(
                  title: Text(customers[i].customer.name),
                  subtitle: customers[i].customer.phone == null
                      ? null
                      : Text(customers[i].customer.phone!),
                  trailing: const Text('Due ₹${Dec.moneyString(customers[i].balance)}')
                          : context.tone.faint,
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, customers[i]),
                ),
              ),
      ),
    );

    if (picked == null) return;
    ref.read(cartControllerProvider.notifier).setCustomer(picked.customer.id);
    setState(() => _customerName = picked.customer.name);
  }

  Future<void> _complete(Decimal total, ChangeResult? change) async {
    setState(() => _saving = true);
    try {
      final cart = ref.read(cartControllerProvider);
      final billId = await ref.read(billRepositoryProvider).checkout(
            cart: cart,
            totals: cart.totals(),
            amountReceived: change?.received,
            changeGiven: change?.balance,
          );

      ref.read(cartControllerProvider.notifier).clear();
      ref.invalidate(customersWithBalancesProvider);
      ref.invalidate(trackedProductsProvider);
      ref.invalidate(reportBundleProvider);

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: const Text('Bill saved (${billId.substring(0, 12)})')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is StateError
                ? e.message
                : 'Could not save the bill. Nothing was changed.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final cart = ref.watch(cartControllerProvider);
    final controller = ref.read(cartControllerProvider.notifier);
    final totals = cart.totals();

    final received = Dec.tryParse(_received.text);
    final change = received == null
        ? null
        : _calc.change(billAmount: totals.total, received: received);

    final canComplete = cart.paymentMethod == PaymentMethod.cash
        ? (change != null && !change.isShort)
        : cart.paymentMethod != PaymentMethod.khata || cart.customerId != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Payment')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            s.total,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const Text('₹${Dec.moneyString(totals.total)}').textTheme.displayMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SegmentedButton<PaymentMethod>(
                    segments: const [
                      ButtonSegment(
                        value: PaymentMethod.cash,
                        label: const Text('Cash'),
                      ),
                      ButtonSegment(
                        value: PaymentMethod.upi,
                        label: const Text('UPI'),
                      ),
                      ButtonSegment(
                        value: PaymentMethod.khata,
                        label: const Text('Khata'),
                      ),
                    ],
                    selected: {cart.paymentMethod},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) {
                      controller.setPaymentMethod(v.first);
                      // Switching away from Khata must drop the customer,
                      // otherwise a cash sale silently keeps them attached
                      // and the bill records a customer who never took credit.
                      if (v.first != PaymentMethod.khata) {
                        controller.setCustomer(null);
                        setState(() => _customerName = null);
                      }
                    },
                  ),
                  if (cart.paymentMethod == PaymentMethod.cash) ...[
                    const SizedBox(height: AppSpacing.xl),
                    TextField(
                      controller: _received,
                      autofocus: true,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Cash'Received,
                        prefixText: '₹ ',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        for (final note in _quickNotes)
                          ActionChip(
                            label: const Text('₹$note'),
                            onPressed: () => setState(() {
                              _received.text = note;
                            }),
                          ),
                        ActionChip(
                          label: const Text('Exact'),
                          onPressed: () => setState(() {
                            _received.text = Dec.moneyString(totals.total);
                          }),
                        ),
                      ],
                    ),
                    if (change != null) ...[
                      const SizedBox(height: AppSpacing.xxl),
                      // Two states, two colours, one very large number.
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        decoration: BoxDecoration(
                          color: change.isShort
                              ? context.tone.surface(AppTone.danger)
                              : context.tone.surface(AppTone.success),
                          borderRadius: AppRadius.lg,
                        ),
                        child: Column(
                          children: [
                            Text(
                              change.isShort ? s.moreRequired : s.returnAmount,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1,
                                color: change.isShort
                                    ? context.tone.content(AppTone.danger)
                                    : context.tone.content(AppTone.success),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            FittedBox(
                              child: const Text('₹${Dec.moneyString(change.magnitude)}')
                                    .textTheme
                                    .displayLarge
                                    ?.copyWith(
                                      color: change.isShort
                                          ? context.tone.content(AppTone.danger)
                                          : context.tone
                                              .content(AppTone.success),
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                  if (cart.paymentMethod == PaymentMethod.khata) ...[
                    const SizedBox(height: AppSpacing.xl),
                    Card(
                      color: cart.customerId == null
                          ? context.tone.surface(AppTone.warning)
                          : null,
                      child: ListTile(
                        leading: Icon(
                          cart.customerId == null
                              ? Icons.person_search_outlined
                              : Icons.person,
                          color: cart.customerId == null
                              ? context.tone.content(AppTone.warning)
                              : AppColors.primary,
                        ),
                        title: Text(_customerName ?? 'Choose a customer'),
                        subtitle: const Text(
                          'The bill amount is added to their khata.',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _pickCustomer(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: FilledButton(
                onPressed: (_saving || !canComplete)
                    ? null
                    : () => _complete(totals.total, change),
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : const Text('Complete sale'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
