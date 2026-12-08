import 'package:intl/intl.dart';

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

const List<String> _kWeekdayShort = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

/// Kurzer Umschalter-Text eines Reisetags, z. B. „Fr 11.12.“.
String scheduleDaySwitcherLabel(DateTime day) {
  final dd = day.day.toString().padLeft(2, '0');
  final mm = day.month.toString().padLeft(2, '0');
  return '${_kWeekdayShort[day.weekday - 1]} $dd.$mm.';
}

/// Semantik-Text eines Reisetags, z. B. „Freitag, 11. Dezember, Tag 1 von 3“.
String scheduleDaySemanticLabel(DateTime day, int index, int total) =>
    '${AppDateTime.formatLocalFullWeekdayDate(day)}, '
    'Tag ${index + 1} von $total';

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

/// Kopfzeilen des Event-Sheets für einen gewählten Reisetag.
class ScheduleDayHeader {
  const ScheduleDayHeader({
    required this.dateText,
    required this.timeText,
    required this.rangeText,
  });

  /// z. B. „Samstag, 12. Dezember“.
  final String dateText;

  /// z. B. „ab 08:00 Uhr“, „ganztägig“ oder „bis 17:00 Uhr“.
  final String timeText;

  /// z. B. „Tag 2 von 3 · 11.–13. Dezember“.
  final String rangeText;
}

/// Kopfzeilen für Tag [index] von [days] (aufsteigend, lokal); `null`, wenn
/// der Eintrag den Tag nicht abdeckt oder es nur einen Tag gibt.
ScheduleDayHeader? scheduleDayHeader(
  CalendarEntry entry,
  List<DateTime> days,
  int index,
) {
  if (days.length < 2 || index < 0 || index >= days.length) return null;
  final day = days[index];
  final info = calendarEntryDayInfo(entry, day);
  if (info == null) return null;

  String hm(DateTime t) => AppDateTime.formatLocalHourMinute(t);
  final timeText = switch (info.segment) {
    CalendarDaySegment.first => 'ab ${hm(info.visibleStart)} Uhr',
    CalendarDaySegment.last => 'bis ${hm(info.visibleEnd)} Uhr',
    _ => kCalendarAllDayLabel,
  };

  final first = days.first;
  final last = days.last;
  final month = DateFormat('MMMM', 'de');
  final range = first.month == last.month
      ? '${first.day}.–${last.day}. ${month.format(last)}'
      : '${first.day}. ${month.format(first)} – '
            '${last.day}. ${month.format(last)}';

  return ScheduleDayHeader(
    dateText: AppDateTime.formatLocalFullWeekdayDate(day),
    timeText: timeText,
    rangeText: 'Tag ${index + 1} von ${days.length} · $range',
  );
}
