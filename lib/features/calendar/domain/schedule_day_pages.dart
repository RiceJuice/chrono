import '../../../core/time/app_date_time.dart';
import 'calendar_entry_span.dart';
import 'calendar_entry_time_rows.dart' show kCalendarAllDayLabel;
import 'models/calendar_entry.dart';
import 'models/event_schedule.dart';

/// Ablaufplan-Punkte eines lokalen Reisetags.
class ScheduleDayPage {
  const ScheduleDayPage({required this.day, required this.schedules});

  /// Lokaler Tag (Mitternacht).
  final DateTime day;

  /// Punkte, die an diesem Tag beginnen (chronologisch wie die Eingabe).
  final List<EventSchedule> schedules;
}

/// Teilt [schedules] auf die Reisetage von [entry] auf.
///
/// Ein Punkt gehört zu seinem lokalen Starttag, auch wenn er über Mitternacht
/// läuft. Liegt ein Punkt außerhalb der Span-Tage (sollte nicht vorkommen),
/// wird er dem nächstliegenden ersten/letzten Tag zugeordnet. Tage ohne Punkte
/// bleiben als leere Seite erhalten.
List<ScheduleDayPage> scheduleDayPages(
  CalendarEntry entry,
  List<EventSchedule> schedules,
) {
  final days = calendarEntrySpan(entry).days;
  final buckets = <List<EventSchedule>>[for (final _ in days) []];
  for (final schedule in schedules) {
    final day = AppDateTime.localDay(schedule.startTime);
    var index = days.indexWhere((d) => d == day);
    if (index < 0) index = day.isBefore(days.first) ? 0 : days.length - 1;
    buckets[index].add(schedule);
  }
  return [
    for (var i = 0; i < days.length; i++)
      ScheduleDayPage(day: days[i], schedules: buckets[i]),
  ];
}

/// Startseite des Tageskarussells: [tappedDay], sonst der heutige Tag, wenn er
/// in der Reise liegt, sonst der erste Tag.
int scheduleInitialDayIndex(
  List<DateTime> days, {
  DateTime? tappedDay,
  required DateTime today,
}) {
  if (days.isEmpty) return 0;
  for (final candidate in [tappedDay, today]) {
    if (candidate == null) continue;
    final d = AppDateTime.localDay(candidate);
    final index = days.indexWhere((x) => x == d);
    if (index >= 0) return index;
  }
  return 0;
}

/// Zeitangabe eines Ablaufpunkts („HH:mm – HH:mm“).
///
/// Fehlt das Ende, gilt der Start des nächsten Punkts, aber nur am selben
/// lokalen Tag; über die Tagesgrenze hinweg wird nur der Start gezeigt.
///
/// Beginnt der Punkt um 00:00 und hat kein Ende, gilt er als ohne Uhrzeit
/// („ganztägig“).
String scheduleTimeRangeLabel(EventSchedule schedule, EventSchedule? next) {
  final local = schedule.startTime.toLocal();
  if (schedule.endTime == null && local.hour == 0 && local.minute == 0) {
    return kCalendarAllDayLabel;
  }
  final start = AppDateTime.formatLocalHourMinute(schedule.startTime);
  final end = schedule.endTime;
  if (end != null) {
    return '$start – ${AppDateTime.formatLocalHourMinute(end)}';
  }
  if (next != null &&
      AppDateTime.isSameLocalDay(schedule.startTime, next.startTime)) {
    return '$start – ${AppDateTime.formatLocalHourMinute(next.startTime)}';
  }
  return start;
}
