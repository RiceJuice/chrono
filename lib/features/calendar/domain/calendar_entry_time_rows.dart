import '../../../core/time/app_date_time.dart';
import 'calendar_entry_clock_time.dart';
import 'calendar_entry_span.dart';
import 'models/calendar_entry.dart';

/// Art einer Zeile der Zeitspalte.
///
/// [marker] ist die Beschriftung „Start“ bzw. „Ende“ unter der Uhrzeit eines
/// mehrtägigen Termins.
enum CalendarTimeRowKind { start, end, marker, allDay }

/// Eine Zeile der Zeitspalte links am Termin.
class CalendarTimeRow {
  const CalendarTimeRow({
    required this.kind,
    required this.text,
    required this.semanticsLabel,
  });

  final CalendarTimeRowKind kind;

  /// Angezeigter Text, z. B. „09:15“, „– 18:00“, „Start“ oder „ganztägig“.
  final String text;

  /// Text für VoiceOver; leer, wenn die Zeile nichts Eigenes beiträgt.
  final String semanticsLabel;

  @override
  bool operator ==(Object other) =>
      other is CalendarTimeRow && other.kind == kind && other.text == text;

  @override
  int get hashCode => Object.hash(kind, text);

  @override
  String toString() => 'CalendarTimeRow($kind, $text)';
}

const String kCalendarAllDayLabel = 'ganztägig';
const String kCalendarMultiDayStartLabel = 'Start';
const String kCalendarMultiDayEndLabel = 'Ende';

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

/// Uhrzeit des Endes; genau 00:00 nach dem Beginn erscheint als „24:00“.
String _endHm(DateTime end, DateTime start) {
  final local = end.toLocal();
  final isMidnight = local == AppDateTime.localDay(local);
  return isMidnight && local.isAfter(start.toLocal()) ? '24:00' : _hm(local);
}

const CalendarTimeRow _allDayRow = CalendarTimeRow(
  kind: CalendarTimeRowKind.allDay,
  text: kCalendarAllDayLabel,
  semanticsLabel: kCalendarAllDayLabel,
);

/// Zeilen „09:00“ und „– 10:30“ eines Zeitraums an einem Tag.
List<CalendarTimeRow> _rangeRows(DateTime start, DateTime end) {
  final from = _hm(start);
  final to = _endHm(end, start);
  if (!end.isAfter(start) || from == to) {
    return [
      CalendarTimeRow(
        kind: CalendarTimeRowKind.start,
        text: from,
        semanticsLabel: from,
      ),
    ];
  }
  return [
    CalendarTimeRow(
      kind: CalendarTimeRowKind.start,
      text: from,
      semanticsLabel: from,
    ),
    CalendarTimeRow(
      kind: CalendarTimeRowKind.end,
      text: '– $to',
      semanticsLabel: 'bis $to',
    ),
  ];
}

/// Zeilen der Zeitspalte eines Termins.
///
/// Maßgeblich ist der ganze Zeitraum: früheste Zeit aus Beginn und erstem
/// Ablaufplan-Punkt (Abfahrt) bis späteste aus Ende und letztem
/// Ablaufplan-Punkt (Ankunft). Konzertbeginn und -ende erscheinen nicht
/// zusätzlich.
///
/// * Ohne Uhrzeit (Beginn 00:00): „ganztägig“.
/// * An einem Tag: „09:00“ und darunter „– 10:30“.
/// * Mehrtägig wie in anderen Kalendern: am ersten Tag die Startzeit mit
///   „Start“, am letzten Tag die Endzeit mit „Ende“ (genau 00:00 des
///   Folgetags als „24:00“), dazwischen „ganztägig“.
/// * [day] `null` (z. B. Vorschau im Sheet): der ganze Zeitraum wie an
///   einem Tag.
List<CalendarTimeRow> calendarEntryTimeRows(
  CalendarEntry entry, {
  DateTime? day,
}) {
  if (entry.type == CalendarEntryType.breakType) {
    return _rangeRows(entry.startTime.toLocal(), entry.endTime.toLocal());
  }

  final span = calendarEntrySpan(entry);
  final hasClock = calendarStartHasClockTime(span.start);
  if (!span.isMultiDay || day == null) {
    if (!hasClock) return const [_allDayRow];
    return _rangeRows(span.start, span.end);
  }

  final target = AppDateTime.localDay(day);
  if (!span.coversDay(target)) return const [_allDayRow];

  if (target == span.days.first) {
    if (!hasClock) return const [_allDayRow];
    final text = _hm(span.start);
    return [
      CalendarTimeRow(
        kind: CalendarTimeRowKind.start,
        text: text,
        semanticsLabel: 'Start $text',
      ),
      const CalendarTimeRow(
        kind: CalendarTimeRowKind.marker,
        text: kCalendarMultiDayStartLabel,
        semanticsLabel: '',
      ),
    ];
  }

  if (target == span.days.last) {
    // Ein Ende genau um 00:00 ist bei Terminen ohne Uhrzeit das Tagesende.
    final endsAtMidnight = span.end == AppDateTime.localDay(span.end);
    if (!hasClock && endsAtMidnight) return const [_allDayRow];
    final text = _endHm(span.end, span.start);
    return [
      CalendarTimeRow(
        kind: CalendarTimeRowKind.end,
        text: text,
        semanticsLabel: 'Ende $text',
      ),
      const CalendarTimeRow(
        kind: CalendarTimeRowKind.marker,
        text: kCalendarMultiDayEndLabel,
        semanticsLabel: '',
      ),
    ];
  }

  return const [_allDayRow];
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
