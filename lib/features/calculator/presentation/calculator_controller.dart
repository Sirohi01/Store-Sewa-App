import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/decimal_x.dart';
import '../domain/calculator_engine.dart';
import '../domain/rounding_service.dart';
import '../domain/unit_conversion_service.dart';
import '../domain/units.dart';

enum CalculatorMode { amountToQuantity, quantityToAmount }

class CalculatorDetail {
  const CalculatorDetail({
    required this.exactText,
    required this.roundedText,
    required this.differenceText,
    required this.isExact,
  });

  final String exactText;
  final String roundedText;
  final String differenceText;
  final bool isExact;
}

class CalculatorState {
  const CalculatorState({
    this.mode = CalculatorMode.amountToQuantity,
    this.input = '',
    this.headline = '—',
    this.detail,
    this.error,
    this.baseQuantity,
    this.leftHanded = false,
    this.hapticsEnabled = true,
  });

  final CalculatorMode mode;
  final String input;
  final String headline;
  final CalculatorDetail? detail;
  final String? error;

  /// Full-precision result carried forward to the cart, so adding to a bill
  /// never re-parses the rounded display string.
  final Decimal? baseQuantity;

  final bool leftHanded;
  final bool hapticsEnabled;

  bool get hasResult => baseQuantity != null && error == null;

  CalculatorState copyWith({
    CalculatorMode? mode,
    String? input,
    String? headline,
    CalculatorDetail? detail,
    String? error,
    Decimal? baseQuantity,
    bool clearDetail = false,
    bool clearError = true,
  }) =>
      CalculatorState(
        mode: mode ?? this.mode,
        input: input ?? this.input,
        headline: headline ?? this.headline,
        detail: clearDetail ? null : (detail ?? this.detail),
        error: clearError ? error : this.error,
        baseQuantity: baseQuantity,
        leftHanded: leftHanded,
        hapticsEnabled: hapticsEnabled,
      );
}

final unitRegistryProvider = Provider<UnitRegistry>((ref) => UnitRegistry());

final unitConversionProvider = Provider<UnitConversionService>(
  (ref) => UnitConversionService(ref.watch(unitRegistryProvider)),
);

final calculatorEngineProvider = Provider<CalculatorEngine>(
  (ref) => CalculatorEngine(conversions: ref.watch(unitConversionProvider)),
);

/// Rounding preference lives in SharedPreferences; overridden here at startup.
final roundingModeProvider =
    StateProvider<RoundingMode>((ref) => RoundingMode.nearest1);

/// The rate currently being calculated against, set when a product is picked.
final activeRateProvider = StateProvider<Rate?>((ref) => null);

final calculatorControllerProvider =
    NotifierProvider<CalculatorController, CalculatorState>(
  CalculatorController.new,
);

class CalculatorController extends Notifier<CalculatorState> {
  @override
  CalculatorState build() => const CalculatorState();

  void setMode(CalculatorMode mode) {
    state = CalculatorState(
      mode: mode,
      leftHanded: state.leftHanded,
      hapticsEnabled: state.hapticsEnabled,
    );
  }

  void appendDigit(String digit) => setInput(state.input + digit);

  void appendDecimal() {
    if (state.input.contains('.')) return;
    setInput(state.input.isEmpty ? '0.' : '${state.input}.');
  }

  void backspace() {
    if (state.input.isEmpty) return;
    setInput(state.input.substring(0, state.input.length - 1));
  }

  void clear() => setInput('');

  void setInput(String raw) {
    // Guard against runaway entry from a stuck key or a long paste.
    if (raw.length > 12) return;
    state = state.copyWith(input: raw);
    _recalculate();
  }

  void _recalculate() {
    final rate = ref.read(activeRateProvider);
    final input = state.input;

    if (rate == null) {
      state = state.copyWith(
        headline: '—',
        clearDetail: true,
        error: 'Select a product first.',
      );
      return;
    }

    if (input.isEmpty || input == '.') {
      state = state.copyWith(headline: '—', clearDetail: true, error: null);
      return;
    }

    final value = Dec.tryParse(input);
    if (value == null) {
      state = state.copyWith(
        headline: '—',
        clearDetail: true,
        error: 'Invalid number.',
      );
      return;
    }

    final engine = ref.read(calculatorEngineProvider);
    final mode = ref.read(roundingModeProvider);

    try {
      if (state.mode == CalculatorMode.amountToQuantity) {
        final r = engine.quantityForAmount(
          amount: value,
          rate: rate,
          roundingMode: mode,
        );
        state = state.copyWith(
          headline: r.headline,
          baseQuantity: r.exactBaseQuantity,
          error: null,
          detail: CalculatorDetail(
            exactText:
                '${Dec.trim(r.exactQuantity, maxScale: 3)} ${r.displayUnit.code}',
            roundedText: '${Dec.trim(r.roundedQuantity)} ${r.displayUnit.code} '
                '= ₹${Dec.moneyString(r.priceOfRounded)}',
            differenceText: '₹${Dec.moneyString(r.difference)}',
            isExact: r.isExact,
          ),
        );
      } else {
        final r = engine.priceForQuantity(
          quantity: value,
          quantityUnit: Units.baseOf(rate.dimension),
          rate: rate,
          roundingMode: mode,
        );
        state = state.copyWith(
          headline: r.headline,
          baseQuantity: value,
          error: null,
          detail: CalculatorDetail(
            exactText: '₹${Dec.moneyString(r.exactPrice)}',
            roundedText: '₹${Dec.moneyString(r.roundedPrice)}',
            differenceText: '₹${Dec.moneyString(r.difference)}',
            isExact: r.isExact,
          ),
        );
      }
    } on CalculationException catch (e) {
      state = state.copyWith(
        headline: '—',
        clearDetail: true,
        error: e.message,
      );
    } on IncompatibleUnitException catch (e) {
      state = state.copyWith(
        headline: '—',
        clearDetail: true,
        error: e.toString(),
      );
    }
  }

  /// Full-precision result for whoever consumes it next (cart, history,
  /// text-to-speech). Returns null while the input is empty or invalid.
  ///
  /// This is the hand-off point for Phase 5 billing: the cart takes the base
  /// quantity, never the rounded display string.
  Decimal? resultBaseQuantity() => state.hasResult ? state.baseQuantity : null;
}
