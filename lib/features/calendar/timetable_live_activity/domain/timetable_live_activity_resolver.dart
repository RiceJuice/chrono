import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_display_filters.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_filters_state.dart';
import 'package:chronoapp/features/calendar/domain/layout/school_track_lane_order.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/domain/timetable_live_activity_segment.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/domain/timetable_live_activity_snapshot.dart';
import 'package:chronoapp/features/calendar/presentation/helpers/lesson_week_grid_display_name.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/timetable_live_activity_constants.dart';
import 'package:flutter/material.dart';

typedef TimetableAccentResolver = Color Function(CalendarEntry entry);

/// Ermittelt den Tages-Stundenplan für die Live Activity.
abstract final class TimetableLiveActivityResolver {
  TimetableLiveActivityResolver._();

  /// Wie im Wochen-Stundenplan: unbekannte Metadaten ausblenden, wenn
  /// Profil-Filter aktiv sind.
  static bool _hideUnknownWhenFilterActive(CalendarFiltersState filters) =>
      filters.hasInitializedDefaults && filters.hasActiveFilters;

  /// Eigene Unterrichtsstunden eines Tages, nach Beginn sortiert.
  static List<CalendarEntry> _ownLessons({
    required DateTime day,
    required List<CalendarEntry> entries,
    required CalendarFiltersState filters,
  }) {
    return applyCalendarDisplayFilters(
        entries: entries,
        filters: filters,
        hideUnknownWhenFilterActive: _hideUnknownWhenFilterActive(filters),
        forEventList: true,
      ).where((entry) {
        return entry.type == CalendarEntryType.lesson &&
            entry.endTime.isAfter(entry.startTime) &&
            AppDateTime.isSameLocalDay(entry.startTime, day) &&
            lessonMatchesOwnSchoolProfile(entry: entry, filters: filters);
      }).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }

  static TimetableLiveActivitySnapshot? resolve({
    required DateTime day,
    required List<CalendarEntry> entries,
    required CalendarFiltersState filters,
    required TimetableAccentResolver resolveAccent,
    String? Function(CalendarEntry entry)? imageUrlForEntry,
    DateTime? now,
  }) {
    final clock = now ?? AppClock.now();
    final localDay = AppDateTime.localDay(day);
    if (!AppDateTime.isTodayLocal(localDay, now: clock)) {
      if (clock.isBefore(localDay)) return null;
    }

    final ownProfileEntries = _ownLessons(
      day: localDay,
      entries: entries,
      filters: filters,
    );
    if (ownProfileEntries.isEmpty) return null;

    final firstLesson = ownProfileEntries.first;
    final firstLessonStart = AppDateTime.toLocal(firstLesson.startTime);
    final activityStart = firstLessonStart.subtract(
      const Duration(minutes: kTimetableLiveActivityPreStartMinutes),
    );
    final activityStartMs = activityStart.millisecondsSinceEpoch;

    final segments = ownProfileEntries
        .map(
          (entry) => _segmentFromEntry(
            entry: entry,
            resolveAccent: resolveAccent,
            imageUrlForEntry: imageUrlForEntry,
          ),
        )
        .toList(growable: false);

    final lastEnd = segments
        .map((s) => s.endMs)
        .reduce((a, b) => a > b ? a : b);

    if (clock.millisecondsSinceEpoch >= lastEnd) return null;
    if (clock.isBefore(activityStart)) return null;

    final dayDateKey = timetableDayDateKey(localDay);
    final resolved = _resolveCurrent(
      segments: segments,
      activityStartMs: activityStartMs,
      nowMs: clock.millisecondsSinceEpoch,
    );
    if (resolved == null) return null;

    final remainingLessons = _remainingLessonCount(
      segments: segments,
      fromIndex: resolved.index,
      isPreStart: resolved.isPreStart,
    );

    final current = segments[resolved.index];
    final next = resolved.index + 1 < segments.length
        ? segments[resolved.index + 1]
        : null;

    return TimetableLiveActivitySnapshot(
      dayDateKey: dayDateKey,
      customId: liveActivityCustomIdForTimetableDay(dayDateKey),
      segments: segments,
      activityStartMs: activityStartMs,
      dayEndMs: lastEnd,
      currentIndex: resolved.index,
      currentTitle: current.title,
      currentSubtitle: current.subtitle,
      hasNext: next != null,
      nextTitle: next?.title ?? '',
      nextSubtitle: next?.subtitle ?? '',
      segmentStartMs: resolved.segmentStartMs,
      segmentEndMs: resolved.segmentEndMs,
      accentColorHex: current.accentColorHex,
      isMeal: current.isMeal,
      imageUrl: current.imageUrl ?? '',
      remainingLessons: remainingLessons,
      isPreStart: resolved.isPreStart,
    );
  }

  static DateTime? activityStartForDay({
    required DateTime day,
    required List<CalendarEntry> entries,
    required CalendarFiltersState filters,
  }) {
    final lessons = _ownLessons(day: day, entries: entries, filters: filters);
    if (lessons.isEmpty) return null;
    return AppDateTime.toLocal(lessons.first.startTime).subtract(
      const Duration(minutes: kTimetableLiveActivityPreStartMinutes),
    );
  }

  static DateTime? dayEndForDay({
    required DateTime day,
    required List<CalendarEntry> entries,
    required CalendarFiltersState filters,
  }) {
    final lessons = _ownLessons(day: day, entries: entries, filters: filters);
    if (lessons.isEmpty) return null;
    final last = lessons.reduce(
      (a, b) => a.endTime.isAfter(b.endTime) ? a : b,
    );
    return AppDateTime.toLocal(last.endTime);
  }

  /// Nächster Zeitpunkt nach [now], an dem sich die Anzeige ändert:
  /// Activity-Start, Stundenbeginn oder Stundenende. Null, wenn heute nichts
  /// mehr kommt.
  static DateTime? nextBoundaryAfter({
    required DateTime day,
    required List<CalendarEntry> entries,
    required CalendarFiltersState filters,
    required DateTime now,
  }) {
    final lessons = _ownLessons(day: day, entries: entries, filters: filters);
    if (lessons.isEmpty) return null;
    final boundaries = <DateTime>[
      AppDateTime.toLocal(lessons.first.startTime).subtract(
        const Duration(minutes: kTimetableLiveActivityPreStartMinutes),
      ),
      for (final lesson in lessons) ...[
        AppDateTime.toLocal(lesson.startTime),
        AppDateTime.toLocal(lesson.endTime),
      ],
    ]..sort();
    for (final boundary in boundaries) {
      if (boundary.isAfter(now)) return boundary;
    }
    return null;
  }

  static TimetableLiveActivitySegment _segmentFromEntry({
    required CalendarEntry entry,
    required TimetableAccentResolver resolveAccent,
    String? Function(CalendarEntry entry)? imageUrlForEntry,
  }) {
    final start = AppDateTime.toLocal(entry.startTime);
    final end = AppDateTime.toLocal(entry.endTime);
    final subtitle = entry.type == CalendarEntryType.lesson
        ? (entry.location?.trim() ?? '')
        : '';

    return TimetableLiveActivitySegment(
      id: entry.id,
      type: entry.type,
      title: entry.eventName,
      shortTitle: _shortTitleForEntry(entry),
      subtitle: subtitle,
      startMs: start.millisecondsSinceEpoch,
      endMs: end.millisecondsSinceEpoch,
      accentColorHex: TimetableLiveActivitySegment.accentHexFor(
        resolveAccent(entry),
      ),
      imageUrl: entry.type == CalendarEntryType.meal
          ? imageUrlForEntry?.call(entry)
          : null,
    );
  }

  static ({int index, int segmentStartMs, int segmentEndMs, bool isPreStart})?
  _resolveCurrent({
    required List<TimetableLiveActivitySegment> segments,
    required int activityStartMs,
    required int nowMs,
  }) {
    if (segments.isEmpty) return null;

    for (var i = 0; i < segments.length; i++) {
      final segment = segments[i];
      if (nowMs < segment.startMs) {
        final gapStart = i > 0 ? segments[i - 1].endMs : activityStartMs;
        return (
          index: i,
          segmentStartMs: gapStart,
          segmentEndMs: segment.startMs,
          isPreStart: true,
        );
      }
      if (nowMs < segment.endMs) {
        return (
          index: i,
          segmentStartMs: segment.startMs,
          segmentEndMs: segment.endMs,
          isPreStart: false,
        );
      }
    }

    return null;
  }

  static String _shortTitleForEntry(CalendarEntry entry) {
    if (entry.type == CalendarEntryType.meal) return 'Essen';
    final display = lessonWeekGridDisplayName(entry.eventName);
    if (display.length <= 3) return display;
    return display.substring(0, 3);
  }

  static int _remainingLessonCount({
    required List<TimetableLiveActivitySegment> segments,
    required int fromIndex,
    required bool isPreStart,
  }) {
    var count = 0;
    for (var i = fromIndex; i < segments.length; i++) {
      final segment = segments[i];
      if (!segment.isLesson) continue;
      if (i == fromIndex && !isPreStart) continue;
      count++;
    }
    return count;
  }
}
