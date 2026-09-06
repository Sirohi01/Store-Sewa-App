import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/pin_service.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/widgets/numeric_keypad.dart';

/// Full-screen PIN gate shown at cold start and whenever the app returns
/// from the background, when app lock is turned on.
///
/// Deliberately drawn as an overlay rather than a route: a route can be
/// popped or backed out of, an overlay sitting on top of everything cannot.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key, required this.onUnlocked});

  final VoidCallback onUnlocked;

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  static const _service = PinService();
  static const _pinLength = 4;

  String _entered = '';
  bool _wrong = false;
  bool _checkingBiometric = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
  }

  Future<void> _tryBiometric() async {
    if (!ref.read(settingsProvider).biometricEnabled) return;
    final auth = LocalAuthentication();
    try {
      final canCheck =
          await auth.canCheckBiometrics || await auth.isDeviceSupported();
      if (!canCheck) return;

      setState(() => _checkingBiometric = true);
      final ok = await auth.authenticate(
        localizedReason: ref.read(preferencesProvider).shopName ?? '',
        options: const AuthenticationOptions(biometricOnly: false),
      );
      if (ok && mounted) widget.onUnlocked();
    } catch (_) {
      // Falls back to the PIN pad silently — a locked-out sensor is not an
      // error the shopkeeper needs to see, just a reason to type the PIN.
    } finally {
      if (mounted) setState(() => _checkingBiometric = false);
    }
  }

  void _onDigit(String digit) {
    if (_entered.length >= _pinLength) return;
    setState(() {
      _entered += digit;
      _wrong = false;
    });
    if (_entered.length == _pinLength) _verify();
  }

  void _verify() {
    final hash = ref.read(preferencesProvider).pinHash;
    if (hash != null && _service.verify(_entered, hash)) {
      widget.onUnlocked();
      return;
    }
    setState(() {
      _wrong = true;
      _entered = '';
    });
  }

  void _backspace() {
    if (_entered.isEmpty) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final settings = ref.watch(settingsProvider);

    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              const Spacer(),
              const Icon(
                Icons.lock_outline,
                size: 48,
                color: AppColors.primary,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                _wrong ? s.wrongPin : s.enterPin,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color:
                          _wrong ? context.tone.content(AppTone.danger) : null,
                    ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pinLength; i++)
                    Container(
                      width: 18,
                      height: 18,
                      margin: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _entered.length
                            ? AppColors.primary
                            : Colors.transparent,
                        border: Border.all(color: AppColors.primary),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              if (settings.biometricEnabled)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                  child: TextButton.icon(
                    onPressed: _checkingBiometric ? null : _tryBiometric,
                    icon: const Icon(Icons.fingerprint),
                    label: Text(s.unlockWithFingerprint),
                  ),
                ),
              NumericKeypad(
                onDigit: _onDigit,
                onBackspace: _backspace,
                onClear: () => setState(() => _entered = ''),
                leftHanded: settings.leftHanded,
                hapticsEnabled: settings.haptics,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
