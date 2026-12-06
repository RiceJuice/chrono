import 'package:chronoapp/features/settings/presentation/services/tuning_fork_motion_strikes.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_detector.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_reference_tone_player.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _inputModePreferenceKey = 'tuning_fork_input_mode';
const _legacyMotionPreferenceKey = 'tuning_fork_motion_strike_enabled';

/// Bewegungssensor und Mikrofon sind für das Handy gedacht.
bool get _isPhone =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android);

enum TuningForkInputMode { knocking, singing, off }

/// Die zuletzt ausdrücklich gewählte Eingabe, anfangs Klopfen.
final tuningForkInputModeProvider =
    AsyncNotifierProvider<TuningForkInputModeNotifier, TuningForkInputMode>(
      TuningForkInputModeNotifier.new,
    );

class TuningForkInputModeNotifier extends AsyncNotifier<TuningForkInputMode> {
  Future<void> _pendingSave = Future.value();

  @override
  Future<TuningForkInputMode> build() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString(_inputModePreferenceKey);
    final mode = TuningForkInputMode.values
        .where((mode) => mode.name == stored)
        .firstOrNull;
    return mode ??
        (preferences.getBool(_legacyMotionPreferenceKey) == false
            ? TuningForkInputMode.off
            : TuningForkInputMode.knocking);
  }

  Future<void> setMode(TuningForkInputMode mode) {
    final save = _pendingSave.then((_) async {
      if (await future == mode) return;
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setString(_inputModePreferenceKey, mode.name)) {
        throw StateError('Einstellung konnte nicht gespeichert werden.');
      }
      state = AsyncData(mode);
    });
    _pendingSave = save.then<void>((_) {}, onError: (Object _) {});
    return save;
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
