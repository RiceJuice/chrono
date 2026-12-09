import 'package:chronoapp/features/calendar/domain/calendar_entry_time_rows.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _l(int d, [int h = 0, int m = 0]) =>
    DateTime(2026, 7, d, h, m).toUtc();

CalendarEntry _entry({
  required DateTime start,
  DateTime? end,
  DateTime? first,
  DateTime? last,
  CalendarEntryType type = CalendarEntryType.event,
}) => CalendarEntry(
  id: 'e',
  eventName: 'x',
  startTime: start,
  endTime: end ?? start,
  accentColor: Colors.blue,
  type: type,
  firstScheduleStart: first,
  lastScheduleEnd: last,
);

List<String> _texts(List<CalendarTimeRow> rows) =>
    rows.map((r) => r.text).toList();

void main() {
  final kaufungen = _entry(
    start: _l(12, 16),
    end: _l(12, 18),
    first: _l(11, 9, 15),
    last: _l(13),
  );

  test('Kaufungen Tag 1: nur Abfahrt, fett', () {
    final rows = calendarEntryTimeRows(kaufungen, day: DateTime(2026, 7, 11));
    expect(_texts(rows), ['09:15']);
    expect(rows.single.bold, isTrue);
    expect(rows.single.semanticsLabel, 'Abfahrt 09:15');
  });

  test('Kaufungen Tag 2: Konzert, Konzertende und Ankunft 24:00', () {
    final rows = calendarEntryTimeRows(kaufungen, day: DateTime(2026, 7, 12));
    expect(_texts(rows), ['16:00', '18:00', '24:00']);
    expect(rows.map((r) => r.bold), [false, false, true]);
    expect(rows.map((r) => r.semanticsLabel), [
      'Konzert 16:00',
      'Konzertende 18:00',
      'Ankunft 24:00',
    ]);
  });

  test('ohne Tag: Abfahrt, Konzert, Ankunft chronologisch', () {
    final rows = calendarEntryTimeRows(kaufungen);
    expect(_texts(rows), ['09:15', '16:00', '18:00', '24:00']);
    expect(rows.map((r) => r.bold), [true, false, false, true]);
  });

  test('Mitteltag: ganztägig', () {
    final e = _entry(start: _l(6, 14), end: _l(8, 11));
    expect(_texts(calendarEntryTimeRows(e, day: DateTime(2026, 7, 7))), [
      'ganztägig',
    ]);
  });

  test('eintägiges Konzert mit früherer Abfahrt', () {
    final e = _entry(
      start: _l(12, 16),
      end: _l(12, 18),
      first: _l(12, 13),
      last: _l(12, 21, 30),
    );
    final rows = calendarEntryTimeRows(e, day: DateTime(2026, 7, 12));
    expect(_texts(rows), ['13:00', '16:00', '18:00', '21:30']);
    expect(rows.map((r) => r.bold), [true, false, false, true]);
  });

  test('nur frühere Abfahrt: Ende der Terminzeile bleibt sichtbar', () {
    final e = _entry(
      start: _l(12, 16),
      end: _l(12, 18),
      first: _l(12, 13),
      last: _l(12, 17),
    );
    expect(_texts(calendarEntryTimeRows(e, day: DateTime(2026, 7, 12))), [
      '13:00',
      '16:00',
      '18:00',
    ]);
  });

  test('eintägig ohne Ablaufplan: wie bisher Beginn und Ende', () {
    final e = _entry(start: _l(12, 16), end: _l(12, 18));
    expect(_texts(calendarEntryTimeRows(e, day: DateTime(2026, 7, 12))), [
      '16:00',
      '18:00',
    ]);
    expect(calendarEntryHasTravelTimes(e), isFalse);
  });

  test('Ablaufplan innerhalb der Konzertzeit: unverändert', () {
    final e = _entry(
      start: _l(12, 16),
      end: _l(12, 18),
      first: _l(12, 16),
      last: _l(12, 18),
    );
    expect(_texts(calendarEntryTimeRows(e, day: DateTime(2026, 7, 12))), [
      '16:00',
      '18:00',
    ]);
  });

  test('Termin ohne Uhrzeit: ganztägig, nie 00:00', () {
    final e = _entry(start: _l(12), end: _l(12, 18));
    final rows = calendarEntryTimeRows(e);
    expect(_texts(rows), ['ganztägig']);
    expect(rows.single.kind, CalendarTimeRowKind.allDay);
  });
}
