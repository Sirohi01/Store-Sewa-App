import 'package:decimal/decimal.dart';

/// Central decimal arithmetic helpers.
///
/// Money and measurement must never touch `double`. Every division in the app
/// funnels through [div] so that the internal precision is decided in exactly
/// one place instead of being guessed per call site.
class Dec {
  const Dec._();

  /// Internal working precision. Deliberately generous: display rounding
  /// happens at the very end of a calculation, never in the middle.
  static const int internalScale = 12;

  /// Rupee amounts are stored and displayed with 2 decimal places.
  static const int moneyScale = 2;

  static final Decimal zero = Decimal.zero;
  static final Decimal one = Decimal.one;
  static final Decimal hundred = Decimal.fromInt(100);
  static final Decimal thousand = Decimal.fromInt(1000);

  static Decimal of(num v) => Decimal.parse(v.toString());

  static Decimal parse(String s) => Decimal.parse(s.trim());

  static Decimal? tryParse(String s) {
    final t = s.trim();
    if (t.isEmpty) return null;
    try {
      return Decimal.parse(t);
    } on FormatException {
      return null;
    }
  }

  /// Division that keeps [internalScale] digits. Throws [ArgumentError] on a
  /// zero divisor so callers surface a domain error rather than an Infinity.
  static Decimal div(Decimal a, Decimal b) {
    if (b == Decimal.zero) {
      throw ArgumentError('Division by zero');
    }
    return (a / b).toDecimal(scaleOnInfinitePrecision: internalScale);
  }

  /// Rounds half-up to [scale] decimal places, the convention Indian retail
  /// billing expects (0.5 always goes up, never banker's rounding).
  static Decimal round(Decimal v, int scale) {
    return v.round(scale: scale);
  }

  static Decimal money(Decimal v) => round(v, moneyScale);

  /// Formats as a plain rupee string without the symbol, e.g. `24.50`.
  static String moneyString(Decimal v) =>
      money(v).toStringAsFixed(moneyScale);

  /// Trims trailing zeros for measurement display: 214.000 -> "214".
  static String trim(Decimal v, {int maxScale = 3}) {
    final r = round(v, maxScale);
    var s = r.toStringAsFixed(maxScale);
    if (s.contains('.')) {
      s = s.replaceAll(RegExp(r'0+$'), '');
      s = s.replaceAll(RegExp(r'\.$'), '');
    }
    return s;
  }
}
