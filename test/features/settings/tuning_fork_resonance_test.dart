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

  group('tuningForkStrikeLevel', () {
    test('leichte Anschläge bleiben hörbar, kräftige klingen voll', () {
      expect(tuningForkStrikeLevel(0), 0.4);
      expect(tuningForkStrikeLevel(1), 1);
      expect(tuningForkStrikeLevel(0.25), closeTo(0.7, 1e-9));
    });

    test('begrenzt Werte außerhalb von 0 bis 1', () {
      expect(tuningForkStrikeLevel(-1), 0.4);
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

    test('ein erneuter Anschlag macht den Ton nicht leiser', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      final level = resonance.strike(
        frequency: _a4,
        level: 0.6,
        at: _seconds(0.3),
      );

      expect(level, closeTo(resonance.levelAt(_seconds(0.3)), 1e-9));
      expect(level, greaterThan(0.6));
    });

    test('ein deutlich schwächerer Stoß geht im Klang unter', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      expect(
        resonance.strike(frequency: _a4, level: 0.4, at: _seconds(0.1)),
        isNull,
      );
      // Der verworfene Stoß ändert den Klang nicht.
      expect(resonance.levelAt(_seconds(0.1)), closeTo(0.917, 1e-3));
    });

    test('nach dem Abklingen zählt auch ein leichter Anschlag', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      expect(
        resonance.strike(frequency: _a4, level: 0.4, at: _seconds(2)),
        0.4,
      );
    });

    test('eine andere Gabel beginnt ohne Nachklang', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero);

      expect(
        resonance.strike(frequency: 523.25, level: 0.4, at: _seconds(0.1)),
        0.4,
      );
    });

    test('nach silence beginnt der nächste Anschlag frisch', () {
      final resonance = TuningForkResonance()
        ..strike(frequency: _a4, level: 1, at: Duration.zero)
        ..silence();

      expect(resonance.levelAt(_seconds(0.1)), 0);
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
}
