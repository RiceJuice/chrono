import 'dart:math' as math;

import 'package:chronoapp/features/settings/domain/tuning_fork_resonance.dart';

/// Unter dieser Lautstärke ist an der Gabel nichts mehr zu sehen.
const tuningForkVisibleLevel = 0.012;

/// So lange ist eine abgegebene Schallwelle zu sehen.
const tuningForkWaveLifetime = Duration(milliseconds: 850);

/// So lange wirken ein Anschlag als Lichtblitz, Stoßwelle und Rückstoß nach.
const tuningForkImpactLifetime = Duration(milliseconds: 800);

/// Nach dem Verklingen der Gabel sind noch Wellen unterwegs.
const tuningForkAfterglow = tuningForkWaveLifetime;

const _recoilSwing = 7.0;
const _recoilTurn = 0.055;
const _recoilLifetimeSeconds = 0.8;
const _flashLifetimeSeconds = 0.4;
const _shockLifetimeSeconds = 0.45;

double _seconds(Duration duration) =>
    duration.inMicroseconds / Duration.microsecondsPerSecond;

/// Gedämpfte Schwingung nach einem Stoß: beginnt bei 0, hat ihren größten
/// Ausschlag bei 1 und klingt mit [decay] Sekunden Zeitkonstante ab.
double _damped(double age, {required double decay, required double hertz}) {
  final omega = 2 * math.pi * hertz;
  final peakAge = math.atan(omega * decay) / omega;
  final peak = math.exp(-peakAge / decay) * math.sin(omega * peakAge);
  return math.exp(-age / decay) * math.sin(omega * age) / peak;
}

/// Wie die ganze Gabel durch Anschläge ins Wanken kommt.
class TuningForkRecoil {
  const TuningForkRecoil({required this.dx, required this.dy, this.angle = 0});

  static const none = TuningForkRecoil(dx: 0, dy: 0);

  /// Verschiebung in Zeichnungseinheiten.
  final double dx;
  final double dy;

  /// Drehung im Bogenmaß, positiv im Uhrzeigersinn.
  final double angle;
}

/// Rückstoß der Gabel zum Zeitpunkt [now].
///
/// Ein Schlag auf den rechten Zinken schiebt die Gabel nach links und lässt
/// sie kurz um ihre Mitte wippen. Mehrere Anschläge überlagern sich.
TuningForkRecoil tuningForkRecoil(
  Iterable<TuningForkImpact> impacts,
  Duration now,
) {
  var dx = 0.0;
  var angle = 0.0;
  for (final impact in impacts) {
    final age = _seconds(now - impact.at);
    if (age < 0 || age > _recoilLifetimeSeconds) continue;
    dx -= _recoilSwing * impact.level * _damped(age, decay: 0.10, hertz: 7);
    angle -= _recoilTurn * impact.level * _damped(age, decay: 0.15, hertz: 5.5);
  }
  return TuningForkRecoil(dx: dx, dy: 0, angle: angle);
}

/// Helligkeit des Lichtblitzes beim Anschlag, von 0 bis 1.
double tuningForkFlash(TuningForkImpact impact, Duration now) {
  final age = _seconds(now - impact.at);
  if (age < 0 || age > _flashLifetimeSeconds) return 0;
  return impact.level * math.exp(-age / 0.07);
}

/// Ein Ring, der sich um die Gabel ausbreitet.
typedef TuningForkRing = ({double radius, double opacity, double width});

/// Stoßwelle des Anschlags zum Zeitpunkt [now]; `null`, wenn sie verklungen
/// ist.
TuningForkRing? tuningForkShock(TuningForkImpact impact, Duration now) {
  final age = _seconds(now - impact.at);
  if (age < 0 || age >= _shockLifetimeSeconds) return null;
  final fade = 1 - age / _shockLifetimeSeconds;
  return (
    radius: 14 + (64 + 76 * impact.level) * (1 - math.exp(-age / 0.09)),
    opacity: 0.7 * impact.level * fade * fade,
    width: 1.2 + 3.4 * fade,
  );
}

/// Schallwelle der Gabel zum Zeitpunkt [now]; `null`, wenn sie verklungen
/// ist.
///
/// Eine Welle beginnt knapp außerhalb der Zinken und wandert nach außen.
/// Lautere Wellen leuchten stärker.
TuningForkRing? tuningForkWave(TuningForkWavefront wave, Duration now) {
  final age = _seconds(now - wave.at);
  final lifetime = _seconds(tuningForkWaveLifetime);
  if (age < 0 || age >= lifetime) return null;
  final fade = 1 - age / lifetime;
  final onset = math.min(1.0, age / 0.05);
  return (
    radius: 74 + 210 * age,
    opacity: 0.8 * math.pow(wave.level, 0.8) * math.pow(fade, 1.4) * onset,
    width: 0.9 + 3.4 * fade,
  );
}
