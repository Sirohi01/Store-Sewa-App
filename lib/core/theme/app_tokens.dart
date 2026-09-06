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

  /// Deeper end of the brand ramp, for gradients that need somewhere to go.
  static const primaryDeep = Color(0xFF102547);

  /// Warm saffron accent. Used sparingly — a highlight on top of the indigo,
  /// never as a second brand colour competing with it.
  static const accent = Color(0xFFE8912D);
  static const accentSurface = Color(0xFFFDF1E1);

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
  static const background = Color(0xFFF4F6FA);
  static const border = Color(0xFFE6E9EF);

  // Dark theme: lifted greys rather than pure black, so the display does not
  // strobe when the phone sits on a bright counter.
  static const darkBackground = Color(0xFF10131A);
  static const darkSurface = Color(0xFF191D26);

  /// One step above [darkSurface], for a card that sits on another card.
  static const darkSurfaceRaised = Color(0xFF222733);
  static const darkBorder = Color(0xFF2C323C);
  static const darkInk = Color(0xFFECEFF4);
  static const darkInkMuted = Color(0xFF9AA3B2);
}

/// Brand gradients. Kept here so a screen never invents its own ramp.
class AppGradients {
  const AppGradients._();

  static const brand = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.primaryLight, AppColors.primary],
  );

  static const brandDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.primary, AppColors.primaryDeep],
  );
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

  /// Standard page gutter. Every screen's content starts here.
  static const double page = 16;
}

class AppRadius {
  const AppRadius._();
  static const BorderRadius sm = BorderRadius.all(Radius.circular(10));
  static const BorderRadius md = BorderRadius.all(Radius.circular(16));
  static const BorderRadius lg = BorderRadius.all(Radius.circular(22));
  static const BorderRadius xl = BorderRadius.all(Radius.circular(28));
  static const BorderRadius pill = BorderRadius.all(Radius.circular(999));
  static const BorderRadius sheet =
      BorderRadius.vertical(top: Radius.circular(28));
}

/// Soft, wide shadows — the modern "lifted paper" look. Deliberately very low
/// opacity: a heavy drop shadow on a white card reads as dated.
class AppShadows {
  const AppShadows._();

  static List<BoxShadow> card(bool isDark) => isDark
      ? const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x0F1B3A6B),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ];

  static List<BoxShadow> raised(bool isDark) => isDark
      ? const [
          BoxShadow(
            color: Color(0x59000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x1A1B3A6B),
            blurRadius: 28,
            offset: Offset(0, 10),
          ),
        ];
}

class AppDurations {
  const AppDurations._();
  static const fast = Duration(milliseconds: 140);
  static const normal = Duration(milliseconds: 240);
  static const splash = Duration(milliseconds: 1400);
}
