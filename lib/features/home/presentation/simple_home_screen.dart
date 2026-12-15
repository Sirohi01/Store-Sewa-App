import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../billing/presentation/cart_screen.dart';
import '../../calculator/presentation/quick_calculator_screen.dart';
import '../../inventory/presentation/expiry_banner.dart';
import '../../khata/presentation/khata_screen.dart';
import '../../products/presentation/product_list_screen.dart';
import '../../../core/widgets/app_widgets.dart';

class SimpleHomeScreen extends ConsumerWidget {
  const SimpleHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final settings = ref.watch(settingsProvider);

    final actions = <_SimpleAction>[
      _SimpleAction(
        icon: Icons.calculate_outlined,
        label: s.amountToQuantity,
        tone: AppTone.brand,
        builder: (_) => const QuickCalculatorScreen(),
      ),
      _SimpleAction(
        icon: Icons.shopping_basket_outlined,
        label: s.bill,
        tone: AppTone.success,
        builder: (_) => const CartScreen(),
      ),
      _SimpleAction(
        icon: Icons.menu_book_outlined,
        label: s.khata,
        tone: AppTone.danger,
        builder: (_) => const KhataScreen(),
      ),
      _SimpleAction(
        icon: Icons.inventory_2_outlined,
        label: s.products,
        tone: AppTone.warning,
        builder: (_) => const ProductListScreen(),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: AppRadius.md,
                    child: Image.asset(
                      'assets/branding/app_logo.png',
                      width: 56,
                      height: 56,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      settings.shopName.isEmpty ? s.appName : settings.shopName,
                      style: Theme.of(context).textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: s.more,
                    icon: const Icon(Icons.settings_outlined),
                    onPressed: () => _openSettings(context),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
              child: ExpiryBanner(),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth > 420 ? 2 : 1;

                  return GridView.count(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.lg,
                    ),
                    crossAxisCount: columns,
                    mainAxisSpacing: AppSpacing.md,
                    crossAxisSpacing: AppSpacing.md,
                    childAspectRatio: columns == 1 ? 3.2 : 1.5,
                    children: [
                      for (final action in actions)
                        _SimpleButton(action: action),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const _SimpleSettingsScreen(),
      ),
    );
  }
}

class _SimpleAction {
  const _SimpleAction({
    required this.icon,
    required this.label,
    required this.tone,
    required this.builder,
  });

  final IconData icon;
  final String label;
  final AppTone tone;
  final WidgetBuilder builder;
}

class _SimpleButton extends StatelessWidget {
  const _SimpleButton({required this.action});

  final _SimpleAction action;

  @override
  Widget build(BuildContext context) {
    final tone = context.tone;

    return Material(
      color: tone.surface(action.tone),
      borderRadius: AppRadius.lg,
      child: InkWell(
        borderRadius: AppRadius.lg,
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: action.builder)),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Icon(action.icon, size: 40, color: tone.content(action.tone)),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Text(
                  action.label,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: tone.content(action.tone),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A cut-down settings page. Simple Mode users get the switches that change
/// how the app looks and the way back out, and nothing that could break
/// their data.
class _SimpleSettingsScreen extends ConsumerWidget {
  const _SimpleSettingsScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(context.s.more)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            AppCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                value: settings.simpleMode,
                onChanged: controller.setSimpleMode,
                title: Text(
                  context.s.simpleMode,
                  style: const TextStyle(fontSize: 18),
                ),
                subtitle: Text(context.s.turnOffToSeeFullApp),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                title: Text(
                  context.s.biggerText,
                  style: const TextStyle(fontSize: 18),
                ),
                subtitle: Text(context.s.fontScaleLabel(settings.fontScale)),
                trailing: const Icon(Icons.format_size),
                onTap: () => controller.setFontScale(
                  AppFontScale.values[(settings.fontScale.index + 1) %
                      AppFontScale.values.length],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
