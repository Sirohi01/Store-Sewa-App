import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

import '../../../database/app_database.dart';
import '../../../database/daos/khata_dao.dart';
import '../domain/khata_service.dart';

/// A customer paired with their folded balance. The balance is never stored,
/// only computed, so this pairing is created fresh on every read.
class CustomerWithBalance {
  const CustomerWithBalance({required this.customer, required this.balance});

  final Customer customer;
  final Decimal balance;

  bool get owes => balance > Decimal.zero;
  bool get hasAdvance => balance < Decimal.zero;
}

abstract interface class KhataRepository {
  Stream<List<Customer>> watchCustomers();
  Future<List<Customer>> search(String query);
  Future<List<CustomerWithBalance>> customersWithBalances();
  Future<CustomerWithBalance?> byId(String id);
  Stream<List<KhataEntry>> watchLedger(String customerId);
  Future<KhataSummary> summaryFor(String customerId);
  Future<String> saveCustomer({
    String? id,
    required String name,
    String? phone,
    String? address,
    String? notes,
  });
  Future<void> giveCredit({
    required String customerId,
    required Decimal amount,
    String? note,
  });
  Future<void> receivePayment({
    required String customerId,
    required Decimal amount,
    String? note,
  });
  Future<void> deleteEntry(String entryId);
}

class LocalKhataRepository implements KhataRepository {
  LocalKhataRepository(this._db, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  KhataDao get _dao => _db.khataDao;

  @override
  Stream<List<Customer>> watchCustomers() => _dao.watchCustomers();

  @override
  Future<List<Customer>> search(String query) => _dao.search(query);

  /// Everyone, sorted by who owes the most. Customers with a zero balance stay
  /// in the list — a settled customer is still someone the shop bills.
  @override
  Future<List<CustomerWithBalance>> customersWithBalances() async {
    final balances = await _dao.allBalances();
    final customers = await _dao.watchCustomers().first;

    final list = [
      for (final c in customers)
        CustomerWithBalance(
          customer: c,
          balance: balances[c.id] ?? Decimal.zero,
        ),
    ]..sort((a, b) => b.balance.compareTo(a.balance));

    return list;
  }

  @override
  Future<CustomerWithBalance?> byId(String id) async {
    final all = await customersWithBalances();
    for (final c in all) {
      if (c.customer.id == id) return c;
    }
    return null;
  }

  @override
  Stream<List<KhataEntry>> watchLedger(String customerId) =>
      _dao.watchLedger(customerId);

  @override
  Future<KhataSummary> summaryFor(String customerId) =>
      _dao.summaryFor(customerId);

  @override
  Future<String> saveCustomer({
    String? id,
    required String name,
    String? phone,
    String? address,
    String? notes,
  }) async {
    final now = _now();
    final customerId = id ?? 'cust_${now.microsecondsSinceEpoch}';

    await _dao.upsertCustomer(
      CustomersCompanion.insert(
        id: customerId,
        name: name.trim(),
        phone: Value(phone?.trim()),
        address: Value(address?.trim()),
        notes: Value(notes?.trim()),
        // Name and phone together, so a search matches either.
        searchIndex: '$name ${phone ?? ''}'.toLowerCase(),
        createdAt: now,
      ),
    );
    return customerId;
  }

  @override
  Future<void> giveCredit({
    required String customerId,
    required Decimal amount,
    String? note,
  }) =>
      _addEntry(customerId, KhataEntryType.creditGiven, amount, note);

  @override
  Future<void> receivePayment({
    required String customerId,
    required Decimal amount,
    String? note,
  }) =>
      _addEntry(customerId, KhataEntryType.paymentReceived, amount, note);

  Future<void> _addEntry(
    String customerId,
    KhataEntryType type,
    Decimal amount,
    String? note,
  ) async {
    if (amount <= Decimal.zero) {
      throw ArgumentError('Amount must be greater than zero.');
    }
    final now = _now();
    await _dao.addEntry(
      KhataEntriesCompanion.insert(
        id: 'khata_${now.microsecondsSinceEpoch}',
        customerId: customerId,
        type: type.name,
        amount: amount,
        note: Value(note),
        occurredAt: now,
        createdAt: now,
      ),
    );
  }

  @override
  Future<void> deleteEntry(String entryId) => _dao.deleteEntry(entryId);
}
