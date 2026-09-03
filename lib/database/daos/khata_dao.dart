import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

import '../../core/utils/decimal_x.dart';
import '../../features/khata/domain/khata_service.dart';
import '../app_database.dart';
import '../tables/catalog_tables.dart';
import '../tables/transaction_tables.dart';

part 'khata_dao.g.dart';

@DriftAccessor(tables: [Customers, KhataEntries])
class KhataDao extends DatabaseAccessor<AppDatabase> with _$KhataDaoMixin {
  KhataDao(super.db);

  Stream<List<Customer>> watchCustomers() => (select(customers)
        ..where((c) => c.isActive.equals(true))
        ..orderBy([(c) => OrderingTerm(expression: c.name)]))
      .watch();

  Future<List<Customer>> search(String query, {int limit = 40}) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return (select(customers)..limit(limit)).get();
    return (select(customers)
          ..where((c) => c.searchIndex.like('%$q%'))
          ..limit(limit))
        .get();
  }

  Future<void> upsertCustomer(CustomersCompanion customer) =>
      into(customers).insertOnConflictUpdate(customer);

  /// Ledger for one customer, oldest first — the order the timeline and the
  /// running-balance column both need.
  Stream<List<KhataEntry>> watchLedger(String customerId) =>
      (select(khataEntries)
            ..where((e) => e.customerId.equals(customerId))
            ..orderBy([(e) => OrderingTerm(expression: e.occurredAt)]))
          .watch()
          .map((rows) => rows.map(_toDomain).toList());

  Future<void> addEntry(KhataEntriesCompanion entry) =>
      into(khataEntries).insert(entry);

  Future<void> deleteEntry(String id) =>
      (delete(khataEntries)..where((e) => e.id.equals(id))).go();

  Future<KhataSummary> summaryFor(String customerId) async {
    final rows = await (select(khataEntries)
          ..where((e) => e.customerId.equals(customerId))
          ..orderBy([(e) => OrderingTerm(expression: e.occurredAt)]))
        .get();
    return const KhataService().summarise(rows.map(_toDomain).toList());
  }

  Future<Map<String, Decimal>> allBalances() async {
    final rows = await (select(khataEntries)
          ..orderBy([(e) => OrderingTerm(expression: e.occurredAt)]))
        .get();

    final byCustomer = <String, Decimal>{};
    for (final row in rows) {
      final entry = _toDomain(row);
      byCustomer.update(
        entry.customerId,
        (v) => v + entry.signedAmount,
        ifAbsent: () => entry.signedAmount,
      );
    }
    return byCustomer.map((k, v) => MapEntry(k, Dec.money(v)));
  }

  /// Customers who owe money, largest first — the Khata tab's default view.
  Future<List<({Customer customer, Decimal balance})>> dueCustomers() async {
    final balances = await allBalances();
    final all = await select(customers).get();

    final due = <({Customer customer, Decimal balance})>[
      for (final c in all)
        if ((balances[c.id] ?? Decimal.zero) > Decimal.zero)
          (customer: c, balance: balances[c.id]!),
    ]..sort((a, b) => b.balance.compareTo(a.balance));

    return due;
  }

  KhataEntry _toDomain(DbKhataEntry row) => KhataEntry(
        id: row.id,
        customerId: row.customerId,
        type: KhataEntryType.values.firstWhere(
          (t) => t.name == row.type,
          orElse: () => KhataEntryType.adjustment,
        ),
        amount: row.amount,
        occurredAt: row.occurredAt,
        billId: row.billId,
        note: row.note,
      );
}
