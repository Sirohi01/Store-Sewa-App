import 'package:flutter/widgets.dart';

/// Disposes [controllers] a beat after the current frame instead of
/// immediately.
///
/// Calling `.dispose()` right after a `showModalBottomSheet` or `showDialog`
/// future resolves races that route's closing transition: the sheet keeps
/// rebuilding the controller's `TextField` for a few more frames after
/// `Navigator.pop` returns. Disposing too early throws "A TextEditingController
/// was used after being disposed", which cascades into framework-level
/// element-tree assertions (`_dependents.isEmpty`, duplicate GlobalKeys,
/// "deactivated widget's ancestor"). Delaying past the close animation avoids
/// the race.
void disposeAfterClose(List<TextEditingController> controllers) {
  Future.delayed(const Duration(milliseconds: 300), () {
    for (final c in controllers) {
      c.dispose();
    }
  });
}
