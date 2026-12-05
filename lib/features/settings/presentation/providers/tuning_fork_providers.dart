import 'package:chronoapp/features/settings/presentation/services/tuning_fork_motion_strikes.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_detector.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_reference_tone_player.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _motionStrikePreferenceKey = 'tuning_fork_motion_strike_enabled';

/// Bewegungssensor und Mikrofon sind für das Handy gedacht.
bool get _isPhone =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android);

/// Ob die Stimmgabel auch erklingt, wenn man das Handy anschlägt.
final tuningForkMotionStrikeEnabledProvider =
    AsyncNotifierProvider<TuningForkMotionStrikeEnabledNotifier, bool>(
      TuningForkMotionStrikeEnabledNotifier.new,
    );

class TuningForkMotionStrikeEnabledNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_motionStrikePreferenceKey) ?? true;
  }

  Future<void> setEnabled(bool enabled) async {
    final previous = state.value;
    state = AsyncData(enabled);
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setBool(_motionStrikePreferenceKey, enabled)) {
        throw StateError('Einstellung konnte nicht gespeichert werden.');
      }
    } catch (_) {
      if (previous != null) state = AsyncData(previous);
      rethrow;
    }
  }
}

/// Messwerte des Beschleunigungssensors; `null` ohne Handy-Sensor.
final tuningForkAccelerationSourceProvider =
    Provider<AccelerationSampleSource?>(
      (ref) => _isPhone ? deviceAccelerationSamples : null,
    );

/// Erzeugt die Tonhöhenerkennung; `null` ohne Handy-Mikrofon.
final tuningPitchDetectorFactoryProvider =
    Provider<TuningPitchDetector Function()?>(
      (ref) => _isPhone ? TuningPitchDetector.new : null,
    );

/// Erzeugt den Player für den Ton der Stimmgabel.
final tuningReferenceTonePlayerFactoryProvider =
    Provider<TuningReferenceTonePlayer Function()>(
      (ref) => TuningReferenceTonePlayer.new,
    );

/// Uhr der Stimmgabel: Nach ihr richten sich Anschläge und Schwingung. Sie
/// läuft stetig vorwärts, ohne Sprünge der Systemzeit.
final tuningForkClockProvider = Provider<Duration Function()>((ref) {
  final stopwatch = Stopwatch()..start();
  return () => stopwatch.elapsed;
});
