import 'package:flutter/material.dart';

/// Every colour, gap and radius in the app resolves to one of these.
/// Screens must not hardcode `Color(0xFF...)` or raw pixel padding.
class AppColors {
  const AppColors._();

  /// Deep indigo reads as trustworthy and stays legible under shop lighting
  /// and glare, where a mid-tone brand colour tends to wash out.
  static const primary = Color(0xFF1B3A6B);
  static const primaryLight = Color(0xFF2F5596);
  static const primarySurface = Color(0xFFEDF2FB);

  /// Reserved for money the shopkeeper receives.
  static const success = Color(0xFF1B7A4F);
  static const successSurface = Color(0xFFE6F5EE);

  /// Reserved for money owed, shortfalls and low stock.
  static const danger = Color(0xFFC0392B);
  static const dangerSurface = Color(0xFFFCEDEB);

  static const warning = Color(0xFFB8770A);
  static const warningSurface = Color(0xFFFDF4E3);

  static const ink = Color(0xFF14181F);
  static const inkMuted = Color(0xFF5B6472);
  static const inkFaint = Color(0xFF8C94A1);

  static const surface = Color(0xFFFFFFFF);
  static const background = Color(0xFFF6F7FA);
  static const border = Color(0xFFE3E6EC);

  // Dark theme: lifted greys rather than pure black, so the display does not
  // strobe when the phone sits on a bright counter.
  static const darkBackground = Color(0xFF12151A);
  static const darkSurface = Color(0xFF1B1F26);
  static const darkBorder = Color(0xFF2C323C);
  static const darkInk = Color(0xFFECEFF4);
  static const darkInkMuted = Color(0xFF9AA3B2);
}

class AppSpacing {
  const AppSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Minimum tap target. Enforced on every interactive widget — a shopkeeper
  /// with wet or floury hands cannot hit a 32 px button.
  static const double minTapTarget = 52;

  /// Comfortable reach zone from the bottom for one-handed use.
  static const double primaryActionHeight = 60;
}

class AppRadius {
  const AppRadius._();
  static const BorderRadius sm = BorderRadius.all(Radius.circular(8));
  static const BorderRadius md = BorderRadius.all(Radius.circular(14));
  static const BorderRadius lg = BorderRadius.all(Radius.circular(20));
  static const BorderRadius sheet =
      BorderRadius.vertical(top: Radius.circular(24));
}

class AppDurations {
  const AppDurations._();
  static const fast = Duration(milliseconds: 140);
  static const normal = Duration(milliseconds: 240);
  static const splash = Duration(milliseconds: 1400);
}
