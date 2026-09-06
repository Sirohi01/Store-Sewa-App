import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/pin_service.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/widgets/numeric_keypad.dart';

/// Two-step "type it, then type it again" PIN setup, the same shape as a
/// phone's own lock-screen setup — familiar enough that it needs no
/// explaining.
class SetPinScreen extends ConsumerStatefulWidget {
  const SetPinScreen({super.key});

  @override
  ConsumerState<SetPinScreen> createState() => _SetPinScreenState();
}

class _SetPinScreenState extends ConsumerState<SetPinScreen> {
  static const _service = PinService();
  static const _pinLength = 4;

  String _first = '';
  String _entered = '';
  bool _confirming = false;
  bool _mismatch = false;

  void _onDigit(String digit) {
    if (_entered.length >= _pinLength) return;
    setState(() {
      _entered += digit;
      _mismatch = false;
    });
    if (_entered.length != _pinLength) return;

    if (!_confirming) {
      setState(() {
        _first = _entered;
        _entered = '';
        _confirming = true;
      });
      return;
    }

    if (_entered == _first) {
      _save();
    } else {
      setState(() {
        _mismatch = true;
        _entered = '';
        _confirming = false;
        _first = '';
      });
    }
  }

  Future<void> _save() async {
    final s = context.s;
    await ref.read(preferencesProvider).setPinHash(_service.hash(_entered));
    await ref.read(settingsProvider.notifier).setAppLockEnabled(true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.pinSaved)),
    );
    Navigator.of(context).pop();
  }

  void _backspace() {
    if (_entered.isEmpty) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.setPin)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              const Spacer(),
              Text(
                _mismatch
                    ? s.pinsDoNotMatch
                    : (_confirming ? s.confirmPin : s.enterA4DigitPin),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: _mismatch
                          ? context.tone.content(AppTone.danger)
                          : null,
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
              const SizedBox(height: AppSpacing.md),
              Text(
                s.pinSetNoResetHint,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Spacer(),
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
