import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// Font size preference. Shops are often run by people who will not visit a
/// settings screen twice, so the steps are coarse and obvious.
enum AppFontScale { normal, large, extraLarge }

extension AppFontScaleFactor on AppFontScale {
  double get factor => switch (this) {
        AppFontScale.normal => 1.0,
        AppFontScale.large => 1.15,
        AppFontScale.extraLarge => 1.3,
      };
}

extension AppFontScaleValues on AppFontScale {
  /// Cycles to the next size. One tap steps through all three, which is
  /// easier to explain than a slider or a picker.
  static AppFontScale next(AppFontScale current) =>
      AppFontScale.values[(current.index + 1) % AppFontScale.values.length];
}

class AppTheme {
  const AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? AppColors.primaryLight : AppColors.primary,
      surface: isDark ? AppColors.darkSurface : AppColors.surface,
      error: AppColors.danger,
    );

    final ink = isDark ? AppColors.darkInk : AppColors.ink;
    final muted = isDark ? AppColors.darkInkMuted : AppColors.inkMuted;
    final border = isDark ? AppColors.darkBorder : AppColors.border;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          isDark ? AppColors.darkBackground : AppColors.background,
      splashFactory: InkSparkle.splashFactory,

      textTheme: _textTheme(ink, muted),

      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      ),

      cardTheme: CardThemeData(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.md,
          side: BorderSide(color: border),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize:
              const Size.fromHeight(AppSpacing.primaryActionHeight),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(AppSpacing.minTapTarget),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
          side: BorderSide(color: border),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.darkSurface : AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadius.md,
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.md,
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.md,
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
        showDragHandle: true,
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: isDark
            ? AppColors.primaryLight.withValues(alpha: 0.22)
            : AppColors.primarySurface,
        // Left to Material's own scaling rather than pinned, so labels are
        // not clipped when the OS font size is raised.
        height: null,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),

      dividerTheme: DividerThemeData(color: border, space: 1, thickness: 1),
      chipTheme: ChipThemeData(
        side: BorderSide(color: border),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.sm),
      ),
    );
  }

  static TextTheme _textTheme(Color ink, Color muted) => TextTheme(
        // Reserved for the one number that matters on a screen: the result.
        displayLarge: TextStyle(
          fontSize: 56,
          height: 1.05,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.5,
          color: ink,
        ),
        displayMedium: TextStyle(
          fontSize: 40,
          height: 1.1,
          fontWeight: FontWeight.w800,
          letterSpacing: -1,
          color: ink,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
        bodyLarge: TextStyle(fontSize: 16, height: 1.4, color: ink),
        bodyMedium: TextStyle(fontSize: 14, height: 1.4, color: muted),
        labelLarge: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: muted,
        ),
      );
}
