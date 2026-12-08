import 'dart:math' as math;

import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/domain/layout/school_track_lane_order.dart';
import 'package:chronoapp/features/calendar/domain/calendar_entry_span.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_day_marker_pill.dart';

const double kWeekScheduleHourHeight = 72;
const double kWeekScheduleAdjacentEntryGap = 2;
const double kWeekScheduleDefaultStartMinute = 8 * 60.0;
const double kWeekScheduleDefaultEndMinute = 18 * 60.0;
const WeekScheduleBounds kWeekScheduleDefaultEmptyBounds = WeekScheduleBounds(
  startMinute: kWeekScheduleDefaultStartMinute,
  endMinute: kWeekScheduleDefaultEndMinute,
);

class WeekScheduleBounds {
  const WeekScheduleBounds({
    required this.startMinute,
    required this.endMinute,
  });

  final double startMinute;
  final double endMinute;

  double get durationMinutes => endMinute - startMinute;

  double heightForHourHeight(double hourHeight) {
    return durationMinutes / 60.0 * hourHeight;
  }
}

class WeekEntryPlacement {
  const WeekEntryPlacement({
    required this.entry,
    required this.top,
    required this.height,
    required this.lane,
    required this.laneCount,
    required this.insetTop,
    required this.insetBottom,
    this.continuesBefore = false,
    this.continuesAfter = false,
  });

  final CalendarEntry entry;
  final double top;
  final double height;
  final int lane;
  final int laneCount;
  final double insetTop;
  final double insetBottom;

  /// Mehrtägiger Termin setzt am Vortag fort bzw. am Folgetag (Fortsetzungskante).
  final bool continuesBefore;
  final bool continuesAfter;

  WeekEntryPlacement copyWith({required int laneCount}) {
    return WeekEntryPlacement(
      entry: entry,
      top: top,
      height: height,
      lane: lane,
      laneCount: laneCount,
      insetTop: insetTop,
      insetBottom: insetBottom,
      continuesBefore: continuesBefore,
      continuesAfter: continuesAfter,
    );
  }
}

/// Sichtbarer Abschnitt eines mehrtägigen Termins an [day] in Minuten.
class WeekDaySlice {
  const WeekDaySlice({
    required this.start,
    required this.end,
    required this.continuesBefore,
    required this.continuesAfter,
  });

  final double start;
  final double end;
  final bool continuesBefore;
  final bool continuesAfter;
}

/// `null` für eintägige Termine (Verhalten wie bisher) und Termine, die [day]
/// nicht abdecken (zweiter Wert `false`).
(WeekDaySlice?, bool) weekDaySliceFor(CalendarEntry entry, DateTime day) {
  if (!isCalendarMultiDayBarEntry(entry)) return (null, true);
  final info = calendarEntryDayInfo(entry, day);
  if (info == null) return (null, false);
  final first = info.segment == CalendarDaySegment.first;
  final last = info.segment == CalendarDaySegment.last;
  final dayStart = AppDateTime.localDay(day);
  final start = first ? _minuteOfDay(info.visibleStart) : 0.0;
  var end = 24 * 60.0;
  if (last) {
    final next = AppDateTime.addLocalCalendarDays(dayStart, 1);
    end = info.visibleEnd.isBefore(next)
        ? _minuteOfDay(info.visibleEnd)
        : 24 * 60.0;
  }
  return (
    WeekDaySlice(
      start: start,
      end: end,
      continuesBefore: !first,
      continuesAfter: !last,
    ),
    true,
  );
}

/// Grenzen des Rasters. Mit [days] (Tag je Eintragsliste) tragen mehrtägige
/// Termine nur ihre echten Kanten bei (Abfahrt am ersten, Ankunft am letzten
/// Tag); Mitteltage und Tagesgrenzen erweitern das Raster nicht, sie werden
/// am Rasterrand abgeschnitten.
WeekScheduleBounds? computeWeekScheduleBounds(
  List<List<CalendarEntry>> entriesByDay, {
  List<DateTime>? days,
}) {
  double? startMin;
  double? endMin;

  for (var dayIndex = 0; dayIndex < entriesByDay.length; dayIndex++) {
    final dayEntries = entriesByDay[dayIndex];
    for (final entry in dayEntries) {
      if (days != null && dayIndex < days.length) {
        final (slice, covers) = weekDaySliceFor(entry, days[dayIndex]);
        if (!covers) continue;
        if (slice != null) {
          if (!slice.continuesBefore) {
            startMin = startMin == null
                ? slice.start
                : math.min(startMin, slice.start);
          }
          if (!slice.continuesAfter && slice.end < 24 * 60.0) {
            endMin = endMin == null ? slice.end : math.max(endMin, slice.end);
          }
          continue;
        }
      }
      final startLocal = AppDateTime.toLocal(entry.startTime);
      final endLocal = AppDateTime.toLocal(entry.endTime);
      final entryStart = _minuteOfDay(startLocal);
      final entryEnd = AppDateTime.isSameLocalDay(startLocal, endLocal)
          ? _minuteOfDay(endLocal)
          : 24 * 60.0;

      startMin = startMin == null ? entryStart : math.min(startMin, entryStart);
      endMin = endMin == null ? entryEnd : math.max(endMin, entryEnd);
    }
  }

  if (startMin != null && endMin == null) {
    // Nur Abfahrten ohne Ende im Raster: bis zum üblichen Rasterende.
    endMin = math.max(startMin + 60, kWeekScheduleDefaultEndMinute);
  } else if (endMin != null && startMin == null) {
    startMin = math.min(endMin - 60, kWeekScheduleDefaultStartMinute);
  }
  if (startMin == null || endMin == null || endMin <= startMin) {
    return null;
  }

  return WeekScheduleBounds(startMinute: startMin, endMinute: endMin);
}

WeekScheduleBounds computeWeekScheduleBoundsOrDefault(
  List<List<CalendarEntry>> entriesByDay, {
  List<DateTime>? days,
}) {
  return computeWeekScheduleBounds(entriesByDay, days: days) ??
      kWeekScheduleDefaultEmptyBounds;
}

List<WeekEntryPlacement> buildWeekEntryPlacements({
  required List<CalendarEntry> entries,
  required DateTime day,
  required WeekScheduleBounds bounds,
  required double hourHeight,
  double adjacentEntryGap = kWeekScheduleAdjacentEntryGap,
  List<String> ownSchoolTracks = const [],
}) {
  final intervals = _buildIntervals(
    entries: entries,
    day: day,
    bounds: bounds,
    ownSchoolTracks: ownSchoolTracks,
  );
  final placements = <WeekEntryPlacement>[];
  var index = 0;

  while (index < intervals.length) {
    final group = <_EntryInterval>[intervals[index]];
    var groupEnd = intervals[index].end;
    index++;

    while (index < intervals.length && intervals[index].start < groupEnd) {
      group.add(intervals[index]);
      groupEnd = math.max(groupEnd, intervals[index].end);
      index++;
    }

    final laneEnds = <double>[];
    final groupPlacements = <WeekEntryPlacement>[];
    for (var i = 0; i < group.length; i++) {
      final interval = group[i];
      var lane = laneEnds.indexWhere((end) => end <= interval.start);
      if (lane == -1) {
        lane = laneEnds.length;
        laneEnds.add(interval.end);
      } else {
        laneEnds[lane] = interval.end;
      }

      final top = _minutesToPixels(
        interval.start - bounds.startMinute,
        hourHeight,
      );
      final height = _minutesToPixels(
        interval.end - interval.start,
        hourHeight,
      );
      groupPlacements.add(
        WeekEntryPlacement(
          entry: interval.entry,
          top: top,
          height: math.max(1, height),
          lane: lane,
          laneCount: 1,
          insetTop: _touchesPrevious(intervals, interval)
              ? adjacentEntryGap / 2
              : 0,
          insetBottom: _touchesNext(intervals, interval)
              ? adjacentEntryGap / 2
              : 0,
          continuesBefore: interval.continuesBefore,
          continuesAfter: interval.continuesAfter,
        ),
      );
    }

    final laneCount = math.max(1, laneEnds.length);
    placements.addAll(
      groupPlacements.map(
        (placement) => placement.copyWith(laneCount: laneCount),
      ),
    );
  }

  return placements;
}

List<_EntryInterval> _buildIntervals({
  required List<CalendarEntry> entries,
  required DateTime day,
  required WeekScheduleBounds bounds,
  List<String> ownSchoolTracks = const [],
}) {
  final intervals = <_EntryInterval>[];

  for (final entry in entries) {
    final (slice, covers) = weekDaySliceFor(entry, day);
    if (!covers) continue;
    if (slice != null) {
      final start = math.max(slice.start, bounds.startMinute);
      final end = math.min(slice.end, bounds.endMinute);
      if (end <= start) continue;
      intervals.add(
        _EntryInterval(
          entry: entry,
          start: start,
          end: math.max(start + 1, end),
          continuesBefore: slice.continuesBefore,
          continuesAfter: slice.continuesAfter,
        ),
      );
      continue;
    }
    final startLocal = AppDateTime.toLocal(entry.startTime);
    final endLocal = AppDateTime.toLocal(entry.endTime);
    if (!AppDateTime.isSameLocalDay(startLocal, day)) continue;

    final start = _minuteOfDay(startLocal);
    final end = AppDateTime.isSameLocalDay(startLocal, endLocal)
        ? _minuteOfDay(endLocal)
        : 24 * 60.0;
    intervals.add(
      _EntryInterval(entry: entry, start: start, end: math.max(start + 1, end)),
    );
  }

  intervals.sort((a, b) {
    final byStart = a.start.compareTo(b.start);
    if (byStart != 0) return byStart;
    final byEnd = b.end.compareTo(a.end);
    if (byEnd != 0) return byEnd;
    return compareCalendarEntriesForLaneOrder(
      a.entry,
      b.entry,
      ownSchoolTracks: ownSchoolTracks,
    );
  });
  return intervals;
}

bool _touchesPrevious(List<_EntryInterval> intervals, _EntryInterval current) {
  return intervals
      .where((interval) => !identical(interval, current))
      .any((previous) => _sameMinute(previous.end, current.start));
}

bool _touchesNext(List<_EntryInterval> intervals, _EntryInterval current) {
  return intervals
      .where((interval) => !identical(interval, current))
      .any((next) => _sameMinute(current.end, next.start));
}

bool _sameMinute(double a, double b) => (a - b).abs() < 0.001;

double _minuteOfDay(DateTime value) {
  return value.hour * 60.0 +
      value.minute +
      value.second / 60.0 +
      value.millisecond / 60000.0;
}

double _minutesToPixels(double minutes, double hourHeight) {
  return minutes / 60.0 * hourHeight;
}

class _EntryInterval {
  const _EntryInterval({
    required this.entry,
    required this.start,
    required this.end,
    this.continuesBefore = false,
    this.continuesAfter = false,
  });

  final CalendarEntry entry;
  final double start;
  final double end;
  final bool continuesBefore;
  final bool continuesAfter;
}
