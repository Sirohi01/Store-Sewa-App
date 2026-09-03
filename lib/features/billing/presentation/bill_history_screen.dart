import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import 'cart_controller.dart';
import 'held_and_returns_screen.dart';
import 'payment_screen.dart';

final billHistoryProvider = StreamProvider<List<Bill>>(
  (ref) => ref.watch(billRepositoryProvider).watchBills(),
);

class BillHistoryScreen extends ConsumerWidget {
  const BillHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final bills = ref.watch(billHistoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Bill history')),
      body: SafeArea(
        child: bills.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const Center(
            child: const Text('Could not load bills.'),
          ),
          data: (list) {
            if (list.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.receipt_long_outlined,
                          size: 56, color: context.tone.faint,),
                      const SizedBox(height: AppSpacing.lg),
                      Text(s.noBills,
                          style: Theme.of(context).textTheme.titleMedium,),
                      const SizedBox(height: AppSpacing.xs),
                      Text(s.noBillsHint,
                          style: Theme.of(context).textTheme.bodyMedium,),
                    ],
                  ),
                ),
              );
            }

            // Grouped by day, because "when did I sell that" is how a
            // shopkeeper searches, not by bill number.
            final grouped = <String, List<Bill>>{};
            for (final b in list) {
              grouped.putIfAbsent(_dayLabel(b.createdAt), () => []).add(b);
            }

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                for (final entry in grouped.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.xs,
                        AppSpacing.lg, AppSpacing.xs, AppSpacing.sm,),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(entry.key,
                            style: Theme.of(context).textTheme.labelLarge,),
                        const Text('₹${Dec.moneyString(entry.value.fold(
                            Dec.zero,
                            (sum, b) => sum + b.total,
                          ),)}').textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
                  for (final bill in entry.value)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Card(
                        child: ListTile(
                          shape: const RoundedRectangleBorder(
                              borderRadius: AppRadius.md,),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                              vertical: AppSpacing.sm,),
                          title: Text(bill.billNumber),
                          subtitle: Text(
                            '${_time(bill.createdAt)} · ${bill.paymentMethod}',
                          ),
                          trailing: Text(
                            '₹${Dec.moneyString(bill.total)}',
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700,),
                          ),
                          onTap: () => _showDetails(context, ref, bill),
                        ),
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  String _dayLabel(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(day).inDays;

    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return '${day.day}/${day.month}/${day.year}';
  }

  String _time(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  Future<void> _showDetails(
      BuildContext context, WidgetRef ref, Bill bill,) async {
    final items = await ref.read(billRepositoryProvider).itemsFor(bill.id);
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(bill.billNumber,
                  style: Theme.of(ctx).textTheme.titleLarge,),
              const SizedBox(height: AppSpacing.lg),
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(child: Text(item.productName)),
                      const Text('₹${Dec.moneyString(item.lineTotal)}'),
                    ],
                  ),
                ),
              const Divider(height: AppSpacing.xl),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total'),),
                  Text('₹${Dec.moneyString(bill.total)}',
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800,),),
                ],
              ),
              if (bill.changeGiven != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Received ₹${Dec.moneyString(bill.amountReceived!)} · '
                  'Change ₹${Dec.moneyString(bill.changeGiven!)}',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _repeat(ctx, ref, items),
                      icon: const Icon(Icons.repeat),
                      label: const Text('Repeat'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: bill.total <= Decimal.zero
                          ? null
                          : () {
                              Navigator.pop(ctx);
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ReturnScreen(bill: bill),
                                ),
                              );
                            },
                      icon: const Icon(Icons.undo),
                      label: const Text('Return'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }

  /// Loads the same items into a fresh cart at today's prices.
  Future<void> _repeat(
      BuildContext ctx, WidgetRef ref, List<BillItem> items,) async {
    await ref.read(cartControllerProvider.notifier).loadRepeat(
          [
            for (final i in items)
              (
                productId: i.productId,
                name: i.productName,
                baseQuantity: i.baseQuantity,
                unitId: i.displayUnitId,
              ),
          ],
          ref.read(productRepositoryProvider).findById,
        );

    if (!ctx.mounted) return;
    Navigator.pop(ctx);
    ScaffoldMessenger.of(ctx).showSnackBar(
      const SnackBar(
          content: const Text('Items loaded into the bill at current prices.'),),
    );
  }
}
