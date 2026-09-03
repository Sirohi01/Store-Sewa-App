import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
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
            const _Section(title: 'Shop tools'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: const Text('Bill history'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const BillHistoryScreen(),),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.inventory_outlined),
                    title: const Text('Stock'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const StockScreen(),),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.local_shipping_outlined),
                    title: const Text('Purchases & suppliers'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const PurchasesScreen(),),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.fact_check_outlined),
                    title: const Text('Stock count'),
                    subtitle: const Text('Check shelves against the app'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const StockCountScreen(),),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.playlist_add_check_outlined),
                    title: const Text('Restock list'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const RestockListScreen(),),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.event_busy_outlined),
                    title: const Text('Expiry'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const ExpiryScreen(),),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.insights_outlined),
                    title: const Text('Reports'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const ReportsScreen(),),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.point_of_sale_outlined),
                    title: const Text('Cash closing'),
                    subtitle: const Text('Count the drawer at day end'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const CashClosingScreen(),),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.account_balance_wallet_outlined),
                    title: const Text('Expenses'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const ExpensesScreen(),),
                    ),
                  ),
                ],
              ),
            ),

            const _Section(title: 'Store'),
            Card(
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

            const _Section(title: 'Appearance'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.language),
                    title: const Text('Language'),
                    subtitle: Text(
                      AppStrings.languageNames[
                              settings.locale.scriptCode == 'Latn'
                                  ? 'hi_Latn'
                                  : settings.locale.languageCode] ??
                          '—',
                    ),
                    onTap: () => _pickLanguage(context, ref),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.brightness_6_outlined),
                    title: const Text('Theme'),
                    trailing: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_outlined),),
                        ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto_outlined),),
                        ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_outlined),),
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
                    title: const Text('Simple Mode'),
                    subtitle:
                        const Text('Large buttons, only the basics'),
                    value: settings.simpleMode,
                    onChanged: controller.setSimpleMode,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.format_size),
                    title: const Text('Font size'),
                    subtitle: Text(switch (settings.fontScale) {
                      AppFontScale.normal => 'Normal',
                      AppFontScale.large => 'Large',
                      AppFontScale.extraLarge => 'Extra large',
                    },),
                    onTap: () => controller.setFontScale(
                      AppFontScale.values[
                          (settings.fontScale.index + 1) %
                              AppFontScale.values.length],
                    ),
                  ),
                ],
              ),
            ),

            const _Section(title: 'Calculator'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.straighten),
                    title: const Text('Custom units'),
                    subtitle: const Text('1 carton = 24 packets'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const CustomUnitScreen(),),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.tune),
                    title: const Text('Rounding'),
                    subtitle: Text(settings.rounding.label),
                    onTap: () => _pickRounding(context, ref),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.vibration),
                    title: const Text('Keypad haptics'),
                    value: settings.haptics,
                    onChanged: controller.setHaptics,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.back_hand_outlined),
                    title: const Text('Left-handed keypad'),
                    subtitle: const Text('Mirrors the backspace column'),
                    value: settings.leftHanded,
                    onChanged: controller.setLeftHanded,
                  ),
                ],
              ),
            ),

            const _Section(title: 'Data'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.backup_outlined),
                    title: const Text('Backup & data'),
                    subtitle:
                        const Text('Create, share and restore backups'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const BackupScreen(),),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.upload_file_outlined),
                    title: const Text('Import products from CSV'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const CsvImportScreen(),),
                    ),
                  ),
                ],
              ),
            ),

            const _Section(title: 'About'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: Image.asset('assets/branding/app_logo.png',
                        width: 34, height: 34,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.info_outline),),
                    title: Text(s.appName),
                    subtitle: Text('${s.tagline}\nVersion 0.1.0'),
                    isThreeLine: true,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.help_outline),
                    title: const Text('Help'),
                    subtitle: const Text('How everything works, offline'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const HelpScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  const ListTile(
                    leading: Icon(Icons.wifi_off_outlined),
                    title: const Text('Works fully offline'),
                    subtitle: Text(
                        'No account, no server. All data stays on this phone.',),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
                subtitle: AppStrings.completeLanguages.contains(entry.key)
                    ? null
                    : const Text('Translation in progress'),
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
    final controller = ref.read(settingsProvider.notifier);
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final mode in RoundingMode.values)
              ListTile(
                title: Text(mode.label),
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
}

class _Section extends StatelessWidget {
  const _Section({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.xs, AppSpacing.xl, AppSpacing.xs, AppSpacing.sm,),
        child: Text(title, style: Theme.of(context).textTheme.labelLarge),
      );
}
