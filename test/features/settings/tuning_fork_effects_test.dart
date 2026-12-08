import 'package:chronoapp/features/settings/domain/tuning_fork_resonance.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_fork_effects.dart';
import 'package:flutter_test/flutter_test.dart';

Duration _ms(num milliseconds) =>
    Duration(microseconds: (milliseconds * 1000).round());

TuningForkImpact _impact(double level, {num atMs = 0}) =>
    TuningForkImpact(at: _ms(atMs), level: level);

TuningForkWavefront _wave(double level, {num atMs = 0}) =>
    TuningForkWavefront(at: _ms(atMs), level: level);

/// Größte Verschiebung der Gabel nach links in den ersten 200 Millisekunden.
double _farthestPush(double level) {
  var farthest = 0.0;
  for (var ms = 0; ms <= 200; ms++) {
    final recoil = tuningForkRecoil([_impact(level)], _ms(ms));
    if (-recoil.dx > farthest) farthest = -recoil.dx;
  }
  return farthest;
}

void main() {
  group('Rückstoß', () {
    test('ohne Anschlag steht die Gabel still', () {
      final recoil = tuningForkRecoil(const [], _ms(100));

      expect(recoil.dx, 0);
      expect(recoil.dy, 0);
      expect(recoil.angle, 0);
    });

    test('der Schlag auf den rechten Zinken schiebt die Gabel nach links', () {
      final recoil = tuningForkRecoil([_impact(1)], _ms(30));

      expect(recoil.dx, lessThan(-3));
      expect(recoil.dy, 0);
      expect(recoil.angle, lessThan(0));
    });

    test('der Schub beginnt sanft, ohne Sprung', () {
      final recoil = tuningForkRecoil([_impact(1)], Duration.zero);

      expect(recoil.dx, 0);
      expect(recoil.angle, 0);
    });

    test('ein harter Schlag schiebt fühlbar, aber nicht übertrieben', () {
      expect(_farthestPush(1), inInclusiveRange(3, 12));
    });

    test('ein stärkerer Anschlag schiebt die Gabel proportional weiter', () {
      final full = _farthestPush(1);

      expect(_farthestPush(0.5), closeTo(full * 0.5, 0.02));
      expect(_farthestPush(0.25), closeTo(full * 0.25, 0.02));
    });

    test('die Gabel wippt nach dem ersten Ausschlag zurück', () {
      final pushed = tuningForkRecoil([_impact(1)], _ms(30));
      final back = tuningForkRecoil([_impact(1)], _ms(100));

      expect(pushed.dx, lessThan(0));
      expect(back.dx, greaterThan(0));
    });

    test('nach weniger als einer Sekunde ist sie wieder zur Ruhe gekommen', () {
      final nearlyStill = tuningForkRecoil([_impact(1)], _ms(790));
      final still = tuningForkRecoil([_impact(1)], _ms(900));

      expect(nearlyStill.dx.abs(), lessThan(0.01));
      expect(nearlyStill.angle.abs(), lessThan(0.0005));
      expect(still.dx, 0);
      expect(still.angle, 0);
    });

    test('ein Anschlag in der Zukunft wirkt noch nicht', () {
      final recoil = tuningForkRecoil([_impact(1, atMs: 500)], _ms(300));

      expect(recoil.dx, 0);
      expect(recoil.angle, 0);
    });

    test('mehrere Anschläge überlagern sich', () {
      final first = _impact(0.8);
      final second = _impact(0.5, atMs: 120);
      const now = Duration(milliseconds: 150);

      final both = tuningForkRecoil([first, second], now);
      final onlyFirst = tuningForkRecoil([first], now);
      final onlySecond = tuningForkRecoil([second], now);

      expect(both.dx, closeTo(onlyFirst.dx + onlySecond.dx, 1e-9));
      expect(both.angle, closeTo(onlyFirst.angle + onlySecond.angle, 1e-9));
    });
  });

  group('Lichtblitz', () {
    test('ist beim Anschlag am hellsten und entspricht dessen Stärke', () {
      expect(tuningForkFlash(_impact(1), Duration.zero), 1);
      expect(tuningForkFlash(_impact(0.6), Duration.zero), closeTo(0.6, 1e-12));
    });

    test('verblasst schnell', () {
      var previous = double.infinity;
      for (var ms = 0; ms <= 400; ms += 20) {
        final flash = tuningForkFlash(_impact(1), _ms(ms));

        expect(flash, lessThan(previous));
        previous = flash;
      }
      expect(tuningForkFlash(_impact(1), _ms(70)), closeTo(0.37, 0.01));
    });

    test('ist vor dem Anschlag und lange danach nicht zu sehen', () {
      expect(tuningForkFlash(_impact(1, atMs: 100), _ms(50)), 0);
      expect(tuningForkFlash(_impact(1), _ms(500)), 0);
    });

    test('ein leiser Anschlag blitzt schwächer', () {
      final soft = tuningForkFlash(_impact(0.3), _ms(40));
      final hard = tuningForkFlash(_impact(1), _ms(40));

      expect(soft, closeTo(hard * 0.3, 1e-12));
    });
  });

  group('Stoßwelle', () {
    test('beginnt klein und hell an der Spitze', () {
      final shock = tuningForkShock(_impact(1), Duration.zero)!;

      expect(shock.radius, closeTo(14, 1e-9));
      expect(shock.opacity, closeTo(0.7, 1e-9));
      expect(shock.width, greaterThan(4));
    });

    test('breitet sich aus und wird dabei blasser und dünner', () {
      var radius = 0.0;
      var opacity = double.infinity;
      var width = double.infinity;
      for (var ms = 0; ms < 450; ms += 15) {
        final shock = tuningForkShock(_impact(1), _ms(ms))!;

        expect(shock.radius, greaterThanOrEqualTo(radius));
        expect(shock.opacity, lessThanOrEqualTo(opacity));
        expect(shock.width, lessThanOrEqualTo(width));
        radius = shock.radius;
        opacity = shock.opacity;
        width = shock.width;
      }
      expect(radius, greaterThan(100));
    });

    test('ist vor dem Anschlag und nach knapp einer halben Sekunde weg', () {
      expect(tuningForkShock(_impact(1, atMs: 100), _ms(50)), isNull);
      expect(tuningForkShock(_impact(1), _ms(450)), isNull);
      expect(tuningForkShock(_impact(1), _ms(2000)), isNull);
    });

    test('ein harter Anschlag reicht weiter und leuchtet stärker', () {
      final soft = tuningForkShock(_impact(0.3), _ms(200))!;
      final hard = tuningForkShock(_impact(1), _ms(200))!;

      expect(hard.radius, greaterThan(soft.radius));
      expect(hard.opacity, greaterThan(soft.opacity * 3));
    });
  });

  group('Schallwelle', () {
    test('ist vor der Abgabe und nach ihrer Lebensdauer nicht zu sehen', () {
      expect(tuningForkWave(_wave(1, atMs: 100), _ms(50)), isNull);
      expect(tuningForkWave(_wave(1), tuningForkWaveLifetime), isNull);
      expect(tuningForkWave(_wave(1), const Duration(seconds: 3)), isNull);
    });

    test('setzt sanft ein und erreicht schnell ihre größte Helligkeit', () {
      final start = tuningForkWave(_wave(1), Duration.zero)!;
      final early = tuningForkWave(_wave(1), _ms(50))!;

      expect(start.opacity, 0);
      expect(early.opacity, inInclusiveRange(0.6, 0.8));
    });

    test('läuft gleichmäßig nach außen', () {
      var radius = 0.0;
      for (var ms = 0; ms < 850; ms += 50) {
        final wave = tuningForkWave(_wave(1), _ms(ms))!;

        expect(wave.radius, greaterThan(radius));
        radius = wave.radius;
      }
      final inner = tuningForkWave(_wave(1), _ms(100))!;
      final outer = tuningForkWave(_wave(1), _ms(200))!;
      final outermost = tuningForkWave(_wave(1), _ms(300))!;
      expect(
        outer.radius - inner.radius,
        closeTo(outermost.radius - outer.radius, 1e-9),
      );
    });

    test('verblasst auf dem Weg und wird dünner', () {
      var opacity = double.infinity;
      var width = double.infinity;
      for (var ms = 50; ms < 850; ms += 50) {
        final wave = tuningForkWave(_wave(1), _ms(ms))!;

        expect(wave.opacity, lessThan(opacity));
        expect(wave.width, lessThan(width));
        opacity = wave.opacity;
        width = wave.width;
      }
      expect(tuningForkWave(_wave(1), _ms(845))!.opacity, lessThan(0.01));
    });

    test('eine laute Gabel sendet hellere Wellen als eine leise', () {
      final quiet = tuningForkWave(_wave(0.2), _ms(100))!;
      final loud = tuningForkWave(_wave(1), _ms(100))!;

      expect(loud.opacity, greaterThan(quiet.opacity * 2));
      expect(loud.radius, quiet.radius);
    });
  });

  test('nach dem Verklingen der Gabel sind noch Wellen unterwegs', () {
    expect(tuningForkAfterglow, tuningForkWaveLifetime);
    expect(tuningForkVisibleLevel, inExclusiveRange(0, 0.05));
  });
}
