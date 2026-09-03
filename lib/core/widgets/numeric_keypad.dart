import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';

/// Full-width calculator keypad.
///
/// Replaces the system keyboard for every numeric entry in the app. The system
/// keyboard costs an animation, steals half the screen and puts digits on a
/// cramped row — unusable one-handed at a counter.
class NumericKeypad extends StatelessWidget {
  const NumericKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    required this.onClear,
    this.onDecimal,
    this.leftHanded = false,
    this.hapticsEnabled = true,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final VoidCallback? onDecimal;

  /// Mirrors the utility column so a left thumb reaches backspace.
  final bool leftHanded;

  final bool hapticsEnabled;

  void _tap(VoidCallback action) {
    if (hapticsEnabled) HapticFeedback.selectionClick();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final rows = <List<Widget>>[
      [_digit('1'), _digit('2'), _digit('3')],
      [_digit('4'), _digit('5'), _digit('6')],
      [_digit('7'), _digit('8'), _digit('9')],
      [
        if (onDecimal != null)
          _key(
            child: const Text('.'),
            onTap: () => _tap(onDecimal!),
          )
        else
          const SizedBox.shrink(),
        _digit('0'),
        _key(
          child: const Icon(Icons.backspace_outlined),
          onTap: () => _tap(onBackspace),
          onLongPress: () => _tap(onClear),
          tone: _KeyTone.utility,
        ),
      ],
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Height adapts to the available space rather than a fixed value, so
        // small phones do not overflow and large ones do not waste room.
        final keyHeight =
            (constraints.maxHeight / rows.length - AppSpacing.sm).clamp(40.0, 76.0);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: SizedBox(
                  height: keyHeight,
                  child: Row(
                    children: [
                      for (final key
                          in leftHanded ? row.reversed.toList() : row)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,),
                            child: key,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _digit(String value) => _key(
        child: Text(value),
        onTap: () => _tap(() => onDigit(value)),
      );

  Widget _key({
    required Widget child,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    _KeyTone tone = _KeyTone.normal,
  }) =>
      _KeypadKey(tone: tone, onTap: onTap, onLongPress: onLongPress, child: child);
}

enum _KeyTone { normal, utility }

class _KeypadKey extends StatelessWidget {
  const _KeypadKey({
    required this.child,
    required this.onTap,
    required this.tone,
    this.onLongPress,
  });

  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final _KeyTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUtility = tone == _KeyTone.utility;

    return Material(
      color: isUtility
          ? theme.colorScheme.surfaceContainerHighest
          : theme.cardTheme.color,
      borderRadius: AppRadius.md,
      child: InkWell(
        borderRadius: AppRadius.md,
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: AppRadius.md,
            border: Border.all(color: theme.dividerColor),
          ),
          child: DefaultTextStyle.merge(
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
            child: IconTheme.merge(
              data: const IconThemeData(size: 26),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
