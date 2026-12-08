import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_detector.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_pitch_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

import 'tuning_test_fakes.dart';

void main() {
  late FakeTuningPitchDetector detector;
  late TuningPitchMonitor monitor;

  setUp(() {
    detector = FakeTuningPitchDetector();
    monitor = TuningPitchMonitor(createDetector: () => detector);
  });

  tearDown(() {
    if (!detector.disposed) monitor.dispose();
  });

  Future<void> sing(double? frequency) async {
    detector.frequencies.add(frequency);
    await pumpEventQueue();
  }

  test('zeigt nach dem Einschalten die gesungene Tonhöhe', () async {
    expect(monitor.status, TuningPitchMonitorStatus.off);

    expect(await monitor.enable(), TuningMicrophoneStart.started);
    expect(monitor.isEnabled, isTrue);
    expect(monitor.status, TuningPitchMonitorStatus.listening);
    expect(monitor.reading, isNull);

    await sing(432);
    expect(monitor.reading?.midiNote, 69);
    expect(monitor.reading?.cents, closeTo(-31.8, 0.1));

    await sing(null);
    expect(monitor.reading, isNull);
  });

  test('bleibt aus, wenn das Mikrofon nicht erlaubt ist', () async {
    detector.startResult = TuningMicrophoneStart.permissionDenied;

    expect(await monitor.enable(), TuningMicrophoneStart.permissionDenied);
    expect(monitor.isEnabled, isFalse);
    expect(monitor.status, TuningPitchMonitorStatus.off);
  });

  test('disable beendet das Zuhören und leert die Anzeige', () async {
    await monitor.enable();
    await sing(440);

    await monitor.disable();

    expect(detector.stops, 1);
    expect(monitor.status, TuningPitchMonitorStatus.off);
    expect(monitor.reading, isNull);
    await sing(440);
    expect(monitor.reading, isNull);
  });

  test('pausiert im Hintergrund und hört danach wieder zu', () async {
    await monitor.enable();

    await monitor.setVisible(false);
    expect(detector.stops, 1);
    expect(monitor.status, TuningPitchMonitorStatus.off);
    expect(monitor.isEnabled, isTrue);

    await monitor.setVisible(true);
    expect(detector.starts, 2);
    expect(monitor.status, TuningPitchMonitorStatus.listening);
  });

  test('startet im Hintergrund nicht, aber beim Zurückkehren', () async {
    await monitor.setVisible(false);
    await monitor.enable();
    expect(detector.starts, 0);

    await monitor.setVisible(true);
    expect(detector.starts, 1);
  });

  // testWidgets lässt die Zeit für die Timer simulieren; die Objekte müssen
  // dafür im Testkörper entstehen.
  testWidgets('blendet die Messung aus, solange die Stimmgabel klingt', (
    tester,
  ) async {
    final detector = FakeTuningPitchDetector();
    final monitor = TuningPitchMonitor(createDetector: () => detector);
    addTearDown(monitor.dispose);

    await monitor.enable();
    detector.frequencies.add(440);
    await tester.pump();
    expect(monitor.reading, isNotNull);

    monitor.drownOut();
    expect(monitor.isDrownedOut, isTrue);
    expect(monitor.reading, isNull);

    detector.frequencies.add(440);
    await tester.pump(const Duration(seconds: 5));
    expect(monitor.reading, isNull);

    // Erst nach dem Verklingen und einer kurzen Wartezeit zählt die Stimme.
    monitor.endDrownOut(delay: const Duration(milliseconds: 300));
    detector.frequencies.add(440);
    await tester.pump(const Duration(milliseconds: 200));
    expect(monitor.isDrownedOut, isTrue);
    expect(monitor.reading, isNull);

    await tester.pump(const Duration(milliseconds: 100));
    expect(monitor.isDrownedOut, isFalse);
    expect(detector.smoothingResets, 1);

    detector.frequencies.add(445);
    await tester.pump();
    expect(monitor.reading?.frequency, 445);
  });

  testWidgets('ein neuer Anschlag hebt ein geplantes Ende auf', (tester) async {
    final monitor = TuningPitchMonitor(
      createDetector: FakeTuningPitchDetector.new,
    );
    addTearDown(monitor.dispose);

    monitor
      ..drownOut()
      ..endDrownOut(delay: const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 500));
    monitor.drownOut();
    await tester.pump(const Duration(seconds: 2));
    expect(monitor.isDrownedOut, isTrue);

    monitor.endDrownOut();
    expect(monitor.isDrownedOut, isFalse);
  });

  test('dispose gibt das Mikrofon frei', () async {
    await monitor.enable();

    monitor.dispose();
    await pumpEventQueue();

    expect(detector.disposed, isTrue);
  });
}
