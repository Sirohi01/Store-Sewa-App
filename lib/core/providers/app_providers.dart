import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/app_database.dart';
import '../../features/calculator/domain/rounding_service.dart';
import '../../features/calculator/domain/units.dart';
import '../../features/products/data/product_repository.dart';
import '../services/preferences_service.dart';
import '../theme/app_theme.dart';

/// Overridden in `bootstrap()` once the real instances exist, so no widget
/// ever has to handle a null database or an unloaded preferences object.
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);

final preferencesProvider = Provider<PreferencesService>(
  (ref) => throw UnimplementedError('preferencesProvider must be overridden'),
);

final productRepositoryProvider = Provider<ProductRepository>(
  (ref) => LocalProductRepository(ref.watch(databaseProvider)),
);

/// Registry including the shop's custom units, loaded once at startup.
final unitRegistryLoaderProvider = Provider<UnitRegistryLoader>(
  (ref) => UnitRegistryLoader(ref.watch(databaseProvider)),
);

final shopUnitRegistryProvider = FutureProvider<UnitRegistry>(
  (ref) => ref.watch(unitRegistryLoaderProvider).load(),
);

// --- Settings, each backed by SharedPreferences ---

class SettingsState {
  const SettingsState({
    required this.locale,
    required this.themeMode,
    required this.fontScale,
    required this.rounding,
    required this.simpleMode,
    required this.haptics,
    required this.leftHanded,
    required this.shopName,
  });

  final Locale locale;
  final ThemeMode themeMode;
  final AppFontScale fontScale;
  final RoundingMode rounding;
  final bool simpleMode;
  final bool haptics;
  final bool leftHanded;
  final String shopName;
}

final settingsProvider =
    NotifierProvider<SettingsController, SettingsState>(SettingsController.new);

class SettingsController extends Notifier<SettingsState> {
  PreferencesService get _prefs => ref.read(preferencesProvider);

  @override
  SettingsState build() => SettingsState(
        locale: _parseLocale(_prefs.languageTag),
        themeMode: _parseThemeMode(_prefs.themeMode),
        fontScale: AppFontScale.values.firstWhere(
          (f) => f.name == _prefs.fontScale,
          orElse: () => AppFontScale.normal,
        ),
        rounding: RoundingMode.values.firstWhere(
          (r) => r.name == _prefs.roundingMode,
          orElse: () => RoundingMode.nearest1,
        ),
        simpleMode: _prefs.simpleMode,
        haptics: _prefs.hapticsEnabled,
        leftHanded: _prefs.leftHanded,
        shopName: _prefs.shopName ?? '',
      );

  Future<void> setLanguage(String tag) async {
    await _prefs.setLanguageTag(tag);
    state = _copy(locale: _parseLocale(tag));
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setThemeMode(mode.name);
    state = _copy(themeMode: mode);
  }

  Future<void> setFontScale(AppFontScale scale) async {
    await _prefs.setFontScale(scale.name);
    state = _copy(fontScale: scale);
  }

  Future<void> setRounding(RoundingMode mode) async {
    await _prefs.setRoundingMode(mode.name);
    state = _copy(rounding: mode);
  }

  Future<void> setSimpleMode(bool v) async {
    await _prefs.setSimpleMode(v);
    state = _copy(simpleMode: v);
  }

  Future<void> setHaptics(bool v) async {
    await _prefs.setHapticsEnabled(v);
    state = _copy(haptics: v);
  }

  Future<void> setLeftHanded(bool v) async {
    await _prefs.setLeftHanded(v);
    state = _copy(leftHanded: v);
  }

  void refreshShopName() => state = _copy(shopName: _prefs.shopName ?? '');

  SettingsState _copy({
    Locale? locale,
    ThemeMode? themeMode,
    AppFontScale? fontScale,
    RoundingMode? rounding,
    bool? simpleMode,
    bool? haptics,
    bool? leftHanded,
    String? shopName,
  }) =>
      SettingsState(
        locale: locale ?? state.locale,
        themeMode: themeMode ?? state.themeMode,
        fontScale: fontScale ?? state.fontScale,
        rounding: rounding ?? state.rounding,
        simpleMode: simpleMode ?? state.simpleMode,
        haptics: haptics ?? state.haptics,
        leftHanded: leftHanded ?? state.leftHanded,
        shopName: shopName ?? state.shopName,
      );

  static Locale _parseLocale(String tag) {
    if (tag == 'hi_Latn') {
      return const Locale.fromSubtags(
        languageCode: 'hi', scriptCode: 'Latn',);
    }
    return Locale(tag);
  }

  static ThemeMode _parseThemeMode(String v) => switch (v) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
}
