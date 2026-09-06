import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pramod_kirana_sahayak/core/utils/decimal_x.dart';
import 'package:pramod_kirana_sahayak/features/billing/domain/billing_service.dart';
import 'package:pramod_kirana_sahayak/features/calculator/domain/business_calculators.dart';
import 'package:pramod_kirana_sahayak/features/calculator/domain/calculator_engine.dart';
import 'package:pramod_kirana_sahayak/features/calculator/domain/rounding_service.dart';
import 'package:pramod_kirana_sahayak/features/calculator/domain/unit_conversion_service.dart';
import 'package:pramod_kirana_sahayak/features/calculator/domain/units.dart';
import 'package:pramod_kirana_sahayak/features/inventory/domain/inventory_service.dart';
import 'package:pramod_kirana_sahayak/features/khata/domain/khata_service.dart';

Decimal d(String s) => Decimal.parse(s);

void main() {
  final registry = UnitRegistry();
  final conversions = UnitConversionService(registry);
  const calc = BusinessCalculators();

  group('unit conversion', () {
    test('weight conversions are exact in both directions', () {
      expect(
        conversions.convert(d('1'), Units.kilogram, Units.gram),
        d('1000'),
      );
      expect(
        conversions.convert(d('250'), Units.gram, Units.kilogram),
        d('0.25'),
      );
      expect(
        conversions.convert(d('1'), Units.quintal, Units.kilogram),
        d('100'),
      );
      expect(conversions.convert(d('1'), Units.tonne, Units.quintal), d('10'));
      expect(
        conversions.convert(d('500'), Units.milligram, Units.gram),
        d('0.5'),
      );
    });

    test('volume and length conversions', () {
      expect(
        conversions.convert(d('1'), Units.litre, Units.millilitre),
        d('1000'),
      );
      expect(conversions.convert(d('1'), Units.foot, Units.inch), d('12'));
      expect(
        conversions.convert(d('1'), Units.metre, Units.centimetre),
        d('100'),
      );
      expect(conversions.convert(d('1'), Units.yard, Units.foot), d('3'));
    });

    test('count conversions', () {
      expect(conversions.convert(d('1'), Units.dozen, Units.piece), d('12'));
      expect(conversions.convert(d('24'), Units.piece, Units.dozen), d('2'));
    });

    test('kg cannot become litres without an explicit product bridge', () {
      expect(
        () => conversions.convert(d('1'), Units.kilogram, Units.litre),
        throwsA(isA<IncompatibleUnitException>()),
      );
    });

    test('a product bridge allows kg ↔ L for that product only', () {
      final milk = UnitConversionService(
        registry,
        bridges: const [
          // 1 litre of milk weighs 1.03 kg.
          ProductConversion(fromUnitId: 'l', toUnitId: 'kg', factor: '1.03'),
        ],
      );

      expect(milk.convert(d('1'), Units.litre, Units.kilogram), d('1.03'));
      // The default service still refuses.
      expect(
        () => conversions.convert(d('1'), Units.litre, Units.kilogram),
        throwsA(isA<IncompatibleUnitException>()),
      );
    });
  });

  group('rounding', () {
    const r = RoundingService();

    test('half rounds away from zero, not to even', () {
      expect(r.apply(d('2.5'), RoundingMode.nearest1), d('3'));
      expect(r.apply(d('3.5'), RoundingMode.nearest1), d('4'));
    });

    test('steps land on their multiples', () {
      expect(r.apply(d('214.28'), RoundingMode.nearest5), d('215'));
      expect(r.apply(d('212'), RoundingMode.nearest5), d('210'));
      expect(r.apply(d('214.28'), RoundingMode.nearest10), d('210'));
      expect(r.apply(d('238'), RoundingMode.nearest25), d('250'));
      expect(r.apply(d('274'), RoundingMode.nearest50), d('250'));
    });

    test('exact mode preserves the value at display precision', () {
      expect(r.apply(d('214.285714'), RoundingMode.exact), d('214.286'));
    });
  });

  group('discount', () {
    test('₹850 MRP sold at ₹800 is ₹50 off, 5.88%', () {
      final r = calc.discountFromPrices(mrp: d('850'), sellingPrice: d('800'));
      expect(r.discountAmount, d('50.00'));
      expect(r.discountPercent, d('5.88'));
    });

    test('a percentage discount produces the final price', () {
      final r = calc.discountFromPercent(mrp: d('850'), percent: d('10'));
      expect(r.sellingPrice, d('765.00'));
      expect(r.discountAmount, d('85.00'));
    });

    test('selling above MRP is rejected', () {
      expect(
        () => calc.discountFromPrices(mrp: d('100'), sellingPrice: d('120')),
        throwsA(isA<CalculationException>()),
      );
    });
  });

  group('profit — markup and margin are not the same number', () {
    test('₹50 cost sold at ₹65 is 30% markup but 23.08% margin', () {
      final r = calc.profit(purchasePrice: d('50'), sellingPrice: d('65'));
      expect(r.profit, d('15.00'));
      expect(r.markupPercent, d('30.00'));
      expect(r.marginPercent, d('23.08'));
    });

    test('quantity multiplies both sides', () {
      final r = calc.profit(
        purchasePrice: d('50'),
        sellingPrice: d('65'),
        quantity: d('25'),
      );
      expect(r.totalCost, d('1250.00'));
      expect(r.totalRevenue, d('1625.00'));
      expect(r.profit, d('375.00'));
      // Percentages are unchanged by volume.
      expect(r.markupPercent, d('30.00'));
    });
  });

  group('purchase rate', () {
    test('25 kg of rice for ₹1250 is ₹50/kg', () {
      final rate = calc.purchaseRate(
        totalCost: d('1250'),
        quantity: d('25'),
        unit: Units.kilogram,
      );
      expect(rate.price, d('50.00'));
      expect(rate.unit, Units.kilogram);
    });

    test('a 15% margin on ₹50 cost means selling at ₹58.82, not ₹57.50', () {
      expect(
        calc.sellingRateForMargin(costPerUnit: d('50'), marginPercent: d('15')),
        d('58.82'),
      );
      expect(
        calc.sellingRateForMarkup(costPerUnit: d('50'), markupPercent: d('15')),
        d('57.50'),
      );
    });
  });

  group('price comparison', () {
    test('₹120/kg beats ₹32 per 250 g', () {
      final r = calc.compare(
        a: Rate(price: d('120'), unit: Units.kilogram),
        b: Rate(
          price: d('32'),
          unit: registry.defineCustom(
            id: 'pack_250g',
            code: '250g pack',
            baseUnitId: Units.gram.id,
            containsQuantity: d('250'),
          ),
        ),
      );

      expect(r.cheaper, 'A');
      expect(r.savingPercent, d('6.25')); // ₹120 vs ₹128 per kg
    });
  });

  group('cash change', () {
    test('₹376 bill paid with ₹500 returns ₹124', () {
      final r = calc.change(billAmount: d('376'), received: d('500'));
      expect(r.balance, d('124.00'));
      expect(r.isShort, isFalse);
    });

    test('short payment is reported as an amount still required', () {
      final r = calc.change(billAmount: d('400'), received: d('376'));
      expect(r.isShort, isTrue);
      expect(r.magnitude, d('24.00'));
    });

    test('denomination counter totals the drawer', () {
      final total = calc.denominationTotal(
        {500: 10, 200: 5, 100: 20, 50: 4, 20: 5, 10: 5},
      );
      expect(total, d('8350'));
    });
  });

  group('khata ledger', () {
    const service = KhataService();
    final now = DateTime(2026, 9, 3);

    KhataEntry entry(KhataEntryType t, String amount, int dayOffset) =>
        KhataEntry(
          id: '$t-$dayOffset',
          customerId: 'c1',
          type: t,
          amount: d(amount),
          occurredAt: now.add(Duration(days: dayOffset)),
        );

    test('₹840 opening, ₹320 purchase, ₹500 payment leaves ₹660', () {
      final summary = service.summarise([
        entry(KhataEntryType.creditGiven, '840', 0),
        entry(KhataEntryType.creditGiven, '320', 1),
        entry(KhataEntryType.paymentReceived, '500', 2),
      ]);

      expect(summary.balance, d('660.00'));
      expect(summary.totalCredit, d('1160.00'));
      expect(summary.totalReceived, d('500.00'));
    });

    test('overpayment shows as an advance held by the shop', () {
      final summary = service.summarise([
        entry(KhataEntryType.creditGiven, '100', 0),
        entry(KhataEntryType.paymentReceived, '150', 1),
      ]);

      expect(summary.balance, d('-50.00'));
      expect(summary.isAdvance, isTrue);
    });

    test('an empty ledger is settled at zero', () {
      expect(service.summarise([]).balance, Decimal.zero);
      expect(service.summarise([]).isSettled, isTrue);
    });

    test('running balances track the timeline row by row', () {
      final balances = service.runningBalances([
        entry(KhataEntryType.creditGiven, '840', 0),
        entry(KhataEntryType.creditGiven, '320', 1),
        entry(KhataEntryType.paymentReceived, '500', 2),
      ]);

      expect(balances, [d('840.00'), d('1160.00'), d('660.00')]);
    });
  });

  group('billing totals', () {
    const billing = BillingService();

    BillLine loose(String baseQty, String pricePerBase, {String? total}) =>
        BillLine(
          productId: 'p1',
          name: 'Sugar',
          baseQuantity: d(baseQty),
          displayUnit: Units.gram,
          pricePerBase: d(pricePerBase),
          overriddenTotal: total == null ? null : d(total),
        );

    test('a loose ₹20 line bills exactly ₹20 despite a repeating quantity', () {
      final lines = [loose('285.714286', '0.07', total: '20')];
      final t = billing.totals(lines: lines);
      expect(t.total, d('20.00'));
    });

    test('GST off leaves the total untouched', () {
      final t = billing.totals(lines: [loose('1000', '0.07')]);
      expect(t.gst, Decimal.zero);
      expect(t.total, d('70.00'));
    });

    test('exclusive GST adds tax on top', () {
      final t = billing.totals(
        lines: [loose('1000', '0.07')],
        gstMode: GstMode.exclusive,
        gstPercent: d('5'),
      );
      expect(t.gst, d('3.50'));
      expect(t.total, d('73.50'));
    });

    test('inclusive GST keeps the total and extracts the tax component', () {
      final t = billing.totals(
        lines: [loose('1000', '0.07')],
        gstMode: GstMode.inclusive,
        gstPercent: d('5'),
      );
      expect(t.total, d('70.00'));
      expect(t.taxableValue, d('66.67'));
      expect(t.gst, d('3.33'));
    });

    test('bill discount reduces the total', () {
      final t = billing.totals(
        lines: [loose('1000', '0.07')],
        billDiscount: d('10'),
      );
      expect(t.discount, d('10.00'));
      expect(t.total, d('60.00'));
    });

    test('bill numbers are day-scoped and sortable', () {
      expect(billing.nextBillNumber(DateTime(2026, 9, 3), 7), '20260903-0007');
    });
  });

  group('inventory', () {
    const inventory = InventoryService();
    final now = DateTime(2026, 9, 3);

    test('25 kg minus a ₹20 sale of ₹70/kg sugar leaves 24.714286 kg', () {
      final movements = [
        StockMovement(
          productId: 'sugar',
          type: StockMovementType.openingStock,
          baseQuantity: d('25000'),
          occurredAt: now,
        ),
        StockMovement(
          productId: 'sugar',
          type: StockMovementType.sale,
          baseQuantity: d('285.714286'),
          occurredAt: now,
        ),
      ];

      final grams = inventory.currentStock(movements);
      expect(grams, d('24714.285714'));
      expect(Dec.round(Dec.div(grams, Dec.thousand), 6), d('24.714286'));
    });

    test('damage and wastage reduce stock without counting as sales', () {
      expect(StockMovementType.damage.isLoss, isTrue);
      expect(StockMovementType.wastage.isLoss, isTrue);
      expect(StockMovementType.sale.isLoss, isFalse);
    });

    test('a sale return puts stock back', () {
      final stock = inventory.currentStock([
        StockMovement(
          productId: 'p',
          type: StockMovementType.openingStock,
          baseQuantity: d('100'),
          occurredAt: now,
        ),
        StockMovement(
          productId: 'p',
          type: StockMovementType.sale,
          baseQuantity: d('30'),
          occurredAt: now,
        ),
        StockMovement(
          productId: 'p',
          type: StockMovementType.saleReturn,
          baseQuantity: d('10'),
          occurredAt: now,
        ),
      ]);
      expect(stock, d('80'));
    });

    test('a physical count produces a signed adjustment', () {
      final result = inventory.reconcile(
        systemQuantity: d('24700'),
        countedQuantity: d('24200'),
      );
      expect(result.difference, d('-500'));

      final adj = inventory.adjustmentFor(result, productId: 'sugar', at: now);
      expect(adj.signedQuantity, d('-500'));
    });

    test('low stock triggers at or below the minimum', () {
      expect(
        inventory.isLowStock(
          currentBaseQuantity: d('500'),
          minimumBaseQuantity: d('1000'),
        ),
        isTrue,
      );
      expect(
        inventory.isLowStock(
          currentBaseQuantity: d('1500'),
          minimumBaseQuantity: d('1000'),
        ),
        isFalse,
      );
      // Tracking off — never flagged.
      expect(
        inventory.isLowStock(
          currentBaseQuantity: d('0'),
          minimumBaseQuantity: null,
        ),
        isFalse,
      );
    });
  });

  phase8Tests();

  group('cash closing', () {
    test('₹9,200 expected against ₹9,150 counted is ₹50 short', () {
      final closing = CashClosing(
        openingCash: d('2000'),
        cashSales: d('7850'),
        cashExpenses: d('650'),
        cashRefunds: Decimal.zero,
        actualCash: d('9150'),
      );

      expect(closing.expectedCash, d('9200.00'));
      expect(closing.difference, d('-50.00'));
      expect(closing.isShort, isTrue);
    });

    test('extra cash is reported as a positive difference', () {
      final closing = CashClosing(
        openingCash: d('2000'),
        cashSales: d('7850'),
        cashExpenses: d('650'),
        cashRefunds: Decimal.zero,
        actualCash: d('9250'),
      );

      expect(closing.difference, d('50.00'));
      expect(closing.isShort, isFalse);
    });
  });
}

// --- Phase 8 additions: ledger behaviour under editing and mixed entries ---

void phase8Tests() {
  const service = KhataService();
  final now = DateTime(2026, 9, 3);

  KhataEntry e(KhataEntryType t, String amount, int day) => KhataEntry(
        id: '$t-$day',
        customerId: 'c1',
        type: t,
        amount: d(amount),
        occurredAt: now.add(Duration(days: day)),
      );

  group('khata ledger under change', () {
    test('deleting an entry changes the balance by exactly that amount', () {
      final all = [
        e(KhataEntryType.creditGiven, '840', 0),
        e(KhataEntryType.creditGiven, '320', 1),
        e(KhataEntryType.paymentReceived, '500', 2),
      ];

      final before = service.summarise(all).balance;
      final after = service.summarise([all[0], all[2]]).balance;

      expect(before, d('660.00'));
      expect(after, d('340.00'));
      expect(before - after, d('320.00'));
    });

    test('a negative adjustment counts as money received', () {
      final summary = service.summarise([
        e(KhataEntryType.creditGiven, '500', 0),
        e(KhataEntryType.adjustment, '-100', 1),
      ]);

      expect(summary.balance, d('400.00'));
      expect(summary.totalReceived, d('100.00'));
    });

    test('paying the full balance settles the account exactly', () {
      final entries = [
        e(KhataEntryType.creditGiven, '840', 0),
        e(KhataEntryType.creditGiven, '320.50', 1),
      ];
      final due = service.summarise(entries).balance;

      final settled = service.summarise([
        ...entries,
        e(KhataEntryType.paymentReceived, due.toString(), 2),
      ]);

      expect(settled.balance, Decimal.zero);
      expect(settled.isSettled, isTrue);
    });

    test('the last entry timestamp tracks the newest, not the last added', () {
      final summary = service.summarise([
        e(KhataEntryType.creditGiven, '100', 5),
        e(KhataEntryType.paymentReceived, '50', 1),
      ]);

      expect(summary.lastEntryAt, now.add(const Duration(days: 5)));
    });
  });

  group('reminder message', () {
    test('carries the name, amount and shop', () {
      final message = service.reminderMessage(
        customerName: 'Rajesh',
        balance: d('660'),
        shopName: 'Pramod Kirana Store',
      );

      expect(message, contains('Rajesh'));
      expect(message, contains('660.00'));
      expect(message, contains('Pramod Kirana Store'));
    });

    test('switches language', () {
      final english = service.reminderMessage(
        customerName: 'Rajesh',
        balance: d('660'),
        shopName: 'Shop',
        languageCode: 'en',
      );
      expect(english, contains('Hello'));
    });
  });
}
