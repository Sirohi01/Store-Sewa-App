import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/utils/safe_dispose.dart';
import '../../../database/app_database.dart';
import '../../../core/widgets/app_widgets.dart';

const expenseCategories = [
  'Transport',
  'Electricity',
  'Rent',
  'Salary',
  'Maintenance',
  'Tea/Food',
  'Purchase',
  'Miscellaneous',
];

final expensesProvider = StreamProvider.autoDispose<List<DbExpense>>(
  (ref) => ref.watch(databaseProvider).inventoryDao.watchExpenses(),
);

class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(expensesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.expenses)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_expenses',
        onPressed: () => _addExpense(context, ref),
        icon: const Icon(Icons.add),
        label: Text(s.expense),
      ),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(child: Text(s.couldNotLoadExpenses)),
          data: (expenses) {
            if (expenses.isEmpty) {
              return AppEmptyState(
                icon: Icons.receipt_outlined,
                title: s.noExpensesYet,
              );
            }

            // This month only. A running all-time total is a number nobody
            // acts on; the current month is what a shopkeeper compares against.
            final now = DateTime.now();
            var monthTotal = Decimal.zero;
            for (final e in expenses) {
              if (e.occurredAt.year == now.year &&
                  e.occurredAt.month == now.month) {
                monthTotal += e.amount;
              }
            }

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: AppCard(
                    color: context.tone.surface(AppTone.warning),
                    child: Padding(
                      padding: EdgeInsets.zero,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            s.thisMonth,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            '₹${Dec.moneyString(monthTotal)}',
                            style: Theme.of(context)
                                .textTheme
                                .displayMedium
                                ?.copyWith(
                                  fontSize: 30,
                                  color: context.tone.content(AppTone.warning),
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      96,
                    ),
                    itemCount: expenses.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final e = expenses[i];
                      return AppCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppRadius.md,
                          ),
                          title: Text(s.categoryLabel(e.category)),
                          subtitle: Text(
                            '${e.occurredAt.day}/${e.occurredAt.month}/${e.occurredAt.year}'
                            '${e.note == null ? '' : ' · ${e.note}'}',
                          ),
                          trailing: Text(
                            '₹${Dec.moneyString(e.amount)}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onLongPress: () async {
                            await ref
                                .read(databaseProvider)
                                .inventoryDao
                                .deleteExpense(e.id);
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

  Future<void> _addExpense(BuildContext context, WidgetRef ref) async {
    final s = context.s;
    final amount = TextEditingController();
    final note = TextEditingController();
    var category = expenseCategories.first;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: StatefulBuilder(
          builder: (ctx, setSheetState) => Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.newExpense, style: Theme.of(ctx).textTheme.titleLarge),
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
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final c in expenseCategories)
                      ChoiceChip(
                        label: Text(s.categoryLabel(c)),
                        selected: category == c,
                        onSelected: (_) => setSheetState(() => category = c),
                      ),
                  ],
                ),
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

                    final now = DateTime.now();
                    await ref.read(databaseProvider).inventoryDao.addExpense(
                          ExpensesCompanion.insert(
                            id: 'exp_${now.microsecondsSinceEpoch}',
                            amount: value,
                            category: category,
                            note: Value(
                              note.text.trim().isEmpty ? null : note.text,
                            ),
                            occurredAt: now,
                            createdAt: now,
                          ),
                        );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: Text(s.save),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );

    disposeAfterClose([amount, note]);
  }
}
