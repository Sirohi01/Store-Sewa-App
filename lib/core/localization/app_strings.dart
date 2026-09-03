import 'package:flutter/widgets.dart';

class AppStrings {
  const AppStrings(this.locale);

  final Locale locale;

  static const supportedLocales = [
    Locale('en'),
    Locale('hi'),
    Locale('hi', 'Latn'), // Hinglish / Roman Hindi
    Locale('bn'),
    Locale('mr'),
    Locale('gu'),
    Locale('pa'),
    Locale('ta'),
    Locale('te'),
    Locale('kn'),
    Locale('ml'),
    Locale('ur'),
  ];
  static const languageNames = {
    'en': 'English',
    'hi': 'हिन्दी',
    'hi_Latn': 'Hinglish',
    'bn': 'বাংলা',
    'mr': 'मराठी',
    'gu': 'ગુજરાતી',
    'pa': 'ਪੰਜਾਬੀ',
    'ta': 'தமிழ்',
    'te': 'తెలుగు',
    'kn': 'ಕನ್ನಡ',
    'ml': 'മലയാളം',
    'ur': 'اردو',
  };
  static const completeLanguages = {'en', 'hi', 'hi_Latn'};

  String get _key {
    if (locale.languageCode == 'hi' && locale.scriptCode == 'Latn') {
      return 'hi_Latn';
    }
    return locale.languageCode;
  }

  String _t(String id) {
    final table = _translations[_key] ?? _translations['en']!;
    return table[id] ?? _translations['en']![id] ?? id;
  }

  // --- Branding ---
  String get appName => _t('appName');
  String get tagline => _t('tagline');

  // --- Onboarding ---
  String get chooseLanguage => _t('chooseLanguage');
  String get skip => _t('skip');
  String get next => _t('next');
  String get getStarted => _t('getStarted');
  String get onboardFastTitle => _t('onboardFastTitle');
  String get onboardFastBody => _t('onboardFastBody');
  String get onboardManageTitle => _t('onboardManageTitle');
  String get onboardManageBody => _t('onboardManageBody');
  String get onboardOfflineTitle => _t('onboardOfflineTitle');
  String get onboardOfflineBody => _t('onboardOfflineBody');

  // --- Store setup ---
  String get shopName => _t('shopName');
  String get ownerName => _t('ownerName');
  String get businessType => _t('businessType');
  String get phoneOptional => _t('phoneOptional');
  String get saveAndContinue => _t('saveAndContinue');

  // --- Navigation ---
  String get home => _t('home');
  String get bill => _t('bill');
  String get khata => _t('khata');
  String get products => _t('products');
  String get more => _t('more');

  // --- Calculator ---
  String get amountToQuantity => _t('amountToQuantity');
  String get quantityToAmount => _t('quantityToAmount');
  String get give => _t('give');
  String get exact => _t('exact');
  String get rounded => _t('rounded');
  String get difference => _t('difference');
  String get selectProduct => _t('selectProduct');
  String get enterAmount => _t('enterAmount');
  String get enterQuantity => _t('enterQuantity');
  String get addToBill => _t('addToBill');
  String get quickAmounts => _t('quickAmounts');

  // --- Common ---
  String get save => _t('save');
  String get cancel => _t('cancel');
  String get delete => _t('delete');
  String get search => _t('search');
  String get clear => _t('clear');
  String get today => _t('today');
  String get total => _t('total');
  String get returnAmount => _t('returnAmount');
  String get moreRequired => _t('moreRequired');

  // --- Empty states ---
  String get noProducts => _t('noProducts');
  String get noProductsHint => _t('noProductsHint');
  String get noBills => _t('noBills');
  String get noBillsHint => _t('noBillsHint');
  String get noKhata => _t('noKhata');
  String get noKhataHint => _t('noKhataHint');
  String get noLowStock => _t('noLowStock');

  static const _translations = <String, Map<String, String>>{
    'en': {
      'appName': 'Store Sewa',
      'tagline': "Your shop's smart assistant",
      'chooseLanguage': 'Choose your language',
      'skip': 'Skip',
      'next': 'Next',
      'getStarted': 'Get Started',
      'onboardFastTitle': 'Fast Calculations',
      'onboardFastBody':
          'Rupees to quantity and quantity to price, in seconds.',
      'onboardManageTitle': 'Manage Your Shop',
      'onboardManageBody': 'Products, bills, khata, stock and daily accounts.',
      'onboardOfflineTitle': 'Works Offline',
      'onboardOfflineBody': 'Your shop keeps running even without internet.',
      'shopName': 'Shop name',
      'ownerName': 'Owner name',
      'businessType': 'Business type',
      'phoneOptional': 'Phone (optional)',
      'saveAndContinue': 'Save and continue',
      'home': 'Home',
      'bill': 'Bill',
      'khata': 'Khata',
      'products': 'Products',
      'more': 'More',
      'amountToQuantity': 'Rupees to quantity',
      'quantityToAmount': 'Quantity to price',
      'give': 'GIVE',
      'exact': 'Exact',
      'rounded': 'Rounded',
      'difference': 'Difference',
      'selectProduct': 'Select a product',
      'enterAmount': 'Enter amount',
      'enterQuantity': 'Enter quantity',
      'addToBill': 'Add to bill',
      'quickAmounts': 'Quick amounts',
      'save': 'Save',
      'cancel': 'Cancel',
      'delete': 'Delete',
      'search': 'Search',
      'clear': 'Clear',
      'today': 'Today',
      'total': 'Total',
      'returnAmount': 'RETURN',
      'moreRequired': 'MORE REQUIRED',
      'noProducts': 'No products yet',
      'noProductsHint': 'Add your first product to get started.',
      'noBills': 'No bills today',
      'noBillsHint': "Start today's first sale.",
      'noKhata': 'No pending khata',
      'noKhataHint': 'No customer owes anything right now.',
      'noLowStock': 'All products are well stocked.',
    },
    'hi': {
      'appName': 'स्टोर सेवा',
      'tagline': 'आपकी दुकान का स्मार्ट सहायक',
      'chooseLanguage': 'अपनी भाषा चुनें',
      'skip': 'छोड़ें',
      'next': 'आगे',
      'getStarted': 'शुरू करें',
      'onboardFastTitle': 'तेज़ हिसाब',
      'onboardFastBody': 'रुपये से मात्रा और मात्रा से दाम, सेकंडों में।',
      'onboardManageTitle': 'दुकान संभालें',
      'onboardManageBody': 'सामान, बिल, खाता, स्टॉक और रोज़ का हिसाब।',
      'onboardOfflineTitle': 'बिना इंटरनेट चले',
      'onboardOfflineBody': 'इंटरनेट के बिना भी दुकान का काम चलता रहे।',
      'shopName': 'दुकान का नाम',
      'ownerName': 'मालिक का नाम',
      'businessType': 'दुकान का प्रकार',
      'phoneOptional': 'फ़ोन नंबर (वैकल्पिक)',
      'saveAndContinue': 'सहेजें और आगे बढ़ें',
      'home': 'होम',
      'bill': 'बिल',
      'khata': 'खाता',
      'products': 'सामान',
      'more': 'और',
      'amountToQuantity': 'रुपये से मात्रा',
      'quantityToAmount': 'मात्रा से दाम',
      'give': 'देना है',
      'exact': 'सटीक',
      'rounded': 'गोल किया',
      'difference': 'अंतर',
      'selectProduct': 'सामान चुनें',
      'enterAmount': 'रकम डालें',
      'enterQuantity': 'मात्रा डालें',
      'addToBill': 'बिल में जोड़ें',
      'quickAmounts': 'तुरंत रकम',
      'save': 'सहेजें',
      'cancel': 'रद्द करें',
      'delete': 'हटाएं',
      'search': 'खोजें',
      'clear': 'साफ़ करें',
      'today': 'आज',
      'total': 'कुल',
      'returnAmount': 'वापस दें',
      'moreRequired': 'और चाहिए',
      'noProducts': 'अभी कोई सामान नहीं',
      'noProductsHint': 'अपना पहला सामान जोड़ें।',
      'noBills': 'आज कोई बिल नहीं',
      'noBillsHint': 'आज की पहली बिक्री शुरू करें।',
      'noKhata': 'कोई उधार बाकी नहीं',
      'noKhataHint': 'अभी किसी ग्राहक का उधार नहीं है।',
      'noLowStock': 'सभी सामान का स्टॉक ठीक है।',
    },
  };
}

class AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => AppStrings.supportedLocales
      .any((l) => l.languageCode == locale.languageCode);

  @override
  Future<AppStrings> load(Locale locale) async => AppStrings(locale);

  @override
  bool shouldReload(AppStringsDelegate old) => false;
}

extension AppStringsX on BuildContext {
  AppStrings get s =>
      Localizations.of<AppStrings>(this, AppStrings) ??
      const AppStrings(Locale('en'));
}
