import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_meal_diet_filter.dart';
import 'package:flutter/material.dart';

/// Kleines Etikett „vegetarisch“ (mit Blatt) bzw. „nicht vegetarisch“ hinter
/// dem Gerichtnamen. Bei [MealVegetarianStatus.unknown] erscheint nichts.
class CalendarMealDietTag extends StatelessWidget {
  const CalendarMealDietTag({
    super.key,
    required this.status,
    required this.color,
    this.large = false,
  });

  final MealVegetarianStatus status;

  /// Text- und Symbolfarbe (Sekundärfarbe der Karte, damit der Kontrast auf
  /// jeder Kartenfarbe stimmt).
  final Color color;

  /// Größere Variante für die Detailansicht.
  final bool large;

  static String? labelFor(MealVegetarianStatus status) => switch (status) {
    MealVegetarianStatus.vegetarian => 'vegetarisch',
    MealVegetarianStatus.notVegetarian => 'nicht vegetarisch',
    MealVegetarianStatus.unknown => null,
  };

  @override
  Widget build(BuildContext context) {
    final label = labelFor(status);
    if (label == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final isVegetarian = status == MealVegetarianStatus.vegetarian;
    final fontSize = large ? 13.0 : 11.0;

    return Semantics(
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: isVegetarian ? 0.14 : 0),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: color.withValues(alpha: 0.55)),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: large ? 8 : 6,
            vertical: large ? 3 : 1.5,
          ),
          // Bei sehr schmalen Karten verkleinern statt abschneiden.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isVegetarian) ...[
                  Icon(Icons.eco_outlined, size: large ? 16 : 13, color: color),
                  const SizedBox(width: 3),
                ],
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: color,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
