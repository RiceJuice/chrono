import 'dart:async';

import 'package:flutter/services.dart';

/// Abstand der Haptikimpulse, während die Gabel nachschwingt.
const _rumbleInterval = Duration(milliseconds: 40);

/// Kanal zur nativen Stimmgabel-Haptik (Core Haptics auf iOS).
const tuningForkHapticsChannel = MethodChannel('chrono/tuning_fork_haptics');

/// Kräftige Haptik für die Stimmgabel: Der Anschlag fühlt sich an wie eine
/// echte Gabel, und jede Einstellung ist deutlich zu spüren.
class TuningForkHaptics {
  TuningForkHaptics({MethodChannel channel = tuningForkHapticsChannel})
    : _channel = channel;

  final MethodChannel _channel;
  Timer? _rumble;
  Timer? _echo;

  /// Ob das Gerät die eigene Stimmgabel-Haptik spielen kann. Bis zur ersten
  /// Antwort ist das offen.
  bool? _native;

  /// Startet die Haptik schon vorab, damit der erste Anschlag ohne
  /// Verzögerung zu spüren ist.
  Future<void> prepare() async {
    if (_native == false) return;
    try {
      _native = await _channel.invokeMethod<bool>('prepare') ?? false;
    } on Object {
      _native = false;
    }
  }

  /// Lässt das Handy wie eine angeschlagene Stimmgabel schwingen: ein harter
  /// Anschlag, danach ein schnelles Schwirren, das ausschwingt.
  /// [level] von 0 bis 1 ist die Stärke des Anschlags, [decaySeconds] die
  /// Abklingzeit des Tons.
  ///
  /// Ohne eigene Haptik des Geräts folgt eine Folge abklingender Impulse.
  void strike({double level = 1, double decaySeconds = 1.15}) {
    final strength = level.clamp(0.0, 1.0).toDouble();
    if (_native == false) {
      _strikeFallback(strength);
      return;
    }
    unawaited(_strikeNative(strength, decaySeconds));
  }

  Future<void> _strikeNative(double level, double decaySeconds) async {
    _rumble?.cancel();
    try {
      final played = await _channel.invokeMethod<bool>('strike', {
        'level': level,
        'decaySeconds': decaySeconds,
      });
      if (played ?? false) {
        _native = true;
        return;
      }
    } on Object {
      // Fehlt die eigene Haptik, übernehmen die Standardimpulse.
    }
    _native = false;
    _strikeFallback(level);
  }

  void _strikeFallback(double level) {
    _rumble?.cancel();
    unawaited(HapticFeedback.heavyImpact());
    unawaited(HapticFeedback.vibrate());

    final pulses = (6 + 10 * level).round();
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
    if (_native == true) {
      _channel.invokeMethod<void>('stop').ignore();
    }
  }
}
