import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/meal_diet_colors.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:flutter/material.dart';

/// Symbol einer Speiseplan-Kennzeichnung (Flutter-Darstellung).
IconData mealDietIcon(MealDietKind kind) => switch (kind) {
  MealDietKind.vegetarian => Icons.eco,
  MealDietKind.vegan => Icons.spa,
  MealDietKind.meat => Icons.kebab_dining,
  MealDietKind.fish => Icons.set_meal,
  MealDietKind.unknown => Icons.restaurant,
};

/// SF-Symbol einer Kennzeichnung für native iOS-Bedienelemente.
String mealDietSfSymbol(MealDietKind kind) => switch (kind) {
  MealDietKind.vegetarian => 'leaf.fill',
  MealDietKind.vegan => 'carrot.fill',
  MealDietKind.meat => 'flame.fill',
  MealDietKind.fish => 'fish.fill',
  MealDietKind.unknown => 'fork.knife',
};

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
              Icon(mealDietIcon(kind), size: 16, color: colors.onLight),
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
