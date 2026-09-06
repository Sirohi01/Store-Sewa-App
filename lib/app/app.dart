import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/localization/app_strings.dart';
import '../core/providers/app_providers.dart';
import '../core/router/app_router.dart';
import '../core/theme/app_theme.dart';
import '../features/security/presentation/lock_screen.dart';

class PramodKiranaApp extends ConsumerWidget {
  const PramodKiranaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    return MaterialApp.router(
      title: 'Pramod Kirana Sahayak',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      routerConfig: ref.watch(routerProvider),
      locale: settings.locale,
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: const [
        AppStringsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        // Combines the OS text size with the in-app preference, clamped so an
        // extreme accessibility setting cannot break the layout.
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(
              (media.textScaler.scale(1) * settings.fontScale.factor)
                  .clamp(0.9, 1.8),
            ),
          ),
          child: _LockGate(child: child!),
        );
      },
    );
  }
}

/// Draws the PIN gate as an overlay above everything else — including the
/// current route — whenever app lock is on. An overlay can't be backed out
/// of the way a pushed route could.
class _LockGate extends ConsumerStatefulWidget {
  const _LockGate({required this.child});

  final Widget child;

  @override
  ConsumerState<_LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<_LockGate>
    with WidgetsBindingObserver {
  late bool _locked = _shouldLock();

  bool _shouldLock() =>
      ref.read(settingsProvider).appLockEnabled &&
      ref.read(preferencesProvider).pinHash != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-lock the moment the app leaves the foreground, not on return — by
    // then the previous screen has already flashed on screen once.
    if (state == AppLifecycleState.paused && _shouldLock()) {
      setState(() => _locked = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_locked)
          LockScreen(onUnlocked: () => setState(() => _locked = false)),
      ],
    );
  }
}
