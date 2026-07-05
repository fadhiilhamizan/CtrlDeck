/// Haptic feedback profiles — every press must feel physical.
/// Uses the `vibration` package for custom patterns with a
/// `HapticFeedback` fallback on devices without amplitude control.
library;

import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

class Haptics {
  static bool _custom = false;

  static Future<void> init() async {
    final has = (await Vibration.hasVibrator()) == true;
    final amp = (await Vibration.hasAmplitudeControl()) == true;
    _custom = has && amp;
  }

  /// Key-down: short, crisp click.
  static Future<void> tap() async {
    if (_custom) {
      await Vibration.vibrate(duration: 14, amplitude: 110);
    } else {
      await HapticFeedback.lightImpact();
    }
  }

  /// Macro executed on the PC: double tick.
  static Future<void> success() async {
    if (_custom) {
      await Vibration.vibrate(pattern: [0, 16, 70, 28], intensities: [0, 120, 0, 180]);
    } else {
      await HapticFeedback.mediumImpact();
    }
  }

  /// Macro failed: heavy triple buzz.
  static Future<void> error() async {
    if (_custom) {
      await Vibration.vibrate(
        pattern: [0, 45, 70, 45, 70, 45],
        intensities: [0, 220, 0, 220, 0, 220],
      );
    } else {
      await HapticFeedback.heavyImpact();
    }
  }
}
