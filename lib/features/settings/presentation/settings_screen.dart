import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../backup/presentation/backup_screen.dart';
import '../../backup/presentation/csv_import_screen.dart';
import '../../purchases/presentation/purchases_screen.dart';
import '../../billing/presentation/bill_history_screen.dart';
import '../../calculator/domain/rounding_service.dart';
import '../../expenses/presentation/expenses_screen.dart';
import '../../inventory/presentation/inventory_tools_screens.dart';
import '../../inventory/presentation/stock_screen.dart';
import 'tools_screens.dart';
import '../../reports/presentation/cash_closing_screen.dart';
import '../../reports/presentation/reports_screen.dart';
import '../../customer_corner/presentation/customer_corner_screen.dart';
import '../../security/presentation/set_pin_screen.dart';
import '../../billing/presentation/upi_qr.dart';
import 'printer_settings_screen.dart';

/// Only settings that are wired to real behaviour appear here. Sections from
/// the full spec (Billing, Inventory, Notifications, Security, Backup) arrive
/// with the features they configure — an inert toggle is worse than no toggle.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final prefs = ref.watch(preferencesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.more),
        automaticallyImplyLeading: !embedded,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            _Section(title: s.customerCornerSection),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: ListTile(
                leading: const Icon(Icons.storefront_outlined),
                title: Text(s.customerCorner),
                subtitle: Text(s.customerCornerHint),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CustomerCornerScreen(),
                  ),
                ),
              ),
            ),
            _Section(title: s.shopToolsSection),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: Text(s.billHistory),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const BillHistoryScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.inventory_outlined),
                    title: Text(s.stock),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const StockScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.local_shipping_outlined),
                    title: Text(s.purchasesAndSuppliers),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PurchasesScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.fact_check_outlined),
                    title: Text(s.stockCount),
                    subtitle: Text(s.checkShelvesHint),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const StockCountScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.playlist_add_check_outlined),
                    title: Text(s.restockList),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const RestockListScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.event_busy_outlined),
                    title: Text(s.expiry),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ExpiryScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.insights_outlined),
                    title: Text(s.reports),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ReportsScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.point_of_sale_outlined),
                    title: Text(s.cashClosing),
                    subtitle: Text(s.countDrawerAtDayEnd),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CashClosingScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.account_balance_wallet_outlined),
                    title: Text(s.expenses),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ExpensesScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _Section(title: s.storeSection),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.storefront_outlined),
                    title: Text(prefs.shopName ?? '—'),
                    subtitle: Text(prefs.businessType ?? ''),
                  ),
                  if (prefs.ownerName != null)
                    ListTile(
                      leading: const Icon(Icons.person_outline),
                      title: Text(prefs.ownerName!),
                      subtitle: Text(prefs.shopPhone ?? ''),
                    ),
                ],
              ),
            ),
            _Section(title: s.appearanceSection),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.language),
                    title: Text(s.language),
                    subtitle: Text(
                      AppStrings.languageNames[settings.locale.languageCode] ??
                          '—',
                    ),
                    onTap: () => _pickLanguage(context, ref),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.brightness_6_outlined),
                    title: Text(s.theme),
                    trailing: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_outlined),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto_outlined),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_outlined),
                        ),
                      ],
                      selected: {settings.themeMode},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) =>
                          controller.setThemeMode(v.first),
                    ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.accessibility_new),
                    title: Text(s.simpleMode),
                    subtitle: Text(s.simpleModeHint),
                    value: settings.simpleMode,
                    onChanged: controller.setSimpleMode,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.format_size),
                    title: Text(s.fontSize),
                    subtitle: Text(
                      switch (settings.fontScale) {
                        AppFontScale.normal => s.normal,
                        AppFontScale.large => s.large,
                        AppFontScale.extraLarge => s.extraLarge,
                      },
                    ),
                    onTap: () => controller.setFontScale(
                      AppFontScale.values[(settings.fontScale.index + 1) %
                          AppFontScale.values.length],
                    ),
                  ),
                ],
              ),
            ),
            _Section(title: s.securitySection),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.lock_outline),
                    title: Text(s.appLock),
                    subtitle: Text(s.appLockHint),
                    value: settings.appLockEnabled,
                    onChanged: (v) => _toggleAppLock(context, ref, v),
                  ),
                  if (settings.appLockEnabled) ...[
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.fingerprint),
                      title: Text(s.unlockWithBiometric),
                      value: settings.biometricEnabled,
                      onChanged: (v) => controller.setBiometricEnabled(v),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.password_outlined),
                      title: Text(s.changePin),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SetPinScreen(),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            _Section(title: s.notificationsSection),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.inventory_2_outlined),
                    title: Text(s.lowStockAlerts),
                    subtitle: Text(s.lowStockAlertsHint),
                    value: settings.lowStockAlertsEnabled,
                    onChanged: controller.setLowStockAlertsEnabled,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.receipt_long_outlined),
                    title: Text(s.khataReminder),
                    subtitle: Text(s.khataReminderHint),
                    value: settings.khataReminderEnabled,
                    onChanged: controller.setKhataReminderEnabled,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.event_busy_outlined),
                    title: Text(s.expiryAlerts),
                    subtitle: Text(s.expiryAlertsHint),
                    value: settings.expiryAlertsEnabled,
                    onChanged: controller.setExpiryAlertsEnabled,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.backup_outlined),
                    title: Text(s.backupReminder),
                    subtitle: Text(s.backupReminderHint),
                    value: settings.backupReminderEnabled,
                    onChanged: controller.setBackupReminderEnabled,
                  ),
                ],
              ),
            ),
            AppListRow(
              icon: Icons.qr_code_2,
              title: s.shopUpiId,
              subtitle: ref.watch(preferencesProvider).upiId ?? '',
              onTap: () async {
                if (await editUpiId(context, ref.read(preferencesProvider)) !=
                        null &&
                    context.mounted) {
                  ref.invalidate(settingsProvider);
                }
              },
            ),
            _Section(title: s.printingSection),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: ListTile(
                leading: const Icon(Icons.print_outlined),
                title: Text(s.bluetoothPrinter),
                subtitle: Text(
                  prefs.thermalPrinterName ?? s.noPrinterSelected,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PrinterSettingsScreen(),
                  ),
                ),
              ),
            ),
            _Section(title: s.calculatorSection),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.straighten),
                    title: Text(s.customUnits),
                    subtitle: Text(s.customUnitsHint),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CustomUnitScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.tune),
                    title: Text(s.rounding),
                    subtitle: Text(_roundingLabel(s, settings.rounding)),
                    onTap: () => _pickRounding(context, ref),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.vibration),
                    title: Text(s.keypadHaptics),
                    value: settings.haptics,
                    onChanged: controller.setHaptics,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.back_hand_outlined),
                    title: Text(s.leftHandedKeypad),
                    subtitle: Text(s.mirrorsBackspace),
                    value: settings.leftHanded,
                    onChanged: controller.setLeftHanded,
                  ),
                ],
              ),
            ),
            _Section(title: s.dataSection),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.backup_outlined),
                    title: Text(s.backupAndData),
                    subtitle: Text(s.backupHint),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const BackupScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.upload_file_outlined),
                    title: Text(s.importProductsCsv),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CsvImportScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _Section(title: s.aboutSection),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                children: [
                  ListTile(
                    leading: Image.asset(
                      'assets/branding/app_logo.png',
                      width: 34,
                      height: 34,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.info_outline),
                    ),
                    title: Text(s.appName),
                    subtitle: Text(s.appVersion('0.1.0')),
                    isThreeLine: true,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.help_outline),
                    title: Text(s.help),
                    subtitle: Text(s.helpHint),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HelpScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.wifi_off_outlined),
                    title: Text(s.worksFullyOffline),
                    subtitle: Text(s.noAccountNoServer),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleAppLock(
    BuildContext context,
    WidgetRef ref,
    bool enable,
  ) async {
    if (enable) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const SetPinScreen()),
      );
      return;
    }

    final s = context.s;
    await ref.read(preferencesProvider).setPinHash(null);
    await ref.read(settingsProvider.notifier).setAppLockEnabled(false);
    await ref.read(settingsProvider.notifier).setBiometricEnabled(false);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.lockRemoved)),
    );
  }

  Future<void> _pickLanguage(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(settingsProvider.notifier);
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final entry in AppStrings.languageNames.entries)
              ListTile(
                title: Text(entry.value),
                onTap: () {
                  controller.setLanguage(entry.key);
                  Navigator.pop(sheetContext);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickRounding(BuildContext context, WidgetRef ref) async {
    final s = context.s;
    final controller = ref.read(settingsProvider.notifier);
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final mode in RoundingMode.values)
              ListTile(
                title: Text(_roundingLabel(s, mode)),
                onTap: () {
                  controller.setRounding(mode);
                  Navigator.pop(sheetContext);
                },
              ),
          ],
        ),
      ),
    );
  }

  /// [RoundingMode.label] lives in the domain layer and stays English;
  /// translated here at the UI edge instead.
  String _roundingLabel(AppStrings s, RoundingMode mode) => switch (mode) {
        RoundingMode.exact => s.exact,
        RoundingMode.nearest1 => s.nearest(1),
        RoundingMode.nearest5 => s.nearest(5),
        RoundingMode.nearest10 => s.nearest(10),
        RoundingMode.nearest25 => s.nearest(25),
        RoundingMode.nearest50 => s.nearest(50),
      };
}

class _Section extends StatelessWidget {
  const _Section({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => SectionHeader(
        title: title,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xs,
          AppSpacing.xl,
          AppSpacing.xs,
          AppSpacing.sm,
        ),
      );
}
