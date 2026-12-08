import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/core/widgets/chrono_page_carousel.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_meal_diet_filter.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_alternatives_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_images_preference_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_vegetarian_status_provider.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_meal_diet_tag.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_images.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_text.dart';
import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

/// Anteil der Breite, den eine Alternative im Karussell einnimmt; der Rest
/// zeigt die nächste Alternative als Vorschau.
const double kMealAlternativesViewportFraction = 0.9;

/// Abstand der Alternativen-Karten zum Sheet-Rand und untereinander.
const double _kMealCardInset = 6;

/// Abstand der Alternativen-Karten zum Sheet-Rand (Kartenecken konzentrisch).
const double kMealAlternativesCardInset = _kMealCardInset;

String _dietLabel(CalendarEntry entry) => switch (entry.diet) {
  BackendDiet.vegetarian => 'Vegetarisch',
  BackendDiet.noRestriction => 'Ohne Einschränkung',
  BackendDiet.unknown => 'Gericht',
};

/// Detailansicht einer Mahlzeit.
///
/// Gibt es für denselben Tag und dieselbe Mahlzeit mehrere Alternativen, lässt
/// sich das ganze Modal wie ein Karussell wechseln (Startseite = angetippte
/// Karte, also die zur Ernährungseinstellung passende). Sonst bleibt es bei der
/// bisherigen einfachen Ansicht ohne Punkte.
///
/// Das Widget scrollt selbst und braucht dafür eine begrenzte Höhe.
class MealBottomModal extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final alternatives = watchMealAlternatives(ref, entry);
    if (!alternatives.hasMultiple) {
      return SingleChildScrollView(child: MealDetailContent(entry: entry));
    }

    final scheme = Theme.of(context).colorScheme;
    final entries = alternatives.entries;
    return ChronoPageCarousel(
      itemCount: entries.length,
      initialPage: alternatives.startIndex,
      viewportFraction: kMealAlternativesViewportFraction,
      neighborScale: 0.96,
      padEnds: false,
      dotsBottomInset: _kMealCardInset + AppSpacing.m,
      pageLabelBuilder: (page, total) =>
          '${_dietLabel(entries[page])}, ${page + 1} von $total',
      onPageChanged: (index) => onVisibleEntryIdChanged?.call(entries[index].id),
      itemBuilder: (context, index) {
        return Padding(
          padding: const EdgeInsets.all(_kMealCardInset),
          child: ClipSmoothRect(
            radius: AppSquircle.borderRadiusNested(
              outerRadius: AppRadius.sheet,
              inset: _kMealCardInset,
            ),
            child: ColoredBox(
              color: scheme.surface,
              child: SingleChildScrollView(
                child: MealDetailContent(entry: entries[index], framed: true),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Inhalt eines Gerichts: Bild, Titel mit Vegetarisch-Kennzeichnung, Text.
///
/// [framed] = als Karte im Alternativen-Karussell: abgerundetes Foto mit
/// Abstand rundum, Titel wie in den Konzert-Modals und Platz unten für die
/// schwebenden Seitenpunkte.
class MealDetailContent extends ConsumerWidget {
  const MealDetailContent({
    super.key,
    required this.entry,
    this.framed = false,
  });

  final CalendarEntry entry;
  final bool framed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showMealImages = ref.watch(showMealImagesProvider);
    final vegetarianStatus = watchMealVegetarianStatus(ref, entry);
    final hasImages =
        (entry.imageUrls?.isNotEmpty ?? false) ||
        (entry.imagePaths?.isNotEmpty ?? false);
    final showImage = showMealImages && hasImages;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showImage)
          BottomModalImages(
            entry: entry,
            layout: BottomModalImagesLayout.single,
            // Foto konzentrisch in der Karte (Karte: Sheet-Radius minus Abstand).
            imageOuterBorderRadius: framed
                ? AppRadius.sheet - _kMealCardInset
                : null,
          )
        else if (framed)
          const SizedBox(height: AppSpacing.xl),
        BottomModalText(
          entry: entry,
          titleStyle: framed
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
        ),
        if (framed) SizedBox(height: chronoPageCarouselDotsReserve(context)),
      ],
    );
  }
}
