import 'dart:math' as math;

import 'package:chronoapp/features/settings/domain/tuning_fork_resonance.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_fork_effects.dart';
import 'package:chronoapp/features/settings/presentation/widgets/tuning_fork_shape.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Die Stimmgabel mit ihrer Schwingung.
///
/// Die Zinken schwingen so weit und so lange, wie [resonance] es für die
/// Zeit [time] vorgibt. Je lauter der Klang, desto weiter schlagen sie aus.
/// Dazu kommen Lichtblitz und Rückstoß beim Anschlag sowie Schallwellen, die
/// bei jeder Schwingung nach außen laufen.
///
/// Die Zeichnung darf über die Fläche des Widgets hinausragen.
class TuningForkModel extends StatelessWidget {
  const TuningForkModel({
    super.key,
    required this.resonance,
    required this.time,
    this.tilt = TuningForkPainter.defaultTilt,
  });

  final TuningForkResonance resonance;

  /// Neigung der Gabel im Bogenmaß. 0 steht sie gerade.
  final double tilt;

  /// Aktuelle Zeit auf der Uhr der Resonanz. Ändert sie sich, zeichnet die
  /// Gabel neu.
  final ValueListenable<Duration> time;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RepaintBoundary(
      child: CustomPaint(
        painter: TuningForkPainter(
          resonance: resonance,
          time: time,
          accent: theme.colorScheme.primary,
          isDark: theme.brightness == Brightness.dark,
          tilt: tilt,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class TuningForkPainter extends CustomPainter {
  TuningForkPainter({
    required this.resonance,
    required this.time,
    required this.accent,
    required this.isDark,
    this.tilt = defaultTilt,
  }) : super(repaint: time);

  final TuningForkResonance resonance;
  final ValueListenable<Duration> time;
  final Color accent;
  final bool isDark;

  /// Neigung der Gabel im Bogenmaß.
  final double tilt;

  /// Leichte Schräglage, in der die Gabel auf der Stimmgabel-Seite steht.
  static const defaultTilt = 0.12;

  /// Anteil der kürzeren Seite, den die Gabel in der Höhe einnimmt.
  static const _forkFill = 0.9;

  /// Belichtungszeit für die Bewegungsunschärfe der Zinken.
  static const _exposure = Duration(milliseconds: 30);
  static const _maxGhosts = 6;

  /// Ab dieser Bewegung zwischen zwei Geisterbildern wird ein weiteres nötig.
  static const _ghostSpacing = 2.4;
  static const _depthLayers = 8;
  static const _wavesCenter = Offset(0, -68);
  static const _waveSpan = 0.4 * math.pi;

  /// Schallwellen leuchten im Dunkeln heller als die Akzentfarbe.
  Color get _waveColor => Color.lerp(accent, Colors.white, isDark ? 0.5 : 0)!;

  static const _steelLight = Color(0xFFEAF1F7);
  static const _steelMid = Color(0xFFB5C1CD);

  @override
  void paint(Canvas canvas, Size size) {
    final now = time.value;
    final level = resonance.levelAt(now);
    final impacts = resonance.impactsSince(now - tuningForkImpactLifetime);
    final recoil = tuningForkRecoil(impacts, now);
    final flash = impacts.fold<double>(
      0,
      (best, impact) => math.max(best, tuningForkFlash(impact, now)),
    );
    final scale =
        math.min(size.width, size.height) * _forkFill / TuningForkShape.height;

    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale);
    _paintAura(canvas, level, flash);
    canvas
      ..translate(recoil.dx, recoil.dy)
      ..rotate(tilt + recoil.angle);
    _paintWaves(canvas, now);
    for (final impact in impacts) {
      _paintShock(canvas, impact, now);
    }
    _paintFork(canvas, now);
    for (final impact in impacts) {
      _paintFlash(canvas, impact, now);
    }
    canvas.restore();
  }

  /// Ein Leuchten hinter der Gabel, das mit dem Klang stärker wird.
  void _paintAura(Canvas canvas, double level, double flash) {
    final strength = 0.2 * math.pow(level, 0.8) + 0.18 * flash;
    if (strength < 0.01) return;
    const center = Offset(0, -30);
    const radius = 230.0;
    final alpha = strength.clamp(0.0, 0.5);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(alpha: alpha),
            accent.withValues(alpha: alpha * 0.35),
            accent.withValues(alpha: 0),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  /// Schallwellen links und rechts der Zinken.
  void _paintWaves(Canvas canvas, Duration now) {
    final waves = resonance.wavefronts(
      from: now - tuningForkWaveLifetime,
      to: now,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final color = _waveColor;
    for (final wave in waves) {
      final ring = tuningForkWave(wave, now);
      if (ring == null || ring.opacity < 0.01) continue;
      final bounds = Rect.fromCircle(center: _wavesCenter, radius: ring.radius);
      // Erst ein weiches Leuchten, darauf die feine Linie.
      for (final (width, alpha) in [
        (ring.width * 2.8, ring.opacity * 0.22),
        (ring.width, ring.opacity),
      ]) {
        paint
          ..strokeWidth = width
          ..color = color.withValues(alpha: alpha.clamp(0, 1));
        canvas
          ..drawArc(bounds, -_waveSpan / 2, _waveSpan, false, paint)
          ..drawArc(bounds, math.pi - _waveSpan / 2, _waveSpan, false, paint);
      }
    }
  }

  void _paintShock(Canvas canvas, TuningForkImpact impact, Duration now) {
    final shock = tuningForkShock(impact, now);
    if (shock == null || shock.opacity < 0.01) return;
    canvas.drawCircle(
      tuningForkStrikePoint(0),
      shock.radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = shock.width
        ..color = _waveColor.withValues(alpha: shock.opacity.clamp(0, 1)),
    );
  }

  void _paintFork(Canvas canvas, Duration now) {
    const amplitude = TuningForkShape.maxTipDisplacement;
    final displacement = resonance.displacementAt(now) * amplitude;
    final silhouette = tuningForkSilhouette(displacement);

    canvas.drawPath(
      silhouette.shift(const Offset(8, 12)),
      Paint()
        ..color = const Color(0xFF111C28).withValues(alpha: isDark ? 0.6 : 0.24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    _paintMotionBlur(canvas, now, displacement);

    final depth = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF838F9F), Color(0xFF394654), Color(0xFF667381)],
      ).createShader(TuningForkShape.bounds);
    // Das gleiche Profil mehrfach versetzt ergibt eine geschlossene Kante.
    for (var step = _depthLayers; step > 0; step--) {
      canvas
        ..save()
        ..translate(step * 0.7, step * 0.36)
        ..drawPath(silhouette, depth)
        ..restore();
    }

    // Das Licht gleitet mit der Bewegung über das Metall.
    final shimmer = 0.3 * displacement / amplitude;
    canvas
      ..drawPath(
        silhouette,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment(-0.92 + shimmer, -0.35),
            end: Alignment(0.92 + shimmer, 0.35),
            colors: const [
              Color(0xFF82909F),
              _steelLight,
              _steelMid,
              Color(0xFFF8FBFC),
              Color(0xFF93A1AF),
              Color(0xFFC9D3DB),
            ],
            stops: const [0, 0.19, 0.43, 0.57, 0.83, 1],
          ).createShader(TuningForkShape.bounds),
      )
      ..drawPath(
        silhouette,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.85
          ..color = const Color(0xFFEDF4FA).withValues(alpha: 0.9),
      )
      ..drawPath(
        tuningForkHighlights(displacement),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFF7FAFE).withValues(alpha: 0.7),
      );
  }

  /// Schnelle Zinken verwischen: Frühere Stellungen schimmern durch.
  void _paintMotionBlur(Canvas canvas, Duration now, double displacement) {
    const amplitude = TuningForkShape.maxTipDisplacement;
    final trailing = resonance.displacementAt(now - _exposure) * amplitude;
    final count = math.min(
      _maxGhosts,
      ((displacement - trailing).abs() / _ghostSpacing).ceil(),
    );
    // Die ältesten Bilder zuerst, damit die jüngsten oben liegen.
    for (var index = count; index >= 1; index--) {
      final fraction = index / (count + 1);
      final earlier =
          resonance.displacementAt(now - _exposure * fraction) * amplitude;
      canvas.drawPath(
        tuningForkSilhouette(earlier),
        Paint()..color = _steelMid.withValues(alpha: 0.22 * (1 - fraction)),
      );
    }
  }

  void _paintFlash(Canvas canvas, TuningForkImpact impact, Duration now) {
    final strength = tuningForkFlash(impact, now);
    if (strength < 0.02) return;
    final center = tuningForkStrikePoint(0);
    final radius = 20 + 48 * strength;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: (0.95 * strength).clamp(0, 1)),
            accent.withValues(alpha: (0.6 * strength).clamp(0, 1)),
            accent.withValues(alpha: 0),
          ],
          stops: const [0, 0.35, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    // Funken, die vom Aufprall wegstieben.
    final age =
        (now - impact.at).inMicroseconds / Duration.microsecondsPerSecond;
    final reach = 1 - math.exp(-age / 0.04);
    final sparks = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6
      ..color = Colors.white.withValues(alpha: (strength * 1.2).clamp(0, 1));
    for (var i = 0; i < 9; i++) {
      final angle = i * 2 * math.pi / 9 + 0.35;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final inner = 8 + 22 * reach;
      final outer = inner + (8 + 46 * impact.level) * strength;
      canvas.drawLine(
        center + direction * inner,
        center + direction * outer,
        sparks,
      );
    }
  }

  @override
  bool shouldRepaint(covariant TuningForkPainter oldDelegate) =>
      oldDelegate.resonance != resonance ||
      oldDelegate.time != time ||
      oldDelegate.accent != accent ||
      oldDelegate.isDark != isDark ||
      oldDelegate.tilt != tilt;
}
