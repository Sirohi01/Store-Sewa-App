import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/home/presentation/main_shell.dart';
import '../../features/onboarding/presentation/language_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/products/presentation/product_list_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/store_setup/presentation/store_setup_screen.dart';
import '../providers/app_providers.dart';

class Routes {
  const Routes._();
  static const splash = '/';
  static const language = '/language';
  static const onboarding = '/onboarding';
  static const storeSetup = '/store-setup';
  static const home = '/home';
  static const products = '/products';
  static const settings = '/settings';
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: Routes.splash,

    // First-run gating lives here rather than in each screen, so no screen can
    // be reached out of order by a deep link or a hot restart.
    redirect: (context, state) {
      final prefs = ref.read(preferencesProvider);
      final path = state.matchedLocation;

      if (path == Routes.splash) return null;

      final inSetupFlow = path == Routes.language ||
          path == Routes.onboarding ||
          path == Routes.storeSetup;

      if (!prefs.shopConfigured && !inSetupFlow) {
        if (!prefs.onboardingComplete) return Routes.language;
        return Routes.storeSetup;
      }
      return null;
    },

    routes: [
      GoRoute(
        path: Routes.splash,
        builder: (_, __) => const SplashScreen(),
      ),
      GoRoute(
        path: Routes.language,
        builder: (_, __) => const LanguageScreen(),
      ),
      GoRoute(
        path: Routes.onboarding,
        builder: (_, __) => const OnboardingScreen(),
      ),
      GoRoute(
        path: Routes.storeSetup,
        builder: (_, __) => const StoreSetupScreen(),
      ),
      GoRoute(
        path: Routes.home,
        builder: (_, __) => const MainShell(),
      ),
      GoRoute(
        path: Routes.products,
        builder: (_, __) => const ProductListScreen(),
      ),
      GoRoute(
        path: Routes.settings,
        builder: (_, __) => const SettingsScreen(),
      ),
    ],
  );
});
