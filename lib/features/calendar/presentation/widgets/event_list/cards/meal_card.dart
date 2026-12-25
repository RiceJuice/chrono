import 'package:chronoapp/features/calendar/presentation/providers/calendar_accent_overrides_provider.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_meal_diet_filter.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_images_preference_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_vegetarian_status_provider.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_meal_diet_tag.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_meal_card_image_strip.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_meal_period_label.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/text_content.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/time_column.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/base_bottom_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../domain/models/calendar_entry.dart';
import 'calendar_card_style_resolver.dart';
import 'calendar_entry_temporal_state.dart';

class MealCard extends ConsumerWidget {
  final CalendarEntry entry;
  final bool applyPastStyling;
  final bool showTimeColumn;

  /// Tag der Liste (lokal); bestimmt bei Reisen die Zeiten der Zeitspalte.
  final DateTime? day;
  final bool weekGridCompact;
  final bool? showInlineTimeRange;
  final double? listTileHorizontalPadding;
  final bool modalHeaderPreview;
  final double? neighborGlassBlurSigma;
  final double? neighborGlassTintAlpha;
  final bool homeWidgetSnapshot;

  const MealCard({
    super.key,
    required this.entry,
    this.applyPastStyling = false,
    this.showTimeColumn = true,
    this.day,
    this.weekGridCompact = false,
    this.showInlineTimeRange,
    this.listTileHorizontalPadding,
    this.modalHeaderPreview = false,
    this.neighborGlassBlurSigma,
    this.neighborGlassTintAlpha,
    this.homeWidgetSnapshot = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final temporalState = CalendarEntryTemporalState.fromEntry(entry);
    final accent = resolveCalendarEntryAccent(ref, entry);
    final showMealImages = ref.watch(showMealImagesProvider);
    final style = CalendarCardStyleResolver.resolve(
      context: context,
      baseBackgroundColor: accent,
      temporalState: temporalState,
      applyPastStyling: applyPastStyling,
    );

    if (weekGridCompact) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.s),
          onTap: () {
            HapticFeedback.heavyImpact();
            BaseBottomModal.show(context, entry: entry, day: day);
          },
          child: Ink(
            height: double.infinity,
            padding: AppInsets.eventCardContentCompact,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.s),
              color: style.cardBackgroundColor,
            ),
            child: CalendarMealCardPeriodOverlay(
              entry: entry,
              labelTextColor: style.secondaryTextColor,
              compact: true,
              child: Align(
                alignment: Alignment.topLeft,
                child: CalendarCompactCardText(
                  entry: entry,
                  primaryTextColor: style.primaryTextColor,
                  secondaryTextColor: style.secondaryTextColor,
                  wantInlineTimeRange: showInlineTimeRange ?? !showTimeColumn,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final rowHorizontalPadding = listTileHorizontalPadding ?? AppSpacing.l;
    final vegetarianStatus = homeWidgetSnapshot
        ? MealVegetarianStatus.unknown
        : watchMealVegetarianStatus(ref, entry);
    final showImageStrip =
        !homeWidgetSnapshot &&
        showMealImages &&
        ((entry.imageUrls?.isNotEmpty ?? false) ||
            (entry.imagePaths?.isNotEmpty ?? false));
    final dietTag = vegetarianStatus == MealVegetarianStatus.unknown
        ? null
        : CalendarMealDietTag(
            status: vegetarianStatus,
            dietKind: entry.dietKind,
          );
    // Stretch: Bild und rechte Spalte sind immer so hoch wie die Karte,
    // damit das Diät-Symbol auch bei langem Text in der Ecke bleibt.
    final content = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s,
                vertical: AppSpacing.s,
              ),
              child: TextContent(
                entry: entry,
                primaryTextColor: style.primaryTextColor,
                secondaryTextColor: style.secondaryTextColor,
                showInlineTimeRange: showInlineTimeRange ?? !showTimeColumn,
                descriptionMaxLines: 2,
              ),
            ),
          ),
          if (showImageStrip)
            CalendarMealCardImageStrip(
              entry: entry,
              placeholderColor: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest,
              overlayColor: style.imageOverlayOpacity > 0
                  ? Theme.of(context).colorScheme.surface.withValues(
                      alpha: style.imageOverlayOpacity,
                    )
                  : null,
            )
          else
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s).copyWith(left: 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  CalendarMealPeriodLabel(
                    startTime: entry.startTime,
                    textColor: style.secondaryTextColor,
                  ),
                  // Diät-Symbol unten rechts in der Ecke der Karte.
                  if (dietTag != null) ...[
                    const Spacer(),
                    const SizedBox(height: AppSpacing.xs),
                    dietTag,
                  ],
                ],
              ),
            ),
        ],
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: rowHorizontalPadding),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.heavyImpact();
            BaseBottomModal.show(context, entry: entry, day: day);
          },
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showTimeColumn)
                  Padding(
                    padding: const EdgeInsets.only(
                      top: AppSpacing.s,
                      bottom: AppSpacing.s,
                      right: AppSpacing.s,
                    ),
                    child: TimeColumn(
                      entry: entry,
                      day: day,
                      textColor: style.timeTextColor,
                      alignToContentHeight: true,
                      suppressEdgeNudge: modalHeaderPreview,
                    ),
                  ),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.s),
                      color: style.cardBackgroundColor,
                    ),
                    child: showImageStrip
                        // Mit Bild liegt das Etikett auf dem Bild.
                        ? CalendarMealCardPeriodOverlay(
                            entry: entry,
                            labelTextColor: style.secondaryTextColor,
                            bottomTrailing: dietTag,
                            child: content,
                          )
                        // Ohne Bild bekommt das Etikett eigenen Platz neben
                        // dem Titel, damit es ihn nicht überdeckt.
                        : content,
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
