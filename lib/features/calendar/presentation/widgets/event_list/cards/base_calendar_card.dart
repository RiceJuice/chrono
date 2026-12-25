import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/leading_indicator/calendar_card_leading_indicator.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_short_entry_line.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/text_content.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/time_column.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/base_bottom_modal.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/bottom_modal_top_blur_fade.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:chronoapp/core/theme/theme_tokens.dart';
import 'package:figma_squircle/figma_squircle.dart';
import 'calendar_card_style_resolver.dart';
import 'calendar_entry_temporal_state.dart';

class BaseCalendarCard extends StatelessWidget {
  final CalendarEntry entry;
  final bool applyPastStyling;
  final Color? backgroundColor;
  final EdgeInsetsGeometry contentPadding;

  /// Akzentfarbe für den farbigen Streifen links; `null` = kein Streifen.
  final Color? leadingIndicatorColor;
  final bool showChoirAboveTitle;
  final double? titleFontSize;
  final FontWeight? titleFontWeight;
  final bool showTimeColumn;

  /// Tag der Liste (lokal); bestimmt bei Reisen die Zeiten der Zeitspalte.
  final DateTime? day;
  final bool weekGridCompact;

  /// Horizontaler Außenabstand der Zeile im Listen-Modus ([ListTile.contentPadding]).
  final double? listTileHorizontalPadding;

  /// Wenn `null`: wie bisher `!showTimeColumn`.
  final bool? showInlineTimeRange;

  /// Sheet-Header: Uhrzeiten nicht am Rand abschneiden.
  final bool modalHeaderPreview;

  /// 1 = volle Zeit-Spalte, 0 = eingeklappt (Inhalt wächst in den freien Platz).
  final double timeColumnCollapse;

  /// Wenn gesetzt: Backdrop-Blur nur auf der Kartenfläche (nicht Uhrzeit).
  final double? neighborGlassBlurSigma;

  /// Leichte Tönung über dem Blur (0 = nur Blur).
  final double? neighborGlassTintAlpha;

  /// Offene Hausaufgaben für diese Stunde (Tageslisten-Karten).
  final int openHomeworkCount;

  /// Ersetzt den Karten-Titel (z. B. Schulaufgabe statt Fachname). Im
  /// Wochenraster bleibt der Fachname Titel, die Art steht darunter.
  final String? titleOverride;

  /// Schultermin direkt in dieser Stunde.
  final SchoolAssessmentKind? assessmentKind;

  /// Vorschau eines Schultermins in einer Woche.
  final SchoolAssessmentKind? previewAssessmentKind;

  /// Optionaler farbiger Rand (z. B. Schulaufgaben-Stunde).
  final Color? accentBorderColor;

  const BaseCalendarCard({
    super.key,
    required this.entry,
    this.applyPastStyling = false,
    this.backgroundColor,
    this.contentPadding = CalendarCardLeadingIndicator.contentPadding,
    this.leadingIndicatorColor,
    this.showChoirAboveTitle = false,
    this.titleFontSize,
    this.titleFontWeight,
    this.showTimeColumn = true,
    this.day,
    this.weekGridCompact = false,
    this.listTileHorizontalPadding,
    this.showInlineTimeRange,
    this.modalHeaderPreview = false,
    this.timeColumnCollapse = 1,
    this.neighborGlassBlurSigma,
    this.neighborGlassTintAlpha,
    this.openHomeworkCount = 0,
    this.titleOverride,
    this.assessmentKind,
    this.previewAssessmentKind,
    this.accentBorderColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final temporalState = CalendarEntryTemporalState.fromEntry(entry);
    final style = CalendarCardStyleResolver.resolve(
      context: context,
      baseBackgroundColor: backgroundColor ?? scheme.surface,
      temporalState: temporalState,
      applyPastStyling: applyPastStyling,
    );

    final inlineTime = showInlineTimeRange ?? (!showTimeColumn);
    final cardShape = _cardShape(accentBorderColor);

    if (weekGridCompact) {
      return LayoutBuilder(
        builder: (context, constraints) => _buildWeekGridCard(
          context: context,
          style: style,
          cardShape: cardShape,
          inlineTime: inlineTime,
          shortLine: calendarUsesShortEntryLine(constraints),
        ),
      );
    }

    final rowHorizontalPadding = listTileHorizontalPadding ?? AppSpacing.l;
    final contentInsets = contentPadding.resolve(Directionality.of(context));

    void onCardTap() {
      HapticFeedback.heavyImpact();
      BaseBottomModal.show(context, entry: entry, day: day);
    }

    final collapse = timeColumnCollapse.clamp(0.0, 1.0);
    final timeColumnMorphing =
        modalHeaderPreview && showTimeColumn && collapse > 0 && collapse < 1;
    final timeColumnCollapsing = collapse < 1;

    final row = Row(
      crossAxisAlignment: timeColumnMorphing
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.stretch,
      children: [
        if (showTimeColumn && collapse > 0)
          Padding(
            padding: EdgeInsets.only(
              top: timeColumnMorphing ? 0 : contentInsets.top,
              bottom: timeColumnMorphing ? 0 : contentInsets.bottom,
              right: AppSpacing.s * collapse,
            ),
            child: timeColumnCollapsing
                ? ClipRect(
                    child: Align(
                      alignment: Alignment.centerRight,
                      widthFactor: collapse,
                      child: Opacity(
                        opacity: collapse,
                        child: TimeColumn(
                          entry: entry,
                          day: day,
                          textColor: style.timeTextColor,
                          alignToContentHeight: !timeColumnMorphing,
                          suppressEdgeNudge: modalHeaderPreview,
                        ),
                      ),
                    ),
                  )
                : TimeColumn(
                    entry: entry,
                    day: day,
                    textColor: style.timeTextColor,
                    alignToContentHeight: true,
                    suppressEdgeNudge: modalHeaderPreview,
                  ),
          ),
        Expanded(
          child: _buildCardBody(
            context: context,
            style: style,
            inlineTime: inlineTime,
          ),
        ),
      ],
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: rowHorizontalPadding),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onCardTap,
          customBorder: cardShape,
          child: timeColumnMorphing ? row : IntrinsicHeight(child: row),
        ),
      ),
    );
  }

  Widget _buildWeekGridCard({
    required BuildContext context,
    required CalendarCardStyle style,
    required ShapeBorder cardShape,
    required bool inlineTime,
    required bool shortLine,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        customBorder: cardShape,
        onTap: () {
          HapticFeedback.heavyImpact();
          BaseBottomModal.show(context, entry: entry, day: day);
        },
        child: ClipSmoothRect(
          radius: AppSquircle.borderRadius(AppRadius.s),
          child: Ink(
            height: double.infinity,
            decoration: ShapeDecoration(
              color: style.cardBackgroundColor,
              shape: cardShape,
            ),
            child: shortLine
                ? CalendarShortEntryLine(
                    entry: entry,
                    primaryTextColor: style.primaryTextColor,
                    secondaryTextColor: style.secondaryTextColor,
                    indicatorColor: leadingIndicatorColor,
                    subtitle: assessmentKind?.label,
                  )
                : Padding(
                    padding: contentPadding,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (leadingIndicatorColor != null) ...[
                          CalendarCardLeadingIndicator(
                            color: leadingIndicatorColor!,
                            emphasized: assessmentKind != null,
                          ),
                          const SizedBox(
                            width: CalendarCardLeadingIndicator.gapAfterBar,
                          ),
                        ],
                        Expanded(
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: CalendarCompactCardText(
                              entry: entry,
                              primaryTextColor: style.primaryTextColor,
                              secondaryTextColor: style.secondaryTextColor,
                              wantInlineTimeRange: inlineTime,
                              showChoirAboveTitle: showChoirAboveTitle,
                              titleFontSize: titleFontSize,
                              titleFontWeight: titleFontWeight,
                              subtitle: assessmentKind?.label,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardBody({
    required BuildContext context,
    required CalendarCardStyle style,
    required bool inlineTime,
  }) {
    final cardShape = _cardShape(accentBorderColor);

    Widget body = ClipSmoothRect(
      radius: AppSquircle.borderRadius(AppRadius.s),
      child: Container(
        decoration: ShapeDecoration(
          color: style.cardBackgroundColor,
          shape: cardShape,
        ),
        child: Padding(
          padding: contentPadding,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (leadingIndicatorColor != null) ...[
                  CalendarCardLeadingIndicator(
                    color: leadingIndicatorColor!,
                    emphasized: assessmentKind != null,
                  ),
                  const SizedBox(
                    width: CalendarCardLeadingIndicator.gapAfterBar,
                  ),
                ],
                Expanded(
                  child: TextContent(
                    entry: entry,
                    primaryTextColor: style.primaryTextColor,
                    secondaryTextColor: style.secondaryTextColor,
                    showChoirAboveTitle: showChoirAboveTitle,
                    titleFontSize: titleFontSize,
                    titleFontWeight: titleFontWeight,
                    showInlineTimeRange: inlineTime,
                    openHomeworkCount: openHomeworkCount,
                    assessmentKind: assessmentKind,
                    previewAssessmentKind: previewAssessmentKind,
                    titleOverride: titleOverride,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final sigma = neighborGlassBlurSigma;
    if (sigma == null || sigma <= 0) return body;

    final scheme = Theme.of(context).colorScheme;
    final tintAlpha = neighborGlassTintAlpha ?? 0;

    return CalendarGradientBlurOverlay(
      maxBlur: sigma,
      surfaceColor: scheme.surface,
      tintAlpha: tintAlpha,
      borderRadius: AppSquircle.borderRadius(AppRadius.s),
      child: body,
    );
  }

  static ShapeBorder _cardShape(Color? accentBorderColor) {
    final base = AppSquircle.shape(AppRadius.s);
    if (accentBorderColor == null) return base;
    return base.copyWith(
      side: BorderSide(
        color: accentBorderColor.withValues(alpha: 0.72),
        width: 2,
      ),
    );
  }
}
