import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';

enum KhataEntryType {
  /// Shop gave goods on credit — increases what the customer owes.
  creditGiven,

  /// Customer paid — decreases what they owe.
  paymentReceived,

  /// Manual correction, signed.
  adjustment,
}

class KhataEntry {
  const KhataEntry({
    required this.id,
    required this.customerId,
    required this.type,
    required this.amount,
    required this.occurredAt,
    this.billId,
    this.note,
  });

  final String id;
  final String customerId;
  final KhataEntryType type;

  /// Always stored positive except for [KhataEntryType.adjustment], which may
  /// be negative to correct an over-entry.
  final Decimal amount;

  final DateTime occurredAt;
  final String? billId;
  final String? note;

  /// Effect on the outstanding balance.
  Decimal get signedAmount => switch (type) {
        KhataEntryType.creditGiven => amount,
        KhataEntryType.paymentReceived => -amount,
        KhataEntryType.adjustment => amount,
      };
}

class KhataSummary {
  const KhataSummary({
    required this.balance,
    required this.totalCredit,
    required this.totalReceived,
    this.lastEntryAt,
  });

  /// Positive: customer owes the shop. Negative: shop holds an advance.
  final Decimal balance;
  final Decimal totalCredit;
  final Decimal totalReceived;
  final DateTime? lastEntryAt;

  bool get isSettled => balance == Decimal.zero;
  bool get isAdvance => balance < Decimal.zero;
}

/// Balance is *always* recomputed from the ledger. Storing a running total
/// invites drift the moment an entry is edited or a restore is half-applied.
class KhataService {
  const KhataService();

  KhataSummary summarise(List<KhataEntry> entries) {
    var balance = Decimal.zero;
    var credit = Decimal.zero;
    var received = Decimal.zero;
    DateTime? last;

    for (final e in entries) {
      balance += e.signedAmount;
      switch (e.type) {
        case KhataEntryType.creditGiven:
          credit += e.amount;
        case KhataEntryType.paymentReceived:
          received += e.amount;
        case KhataEntryType.adjustment:
          if (e.amount > Decimal.zero) {
            credit += e.amount;
          } else {
            received += e.amount.abs();
          }
      }
      if (last == null || e.occurredAt.isAfter(last)) last = e.occurredAt;
    }

    return KhataSummary(
      balance: Dec.money(balance),
      totalCredit: Dec.money(credit),
      totalReceived: Dec.money(received),
      lastEntryAt: last,
    );
  }

  /// Running balance after each entry, oldest first — what the ledger
  /// timeline renders next to every row.
  List<Decimal> runningBalances(List<KhataEntry> entriesOldestFirst) {
    var balance = Decimal.zero;
    return [
      for (final e in entriesOldestFirst) Dec.money(balance += e.signedAmount),
    ];
  }

  /// Localised reminder text for share_plus. No WhatsApp API, no templates
  /// pulled from a server — just a string the shopkeeper can send anywhere.
  String reminderMessage({
    required String customerName,
    required Decimal balance,
    required String shopName,
    String languageCode = 'hi',
  }) {
    final amount = Dec.moneyString(balance);
    if (languageCode == 'en') {
      return 'Hello $customerName,\n'
          'Your pending balance is ₹$amount.\n'
          'Kindly clear it at your convenience.\n\n'
          '$shopName';
    }
    return 'Namaste $customerName ji,\n'
        'Aapka ₹$amount balance pending hai.\n'
        'Kripya samay par jama karein.\n\n'
        '$shopName';
  }
}
