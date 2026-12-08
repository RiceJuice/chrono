import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/widgets/chrono_page_carousel.dart';
import 'package:chronoapp/core/widgets/chrono_segmented_switcher.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_meal_diet_filter.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_alternatives_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_images_preference_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_vegetarian_status_provider.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_meal_diet_tag.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_images.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_text.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/event_bottom_modal_typography.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abstand des Umschalters zum oberen Sheet-Rand, wenn kein Foto da ist: Platz
/// für Griff und die 44 px hohe Admin-Schaltfläche (6 px Rand), damit beide
/// sich nie überlappen.
const double kMealAlternativesSwitcherTop = 52;

/// Abstand zwischen Foto und Umschalter sowie Umschalter und Titel.
const double kMealAlternativesSwitcherGap = AppSpacing.s;

/// Kurzname einer Alternative im Umschalter.
String _dietLabel(CalendarEntry entry) => switch (entry.diet) {
  BackendDiet.vegetarian => 'Vegetarisch',
  BackendDiet.noRestriction => 'Klassisch',
  BackendDiet.unknown => 'Gericht',
};

/// Beschriftungen der Alternativen; wiederholte Namen bekommen „ 1“, „ 2“ …
List<String> mealAlternativeLabels(List<CalendarEntry> entries) {
  final base = [for (final e in entries) _dietLabel(e)];
  final counts = <String, int>{};
  for (final label in base) {
    counts[label] = (counts[label] ?? 0) + 1;
  }
  final seen = <String, int>{};
  return [
    for (final label in base)
      if (counts[label]! > 1)
        '$label ${seen[label] = (seen[label] ?? 0) + 1}'
      else
        label,
  ];
}

/// Detailansicht einer Mahlzeit.
///
/// Gibt es für denselben Tag und dieselbe Mahlzeit mehrere Alternativen,
/// ist das ganze Sheet wischbar: jede Seite zeigt ein Gericht wie das
/// Event-Sheet (Foto, kompakter Umschalter, Titel, Text). Startseite ist die
/// angetippte Karte, also die zur Ernährungseinstellung passende. Sonst
/// bleibt es bei der einfachen Ansicht ohne Umschalter.
///
/// Das Widget scrollt selbst und braucht dafür eine begrenzte Höhe.
class MealBottomModal extends ConsumerStatefulWidget {
  final CalendarEntry entry;

  /// Meldet die Id des gerade sichtbaren Gerichts (für Aktionen wie
  /// „Bearbeiten“).
  final ValueChanged<String>? onVisibleEntryIdChanged;

  const MealBottomModal({
    super.key,
    required this.entry,
    this.onVisibleEntryIdChanged,
  });

  @override
  ConsumerState<MealBottomModal> createState() => _MealBottomModalState();
}

class _MealBottomModalState extends ConsumerState<MealBottomModal> {
  PageController? _controller;
  String? _visibleId;
  bool _animating = false;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _setVisible(List<CalendarEntry> entries, int index) {
    final id = entries[index].id;
    if (id == _visibleId) return;
    setState(() => _visibleId = id);
    widget.onVisibleEntryIdChanged?.call(id);
  }

  Future<void> _animateTo(List<CalendarEntry> entries, int index) async {
    final controller = _controller;
    if (controller == null || !controller.hasClients) return;
    _animating = true;
    _setVisible(entries, index);
    try {
      await controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } finally {
      _animating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final alternatives = watchMealAlternatives(ref, widget.entry);
    if (!alternatives.hasMultiple) {
      return SingleChildScrollView(
        child: MealDetailContent(entry: widget.entry),
      );
    }

    final entries = alternatives.entries;
    final controller = _controller ??= PageController(
      initialPage: alternatives.startIndex,
    );
    final found = entries.indexWhere((e) => e.id == _visibleId);
    final selected = found < 0 ? alternatives.startIndex : found;
    final labels = mealAlternativeLabels(entries);

    return ChronoPageCarousel(
      controller: controller,
      itemCount: entries.length,
      onPageChanged: (index) {
        if (_animating) return;
        _setVisible(entries, index);
      },
      itemBuilder: (context, index) => SingleChildScrollView(
        key: PageStorageKey<String>('meal-alternative-${entries[index].id}'),
        child: MealDetailContent(
          entry: entries[index],
          switcher: ChronoSegmentedSwitcher(
            labels: labels,
            semanticLabels: [
              for (var i = 0; i < entries.length; i++)
                '${labels[i]}: ${entries[i].eventName}',
            ],
            selectedIndex: selected,
            onChanged: (i) => _animateTo(entries, i),
          ),
        ),
      ),
    );
  }
}

/// Inhalt eines Gerichts: Bild, Titel mit Vegetarisch-Kennzeichnung, Text.
///
/// Mit [switcher] (Alternativen) sieht die Seite aus wie das Event-Sheet:
/// Foto mit Standard-Abstand, darunter der zentrierte Umschalter, dann Titel
/// in der Event-Schrift. Ohne Foto steht der Umschalter oben unter dem Griff.
class MealDetailContent extends ConsumerWidget {
  const MealDetailContent({super.key, required this.entry, this.switcher});

  final CalendarEntry entry;
  final Widget? switcher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showMealImages = ref.watch(showMealImagesProvider);
    final vegetarianStatus = watchMealVegetarianStatus(ref, entry);
    final hasImages =
        (entry.imageUrls?.isNotEmpty ?? false) ||
        (entry.imagePaths?.isNotEmpty ?? false);
    final showImage = showMealImages && hasImages;
    final withSwitcher = switcher != null;

    final text = BottomModalText(
      entry: entry,
      titleStyle: withSwitcher
          ? GoogleFonts.libreBaskerville(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              height: 1.15,
            )
          : null,
      titleSuffix: vegetarianStatus == MealVegetarianStatus.unknown
          ? null
          : CalendarMealDietTag(
              status: vegetarianStatus,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              large: true,
            ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showImage)
          BottomModalImages(
            entry: entry,
            layout: BottomModalImagesLayout.single,
            imageOuterBorderRadius: withSwitcher ? AppRadius.sheet : null,
          )
        else if (withSwitcher)
          const SizedBox(height: kMealAlternativesSwitcherTop),
        if (withSwitcher) ...[
          const SizedBox(height: kMealAlternativesSwitcherGap),
          // Bündig mit der Textkante des Titels.
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: EventBottomModalTypography.contentHorizontal,
            ),
            child: switcher!,
          ),
          const SizedBox(height: kMealAlternativesSwitcherGap),
          // Der Text im Standard-Layout hat 16 px Rand, das Event-Sheet 20 px.
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal:
                  EventBottomModalTypography.contentHorizontal - AppSpacing.l,
            ),
            child: text,
          ),
        ] else
          text,
      ],
    );
  }
}
