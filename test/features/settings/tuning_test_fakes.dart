import 'dart:async';

import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_detector.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_reference_tone_player.dart';
import 'package:flutter/foundation.dart';

/// Mikrofon, dem Tests vorgeben, welche Frequenzen es hört.
class FakeTuningPitchDetector implements TuningPitchDetector {
  final frequencies = StreamController<double?>.broadcast();
  TuningMicrophoneStart startResult = TuningMicrophoneStart.started;
  int starts = 0;
  int stops = 0;
  int smoothingResets = 0;
  bool disposed = false;

  @override
  Stream<double?> get frequencyStream => frequencies.stream;

  @override
  Future<TuningMicrophoneStart> start() async {
    starts++;
    return startResult;
  }

  @override
  Future<void> stop() async => stops++;

  @override
  void resetSmoothing() => smoothingResets++;

  @override
  Future<void> dispose() async {
    disposed = true;
    await frequencies.close();
  }
}

/// Player, der Anschläge nur mitschreibt; der Ton klingt bis [complete].
class FakeTuningTonePlayer implements TuningReferenceTonePlayer {
  final plays = <({double frequency, double volume})>[];
  final prepared = <double>[];
  int fadeOuts = 0;
  int stops = 0;
  bool disposed = false;
  VoidCallback? _onComplete;

  /// Hält `play` an, bis das Tor geöffnet ist, wie ein Ton, der noch lädt.
  Completer<void>? startGate;

  void complete() {
    final onComplete = _onComplete;
    _onComplete = null;
    onComplete?.call();
  }

  @override
  Future<void> prepare(double frequency) async => prepared.add(frequency);

  @override
  Future<void> play(
    double frequency, {
    double volume = 1,
    required VoidCallback onComplete,
  }) async {
    plays.add((frequency: frequency, volume: volume));
    _onComplete = onComplete;
    await startGate?.future;
  }

  @override
  Future<void> fadeOut() async {
    fadeOuts++;
    complete();
  }

  @override
  Future<void> stop() async {
    stops++;
    _onComplete = null;
  }

  @override
  Future<void> dispose() async => disposed = true;
}
