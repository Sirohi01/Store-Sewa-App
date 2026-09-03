import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../database/app_database.dart';

const expenseCategories = [
  'Transport', 'Electricity', 'Rent', 'Salary',
  'Maintenance', 'Tea/Food', 'Purchase', 'Miscellaneous',
];

final expensesProvider = StreamProvider.autoDispose<List<Expense>>(
  (ref) => ref.watch(databaseProvider).inventoryDao.watchExpenses(),
);

class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(expensesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Expenses')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_expenses',
        onPressed: () => _addExpense(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Expense'),
      ),
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) =>
              const Center(child: const Text('Could not load expenses.')),
          data: (expenses) {
            if (expenses.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.receipt_outlined,
                          size: 56, color: context.tone.faint,),
                      const SizedBox(height: AppSpacing.lg),
                      const Text('No expenses recorded yet.'),
                    ],
                  ),
                ),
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
                  child: Card(
                    color: context.tone.surface(AppTone.warning),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('This month').textTheme.titleMedium,),
                          const Text('₹${Dec.moneyString(monthTotal)}')
                                .textTheme
                                .displayMedium
                                ?.copyWith(
                                    fontSize: 30, color: context.tone.content(AppTone.warning),),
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
                    itemCount: expenses.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final e = expenses[i];
                      return Card(
                        child: ListTile(
                          shape: const RoundedRectangleBorder(
                              borderRadius: AppRadius.md,),
                          title: Text(e.category),
                          subtitle: Text(
                            '${e.occurredAt.day}/${e.occurredAt.month}/${e.occurredAt.year}'
                            '${e.note == null ? '' : ' · ${e.note}'}',
                          ),
                          trailing: Text(
                            '₹${Dec.moneyString(e.amount)}',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700,),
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
                const Text('New expense').textTheme.titleLarge,),
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  controller: amount,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Amount', prefixText: '₹ ',),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final c in expenseCategories)
                      ChoiceChip(
                        label: Text(c),
                        selected: category == c,
                        onSelected: (_) =>
                            setSheetState(() => category = c),
                      ),
                  ],
                ),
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

                    final now = DateTime.now();
                    await ref
                        .read(databaseProvider)
                        .inventoryDao
                        .addExpense(
                          ExpensesCompanion.insert(
                            id: 'exp_${now.microsecondsSinceEpoch}',
                            amount: value,
                            category: category,
                            note: Value(
                                note.text.trim().isEmpty ? null : note.text,),
                            occurredAt: now,
                            createdAt: now,
                          ),
                        );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Save'),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );

    amount.dispose();
    note.dispose();
  }
}
