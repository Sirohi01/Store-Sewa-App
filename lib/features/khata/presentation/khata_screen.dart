import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/khata_repository.dart';
import 'customer_ledger_screen.dart';

final khataRepositoryProvider = Provider<KhataRepository>(
  (ref) => throw UnimplementedError(
    'khataRepositoryProvider is overridden in bootstrap',
  ),
);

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
        label: Text(s.customer),
      ),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(child: Text(s.couldNotLoadKhata)),
          data: (customers) {
            if (customers.isEmpty) {
              return _Empty(
                title: s.noKhata,
                hint: s.noKhataHint,
                onAdd: () => _addCustomer(context, ref),
              );
            }
            var totalDue = Decimal.zero;
            for (final c in customers) {
              if (c.owes) totalDue += c.balance;
            }

            final owingCount = customers.where((c) => c.owes).length;

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    AppSpacing.sm,
                    AppSpacing.page,
                    AppSpacing.lg,
                  ),
                  child: _TotalDueCard(
                    total: totalDue,
                    owingCount: owingCount,
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page,
                      0,
                      AppSpacing.page,
                      96,
                    ),
                    itemCount: customers.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final entry = customers[i];
                      final tone = entry.owes
                          ? AppTone.danger
                          : entry.hasAdvance
                              ? AppTone.success
                              : AppTone.neutral;

                      return AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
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
                        child: Row(
                          children: [
                            _Avatar(
                              name: entry.customer.name,
                              tone:
                                  entry.owes ? AppTone.danger : AppTone.success,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.customer.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  if (entry.customer.phone != null)
                                    Text(
                                      entry.customer.phone!,
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '₹${Dec.moneyString(entry.balance.abs())}',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                    color: context.tone.content(tone),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                TonePill(
                                  tone: tone,
                                  label: entry.owes
                                      ? s.due
                                      : entry.hasAdvance
                                          ? s.advance
                                          : s.settled,
                                ),
                              ],
                            ),
                          ],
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
    final s = context.s;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.newCustomer, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: s.name),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: s.phoneOptional),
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
              child: Text(s.save),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
  }
}

/// The one figure the shopkeeper opens this screen for, on the brand
/// gradient so it reads before anything else on the page.
class _TotalDueCard extends StatelessWidget {
  const _TotalDueCard({required this.total, required this.owingCount});

  final Decimal total;
  final int owingCount;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: isDark ? AppGradients.brandDark : AppGradients.brand,
        borderRadius: AppRadius.lg,
        boxShadow: AppShadows.raised(isDark),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.totalPending.toUpperCase(),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '₹${Dec.moneyString(total)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                    ),
                  ),
                ),
                if (owingCount > 0)
                  Text(
                    s.customersOweCount(owingCount),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.menu_book_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
        ],
      ),
    );
  }
}

/// Initial-letter avatar, tinted by whether the customer owes or not.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.tone});

  final String name;
  final AppTone tone;

  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.tone.surface(tone),
          shape: BoxShape.circle,
        ),
        child: Text(
          name.characters.first.toUpperCase(),
          style: TextStyle(
            color: context.tone.content(tone),
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.hint, required this.onAdd});

  final String title;
  final String hint;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => AppEmptyState(
        icon: Icons.menu_book_outlined,
        title: title,
        hint: hint,
        action: FilledButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.person_add_alt),
          label: Text(context.s.addCustomer),
        ),
      );
}
