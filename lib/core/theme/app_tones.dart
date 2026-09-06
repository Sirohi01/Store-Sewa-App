import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// Semantic tones, resolved against the current brightness.
///
/// The raw `AppColors.*Surface` constants are light-mode values. Used directly
/// they render as bright cream and pink panels on a dark background — the
/// single most common way a dark theme ends up looking broken. Screens should
/// reach for `context.tone.danger` instead of the constant.
enum AppTone { neutral, brand, success, danger, warning }

class ToneColors {
  const ToneColors(this._brightness);

  final Brightness _brightness;

  bool get _isDark => _brightness == Brightness.dark;

  /// Background for a tinted card or result panel.
  Color surface(AppTone tone) {
    if (!_isDark) {
      return switch (tone) {
        AppTone.neutral => AppColors.surface,
        AppTone.brand => AppColors.primarySurface,
        AppTone.success => AppColors.successSurface,
        AppTone.danger => AppColors.dangerSurface,
        AppTone.warning => AppColors.warningSurface,
      };
    }
    // In dark mode a tint is a low-opacity wash over the dark surface, not a
    // light block. Keeps the hue readable without lighting up the screen.
    return Color.alphaBlend(
      content(tone).withValues(alpha: 0.16),
      AppColors.darkSurface,
    );
  }

  /// Text and icon colour that sits on [surface] with adequate contrast.
  Color content(AppTone tone) => switch (tone) {
        AppTone.neutral => _isDark ? AppColors.darkInk : AppColors.ink,
        AppTone.brand => _isDark ? AppColors.primaryLight : AppColors.primary,
        // The light-mode success and danger values are tuned for white
        // backgrounds and go muddy on dark. These are lifted equivalents.
        AppTone.success =>
          _isDark ? const Color(0xFF4ECB8D) : AppColors.success,
        AppTone.danger => _isDark ? const Color(0xFFF07167) : AppColors.danger,
        AppTone.warning =>
          _isDark ? const Color(0xFFE0A93C) : AppColors.warning,
      };

  Color get muted => _isDark ? AppColors.darkInkMuted : AppColors.inkMuted;
  Color get faint => _isDark ? AppColors.darkInkMuted : AppColors.inkFaint;

  /// Tone for a money figure: green when the shop receives, red when it owes
  /// or falls short, neutral when settled.
  AppTone forBalance(bool owes, {bool settled = false}) =>
      settled ? AppTone.brand : (owes ? AppTone.danger : AppTone.success);
}

extension ToneContext on BuildContext {
  ToneColors get tone => ToneColors(Theme.of(this).brightness);
}
