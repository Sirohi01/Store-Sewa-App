import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/utils/safe_dispose.dart';
import '../../../core/widgets/app_widgets.dart';
import '../domain/khata_service.dart';
import 'khata_screen.dart';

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
    final s = context.s;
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
                      ? Center(
                          child: Text(s.noTransactionsYet),
                        )
                      : ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                          ),
                          itemCount: entries.length,
                          itemBuilder: (context, i) {
                            // Reversed so the newest sits at the bottom, next
                            // to the action buttons the shopkeeper just used.
                            final index = entries.length - 1 - i;
                            return _LedgerRow(
                              entry: entries[index],
                              balanceAfter: running[index],
                              onDelete: () => _confirmDelete(
                                context,
                                ref,
                                entries[index],
                              ),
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
    BuildContext context,
    WidgetRef ref,
    KhataEntry entry,
  ) async {
    // Deleting a ledger row changes the balance, so it is never silent.
    final s = context.s;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteEntryTitle),
        content: Text(
          s.balanceWillChangeBy(Dec.moneyString(entry.signedAmount.abs())),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.delete),
          ),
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
    final s = context.s;
    final owes = summary.balance > Decimal.zero;

    final tone = summary.isSettled
        ? AppTone.brand
        : owes
            ? AppTone.danger
            : AppTone.success;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(AppSpacing.page),
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: context.tone.surface(tone),
        borderRadius: AppRadius.lg,
      ),
      child: Column(
        children: [
          Text(
            (summary.isSettled
                    ? s.settled
                    : owes
                        ? s.pendingBalance
                        : s.advanceWithShop)
                .toUpperCase(),
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            child: Text(
              '₹${Dec.moneyString(summary.balance.abs())}',
              style: Theme.of(context)
                  .textTheme
                  .displayLarge
                  ?.copyWith(color: context.tone.content(tone)),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  label: s.totalCredit,
                  value: summary.totalCredit,
                  tone: AppTone.danger,
                ),
              ),
              Container(
                width: 1,
                height: 34,
                color: context.tone.faint.withValues(alpha: 0.3),
              ),
              Expanded(
                child: _Stat(
                  label: s.totalReceived,
                  value: summary.totalReceived,
                  tone: AppTone.success,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.tone,
  });

  final String label;
  final Decimal value;
  final AppTone tone;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text(
            '₹${Dec.moneyString(value)}',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.tone.content(tone),
            ),
          ),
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
    final s = context.s;
    final isCredit = entry.type == KhataEntryType.creditGiven;
    final color = isCredit
        ? context.tone.content(AppTone.danger)
        : context.tone.content(AppTone.success);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        onTap: onDelete,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ToneIcon(
              icon: isCredit
                  ? Icons.arrow_outward_rounded
                  : Icons.south_west_rounded,
              tone: isCredit ? AppTone.danger : AppTone.success,
              size: 18,
              padding: AppSpacing.sm,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isCredit ? s.creditGiven : s.paymentReceived,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    '${_date(entry.occurredAt)}  ·  '
                    '${s.balanceAfterLabel(Dec.moneyString(balanceAfter))}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (entry.note != null && entry.note!.isNotEmpty)
                    Text(
                      entry.note!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              '${isCredit ? '+' : '-'}₹${Dec.moneyString(entry.amount)}',
              style: TextStyle(
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ],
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
    final s = context.s;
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
                  label: Text(s.giveCredit),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _entrySheet(context, ref, credit: false),
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(s.received),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: balance <= Decimal.zero
                      ? null
                      : () => _shareReminder(context, ref),
                  icon: const Icon(Icons.share_outlined),
                  label: Text(s.sendReminder),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: balance <= Decimal.zero
                      ? null
                      : () => _sendSms(context, ref),
                  icon: const Icon(Icons.sms_outlined),
                  label: Text(s.smsReminder),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _reminderMessage(BuildContext context, WidgetRef ref) {
    const service = KhataService();
    final settings = ref.read(settingsProvider);
    final prefs = ref.read(preferencesProvider);

    return service.reminderMessage(
      customerName: customerName,
      balance: balance,
      shopName: prefs.shopName ?? context.s.ourShop,
      languageCode: settings.locale.languageCode,
    );
  }

  /// Opens the system share sheet with the reminder text.
  ///
  /// No WhatsApp API and no messaging integration — the shopkeeper picks
  /// whichever app they already use to reach that customer.
  Future<void> _shareReminder(BuildContext context, WidgetRef ref) async {
    await Share.share(_reminderMessage(context, ref));
  }

  /// Opens the phone's own SMS composer, pre-filled, addressed to the
  /// customer's saved number. Nothing is sent automatically — the
  /// shopkeeper still taps send themselves.
  Future<void> _sendSms(BuildContext context, WidgetRef ref) async {
    final s = context.s;
    final withBalance =
        await ref.read(khataRepositoryProvider).byId(customerId);
    final phone = withBalance?.customer.phone;

    if (!context.mounted) return;
    if (phone == null || phone.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.noPhoneNumberSaved)),
      );
      return;
    }

    final message = _reminderMessage(context, ref);
    final uri = Uri(
      scheme: 'sms',
      path: phone.trim(),
      queryParameters: {'body': message},
    );

    final launched = await launchUrl(uri);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotOpenSmsApp)),
      );
    }
  }

  Future<void> _entrySheet(
    BuildContext context,
    WidgetRef ref, {
    required bool credit,
  }) async {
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
              Text(
                credit ? s.giveCredit : s.paymentReceived,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: amount,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: s.amount,
                  prefixText: '₹ ',
                ),
              ),
              if (!credit && balance > Decimal.zero) ...[
                const SizedBox(height: AppSpacing.sm),
                ActionChip(
                  label: Text(s.fullBalance(Dec.moneyString(balance))),
                  onPressed: () => amount.text = Dec.moneyString(balance),
                ),
              ],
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

                  final repo = ref.read(khataRepositoryProvider);
                  final noteText =
                      note.text.trim().isEmpty ? null : note.text.trim();

                  if (credit) {
                    await repo.giveCredit(
                      customerId: customerId,
                      amount: value,
                      note: noteText,
                    );
                  } else {
                    await repo.receivePayment(
                      customerId: customerId,
                      amount: value,
                      note: noteText,
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(s.save),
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
