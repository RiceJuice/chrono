import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:flutter/material.dart';

import '../../../domain/calendar_entry_span.dart';
import '../../../domain/models/calendar_entry.dart';
import '../calendar_week_layout_tokens.dart';
import 'calendar_day_marker_pill.dart' show TimelineSegment;
import 'calendar_marker_color_resolver.dart';

/// Standard-Zeitachse der Tagespille (10 bis 20 Uhr), auf die der Zeitanteil
/// von Abfahrt und Ankunft abgebildet wird.
const int kMultiDayBarTimelineStartMinute = 10 * 60;
const int kMultiDayBarTimelineEndMinute = 20 * 60;

/// Ob ein Eintrag als durchgehender Balken statt als Tagespille gezeichnet
/// wird: mehrtägig und weder Unterricht, Mahlzeit, Ferien noch Chorserie.
bool isCalendarMultiDayBarEntry(CalendarEntry entry) {
  if (entry.type == CalendarEntryType.lesson ||
      entry.type == CalendarEntryType.meal ||
      entry.type == CalendarEntryType.breakType) {
    return false;
  }
  if (entry.type == CalendarEntryType.choir && entry.isRecurringInstance) {
    return false;
  }
  return calendarEntrySpan(entry).isMultiDay;
}

/// Zeitanteil (0..1) einer Minute des Tages auf der Pillen-Zeitachse.
double multiDayBarFractionForMinute(int minuteOfDay) {
  const range = kMultiDayBarTimelineEndMinute - kMultiDayBarTimelineStartMinute;
  return ((minuteOfDay - kMultiDayBarTimelineStartMinute) / range).clamp(
    0.0,
    1.0,
  );
}

/// Ein Tagesstück eines mehrtägigen Balkens.
class CalendarMultiDayBarPiece {
  const CalendarMultiDayBarPiece({
    required this.entryId,
    required this.type,
    required this.choir,
    required this.day,
    required this.segment,
    required this.startFraction,
    required this.endFraction,
  });

  final String entryId;
  final CalendarEntryType type;
  final BackendChoir choir;
  final DateTime day;

  /// `first`, `middle` oder `last`.
  final CalendarDaySegment segment;

  /// Zeitanteil, an dem der Balken am ersten Tag beginnt (sonst 0).
  final double startFraction;

  /// Zeitanteil, an dem der Balken am letzten Tag endet (sonst 1).
  final double endFraction;

  bool get continuesFromPrevious =>
      segment == CalendarDaySegment.middle ||
      segment == CalendarDaySegment.last;
  bool get continuesToNext =>
      segment == CalendarDaySegment.first ||
      segment == CalendarDaySegment.middle;
}

int _minuteOfDay(DateTime day, DateTime t) {
  return t.difference(day).inMinutes.clamp(0, Duration.minutesPerDay).toInt();
}

/// Tagesstücke aller mehrtägigen Balken-Einträge, nach lokalem Tag.
Map<DateTime, List<CalendarMultiDayBarPiece>> buildMultiDayBarPieces(
  List<CalendarEntry> entries,
) {
  final result = <DateTime, List<CalendarMultiDayBarPiece>>{};
  final seen = <String>{};
  for (final entry in entries) {
    if (!isCalendarMultiDayBarEntry(entry)) continue;
    if (!seen.add(entry.id)) continue;
    final span = calendarEntrySpan(entry);
    for (final day in span.days) {
      final info = calendarEntryDayInfo(entry, day);
      if (info == null || info.segment == CalendarDaySegment.single) continue;
      final start = info.segment == CalendarDaySegment.first
          ? multiDayBarFractionForMinute(_minuteOfDay(day, info.visibleStart))
          : 0.0;
      final end = info.segment == CalendarDaySegment.last
          ? multiDayBarFractionForMinute(_minuteOfDay(day, info.visibleEnd))
          : 1.0;
      result
          .putIfAbsent(day, () => <CalendarMultiDayBarPiece>[])
          .add(
            CalendarMultiDayBarPiece(
              entryId: entry.id,
              type: entry.type,
              choir: entry.choir,
              day: day,
              segment: info.segment,
              startFraction: start,
              endFraction: end,
            ),
          );
    }
  }
  return result;
}

/// Lage eines Balkenstücks innerhalb einer Tageszelle (Pixel).
class CalendarMultiDayBarGeometry {
  const CalendarMultiDayBarGeometry({
    required this.left,
    required this.right,
    required this.roundLeft,
    required this.roundRight,
  });

  /// Abstand vom linken Zellenrand (negativ = in die linke Nachbarzelle).
  final double left;

  /// Abstand vom rechten Zellenrand (negativ = in die rechte Nachbarzelle).
  final double right;
  final bool roundLeft;
  final bool roundRight;

  @override
  bool operator ==(Object other) =>
      other is CalendarMultiDayBarGeometry &&
      other.left == left &&
      other.right == right &&
      other.roundLeft == roundLeft &&
      other.roundRight == roundRight;

  @override
  int get hashCode => Object.hash(left, right, roundLeft, roundRight);

  @override
  String toString() =>
      'CalendarMultiDayBarGeometry($left, $right, $roundLeft, $roundRight)';
}

/// Berechnet die Lage des Balkenstücks.
///
/// [cellWidth] ist die Breite der Zelle ohne Außenabstand; die Pille ist
/// [pillWidth] breit und mittig. Am Zeilenanfang (Montag) bzw. -ende
/// (Sonntag) endet der Balken abgerundet und setzt in der nächsten Zeile
/// fort.
CalendarMultiDayBarGeometry calendarMultiDayBarGeometry({
  required CalendarMultiDayBarPiece piece,
  required double cellWidth,
  required bool isRowStart,
  required bool isRowEnd,
  double pillWidth = kCalendarDayMarkerWidth,
  double cellMargin = kCalendarDayCellMargin,
}) {
  final pillLeft = ((cellWidth - pillWidth) / 2).clamp(0.0, double.infinity);
  final extendLeft = piece.continuesFromPrevious && !isRowStart;
  final extendRight = piece.continuesToNext && !isRowEnd;

  final left = piece.continuesFromPrevious
      ? (extendLeft ? -cellMargin : 0.0)
      : pillLeft + piece.startFraction * pillWidth;
  final right = piece.continuesToNext
      ? (extendRight ? -cellMargin : 0.0)
      : cellWidth - pillLeft - piece.endFraction * pillWidth;

  return CalendarMultiDayBarGeometry(
    left: left,
    right: right,
    roundLeft: !extendLeft,
    roundRight: !extendRight,
  );
}

/// Zeichnet die Balkenstücke eines Tages unten in der Zelle (an der Stelle
/// der Tagespille). Reiner Dekor-Layer, ohne Interaktion.
class CalendarMultiDayBarLayer extends StatelessWidget {
  const CalendarMultiDayBarLayer({
    required this.day,
    required this.pieces,
    required this.colorResolver,
    super.key,
  });

  final DateTime day;
  final List<CalendarMultiDayBarPiece> pieces;
  final CalendarMarkerColorResolver colorResolver;

  @override
  Widget build(BuildContext context) {
    if (pieces.isEmpty) return const SizedBox.shrink();
    final isRowStart = day.weekday == DateTime.monday;
    final isRowEnd = day.weekday == DateTime.sunday;
    return Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: LayoutBuilder(
            builder: (context, constraints) {
              const barHeight = kCalendarDayMarkerHeight;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var i = 0; i < pieces.length; i++)
                    _positioned(
                      pieces[i],
                      i,
                      constraints.maxWidth,
                      barHeight,
                      isRowStart,
                      isRowEnd,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _positioned(
    CalendarMultiDayBarPiece piece,
    int index,
    double cellWidth,
    double barHeight,
    bool isRowStart,
    bool isRowEnd,
  ) {
    final geometry = calendarMultiDayBarGeometry(
      piece: piece,
      cellWidth: cellWidth,
      isRowStart: isRowStart,
      isRowEnd: isRowEnd,
    );
    final radius = Radius.circular(barHeight / 2);
    final color = colorResolver.colorFor(
      TimelineSegment(
        type: piece.type,
        choir: piece.choir,
        startMinute: 0,
        endMinute: 1,
      ),
    );
    return Positioned(
      key: ValueKey('multi-day-bar-${piece.entryId}'),
      left: geometry.left,
      right: geometry.right,
      bottom: kCalendarDayMarkerBottomOffset + 1.5 + index * (barHeight + 1),
      height: barHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.horizontal(
            left: geometry.roundLeft ? radius : Radius.zero,
            right: geometry.roundRight ? radius : Radius.zero,
          ),
        ),
      ),
    );
  }
}
