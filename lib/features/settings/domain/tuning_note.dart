import 'package:chronoapp/features/settings/domain/tuning_pitch_label.dart';

const tuningForkMinOctave = 2;
const tuningForkMaxOctave = 6;

/// Stammtöne in deutscher Schreibweise.
enum TuningNote {
  c('C', 0),
  d('D', 2),
  e('E', 4),
  f('F', 5),
  g('G', 7),
  a('A', 9),
  h('H', 11);

  const TuningNote(this.label, this.semitones);

  final String label;

  /// Abstand zum C derselben Oktave in Halbtönen.
  final int semitones;
}

/// Vorzeichen eines Tons.
enum TuningAccidental {
  flat('B-Vorzeichen', -1),
  natural('Ohne Vorzeichen', 0),
  sharp('Kreuz', 1);

  const TuningAccidental(this.label, this.semitones);

  final String label;
  final int semitones;
}

/// Ein Ton in Notenschrift: Stammton, Vorzeichen und Oktave (A4 = 440 Hz).
class TuningPitchName {
  const TuningPitchName(this.note, this.accidental, this.octave);

  /// Benennt die MIDI-Note [midi].
  ///
  /// Halbtöne werden mit Kreuz geschrieben. Bezeichnet [preferred] denselben
  /// Ton (in beliebiger Oktave), wird dessen Schreibweise übernommen, damit
  /// etwa ein gewähltes B auch als B erscheint.
  factory TuningPitchName.fromMidi(int midi, {TuningPitchName? preferred}) {
    final pitchClass = midi % 12;
    if (preferred != null && preferred.midi % 12 == pitchClass) {
      return TuningPitchName(
        preferred.note,
        preferred.accidental,
        _octaveFor(midi, preferred.note, preferred.accidental),
      );
    }
    for (final note in TuningNote.values) {
      if (note.semitones == pitchClass) {
        return TuningPitchName(
          note,
          TuningAccidental.natural,
          _octaveFor(midi, note, TuningAccidental.natural),
        );
      }
    }
    final note = TuningNote.values.lastWhere(
      (note) => note.semitones < pitchClass,
    );
    return TuningPitchName(
      note,
      TuningAccidental.sharp,
      _octaveFor(midi, note, TuningAccidental.sharp),
    );
  }

  final TuningNote note;
  final TuningAccidental accidental;
  final int octave;

  /// MIDI-Nummer des Tons (A4 = 69).
  int get midi => 12 * (octave + 1) + note.semitones + accidental.semitones;

  static int _octaveFor(
    int midi,
    TuningNote note,
    TuningAccidental accidental,
  ) => (midi - note.semitones - accidental.semitones) ~/ 12 - 1;

  @override
  bool operator ==(Object other) =>
      other is TuningPitchName &&
      other.note == note &&
      other.accidental == accidental &&
      other.octave == octave;

  @override
  int get hashCode => Object.hash(note, accidental, octave);
}

/// Ein verfügbarer Preset-Ton für den ganzzahligen Wert des Hertz-Reglers.
TuningPitchName? tuningForkPresetAt(
  double frequency, {
  TuningPitchName? preferred,
}) {
  if (!frequency.isFinite || frequency <= 0) return null;
  final midiFloat = tuningMidiFloatForFrequency(frequency);
  if (!midiFloat.isFinite) return null;
  final midi = midiFloat.round();
  if (tuningTemperedFrequencyHzForMidi(midi).roundToDouble() != frequency) {
    return null;
  }

  for (final pitch in [
    TuningPitchName.fromMidi(midi, preferred: preferred),
    TuningPitchName.fromMidi(midi),
    // Auch die chromatischen Randtöne C♭2 und H♯6 sind auswählbar.
    const TuningPitchName(
      TuningNote.c,
      TuningAccidental.flat,
      tuningForkMinOctave,
    ),
    const TuningPitchName(
      TuningNote.h,
      TuningAccidental.sharp,
      tuningForkMaxOctave,
    ),
  ]) {
    if (pitch.midi == midi &&
        pitch.octave >= tuningForkMinOctave &&
        pitch.octave <= tuningForkMaxOctave) {
      return pitch;
    }
  }
  return null;
}
