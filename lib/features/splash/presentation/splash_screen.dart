import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';

/// Brand moment, kept short.
///
/// A splash that outstays its welcome is a splash the shopkeeper waits through
/// twenty times a day. It fades in once, then leaves.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppDurations.normal,
  )..forward();

  @override
  void initState() {
    super.initState();
    _goNext();
  }

  Future<void> _goNext() async {
    await Future<void>.delayed(AppDurations.splash);
    if (!mounted) return;

    final prefs = ref.read(preferencesProvider);
    if (prefs.shopConfigured) {
      context.go(Routes.home);
    } else if (prefs.onboardingComplete) {
      context.go(Routes.storeSetup);
    } else {
      context.go(Routes.language);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;

    return Scaffold(
      body: Center(
        child: FadeTransition(
          opacity: CurvedAnimation(parent: _controller, curve: Curves.easeOut),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1).animate(
              CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Capped rather than sized to a fraction of the screen, so the
                // logo does not become a wall on a tablet.
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 240,
                    maxHeight: 240,
                  ),
                  child: Image.asset(
                    'assets/branding/app_logo.png',
                    fit: BoxFit.contain,
                    // The logo carries the wordmark itself, so if the asset is
                    // ever missing the text below still identifies the app.
                    errorBuilder: (_, __, ___) => const SizedBox(height: 24),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  s.appName,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  s.tagline,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
