import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/helpers/lesson_week_grid_display_name.dart';
import 'package:chronoapp/features/calendar/presentation/theme/calendar_presentation_theme.dart';
import 'package:flutter/material.dart';

/// Unterhalb dieser Kartenhöhe nutzt das Wochenraster das einzeilige
/// Kurz-Layout (z. B. 15-min-Stimmbildung, 25-min-Instrumentalstunde).
const double kCalendarShortEntryMaxHeight = 36;

bool calendarUsesShortEntryLine(BoxConstraints constraints) =>
    constraints.hasBoundedHeight &&
    constraints.maxHeight < kCalendarShortEntryMaxHeight;

const _tightTextHeight = TextHeightBehavior(
  applyHeightToFirstAscent: false,
  applyHeightToLastDescent: false,
);

/// Einzeiliger Inhalt sehr kurzer Wochenraster-Karten: optionaler schmaler
/// Farbbalken, vertikal zentrierter Titel und – wenn die Breite reicht – die
/// Startzeit gedämpft dahinter.
class CalendarShortEntryLine extends StatelessWidget {
  const CalendarShortEntryLine({
    super.key,
    required this.entry,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    this.indicatorColor,
    this.subtitle,
  });

  static const EdgeInsets padding = EdgeInsets.symmetric(
    horizontal: 6,
    vertical: 2,
  );
  static const double indicatorWidth = 4;
  static const double indicatorGap = 6;
  static const double fontSize = 13;

  final CalendarEntry entry;
  final Color primaryTextColor;
  final Color secondaryTextColor;
  final Color? indicatorColor;

  /// Zusatz hinter dem Titel (z. B. Art des Schultermins).
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = [
      calendarEntryCardTitle(entry, compact: true),
      ?subtitle,
    ].join(' · ');
    final time = AppDateTime.formatLocalHourMinute(entry.startTime);
    final baseTitleStyle = theme.textTheme.bodyMedium?.copyWith(
      color: primaryTextColor,
      fontSize: fontSize,
      fontWeight: FontWeight.w500,
      height: 1,
    );
    final titleStyle = entry.isCancelled
        ? CalendarPresentationTheme.cancelledTitleStyle(context, baseTitleStyle)
        : baseTitleStyle;
    final timeStyle = baseTitleStyle?.copyWith(
      color: secondaryTextColor.withValues(alpha: 0.58),
      fontWeight: FontWeight.w400,
    );

    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (indicatorColor != null) ...[
            Container(
              width: indicatorWidth,
              decoration: BoxDecoration(
                color: indicatorColor,
                borderRadius: BorderRadius.circular(indicatorWidth / 2),
              ),
            ),
            const SizedBox(width: indicatorGap),
          ],
          Expanded(
            child: ClipRect(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final showTime = _fitsOnOneLine(
                    context,
                    maxWidth: constraints.maxWidth,
                    title: title,
                    time: time,
                    titleStyle: titleStyle,
                    timeStyle: timeStyle,
                  );
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: title,
                            semanticsLabel:
                                CalendarPresentationTheme.cancelledTitleSemantics(
                                  title,
                                  isCancelled: entry.isCancelled,
                                ),
                            style: titleStyle,
                          ),
                          if (showTime)
                            TextSpan(text: '  $time', style: timeStyle),
                        ],
                      ),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      textHeightBehavior: _tightTextHeight,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Startzeit nur zeigen, wenn Titel und Zeit vollständig passen – sonst hat
  /// der Titel Vorrang.
  static bool _fitsOnOneLine(
    BuildContext context, {
    required double maxWidth,
    required String title,
    required String time,
    required TextStyle? titleStyle,
    required TextStyle? timeStyle,
  }) {
    if (!maxWidth.isFinite) return true;
    final painter = TextPainter(
      text: TextSpan(
        children: [
          TextSpan(text: title, style: titleStyle),
          TextSpan(text: '  $time', style: timeStyle),
        ],
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final fits = painter.width <= maxWidth;
    painter.dispose();
    return fits;
  }
}
