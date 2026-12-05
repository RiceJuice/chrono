import 'dart:async';
import 'dart:math' as math;

import 'package:chronoapp/features/settings/domain/tuning_fork_strike_detector.dart';
import 'package:chronoapp/features/settings/presentation/services/tuning_fork_motion_strikes.dart';
import 'package:flutter_test/flutter_test.dart';

const _gravity = 9.80665;

/// 100-Hz-Messwerte eines ruhig gehaltenen Handys mit einem Klopfer bei
/// [knockAtMs], beginnend bei [startMs].
List<AccelerationSample> _knock({double startMs = 0, double knockAtMs = 203}) {
  return [
    for (var ms = startMs; ms <= startMs + 400; ms += 10)
      AccelerationSample(
        timestamp: Duration(microseconds: (ms * 1000).round()),
        x: _pulse(ms - startMs - knockAtMs) * _gravity,
        y: 0,
        z: _gravity,
      ),
  ];
}

double _pulse(double t) => t < 0 || t > 15 ? 0 : 3 * math.sin(math.pi * t / 15);

void main() {
  late StreamController<AccelerationSample> sensor;
  late List<TuningForkStrike> strikes;
  late Duration now;
  late int listens;

  TuningForkMotionStrikes create({AccelerationSampleSource? samples}) {
    return TuningForkMotionStrikes(
      samples:
          samples ??
          () {
            listens++;
            return sensor.stream;
          },
      onStrike: strikes.add,
      clock: () => now,
    );
  }

  Future<void> emit(List<AccelerationSample> samples) async {
    samples.forEach(sensor.add);
    await pumpEventQueue();
  }

  setUp(() {
    sensor = StreamController<AccelerationSample>.broadcast();
    strikes = [];
    now = Duration.zero;
    listens = 0;
  });

  tearDown(() => sensor.close());

  test('meldet Anschläge erst nach start', () async {
    final motion = create();
    addTearDown(motion.dispose);

    await emit(_knock());
    expect(strikes, isEmpty);
    expect(motion.isListening, isFalse);

    motion.start();
    await emit(_knock(startMs: 1000));
    expect(strikes, hasLength(1));
    expect(strikes.single.intensity, greaterThan(0));
  });

  test('erkennt einen funktionierenden Sensor am ersten Messwert', () async {
    final motion = create()..start();
    addTearDown(motion.dispose);

    expect(motion.sensorState.value, TuningForkSensorState.unknown);
    await emit(_knock().take(1).toList());
    expect(motion.sensorState.value, TuningForkSensorState.available);
  });

  test('suppress blendet Anschläge kurz aus', () async {
    final motion = create()..start();
    addTearDown(motion.dispose);

    motion.suppress(const Duration(milliseconds: 400));
    await emit(_knock());
    expect(strikes, isEmpty);

    now = const Duration(milliseconds: 500);
    await emit(_knock(startMs: 1000));
    expect(strikes, hasLength(1));
  });

  test('ein späteres suppress verkürzt eine laufende Pause nicht', () async {
    final motion = create()..start();
    addTearDown(motion.dispose);

    motion
      ..suppress(const Duration(seconds: 2))
      ..suppress(const Duration(milliseconds: 100));
    now = const Duration(milliseconds: 500);
    await emit(_knock());
    expect(strikes, isEmpty);
  });

  test('stop beendet das Zuhören, start beginnt ohne alten Verlauf', () async {
    final motion = create()..start();
    addTearDown(motion.dispose);

    await motion.stop();
    expect(motion.isListening, isFalse);
    expect(sensor.hasListener, isFalse);
    await emit(_knock());
    expect(strikes, isEmpty);

    // Ohne Zurücksetzen läge der neue Verlauf "vor" dem alten.
    motion.start();
    await emit(_knock(startMs: 0));
    expect(strikes, hasLength(1));
    expect(listens, 2);
  });

  test('ein Sensorfehler beendet das Zuhören ohne Ausnahme', () async {
    final motion = create()..start();
    addTearDown(motion.dispose);
    await emit(_knock().take(1).toList());

    sensor.addError(StateError('Kein Sensor'));
    await pumpEventQueue();

    expect(motion.isListening, isFalse);
    expect(motion.sensorState.value, TuningForkSensorState.unavailable);
  });

  test('auch ein sofort scheiternder Sensor wird abgefangen', () async {
    final motion = create(samples: () => throw StateError('Kein Plugin'));
    addTearDown(motion.dispose);

    motion.start();

    expect(motion.isListening, isFalse);
    expect(motion.sensorState.value, TuningForkSensorState.unavailable);
  });
}
