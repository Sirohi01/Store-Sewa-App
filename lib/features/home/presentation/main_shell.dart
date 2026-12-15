import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../billing/presentation/cart_screen.dart';
import '../../khata/presentation/khata_screen.dart';
import '../../inventory/presentation/expiry_banner.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/providers/reminder_checks.dart';
import '../../products/presentation/product_list_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import 'home_screen.dart';
import 'simple_home_screen.dart';

/// Bottom navigation.
///
/// The five tabs from the spec: Home, Bill, Khata, Products, More.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _index = 0;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () {
      ref.invalidate(expiryStockProvider);
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    ref.watch(reminderCheckProvider);
    ref.watch(expiryReminderProvider);

    // Simple Mode replaces the whole shell, not just the home tab. Leaving the
    // five-tab bar underneath would defeat the point of the mode.
    if (ref.watch(settingsProvider).simpleMode) {
      return const SimpleHomeScreen();
    }

    return Scaffold(
      // IndexedStack keeps each tab's scroll position and state alive, so
      // switching away from a half-scrolled product list and back does not
      // reset it.
      body: IndexedStack(
        index: _index,
        children: const [
          HomeScreen(),
          CartScreen(embedded: true),
          KhataScreen(embedded: true),
          ProductListScreen(embedded: true),
          SettingsScreen(embedded: true),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        // A hairline above the bar keeps it separated from a white page
        // behind it, now that the bar itself carries no elevation.
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Theme.of(context).dividerColor),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded),
              label: s.home,
            ),
            NavigationDestination(
              icon: const Icon(Icons.shopping_basket_outlined),
              selectedIcon: const Icon(Icons.shopping_basket_rounded),
              label: s.bill,
            ),
            NavigationDestination(
              icon: const Icon(Icons.menu_book_outlined),
              selectedIcon: const Icon(Icons.menu_book_rounded),
              label: s.khata,
            ),
            NavigationDestination(
              icon: const Icon(Icons.inventory_2_outlined),
              selectedIcon: const Icon(Icons.inventory_2_rounded),
              label: s.products,
            ),
            NavigationDestination(
              icon: const Icon(Icons.more_horiz),
              label: s.more,
            ),
          ],
        ),
      ),
    );
  }
}
