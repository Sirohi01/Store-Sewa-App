import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';

enum RoundingMode { exact, nearest1, nearest5, nearest10, nearest25, nearest50 }

extension RoundingModeStep on RoundingMode {
  Decimal? get step => switch (this) {
        RoundingMode.exact => null,
        RoundingMode.nearest1 => Decimal.one,
        RoundingMode.nearest5 => Decimal.fromInt(5),
        RoundingMode.nearest10 => Decimal.fromInt(10),
        RoundingMode.nearest25 => Decimal.fromInt(25),
        RoundingMode.nearest50 => Decimal.fromInt(50),
      };

  String get label => switch (this) {
        RoundingMode.exact => 'Exact',
        RoundingMode.nearest1 => 'Nearest 1',
        RoundingMode.nearest5 => 'Nearest 5',
        RoundingMode.nearest10 => 'Nearest 10',
        RoundingMode.nearest25 => 'Nearest 25',
        RoundingMode.nearest50 => 'Nearest 50',
      };
}

class RoundingService {
  const RoundingService();

  /// Rounds to the nearest multiple of [mode]'s step, half away from zero.
  /// `exact` returns the value untouched at display precision.
  Decimal apply(Decimal value, RoundingMode mode, {int exactScale = 3}) {
    final step = mode.step;
    if (step == null) return Dec.round(value, exactScale);
    final multiples = Dec.div(value, step);
    final rounded = Dec.round(multiples, 0);
    return rounded * step;
  }

  /// Money always lands on 2 decimals unless a coarser mode is chosen.
  Decimal applyToMoney(Decimal amount, RoundingMode mode) =>
      mode == RoundingMode.exact ? Dec.money(amount) : apply(amount, mode);
}
