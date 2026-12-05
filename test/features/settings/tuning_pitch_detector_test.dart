import 'dart:async';

import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_detector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

/// Aufnahme, deren Rohdaten der Test selbst liefert.
class _FakeRecorder implements AudioRecorder {
  final pcm = StreamController<Uint8List>();
  bool permitted = true;
  int stops = 0;
  RecordConfig? config;

  @override
  Future<bool> hasPermission({bool request = true}) async => permitted;

  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async {
    this.config = config;
    return pcm.stream;
  }

  @override
  Future<String?> stop() async {
    stops++;
    // Ohne Zuhörer würde das Warten auf close nie enden.
    unawaited(pcm.close());
    return null;
  }

  @override
  Future<void> dispose() async {}

  @override
  RecordIos? get ios => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Die gemeinsame Audio-Session wird über audioplayers eingerichtet.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('xyz.luan/audioplayers.global'),
          (_) async => null,
        );
  });

  test('stop beendet die Aufnahme auch, während niemand singt', () async {
    final recorder = _FakeRecorder();
    final detector = TuningPitchDetector(recorder: recorder);

    expect(await detector.start(), TuningMicrophoneStart.started);
    // Gut eine halbe Sekunde Stille: Dabei entsteht kein einziges Ergebnis.
    recorder.pcm.add(Uint8List(2048 * 2 * 15));
    await pumpEventQueue();

    await detector.stop().timeout(const Duration(seconds: 1));
    expect(recorder.stops, 1);
    await detector.dispose().timeout(const Duration(seconds: 1));
  });

  test('ohne Erlaubnis startet keine Aufnahme', () async {
    final recorder = _FakeRecorder()..permitted = false;
    final detector = TuningPitchDetector(recorder: recorder);
    addTearDown(detector.dispose);

    expect(await detector.start(), TuningMicrophoneStart.permissionDenied);
    expect(recorder.config, isNull);
  });

  test('der Ton der Stimmgabel unterbricht die Aufnahme nicht', () async {
    final recorder = _FakeRecorder();
    final detector = TuningPitchDetector(recorder: recorder);
    addTearDown(detector.dispose);

    await detector.start();

    expect(recorder.config?.audioInterruption, AudioInterruptionMode.none);
    expect(recorder.config?.echoCancel, isFalse);
    expect(
      recorder.config?.iosConfig.allowHapticsAndSystemSoundsDuringRecording,
      isTrue,
    );
  });
}
