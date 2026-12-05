import 'dart:async';

import 'package:chronoapp/features/settings/presentation/services/tuning_audio_session.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_tracker.dart';
import 'package:pitch_detector_dart/pitch_detector.dart';
import 'package:record/record.dart';

/// Ergebnis beim Einschalten des Mikrofons.
enum TuningMicrophoneStart { started, permissionDenied, failed }

/// Hört über das Mikrofon zu und meldet die Frequenz der Singstimme.
class TuningPitchDetector {
  TuningPitchDetector({AudioRecorder? recorder, TuningPitchTracker? tracker})
    : _recorder = recorder ?? AudioRecorder(),
      _tracker = tracker ?? TuningPitchTracker();

  final AudioRecorder _recorder;
  final TuningPitchTracker _tracker;
  final _frequencies = StreamController<double?>.broadcast();

  StreamSubscription<double?>? _subscription;
  Future<void> _pending = Future.value();
  bool _disposed = false;

  /// Geglättete Frequenz der Stimme in Hz; `null`, sobald sie verstummt.
  Stream<double?> get frequencyStream => _frequencies.stream;

  /// Startet das Mikrofon. Beim ersten Mal fragt das System nach der
  /// Erlaubnis.
  Future<TuningMicrophoneStart> start() => _serialized(_start);

  /// Beendet die Aufnahme.
  Future<void> stop() => _serialized(_stop);

  /// Verwirft die bisherigen Messungen, etwa nachdem die Stimmgabel geklungen
  /// hat.
  void resetSmoothing() => _tracker.reset();

  Future<TuningMicrophoneStart> _start() async {
    if (_disposed) return TuningMicrophoneStart.failed;
    if (_subscription != null) return TuningMicrophoneStart.started;

    try {
      if (!await _recorder.hasPermission()) {
        return TuningMicrophoneStart.permissionDenied;
      }
      await TuningAudioSession.ensureConfigured();
      await _recorder.ios?.manageAudioSession(false);

      final pcm16 = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: PitchDetector.DEFAULT_SAMPLE_RATE,
          numChannels: 1,
          autoGain: false,
          // Die Echounterdrückung von iOS würde auch den Ton der Stimmgabel
          // spürbar leiser machen.
          echoCancel: false,
          noiseSuppress: false,
          // Der Ton der Stimmgabel holt sich den Audiofokus. Die Aufnahme
          // läuft dabei weiter, statt dauerhaft zu pausieren.
          audioInterruption: AudioInterruptionMode.none,
          androidConfig: AndroidRecordConfig(
            audioSource: AndroidAudioSource.mic,
            speakerphone: true,
          ),
          // Sonst schaltet iOS während der Aufnahme jede Haptik der Seite ab.
          iosConfig: IosRecordConfig(
            allowHapticsAndSystemSoundsDuringRecording: true,
          ),
        ),
      );
      _tracker.reset();
      _subscription = _tracker
          .track(pcm16)
          .listen(
            _frequencies.add,
            onError: (Object _) => _frequencies.add(null),
          );
      return TuningMicrophoneStart.started;
    } on Object {
      await _stop();
      return TuningMicrophoneStart.failed;
    }
  }

  Future<void> _stop() async {
    final subscription = _subscription;
    _subscription = null;
    _tracker.reset();
    final cancelled = subscription?.cancel();
    try {
      // Auch eine pausierte Aufnahme belegt das Mikrofon, daher ohne Abfrage
      // des Zustands beenden.
      await _recorder.stop();
    } on Object {
      // Ein Fehler beim Beenden ist unkritisch: Der nächste Start richtet das
      // Mikrofon ohnehin neu ein.
    }
    await cancelled;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _serialized(_stop);
    await _frequencies.close();
    await _recorder.dispose();
  }

  Future<T> _serialized<T>(Future<T> Function() operation) {
    final result = _pending.then((_) => operation());
    _pending = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}
