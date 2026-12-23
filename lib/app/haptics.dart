import 'package:flutter/services.dart';

import 'sounds.dart';

/// Vibration, which the player can turn off in the settings.
abstract final class Haptics {
  static bool isOn = true;

  static void light() => _run(HapticFeedback.lightImpact);
  static void medium() => _run(HapticFeedback.mediumImpact);
  static void heavy() => _run(HapticFeedback.heavyImpact);

  /// Something was touched: felt and heard.
  static void select() {
    _run(HapticFeedback.selectionClick);
    Sounds.play(Sound.tap, volume: .6);
  }

  static void _run(Future<void> Function() impact) {
    if (isOn) impact();
  }
}
