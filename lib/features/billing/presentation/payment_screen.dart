import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/widgets/app_widgets.dart';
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

/// The bill total, on the brand gradient so it anchors the screen without
/// competing with the change figure below it.
class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.total});

  final Decimal total;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: isDark ? AppGradients.brandDark : AppGradients.brand,
        borderRadius: AppRadius.lg,
        boxShadow: AppShadows.raised(isDark),
      ),
      child: Column(
        children: [
          Text(
            s.total.toUpperCase(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            child: Text(
              '₹${Dec.moneyString(total)}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 44,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
    final s = context.s;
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
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Text(s.noCustomersYet),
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
                  trailing: Text(
                    s.dueAmount(Dec.moneyString(customers[i].balance)),
                    style: TextStyle(
                      color: customers[i].owes
                          ? context.tone.content(AppTone.danger)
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
    final s = context.s;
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
        SnackBar(content: Text(s.billSaved(billId.substring(0, 12)))),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is StateError ? e.message : s.couldNotSaveBill,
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
      appBar: AppBar(title: Text(s.payment)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  _TotalCard(total: totals.total),
                  const SizedBox(height: AppSpacing.xl),
                  SegmentedButton<PaymentMethod>(
                    segments: [
                      ButtonSegment(
                        value: PaymentMethod.cash,
                        label: Text(s.cash),
                      ),
                      ButtonSegment(
                        value: PaymentMethod.upi,
                        label: Text(s.upi),
                      ),
                      ButtonSegment(
                        value: PaymentMethod.khata,
                        label: Text(s.khata),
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
                      decoration: InputDecoration(
                        labelText: s.cashReceived,
                        prefixText: '₹ ',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        for (final note in _quickNotes)
                          ActionChip(
                            label: Text('₹$note'),
                            onPressed: () => setState(() {
                              _received.text = note;
                            }),
                          ),
                        ActionChip(
                          label: Text(s.exact),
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
                              child: Text(
                                '₹${Dec.moneyString(change.magnitude)}',
                                style: Theme.of(context)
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
                    AppCard(
                      color: cart.customerId == null
                          ? context.tone.surface(AppTone.warning)
                          : null,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: AppListRow(
                        icon: cart.customerId == null
                            ? Icons.person_search_outlined
                            : Icons.person,
                        tone: cart.customerId == null
                            ? AppTone.warning
                            : AppTone.brand,
                        title: _customerName ?? s.chooseCustomer,
                        subtitle: s.khataAddsToBill,
                        onTap: () => _pickCustomer(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: Theme.of(context).cardTheme.color,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                boxShadow: AppShadows.raised(
                  Theme.of(context).brightness == Brightness.dark,
                ),
              ),
              child: FilledButton.icon(
                onPressed: (_saving || !canComplete)
                    ? null
                    : () => _complete(totals.total, change),
                icon: _saving
                    ? const SizedBox.shrink()
                    : const Icon(Icons.check_circle_outline),
                label: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : Text(s.completeSale),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
