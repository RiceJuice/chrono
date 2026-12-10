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

  test('Kaufungen Tag 1: Startzeit mit „Start“', () {
    final rows = calendarEntryTimeRows(kaufungen, day: DateTime(2026, 7, 11));
    expect(_texts(rows), ['09:15', 'Start']);
    expect(rows.last.kind, CalendarTimeRowKind.marker);
    expect(rows.first.semanticsLabel, 'Start 09:15');
  });

  test('Kaufungen Tag 2: nur Endzeit mit „Ende“, keine Konzertzeiten', () {
    final rows = calendarEntryTimeRows(kaufungen, day: DateTime(2026, 7, 12));
    expect(_texts(rows), ['24:00', 'Ende']);
    expect(rows.first.semanticsLabel, 'Ende 24:00');
  });

  test('ohne Tag: erste bis letzte Uhrzeit', () {
    expect(_texts(calendarEntryTimeRows(kaufungen)), ['09:15', '– 24:00']);
  });

  test('mehrtägig mit Uhrzeit: Start, ganztägig, Ende', () {
    final e = _entry(start: _l(6, 14), end: _l(8, 11));
    List<String> on(int d) =>
        _texts(calendarEntryTimeRows(e, day: DateTime(2026, 7, d)));
    expect(on(6), ['14:00', 'Start']);
    expect(on(7), ['ganztägig']);
    expect(on(8), ['11:00', 'Ende']);
  });

  test('mehrtägig ohne Uhrzeit: an allen Tagen ganztägig', () {
    final e = _entry(start: _l(6), end: _l(9));
    for (final d in [6, 7, 8]) {
      expect(_texts(calendarEntryTimeRows(e, day: DateTime(2026, 7, d))), [
        'ganztägig',
      ]);
    }
  });

  test('Mitteltag: ganztägig', () {
    final e = _entry(start: _l(6, 14), end: _l(8, 11));
    expect(_texts(calendarEntryTimeRows(e, day: DateTime(2026, 7, 7))), [
      'ganztägig',
    ]);
  });

  test('eintägiges Konzert: erste bis letzte Uhrzeit mit Strich', () {
    final e = _entry(
      start: _l(12, 16),
      end: _l(12, 18),
      first: _l(12, 13),
      last: _l(12, 21, 30),
    );
    final rows = calendarEntryTimeRows(e, day: DateTime(2026, 7, 12));
    expect(_texts(rows), ['13:00', '– 21:30']);
    expect(rows.map((r) => r.semanticsLabel), ['13:00', 'bis 21:30']);
  });

  test('nur frühere Abfahrt: Ende der Terminzeile ist das Ende', () {
    final e = _entry(
      start: _l(12, 16),
      end: _l(12, 18),
      first: _l(12, 13),
      last: _l(12, 17),
    );
    expect(_texts(calendarEntryTimeRows(e, day: DateTime(2026, 7, 12))), [
      '13:00',
      '– 18:00',
    ]);
  });

  test('eintägig ohne Ablaufplan: Beginn und Ende mit Strich', () {
    final e = _entry(start: _l(12, 16), end: _l(12, 18));
    expect(_texts(calendarEntryTimeRows(e, day: DateTime(2026, 7, 12))), [
      '16:00',
      '– 18:00',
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
      '– 18:00',
    ]);
  });

  test('Termin ohne Uhrzeit: ganztägig, nie 00:00', () {
    final e = _entry(start: _l(12), end: _l(12, 18));
    final rows = calendarEntryTimeRows(e);
    expect(_texts(rows), ['ganztägig']);
    expect(rows.single.kind, CalendarTimeRowKind.allDay);
  });

  test('ohne Endzeit: nur Beginn', () {
    final e = _entry(start: _l(12, 16));
    expect(_texts(calendarEntryTimeRows(e, day: DateTime(2026, 7, 12))), [
      '16:00',
    ]);
  });

  test('Ende genau Mitternacht am selben Tag: 24:00', () {
    final e = _entry(start: _l(12, 20), end: _l(13));
    expect(_texts(calendarEntryTimeRows(e, day: DateTime(2026, 7, 12))), [
      '20:00',
      '– 24:00',
    ]);
  });
}
