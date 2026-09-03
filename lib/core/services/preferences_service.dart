import 'package:shared_preferences/shared_preferences.dart';

/// Typed wrapper over SharedPreferences.
///
/// Only simple scalar preferences live here. Anything with rows, history or
/// relationships belongs in SQLite — SharedPreferences is not a database, and
/// treating it as one is how apps end up with a 200 KB JSON blob under one key
/// that cannot be queried or migrated.
class PreferencesService {
  const PreferencesService(this._prefs);

  final SharedPreferences _prefs;

  static Future<PreferencesService> create() async =>
      PreferencesService(await SharedPreferences.getInstance());

  // Keys are namespaced so a future feature cannot silently collide.
  static const _kLanguage = 'pref.language';
  static const _kThemeMode = 'pref.themeMode';
  static const _kFontScale = 'pref.fontScale';
  static const _kOnboarded = 'pref.onboardingComplete';
  static const _kShopConfigured = 'pref.shopConfigured';
  static const _kSimpleMode = 'pref.simpleMode';
  static const _kRounding = 'pref.rounding';
  static const _kQuickAmounts = 'pref.quickAmounts';
  static const _kHaptics = 'pref.haptics';
  static const _kLeftHanded = 'pref.leftHanded';
  static const _kKeepAwake = 'pref.keepScreenAwake';
  static const _kDefaultPayment = 'pref.defaultPayment';
  static const _kGstEnabled = 'pref.gstEnabled';

  /// Stored as a single tag like `en`, `hi` or `hi_Latn`.
  String get languageTag => _prefs.getString(_kLanguage) ?? 'hi_Latn';
  Future<void> setLanguageTag(String tag) => _prefs.setString(_kLanguage, tag);

  String get themeMode => _prefs.getString(_kThemeMode) ?? 'system';
  Future<void> setThemeMode(String mode) => _prefs.setString(_kThemeMode, mode);

  String get fontScale => _prefs.getString(_kFontScale) ?? 'normal';
  Future<void> setFontScale(String v) => _prefs.setString(_kFontScale, v);

  bool get onboardingComplete => _prefs.getBool(_kOnboarded) ?? false;
  Future<void> setOnboardingComplete(bool v) => _prefs.setBool(_kOnboarded, v);

  bool get shopConfigured => _prefs.getBool(_kShopConfigured) ?? false;
  Future<void> setShopConfigured(bool v) => _prefs.setBool(_kShopConfigured, v);

  bool get simpleMode => _prefs.getBool(_kSimpleMode) ?? false;
  Future<void> setSimpleMode(bool v) => _prefs.setBool(_kSimpleMode, v);

  String get roundingMode => _prefs.getString(_kRounding) ?? 'nearest1';
  Future<void> setRoundingMode(String v) => _prefs.setString(_kRounding, v);

  List<String> get quickAmounts =>
      _prefs.getStringList(_kQuickAmounts) ??
      const ['5', '10', '20', '25', '50', '100', '200'];
  Future<void> setQuickAmounts(List<String> v) =>
      _prefs.setStringList(_kQuickAmounts, v);

  bool get hapticsEnabled => _prefs.getBool(_kHaptics) ?? true;
  Future<void> setHapticsEnabled(bool v) => _prefs.setBool(_kHaptics, v);

  bool get leftHanded => _prefs.getBool(_kLeftHanded) ?? false;
  Future<void> setLeftHanded(bool v) => _prefs.setBool(_kLeftHanded, v);

  bool get keepScreenAwake => _prefs.getBool(_kKeepAwake) ?? false;
  Future<void> setKeepScreenAwake(bool v) => _prefs.setBool(_kKeepAwake, v);

  String get defaultPayment => _prefs.getString(_kDefaultPayment) ?? 'cash';
  Future<void> setDefaultPayment(String v) =>
      _prefs.setString(_kDefaultPayment, v);

  /// GST is off unless a shop turns it on. Most kirana stores are not
  /// registered, and showing them tax fields is noise.
  bool get gstEnabled => _prefs.getBool(_kGstEnabled) ?? false;
  Future<void> setGstEnabled(bool v) => _prefs.setBool(_kGstEnabled, v);

  /// Shop profile. Small and always read together, so one key is fine here.
  String? get shopName => _prefs.getString('shop.name');
  String? get ownerName => _prefs.getString('shop.owner');
  String? get businessType => _prefs.getString('shop.businessType');
  String? get shopPhone => _prefs.getString('shop.phone');
  String? get shopAddress => _prefs.getString('shop.address');
  String? get upiId => _prefs.getString('shop.upi');

  Future<void> saveShop({
    required String name,
    required String owner,
    required String businessType,
    String? phone,
    String? address,
    String? upiId,
  }) async {
    await _prefs.setString('shop.name', name);
    await _prefs.setString('shop.owner', owner);
    await _prefs.setString('shop.businessType', businessType);
    if (phone != null) await _prefs.setString('shop.phone', phone);
    if (address != null) await _prefs.setString('shop.address', address);
    if (upiId != null) await _prefs.setString('shop.upi', upiId);
    await setShopConfigured(true);
  }

  Future<void> clearAll() => _prefs.clear();
}
