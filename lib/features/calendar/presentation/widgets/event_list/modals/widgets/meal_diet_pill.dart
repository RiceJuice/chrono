import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/meal_diet_colors.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/meal_diet_badge.dart';
import 'package:flutter/material.dart';

/// Breite eines Segments der Schiebepille.
const double kMealDietPillSegmentWidth = 68;

/// Höhe der Schiebepille (zugleich Mindest-Tippfläche).
const double kMealDietPillHeight = 52;

/// Innenabstand zwischen Spur und Thumb.
const double kMealDietPillInset = 5;

/// Schiebepille unter dem Speiseplan: nur Symbole, eine Position je Gericht.
///
/// Auf allen Plattformen gleich und in Flutter gezeichnet: Spur opak und
/// neutral, Thumb in heller Diätfarbe mit Rand in mittlerer Diätfarbe. Der
/// Thumb folgt [page] stufenlos (also auch dem Finger beim Wischen), die Farbe
/// wechselt bei 50 %.
///
/// Wischen auf der Pille meldet [onDragUpdate] (Seiten-Delta, Richtung wie der
/// Finger) und [onDragEnd] (Geschwindigkeit in Seiten pro Sekunde); Antippen
/// meldet [onSelect].
class MealDietPill extends StatelessWidget {
  const MealDietPill({
    super.key,
    required this.kinds,
    required this.titles,
    required this.page,
    required this.onSelect,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    this.onDragCancel,
  }) : assert(kinds.length == titles.length);

  final List<MealDietKind> kinds;

  /// Gerichtnamen für Bedienungshilfen.
  final List<String> titles;

  final Animation<double> page;
  final ValueChanged<int> onSelect;
  final VoidCallback? onDragStart;
  final ValueChanged<double>? onDragUpdate;
  final ValueChanged<double>? onDragEnd;
  final VoidCallback? onDragCancel;

  /// Sprechbare Bezeichnung eines Gerichts, z. B. „Vegetarisch: Gemüsecurry“.
  String semanticLabel(int index) {
    final kind = kinds[index].badgeLabel ?? 'Gericht';
    if (kinds.length == 1) {
      return '$kind: ${titles[index]}, keine Alternative';
    }
    return '$kind: ${titles[index]}';
  }

  int get _selected => page.value.round().clamp(0, kinds.length - 1);

  @override
  Widget build(BuildContext context) {
    return _FlutterPill(pill: this);
  }
}

/// Opake, neutrale Spur in voller Rundung.
Color _trackColor(ColorScheme scheme) => scheme.surfaceContainerHighest;

class _FlutterPill extends StatelessWidget {
  const _FlutterPill({required this.pill});

  final MealDietPill pill;

  int _indexAt(double dx) {
    final raw = ((dx - kMealDietPillInset) / kMealDietPillSegmentWidth).floor();
    return raw.clamp(0, pill.kinds.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final count = pill.kinds.length;
    final width = kMealDietPillSegmentWidth * count + kMealDietPillInset * 2;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      container: true,
      label: 'Gericht wählen',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) => pill.onSelect(_indexAt(details.localPosition.dx)),
        onHorizontalDragStart: (_) => pill.onDragStart?.call(),
        onHorizontalDragUpdate: (details) => pill.onDragUpdate?.call(
          details.primaryDelta! / kMealDietPillSegmentWidth,
        ),
        onHorizontalDragEnd: (details) => pill.onDragEnd?.call(
          details.primaryVelocity! / kMealDietPillSegmentWidth,
        ),
        onHorizontalDragCancel: pill.onDragCancel,
        child: SizedBox(
          width: width,
          height: kMealDietPillHeight,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: _trackColor(scheme),
              shape: const StadiumBorder(),
            ),
            child: AnimatedBuilder(
              animation: pill.page,
              builder: (context, _) {
                final position = pill.page.value.clamp(0.0, count - 1.0);
                final selected = pill._selected;
                final colors = MealDietColors.of(pill.kinds[selected]);
                return Stack(
                  children: [
                    Positioned(
                      key: const ValueKey('meal-diet-pill-thumb'),
                      left:
                          kMealDietPillInset +
                          position * kMealDietPillSegmentWidth,
                      top: kMealDietPillInset,
                      width: kMealDietPillSegmentWidth,
                      height: kMealDietPillHeight - kMealDietPillInset * 2,
                      child: AnimatedContainer(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 140),
                        decoration: ShapeDecoration(
                          color: colors.light,
                          shape: StadiumBorder(
                            side: BorderSide(color: colors.medium, width: 2),
                          ),
                        ),
                      ),
                    ),
                    for (var i = 0; i < count; i++)
                      Positioned(
                        left:
                            kMealDietPillInset + i * kMealDietPillSegmentWidth,
                        top: 0,
                        bottom: 0,
                        width: kMealDietPillSegmentWidth,
                        child: Semantics(
                          button: true,
                          selected: i == selected,
                          label: pill.semanticLabel(i),
                          onTap: () => pill.onSelect(i),
                          excludeSemantics: true,
                          child: Center(
                            child: Icon(
                              mealDietIcon(pill.kinds[i]),
                              size: 26,
                              color: i == selected
                                  ? MealDietColors.of(pill.kinds[i]).onLight
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
