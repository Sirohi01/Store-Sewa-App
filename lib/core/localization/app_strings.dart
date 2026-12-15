import 'package:flutter/widgets.dart';

import '../theme/app_theme.dart';

class AppStrings {
  const AppStrings(this.locale);

  final Locale locale;

  static const supportedLocales = [
    Locale('en'),
    Locale('hi'),
  ];
  static const languageNames = {
    'en': 'English',
    'hi': 'हिन्दी',
  };

  String get _key => locale.languageCode;
  bool get _hi => locale.languageCode == 'hi';

  String _t(String id) {
    final table = _translations[_key] ?? _translations['en']!;
    return table[id] ?? _translations['en']![id] ?? id;
  }

  /// Picks between a Hindi and an English phrase directly, for strings built
  /// around dynamic values (names, amounts, counts) where a lookup table
  /// would just add indirection.
  String pick(String hindi, String english) => _hi ? hindi : english;

  String get cashRefunds => pick('नकद वापसी', 'Cash refunds');
  String get close => pick('बंद करें', 'Close');
  String get enterPositiveQuantity =>
      pick('शून्य से अधिक मात्रा डालें', 'Enter a quantity greater than zero');
  String get splitPayment => pick('मिला-जुला भुगतान', 'Split');
  String get splitPaymentHint => pick(
        'नकद और UPI रकम भरें। बची हुई रकम खाते में जाएगी। दो या अधिक तरीके चुनें।',
        'Enter the cash and UPI amounts. The remainder goes to khata. Use at least two methods.',
      );
  String get shopUpiId => pick('दुकान की UPI आईडी', 'Shop UPI ID');
  String get invalidUpiId =>
      pick('मान्य UPI आईडी डालें', 'Enter a valid UPI ID');
  String get upiQr => pick('UPI QR दिखाएँ', 'Show UPI QR');
  String get upiConfirmed => pick('UPI भुगतान मिल गया', 'UPI payment received');
  String get upiManualHint => pick(
        'बिल सेव करने से पहले अपने UPI ऐप में भुगतान जाँचें।',
        'Check the payment in your UPI app before saving the bill.',
      );
  String get saleCompleted => pick('बिल सेव हो गया', 'Bill saved');
  String get newBill => pick('नया बिल', 'New bill');
  String get receiptActionFailed => pick(
        'रसीद तैयार नहीं हो सकी। फिर कोशिश करें।',
        'Could not prepare the receipt. Try again.',
      );
  String get savedReceiptUnavailable => pick(
        'बिल सेव है। रसीद बिल हिस्ट्री से खोलें।',
        'Bill saved. Open its receipt from Bill History.',
      );
  String get expiringStock =>
      pick('जल्द एक्सपायर होने वाला स्टॉक', 'Expiring stock');
  String get expiryAlerts => pick('एक्सपायरी अलर्ट', 'Expiry alerts');
  String get expiryAlertsHint => pick(
        'बैच की एक्सपायरी से 30 और 7 दिन पहले याद दिलाएँ।',
        'Get reminders 30 and 7 days before a batch expires.',
      );
  String expiryWindow(int count, int days) =>
      pick('$days दिनों में $count बैच', '$count within $days days');
  String expiredBatches(int count) => pick('$count एक्सपायर', '$count expired');
  String expiryNotification(int count, int days) => pick(
        '$count बैच $days दिन में एक्सपायर होंगे।',
        '$count ${count == 1 ? 'batch expires' : 'batches expire'} in $days days.',
      );
  String get removeBatch => pick('बैच हटाएँ', 'Remove batch');
  String get removeBatchHint => pick(
        'इस बैच को एक्सपायरी सूची से हटाएँ?',
        'Remove this batch from the expiry list?',
      );
  String get grossMargin => pick('सकल मार्जिन', 'Gross margin');
  String get historicalMarginHint => pick(
        'बिक्री के समय की लागत पर आधारित, GST और खर्च से पहले।',
        'Uses the cost at sale and revenue excluding GST, before expenses.',
      );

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

  // --- Home ---
  String get quickCalcHint => _t('quickCalcHint');
  String get favourites => _t('favourites');
  String get recent => _t('recent');
  String get goodMorning => _t('goodMorning');
  String get goodAfternoon => _t('goodAfternoon');
  String get goodEvening => _t('goodEvening');

  // --- Billing ---
  String get heldBills => _t('heldBills');
  String get holdThisBill => _t('holdThisBill');
  String get nameThisHeldBill => _t('nameThisHeldBill');
  String get heldBillHint => _t('heldBillHint');
  String get heldBillDefault => _t('heldBillDefault');
  String get hold => _t('hold');
  String get clearCartTitle => _t('clearCartTitle');
  String get clearCartBody => _t('clearCartBody');
  String get addByAmount => _t('addByAmount');
  String get addByQuantity => _t('addByQuantity');
  String get amountCustomerWants => _t('amountCustomerWants');
  String get orEnterQuantity => _t('orEnterQuantity');
  String get quantity => _t('quantity');
  String get update => _t('update');
  String get addItem => _t('addItem');
  String get payment => _t('payment');
  String get addFirstItem => _t('addFirstItem');
  String get noCustomersYet => _t('noCustomersYet');
  String get cash => _t('cash');
  String get upi => _t('upi');
  String get cashReceived => _t('cashReceived');
  String get chooseCustomer => _t('chooseCustomer');
  String get khataAddsToBill => _t('khataAddsToBill');
  String get completeSale => _t('completeSale');
  String get couldNotSaveBill => _t('couldNotSaveBill');
  String get noBillsOnHold => _t('noBillsOnHold');
  String get replaceBillTitle => _t('replaceBillTitle');
  String get replaceBillBody => _t('replaceBillBody');
  String get replace => _t('replace');
  String get soldLabel => _t('soldLabel');
  String get returnAll => _t('returnAll');
  String get refund => _t('refund');
  String get recordReturn => _t('recordReturn');
  String get couldNotSave => _t('couldNotSave');
  String get discard => _t('discard');
  String get heldItemsWillBeLost => _t('heldItemsWillBeLost');

  // --- Quick calculator ---
  String get quickCalculator => _t('quickCalculator');
  String get rate => _t('rate');
  String get per => _t('per');
  String get unit => _t('unit');
  String get customerWants => _t('customerWants');
  String get charge => _t('charge');
  String get addToBillOneOffHint => _t('addToBillOneOffHint');
  String get nameThisItem => _t('nameThisItem');
  String get egLooseSugar => _t('egLooseSugar');
  String get item => _t('item');
  String get add => _t('add');

  // --- Khata ---
  String get customer => _t('customer');
  String get couldNotLoadKhata => _t('couldNotLoadKhata');
  String get totalPending => _t('totalPending');
  String get newCustomer => _t('newCustomer');
  String get name => _t('name');
  String get due => _t('due');
  String get advance => _t('advance');
  String get settled => _t('settled');
  String get addCustomer => _t('addCustomer');
  String get noTransactionsYet => _t('noTransactionsYet');
  String get deleteEntryTitle => _t('deleteEntryTitle');
  String get pendingBalance => _t('pendingBalance');
  String get advanceWithShop => _t('advanceWithShop');
  String get totalCredit => _t('totalCredit');
  String get totalReceived => _t('totalReceived');
  String get creditGiven => _t('creditGiven');
  String get paymentReceived => _t('paymentReceived');
  String get giveCredit => _t('giveCredit');
  String get received => _t('received');
  String get sendReminder => _t('sendReminder');
  String get smsReminder => _t('smsReminder');
  String get noPhoneNumberSaved => _t('noPhoneNumberSaved');
  String get couldNotOpenSmsApp => _t('couldNotOpenSmsApp');
  String get amount => _t('amount');
  String get noteOptional => _t('noteOptional');
  String get ourShop => _t('ourShop');

  // --- Products ---
  String get newLabel => _t('newLabel');
  String get noMatches => _t('noMatches');
  String get tryDifferentSpelling => _t('tryDifferentSpelling');
  String get couldNotSaveProduct => _t('couldNotSaveProduct');
  String get editProduct => _t('editProduct');
  String get newProduct => _t('newProduct');
  String get productName => _t('productName');
  String get nameRequired => _t('nameRequired');
  String get sellingPrice => _t('sellingPrice');
  String get enterAPrice => _t('enterAPrice');
  String get mustBeAboveZero => _t('mustBeAboveZero');
  String get localNameOptional => _t('localNameOptional');
  String get otherNamesOptional => _t('otherNamesOptional');
  String get commaSeparatedHint => _t('commaSeparatedHint');
  String get priceHistory => _t('priceHistory');
  String get stockPurchaseBarcode => _t('stockPurchaseBarcode');
  String get trackStock => _t('trackStock');
  String get deductsAutomatically => _t('deductsAutomatically');
  String get currentStock => _t('currentStock');
  String get lowStockAlert => _t('lowStockAlert');
  String get barcodeOptional => _t('barcodeOptional');
  String get saveProduct => _t('saveProduct');
  String get weightLabel => _t('weightLabel');
  String get volumeLabel => _t('volumeLabel');
  String get countLabel => _t('countLabel');
  String get lengthLabel => _t('lengthLabel');
  String get noCategory => _t('noCategory');
  String get category => _t('category');
  String get none => _t('none');
  String get perUnit => _t('perUnit');

  // --- Stock ---
  String get stock => _t('stock');
  String get couldNotLoadStock => _t('couldNotLoadStock');
  String get noStockTrackingHint => _t('noStockTrackingHint');
  String get allStockFine => _t('allStockFine');
  String get low => _t('low');
  String get record => _t('record');
  String get stockIn => _t('stockIn');
  String get damaged => _t('damaged');
  String get wastage => _t('wastage');
  String get personalUse => _t('personalUse');
  String get returnMovement => _t('returnMovement');

  String itemsLow(int n) =>
      pick('$n सामान कम', '$n item${n == 1 ? '' : 's'} low');
  String alertBelow(String qty) =>
      pick('$qty से कम पर चेतावनी', 'Alert below $qty');

  String get stockCount => _t('stockCount');
  String get noStockTrackingOn => _t('noStockTrackingOn');
  String get actual => _t('actual');
  String get physicalStockCount => _t('physicalStockCount');
  String get stockAdjustedFromCount => _t('stockAdjustedFromCount');
  String get couldNotSaveCount => _t('couldNotSaveCount');
  String get restockList => _t('restockList');
  String get everythingWellStocked => _t('everythingWellStocked');
  String get addSomethingElse => _t('addSomethingElse');
  String get shareList => _t('shareList');
  String get addToList => _t('addToList');
  String get expiry => _t('expiry');
  String get batch => _t('batch');
  String get nothingExpiring => _t('nothingExpiring');
  String get expired => _t('expired');
  String get batchDetails => _t('batchDetails');
  String get batchLabel => _t('batchLabel');

  String appSays(String amount) =>
      pick('ऐप कहता है $amount', 'App says $amount');
  String adjustProducts(int n) =>
      pick('$n सामान समायोजित करें', 'Adjust $n product${n == 1 ? '' : 's'}');
  String onlyLeft(String qty) => pick('सिर्फ़ $qty बचा', 'only $qty left');
  String daysLeft(int n) => pick('$n दिन', '$n days');

  // --- Expenses ---
  String get expenses => _t('expenses');
  String get couldNotLoadExpenses => _t('couldNotLoadExpenses');
  String get noExpensesYet => _t('noExpensesYet');
  String get thisMonth => _t('thisMonth');
  String get expense => _t('expense');
  String get newExpense => _t('newExpense');

  static const _categoryKeys = {
    'Transport': 'categoryTransport',
    'Electricity': 'categoryElectricity',
    'Rent': 'categoryRent',
    'Salary': 'categorySalary',
    'Maintenance': 'categoryMaintenance',
    'Tea/Food': 'categoryTeaFood',
    'Purchase': 'categoryPurchase',
    'Miscellaneous': 'categoryMiscellaneous',
  };

  /// Expense categories are stored in English regardless of display
  /// language, so old data reads the same after a language switch.
  String categoryLabel(String category) {
    final id = _categoryKeys[category];
    return id == null ? category : _t(id);
  }

  // --- Purchases & suppliers ---
  String get purchases => _t('purchases');
  String get suppliers => _t('suppliers');
  String get supplier => _t('supplier');
  String get purchase => _t('purchase');
  String get noPurchasesYet => _t('noPurchasesYet');
  String get noSuppliersYet => _t('noSuppliersYet');
  String get paidLabel => _t('paidLabel');
  String get companyOptional => _t('companyOptional');
  String get newSupplier => _t('newSupplier');
  String get chooseASupplier => _t('chooseASupplier');
  String get optional => _t('optional');
  String get newPurchase => _t('newPurchase');
  String get invoiceNumberOptional => _t('invoiceNumberOptional');
  String get itemsLabel => _t('itemsLabel');
  String get noItemsYet => _t('noItemsYet');
  String get addWhatYouBought => _t('addWhatYouBought');
  String get amountPaidNow => _t('amountPaidNow');
  String get paidInFull => _t('paidInFull');
  String get allOnCredit => _t('allOnCredit');
  String get updatePurchasePrices => _t('updatePurchasePrices');
  String get recordsWhatEachItemCost => _t('recordsWhatEachItemCost');
  String get savePurchase => _t('savePurchase');
  String get noSuppliersAddFromList => _t('noSuppliersAddFromList');
  String get purchaseSavedStockUpdated => _t('purchaseSavedStockUpdated');
  String get couldNotLoadSuppliers => _t('couldNotLoadSuppliers');

  // --- Reports ---
  String get reports => _t('reports');
  String get couldNotBuildReport => _t('couldNotBuildReport');
  String get customRange => _t('customRange');
  String get yesterday => _t('yesterday');
  String get nothingRecordedInPeriod => _t('nothingRecordedInPeriod');
  String get totalSales => _t('totalSales');
  String get payments => _t('payments');
  String get salesMinusExpenses => _t('salesMinusExpenses');
  String get notProfitHint => _t('notProfitHint');
  String get dailySales => _t('dailySales');
  String get topProductsByRevenue => _t('topProductsByRevenue');
  String get expensesByCategory => _t('expensesByCategory');

  /// [ReportRange.label] is a plain English identifier from the domain
  /// layer, translated here at the UI edge rather than inside the model.
  String rangeLabel(String label) {
    if (label == 'Today') return today;
    if (label == 'Yesterday') return yesterday;
    if (label == 'Custom') return customRange;
    if (label.endsWith(' days')) {
      final n = int.tryParse(label.substring(0, label.length - 5));
      if (n != null) return daysLeft(n);
    }
    return label;
  }

  String billsCount(int n) => pick('$n बिल', '$n bill${n == 1 ? '' : 's'}');
  String averageAmount(String amount) =>
      pick('औसत ₹$amount', 'average ₹$amount');
  String soldTimes(int n) =>
      pick('$n बार बिका', 'sold $n time${n == 1 ? '' : 's'}');
  String get other => _t('other');

  // --- Cash closing ---
  String get cashClosing => _t('cashClosing');
  String get couldNotLoadTodaysFigures => _t('couldNotLoadTodaysFigures');
  String get cashClosingSaved => _t('cashClosingSaved');
  String get couldNotSaveClosing => _t('couldNotSaveClosing');
  String get openingCash => _t('openingCash');
  String get cashSales => _t('cashSales');
  String get cashExpenses => _t('cashExpenses');
  String get expectedInDrawer => _t('expectedInDrawer');
  String get countTheDrawer => _t('countTheDrawer');
  String get balanced => _t('balanced');
  String get shortLabel => _t('shortLabel');
  String get extraLabel => _t('extraLabel');
  String get saveClosing => _t('saveClosing');
  String get countDrawerAtDayEnd => _t('countDrawerAtDayEnd');

  String countedAmount(String amount) =>
      pick('गिना गया ₹$amount', 'Counted ₹$amount');

  // --- Settings ---
  String get shopToolsSection => _t('shopToolsSection');
  String get billHistory => _t('billHistory');
  String get purchasesAndSuppliers => _t('purchasesAndSuppliers');
  String get checkShelvesHint => _t('checkShelvesHint');
  String get storeSection => _t('storeSection');
  String get appearanceSection => _t('appearanceSection');
  String get language => _t('language');
  String get theme => _t('theme');
  String get simpleMode => _t('simpleMode');
  String get simpleModeHint => _t('simpleModeHint');
  String get fontSize => _t('fontSize');
  String get normal => _t('normal');
  String get large => _t('large');
  String get extraLarge => _t('extraLarge');
  String get calculatorSection => _t('calculatorSection');
  String get customUnits => _t('customUnits');
  String get customUnitsHint => _t('customUnitsHint');
  String get rounding => _t('rounding');
  String get keypadHaptics => _t('keypadHaptics');
  String get leftHandedKeypad => _t('leftHandedKeypad');
  String get mirrorsBackspace => _t('mirrorsBackspace');
  String get dataSection => _t('dataSection');
  String get backupAndData => _t('backupAndData');
  String get backupHint => _t('backupHint');
  String get importProductsCsv => _t('importProductsCsv');
  String get aboutSection => _t('aboutSection');
  String get help => _t('help');
  String get helpHint => _t('helpHint');
  String get worksFullyOffline => _t('worksFullyOffline');
  String get noAccountNoServer => _t('noAccountNoServer');
  String get versionLabel => _t('versionLabel');

  String appVersion(String version) => '$tagline\n$versionLabel $version';
  String nearest(int n) => pick('निकटतम $n', 'Nearest $n');

  // --- Custom units / rate history / help ---
  String get customUnitsTitle => _t('customUnitsTitle');
  String get defineUnitsHint => _t('defineUnitsHint');
  String get noCustomUnitsYet => _t('noCustomUnitsYet');
  String get newUnit => _t('newUnit');
  String get unitName => _t('unitName');
  String get contains => _t('contains');
  String get ofUnit => _t('ofUnit');
  String get saveUnit => _t('saveUnit');
  String get savedRestartHint => _t('savedRestartHint');
  String get priceHistoryTitle => _t('priceHistoryTitle');
  String get priceNotChangedYet => _t('priceNotChangedYet');

  String priceHistoryFor(String productName) =>
      pick('$productName — कीमत का इतिहास', '$productName — price history');
  String perUnitCode(String unitCode) =>
      pick('प्रति $unitCode', 'per $unitCode');

  String get helpRupeesTitle => _t('helpRupeesTitle');
  String get helpRupeesBody => _t('helpRupeesBody');
  String get helpAddProductTitle => _t('helpAddProductTitle');
  String get helpAddProductBody => _t('helpAddProductBody');
  String get helpBillTitle => _t('helpBillTitle');
  String get helpBillBody => _t('helpBillBody');
  String get helpHoldTitle => _t('helpHoldTitle');
  String get helpHoldBody => _t('helpHoldBody');
  String get helpKhataTitle => _t('helpKhataTitle');
  String get helpKhataBody => _t('helpKhataBody');
  String get helpStockTitle => _t('helpStockTitle');
  String get helpStockBody => _t('helpStockBody');
  String get helpBackupTitle => _t('helpBackupTitle');
  String get helpBackupBody => _t('helpBackupBody');
  String get helpRestoreTitle => _t('helpRestoreTitle');
  String get helpRestoreBody => _t('helpRestoreBody');
  String get helpUnitsTitle => _t('helpUnitsTitle');
  String get helpUnitsBody => _t('helpUnitsBody');

  // --- Backup ---
  String get couldNotCreateBackup => _t('couldNotCreateBackup');
  String get restoreThisBackupTitle => _t('restoreThisBackupTitle');
  String get everythingWillBeReplaced => _t('everythingWillBeReplaced');
  String get replaceMyData => _t('replaceMyData');
  String get restoreComplete => _t('restoreComplete');
  String get closeReopenHint => _t('closeReopenHint');
  String get ok => _t('ok');
  String get restoreFailed => _t('restoreFailed');
  String get couldNotExportProducts => _t('couldNotExportProducts');
  String get couldNotExportData => _t('couldNotExportData');
  String get phoneOnlyWarning => _t('phoneOnlyWarning');
  String get createBackupNow => _t('createBackupNow');
  String get exportProductsAsCsv => _t('exportProductsAsCsv');
  String get exportAllDataAsCsv => _t('exportAllDataAsCsv');
  String get savedBackups => _t('savedBackups');
  String get noBackupsYet => _t('noBackupsYet');
  String get createOneShareHint => _t('createOneShareHint');
  String get productsExportText => _t('productsExportText');
  String get shopDataExportText => _t('shopDataExportText');

  String backupCreated(int rows) => pick(
        'बैकअप बना — $rows पंक्तियां सहेजी गईं।',
        'Backup created — $rows rows saved.',
      );
  String madeAt(String when) => pick('$when को बनाया', 'Made $when');
  String rowCountsSummary(int products, int bills, int khataEntries) => pick(
        '$products सामान, $bills बिल, $khataEntries खाता प्रविष्टियां',
        '$products products, $bills bills, $khataEntries khata entries',
      );
  String kbSize(String kb) => '$kb KB';
  String backupShareText(String appName) =>
      pick('$appName का बैकअप', '$appName backup');

  // --- CSV import ---
  String get couldNotReadFile => _t('couldNotReadFile');
  String get sameNameWillUpdate => _t('sameNameWillUpdate');
  String get importLabel => _t('importLabel');
  String get importFailedPartway => _t('importFailedPartway');
  String get importProductsTitle => _t('importProductsTitle');
  String get expectedColumns => _t('expectedColumns');
  String get csvFormatHint => _t('csvFormatHint');
  String get chooseCsvFile => _t('chooseCsvFile');
  String get previewLabel => _t('previewLabel');

  String importProductsQuestion(int n) =>
      pick('$n सामान इम्पोर्ट करें?', 'Import $n products?');
  String productsImported(int n) =>
      pick('$n सामान इम्पोर्ट हुए।', '$n products imported.');
  String andMore(int n) => pick('...और $n', '...and $n more');
  String importProductsCount(int n) =>
      pick('$n सामान इम्पोर्ट करें', 'Import $n products');

  // --- Bill history ---
  String get billHistoryTitle => _t('billHistoryTitle');
  String get couldNotLoadBills => _t('couldNotLoadBills');
  String get repeat => _t('repeat');
  String get itemsLoadedIntoBill => _t('itemsLoadedIntoBill');

  String receivedChangeText(String received, String change) => pick(
        'मिला ₹$received · वापसी ₹$change',
        'Received ₹$received · Change ₹$change',
      );
  String dayLabel(int diffDays, String date) {
    if (diffDays == 0) return today;
    if (diffDays == 1) return yesterday;
    return date;
  }

  String paymentMethodLabel(String raw) => switch (raw) {
        'split' => splitPayment,
        'cash' => cash,
        'upi' => upi,
        'khata' => khata,
        _ => other,
      };

  // --- Store setup ---
  String get shopNameRequired => _t('shopNameRequired');
  String get ownerNameRequired => _t('ownerNameRequired');
  String get couldNotSaveShopDetails => _t('couldNotSaveShopDetails');
  String get addSampleProducts => _t('addSampleProducts');
  String get addSampleProductsHint => _t('addSampleProductsHint');

  static const _businessTypeKeys = {
    'Kirana Store': 'businessTypeKirana',
    'Grocery Store': 'businessTypeGrocery',
    'General Store': 'businessTypeGeneral',
    'Vegetable Shop': 'businessTypeVegetable',
    'Fruit Shop': 'businessTypeFruit',
    'Dairy': 'businessTypeDairy',
    'Dry Fruits': 'businessTypeDryFruits',
    'Sweet Shop': 'businessTypeSweet',
    'Hardware': 'businessTypeHardware',
    'Cloth Shop': 'businessTypeCloth',
    'Wholesale': 'businessTypeWholesale',
    'Other': 'businessTypeOther',
  };

  /// Business types are stored in English regardless of display language,
  /// same reasoning as [categoryLabel].
  String businessTypeLabel(String type) {
    final id = _businessTypeKeys[type];
    return id == null ? type : _t(id);
  }

  String get turnOffToSeeFullApp => _t('turnOffToSeeFullApp');
  String get biggerText => _t('biggerText');

  // --- Bill discount ---
  String get discount => _t('discount');
  String get addDiscount => _t('addDiscount');
  String get discountAmount => _t('discountAmount');
  String get removeDiscount => _t('removeDiscount');
  String get apply => _t('apply');

  // --- Reports: margin, hourly, comparison ---
  String get estimatedProfit => _t('estimatedProfit');
  String get estimatedProfitHint => _t('estimatedProfitHint');
  String get salesByHour => _t('salesByHour');
  String get vsLastPeriod => _t('vsLastPeriod');

  String marginOfRevenue(String percent) =>
      pick('$percent% मार्जिन', '$percent% margin');
  String unknownCostHint(String amount) => pick(
        '₹$amount की बिक्री या वापसी की लागत सेव नहीं है। यह रकम मार्जिन में शामिल नहीं है।',
        '₹$amount in sales or returns has no recorded cost and is excluded from the margin.',
      );
  // --- Supplier ledger ---
  String get supplierLedgerTitle => _t('supplierLedgerTitle');
  String get payAmount => _t('payAmount');
  String get paySupplier => _t('paySupplier');
  String get noTransactionsWithSupplier => _t('noTransactionsWithSupplier');
  String get invoiceLabel => _t('invoiceLabel');
  String get paymentLabel => _t('paymentLabel');
  String get amountPaidThen => _t('amountPaidThen');
  String get recordPayment => _t('recordPayment');

  // --- App lock ---
  String get enterPin => _t('enterPin');
  String get wrongPin => _t('wrongPin');
  String get unlockWithFingerprint => _t('unlockWithFingerprint');
  String get setPin => _t('setPin');
  String get changePin => _t('changePin');
  String get removeLock => _t('removeLock');
  String get confirmPin => _t('confirmPin');
  String get pinsDoNotMatch => _t('pinsDoNotMatch');
  String get enterA4DigitPin => _t('enterA4DigitPin');
  String get appLock => _t('appLock');
  String get appLockHint => _t('appLockHint');
  String get unlockWithBiometric => _t('unlockWithBiometric');
  String get pinSetNoResetHint => _t('pinSetNoResetHint');
  String get pinSaved => _t('pinSaved');
  String get lockRemoved => _t('lockRemoved');
  String get securitySection => _t('securitySection');

  // --- Barcode scanning ---
  String get scanBarcode => _t('scanBarcode');
  String get pointCameraAtBarcode => _t('pointCameraAtBarcode');
  String get productNotFoundForBarcode => _t('productNotFoundForBarcode');
  String get addProductWithThisBarcode => _t('addProductWithThisBarcode');
  String get cameraPermissionNeeded => _t('cameraPermissionNeeded');

  // --- Printing ---
  String get printOrShareReceipt => _t('printOrShareReceipt');
  String get shareLabel => _t('shareLabel');
  String get printLabel => _t('printLabel');
  String get printBarcodeLabel => _t('printBarcodeLabel');
  String get addBarcodeToPrintLabel => _t('addBarcodeToPrintLabel');

  // --- Notifications & reminders ---
  String get notificationsSection => _t('notificationsSection');
  String get lowStockAlerts => _t('lowStockAlerts');
  String get lowStockAlertsHint => _t('lowStockAlertsHint');
  String get khataReminder => _t('khataReminder');
  String get khataReminderHint => _t('khataReminderHint');
  String get backupReminder => _t('backupReminder');
  String get backupReminderHint => _t('backupReminderHint');

  String get lowStockNotifTitle => _t('lowStockNotifTitle');
  String lowStockNotifBody(int count) =>
      pick('$count चीज़ें कम स्टॉक में हैं।', '$count items are running low.');

  String get khataNotifTitle => _t('khataNotifTitle');
  String khataNotifBody(int count, String amount) => pick(
        '$count ग्राहकों पर ₹$amount बकाया है।',
        '$count customers owe a total of ₹$amount.',
      );

  String get backupNotifTitle => _t('backupNotifTitle');
  String get backupNotifBody => _t('backupNotifBody');

  // --- Bluetooth thermal printer ---
  String get printingSection => _t('printingSection');
  String get bluetoothPrinter => _t('bluetoothPrinter');
  String get bluetoothPrinterHint => _t('bluetoothPrinterHint');
  String get noPrinterSelected => _t('noPrinterSelected');
  String get pairBluetoothPrinterHint => _t('pairBluetoothPrinterHint');
  String get noPairedPrinters => _t('noPairedPrinters');
  String get couldNotLoadPairedPrinters => _t('couldNotLoadPairedPrinters');
  String get forgetPrinter => _t('forgetPrinter');
  String printerSaved(String name) =>
      pick('$name चुन लिया गया।', '$name selected.');
  String get printViaBluetooth => _t('printViaBluetooth');
  String get connectingToPrinter => _t('connectingToPrinter');
  String get printedSuccessfully => _t('printedSuccessfully');
  String get printerPrintFailed => _t('printerPrintFailed');
  String get noPrinterSetUp => _t('noPrinterSetUp');
  String get bluetoothPermissionNeeded => _t('bluetoothPermissionNeeded');

  // --- Customer corner: hand the phone to the customer for these ---
  String get customerCornerSection => _t('customerCornerSection');
  String get customerCorner => _t('customerCorner');
  String get customerCornerHint => _t('customerCornerHint');
  String get rateList => _t('rateList');
  String get rateListHint => _t('rateListHint');
  String get checkMyBalance => _t('checkMyBalance');
  String get checkMyBalanceHint => _t('checkMyBalanceHint');
  String get todaysOffer => _t('todaysOffer');
  String get todaysOfferHint => _t('todaysOfferHint');
  String get setTodaysOffer => _t('setTodaysOffer');
  String get todaysOfferPlaceholder => _t('todaysOfferPlaceholder');
  String get noOfferToday => _t('noOfferToday');
  String get enterYourPhoneNumber => _t('enterYourPhoneNumber');
  String get checkBalance => _t('checkBalance');
  String get noCustomerFoundForPhone => _t('noCustomerFoundForPhone');
  String get multipleCustomersFound => _t('multipleCustomersFound');
  String get yourBalance => _t('yourBalance');
  String get recentEntries => _t('recentEntries');
  String get backToCustomerCorner => _t('backToCustomerCorner');
  String get exitCustomerCorner => _t('exitCustomerCorner');

  // --- Home dashboard ---
  String get todaysSales => _t('todaysSales');
  String get khataDueTitle => _t('khataDueTitle');
  String get quickActions => _t('quickActions');
  String get noSalesYetToday => _t('noSalesYetToday');
  String get allSettledUp => _t('allSettledUp');
  String get lowStockBannerHint => _t('lowStockBannerHint');
  String get last7Days => _t('last7Days');
  String get recentActivity => _t('recentActivity');
  String get vsYesterday => _t('vsYesterday');
  String get lowStock => _t('lowStock');
  String get viewAll => _t('viewAll');
  String get noSalesThisWeek => _t('noSalesThisWeek');

  /// Short weekday label for the dashboard chart, Monday = 1.
  String weekdayShort(int weekday) {
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const hi = ['सोम', 'मंगल', 'बुध', 'गुरु', 'शुक्र', 'शनि', 'रवि'];
    return pick(hi[weekday - 1], en[weekday - 1]);
  }

  String customersOweCount(int n) =>
      pick('$n ग्राहकों पर बकाया', '$n customer${n == 1 ? '' : 's'} owe');

  String hourLabel(int hour) {
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final suffix = hour < 12 ? pick('पूर्वाह्न', 'AM') : pick('अपराह्न', 'PM');
    return '$h12 $suffix';
  }

  String fontScaleLabel(AppFontScale scale) => switch (scale) {
        AppFontScale.normal => normal,
        AppFontScale.large => large,
        AppFontScale.extraLarge => extraLarge,
      };

  List<({String title, String body})> get helpTopics => [
        (title: helpRupeesTitle, body: helpRupeesBody),
        (title: helpAddProductTitle, body: helpAddProductBody),
        (title: helpBillTitle, body: helpBillBody),
        (title: helpHoldTitle, body: helpHoldBody),
        (title: helpKhataTitle, body: helpKhataBody),
        (title: helpStockTitle, body: helpStockBody),
        (title: helpBackupTitle, body: helpBackupBody),
        (title: helpRestoreTitle, body: helpRestoreBody),
        (title: helpUnitsTitle, body: helpUnitsBody),
      ];

  String willStayDueToSupplier(String amount) => pick(
        '₹$amount आपूर्तिकर्ता को बकाया रहेगा',
        '₹$amount will stay due to the supplier',
      );
  String worksOutTo(String amount, String unitCode) => pick(
        '₹$amount प्रति $unitCode पड़ता है',
        'Works out to ₹$amount per $unitCode',
      );

  String pricePerUnit(String unitCode) =>
      pick('कीमत 1 $unitCode की है', 'Price is per 1 $unitCode');
  String purchasePricePer(String unitCode) => pick(
        '$unitCode के हिसाब से खरीद कीमत (वैकल्पिक)',
        'Purchase price per $unitCode (optional)',
      );
  String customUnitBaseUnits(String factor) =>
      pick('कस्टम - $factor बेस इकाइयां', 'Custom - $factor base units');

  String balanceWillChangeBy(String amount) => pick(
        'बैलेंस ₹$amount से बदल जाएगा।',
        'The balance will change by ₹$amount.',
      );
  String balanceAfterLabel(String amount) =>
      pick('बैलेंस ₹$amount', 'Balance ₹$amount');
  String fullBalance(String amount) =>
      pick('पूरा बैलेंस ₹$amount', 'Full balance ₹$amount');

  String itemAddedToBill(String name) =>
      pick('$name बिल में जोड़ा गया।', '$name added to the bill.');

  String itemsCount(int n) => pick('$n सामान', '$n item${n == 1 ? '' : 's'}');
  String heldStartNext(String name) => pick(
        '$name रोका गया। अगला बिल शुरू करें।',
        '$name held. Start the next bill.',
      );
  String heldAtTime(String label, String time) =>
      pick('$label  ·  $time पर रोका', '$label  ·  held at $time');
  String restoredMessage(String label) =>
      pick('$label वापस लाया गया।', '$label restored.');
  String discardTitle(String label) => pick('$label हटाएं?', 'Discard $label?');
  String returnTitle(String billNumber) =>
      pick('$billNumber की वापसी', 'Return $billNumber');
  String refundRecorded(String amount) =>
      pick('₹$amount की वापसी दर्ज हुई।', 'Refund ₹$amount recorded.');
  String billSaved(String id) =>
      pick('बिल सहेजा गया ($id)', 'Bill saved ($id)');
  String dueAmount(String amount) => pick('₹$amount बकाया', 'Due ₹$amount');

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
      'quickCalcHint': 'Quick calculator — no product needed',
      'favourites': 'Favourites',
      'recent': 'Recent',
      'goodMorning': 'Good morning',
      'goodAfternoon': 'Good afternoon',
      'goodEvening': 'Good evening',
      'heldBills': 'Held bills',
      'holdThisBill': 'Hold this bill',
      'nameThisHeldBill': 'Name this held bill',
      'heldBillHint': 'e.g. Blue shirt customer',
      'heldBillDefault': 'Held bill',
      'hold': 'Hold',
      'clearCartTitle': 'Clear the cart?',
      'clearCartBody': 'All items in this bill will be removed.',
      'addByAmount': 'Add by amount',
      'addByQuantity': 'Add by quantity',
      'amountCustomerWants': 'Amount the customer wants',
      'orEnterQuantity': 'Or enter quantity',
      'quantity': 'Quantity',
      'update': 'Update',
      'addItem': 'Add item',
      'payment': 'Payment',
      'addFirstItem': 'Add first item',
      'noCustomersYet': 'No customers yet. Add one from the Khata tab.',
      'cash': 'Cash',
      'upi': 'UPI',
      'cashReceived': 'Cash received',
      'chooseCustomer': 'Choose a customer',
      'khataAddsToBill': 'The bill amount is added to their khata.',
      'completeSale': 'Complete sale',
      'couldNotSaveBill': 'Could not save the bill. Nothing was changed.',
      'noBillsOnHold': 'No bills are on hold.',
      'replaceBillTitle': 'Replace the current bill?',
      'replaceBillBody': 'The items in your cart right now will be discarded.',
      'replace': 'Replace',
      'soldLabel': 'sold',
      'returnAll': 'Return all',
      'refund': 'Refund',
      'recordReturn': 'Record return',
      'couldNotSave': 'Could not save. Nothing was changed.',
      'discard': 'Discard',
      'heldItemsWillBeLost': 'The held items will be lost.',
      'quickCalculator': 'Quick calculator',
      'rate': 'Rate',
      'per': 'per',
      'unit': 'unit',
      'customerWants': 'Customer wants',
      'charge': 'CHARGE',
      'addToBillOneOffHint':
          'Adds a one-off item. Nothing is saved to your product list.',
      'nameThisItem': 'Name this item',
      'egLooseSugar': 'e.g. Loose sugar',
      'item': 'Item',
      'add': 'Add',
      'customer': 'Customer',
      'couldNotLoadKhata': 'Could not load khata.',
      'totalPending': 'Total pending',
      'newCustomer': 'New customer',
      'name': 'Name',
      'due': 'Due',
      'advance': 'Advance',
      'settled': 'Settled',
      'addCustomer': 'Add customer',
      'noTransactionsYet': 'No transactions yet.',
      'deleteEntryTitle': 'Delete this entry?',
      'pendingBalance': 'Pending balance',
      'advanceWithShop': 'Advance with shop',
      'totalCredit': 'Total credit',
      'totalReceived': 'Total received',
      'creditGiven': 'Credit given',
      'paymentReceived': 'Payment received',
      'giveCredit': 'Give credit',
      'received': 'Received',
      'sendReminder': 'Send reminder',
      'smsReminder': 'SMS',
      'noPhoneNumberSaved': 'No phone number saved for this customer.',
      'couldNotOpenSmsApp': 'Could not open the SMS app.',
      'amount': 'Amount',
      'noteOptional': 'Note (optional)',
      'ourShop': 'Our shop',
      'newLabel': 'New',
      'noMatches': 'No matches',
      'tryDifferentSpelling': 'Try a different name or spelling.',
      'couldNotSaveProduct': 'Could not save the product. Try again.',
      'editProduct': 'Edit product',
      'newProduct': 'New product',
      'productName': 'Product name',
      'nameRequired': 'Name is required',
      'sellingPrice': 'Selling price',
      'enterAPrice': 'Enter a price',
      'mustBeAboveZero': 'Must be above zero',
      'localNameOptional': 'Local name (optional)',
      'otherNamesOptional': 'Other names (optional)',
      'commaSeparatedHint': 'Comma separated. Search will match any of them.',
      'priceHistory': 'Price history',
      'stockPurchaseBarcode': 'Stock, purchase price, barcode',
      'trackStock': 'Track stock',
      'deductsAutomatically': 'Deducts automatically on every sale',
      'currentStock': 'Current stock',
      'lowStockAlert': 'Low stock alert',
      'barcodeOptional': 'Barcode (optional)',
      'saveProduct': 'Save product',
      'weightLabel': 'Weight',
      'volumeLabel': 'Volume',
      'countLabel': 'Count',
      'lengthLabel': 'Length',
      'noCategory': 'No category',
      'category': 'Category',
      'none': 'None',
      'perUnit': 'Per unit',
      'stock': 'Stock',
      'couldNotLoadStock': 'Could not load stock.',
      'noStockTrackingHint':
          'No product has stock tracking on.\nTurn it on while editing a product.',
      'allStockFine': 'All stock is fine',
      'low': 'Low',
      'record': 'Record',
      'stockIn': 'Stock in',
      'damaged': 'Damaged',
      'wastage': 'Wastage',
      'personalUse': 'Personal use',
      'returnMovement': 'Return',
      'stockCount': 'Stock count',
      'noStockTrackingOn': 'No product has stock tracking on.',
      'actual': 'Actual',
      'physicalStockCount': 'Physical stock count',
      'stockAdjustedFromCount': 'Stock adjusted from your count.',
      'couldNotSaveCount': 'Could not save the count.',
      'restockList': 'Restock list',
      'everythingWellStocked': 'Everything is well stocked.',
      'addSomethingElse': 'Add something else',
      'shareList': 'Share list',
      'addToList': 'Add to the list',
      'expiry': 'Expiry',
      'batch': 'Batch',
      'nothingExpiring': 'Nothing expiring in the next 90 days.',
      'expired': 'EXPIRED',
      'batchDetails': 'Batch details',
      'batchLabel': 'Batch label',
      'expenses': 'Expenses',
      'couldNotLoadExpenses': 'Could not load expenses.',
      'noExpensesYet': 'No expenses recorded yet.',
      'thisMonth': 'This month',
      'expense': 'Expense',
      'newExpense': 'New expense',
      'categoryTransport': 'Transport',
      'categoryElectricity': 'Electricity',
      'categoryRent': 'Rent',
      'categorySalary': 'Salary',
      'categoryMaintenance': 'Maintenance',
      'categoryTeaFood': 'Tea/Food',
      'categoryPurchase': 'Purchase',
      'categoryMiscellaneous': 'Miscellaneous',
      'purchases': 'Purchases',
      'suppliers': 'Suppliers',
      'supplier': 'Supplier',
      'purchase': 'Purchase',
      'noPurchasesYet': 'No purchases recorded yet.',
      'noSuppliersYet': 'No suppliers yet.',
      'paidLabel': 'paid',
      'companyOptional': 'Company (optional)',
      'newSupplier': 'New supplier',
      'chooseASupplier': 'Choose a supplier',
      'optional': 'Optional',
      'newPurchase': 'New purchase',
      'invoiceNumberOptional': 'Invoice number (optional)',
      'itemsLabel': 'Items',
      'noItemsYet': 'No items yet',
      'addWhatYouBought': 'Add what you bought.',
      'amountPaidNow': 'Amount paid now',
      'paidInFull': 'Paid in full',
      'allOnCredit': 'All on credit',
      'updatePurchasePrices': 'Update purchase prices',
      'recordsWhatEachItemCost':
          'Records what each item cost per its selling unit',
      'savePurchase': 'Save purchase',
      'noSuppliersAddFromList':
          'No suppliers yet. Add one from the Suppliers list.',
      'purchaseSavedStockUpdated': 'Purchase saved and stock updated.',
      'couldNotLoadSuppliers': 'Could not load suppliers.',
      'reports': 'Reports',
      'couldNotBuildReport': 'Could not build the report.',
      'customRange': 'Custom',
      'yesterday': 'Yesterday',
      'nothingRecordedInPeriod': 'Nothing recorded in this period.',
      'totalSales': 'Total sales',
      'payments': 'Payments',
      'salesMinusExpenses': 'Sales minus expenses',
      'notProfitHint': 'Not profit — purchase costs not included',
      'dailySales': 'Daily sales',
      'topProductsByRevenue': 'Top products by revenue',
      'expensesByCategory': 'Expenses by category',
      'other': 'Other',
      'cashClosing': 'Cash closing',
      'couldNotLoadTodaysFigures': "Could not load today's figures.",
      'cashClosingSaved': 'Cash closing saved.',
      'couldNotSaveClosing': 'Could not save the closing.',
      'openingCash': 'Opening cash',
      'cashSales': 'Cash sales',
      'cashExpenses': 'Cash expenses',
      'expectedInDrawer': 'Expected in drawer',
      'countTheDrawer': 'Count the drawer',
      'balanced': 'BALANCED',
      'shortLabel': 'SHORT',
      'extraLabel': 'EXTRA',
      'saveClosing': 'Save closing',
      'countDrawerAtDayEnd': 'Count the drawer at day end',
      'shopToolsSection': 'Shop tools',
      'billHistory': 'Bill history',
      'purchasesAndSuppliers': 'Purchases & suppliers',
      'checkShelvesHint': 'Check shelves against the app',
      'storeSection': 'Store',
      'appearanceSection': 'Appearance',
      'language': 'Language',
      'theme': 'Theme',
      'simpleMode': 'Simple Mode',
      'simpleModeHint': 'Large buttons, only the basics',
      'fontSize': 'Font size',
      'normal': 'Normal',
      'large': 'Large',
      'extraLarge': 'Extra large',
      'calculatorSection': 'Calculator',
      'customUnits': 'Custom units',
      'customUnitsHint': '1 carton = 24 packets',
      'rounding': 'Rounding',
      'keypadHaptics': 'Keypad haptics',
      'leftHandedKeypad': 'Left-handed keypad',
      'mirrorsBackspace': 'Mirrors the backspace column',
      'dataSection': 'Data',
      'backupAndData': 'Backup & data',
      'backupHint': 'Create, share and restore backups',
      'importProductsCsv': 'Import products from CSV',
      'aboutSection': 'About',
      'help': 'Help',
      'helpHint': 'How everything works, offline',
      'worksFullyOffline': 'Works fully offline',
      'noAccountNoServer':
          'No account, no server. All data stays on this phone.',
      'versionLabel': 'Version',
      'customUnitsTitle': 'Custom units',
      'defineUnitsHint': 'Define units your shop buys and sells in. '
          'For example 1 carton = 24 packets, or 1 bag = 50 kg. '
          'They then work everywhere a normal unit works.',
      'noCustomUnitsYet': 'No custom units yet',
      'newUnit': 'New unit',
      'unitName': 'Unit name',
      'contains': 'Contains',
      'ofUnit': 'of unit',
      'saveUnit': 'Save unit',
      'savedRestartHint': 'Saved. Restart the app to use it in pickers.',
      'priceHistoryTitle': 'Price history',
      'priceNotChangedYet': 'This price has not changed yet.',
      'helpRupeesTitle': 'Rupees to quantity',
      'helpRupeesBody':
          'Pick a product, or open the Quick calculator and type a rate. '
              'Enter what the customer is spending and the app shows how much to '
              'weigh out. Sugar at ₹70/kg, ₹15 asked for, means 214 g.\n\n'
              'The exact figure and what the rounded amount is really worth are '
              'both shown, so you can see if you are giving a little extra.',
      'helpAddProductTitle': 'Adding a product',
      'helpAddProductBody':
          'Products tab, then New. Only three things are required: a name, '
              'a price, and the unit that price is for. Everything else — local '
              'name, other names, stock, barcode — is optional and can be added '
              'later.\n\n'
              'Long-press any product in the list to edit it.',
      'helpBillTitle': 'Making a bill',
      'helpBillBody':
          'Bill tab, then Add item. You can enter either a rupee amount or '
              'a quantity, whichever the customer said.\n\n'
              'Swipe a row left to remove it, or tap it to change the quantity. '
              'Tap Payment when done, enter the cash received, and the change is '
              'shown in large type.',
      'helpHoldTitle': 'Holding a bill',
      'helpHoldBody':
          'If a customer goes back for one more thing, tap Hold this bill '
              'and give it a name. Start the next customer straight away. Open '
              'the pause icon at the top of the Bill tab to bring it back.\n\n'
              'Held bills survive closing the app.',
      'helpKhataTitle': 'Khata',
      'helpKhataBody':
          'Add a customer in the Khata tab. Their balance is worked out '
              'from every credit and payment, so it is always correct even if you '
              'edit or delete an entry.\n\n'
              'To sell on credit, choose Khata at payment and pick the customer. '
              'The amount goes onto their account automatically.',
      'helpStockTitle': 'Stock',
      'helpStockBody':
          'Turn on stock tracking while editing a product. Sales then '
              'deduct automatically, at the exact quantity — not rounded.\n\n'
              'Use Stock count to type what is physically on the shelf; any '
              'difference is recorded as an adjustment so you can see it later.',
      'helpBackupTitle': 'Backup — read this one',
      'helpBackupBody':
          'This app keeps everything on this phone. There is no server. '
              'If the phone is lost or wiped, the data goes with it.\n\n'
              'Go to More, then Backup, and tap Create backup. Then share it to '
              'yourself — email, cloud drive, anywhere off this phone. A backup '
              'sitting only on the same phone protects you from nothing.\n\n'
              'Do this weekly.',
      'helpRestoreTitle': 'Restoring a backup',
      'helpRestoreBody':
          'More, then Backup, then the restore arrow next to a saved '
              'backup. You are shown what is inside it and asked to confirm '
              'before anything is replaced.\n\n'
              'If a backup file is damaged or incomplete, the app refuses it and '
              'leaves your data untouched. Close and reopen the app after a '
              'restore.',
      'helpUnitsTitle': 'Units',
      'helpUnitsBody':
          'Weight, volume, count and length are all supported. The app will '
              'not convert kilograms into litres, because that depends on the '
              'product.\n\n'
              'To define your own — 1 carton = 24 packets, 1 bag = 50 kg — go to '
              'More, then Custom units. Restart the app afterwards.',
      'couldNotCreateBackup': 'Could not create the backup.',
      'restoreThisBackupTitle': 'Restore this backup?',
      'everythingWillBeReplaced':
          'Everything currently in the app will be replaced.',
      'replaceMyData': 'Replace my data',
      'restoreComplete': 'Restore complete',
      'closeReopenHint':
          'Please close and reopen the app to load the restored data.',
      'ok': 'OK',
      'restoreFailed': 'Restore failed. Your data was not changed.',
      'couldNotExportProducts': 'Could not export products.',
      'couldNotExportData': 'Could not export the data.',
      'phoneOnlyWarning': 'This app keeps everything on this phone only. '
          'If the phone is lost, so is the data — unless a '
          'backup is shared somewhere safe.',
      'createBackupNow': 'Create backup now',
      'exportProductsAsCsv': 'Export products as CSV',
      'exportAllDataAsCsv': 'Export all data as CSV',
      'savedBackups': 'Saved backups',
      'noBackupsYet': 'No backups yet',
      'createOneShareHint': 'Create one, then share it to keep it safe.',
      'productsExportText': 'Products export',
      'shopDataExportText': 'Shop data export',
      'couldNotReadFile': 'Could not read that file.',
      'sameNameWillUpdate': 'Products with the same name will be updated. '
          'Nothing already in your list is deleted.',
      'importLabel': 'Import',
      'importFailedPartway': 'Import failed partway. Check your list.',
      'importProductsTitle': 'Import products',
      'expectedColumns': 'Expected columns',
      'csvFormatHint': 'A header row is optional. Separate multiple aliases '
          'with a | character. Export your products first to see '
          'the exact format.',
      'chooseCsvFile': 'Choose a CSV file',
      'previewLabel': 'Preview',
      'billHistoryTitle': 'Bill history',
      'couldNotLoadBills': 'Could not load bills.',
      'repeat': 'Repeat',
      'itemsLoadedIntoBill': 'Items loaded into the bill at current prices.',
      'shopNameRequired': 'Shop name is required',
      'ownerNameRequired': 'Owner name is required',
      'couldNotSaveShopDetails': 'Could not save shop details. Try again.',
      'addSampleProducts': 'Add sample products',
      'addSampleProductsHint':
          'Sugar, rice, atta and more. Removable any time.',
      'businessTypeKirana': 'Kirana Store',
      'businessTypeGrocery': 'Grocery Store',
      'businessTypeGeneral': 'General Store',
      'businessTypeVegetable': 'Vegetable Shop',
      'businessTypeFruit': 'Fruit Shop',
      'businessTypeDairy': 'Dairy',
      'businessTypeDryFruits': 'Dry Fruits',
      'businessTypeSweet': 'Sweet Shop',
      'businessTypeHardware': 'Hardware',
      'businessTypeCloth': 'Cloth Shop',
      'businessTypeWholesale': 'Wholesale',
      'businessTypeOther': 'Other',
      'turnOffToSeeFullApp': 'Turn off to see the full app',
      'biggerText': 'Bigger text',
      'discount': 'Discount',
      'addDiscount': 'Add discount',
      'discountAmount': 'Discount amount',
      'removeDiscount': 'Remove discount',
      'apply': 'Apply',
      'estimatedProfit': 'Estimated profit',
      'estimatedProfitHint':
          "Based on each product's current purchase price — not exact, "
              "since cost at the time of sale isn't recorded.",
      'salesByHour': 'Sales by hour',
      'vsLastPeriod': 'vs last period',
      'supplierLedgerTitle': 'Supplier ledger',
      'payAmount': 'Pay amount',
      'paySupplier': 'Pay supplier',
      'noTransactionsWithSupplier': 'No transactions with this supplier yet.',
      'invoiceLabel': 'Invoice',
      'paymentLabel': 'Payment',
      'amountPaidThen': 'Paid at the time',
      'recordPayment': 'Record payment',
      'enterPin': 'Enter PIN',
      'wrongPin': 'Wrong PIN',
      'unlockWithFingerprint': 'Unlock with fingerprint',
      'setPin': 'Set a PIN',
      'changePin': 'Change PIN',
      'removeLock': 'Remove app lock',
      'confirmPin': 'Confirm PIN',
      'pinsDoNotMatch': "PINs don't match. Try again.",
      'enterA4DigitPin': 'Enter a 4-digit PIN',
      'appLock': 'App lock',
      'appLockHint': 'Ask for a PIN every time the app opens',
      'unlockWithBiometric': 'Also allow fingerprint/face unlock',
      'pinSetNoResetHint':
          "There's no PIN reset — remember it, or turn the lock off "
              'while you still can.',
      'pinSaved': 'PIN saved.',
      'lockRemoved': 'App lock removed.',
      'securitySection': 'Security',
      'scanBarcode': 'Scan barcode',
      'pointCameraAtBarcode': 'Point the camera at a barcode',
      'productNotFoundForBarcode': 'No product has this barcode yet.',
      'addProductWithThisBarcode': 'Add a product with this barcode',
      'cameraPermissionNeeded': 'Camera permission is needed to scan.',
      'notificationsSection': 'Notifications',
      'lowStockAlerts': 'Low stock alerts',
      'lowStockAlertsHint': 'Notify me once a day when items run low.',
      'khataReminder': 'Khata due reminder',
      'khataReminderHint': 'Notify me once a day about pending customer dues.',
      'backupReminder': 'Backup reminder',
      'backupReminderHint': 'Remind me if I haven\'t backed up in a week.',
      'lowStockNotifTitle': 'Stock running low',
      'khataNotifTitle': 'Khata dues pending',
      'backupNotifTitle': 'Backup reminder',
      'backupNotifBody':
          'It\'s been a while since your last backup. Back up your data to be safe.',
      'printingSection': 'Printing',
      'bluetoothPrinter': 'Bluetooth printer',
      'bluetoothPrinterHint': 'Pick the receipt printer to print bills on.',
      'noPrinterSelected': 'No printer selected',
      'pairBluetoothPrinterHint':
          'Pair the printer in your phone\'s Bluetooth settings first, then pick it below.',
      'noPairedPrinters': 'No paired Bluetooth printers found.',
      'couldNotLoadPairedPrinters': 'Could not load paired printers.',
      'forgetPrinter': 'Forget printer',
      'printViaBluetooth': 'Bluetooth print',
      'connectingToPrinter': 'Connecting to printer…',
      'printedSuccessfully': 'Printed successfully.',
      'printerPrintFailed':
          'Could not print. Check the printer is on and in range.',
      'noPrinterSetUp': 'No Bluetooth printer set up yet. Add one in Settings.',
      'bluetoothPermissionNeeded':
          'Bluetooth permission is needed to find printers. Please allow it and try again.',
      'customerCornerSection': 'Customer corner',
      'customerCorner': 'Customer corner',
      'customerCornerHint':
          'Hand the phone to a customer for these — nothing here can change your data.',
      'rateList': 'Price list',
      'rateListHint': 'Browse products and prices',
      'checkMyBalance': 'Check my balance',
      'checkMyBalanceHint': 'Look up khata balance by phone number',
      'todaysOffer': "Today's offer",
      'todaysOfferHint': 'Show a message to customers',
      'setTodaysOffer': "Set today's offer",
      'todaysOfferPlaceholder': 'e.g. 10% off on atta today',
      'noOfferToday': 'No offer set for today.',
      'enterYourPhoneNumber': 'Enter your phone number',
      'checkBalance': 'Check balance',
      'noCustomerFoundForPhone': 'No customer found with this phone number.',
      'multipleCustomersFound': 'More than one customer matched — pick one.',
      'yourBalance': 'Your balance',
      'recentEntries': 'Recent entries',
      'backToCustomerCorner': 'Back to customer corner',
      'exitCustomerCorner': 'Exit',
      'todaysSales': "Today's sales",
      'khataDueTitle': 'Khata due',
      'quickActions': 'Quick actions',
      'noSalesYetToday': 'No sales yet today',
      'allSettledUp': 'All settled up',
      'lowStockBannerHint': 'Tap to see what needs restocking',
      'last7Days': 'Last 7 days',
      'recentActivity': 'Recent activity',
      'vsYesterday': 'vs yesterday',
      'lowStock': 'Low stock',
      'viewAll': 'View all',
      'noSalesThisWeek': 'No sales recorded this week yet.',
      'printOrShareReceipt': 'Print or share receipt',
      'shareLabel': 'Share',
      'printLabel': 'Print',
      'printBarcodeLabel': 'Print barcode label',
      'addBarcodeToPrintLabel': 'Add a barcode first to print a label.',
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
      'quickCalcHint': 'त्वरित कैलकुलेटर — सामान चुनने की ज़रूरत नहीं',
      'favourites': 'पसंदीदा',
      'recent': 'हाल ही में',
      'goodMorning': 'सुप्रभात',
      'goodAfternoon': 'नमस्ते',
      'goodEvening': 'शुभ संध्या',
      'heldBills': 'रोके गए बिल',
      'holdThisBill': 'बिल को रोकें',
      'nameThisHeldBill': 'रोके गए बिल का नाम दें',
      'heldBillHint': 'जैसे: नीली कमीज़ वाला ग्राहक',
      'heldBillDefault': 'रोका गया बिल',
      'hold': 'रोकें',
      'clearCartTitle': 'कार्ट खाली करें?',
      'clearCartBody': 'इस बिल के सभी सामान हटा दिए जाएंगे।',
      'addByAmount': 'रकम से जोड़ें',
      'addByQuantity': 'मात्रा से जोड़ें',
      'amountCustomerWants': 'ग्राहक को कितनी रकम की चाहिए',
      'orEnterQuantity': 'या मात्रा डालें',
      'quantity': 'मात्रा',
      'update': 'अपडेट करें',
      'addItem': 'सामान जोड़ें',
      'payment': 'भुगतान',
      'addFirstItem': 'पहला सामान जोड़ें',
      'noCustomersYet': 'अभी कोई ग्राहक नहीं है। खाता टैब से एक जोड़ें।',
      'cash': 'नकद',
      'upi': 'यूपीआई',
      'cashReceived': 'मिली नकद रकम',
      'chooseCustomer': 'ग्राहक चुनें',
      'khataAddsToBill': 'बिल की रकम उनके खाते में जुड़ जाएगी।',
      'completeSale': 'बिक्री पूरी करें',
      'couldNotSaveBill': 'बिल सहेज नहीं सके। कुछ भी नहीं बदला।',
      'noBillsOnHold': 'कोई बिल रोका नहीं गया है।',
      'replaceBillTitle': 'मौजूदा बिल बदलें?',
      'replaceBillBody': 'अभी कार्ट में मौजूद सामान हटा दिया जाएगा।',
      'replace': 'बदलें',
      'soldLabel': 'बिका',
      'returnAll': 'सब वापस करें',
      'refund': 'वापसी रकम',
      'recordReturn': 'वापसी दर्ज करें',
      'couldNotSave': 'सहेज नहीं सके। कुछ भी नहीं बदला।',
      'discard': 'हटाएं',
      'heldItemsWillBeLost': 'रोका गया सामान खो जाएगा।',
      'quickCalculator': 'त्वरित कैलकुलेटर',
      'rate': 'भाव',
      'per': 'प्रति',
      'unit': 'इकाई',
      'customerWants': 'ग्राहक को चाहिए',
      'charge': 'लेना है',
      'addToBillOneOffHint':
          'एक बार का सामान जुड़ता है। सामान की सूची में कुछ नहीं जुड़ेगा।',
      'nameThisItem': 'इस सामान का नाम दें',
      'egLooseSugar': 'जैसे: खुली चीनी',
      'item': 'सामान',
      'add': 'जोड़ें',
      'customer': 'ग्राहक',
      'couldNotLoadKhata': 'खाता लोड नहीं हो सका।',
      'totalPending': 'कुल बकाया',
      'newCustomer': 'नया ग्राहक',
      'name': 'नाम',
      'due': 'बकाया',
      'advance': 'एडवांस',
      'settled': 'चुकता',
      'addCustomer': 'ग्राहक जोड़ें',
      'noTransactionsYet': 'अभी कोई लेन-देन नहीं है।',
      'deleteEntryTitle': 'यह प्रविष्टि हटाएं?',
      'pendingBalance': 'बकाया बैलेंस',
      'advanceWithShop': 'दुकान के पास एडवांस',
      'totalCredit': 'कुल उधार',
      'totalReceived': 'कुल प्राप्त',
      'creditGiven': 'उधार दिया',
      'paymentReceived': 'भुगतान मिला',
      'giveCredit': 'उधार दें',
      'received': 'मिला',
      'sendReminder': 'याद दिलाएं',
      'smsReminder': 'SMS',
      'noPhoneNumberSaved': 'इस ग्राहक का फ़ोन नंबर सेव नहीं है।',
      'couldNotOpenSmsApp': 'SMS ऐप नहीं खुल सका।',
      'amount': 'रकम',
      'noteOptional': 'टिप्पणी (वैकल्पिक)',
      'ourShop': 'हमारी दुकान',
      'newLabel': 'नया',
      'noMatches': 'कुछ नहीं मिला',
      'tryDifferentSpelling': 'अलग नाम या स्पेलिंग आज़माएं।',
      'couldNotSaveProduct': 'सामान सहेज नहीं सके। दोबारा कोशिश करें।',
      'editProduct': 'सामान बदलें',
      'newProduct': 'नया सामान',
      'productName': 'सामान का नाम',
      'nameRequired': 'नाम ज़रूरी है',
      'sellingPrice': 'बेचने की कीमत',
      'enterAPrice': 'कीमत डालें',
      'mustBeAboveZero': 'शून्य से ज़्यादा होना चाहिए',
      'localNameOptional': 'स्थानीय नाम (वैकल्पिक)',
      'otherNamesOptional': 'अन्य नाम (वैकल्पिक)',
      'commaSeparatedHint':
          'कॉमा से अलग करें। खोज इनमें से किसी से भी मिलान करेगी।',
      'priceHistory': 'कीमत का इतिहास',
      'stockPurchaseBarcode': 'स्टॉक, खरीद कीमत, बारकोड',
      'trackStock': 'स्टॉक ट्रैक करें',
      'deductsAutomatically': 'हर बिक्री पर अपने आप घट जाता है',
      'currentStock': 'मौजूदा स्टॉक',
      'lowStockAlert': 'कम स्टॉक की चेतावनी',
      'barcodeOptional': 'बारकोड (वैकल्पिक)',
      'saveProduct': 'सामान सहेजें',
      'weightLabel': 'वज़न',
      'volumeLabel': 'आयतन',
      'countLabel': 'गिनती',
      'lengthLabel': 'लंबाई',
      'noCategory': 'कोई श्रेणी नहीं',
      'category': 'श्रेणी',
      'none': 'कोई नहीं',
      'perUnit': 'प्रति इकाई',
      'stock': 'स्टॉक',
      'couldNotLoadStock': 'स्टॉक लोड नहीं हो सका।',
      'noStockTrackingHint':
          'किसी भी सामान में स्टॉक ट्रैकिंग चालू नहीं है।\nसामान बदलते समय इसे चालू करें।',
      'allStockFine': 'सारा स्टॉक ठीक है',
      'low': 'कम',
      'record': 'दर्ज करें',
      'stockIn': 'स्टॉक आया',
      'damaged': 'खराब हुआ',
      'wastage': 'बर्बाद हुआ',
      'personalUse': 'निजी इस्तेमाल',
      'returnMovement': 'वापसी',
      'stockCount': 'स्टॉक गिनती',
      'noStockTrackingOn': 'किसी सामान में स्टॉक ट्रैकिंग चालू नहीं है।',
      'actual': 'असली',
      'physicalStockCount': 'भौतिक स्टॉक गिनती',
      'stockAdjustedFromCount': 'आपकी गिनती से स्टॉक समायोजित हुआ।',
      'couldNotSaveCount': 'गिनती सहेज नहीं सके।',
      'restockList': 'फिर से मंगवाने की सूची',
      'everythingWellStocked': 'सब कुछ अच्छी तरह स्टॉक में है।',
      'addSomethingElse': 'कुछ और जोड़ें',
      'shareList': 'सूची शेयर करें',
      'addToList': 'सूची में जोड़ें',
      'expiry': 'एक्सपायरी',
      'batch': 'बैच',
      'nothingExpiring': 'अगले 90 दिनों में कुछ भी एक्सपायर नहीं हो रहा।',
      'expired': 'एक्सपायर हो गया',
      'batchDetails': 'बैच का विवरण',
      'batchLabel': 'बैच का नाम',
      'expenses': 'खर्चे',
      'couldNotLoadExpenses': 'खर्चे लोड नहीं हो सके।',
      'noExpensesYet': 'अभी कोई खर्चा दर्ज नहीं हुआ।',
      'thisMonth': 'इस महीने',
      'expense': 'खर्चा',
      'newExpense': 'नया खर्चा',
      'categoryTransport': 'यातायात',
      'categoryElectricity': 'बिजली',
      'categoryRent': 'किराया',
      'categorySalary': 'तनख्वाह',
      'categoryMaintenance': 'रखरखाव',
      'categoryTeaFood': 'चाय/खाना',
      'categoryPurchase': 'खरीद',
      'categoryMiscellaneous': 'अन्य',
      'purchases': 'खरीद',
      'suppliers': 'आपूर्तिकर्ता',
      'supplier': 'आपूर्तिकर्ता',
      'purchase': 'खरीद',
      'noPurchasesYet': 'अभी कोई खरीद दर्ज नहीं हुई।',
      'noSuppliersYet': 'अभी कोई आपूर्तिकर्ता नहीं है।',
      'paidLabel': 'चुकाया',
      'companyOptional': 'कंपनी (वैकल्पिक)',
      'newSupplier': 'नया आपूर्तिकर्ता',
      'chooseASupplier': 'आपूर्तिकर्ता चुनें',
      'optional': 'वैकल्पिक',
      'newPurchase': 'नई खरीद',
      'invoiceNumberOptional': 'इनवॉइस नंबर (वैकल्पिक)',
      'itemsLabel': 'सामान',
      'noItemsYet': 'अभी कोई सामान नहीं',
      'addWhatYouBought': 'जो खरीदा है वो जोड़ें।',
      'amountPaidNow': 'अभी चुकाई गई रकम',
      'paidInFull': 'पूरा चुकाया',
      'allOnCredit': 'पूरा उधार',
      'updatePurchasePrices': 'खरीद कीमत अपडेट करें',
      'recordsWhatEachItemCost':
          'हर सामान की बेचने वाली इकाई के हिसाब से लागत दर्ज होती है',
      'savePurchase': 'खरीद सहेजें',
      'noSuppliersAddFromList':
          'अभी कोई आपूर्तिकर्ता नहीं है। आपूर्तिकर्ता सूची से एक जोड़ें।',
      'purchaseSavedStockUpdated': 'खरीद सहेजी गई और स्टॉक अपडेट हुआ।',
      'couldNotLoadSuppliers': 'आपूर्तिकर्ता लोड नहीं हो सके।',
      'reports': 'रिपोर्ट',
      'couldNotBuildReport': 'रिपोर्ट नहीं बन सकी।',
      'customRange': 'कस्टम',
      'yesterday': 'कल',
      'nothingRecordedInPeriod': 'इस अवधि में कुछ भी दर्ज नहीं हुआ।',
      'totalSales': 'कुल बिक्री',
      'payments': 'भुगतान',
      'salesMinusExpenses': 'बिक्री घटा खर्चे',
      'notProfitHint': 'मुनाफ़ा नहीं — खरीद लागत शामिल नहीं है',
      'dailySales': 'रोज़ की बिक्री',
      'topProductsByRevenue': 'कमाई के हिसाब से टॉप सामान',
      'expensesByCategory': 'श्रेणी के हिसाब से खर्चे',
      'other': 'अन्य',
      'cashClosing': 'कैश क्लोजिंग',
      'couldNotLoadTodaysFigures': 'आज के आंकड़े लोड नहीं हो सके।',
      'cashClosingSaved': 'कैश क्लोजिंग सहेजी गई।',
      'couldNotSaveClosing': 'क्लोजिंग सहेज नहीं सके।',
      'openingCash': 'शुरुआती नकद',
      'cashSales': 'नकद बिक्री',
      'cashExpenses': 'नकद खर्चे',
      'expectedInDrawer': 'दराज़ में होने चाहिए',
      'countTheDrawer': 'दराज़ गिनें',
      'balanced': 'बराबर है',
      'shortLabel': 'कम है',
      'extraLabel': 'ज़्यादा है',
      'saveClosing': 'क्लोजिंग सहेजें',
      'countDrawerAtDayEnd': 'दिन के अंत में दराज़ गिनें',
      'shopToolsSection': 'दुकान के औज़ार',
      'billHistory': 'बिल इतिहास',
      'purchasesAndSuppliers': 'खरीद और आपूर्तिकर्ता',
      'checkShelvesHint': 'शेल्फ़ को ऐप से मिलाएं',
      'storeSection': 'दुकान',
      'appearanceSection': 'दिखावट',
      'language': 'भाषा',
      'theme': 'थीम',
      'simpleMode': 'सिंपल मोड',
      'simpleModeHint': 'बड़े बटन, सिर्फ़ ज़रूरी चीज़ें',
      'fontSize': 'फ़ॉन्ट साइज़',
      'normal': 'सामान्य',
      'large': 'बड़ा',
      'extraLarge': 'बहुत बड़ा',
      'calculatorSection': 'कैलकुलेटर',
      'customUnits': 'कस्टम इकाइयां',
      'customUnitsHint': '1 कार्टन = 24 पैकेट',
      'rounding': 'राउंडिंग',
      'keypadHaptics': 'कीपैड वाइब्रेशन',
      'leftHandedKeypad': 'बाएं हाथ का कीपैड',
      'mirrorsBackspace': 'बैकस्पेस कॉलम को पलट देता है',
      'dataSection': 'डेटा',
      'backupAndData': 'बैकअप और डेटा',
      'backupHint': 'बैकअप बनाएं, शेयर करें और वापस लाएं',
      'importProductsCsv': 'CSV से सामान इम्पोर्ट करें',
      'aboutSection': 'ऐप के बारे में',
      'help': 'मदद',
      'helpHint': 'सब कुछ कैसे काम करता है, बिना इंटरनेट',
      'worksFullyOffline': 'पूरी तरह बिना इंटरनेट चलता है',
      'noAccountNoServer':
          'कोई अकाउंट नहीं, कोई सर्वर नहीं। सारा डेटा इसी फ़ोन में रहता है।',
      'versionLabel': 'वर्शन',
      'customUnitsTitle': 'कस्टम इकाइयां',
      'defineUnitsHint': 'अपनी दुकान की खरीद-बिक्री की इकाइयां बनाएं। '
          'जैसे 1 कार्टन = 24 पैकेट, या 1 बोरी = 50 किलो। '
          'फिर ये हर जगह सामान्य इकाई की तरह काम करती हैं।',
      'noCustomUnitsYet': 'अभी कोई कस्टम इकाई नहीं है',
      'newUnit': 'नई इकाई',
      'unitName': 'इकाई का नाम',
      'contains': 'इसमें है',
      'ofUnit': 'किस इकाई की',
      'saveUnit': 'इकाई सहेजें',
      'savedRestartHint':
          'सहेजा गया। पिकर में इस्तेमाल करने के लिए ऐप को दोबारा शुरू करें।',
      'priceHistoryTitle': 'कीमत का इतिहास',
      'priceNotChangedYet': 'यह कीमत अभी तक नहीं बदली है।',
      'helpRupeesTitle': 'रुपये से मात्रा',
      'helpRupeesBody': 'एक सामान चुनें, या त्वरित कैलकुलेटर खोलकर भाव डालें। '
          'ग्राहक जितना खर्च करना चाहता है वो डालें, ऐप बताएगा कितना तौलना है। '
          'चीनी ₹70/किलो हो और ₹15 का माँगा जाए, तो 214 ग्राम बनता है।\n\n'
          'सही आंकड़ा और गोल की गई मात्रा असल में कितने की है, दोनों दिखते हैं, '
          'ताकि आप देख सकें कि थोड़ा ज़्यादा तो नहीं दे रहे।',
      'helpAddProductTitle': 'सामान जोड़ना',
      'helpAddProductBody':
          'सामान टैब, फिर नया। सिर्फ़ तीन चीज़ें ज़रूरी हैं: नाम, कीमत, '
              'और वो इकाई जिसकी कीमत है। बाकी सब — स्थानीय नाम, अन्य नाम, '
              'स्टॉक, बारकोड — वैकल्पिक है और बाद में जोड़ा जा सकता है।\n\n'
              'सूची में किसी भी सामान को दबाकर रखें उसे बदलने के लिए।',
      'helpBillTitle': 'बिल बनाना',
      'helpBillBody':
          'बिल टैब, फिर सामान जोड़ें। ग्राहक ने जो भी बताया हो — रुपये की रकम '
              'या मात्रा — दोनों में से कोई भी डाल सकते हैं।\n\n'
              'किसी पंक्ति को बाईं तरफ़ खिसकाकर हटाएं, या मात्रा बदलने के लिए उसे दबाएं। '
              'हो जाने पर भुगतान दबाएं, मिली नकद रकम डालें, और बचा हुआ पैसा बड़े अक्षरों में दिखेगा।',
      'helpHoldTitle': 'बिल को रोकना',
      'helpHoldBody':
          'अगर कोई ग्राहक एक और चीज़ के लिए वापस जाता है, तो बिल को रोकें दबाएं '
              'और उसे नाम दें। अगले ग्राहक को तुरंत शुरू करें। इसे वापस लाने के लिए '
              'बिल टैब के ऊपर पॉज़ आइकन खोलें।\n\n'
              'ऐप बंद करने पर भी रोके गए बिल बने रहते हैं।',
      'helpKhataTitle': 'खाता',
      'helpKhataBody':
          'खाता टैब में ग्राहक जोड़ें। उनका बैलेंस हर उधार और भुगतान से '
              'निकाला जाता है, इसलिए किसी प्रविष्टि को बदलने या हटाने पर भी यह '
              'हमेशा सही रहता है।\n\n'
              'उधार पर बेचने के लिए, भुगतान में खाता चुनें और ग्राहक चुनें। '
              'रकम अपने आप उनके खाते में जुड़ जाती है।',
      'helpStockTitle': 'स्टॉक',
      'helpStockBody':
          'सामान बदलते समय स्टॉक ट्रैकिंग चालू करें। बिक्री पर सटीक मात्रा '
              'में अपने आप घट जाता है — गोल नहीं किया जाता।\n\n'
              'शेल्फ़ पर असल में जो है वो डालने के लिए स्टॉक गिनती इस्तेमाल करें; '
              'कोई भी फ़र्क़ समायोजन के रूप में दर्ज हो जाता है ताकि बाद में देख सकें।',
      'helpBackupTitle': 'बैकअप — यह ज़रूर पढ़ें',
      'helpBackupBody': 'यह ऐप सब कुछ इसी फ़ोन में रखता है। कोई सर्वर नहीं है। '
          'अगर फ़ोन खो जाए या मिट जाए, तो डेटा भी उसी के साथ चला जाता है।\n\n'
          'और, फिर बैकअप, और बैकअप बनाएं दबाएं। फिर इसे अपने आप को शेयर करें — '
          'ईमेल, क्लाउड ड्राइव, इस फ़ोन के अलावा कहीं भी। सिर्फ़ इसी फ़ोन में पड़ा '
          'बैकअप आपको कुछ नहीं बचाता।\n\n'
          'यह हर हफ़्ते करें।',
      'helpRestoreTitle': 'बैकअप वापस लाना',
      'helpRestoreBody':
          'और, फिर बैकअप, फिर किसी सहेजे गए बैकअप के बगल का वापसी तीर। '
              'आपको दिखाया जाता है कि उसमें क्या है और कुछ भी बदलने से पहले '
              'पुष्टि माँगी जाती है।\n\n'
              'अगर बैकअप फ़ाइल खराब या अधूरी है, तो ऐप उसे मना कर देता है और '
              'आपका डेटा नहीं छूता। वापस लाने के बाद ऐप बंद करके दोबारा खोलें।',
      'helpUnitsTitle': 'इकाइयां',
      'helpUnitsBody':
          'वज़न, आयतन, गिनती और लंबाई — सब समर्थित हैं। ऐप किलोग्राम को '
              'लीटर में नहीं बदलेगा, क्योंकि यह सामान पर निर्भर करता है।\n\n'
              'अपनी खुद की बनाने के लिए — 1 कार्टन = 24 पैकेट, 1 बोरी = 50 किलो — '
              'और, फिर कस्टम इकाइयां में जाएं। बाद में ऐप को दोबारा शुरू करें।',
      'couldNotCreateBackup': 'बैकअप नहीं बन सका।',
      'restoreThisBackupTitle': 'यह बैकअप वापस लाएं?',
      'everythingWillBeReplaced': 'ऐप में अभी जो कुछ भी है वो बदल दिया जाएगा।',
      'replaceMyData': 'मेरा डेटा बदलें',
      'restoreComplete': 'वापसी पूरी हुई',
      'closeReopenHint':
          'वापस लाया गया डेटा लोड करने के लिए ऐप बंद करके दोबारा खोलें।',
      'ok': 'ठीक है',
      'restoreFailed': 'वापसी नहीं हो सकी। आपका डेटा नहीं बदला।',
      'couldNotExportProducts': 'सामान एक्सपोर्ट नहीं हो सके।',
      'couldNotExportData': 'डेटा एक्सपोर्ट नहीं हो सका।',
      'phoneOnlyWarning': 'यह ऐप सब कुछ सिर्फ़ इसी फ़ोन में रखता है। '
          'अगर फ़ोन खो जाए, तो डेटा भी खो जाएगा — जब तक कि बैकअप कहीं '
          'सुरक्षित जगह शेयर न किया गया हो।',
      'createBackupNow': 'अभी बैकअप बनाएं',
      'exportProductsAsCsv': 'सामान को CSV के रूप में एक्सपोर्ट करें',
      'exportAllDataAsCsv': 'सारा डेटा CSV के रूप में एक्सपोर्ट करें',
      'savedBackups': 'सहेजे गए बैकअप',
      'noBackupsYet': 'अभी कोई बैकअप नहीं',
      'createOneShareHint': 'एक बनाएं, फिर सुरक्षित रखने के लिए उसे शेयर करें।',
      'productsExportText': 'सामान एक्सपोर्ट',
      'shopDataExportText': 'दुकान डेटा एक्सपोर्ट',
      'couldNotReadFile': 'वह फ़ाइल पढ़ी नहीं जा सकी।',
      'sameNameWillUpdate':
          'एक जैसे नाम वाला सामान अपडेट हो जाएगा। आपकी सूची में मौजूद कुछ भी नहीं हटाया जाएगा।',
      'importLabel': 'इम्पोर्ट करें',
      'importFailedPartway': 'इम्पोर्ट बीच में रुक गया। अपनी सूची जांचें।',
      'importProductsTitle': 'सामान इम्पोर्ट करें',
      'expectedColumns': 'ज़रूरी कॉलम',
      'csvFormatHint':
          'हेडर पंक्ति वैकल्पिक है। कई अन्य नामों को | से अलग करें। सही फ़ॉर्मेट देखने के लिए पहले अपना सामान एक्सपोर्ट करें।',
      'chooseCsvFile': 'CSV फ़ाइल चुनें',
      'previewLabel': 'पूर्वावलोकन',
      'billHistoryTitle': 'बिल इतिहास',
      'couldNotLoadBills': 'बिल लोड नहीं हो सके।',
      'repeat': 'दोहराएं',
      'itemsLoadedIntoBill': 'मौजूदा कीमतों पर सामान बिल में जुड़ गया।',
      'shopNameRequired': 'दुकान का नाम ज़रूरी है',
      'ownerNameRequired': 'मालिक का नाम ज़रूरी है',
      'couldNotSaveShopDetails':
          'दुकान की जानकारी सहेज नहीं सके। दोबारा कोशिश करें।',
      'addSampleProducts': 'नमूना सामान जोड़ें',
      'addSampleProductsHint':
          'चीनी, चावल, आटा और भी बहुत कुछ। कभी भी हटाया जा सकता है।',
      'businessTypeKirana': 'किराना स्टोर',
      'businessTypeGrocery': 'ग्रोसरी स्टोर',
      'businessTypeGeneral': 'जनरल स्टोर',
      'businessTypeVegetable': 'सब्ज़ी की दुकान',
      'businessTypeFruit': 'फल की दुकान',
      'businessTypeDairy': 'डेयरी',
      'businessTypeDryFruits': 'सूखे मेवे',
      'businessTypeSweet': 'मिठाई की दुकान',
      'businessTypeHardware': 'हार्डवेयर',
      'businessTypeCloth': 'कपड़े की दुकान',
      'businessTypeWholesale': 'थोक व्यापार',
      'businessTypeOther': 'अन्य',
      'turnOffToSeeFullApp': 'पूरा ऐप देखने के लिए इसे बंद करें',
      'biggerText': 'बड़ा टेक्स्ट',
      'discount': 'छूट',
      'addDiscount': 'छूट जोड़ें',
      'discountAmount': 'छूट की रकम',
      'removeDiscount': 'छूट हटाएं',
      'apply': 'लागू करें',
      'estimatedProfit': 'अनुमानित मुनाफ़ा',
      'estimatedProfitHint':
          'हर सामान की मौजूदा खरीद कीमत के आधार पर — सटीक नहीं, क्योंकि बिक्री के समय की लागत दर्ज नहीं होती।',
      'salesByHour': 'घंटे के हिसाब से बिक्री',
      'vsLastPeriod': 'पिछली अवधि की तुलना में',
      'supplierLedgerTitle': 'आपूर्तिकर्ता खाता',
      'payAmount': 'भुगतान रकम',
      'paySupplier': 'आपूर्तिकर्ता को भुगतान करें',
      'noTransactionsWithSupplier':
          'इस आपूर्तिकर्ता के साथ अभी कोई लेन-देन नहीं है।',
      'invoiceLabel': 'इनवॉइस',
      'paymentLabel': 'भुगतान',
      'amountPaidThen': 'उस समय चुकाया गया',
      'recordPayment': 'भुगतान दर्ज करें',
      'enterPin': 'पिन डालें',
      'wrongPin': 'गलत पिन',
      'unlockWithFingerprint': 'फ़िंगरप्रिंट से खोलें',
      'setPin': 'पिन सेट करें',
      'changePin': 'पिन बदलें',
      'removeLock': 'ऐप लॉक हटाएं',
      'confirmPin': 'पिन की पुष्टि करें',
      'pinsDoNotMatch': 'पिन मेल नहीं खाते। दोबारा कोशिश करें।',
      'enterA4DigitPin': '4 अंकों का पिन डालें',
      'appLock': 'ऐप लॉक',
      'appLockHint': 'हर बार ऐप खोलने पर पिन माँगें',
      'unlockWithBiometric': 'फ़िंगरप्रिंट/फेस से भी खोलने दें',
      'pinSetNoResetHint':
          'पिन रीसेट करने का कोई तरीका नहीं है — इसे याद रखें, या अभी जब मौका है तब लॉक बंद कर दें।',
      'pinSaved': 'पिन सहेजा गया।',
      'lockRemoved': 'ऐप लॉक हटाया गया।',
      'securitySection': 'सुरक्षा',
      'scanBarcode': 'बारकोड स्कैन करें',
      'pointCameraAtBarcode': 'कैमरे को बारकोड पर रखें',
      'productNotFoundForBarcode': 'इस बारकोड का अभी कोई सामान नहीं है।',
      'addProductWithThisBarcode': 'इस बारकोड से नया सामान जोड़ें',
      'cameraPermissionNeeded': 'स्कैन करने के लिए कैमरे की अनुमति चाहिए।',
      'notificationsSection': 'नोटिफिकेशन',
      'lowStockAlerts': 'कम स्टॉक अलर्ट',
      'lowStockAlertsHint':
          'जब चीज़ें कम स्टॉक में हों तो दिन में एक बार बताएं।',
      'khataReminder': 'खाता बकाया रिमाइंडर',
      'khataReminderHint':
          'ग्राहकों के बकाया के बारे में दिन में एक बार बताएं।',
      'backupReminder': 'बैकअप रिमाइंडर',
      'backupReminderHint': 'अगर एक हफ्ते से बैकअप नहीं लिया तो याद दिलाएं।',
      'lowStockNotifTitle': 'स्टॉक कम हो रहा है',
      'khataNotifTitle': 'खाता बकाया है',
      'backupNotifTitle': 'बैकअप रिमाइंडर',
      'backupNotifBody':
          'आपने काफी समय से बैकअप नहीं लिया है। सुरक्षित रहने के लिए अपना डेटा बैकअप करें।',
      'printingSection': 'प्रिंटिंग',
      'bluetoothPrinter': 'ब्लूटूथ प्रिंटर',
      'bluetoothPrinterHint': 'बिल प्रिंट करने के लिए रसीद प्रिंटर चुनें।',
      'noPrinterSelected': 'कोई प्रिंटर चुना नहीं गया',
      'pairBluetoothPrinterHint':
          'पहले अपने फ़ोन की ब्लूटूथ सेटिंग में प्रिंटर पेयर करें, फिर नीचे से चुनें।',
      'noPairedPrinters': 'कोई पेयर किया हुआ ब्लूटूथ प्रिंटर नहीं मिला।',
      'couldNotLoadPairedPrinters': 'पेयर किए प्रिंटर लोड नहीं हो सके।',
      'forgetPrinter': 'प्रिंटर हटाएं',
      'printViaBluetooth': 'ब्लूटूथ प्रिंट',
      'connectingToPrinter': 'प्रिंटर से जुड़ रहे हैं…',
      'printedSuccessfully': 'सफलतापूर्वक प्रिंट हो गया।',
      'printerPrintFailed':
          'प्रिंट नहीं हो सका। प्रिंटर चालू और पास में है यह जांचें।',
      'noPrinterSetUp':
          'अभी तक कोई ब्लूटूथ प्रिंटर सेट नहीं है। सेटिंग्स में जोड़ें।',
      'bluetoothPermissionNeeded':
          'प्रिंटर खोजने के लिए ब्लूटूथ अनुमति चाहिए। कृपया अनुमति दें और फिर से कोशिश करें।',
      'customerCornerSection': 'ग्राहक कॉर्नर',
      'customerCorner': 'ग्राहक कॉर्नर',
      'customerCornerHint':
          'फ़ोन ग्राहक को दें — यहां कुछ भी आपका डेटा नहीं बदल सकता।',
      'rateList': 'रेट लिस्ट',
      'rateListHint': 'सामान और कीमतें देखें',
      'checkMyBalance': 'मेरा बैलेंस चेक करें',
      'checkMyBalanceHint': 'फ़ोन नंबर से खाता बैलेंस देखें',
      'todaysOffer': 'आज का ऑफर',
      'todaysOfferHint': 'ग्राहकों को एक संदेश दिखाएं',
      'setTodaysOffer': 'आज का ऑफर सेट करें',
      'todaysOfferPlaceholder': 'जैसे: आज आटे पर 10% छूट',
      'noOfferToday': 'आज कोई ऑफर सेट नहीं है।',
      'enterYourPhoneNumber': 'अपना फ़ोन नंबर डालें',
      'checkBalance': 'बैलेंस चेक करें',
      'noCustomerFoundForPhone': 'इस फ़ोन नंबर से कोई ग्राहक नहीं मिला।',
      'multipleCustomersFound': 'एक से ज़्यादा ग्राहक मिले — एक चुनें।',
      'yourBalance': 'आपका बैलेंस',
      'recentEntries': 'हाल की प्रविष्टियां',
      'backToCustomerCorner': 'ग्राहक कॉर्नर पर वापस जाएं',
      'exitCustomerCorner': 'बाहर निकलें',
      'todaysSales': 'आज की बिक्री',
      'khataDueTitle': 'खाता बकाया',
      'quickActions': 'त्वरित कार्य',
      'noSalesYetToday': 'आज अभी तक कोई बिक्री नहीं',
      'allSettledUp': 'सब कुछ चुकता है',
      'lowStockBannerHint': 'क्या मंगवाना है यह देखने के लिए टैप करें',
      'last7Days': 'पिछले 7 दिन',
      'recentActivity': 'हाल की गतिविधि',
      'vsYesterday': 'कल के मुकाबले',
      'lowStock': 'कम स्टॉक',
      'viewAll': 'सभी देखें',
      'noSalesThisWeek': 'इस हफ्ते अभी तक कोई बिक्री दर्ज नहीं हुई।',
      'printOrShareReceipt': 'रसीद प्रिंट या शेयर करें',
      'shareLabel': 'शेयर करें',
      'printLabel': 'प्रिंट करें',
      'printBarcodeLabel': 'बारकोड लेबल प्रिंट करें',
      'addBarcodeToPrintLabel': 'लेबल प्रिंट करने के लिए पहले बारकोड जोड़ें।',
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
