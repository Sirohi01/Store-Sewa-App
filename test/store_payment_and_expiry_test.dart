import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pramod_kirana_sahayak/features/billing/domain/billing_service.dart';
import 'package:pramod_kirana_sahayak/features/billing/domain/upi_payment.dart';
import 'package:pramod_kirana_sahayak/features/inventory/domain/expiry_alerts.dart';

Decimal d(String value) => Decimal.parse(value);

void main() {
  test('split payment balances exactly and requires two positive tenders', () {
    expect(
        PaymentAllocation(cash: d('200'), upi: d('300'), khata: d('300'))
            .isValidSplitFor(d('800')),
        isTrue);
    expect(
        PaymentAllocation(cash: d('800')).isValidSplitFor(d('800')), isFalse);
    expect(
        PaymentAllocation(cash: d('199.999'), upi: d('600.001'))
            .isValidSplitFor(d('800')),
        isFalse);
    expect(
        PaymentAllocation(cash: d('801'), upi: d('-1'))
            .isValidSplitFor(d('800')),
        isFalse);
  });

  test('successive partial refunds exhaust exact cash, UPI and khata', () {
    final original =
        PaymentAllocation(cash: d('0.03'), upi: d('0.05'), khata: d('0.02'));
    var remaining = original;
    while (remaining.total > Decimal.zero) {
      final refund = remaining.refund(d('0.01'));
      expect(refund.total, d('-0.01'));
      remaining += refund;
      expect([remaining.cash, remaining.upi, remaining.khata],
          everyElement(greaterThanOrEqualTo(Decimal.zero)));
    }
    expect(remaining.parts, isEmpty);
  });

  test('UPI URI carries the exact amount and escapes the shop name', () {
    final uri = Uri.parse(upiPaymentUri(
      upiId: ' shop.1@bank ',
      payee: 'Kirana & Sons',
      amount: d('300.2'),
      reference: 'KS123',
    ));
    expect(uri.scheme, 'upi');
    expect(uri.host, 'pay');
    expect(uri.queryParameters, {
      'pa': 'shop.1@bank',
      'pn': 'Kirana & Sons',
      'am': '300.20',
      'cu': 'INR',
      'tr': 'KS123',
    });
    expect(isUpiAddress('shop@bank&am=1'), isFalse);
  });

  test('expiry plans use local calendar dates and group matching reminders',
      () {
    final now = DateTime(2026, 12, 15, 8);
    final reminders = planExpiryReminders([
      DateTime(2027, 1, 14),
      DateTime(2027, 1, 14),
      DateTime(2026, 12, 22),
      DateTime(2026, 12, 12),
    ], now);
    final today =
        reminders.where((reminder) => reminder.at == DateTime(2026, 12, 15, 9));
    expect({for (final reminder in today) reminder.days: reminder.count},
        {30: 2, 7: 1});
    expect(reminders.map((reminder) => reminder.id).toSet(),
        hasLength(reminders.length));
    expect(reminders, hasLength(3));
    expect(
        expiryDaysLeft(DateTime(2026, 12, 15), DateTime(2026, 12, 15, 23)), 0);
    expect(expiryDaysLeft(DateTime(2026, 12, 14), now), -1);
  });
}
