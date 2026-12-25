import '../../../core/time/app_date_time.dart';
import 'models/calendar_entry.dart';

/// Lage eines Eintrags an einem bestimmten lokalen Tag.
enum CalendarDaySegment { single, first, middle, last }

/// Zeitraum eines Eintrags (alle Zeiten lokal, Europe/Berlin auf dem Gerät).
///
/// Beginn = früheste von `startTime` und `firstScheduleStart`, Ende =
/// späteste von `endTime` und `lastScheduleEnd`. Ein Ende genau um 00:00
/// zählt zum Vortag.
class CalendarEntrySpan {
  const CalendarEntrySpan({
    required this.start,
    required this.end,
    required this.days,
    this.departure,
    this.arrival,
  });

  final DateTime start;
  final DateTime end;

  /// Abgedeckte lokale Tage (Mitternacht), aufsteigend, mindestens einer.
  final List<DateTime> days;

  /// Beginn des ersten Ablaufplan-Punkts (Abfahrt), lokal.
  final DateTime? departure;

  /// Ende des letzten Ablaufplan-Punkts (Ankunft), lokal.
  final DateTime? arrival;

  bool get isMultiDay => days.length > 1;

  bool coversDay(DateTime day) {
    final d = AppDateTime.localDay(day);
    return days.any((x) => x == d);
  }
}

/// Sicht eines Eintrags auf einen einzelnen Tag.
class CalendarEntryDayInfo {
  const CalendarEntryDayInfo({
    required this.day,
    required this.segment,
    required this.visibleStart,
    required this.visibleEnd,
    required this.span,
  });

  final DateTime day;
  final CalendarDaySegment segment;

  /// Sichtbarer Beginn an diesem Tag (lokal).
  final DateTime visibleStart;

  /// Sichtbares Ende an diesem Tag (lokal; Tagesende = nächste Mitternacht).
  final DateTime visibleEnd;

  final CalendarEntrySpan span;

  DateTime? get departure => span.departure;
  DateTime? get arrival => span.arrival;
}

CalendarEntrySpan calendarEntrySpan(CalendarEntry entry) {
  var start = entry.startTime.toLocal();
  var end = entry.endTime.toLocal();
  if (end.isBefore(start)) end = start;

  final first = entry.firstScheduleStart?.toLocal();
  final last = entry.lastScheduleEnd?.toLocal();
  if (first != null && first.isBefore(start)) start = first;
  if (last != null && last.isAfter(end)) end = last;

  final firstDay = AppDateTime.localDay(start);
  var lastDay = AppDateTime.localDay(end);
  if (end.isAfter(start) && end == lastDay) {
    lastDay = DateTime(lastDay.year, lastDay.month, lastDay.day - 1);
  }
  final count = AppDateTime.localCalendarDaysBetween(firstDay, lastDay);
  final days = <DateTime>[
    for (var i = 0; i <= (count < 0 ? 0 : count); i++)
      DateTime(firstDay.year, firstDay.month, firstDay.day + i),
  ];

  return CalendarEntrySpan(
    start: start,
    end: end,
    days: days,
    departure: first,
    arrival: last,
  );
}

/// `null`, wenn der Eintrag [day] nicht abdeckt.
CalendarEntryDayInfo? calendarEntryDayInfo(CalendarEntry entry, DateTime day) {
  final span = calendarEntrySpan(entry);
  final d = AppDateTime.localDay(day);
  final index = span.days.indexWhere((x) => x == d);
  if (index < 0) return null;

  final isFirst = index == 0;
  final isLast = index == span.days.length - 1;
  final segment = switch ((isFirst, isLast)) {
    (true, true) => CalendarDaySegment.single,
    (true, false) => CalendarDaySegment.first,
    (false, true) => CalendarDaySegment.last,
    _ => CalendarDaySegment.middle,
  };
  return CalendarEntryDayInfo(
    day: d,
    segment: segment,
    visibleStart: isFirst ? span.start : d,
    visibleEnd: isLast ? span.end : DateTime(d.year, d.month, d.day + 1),
    span: span,
  );
}

/// Ob ein Eintrag im Wochenraster über mehrere Tage läuft (z. B. Reise):
/// weder Unterricht, Mahlzeit, Ferien noch Chorserie.
bool isMultiDayTimelineEntry(CalendarEntry entry) {
  final eligible = switch (entry.type) {
    CalendarEntryType.lesson ||
    CalendarEntryType.meal ||
    CalendarEntryType.breakType => false,
    CalendarEntryType.choir => !entry.isRecurringInstance,
    CalendarEntryType.event => true,
  };
  return eligible && calendarEntrySpan(entry).isMultiDay;
}
