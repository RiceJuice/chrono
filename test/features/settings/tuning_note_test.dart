import 'package:chronoapp/features/settings/domain/tuning_note.dart';
import 'package:chronoapp/features/settings/domain/tuning_pitch_reading.dart';
import 'package:chronoapp/features/settings/domain/tuning_pitch_stabilizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TuningPitchName', () {
    test('midi folgt der Notenschrift mit A4 = 69', () {
      expect(
        const TuningPitchName(TuningNote.a, TuningAccidental.natural, 4).midi,
        69,
      );
      expect(
        const TuningPitchName(TuningNote.c, TuningAccidental.natural, 4).midi,
        60,
      );
      expect(
        const TuningPitchName(TuningNote.h, TuningAccidental.flat, 3).midi,
        58,
      );
    });

    test('benennt Stammtöne deutsch und Halbtöne mit Kreuz', () {
      expect(
        TuningPitchName.fromMidi(71),
        const TuningPitchName(TuningNote.h, TuningAccidental.natural, 4),
      );
      expect(
        TuningPitchName.fromMidi(70),
        const TuningPitchName(TuningNote.a, TuningAccidental.sharp, 4),
      );
      expect(
        TuningPitchName.fromMidi(61),
        const TuningPitchName(TuningNote.c, TuningAccidental.sharp, 4),
      );
      expect(
        TuningPitchName.fromMidi(43),
        const TuningPitchName(TuningNote.g, TuningAccidental.natural, 2),
      );
    });

    test('übernimmt die Schreibweise des gewählten Tons in jeder Oktave', () {
      const bFlat = TuningPitchName(TuningNote.h, TuningAccidental.flat, 4);

      expect(
        TuningPitchName.fromMidi(58, preferred: bFlat),
        const TuningPitchName(TuningNote.h, TuningAccidental.flat, 3),
      );
      expect(
        TuningPitchName.fromMidi(69, preferred: bFlat),
        const TuningPitchName(TuningNote.a, TuningAccidental.natural, 4),
      );
    });

    test('Oktavgrenzen bei Ces und His bleiben korrekt', () {
      const cFlat = TuningPitchName(TuningNote.c, TuningAccidental.flat, 4);
      const hSharp = TuningPitchName(TuningNote.h, TuningAccidental.sharp, 3);

      expect(TuningPitchName.fromMidi(59, preferred: cFlat), cFlat);
      expect(TuningPitchName.fromMidi(60, preferred: hSharp), hSharp);
    });
  });

  test('ganze Hertz treffen nur verfügbare, gleich gerundete Presets', () {
    const aFlat = TuningPitchName(TuningNote.a, TuningAccidental.flat, 4);

    expect(tuningForkPresetAt(415, preferred: aFlat), aFlat);
    expect(tuningForkPresetAt(442), isNull);
    expect(
      tuningForkPresetAt(62),
      const TuningPitchName(TuningNote.c, TuningAccidental.flat, 2),
    );
    expect(
      tuningForkPresetAt(2093),
      const TuningPitchName(TuningNote.h, TuningAccidental.sharp, 6),
    );
  });

  group('TuningPitchReading', () {
    test('misst die Abweichung in Cent', () {
      const reading = TuningPitchReading(frequency: 440, midiNote: 69);
      expect(reading.cents, closeTo(0, 1e-9));
      expect(reading.isInTune, isTrue);

      const flat = TuningPitchReading(frequency: 435, midiNote: 69);
      expect(flat.cents, closeTo(-19.78, 0.01));
      expect(flat.isInTune, isFalse);

      const sharp = TuningPitchReading(frequency: 442, midiNote: 69);
      expect(sharp.cents, closeTo(7.85, 0.01));
      expect(sharp.isInTune, isTrue);
    });
  });

  group('TuningPitchStabilizer.readingForFrequency', () {
    test('behält die gemessene Frequenz und hält den Ton stabil', () {
      final stabilizer = TuningPitchStabilizer();

      final first = stabilizer.readingForFrequency(438)!;
      expect(first.frequency, 438);
      expect(first.midiNote, 69);

      // Knapp über der Halbtonmitte bleibt der Ton gleich ...
      final wobble = stabilizer.readingForFrequency(455)!;
      expect(wobble.midiNote, 69);
      expect(wobble.cents, greaterThan(50));

      // ... erst eine klare Bewegung wechselt ihn.
      expect(stabilizer.readingForFrequency(466)!.midiNote, 70);
    });

    test('null setzt zurück', () {
      final stabilizer = TuningPitchStabilizer()..readingForFrequency(455);

      expect(stabilizer.readingForFrequency(null), isNull);
      expect(stabilizer.readingForFrequency(455)!.midiNote, 70);
    });
  });
}
