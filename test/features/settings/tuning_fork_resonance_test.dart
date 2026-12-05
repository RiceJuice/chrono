import 'dart:math' as math;

import 'package:chronoapp/features/settings/domain/tuning_fork_resonance.dart';
import 'package:flutter_test/flutter_test.dart';

const _a4 = 440.0;

Duration _seconds(double seconds) =>
    Duration(microseconds: (seconds * Duration.microsecondsPerSecond).round());

void main() {
  group('tuningForkDecaySeconds', () {
    test('tiefe Gabeln klingen länger nach als hohe', () {
      expect(tuningForkDecaySeconds(_a4), closeTo(1.15, 1e-9));
      expect(tuningForkDecaySeconds(220), greaterThan(1.15));
      expect(tuningForkDecaySeconds(880), lessThan(1.15));
    });

    test('bleibt in einem hörbar sinnvollen Bereich', () {
      expect(tuningForkDecaySeconds(30), 1.5);
      expect(tuningForkDecaySeconds(20000), 0.8);
    });
  });

  group('tuningForkVisualFrequencyHz', () {
    test('wird mit der Tonhöhe leicht schneller', () {
      expect(tuningForkVisualFrequencyHz(_a4), closeTo(11, 1e-9));
      expect(
        tuningForkVisualFrequencyHz(220),
        lessThan(tuningForkVisualFrequencyHz(_a4)),
      );
      expect(
        tuningForkVisualFrequencyHz(880),
        greaterThan(tuningForkVisualFrequencyHz(_a4)),
      );
    });

    test('bleibt in einem für das Auge sinnvollen Bereich', () {
      expect(tuningForkVisualFrequencyHz(20), 7);
      expect(tuningForkVisualFrequencyHz(20000), 15);
    });
  });

  group('tuningForkStrikeLevel', () {
    test('leichte Anschläge bleiben hörbar, kräftige klingen voll', () {
      expect(tuningForkStrikeLevel(0), closeTo(0.22, 1e-9));
      expect(tuningForkStrikeLevel(1), 1);
    });

    test('wird mit der Anschlagstärke stetig lauter', () {
      var previous = -1.0;
      for (var i = 0; i <= 20; i++) {
        final level = tuningForkStrikeLevel(i / 20);
        expect(level, greaterThan(previous));
        previous = level;
      }
    });

    test('der Unterschied zwischen leicht und fest ist deutlich zu hören', () {
      // Mehr als 12 dB Unterschied in der Amplitude.
      expect(
        tuningForkStrikeLevel(1) / tuningForkStrikeLevel(0),
        greaterThan(4),
      );
      expect(tuningForkStrikeLevel(0.5), inExclusiveRange(0.55, 0.8));
    });

    test('begrenzt Werte außerhalb von 0 bis 1', () {
      expect(tuningForkStrikeLevel(-1), closeTo(0.22, 1e-9));
      expect(tuningForkStrikeLevel(3), 1);
    });
  });

  group('TuningForkResonance', () {
    test('klingt nach einem Anschlag exponentiell ab', () {
      final resonance = TuningForkResonance();
      expect(resonance.levelAt(Duration.zero), 0);

      expect(
        resonance.strike(frequency: _a4, level: 0.8, at: _seconds(1)),
        0.8,
      );
      expect(resonance.levelAt(_seconds(1)), 0.8);
      expect(resonance.levelAt(_seconds(2.15)), closeTo(0.8 / 2.71828, 1e-4));
    });

    test('ein zweiter Anschlag macht den Klang lauter', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 0.6, at: Duration.zero);
      final remaining = resonance.levelAt(_seconds(0.3));

      final level = resonance.strike(
        frequency: _a4,
        level: 0.6,
        at: _seconds(0.3),
      );

      // Zwei unabhängige Schwingungen addieren sich in der Energie.
      expect(level, closeTo(math.sqrt(remaining * remaining + 0.36), 1e-9));
      expect(level, greaterThan(remaining));
      expect(level, greaterThan(0.6));
      expect(resonance.levelAt(_seconds(0.3)), level);
    });

    test('mehr als die volle Lautstärke gibt die Gabel nicht her', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      expect(resonance.strike(frequency: _a4, level: 1, at: _seconds(0.2)), 1);
      expect(resonance.levelAt(_seconds(0.2)), 1);
    });

    test('zwei mittelstarke Anschläge erreichen zusammen das Maximum', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 0.75, at: Duration.zero);

      expect(
        resonance.strike(frequency: _a4, level: 0.75, at: _seconds(0.1)),
        1,
      );
    });

    test('ein deutlich schwächerer Stoß geht im Klang unter', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      expect(
        resonance.strike(frequency: _a4, level: 0.3, at: _seconds(0.1)),
        isNull,
      );
      // Der verworfene Stoß ändert den Klang nicht.
      expect(resonance.levelAt(_seconds(0.1)), closeTo(0.917, 1e-3));
      expect(resonance.impactsSince(Duration.zero), hasLength(1));
    });

    test('ein leichter Anschlag auf einen leiseren Rest zählt', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      // Nach gut einer Sekunde ist der Rest so leise, dass 0,3 mitzählt.
      final level = resonance.strike(
        frequency: _a4,
        level: 0.3,
        at: _seconds(1.2),
      );
      expect(level, isNotNull);
      expect(level, greaterThan(0.3));
    });

    test('nach dem Abklingen zählt auch ein leichter Anschlag', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      expect(
        resonance.strike(frequency: _a4, level: 0.4, at: _seconds(8)),
        closeTo(0.4, 0.005),
      );
    });

    test('ein Anschlag ohne Stärke ändert nichts', () {
      final resonance = TuningForkResonance();

      expect(
        resonance.strike(frequency: _a4, level: 0, at: Duration.zero),
        isNull,
      );
      expect(
        resonance.strike(frequency: _a4, level: double.nan, at: Duration.zero),
        isNull,
      );
      expect(resonance.levelAt(Duration.zero), 0);
    });

    test('eine andere Gabel beginnt ohne Nachklang', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      expect(
        resonance.strike(frequency: 523.25, level: 0.4, at: _seconds(0.1)),
        0.4,
      );
      expect(resonance.displacementAt(_seconds(0.1)), 0);
    });

    test('nach silence beginnt der nächste Anschlag frisch', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero)
        ..silence();

      expect(resonance.levelAt(_seconds(0.1)), 0);
      expect(resonance.impactsSince(Duration.zero), isEmpty);
      expect(
        resonance.strike(frequency: _a4, level: 0.4, at: _seconds(0.1)),
        0.4,
      );
    });

    test('audibleAbove liefert die Zeit bis zum Unterschreiten', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      final audible = resonance.audibleAbove(0.1, Duration.zero);
      expect(audible.inMilliseconds, closeTo(1150 * 2.302585, 2));
      expect(resonance.levelAt(audible), closeTo(0.1, 1e-4));
      expect(resonance.audibleAbove(0.1, _seconds(5)), Duration.zero);
      expect(
        TuningForkResonance().audibleAbove(0.1, Duration.zero),
        Duration.zero,
      );
    });
  });

  group('TuningForkResonance Ausschlag', () {
    test('ein kräftiger Anschlag schlägt weiter aus als ein leichter', () {
      double widestSwing(double level) {
        final resonance = TuningForkResonance()
          ..strike(frequency: _a4, level: level, at: Duration.zero);
        var widest = 0.0;
        for (var ms = 0; ms < 600; ms++) {
          widest = math.max(
            widest,
            resonance.displacementAt(Duration(milliseconds: ms)).abs(),
          );
        }
        return widest;
      }

      final light = widestSwing(0.3);
      final medium = widestSwing(0.6);
      final hard = widestSwing(1);
      expect(light, lessThan(medium));
      expect(medium, lessThan(hard));
      expect(hard, greaterThan(0.95));
      expect(hard / light, greaterThan(2.5));
    });

    test('beginnt in Ruhe und bleibt unter der Lautstärke', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 0.9, at: Duration.zero);

      expect(resonance.displacementAt(Duration.zero), 0);
      for (var ms = 0; ms < 3000; ms += 7) {
        final at = Duration(milliseconds: ms);
        expect(
          resonance.displacementAt(at).abs(),
          lessThanOrEqualTo(resonance.levelAt(at) + 1e-12),
        );
      }
    });

    test('die Zinken schwingen zuerst aufeinander zu', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      expect(
        resonance.displacementAt(const Duration(milliseconds: 10)),
        greaterThan(0),
      );
    });

    test(
      'ein weiterer Anschlag lässt die Zinken ohne Sprung weiterschwingen',
      () {
        for (final strikeMs in [40, 85, 130, 200, 333, 517]) {
          final resonance = TuningForkResonance()
            ..strike(frequency: _a4, level: 0.7, at: Duration.zero);
          final at = Duration(milliseconds: strikeMs);
          final before = resonance.displacementAt(at);
          const dt = Duration(microseconds: 500);
          final velocityBefore =
              resonance.displacementAt(at + dt) -
              resonance.displacementAt(at - dt);

          resonance.strike(frequency: _a4, level: 0.5, at: at);

          expect(
            resonance.displacementAt(at),
            closeTo(before, 1e-9),
            reason: 'Anschlag bei $strikeMs ms',
          );
          final velocityAfter =
              resonance.displacementAt(at + dt) -
              resonance.displacementAt(at - dt);
          // Die Zinken bewegen sich weiter in dieselbe Richtung.
          expect(
            velocityAfter.sign,
            velocityBefore.sign,
            reason: 'Richtung bei $strikeMs ms',
          );
        }
      },
    );

    test('nach einem weiteren Anschlag schwingen die Zinken weiter aus', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 0.5, at: Duration.zero);
      double widest(Duration from) {
        var widest = 0.0;
        for (var ms = 0; ms < 200; ms++) {
          widest = math.max(
            widest,
            resonance.displacementAt(from + Duration(milliseconds: ms)).abs(),
          );
        }
        return widest;
      }

      final before = widest(_seconds(0.25));
      resonance.strike(frequency: _a4, level: 0.9, at: _seconds(0.25));

      expect(widest(_seconds(0.25)), greaterThan(before * 1.3));
    });
  });

  group('TuningForkResonance Anschläge', () {
    test('merkt sich die Anschläge mit ihrer Stärke', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 0.6, at: Duration.zero)
        ..strike(frequency: _a4, level: 0.9, at: _seconds(0.25));

      final impacts = resonance.impactsSince(Duration.zero);
      expect(impacts.map((impact) => impact.level), [0.6, 0.9]);
      expect(impacts.last.at, _seconds(0.25));
      expect(resonance.impactsSince(_seconds(0.1)), hasLength(1));
    });

    test('vergisst alte Anschläge', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 0.6, at: Duration.zero)
        ..strike(frequency: _a4, level: 0.6, at: _seconds(5))
        ..strike(frequency: _a4, level: 0.6, at: _seconds(8));

      final impacts = resonance.impactsSince(Duration.zero);
      expect(impacts.map((impact) => impact.at), [_seconds(5), _seconds(8)]);
    });

    test('behält einen Abschnitt, solange sein Nachfolger jung ist', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero)
        ..strike(frequency: _a4, level: 0.4, at: _seconds(2.3));

      // Die Wellen aus dem ersten Abschnitt sind noch zu sehen.
      expect(
        resonance.wavefronts(from: _seconds(1.6), to: _seconds(2.3)),
        isNotEmpty,
      );
      expect(resonance.levelAt(_seconds(2.2)), greaterThan(0.1));
    });

    test('isVibratingAt endet mit dem Abklingen', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      expect(resonance.isVibratingAt(_seconds(1)), isTrue);
      expect(resonance.isVibratingAt(_seconds(10)), isFalse);
      expect(TuningForkResonance().isVibratingAt(Duration.zero), isFalse);
    });

    test('die Schwingungsgeschwindigkeit der Zeitlupe folgt der Gabel', () {
      final resonance = TuningForkResonance();
      expect(resonance.visualFrequencyHz, closeTo(11, 1e-9));

      resonance.strike(frequency: 880, level: 0.5, at: Duration.zero);

      expect(
        resonance.visualFrequencyHz,
        closeTo(tuningForkVisualFrequencyHz(880), 1e-9),
      );
    });
  });

  group('TuningForkResonance Verlauf', () {
    test('frühere Zeitpunkte behalten ihren Klang nach einem Anschlag', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 0.6, at: Duration.zero);
      final level = resonance.levelAt(_seconds(0.2));
      final displacement = resonance.displacementAt(_seconds(0.2));

      resonance.strike(frequency: _a4, level: 0.9, at: _seconds(0.3));

      expect(resonance.levelAt(_seconds(0.2)), closeTo(level, 1e-12));
      expect(
        resonance.displacementAt(_seconds(0.2)),
        closeTo(displacement, 1e-12),
      );
      expect(
        resonance.levelAt(_seconds(0.3)),
        greaterThan(resonance.levelAt(_seconds(0.299))),
      );
    });

    test('vor dem ersten Anschlag ist die Gabel still', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 0.6, at: _seconds(1));

      expect(resonance.levelAt(_seconds(0.5)), 0);
      expect(resonance.displacementAt(_seconds(0.5)), 0);
      expect(resonance.visualPhaseAt(_seconds(0.5)), 0);
    });

    test('ein Anschlag in der Vergangenheit läuft nicht rückwärts', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 0.6, at: _seconds(1));

      resonance.strike(frequency: _a4, level: 0.6, at: _seconds(0.5));

      final impacts = resonance.impactsSince(Duration.zero);
      expect(impacts.map((impact) => impact.at), [_seconds(1), _seconds(1)]);
    });

    test('nach vielen Anschlägen bleibt der Verlauf begrenzt', () {
      final resonance = TuningForkResonance();
      for (var i = 0; i < 60; i++) {
        resonance.strike(
          frequency: _a4,
          level: 0.5,
          at: Duration(milliseconds: 20 * i),
        );
      }

      expect(
        resonance.impactsSince(Duration.zero).length,
        lessThanOrEqualTo(16),
      );
      expect(resonance.levelAt(_seconds(1.2)), greaterThan(0.9));
    });
  });

  group('TuningForkResonance Schallwellen', () {
    final period = 1 / tuningForkVisualFrequencyHz(_a4);

    double seconds(Duration duration) =>
        duration.inMicroseconds / Duration.microsecondsPerSecond;

    test('ohne Anschlag gibt die Gabel keine Wellen ab', () {
      expect(
        TuningForkResonance().wavefronts(from: Duration.zero, to: _seconds(3)),
        isEmpty,
      );
    });

    test('gibt pro Schwingung eine Welle ab', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      final waves = resonance.wavefronts(from: Duration.zero, to: _seconds(2));

      expect(waves.length, inInclusiveRange(21, 23));
      for (var i = 1; i < waves.length; i++) {
        expect(
          seconds(waves[i].at - waves[i - 1].at),
          closeTo(period, 1e-4),
          reason: 'Abstand der Welle $i',
        );
      }
    });

    test('Wellen entstehen beim weitesten Ausschlag nach außen', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 0.8, at: Duration.zero);

      final waves = resonance.wavefronts(from: Duration.zero, to: _seconds(2));

      expect(waves, isNotEmpty);
      for (final wave in waves) {
        expect(
          resonance.displacementAt(wave.at),
          closeTo(-wave.level, 1e-4),
          reason: 'Welle bei ${wave.at}',
        );
      }
    });

    test('die Wellen werden mit dem Abklingen leiser', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      final waves = resonance.wavefronts(from: Duration.zero, to: _seconds(3));

      for (var i = 1; i < waves.length; i++) {
        expect(waves[i].level, lessThan(waves[i - 1].level));
      }
      expect(waves.first.level, greaterThan(0.9));
      expect(waves.last.level, lessThan(0.15));
    });

    test('liefert nur Wellen aus dem gefragten Zeitraum', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      final waves = resonance.wavefronts(
        from: _seconds(0.5),
        to: _seconds(1.0),
      );

      expect(waves.length, inInclusiveRange(5, 6));
      for (final wave in waves) {
        expect(wave.at, greaterThanOrEqualTo(_seconds(0.5)));
        expect(wave.at, lessThanOrEqualTo(_seconds(1.0)));
      }
      expect(resonance.wavefronts(from: _seconds(4), to: _seconds(3)), isEmpty);
    });

    test('ein weiterer Anschlag lässt keine Welle doppelt entstehen', () {
      for (final strikeMs in [210, 237, 262, 301]) {
        final resonance = TuningForkResonance()
          ..strike(frequency: _a4, level: 0.6, at: Duration.zero)
          ..strike(
            frequency: _a4,
            level: 0.8,
            at: Duration(milliseconds: strikeMs),
          );

        final waves = resonance.wavefronts(
          from: Duration.zero,
          to: _seconds(1),
        );

        for (var i = 1; i < waves.length; i++) {
          final gap = seconds(waves[i].at - waves[i - 1].at);
          expect(
            gap,
            inInclusiveRange(period * 0.4, period * 1.6),
            reason: 'Anschlag bei $strikeMs ms, Welle $i',
          );
        }
      }
    });

    test('Wellen vor einem späteren Anschlag behalten ihre Lautstärke', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 0.5, at: Duration.zero);
      final early = resonance
          .wavefronts(from: Duration.zero, to: _seconds(0.25))
          .map((wave) => wave.level)
          .toList();

      resonance.strike(frequency: _a4, level: 1, at: _seconds(0.3));

      final after = resonance
          .wavefronts(from: Duration.zero, to: _seconds(0.25))
          .map((wave) => wave.level)
          .toList();
      expect(after, early);
    });
  });
}
