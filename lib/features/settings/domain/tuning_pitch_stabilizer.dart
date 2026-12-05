import 'package:chronoapp/features/settings/domain/tuning_pitch_label.dart';
import 'package:chronoapp/features/settings/domain/tuning_pitch_reading.dart';

/// Hält die angezeigte Note stabil, auch wenn Vibrato die Frequenz schwankt.
class TuningPitchStabilizer {
  TuningPitchStabilizer({
    this.noteSwitchMarginCents = 40,
    this.symbolThresholdCents = 35,
  });

  /// Zusätzlicher Abstand zur Notengrenze, bevor die Anzeige umspringt.
  final double noteSwitchMarginCents;

  /// Abweichung in Cent, ab der ♯/♭ erscheint.
  final double symbolThresholdCents;

  int? _lockedMidi;

  void reset() {
    _lockedMidi = null;
  }

  TuningPitchLabel? labelForFrequency(double? frequencyHz) {
    final reading = readingForFrequency(frequencyHz);
    if (reading == null) return null;

    return tuningPitchLabelForFrequency(
      reading.frequency,
      lockedMidiNote: reading.midiNote,
      symbolThresholdCents: symbolThresholdCents,
      displayTemperedFrequency: true,
    );
  }

  /// Gemessene Tonhöhe mit stabil gehaltenem Ton; `null` setzt zurück.
  TuningPitchReading? readingForFrequency(double? frequencyHz) {
    if (frequencyHz == null) {
      reset();
      return null;
    }

    final midiFloat = tuningMidiFloatForFrequency(frequencyHz);
    final midiNote = _resolveLockedMidi(midiFloat, _lockedMidi);
    _lockedMidi = midiNote;
    return TuningPitchReading(frequency: frequencyHz, midiNote: midiNote);
  }

  int _resolveLockedMidi(double midiFloat, int? current) {
    if (current == null) {
      return midiFloat.round();
    }

    final nearest = midiFloat.round();
    if (nearest == current) {
      return current;
    }

    final marginSemitones = noteSwitchMarginCents / 100;
    if (nearest > current) {
      final switchThreshold = current + 0.5 + marginSemitones;
      return midiFloat >= switchThreshold ? nearest : current;
    }

    final switchThreshold = current - 0.5 - marginSemitones;
    return midiFloat <= switchThreshold ? nearest : current;
  }
}
