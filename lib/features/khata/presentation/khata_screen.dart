import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../data/khata_repository.dart';
import 'customer_ledger_screen.dart';

final khataRepositoryProvider = Provider<KhataRepository>((ref) =>
    throw UnimplementedError('khataRepositoryProvider is overridden in bootstrap'),);

final customersWithBalancesProvider =
    FutureProvider.autoDispose<List<CustomerWithBalance>>(
  (ref) => ref.watch(khataRepositoryProvider).customersWithBalances(),
);

class KhataScreen extends ConsumerWidget {
  const KhataScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(customersWithBalancesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.khata),
        automaticallyImplyLeading: !embedded,
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_khata',
        onPressed: () => _addCustomer(context, ref),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Customer'),
      ),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) =>
              const Center(child: const Text('Could not load khata.')),
          data: (customers) {
            if (customers.isEmpty) {
              return _Empty(
                title: s.noKhata,
                hint: s.noKhataHint,
                onAdd: () => _addCustomer(context, ref),
              );
            }

            // Total outstanding counts only what is owed. Advances held for
            // customers are money the shop has, not money it is due, and
            // netting them off would understate the debt on the street.
            var totalDue = Decimal.zero;
            for (final c in customers) {
              if (c.owes) totalDue += c.balance;
            }

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Card(
                    color: context.tone.surface(AppTone.brand),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Total pending').textTheme.labelLarge,),
                          const SizedBox(height: AppSpacing.xs),
                          const Text('₹${Dec.moneyString(totalDue)}')
                                .textTheme
                                .displayMedium
                                ?.copyWith(color: AppColors.primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg, 0, AppSpacing.lg, 96,),
                    itemCount: customers.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final entry = customers[i];
                      return Card(
                        child: ListTile(
                          shape: const RoundedRectangleBorder(
                              borderRadius: AppRadius.md,),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                              vertical: AppSpacing.sm,),
                          leading: CircleAvatar(
                            backgroundColor: entry.owes
                                ? context.tone.surface(AppTone.danger)
                                : context.tone.surface(AppTone.success),
                            child: Text(
                              entry.customer.name.characters.first
                                  .toUpperCase(),
                              style: TextStyle(
                                color: entry.owes
                                    ? context.tone.content(AppTone.danger)
                                    : context.tone.content(AppTone.success),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          title: Text(entry.customer.name,
                              style:
                                  Theme.of(context).textTheme.titleMedium,),
                          subtitle: entry.customer.phone == null
                              ? null
                              : Text(entry.customer.phone!),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '₹${Dec.moneyString(entry.balance.abs())}',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: entry.owes
                                      ? context.tone.content(AppTone.danger)
                                      : entry.hasAdvance
                                          ? context.tone.content(AppTone.success)
                                          : context.tone.faint,
                                ),
                              ),
                              Text(
                                entry.owes
                                    ? 'Due'
                                    : entry.hasAdvance
                                        ? 'Advance'
                                        : 'Settled',
                                style:
                                    Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => CustomerLedgerScreen(
                                  customerId: entry.customer.id,
                                  customerName: entry.customer.name,
                                ),
                              ),
                            );
                            ref.invalidate(customersWithBalancesProvider);
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _addCustomer(BuildContext context, WidgetRef ref) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => const _AddCustomerSheet(),
    );

    if (saved ?? false) ref.invalidate(customersWithBalancesProvider);
  }
}

class _AddCustomerSheet extends ConsumerStatefulWidget {
  const _AddCustomerSheet();

  @override
  ConsumerState<_AddCustomerSheet> createState() => _AddCustomerSheetState();
}

class _AddCustomerSheetState extends ConsumerState<_AddCustomerSheet> {
  late final TextEditingController _name;
  late final TextEditingController _phone;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _phone = TextEditingController();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('New customer').textTheme.titleLarge),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone (optional)'),
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton(
              onPressed: () async {
                if (_name.text.trim().isEmpty) return;
                await ref.read(khataRepositoryProvider).saveCustomer(
                      name: _name.text,
                      phone: _phone.text.isEmpty ? null : _phone.text,
                    );
                if (!context.mounted) return;
                Navigator.pop(context, true);
              },
              child: const Text('Save'),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.hint, required this.onAdd});

  final String title;
  final String hint;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_outlined,
                  size: 56, color: context.tone.faint,),
              const SizedBox(height: AppSpacing.lg),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(hint,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,),
              const SizedBox(height: AppSpacing.xl),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.person_add_alt),
                label: const Text('Add customer'),
              ),
            ],
          ),
        ),
      );
}
