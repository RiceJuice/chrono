import 'dart:math' as math;

import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/meal_diet_colors.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:flutter/material.dart';

/// Symbol einer Speiseplan-Kennzeichnung aus dem Icon-Font.
///
/// Für Fleisch gibt es dort keine Hähnchenkeule; [MealDietIcon] zeichnet sie
/// selbst. Dieses Symbol dient nur als Ersatz, wo ein [IconData] nötig ist.
IconData mealDietIcon(MealDietKind kind) => switch (kind) {
  MealDietKind.vegetarian => Icons.eco,
  MealDietKind.vegan => Icons.spa,
  MealDietKind.meat => Icons.restaurant,
  MealDietKind.fish => Icons.set_meal,
  MealDietKind.unknown => Icons.restaurant,
};

/// Symbol einer Kennzeichnung; Fleisch erscheint als Hähnchenkeule.
///
/// Rein dekorativ: Die Bezeichnung liefert das umgebende Element.
class MealDietIcon extends StatelessWidget {
  const MealDietIcon({
    super.key,
    required this.kind,
    required this.size,
    required this.color,
  });

  final MealDietKind kind;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (kind != MealDietKind.meat) {
      return Icon(mealDietIcon(kind), size: size, color: color);
    }
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _DrumstickPainter(color)),
      ),
    );
  }
}

/// Gefüllte Hähnchenkeule: ovales Fleisch oben rechts, verjüngter Hals und
/// Knochen mit zwei Gelenkköpfen unten links. Die Form wird entlang ihrer
/// Achse gebaut, schräg gestellt und mittig ins 24er-Raster der
/// Material-Symbole gesetzt.
class _DrumstickPainter extends CustomPainter {
  const _DrumstickPainter(this.color);

  final Color color;

  /// Rand im 24er-Raster, wie bei den Material-Symbolen.
  static const double _padding = 1.5;

  static final Path _shape = _buildShape();

  static Path _buildShape() {
    // Achse u zeigt vom Fleisch zum Knochen, v quer dazu.
    final meat = Path()
      ..addOval(Rect.fromCenter(center: Offset.zero, width: 14.4, height: 12));
    final neck = Path()
      ..moveTo(3.6, -5.15)
      ..quadraticBezierTo(6.6, -2.4, 9.0, -1.35)
      ..lineTo(9.0, 1.35)
      ..quadraticBezierTo(6.6, 2.4, 3.6, 5.15)
      ..close();
    final bone = Path()..addRect(const Rect.fromLTRB(8.5, -1.05, 13.2, 1.05));
    final knobs = Path()
      ..addOval(Rect.fromCircle(center: const Offset(13.4, -1.3), radius: 1.75))
      ..addOval(Rect.fromCircle(center: const Offset(13.4, 1.3), radius: 1.75));

    var shape = Path.combine(PathOperation.union, meat, neck);
    shape = Path.combine(PathOperation.union, shape, bone);
    shape = Path.combine(PathOperation.union, shape, knobs);

    // Knochen nach unten links, Fleisch nach oben rechts.
    final tilted = shape.transform(
      (Matrix4.identity()..rotateZ(0.75 * math.pi)).storage,
    );
    final bounds = tilted.getBounds();
    const box = 24 - 2 * _padding;
    final scale = box / math.max(bounds.width, bounds.height);
    final fit = Matrix4.identity()
      ..translateByDouble(12, 12, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-bounds.center.dx, -bounds.center.dy, 0, 1);
    return tilted.transform(fit.storage);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 24, size.height / 24)
      ..drawPath(_shape, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(_DrumstickPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Innenabstand oben und unten plus Rand des Badges.
const double kMealDietBadgeVerticalChrome = 4 * 2 + 1.5 * 2;

/// Kennzeichnung im Foto oben links: Symbol und Text aus dem Diät-Feld.
///
/// Bei [MealDietKind.unknown] erscheint nichts.
class MealDietBadge extends StatelessWidget {
  const MealDietBadge({super.key, required this.kind});

  final MealDietKind kind;

  @override
  Widget build(BuildContext context) {
    final label = kind.badgeLabel;
    if (label == null) return const SizedBox.shrink();
    final colors = MealDietColors.of(kind);
    final theme = Theme.of(context);

    return Semantics(
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.light,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: colors.medium, width: 1.5),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MealDietIcon(kind: kind, size: 16, color: colors.onLight),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onLight,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
