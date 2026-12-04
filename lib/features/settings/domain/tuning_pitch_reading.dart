import 'package:chronoapp/features/settings/domain/tuning_pitch_label.dart';

/// Abweichung in Cent, bis zu der ein gesungener Ton als sauber gilt.
const tuningInTuneCents = 10.0;

/// Gemessene Tonhöhe beim Singen.
class TuningPitchReading {
  const TuningPitchReading({required this.frequency, required this.midiNote});

  /// Gemessene Frequenz in Hz.
  final double frequency;

  /// Erkannter temperierter Ton (A4 = 69).
  final int midiNote;

  /// Abweichung vom erkannten Ton in Cent; negativ heißt zu tief.
  double get cents => (tuningMidiFloatForFrequency(frequency) - midiNote) * 100;

  bool get isInTune => cents.abs() <= tuningInTuneCents;
}
