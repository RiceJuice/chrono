import 'dart:math' as math;

import 'package:chronoapp/features/settings/domain/tuning_fork_strike_detector.dart';
import 'package:flutter_test/flutter_test.dart';

const _gravity = 9.80665;

/// Beschleunigung in g.
typedef _Accel = ({double x, double y, double z});

const _still = (x: 0.0, y: 0.0, z: 1.0);

_Accel _plus(_Accel a, _Accel b) => (x: a.x + b.x, y: a.y + b.y, z: a.z + b.z);

/// Halbsinus-Stoß: so sieht ein kurzer Aufprall im Beschleunigungssensor aus.
_Accel _pulse(
  double ms, {
  required double startMs,
  required double peak,
  double widthMs = 15,
  _Accel direction = (x: 1.0, y: 0.0, z: 0.0),
}) {
  final t = ms - startMs;
  if (t < 0 || t > widthMs) return (x: 0, y: 0, z: 0);
  final value = peak * math.sin(math.pi * t / widthMs);
  return (
    x: direction.x * value,
    y: direction.y * value,
    z: direction.z * value,
  );
}

/// Zeichnet ein Signal mit [rateHz] auf; die Zeit in ms beginnt bei 0.
List<AccelerationSample> _record(
  double durationMs,
  _Accel Function(double ms) signal, {
  int rateHz = 100,
  double noise = 0.01,
  int seed = 1,
}) {
  final random = math.Random(seed);
  final stepMs = 1000 / rateHz;
  return [
    for (var ms = 0.0; ms <= durationMs; ms += stepMs)
      () {
        final value = signal(ms);
        double jitter() => (random.nextDouble() * 2 - 1) * noise;
        return AccelerationSample(
          timestamp: Duration(microseconds: (ms * 1000).round()),
          x: (value.x + jitter()) * _gravity,
          y: (value.y + jitter()) * _gravity,
          z: (value.z + jitter()) * _gravity,
        );
      }(),
  ];
}

List<TuningForkStrike> _strikes(
  List<AccelerationSample> samples, {
  TuningForkStrikeDetector? detector,
}) {
  final effective = detector ?? TuningForkStrikeDetector();
  return [for (final sample in samples) ?effective.add(sample)];
}

void main() {
  group('TuningForkStrikeDetector erkennt Anschläge', () {
    test('ein kräftiger Klopfer löst genau einen Anschlag aus', () {
      final strikes = _strikes(
        _record(1000, (ms) => _plus(_still, _pulse(ms, startMs: 503, peak: 3))),
      );

      expect(strikes, hasLength(1));
      final strike = strikes.single;
      expect(strike.timestamp.inMilliseconds, closeTo(510, 1));
      expect(strike.strength, closeTo(3, 0.15));
      expect(strike.intensity, inExclusiveRange(0, 1));
    });

    test('ein Aufprall am Ende eines Schwungs wird erkannt', () {
      // Der Arm schwingt das Handy zum Knie (2 Hz, 1 g), dann der Aufprall.
      _Accel swing(double ms) => (
        x: ms >= 300 && ms < 550
            ? math.sin(2 * math.pi * 2 * (ms - 300) / 1000)
            : 0.0,
        y: 0.0,
        z: 1.0,
      );
      final strikes = _strikes(
        _record(
          900,
          (ms) => _plus(
            swing(ms),
            _pulse(ms, startMs: 546, peak: -3.5, widthMs: 20),
          ),
        ),
      );

      expect(strikes, hasLength(1));
    });

    test('ein über mehrere Messwerte verteilter Aufprall zählt voll', () {
      final strikes = _strikes(
        _record(
          800,
          (ms) => _plus(_still, _pulse(ms, startMs: 404, peak: 3, widthMs: 35)),
        ),
      );

      expect(strikes, hasLength(1));
      expect(strikes.single.strength, greaterThan(2.7));
    });

    test('ein Aufprall mit flachem Anstieg wird ab seinem Beginn gemessen', () {
      // Der erste Messwert im Aufprall liegt noch unter der Auslöseschwelle.
      final strikes = _strikes(
        _record(
          800,
          (ms) => _plus(_still, _pulse(ms, startMs: 407, peak: 2, widthMs: 30)),
          noise: 0,
        ),
      );

      expect(strikes, hasLength(1));
      expect(strikes.single.timestamp.inMilliseconds, 410);
      expect(strikes.single.strength, closeTo(2, 0.1));
    });

    test('Abprallen direkt danach zählt nicht als zweiter Anschlag', () {
      final strikes = _strikes(
        _record(
          1200,
          (ms) => _plus(
            _still,
            _plus(
              _pulse(ms, startMs: 303, peak: 3),
              _pulse(ms, startMs: 383, peak: -2),
            ),
          ),
        ),
      );

      expect(strikes, hasLength(1));
    });

    test('zwei Klopfer mit Abstand ergeben zwei Anschläge', () {
      final strikes = _strikes(
        _record(
          1600,
          (ms) => _plus(
            _still,
            _plus(
              _pulse(ms, startMs: 303, peak: 3),
              _pulse(ms, startMs: 903, peak: 3),
            ),
          ),
        ),
      );

      expect(strikes, hasLength(2));
    });

    test('zwei Klopfer kurz hintereinander ergeben zwei Anschläge', () {
      // Wie bei einer echten Stimmgabel: gleich noch einmal anschlagen.
      for (final gapMs in [200, 260, 350]) {
        final strikes = _strikes(
          _record(
            1200,
            (ms) => _plus(
              _still,
              _plus(
                _pulse(ms, startMs: 303, peak: 3),
                _pulse(ms, startMs: 303.0 + gapMs, peak: 2.4),
              ),
            ),
          ),
        );

        expect(strikes, hasLength(2), reason: 'Abstand $gapMs ms');
        final gap = strikes.last.timestamp - strikes.first.timestamp;
        expect(gap.inMilliseconds, closeTo(gapMs, 10));
        expect(strikes.last.strength, closeTo(2.4, 0.2));
      }
    });

    test('ein Abprallen nach 120 ms zählt noch nicht als zweiter Anschlag', () {
      final strikes = _strikes(
        _record(
          1200,
          (ms) => _plus(
            _still,
            _plus(
              _pulse(ms, startMs: 303, peak: 3),
              _pulse(ms, startMs: 423, peak: -2.5),
            ),
          ),
        ),
      );

      expect(strikes, hasLength(1));
    });

    test('auch stärkere Klopfer bleiben vor der Sättigung unterscheidbar', () {
      double intensityFor(double peak) => _strikes(
        _record(
          800,
          (ms) => _plus(_still, _pulse(ms, startMs: 403, peak: peak)),
        ),
      ).single.intensity;

      expect(intensityFor(4.8), lessThan(intensityFor(5.5)));
      expect(intensityFor(5.5), lessThan(1));
      expect(intensityFor(7), 1);
    });

    test('kräftigere Anschläge ergeben eine höhere Intensität', () {
      double intensityFor(double peak) => _strikes(
        _record(
          800,
          (ms) => _plus(_still, _pulse(ms, startMs: 403, peak: peak)),
        ),
      ).single.intensity;

      final light = intensityFor(1.8);
      final medium = intensityFor(3);
      final hard = intensityFor(5);
      expect(light, lessThan(medium));
      expect(medium, lessThan(hard));
      expect(intensityFor(9), 1);
    });

    test('funktioniert auch mit 200 Hz und 50 Hz Abtastrate', () {
      final fast = _strikes(
        _record(
          800,
          (ms) => _plus(_still, _pulse(ms, startMs: 402, peak: 3)),
          rateHz: 200,
        ),
      );
      final slow = _strikes(
        _record(
          800,
          (ms) => _plus(_still, _pulse(ms, startMs: 405, peak: 3, widthMs: 40)),
          rateHz: 50,
        ),
      );

      expect(fast, hasLength(1));
      expect(slow, hasLength(1));
    });
  });

  group('TuningForkStrikeDetector ignoriert normale Bewegungen', () {
    test('ruhig gehaltenes Handy mit Sensorrauschen', () {
      expect(_strikes(_record(3000, (_) => _still, noise: 0.03)), isEmpty);
    });

    test('Drehen des Handys', () {
      // Die Schwerkraft wandert in 250 ms von z nach y.
      _Accel rotate(double ms) {
        final angle = (ms / 250).clamp(0.0, 1.0) * math.pi / 2;
        return (x: 0, y: math.sin(angle), z: math.cos(angle));
      }

      expect(_strikes(_record(1000, rotate)), isEmpty);
    });

    test('kräftiges Schütteln', () {
      expect(
        _strikes(
          _record(
            3000,
            (ms) =>
                (x: 3 * math.sin(2 * math.pi * 5 * ms / 1000), y: 0.0, z: 1.0),
          ),
        ),
        isEmpty,
      );
      expect(
        _strikes(
          _record(
            3000,
            (ms) => (
              x: 2.5 * math.sin(2 * math.pi * 7 * ms / 1000),
              y: 0.0,
              z: 1.0,
            ),
          ),
        ),
        isEmpty,
      );
    });

    test('Gehen mit dem Handy in der Hand', () {
      // Fersenaufsatz alle 500 ms, gedämpft durch den Arm.
      _Accel walk(double ms) => _plus(
        (x: 0, y: 0, z: 1 + 0.25 * math.sin(2 * math.pi * 2 * ms / 1000)),
        _pulse(ms % 500, startMs: 0, peak: 0.8, widthMs: 80, direction: _still),
      );

      expect(_strikes(_record(4000, walk)), isEmpty);
    });

    test('Fingertipps auf das Display', () {
      expect(
        _strikes(
          _record(
            2000,
            (ms) => _plus(
              _still,
              _pulse(ms % 300, startMs: 105, peak: 0.35, widthMs: 10),
            ),
          ),
        ),
        isEmpty,
      );
    });

    test(
      'Zurückfedern nach einem kleinen Stoß wirkt nicht wie ein Anschlag',
      () {
        // Die steigende Flanke bleibt unter der Auslöseschwelle; erst die
        // fallende Flanke weicht stark vom fortgeschriebenen Verlauf ab.
        for (final peak in [0.45, 0.6, 0.75]) {
          expect(
            _strikes(
              _record(
                800,
                (ms) => _plus(
                  _still,
                  _pulse(ms, startMs: 405, peak: peak, widthMs: 10),
                ),
                noise: 0,
              ),
            ),
            isEmpty,
            reason: 'Stoß mit $peak g',
          );
        }
      },
    );

    test('ein Fingertipp mit sanftem Anstieg wirkt nicht wie ein Anschlag', () {
      // Der Anstieg ist so gleichmäßig, dass er kaum als Ruck auffällt; die
      // fallende Flanke darf trotzdem nicht als Aufprall gelten.
      expect(
        _strikes(
          _record(
            800,
            (ms) => _plus(
              _still,
              _pulse(ms, startMs: 409, peak: 0.7, widthMs: 15.7),
            ),
          ),
        ),
        isEmpty,
      );
    });

    test('ein leichter Stoß unter der Anschlagstärke', () {
      expect(
        _strikes(
          _record(
            800,
            (ms) => _plus(_still, _pulse(ms, startMs: 403, peak: 1.1)),
          ),
        ),
        isEmpty,
      );
    });

    test('bei anhaltender Unruhe braucht es einen deutlicheren Anschlag', () {
      // Starkes Vibrieren, etwa im Bus: wechselt jede Messung um 0,3 g.
      _Accel vibration(double ms) =>
          (x: 0.15 * ((ms / 10).round().isEven ? 1 : -1), y: 0.0, z: 1.0);
      List<TuningForkStrike> knockDuringVibration(double peak) => _strikes(
        _record(
          2000,
          (ms) => _plus(vibration(ms), _pulse(ms, startMs: 1503, peak: peak)),
        ),
      );

      expect(knockDuringVibration(1.8), isEmpty);
      expect(knockDuringVibration(5), hasLength(1));
    });
  });

  group('TuningForkStrikeDetector Zeitstempel', () {
    test('eine Messlücke setzt den Verlauf zurück', () {
      // Während einer Pause wurde das Handy umgedreht.
      final before = _record(500, (_) => _still);
      final after = _record(500, (_) => (x: 0.0, y: 0.0, z: -1.0))
          .map(
            (sample) => AccelerationSample(
              timestamp: sample.timestamp + const Duration(milliseconds: 1000),
              x: sample.x,
              y: sample.y,
              z: sample.z,
            ),
          )
          .toList();

      expect(_strikes([...before, ...after]), isEmpty);
    });

    test('doppelte Zeitstempel werden übersprungen', () {
      final detector = TuningForkStrikeDetector();
      final samples = _record(
        800,
        (ms) => _plus(_still, _pulse(ms, startMs: 403, peak: 3)),
      );
      final strikes = <TuningForkStrike>[];
      for (final sample in samples) {
        for (var i = 0; i < 2; i++) {
          final strike = detector.add(sample);
          if (strike != null) strikes.add(strike);
        }
      }

      expect(strikes, hasLength(1));
    });

    test('reset beendet auch die Ruhezeit nach einem Anschlag', () {
      final detector = TuningForkStrikeDetector();
      final knock = _record(
        300,
        (ms) => _plus(_still, _pulse(ms, startMs: 103, peak: 3)),
      );

      expect(_strikes(knock, detector: detector), hasLength(1));
      detector.reset();
      expect(_strikes(knock, detector: detector), hasLength(1));
    });
  });
}
