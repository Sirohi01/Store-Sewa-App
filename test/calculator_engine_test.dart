import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pramod_kirana_sahayak/core/utils/decimal_x.dart';
import 'package:pramod_kirana_sahayak/features/calculator/domain/calculator_engine.dart';
import 'package:pramod_kirana_sahayak/features/calculator/domain/rounding_service.dart';
import 'package:pramod_kirana_sahayak/features/calculator/domain/unit_conversion_service.dart';
import 'package:pramod_kirana_sahayak/features/calculator/domain/units.dart';

void main() {
  late UnitRegistry registry;
  late UnitConversionService conversions;
  late CalculatorEngine engine;

  setUp(() {
    registry = UnitRegistry();
    conversions = UnitConversionService(registry);
    engine = CalculatorEngine(conversions: conversions);
  });

  Decimal d(String s) => Decimal.parse(s);

  group('₹ → quantity', () {
    test('₹15 of sugar at ₹70/kg gives 214.285714 g exact', () {
      final r = engine.quantityForAmount(
        amount: d('15'),
        rate: Rate(price: d('70'), unit: Units.kilogram),
      );

      expect(r.displayUnit, Units.gram);
      expect(Dec.round(r.exactQuantity, 6), d('214.285714'));
      expect(r.roundedQuantity, d('214'));
      expect(r.headline, '214 g');
    });

    test('rounded quantity reports its true value and the difference', () {
      final r = engine.quantityForAmount(
        amount: d('15'),
        rate: Rate(price: d('70'), unit: Units.kilogram),
        roundingMode: RoundingMode.nearest5,
      );

      expect(r.roundedQuantity, d('215'));
      // 215 g at ₹70/kg is ₹15.05 — five paise of goodwill.
      expect(r.priceOfRounded, d('15.05'));
      expect(r.difference, d('0.05'));
    });

    test('₹20 of sugar at ₹70/kg gives 285.714286 g, displayed as 286 g', () {
      final r = engine.quantityForAmount(
        amount: d('20'),
        rate: Rate(price: d('70'), unit: Units.kilogram),
      );

      expect(Dec.round(r.exactQuantity, 6), d('285.714286'));
      expect(r.roundedQuantity, d('286'));
    });

    test('₹40 of oil at ₹160/L gives exactly 250 ml', () {
      final r = engine.quantityForAmount(
        amount: d('40'),
        rate: Rate(price: d('160'), unit: Units.litre),
      );

      expect(r.displayUnit, Units.millilitre);
      expect(r.roundedQuantity, d('250'));
      expect(r.isExact, isTrue);
    });

    test('switches to kg once the quantity is large enough to read better', () {
      final r = engine.quantityForAmount(
        amount: d('700'),
        rate: Rate(price: d('70'), unit: Units.kilogram),
      );

      expect(r.displayUnit, Units.kilogram);
      expect(r.exactQuantity, d('10'));
    });

    test('rejects a zero rate instead of returning infinity', () {
      expect(
        () => engine.quantityForAmount(
          amount: d('15'),
          rate: Rate(price: Decimal.zero, unit: Units.kilogram),
        ),
        throwsA(isA<CalculationException>()),
      );
    });

    test('refuses to show a weight rate as a volume quantity', () {
      expect(
        () => engine.quantityForAmount(
          amount: d('15'),
          rate: Rate(price: d('70'), unit: Units.kilogram),
          displayUnit: Units.litre,
        ),
        throwsA(isA<IncompatibleUnitException>()),
      );
    });
  });

  group('quantity → ₹', () {
    test('350 g at ₹70/kg is ₹24.50', () {
      final r = engine.priceForQuantity(
        quantity: d('350'),
        quantityUnit: Units.gram,
        rate: Rate(price: d('70'), unit: Units.kilogram),
      );

      expect(r.exactPrice, d('24.50'));
      expect(r.headline, '₹24.50');
    });

    test('rounding to nearest 1 shows the collection amount and gap', () {
      final r = engine.priceForQuantity(
        quantity: d('350'),
        quantityUnit: Units.gram,
        rate: Rate(price: d('70'), unit: Units.kilogram),
        roundingMode: RoundingMode.nearest1,
      );

      expect(r.roundedPrice, d('25'));
      expect(r.difference, d('0.50'));
    });

    test('6 pieces at ₹72/dozen is ₹36', () {
      final r = engine.priceForQuantity(
        quantity: d('6'),
        quantityUnit: Units.piece,
        rate: Rate(price: d('72'), unit: Units.dozen),
      );

      expect(r.exactPrice, d('36.00'));
    });

    test('half a dozen and 6 pieces cost the same', () {
      final rate = Rate(price: d('72'), unit: Units.dozen);
      final a = engine.priceForQuantity(
        quantity: d('1'),
        quantityUnit: Units.halfDozen,
        rate: rate,
      );
      final b = engine.priceForQuantity(
        quantity: d('6'),
        quantityUnit: Units.piece,
        rate: rate,
      );

      expect(a.exactPrice, b.exactPrice);
    });

    test('2.5 kg at ₹40/kg is ₹100', () {
      final r = engine.priceForQuantity(
        quantity: d('2.5'),
        quantityUnit: Units.kilogram,
        rate: Rate(price: d('40'), unit: Units.kilogram),
      );

      expect(r.exactPrice, d('100.00'));
    });
  });

  group('custom units', () {
    test('1 carton = 24 packets at ₹10/packet is ₹240', () {
      final carton = registry.defineCustom(
        id: 'custom_carton_24',
        code: 'carton',
        baseUnitId: Units.packet.id,
        containsQuantity: d('24'),
      );

      final r = engine.priceForQuantity(
        quantity: Decimal.one,
        quantityUnit: carton,
        rate: Rate(price: d('10'), unit: Units.packet),
      );

      expect(r.exactPrice, d('240.00'));
    });

    test('1 bag = 50 kg resolves through to grams', () {
      final bag = registry.defineCustom(
        id: 'custom_bag_50kg',
        code: 'bag',
        baseUnitId: Units.kilogram.id,
        containsQuantity: d('50'),
      );

      expect(bag.factor, d('50000'));
      expect(conversions.convert(Decimal.one, bag, Units.kilogram), d('50'));
    });

    test('1 tray = 30 eggs priced per piece', () {
      final tray = registry.defineCustom(
        id: 'custom_tray_30',
        code: 'tray',
        baseUnitId: Units.piece.id,
        containsQuantity: d('30'),
      );

      final r = engine.priceForQuantity(
        quantity: Decimal.one,
        quantityUnit: tray,
        rate: Rate(price: d('6'), unit: Units.piece),
      );

      expect(r.exactPrice, d('180.00'));
    });

    test('a zero or negative conversion is rejected at definition time', () {
      expect(
        () => registry.defineCustom(
          id: 'bad',
          code: 'bad',
          baseUnitId: Units.piece.id,
          containsQuantity: Decimal.zero,
        ),
        throwsA(isA<InvalidUnitDefinitionException>()),
      );
    });
  });

  group('tare / weighing machine', () {
    test('gross 1.035 kg minus 180 g container is 855 g worth ₹59.85', () {
      final r = engine.netWeight(
        gross: d('1.035'),
        grossUnit: Units.kilogram,
        tare: d('180'),
        tareUnit: Units.gram,
        rate: Rate(price: d('70'), unit: Units.kilogram),
      );

      expect(r.netBaseQuantity, d('855'));
      expect(r.displayUnit, Units.gram);
      expect(r.price, d('59.85'));
    });

    test(
        'a container heavier than the gross weight is an error, not a negative',
        () {
      expect(
        () => engine.netWeight(
          gross: d('100'),
          grossUnit: Units.gram,
          tare: d('180'),
          tareUnit: Units.gram,
        ),
        throwsA(isA<CalculationException>()),
      );
    });
  });

  group('round trip', () {
    test('amount → quantity → amount returns the original figure', () {
      final rate = Rate(price: d('137'), unit: Units.kilogram);
      final q = engine.quantityForAmount(
        amount: d('23'),
        rate: rate,
        roundingMode: RoundingMode.exact,
      );
      final p = engine.priceForQuantity(
        quantity: q.exactBaseQuantity,
        quantityUnit: Units.gram,
        rate: rate,
      );

      expect(p.exactPrice, d('23.00'));
    });
  });
}
