import 'dart:async';

import 'package:flutter/services.dart';

/// Abstand der Haptikimpulse, während die Gabel nachschwingt.
const _rumbleInterval = Duration(milliseconds: 40);

/// Kräftige Haptik für die Stimmgabel: Der Anschlag lässt das ganze Handy
/// vibrieren, und jede Einstellung ist deutlich zu spüren.
class TuningForkHaptics {
  Timer? _rumble;
  Timer? _echo;

  /// Lässt das Handy beim Anschlag kräftig vibrieren und danach abklingend
  /// nachschwingen. [level] von 0 bis 1 bestimmt die Dauer.
  void strike({double level = 1}) {
    _rumble?.cancel();
    final strength = level.clamp(0.0, 1.0);
    unawaited(HapticFeedback.heavyImpact());
    unawaited(HapticFeedback.vibrate());

    final pulses = (6 + 10 * strength).round();
    var pulse = 0;
    _rumble = Timer.periodic(_rumbleInterval, (timer) {
      pulse++;
      if (pulse >= pulses) {
        timer.cancel();
        if (_rumble == timer) _rumble = null;
      }
      final remaining = 1 - pulse / pulses;
      if (remaining > 0.6) {
        unawaited(HapticFeedback.heavyImpact());
      } else if (remaining > 0.25) {
        unawaited(HapticFeedback.mediumImpact());
      } else {
        unawaited(HapticFeedback.lightImpact());
      }
    });
  }

  /// Ein Schritt am Hertz-Regler: Jedes Hertz ist zu spüren, volle Zehner
  /// stärker, und ein gestimmter Ton rastet hörbar ein.
  void frequencyStep(double frequency, {required bool onPreset}) {
    if (onPreset) {
      unawaited(HapticFeedback.heavyImpact());
    } else if (frequency.round() % 10 == 0) {
      unawaited(HapticFeedback.mediumImpact());
    } else {
      unawaited(HapticFeedback.lightImpact());
    }
  }

  /// Die Auswahl gleitet beim Ziehen über einen Stammton.
  void noteHover() => unawaited(HapticFeedback.mediumImpact());

  /// Ein Stammton ist gewählt.
  void noteSelected() {
    unawaited(HapticFeedback.heavyImpact());
  }

  /// Im Tonkarussell ist ein anderer Ton eingerastet; ein Oktavwechsel ist
  /// stärker zu spüren.
  void pitchChanged({required bool octaveChanged}) {
    unawaited(HapticFeedback.heavyImpact());
    if (!octaveChanged) return;
    _echo?.cancel();
    _echo = Timer(
      const Duration(milliseconds: 60),
      () => unawaited(HapticFeedback.heavyImpact()),
    );
  }

  void stop() {
    _rumble?.cancel();
    _rumble = null;
    _echo?.cancel();
    _echo = null;
  }
}
