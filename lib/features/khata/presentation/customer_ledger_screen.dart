import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../domain/khata_service.dart';
import 'khata_screen.dart';

/// Full ledger for one customer.
///
/// Every row shows the balance *after* that entry, so a shopkeeper and a
/// customer can walk the history together and agree on where the number came
/// from — which is what actually settles a khata dispute.
class CustomerLedgerScreen extends ConsumerWidget {
  const CustomerLedgerScreen({
    super.key,
    required this.customerId,
    required this.customerName,
  });

  final String customerId;
  final String customerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(khataRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: Text(customerName)),
      body: SafeArea(
        child: StreamBuilder<List<KhataEntry>>(
          stream: repo.watchLedger(customerId),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final entries = snapshot.data!;
            const service = KhataService();
            final summary = service.summarise(entries);
            final running = service.runningBalances(entries);

            return Column(
              children: [
                _BalanceHeader(summary: summary),

                Expanded(
                  child: entries.isEmpty
                      ? const Center(
                          child: const Text('No transactions yet.'),
                        )
                      : ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,),
                          itemCount: entries.length,
                          itemBuilder: (context, i) {
                            // Reversed so the newest sits at the bottom, next
                            // to the action buttons the shopkeeper just used.
                            final index = entries.length - 1 - i;
                            return _LedgerRow(
                              entry: entries[index],
                              balanceAfter: running[index],
                              onDelete: () => _confirmDelete(
                                  context, ref, entries[index],),
                            );
                          },
                        ),
                ),

                _Actions(
                  customerId: customerId,
                  customerName: customerName,
                  balance: summary.balance,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, KhataEntry entry,) async {
    // Deleting a ledger row changes the balance, so it is never silent.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: Text(
          'The balance will change by ₹${Dec.moneyString(entry.signedAmount.abs())}.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),),
        ],
      ),
    );

    if (confirmed ?? false) {
      await ref.read(khataRepositoryProvider).deleteEntry(entry.id);
    }
  }
}

class _BalanceHeader extends StatelessWidget {
  const _BalanceHeader({required this.summary});

  final KhataSummary summary;

  @override
  Widget build(BuildContext context) {
    final owes = summary.balance > Decimal.zero;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(AppSpacing.lg),
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: summary.isSettled
            ? context.tone.surface(AppTone.brand)
            : owes
                ? context.tone.surface(AppTone.danger)
                : context.tone.surface(AppTone.success),
        borderRadius: AppRadius.lg,
      ),
      child: Column(
        children: [
          Text(
            summary.isSettled
                ? 'Settled'
                : owes
                    ? 'Pending balance'
                    : 'Advance with shop',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            child: const Text('₹${Dec.moneyString(summary.balance.abs())}').textTheme.displayLarge?.copyWith(
                    color: summary.isSettled
                        ? AppColors.primary
                        : owes
                            ? context.tone.content(AppTone.danger)
                            : context.tone.content(AppTone.success),
                  ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _Stat(label: 'Total credit', value: summary.totalCredit),
              _Stat(label: 'Total received', value: summary.totalReceived),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final Decimal value;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const Text('₹${Dec.moneyString(value)}'),),
        ],
      );
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.entry,
    required this.balanceAfter,
    required this.onDelete,
  });

  final KhataEntry entry;
  final Decimal balanceAfter;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isCredit = entry.type == KhataEntryType.creditGiven;
    final color = isCredit ? context.tone.content(AppTone.danger) : context.tone.content(AppTone.success);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Card(
        child: ListTile(
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
          leading: Icon(
            isCredit ? Icons.arrow_upward : Icons.arrow_downward,
            color: color,
          ),
          title: Text(
            isCredit ? 'Credit given' : 'Payment received',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          subtitle: Text(
            '${_date(entry.occurredAt)}  ·  Balance ₹${Dec.moneyString(balanceAfter)}'
            '${entry.note == null ? '' : '\n${entry.note}'}',
          ),
          isThreeLine: entry.note != null,
          trailing: Text(
            '${isCredit ? '+' : '-'}₹${Dec.moneyString(entry.amount)}',
            style: TextStyle(
                color: color, fontSize: 16, fontWeight: FontWeight.w700,),
          ),
          onLongPress: onDelete,
        ),
      ),
    );
  }

  String _date(DateTime dt) =>
      '${dt.day}/${dt.month}/${dt.year}  ${dt.hour.toString().padLeft(2, '0')}:'
      '${dt.minute.toString().padLeft(2, '0')}';
}

class _Actions extends ConsumerWidget {
  const _Actions({
    required this.customerId,
    required this.customerName,
    required this.balance,
  });

  final String customerId;
  final String customerName;
  final Decimal balance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                child: OutlinedButton.icon(
                  onPressed: () => _entrySheet(context, ref, credit: true),
                  icon: const Icon(Icons.add),
                  label: const Text('Give credit'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _entrySheet(context, ref, credit: false),
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Received'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: balance <= Decimal.zero
                ? null
                : () => _shareReminder(context, ref),
            icon: const Icon(Icons.share_outlined),
            label: const Text('Send reminder'),
          ),
        ],
      ),
    );
  }

  /// Opens the system share sheet with the reminder text.
  ///
  /// No WhatsApp API and no messaging integration — the shopkeeper picks
  /// whichever app they already use to reach that customer.
  Future<void> _shareReminder(BuildContext context, WidgetRef ref) async {
    const service = KhataService();
    final settings = ref.read(settingsProvider);
    final prefs = ref.read(preferencesProvider);

    final message = service.reminderMessage(
      customerName: customerName,
      balance: balance,
      shopName: prefs.shopName ?? 'Our shop',
      languageCode: settings.locale.languageCode,
    );

    await Share.share(message);
  }

  Future<void> _entrySheet(BuildContext context, WidgetRef ref,
      {required bool credit,}) async {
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
              Text(credit ? 'Give credit' : 'Payment received',
                  style: Theme.of(ctx).textTheme.titleLarge,),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: amount,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Amount', prefixText: '₹ ',),
              ),
              if (!credit && balance > Decimal.zero) ...[
                const SizedBox(height: AppSpacing.sm),
                ActionChip(
                  label: const Text('Full balance ₹${Dec.moneyString(balance)}'),
                  onPressed: () => amount.text = Dec.moneyString(balance),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: note,
                decoration:
                    const InputDecoration(labelText: '₹$note'Optional),
              ),
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: () async {
                  final value = Dec.tryParse(amount.text);
                  if (value == null || value <= Decimal.zero) return;

                  final repo = ref.read(khataRepositoryProvider);
                  final noteText =
                      note.text.trim().isEmpty ? null : note.text.trim();

                  if (credit) {
                    await repo.giveCredit(
                        customerId: customerId,
                        amount: value,
                        note: noteText,);
                  } else {
                    await repo.receivePayment(
                        customerId: customerId,
                        amount: value,
                        note: noteText,);
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Save'),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );

    amount.dispose();
    note.dispose();
  }
}
