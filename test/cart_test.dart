import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pramod_kirana_sahayak/core/utils/decimal_x.dart';
import 'package:pramod_kirana_sahayak/features/billing/domain/billing_service.dart';
import 'package:pramod_kirana_sahayak/features/calculator/domain/units.dart';

Decimal d(String s) => Decimal.parse(s);

/// Sugar at Rs 70/kg -> Rs 0.07 per gram.
final sugarPricePerBase = Dec.div(d('70'), Units.kilogram.factor);

BillLine looseByAmount({
  required String baseQuantity,
  required String amount,
}) =>
    BillLine(
      productId: 'sugar',
      name: 'Sugar',
      baseQuantity: d(baseQuantity),
      displayUnit: Units.gram,
      pricePerBase: sugarPricePerBase,
      overriddenTotal: d(amount),
    );

BillLine byQuantity(String baseQuantity) => BillLine(
      productId: 'sugar',
      name: 'Sugar',
      baseQuantity: d(baseQuantity),
      displayUnit: Units.gram,
      pricePerBase: sugarPricePerBase,
    );

void main() {
  const billing = BillingService();

  group('cart line totals', () {
    test('a typed rupee amount bills exactly that amount', () {
      // 286 g at Rs 0.07/g is Rs 20.02, but the customer asked for Rs 20 and
      // that is what the bill must say.
      final line = looseByAmount(baseQuantity: '286', amount: '20');
      expect(line.netTotal, d('20.00'));
    });

    test('a measured quantity is priced from the rate', () {
      expect(byQuantity('350').netTotal, d('24.50'));
      expect(byQuantity('1000').netTotal, d('70.00'));
    });

    test('display quantity converts out of base units', () {
      final line = BillLine(
        productId: 'rice',
        name: 'Rice',
        baseQuantity: d('2500'),
        displayUnit: Units.kilogram,
        pricePerBase: Dec.div(d('60'), Units.kilogram.factor),
      );
      expect(line.displayQuantity, d('2.5'));
      expect(line.netTotal, d('150.00'));
    });

    test('a line discount reduces only that line', () {
      final line = BillLine(
        productId: 'sugar',
        name: 'Sugar',
        baseQuantity: d('1000'),
        displayUnit: Units.gram,
        pricePerBase: sugarPricePerBase,
        lineDiscount: d('5'),
      );
      expect(line.grossTotal, d('70.00'));
      expect(line.netTotal, d('65.00'));
    });

    test('changing the quantity drops a stale typed-in total', () {
      final original = looseByAmount(baseQuantity: '286', amount: '20');
      final edited = original.copyWith(baseQuantity: d('500'));

      // The Rs 20 was tied to 286 g. Once the quantity changes, the price is
      // recomputed rather than carried over.
      expect(edited.overriddenTotal, isNull);
      expect(edited.netTotal, d('35.00'));
    });
  });

  group('bill totals across several lines', () {
    test('mixed loose and measured lines add up', () {
      final totals = billing.totals(
        lines: [
          looseByAmount(baseQuantity: '286', amount: '20'),
          byQuantity('350'),
          byQuantity('1000'),
        ],
      );

      expect(totals.itemCount, 3);
      expect(totals.subtotal, d('114.50')); // 20 + 24.50 + 70
      expect(totals.total, d('114.50'));
    });

    test('a bill discount applies after the lines', () {
      final totals = billing.totals(
        lines: [byQuantity('1000')],
        billDiscount: d('10'),
      );
      expect(totals.discount, d('10.00'));
      expect(totals.total, d('60.00'));
    });

    test('line and bill discounts both count toward the discount total', () {
      final totals = billing.totals(
        lines: [
          BillLine(
            productId: 'sugar',
            name: 'Sugar',
            baseQuantity: d('1000'),
            displayUnit: Units.gram,
            pricePerBase: sugarPricePerBase,
            lineDiscount: d('5'),
          ),
        ],
        billDiscount: d('10'),
      );
      expect(totals.discount, d('15.00'));
      expect(totals.total, d('55.00'));
    });

    test('an empty cart totals zero rather than throwing', () {
      final totals = billing.totals(lines: const []);
      expect(totals.total, Decimal.zero);
      expect(totals.itemCount, 0);
    });
  });

  group('bill numbering', () {
    test('numbers are day-scoped, padded and sortable as text', () {
      final day = DateTime(2026, 9, 3);
      expect(billing.nextBillNumber(day, 1), '20260903-0001');
      expect(billing.nextBillNumber(day, 42), '20260903-0042');

      final earlier = billing.nextBillNumber(DateTime(2026, 9, 2), 999);
      final later = billing.nextBillNumber(day, 1);
      expect(earlier.compareTo(later), lessThan(0));
    });
  });

  group('stock consequences of a sale', () {
    test('the exact base quantity is what leaves stock', () {
      // A Rs 20 sale rounded to 286 g deducts 286 g, matching what was
      // physically handed over rather than the unrounded 285.714286 g.
      final line = looseByAmount(baseQuantity: '286', amount: '20');
      final openingStock = d('25000');
      expect(openingStock - line.baseQuantity, d('24714'));
    });

    test('an untouched fractional quantity keeps full precision', () {
      final line = byQuantity('285.714286');
      expect(d('25000') - line.baseQuantity, d('24714.285714'));
    });
  });
}
