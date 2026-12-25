import '../event_editor/data/calendar_event_recurrence_id.dart';
import 'calendar_series_instance_cancellation.dart';
import 'models/calendar_entry.dart';

/// Stabiler Schlüssel für Serien-Instanz-Overrides (`series_id` + `recurrence_id`).
String? calendarSeriesOverrideKey(String? seriesId, DateTime? recurrenceId) {
  if (seriesId == null || seriesId.isEmpty || recurrenceId == null) {
    return null;
  }
  return '$seriesId|${formatCalendarRecurrenceId(recurrenceId)}';
}

/// `recurrence_id` aus der DB, sonst `start_time` als Fallback für Overrides.
DateTime? resolveCalendarEventRecurrenceId(CalendarEntry event) {
  if (event.seriesId == null || event.seriesId!.isEmpty) {
    return null;
  }
  return event.recurrenceId ?? event.startTime;
}

bool isCalendarEventVisibleInUtcWindow(
  CalendarEntry event, {
  required DateTime startUtc,
  required DateTime endExclusiveUtc,
}) {
  if (event.type == CalendarEntryType.breakType) {
    return true;
  }
  // Überlappung des Zeitraums (Start/Ende und Ablaufplan) mit dem Fenster.
  var start = event.startTime.toUtc();
  var end = event.endTime.toUtc();
  if (end.isBefore(start)) end = start;
  final first = event.firstScheduleStart?.toUtc();
  final last = event.lastScheduleEnd?.toUtc();
  if (first != null && first.isBefore(start)) start = first;
  if (last != null && last.isAfter(end)) end = last;

  if (!start.isBefore(endExclusiveUtc)) return false;
  if (end.isAfter(startUtc)) return true;
  // Ohne Dauer zählt der Beginn: im Fenster, wenn er nicht davor liegt.
  return !end.isAfter(start) && !start.isBefore(startUtc);
}

/// Blendet Serien-Instanzen aus, wenn ein passender Eintrag in
/// [calendar_events] existiert (Override oder Storno).
List<CalendarEntry> mergeCalendarEntriesWithSeriesOverrides({
  required List<CalendarEntry> events,
  required List<CalendarEntry> expandedSeries,
  required DateTime startUtc,
  required DateTime endExclusiveUtc,
}) {
  final overrides = <String>{};
  final visibleEvents = <CalendarEntry>[];

  for (final event in events) {
    final recurrenceForKey = resolveCalendarEventRecurrenceId(event);
    final key = calendarSeriesOverrideKey(event.seriesId, recurrenceForKey);
    if (key != null) {
      overrides.add(key);
      if (!isCalendarSeriesInstanceCancellation(event) &&
          isCalendarEventVisibleInUtcWindow(
            event,
            startUtc: startUtc,
            endExclusiveUtc: endExclusiveUtc,
          )) {
        visibleEvents.add(event);
      }
    } else {
      visibleEvents.add(event);
    }
  }

  final remainingSeries = expandedSeries.where((seriesEntry) {
    final key = calendarSeriesOverrideKey(
      seriesEntry.seriesId,
      seriesEntry.recurrenceId,
    );
    return key == null || !overrides.contains(key);
  });

  return [...visibleEvents, ...remainingSeries];
}
