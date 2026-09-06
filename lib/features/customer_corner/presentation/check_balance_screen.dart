import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../database/app_database.dart';
import '../../khata/domain/khata_service.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../khata/presentation/khata_screen.dart'
    show khataRepositoryProvider;

/// Lets a customer look up their own khata balance by phone number, on the
/// shopkeeper's phone. Strictly read-only — no give-credit, no receive-
/// payment, no delete. Matches by phone against the same search index the
/// shopkeeper's own khata search uses.
class CheckBalanceScreen extends ConsumerStatefulWidget {
  const CheckBalanceScreen({super.key});

  @override
  ConsumerState<CheckBalanceScreen> createState() => _CheckBalanceScreenState();
}

class _CheckBalanceScreenState extends ConsumerState<CheckBalanceScreen> {
  final _phoneController = TextEditingController();
  bool _searching = false;
  List<Customer> _matches = const [];
  Customer? _selected;
  bool _searched = false;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) return;

    setState(() {
      _searching = true;
      _selected = null;
      _searched = true;
    });

    final results = await ref.read(khataRepositoryProvider).search(phone);
    final matches = results
        .where((c) => c.phone != null && c.phone!.contains(phone))
        .toList();

    if (!mounted) return;
    setState(() {
      _matches = matches;
      _searching = false;
      _selected = matches.length == 1 ? matches.first : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;

    return Scaffold(
      appBar: AppBar(title: Text(s.checkMyBalance)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  labelText: s.enterYourPhoneNumber,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: _searching ? null : _search,
                child: _searching
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : Text(s.checkBalance),
              ),
              const SizedBox(height: AppSpacing.lg),
              Expanded(child: _results(context, s)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _results(BuildContext context, AppStrings s) {
    if (!_searched) return const SizedBox.shrink();

    if (_matches.isEmpty) {
      return Center(child: Text(s.noCustomerFoundForPhone));
    }

    if (_selected == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.multipleCustomersFound),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: ListView.builder(
              itemCount: _matches.length,
              itemBuilder: (context, i) => AppCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  title: Text(_matches[i].name),
                  subtitle: Text(_matches[i].phone ?? ''),
                  onTap: () => setState(() => _selected = _matches[i]),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return _BalanceView(customer: _selected!);
  }
}

class _BalanceView extends ConsumerWidget {
  const _BalanceView({required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;

    return StreamBuilder<List<KhataEntry>>(
      stream: ref.watch(khataRepositoryProvider).watchLedger(customer.id),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final entries = snapshot.data!;
        const service = KhataService();
        final summary = service.summarise(entries);
        final recent = entries.reversed.take(5).toList();

        return ListView(
          children: [
            AppCard(
              padding: EdgeInsets.zero,
              color: summary.balance > Decimal.zero
                  ? context.tone.surface(AppTone.danger)
                  : summary.isAdvance
                      ? context.tone.surface(AppTone.success)
                      : null,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      s.yourBalance,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '₹${Dec.moneyString(summary.balance.abs())}',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: summary.balance > Decimal.zero
                            ? context.tone.content(AppTone.danger)
                            : summary.isAdvance
                                ? context.tone.content(AppTone.success)
                                : null,
                      ),
                    ),
                    Text(
                      summary.balance > Decimal.zero
                          ? s.due
                          : summary.isAdvance
                              ? s.advance
                              : s.settled,
                    ),
                  ],
                ),
              ),
            ),
            if (recent.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(
                s.recentEntries,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final e in recent)
                AppCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    title: Text(
                      e.type == KhataEntryType.paymentReceived
                          ? '- ₹${Dec.moneyString(e.amount)}'
                          : '+ ₹${Dec.moneyString(e.amount)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: e.type == KhataEntryType.paymentReceived
                            ? context.tone.content(AppTone.success)
                            : context.tone.content(AppTone.danger),
                      ),
                    ),
                    subtitle: Text(_date(e.occurredAt)),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  String _date(DateTime dt) =>
      '${dt.day}/${dt.month}/${dt.year}  ${dt.hour.toString().padLeft(2, '0')}:'
      '${dt.minute.toString().padLeft(2, '0')}';
}
