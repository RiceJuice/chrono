import '../../../core/time/app_date_time.dart';
import 'calendar_entry_clock_time.dart';
import 'calendar_entry_span.dart';
import 'models/calendar_entry.dart';

/// Art einer Zeile der Zeitspalte.
enum CalendarTimeRowKind { departure, start, end, arrival, allDay }

/// Eine Zeile der Zeitspalte links am Termin.
class CalendarTimeRow {
  const CalendarTimeRow({
    required this.kind,
    required this.text,
    required this.semanticsLabel,
    this.bold = false,
  });

  final CalendarTimeRowKind kind;

  /// Angezeigter Text (nur die Zeit bzw. „ganztägig“).
  final String text;

  /// Text für VoiceOver, z. B. „Abfahrt 09:15“.
  final String semanticsLabel;

  /// Nur die Abfahrt wird fett gesetzt.
  final bool bold;

  @override
  bool operator ==(Object other) =>
      other is CalendarTimeRow &&
      other.kind == kind &&
      other.text == text &&
      other.bold == bold;

  @override
  int get hashCode => Object.hash(kind, text, bold);

  @override
  String toString() => 'CalendarTimeRow($kind, $text, bold: $bold)';
}

const String kCalendarAllDayLabel = 'ganztägig';

/// Zeigt die Zeitspalte Reisezeiten (Abfahrt, Ankunft) für [entry]?
///
/// Nur bei mehrtägigen Terminen oder wenn der erste Ablaufplan-Punkt vor dem
/// Beginn bzw. der letzte nach dem Ende der Terminzeile liegt.
bool calendarEntryHasTravelTimes(CalendarEntry entry) {
  if (entry.type == CalendarEntryType.breakType) return false;
  final span = calendarEntrySpan(entry);
  if (span.isMultiDay) return true;
  final departure = span.departure;
  final arrival = span.arrival;
  final start = entry.startTime.toLocal();
  final end = entry.endTime.toLocal();
  final earlier =
      departure != null && _minute(departure).isBefore(_minute(start));
  final later = arrival != null && _minute(arrival).isAfter(_minute(end));
  return earlier || later;
}

DateTime _minute(DateTime t) =>
    DateTime(t.year, t.month, t.day, t.hour, t.minute);

String _hm(DateTime local) => AppDateTime.formatLocalHourMinute(local);

CalendarTimeRow _row(CalendarTimeRowKind kind, String text, String prefix) {
  return CalendarTimeRow(
    kind: kind,
    text: text,
    semanticsLabel: prefix.isEmpty ? text : '$prefix $text',
    bold: kind == CalendarTimeRowKind.departure,
  );
}

const CalendarTimeRow _allDayRow = CalendarTimeRow(
  kind: CalendarTimeRowKind.allDay,
  text: kCalendarAllDayLabel,
  semanticsLabel: kCalendarAllDayLabel,
);

/// Zeilen der Zeitspalte eines Termins.
///
/// * Ohne Uhrzeit (Beginn 00:00): „ganztägig“.
/// * Ohne Reisezeiten: Beginn und Ende wie bisher.
/// * Mit Reisezeiten, chronologisch: Abfahrt (fett, nur am ersten Tag),
///   Konzertzeit (nur am Tag, an dem die Terminzeile beginnt), Ankunft (nur am
///   letzten Tag; genau 00:00 des Folgetags als „24:00“). Mittlere Tage ohne
///   Zeiten: „ganztägig“.
/// * [day] `null`: alle Zeiten des Termins (z. B. in der Vorschau im Sheet).
List<CalendarTimeRow> calendarEntryTimeRows(
  CalendarEntry entry, {
  DateTime? day,
}) {
  final hasClock = calendarEntryHasClockTime(entry);
  if (!calendarEntryHasTravelTimes(entry)) {
    if (!hasClock) return const [_allDayRow];
    return [
      _row(CalendarTimeRowKind.start, _hm(entry.startTime), ''),
      _row(CalendarTimeRowKind.end, _hm(entry.endTime), ''),
    ];
  }

  final span = calendarEntrySpan(entry);
  final target = day == null ? null : AppDateTime.localDay(day);
  final firstDay = span.days.first;
  final lastDay = span.days.last;
  if (target != null && !span.coversDay(target)) {
    return const [_allDayRow];
  }

  final concertStart = entry.startTime.toLocal();
  final concertEnd = entry.endTime.toLocal();
  final departure = span.departure;
  final arrival = span.arrival;
  final showDeparture =
      departure != null &&
      _minute(departure).isBefore(_minute(concertStart)) &&
      (target == null || target == firstDay);
  final showArrival =
      arrival != null &&
      _minute(arrival).isAfter(_minute(concertEnd)) &&
      (target == null || target == lastDay);
  final showConcert =
      hasClock &&
      (target == null || target == AppDateTime.localDay(concertStart));

  final rows = <CalendarTimeRow>[];
  if (showDeparture) {
    rows.add(
      _row(CalendarTimeRowKind.departure, _hm(span.departure!), 'Abfahrt'),
    );
  }
  if (showConcert) {
    rows.add(_row(CalendarTimeRowKind.start, _hm(concertStart), 'Konzert'));
  }
  if (showArrival) {
    final arrival = span.arrival!;
    final isMidnight =
        arrival == AppDateTime.localDay(arrival) && arrival.isAfter(span.start);
    rows.add(
      _row(
        CalendarTimeRowKind.arrival,
        isMidnight ? '24:00' : _hm(arrival),
        'Ankunft',
      ),
    );
  } else if (showConcert &&
      AppDateTime.localDay(entry.endTime.toLocal()) ==
          AppDateTime.localDay(concertStart) &&
      entry.endTime.isAfter(entry.startTime)) {
    // Ohne Ankunft geht das Ende der Terminzeile nicht verloren.
    rows.add(_row(CalendarTimeRowKind.end, _hm(entry.endTime), ''));
  }
  if (rows.isEmpty) return const [_allDayRow];
  return rows;
}

/// „09:00 – 10:30“ mit [separator] und [suffix] nach der Endzeit, bzw.
/// „ganztägig“, wenn [hasClockTime] `false` ist.
String calendarTimeRangeText({
  required DateTime start,
  required DateTime end,
  required bool hasClockTime,
  String separator = ' – ',
  String suffix = '',
}) {
  if (!hasClockTime) return kCalendarAllDayLabel;
  return '${_hm(start)}$separator${_hm(end)}$suffix';
}

/// Zeitbereich eines Eintrags für Karten und Sheets (B05).
String calendarEntryTimeRangeText(
  CalendarEntry entry, {
  String separator = ' – ',
  String suffix = '',
}) {
  return calendarTimeRangeText(
    start: entry.startTime,
    end: entry.endTime,
    hasClockTime: calendarEntryHasClockTime(entry),
    separator: separator,
    suffix: suffix,
  );
}
