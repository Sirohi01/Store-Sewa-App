import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pramod_kirana_sahayak/core/utils/decimal_x.dart';
import 'package:pramod_kirana_sahayak/features/calculator/domain/units.dart';
import 'package:pramod_kirana_sahayak/features/purchases/domain/purchase_service.dart';

Decimal d(String s) => Decimal.parse(s);

void main() {
  const service = PurchaseService();

  PurchaseLine line(String qty, MeasurementUnit unit, String total) =>
      PurchaseLine(
        productId: 'p1',
        productName: 'Sugar',
        quantity: d(qty),
        unit: unit,
        lineTotal: d(total),
      );

  group('cost derivation', () {
    test('25 kg of rice for Rs 1250 is Rs 50 per kg', () {
      final l = line('25', Units.kilogram, '1250');
      expect(l.costPerUnit(), d('50.00'));
    });

    test('cost per base unit stays unrounded so it multiplies back exactly',
        () {
      final l = line('3', Units.kilogram, '1000');
      // Rs 1000 over 3000 g. Rounding here would not reproduce Rs 1000.
      expect(Dec.money(l.costPerBase * l.baseQuantity), d('1000.00'));
    });

    test('a 50 kg sack converts to a per-kg cost, not a per-sack one', () {
      final registry = UnitRegistry();
      final sack = registry.defineCustom(
        id: 'sack_50kg',
        code: 'sack',
        baseUnitId: Units.kilogram.id,
        containsQuantity: d('50'),
      );

      final l = line('1', sack, '3000');

      // Per sack it is Rs 3000, but the product is priced per kg. Storing
      // Rs 3000 as the purchase price would make every later margin 50x wrong.
      expect(l.costPerUnit(), d('3000.00'));
      expect(Dec.money(l.costPerBase * Units.kilogram.factor), d('60.00'));
    });

    test('a dozen bought as pieces prices per piece', () {
      final l = line('1', Units.dozen, '72');
      expect(Dec.money(l.costPerBase * Units.piece.factor), d('6.00'));
    });

    test('a zero quantity does not divide by zero', () {
      final l = line('0', Units.kilogram, '100');
      expect(l.costPerBase, Decimal.zero);
      expect(l.costPerUnit(), Decimal.zero);
    });
  });

  group('purchase totals', () {
    test('sums lines and reports what stays outstanding', () {
      final totals = service.totals(
        lines: [
          line('25', Units.kilogram, '1250'),
          line('10', Units.kilogram, '600'),
        ],
        amountPaid: d('1000'),
      );

      expect(totals.total, d('1850.00'));
      expect(totals.outstanding, d('850.00'));
      expect(totals.isOnCredit, isTrue);
      expect(totals.itemCount, 2);
    });

    test('paying in full leaves nothing outstanding', () {
      final totals = service.totals(
        lines: [line('25', Units.kilogram, '1250')],
        amountPaid: d('1250'),
      );

      expect(totals.outstanding, Decimal.zero);
      expect(totals.isFullyPaid, isTrue);
      expect(totals.isOnCredit, isFalse);
    });

    test('overpaying is treated as fully paid, not as a negative debt', () {
      final totals = service.totals(
        lines: [line('25', Units.kilogram, '1250')],
        amountPaid: d('1300'),
      );
      expect(totals.isFullyPaid, isTrue);
    });

    test('an empty purchase totals zero', () {
      final totals = service.totals(lines: const [], amountPaid: Decimal.zero);
      expect(totals.total, Decimal.zero);
      expect(totals.itemCount, 0);
    });
  });

  group('suggested selling rate', () {
    test('a 15% margin on Rs 50 cost sells at Rs 58.82, not Rs 57.50', () {
      expect(
        service.suggestedSellingRate(
          costPerUnit: d('50'),
          marginPercent: d('15'),
        ),
        d('58.82'),
      );
    });

    test('a zero margin sells at cost', () {
      expect(
        service.suggestedSellingRate(
          costPerUnit: d('50'),
          marginPercent: Decimal.zero,
        ),
        d('50.00'),
      );
    });

    test('a 100% margin is impossible and is rejected', () {
      expect(
        () => service.suggestedSellingRate(
          costPerUnit: d('50'),
          marginPercent: d('100'),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('supplier balance', () {
    test('folds every invoice against every payment', () {
      expect(
        service.supplierBalance(
          invoiceTotals: [d('3000'), d('1850'), d('600')],
          amountsPaid: [d('3000'), d('1000'), Decimal.zero],
        ),
        d('1450.00'),
      );
    });

    test('a supplier with no history is settled', () {
      expect(
        service.supplierBalance(invoiceTotals: const [], amountsPaid: const []),
        Decimal.zero,
      );
    });

    test('paying ahead shows as a negative balance, not as zero', () {
      expect(
        service.supplierBalance(
          invoiceTotals: [d('500')],
          amountsPaid: [d('800')],
        ),
        d('-300.00'),
      );
    });
  });
}
