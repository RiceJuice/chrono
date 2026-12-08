import 'dart:async';

import 'package:chronoapp/features/settings/domain/tuning_fork_strike_detector.dart';
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Liefert Messwerte eines Beschleunigungssensors.
typedef AccelerationSampleSource = Stream<AccelerationSample> Function();

/// 100 Hz genügen, um auch kurze Stöße sicher zu erfassen.
const _samplingPeriod = Duration(milliseconds: 10);

/// Beschleunigungssensor des Geräts, inklusive Schwerkraft.
Stream<AccelerationSample> deviceAccelerationSamples() {
  return accelerometerEventStream(samplingPeriod: _samplingPeriod).map(
    (event) => AccelerationSample(
      timestamp: Duration(microseconds: event.timestamp.microsecondsSinceEpoch),
      x: event.x,
      y: event.y,
      z: event.z,
    ),
  );
}

/// Was über den Beschleunigungssensor bekannt ist.
enum TuningForkSensorState {
  /// Noch keine Messwerte, etwa direkt nach dem Start oder im Simulator.
  unknown,

  /// Der Sensor liefert Messwerte.
  available,

  /// Das Gerät hat keinen nutzbaren Sensor.
  unavailable,
}

/// Lässt die Stimmgabel erklingen, wenn das Handy angeschlagen wird.
class TuningForkMotionStrikes {
  TuningForkMotionStrikes({
    required AccelerationSampleSource samples,
    required ValueChanged<TuningForkStrike> onStrike,
    TuningForkStrikeDetector? detector,
    Duration Function()? clock,
  }) : _samples = samples,
       _onStrike = onStrike,
       _detector = detector ?? TuningForkStrikeDetector(),
       _clock = clock ?? _stopwatchClock();

  final AccelerationSampleSource _samples;
  final ValueChanged<TuningForkStrike> _onStrike;
  final TuningForkStrikeDetector _detector;
  final Duration Function() _clock;
  final _sensorState = ValueNotifier(TuningForkSensorState.unknown);

  StreamSubscription<AccelerationSample>? _subscription;
  Duration _suppressedUntil = Duration.zero;
  bool _disposed = false;

  ValueListenable<TuningForkSensorState> get sensorState => _sensorState;

  bool get isListening => _subscription != null;

  void start() {
    if (_disposed || _subscription != null) return;
    // Nach einer Pause passt der alte Bewegungsverlauf nicht mehr.
    _detector.reset();
    try {
      _subscription = _samples().listen(
        _onSample,
        onError: _onSensorError,
        cancelOnError: true,
      );
    } on Object catch (error) {
      _onSensorError(error);
    }
  }

  Future<void> stop() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  /// Ignoriert Anschläge für [duration]. Fingertipps und die Haptik danach
  /// erzeugen selbst kleine Stöße.
  void suppress(Duration duration) {
    final until = _clock() + duration;
    if (until > _suppressedUntil) _suppressedUntil = until;
  }

  void _onSample(AccelerationSample sample) {
    _sensorState.value = TuningForkSensorState.available;
    final strike = _detector.add(sample);
    if (strike == null || _clock() < _suppressedUntil) return;
    _onStrike(strike);
  }

  /// Ohne Sensor bleibt das Anschlagen per Fingertipp; das ist kein Fehler,
  /// den Nutzer sehen müssen.
  void _onSensorError(Object error) {
    _subscription = null;
    if (!_disposed) _sensorState.value = TuningForkSensorState.unavailable;
  }

  Future<void> dispose() async {
    _disposed = true;
    await stop();
    _sensorState.dispose();
  }
}

Duration Function() _stopwatchClock() {
  final stopwatch = Stopwatch()..start();
  return () => stopwatch.elapsed;
}
