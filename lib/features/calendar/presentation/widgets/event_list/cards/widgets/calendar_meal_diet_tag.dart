import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/meal_diet_colors.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_meal_diet_filter.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/meal_diet_badge.dart';
import 'package:flutter/material.dart';

/// Farbiges Symbol-Etikett am Gericht: Blatt für vegetarisch, Fisch für
/// Fischgerichte, sonst Hähnchenkeule für nicht vegetarisch, in den Farben der Schiebepille im
/// Speiseplan. Bei [MealVegetarianStatus.unknown] erscheint nichts.
class CalendarMealDietTag extends StatelessWidget {
  const CalendarMealDietTag({
    super.key,
    required this.status,
    this.dietKind = MealDietKind.unknown,
    this.large = false,
  });

  final MealVegetarianStatus status;

  /// Genaue Kennzeichnung des Gerichts; bestimmt das Symbol, falls bekannt.
  final MealDietKind dietKind;

  /// Größere Variante für die Detailansicht.
  final bool large;

  static String? labelFor(MealVegetarianStatus status) => switch (status) {
    MealVegetarianStatus.vegetarian => 'vegetarisch',
    MealVegetarianStatus.notVegetarian => 'nicht vegetarisch',
    MealVegetarianStatus.unknown => null,
  };

  static MealDietKind? _kindFor(MealVegetarianStatus status) =>
      switch (status) {
        MealVegetarianStatus.vegetarian => MealDietKind.vegetarian,
        MealVegetarianStatus.notVegetarian => MealDietKind.meat,
        MealVegetarianStatus.unknown => null,
      };

  @override
  Widget build(BuildContext context) {
    final fallbackLabel = labelFor(status);
    final fallbackKind = _kindFor(status);
    if (fallbackLabel == null || fallbackKind == null) {
      return const SizedBox.shrink();
    }
    final label = dietKind.badgeLabel ?? fallbackLabel;
    final kind = dietKind == MealDietKind.unknown ? fallbackKind : dietKind;
    final colors = MealDietColors.of(kind);
    // Mit der Systemschrift wachsen, aber die Titelzeile nicht sprengen.
    final iconSize = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: 1.3).scale(large ? 16 : 13);

    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.light,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: colors.medium),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: large ? 8 : 6,
              vertical: large ? 3 : 1.5,
            ),
            child: MealDietIcon(
              kind: kind,
              size: iconSize,
              color: colors.onLight,
            ),
          ),
        ),
      ),
    );
  }
}
