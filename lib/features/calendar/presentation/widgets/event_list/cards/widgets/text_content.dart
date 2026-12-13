import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:chronoapp/features/calendar/domain/calendar_entry_time_rows.dart';
import 'package:chronoapp/features/calendar/domain/meal_away_from_home.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/helpers/lesson_week_grid_display_name.dart';
import 'package:chronoapp/features/calendar/presentation/theme/calendar_presentation_theme.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/lesson_card_indicators.dart';
import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:flutter/material.dart';

const _cardTextHeightTight = TextHeightBehavior(
  applyHeightToFirstAscent: false,
  applyHeightToLastDescent: false,
);

/// Layout-Entscheidungen für kompakte Wochenraster-Karten (kein Overflow).
({int titleMaxLines, bool showTimeRange}) resolveCalendarCompactTextLayout({
  required BoxConstraints constraints,
  required bool wantTimeRange,
  required bool hasChoirLine,
  double titleFontSize = 16,
}) {
  if (!constraints.hasBoundedHeight || !constraints.maxHeight.isFinite) {
    return (titleMaxLines: 2, showTimeRange: wantTimeRange);
  }

  final maxH = constraints.maxHeight;
  final choirH = hasChoirLine ? 14.0 : 0.0;
  final lineH = titleFontSize + 2.0;
  const timeBlock = 3.0 + 16.0;

  final oneLineAndTime = choirH + lineH + timeBlock;
  final twoLines = choirH + lineH * 2;
  final twoLinesAndTime = twoLines + timeBlock;

  if (twoLines <= maxH) {
    final showTime = wantTimeRange && twoLinesAndTime <= maxH;
    return (titleMaxLines: 2, showTimeRange: showTime);
  }
  if (oneLineAndTime <= maxH && wantTimeRange) {
    return (titleMaxLines: 1, showTimeRange: true);
  }
  if (choirH + lineH <= maxH) {
    return (titleMaxLines: 1, showTimeRange: false);
  }
  return (titleMaxLines: 1, showTimeRange: false);
}

/// Ob die Uhrzeit-Zeile bei begrenzter Kartenhöhe Platz hat (vermeidet Overflow).
bool shouldShowCalendarEntryTimeRangeRow({
  required BoxConstraints constraints,
  required bool wantTimeRange,
  required bool compact,
  required bool hasChoirLine,
  required bool hasDescription,
}) {
  if (!wantTimeRange) return false;
  if (!constraints.hasBoundedHeight || !constraints.maxHeight.isFinite) {
    return true;
  }
  if (compact) {
    return resolveCalendarCompactTextLayout(
      constraints: constraints,
      wantTimeRange: wantTimeRange,
      hasChoirLine: hasChoirLine,
    ).showTimeRange;
  }
  var minH = 0.0;
  if (hasChoirLine) minH += 16;
  minH += 26;
  // Nicht-kompakt: immer Beschreibungs-Zeile (auch leer), siehe [TextContent].
  minH += 36;
  minH += 22;
  return constraints.maxHeight >= minH;
}

/// Kompakter Karteninhalt für das Wochenraster: [TextContent] mit
/// höhenabhängigem Ausblenden der Uhrzeitzeile (vermeidet Overflow).
class CalendarCompactCardText extends StatelessWidget {
  const CalendarCompactCardText({
    super.key,
    required this.entry,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.wantInlineTimeRange,
    this.showChoirAboveTitle = false,
    this.titleFontSize,
    this.titleFontWeight,
    this.titleOverride,
  });

  final CalendarEntry entry;
  final Color primaryTextColor;
  final Color secondaryTextColor;
  final bool wantInlineTimeRange;
  final bool showChoirAboveTitle;
  final double? titleFontSize;
  final FontWeight? titleFontWeight;
  final String? titleOverride;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fontSize = titleFontSize ?? 16;
        final layout = resolveCalendarCompactTextLayout(
          constraints: constraints,
          wantTimeRange: wantInlineTimeRange,
          hasChoirLine:
              showChoirAboveTitle && entry.choir != BackendChoir.unknown,
          titleFontSize: fontSize,
        );
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: constraints.maxHeight),
          child: ClipRect(
            child: TextContent(
              entry: entry,
              primaryTextColor: primaryTextColor,
              secondaryTextColor: secondaryTextColor,
              showChoirAboveTitle: showChoirAboveTitle,
              titleFontSize: titleFontSize,
              titleFontWeight: titleFontWeight,
              compact: true,
              compactTitleMaxLines: layout.titleMaxLines,
              showInlineTimeRange: layout.showTimeRange,
              titleOverride: titleOverride,
            ),
          ),
        );
      },
    );
  }
}

/// Zeile mit Uhrzeit-Icon und „HH:mm – HH:mm“ (für Karten ohne [TimeColumn]).
class CalendarEntryTimeRangeRow extends StatelessWidget {
  const CalendarEntryTimeRangeRow({
    super.key,
    required this.entry,
    required this.mutedColor,
    this.compact = false,
    this.rangeSeparator = ' – ',
    this.rangeSuffix,
    this.textStyle,
    this.iconSize,
  });

  final CalendarEntry entry;
  final Color mutedColor;
  final bool compact;

  /// Trennzeichen zwischen Start- und Endzeit (z. B. „ - “ im Sheet).
  final String rangeSeparator;

  /// Optionaler Text nach der Endzeit (z. B. „ Uhr“).
  final String? rangeSuffix;

  final TextStyle? textStyle;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveIconSize = iconSize ?? (compact ? 13.0 : 15.0);
    final range = calendarEntryTimeRangeText(
      entry,
      separator: rangeSeparator,
      suffix: rangeSuffix ?? '',
    );
    final defaultTextStyle = theme.textTheme.bodySmall?.copyWith(
      color: mutedColor,
      fontWeight: FontWeight.w400,
      height: 1.15,
      fontSize: compact ? 11 : 13,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          Icons.schedule_rounded,
          size: effectiveIconSize,
          color: mutedColor,
        ),
        SizedBox(width: compact ? 4 : 6),
        Expanded(
          child: Text(
            range,
            maxLines: compact ? 1 : null,
            overflow: compact ? TextOverflow.ellipsis : null,
            style: textStyle ?? defaultTextStyle,
          ),
        ),
      ],
    );
  }
}

/// Ort mit Icon (Ersatz für die Beschreibungszeile bei Schulstunden ohne Text).
class CalendarEntryLocationRow extends StatelessWidget {
  const CalendarEntryLocationRow({
    super.key,
    required this.location,
    required this.subtitleColor,
    this.mutedColor,
    this.compact = false,
    this.textStyle,
    this.iconSize,
  });

  final String location;
  final Color subtitleColor;

  /// Icon-Farbe wie bei [CalendarEntryTimeRangeRow]; sonst [subtitleColor].
  final Color? mutedColor;
  final bool compact;
  final TextStyle? textStyle;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveIconColor = mutedColor ?? subtitleColor;
    final effectiveIconSize = iconSize ?? (compact ? 13.0 : 15.0);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          Icons.place_outlined,
          size: effectiveIconSize,
          color: effectiveIconColor,
        ),
        SizedBox(width: compact ? 4 : 6),
        Expanded(
          child: Text(
            location,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: _cardTextHeightTight,
            style:
                textStyle ??
                theme.textTheme.bodySmall?.copyWith(
                  color: subtitleColor,
                  fontWeight: FontWeight.w300,
                  height: 1.15,
                  fontSize: 14,
                ),
          ),
        ),
      ],
    );
  }
}

class TextContent extends StatelessWidget {
  const TextContent({
    super.key,
    required this.entry,
    this.primaryTextColor,
    this.secondaryTextColor,
    this.showChoirAboveTitle = false,
    this.titleFontSize,
    this.titleFontWeight,
    this.compact = false,
    this.compactTitleMaxLines,
    this.titleMaxLines,
    this.showInlineTimeRange = false,
    this.descriptionMaxLines,
    this.openHomeworkCount = 0,
    this.assessmentKind,
    this.previewAssessmentKind,
    this.titleOverride,
    this.titleSuffix,
  });

  final CalendarEntry entry;
  final Color? primaryTextColor;
  final Color? secondaryTextColor;
  final bool showChoirAboveTitle;
  final double? titleFontSize;
  final FontWeight? titleFontWeight;
  final bool compact;

  /// Optionales Element direkt hinter dem Titel (bricht mit dem Text um).
  final Widget? titleSuffix;

  /// Nur im Kompaktmodus: 1 oder 2 Titelzeilen je nach verfügbarer Höhe.
  final int? compactTitleMaxLines;

  /// Optional: Begrenzung der Titelzeilen mit Auslassungspunkten (nur
  /// nicht-kompakt).
  final int? titleMaxLines;

  /// Wenn true: Zeitspanne unter Titel/Beschreibung (z. B. Wochenraster ohne Zeitleiste).
  final bool showInlineTimeRange;

  /// Optional: Begrenzung der Beschreibungszeilen (nur nicht-kompakt).
  final int? descriptionMaxLines;

  /// Offene Hausaufgaben für diese Stunde (nur Tageslisten-Karten).
  final int openHomeworkCount;

  /// Schultermin direkt in dieser Stunde.
  final SchoolAssessmentKind? assessmentKind;

  /// Vorschau eines Schultermins in einer Woche.
  final SchoolAssessmentKind? previewAssessmentKind;

  /// Ersetzt den Karten-Titel (z. B. Schulaufgabe statt Fachname).
  final String? titleOverride;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveTitleFontSize = (titleFontSize ?? 16) - (compact ? 1 : 0);
    final mutedTimeColor = (secondaryTextColor ?? theme.colorScheme.onSurface)
        .withValues(alpha: 0.58);
    final trimmedDescription = entry.displayDescription;
    final hasDescription = !compact && trimmedDescription.isNotEmpty;
    // Mahlzeit außer Haus: der Ort ersetzt die Beschreibung, damit man auf
    // einen Blick sieht, dass nicht im Haus gegessen wird.
    final awayLabel = mealAwayFromHomeLabel(entry);
    final trimmedLocation = awayLabel ?? (entry.location ?? '').trim();
    final preferLocationOnCard =
        entry.type == CalendarEntryType.event || awayLabel != null;
    final showLocationSubtitle =
        !compact &&
        trimmedLocation.isNotEmpty &&
        (preferLocationOnCard || !hasDescription);
    final showDescriptionSubtitle =
        !compact &&
        hasDescription &&
        !(preferLocationOnCard && trimmedLocation.isNotEmpty);
    final subtitleColor = secondaryTextColor ?? theme.colorScheme.onSurface;
    final title =
        titleOverride ?? calendarEntryCardTitle(entry, compact: compact);
    final onDarkCard =
        ThemeData.estimateBrightnessForColor(
          primaryTextColor ?? theme.colorScheme.onSurface,
        ) ==
        Brightness.light;
    final baseTitleStyle = theme.textTheme.bodyLarge?.copyWith(
      color: primaryTextColor,
      height: compact ? 0.95 : 1,
      fontWeight: titleFontWeight ?? FontWeight.w400,
      fontSize: effectiveTitleFontSize,
    );
    final titleStyle = entry.isCancelled
        ? baseTitleStyle?.copyWith(
            color: CalendarPresentationTheme.cancelledTextColor(
              context,
              onDarkBackground: onDarkCard,
            ),
            decoration: TextDecoration.lineThrough,
          )
        : baseTitleStyle;
    final showIndicatorsRow =
        !compact &&
        entry.type == CalendarEntryType.lesson &&
        (openHomeworkCount > 0 ||
            assessmentKind != null ||
            previewAssessmentKind != null);

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showChoirAboveTitle && entry.choir != BackendChoir.unknown) ...[
          Text(
            entry.choir.displayLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textHeightBehavior: _cardTextHeightTight,
            style: theme.textTheme.bodySmall?.copyWith(
              color: secondaryTextColor?.withValues(alpha: 0.75),
              fontWeight: FontWeight.w400,
              height: 1,
              fontSize: 12,
            ),
          ),
        ],
        if (titleSuffix == null)
          Text(
            title,
            maxLines: compact
                ? (compactTitleMaxLines ?? 2).clamp(1, 2)
                : titleMaxLines,
            overflow: compact || titleMaxLines != null
                ? TextOverflow.ellipsis
                : null,
            textHeightBehavior: _cardTextHeightTight,
            style: titleStyle,
          )
        else
          Text.rich(
            TextSpan(
              text: title,
              children: [
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: titleSuffix,
                  ),
                ),
              ],
            ),
            maxLines: compact
                ? (compactTitleMaxLines ?? 2).clamp(1, 2)
                : titleMaxLines,
            overflow: compact || titleMaxLines != null
                ? TextOverflow.ellipsis
                : null,
            textHeightBehavior: _cardTextHeightTight,
            style: titleStyle,
          ),
        if (showIndicatorsRow) ...[
          const SizedBox(height: AppSpacing.xs),
          LessonCardIndicatorsBox(
            homeworkCount: openHomeworkCount,
            assessmentKind: assessmentKind,
            previewAssessmentKind: previewAssessmentKind,
          ),
        ],
        if (!compact) const SizedBox(height: 2),
        if (!compact) ...[
          if (showLocationSubtitle)
            CalendarEntryLocationRow(
              location: trimmedLocation,
              subtitleColor: subtitleColor,
              mutedColor: mutedTimeColor,
            )
          else if (showDescriptionSubtitle)
            Text(
              trimmedDescription,
              maxLines: descriptionMaxLines,
              overflow: descriptionMaxLines != null
                  ? TextOverflow.ellipsis
                  : null,
              textHeightBehavior: _cardTextHeightTight,
              style: theme.textTheme.bodySmall?.copyWith(
                color: secondaryTextColor,
                fontWeight: FontWeight.w300,
                height: 1,
                fontSize: 14,
              ),
            )
          else
            Text(
              '\u200b',
              textHeightBehavior: _cardTextHeightTight,
              style: theme.textTheme.bodySmall?.copyWith(
                color: subtitleColor.withValues(alpha: 0),
                fontWeight: FontWeight.w300,
                height: 1,
                fontSize: 14,
              ),
            ),
        ],
        if (showInlineTimeRange) ...[
          SizedBox(height: compact ? 3 : 6),
          CalendarEntryTimeRangeRow(
            entry: entry,
            mutedColor: mutedTimeColor,
            compact: compact,
          ),
        ],
      ],
    );
  }
}
