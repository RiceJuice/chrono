import 'package:chronoapp/features/calendar/domain/calendar_entry_span.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEntry _entry({
  required DateTime start,
  DateTime? end,
  DateTime? first,
  DateTime? last,
  CalendarEntryType type = CalendarEntryType.event,
}) {
  return CalendarEntry(
    id: 'e',
    eventName: 'x',
    startTime: start,
    endTime: end ?? start,
    accentColor: Colors.blue,
    type: type,
    firstScheduleStart: first,
    lastScheduleEnd: last,
  );
}

// Lokale Berliner Zeit (TZ=Europe/Berlin) als Instant.
DateTime _l(int y, int m, int d, [int h = 0, int min = 0]) =>
    DateTime(y, m, d, h, min).toUtc();

DateTime _day(int y, int m, int d) => DateTime(y, m, d);

void main() {
  test(
    'Kaufungen: Ablaufplan 11.07. 09:15 bis 13.07. 00:00, Konzert 12.07.',
    () {
      final e = _entry(
        start: _l(2026, 7, 12, 16),
        end: _l(2026, 7, 12, 18),
        first: _l(2026, 7, 11, 9, 15),
        last: _l(2026, 7, 13),
      );
      final span = calendarEntrySpan(e);
      expect(span.isMultiDay, isTrue);
      expect(span.days, [_day(2026, 7, 11), _day(2026, 7, 12)]);
      expect(span.start, DateTime(2026, 7, 11, 9, 15));
      expect(span.end, DateTime(2026, 7, 13));
      expect(span.departure, DateTime(2026, 7, 11, 9, 15));
      expect(span.arrival, DateTime(2026, 7, 13));

      final d1 = calendarEntryDayInfo(e, _day(2026, 7, 11))!;
      expect(d1.segment, CalendarDaySegment.first);
      expect(d1.visibleStart, DateTime(2026, 7, 11, 9, 15));
      expect(d1.visibleEnd, DateTime(2026, 7, 12));
      final d2 = calendarEntryDayInfo(e, _day(2026, 7, 12))!;
      expect(d2.segment, CalendarDaySegment.last);
      expect(d2.visibleStart, DateTime(2026, 7, 12));
      expect(d2.visibleEnd, DateTime(2026, 7, 13));
      expect(calendarEntryDayInfo(e, _day(2026, 7, 13)), isNull);
      expect(calendarEntryDayInfo(e, _day(2026, 7, 10)), isNull);
    },
  );

  test('eintägiger Termin', () {
    final e = _entry(start: _l(2026, 7, 12, 16), end: _l(2026, 7, 12, 18));
    final span = calendarEntrySpan(e);
    expect(span.isMultiDay, isFalse);
    expect(span.days, [_day(2026, 7, 12)]);
    final d = calendarEntryDayInfo(e, _day(2026, 7, 12))!;
    expect(d.segment, CalendarDaySegment.single);
    expect(d.visibleStart, DateTime(2026, 7, 12, 16));
    expect(d.visibleEnd, DateTime(2026, 7, 12, 18));
    expect(d.departure, isNull);
    expect(d.arrival, isNull);
  });

  test('Termin ohne Ende (Ende gleich Beginn)', () {
    final e = _entry(start: _l(2026, 7, 12, 16));
    expect(calendarEntrySpan(e).days, [_day(2026, 7, 12)]);
    expect(calendarEntrySpan(e).isMultiDay, isFalse);
  });

  test('Ende genau Mitternacht zählt zum Vortag', () {
    final e = _entry(start: _l(2026, 7, 12, 20), end: _l(2026, 7, 13));
    expect(calendarEntrySpan(e).days, [_day(2026, 7, 12)]);
    expect(calendarEntrySpan(e).isMultiDay, isFalse);
  });

  test('Beginn um Mitternacht ohne Ende bleibt ein Tag', () {
    final e = _entry(start: _l(2026, 7, 12));
    expect(calendarEntrySpan(e).days, [_day(2026, 7, 12)]);
  });

  test('mehrtägig mit mittlerem Tag', () {
    final e = _entry(start: _l(2026, 7, 10, 18), end: _l(2026, 7, 12, 10));
    expect(calendarEntrySpan(e).days.length, 3);
    final mid = calendarEntryDayInfo(e, _day(2026, 7, 11))!;
    expect(mid.segment, CalendarDaySegment.middle);
    expect(mid.visibleStart, DateTime(2026, 7, 11));
    expect(mid.visibleEnd, DateTime(2026, 7, 12));
    final last = calendarEntryDayInfo(e, _day(2026, 7, 12))!;
    expect(last.segment, CalendarDaySegment.last);
    expect(last.visibleEnd, DateTime(2026, 7, 12, 10));
  });

  test('Ablaufplan davor erweitert den Zeitraum, danach ebenso', () {
    final e = _entry(
      start: _l(2026, 7, 12, 16),
      end: _l(2026, 7, 12, 18),
      first: _l(2026, 7, 12, 8),
      last: _l(2026, 7, 12, 22),
    );
    final span = calendarEntrySpan(e);
    expect(span.start, DateTime(2026, 7, 12, 8));
    expect(span.end, DateTime(2026, 7, 12, 22));
    expect(span.isMultiDay, isFalse);
  });

  test('Sommerzeit-Umstellung 28.-30.03.2026', () {
    final e = _entry(start: _l(2026, 3, 28, 10), end: _l(2026, 3, 30, 9));
    final span = calendarEntrySpan(e);
    expect(span.days, [
      _day(2026, 3, 28),
      _day(2026, 3, 29),
      _day(2026, 3, 30),
    ]);
    final mid = calendarEntryDayInfo(e, _day(2026, 3, 29))!;
    expect(mid.segment, CalendarDaySegment.middle);
    expect(mid.visibleEnd, DateTime(2026, 3, 30));
  });

  test('Winterzeit-Umstellung 24.-26.10.2026, Ende um Mitternacht', () {
    final e = _entry(start: _l(2026, 10, 24, 10), end: _l(2026, 10, 27));
    expect(calendarEntrySpan(e).days, [
      _day(2026, 10, 24),
      _day(2026, 10, 25),
      _day(2026, 10, 26),
    ]);
  });

  test('Jahreswechsel', () {
    final e = _entry(start: _l(2026, 12, 30, 12), end: _l(2027, 1, 2, 12));
    expect(calendarEntrySpan(e).days, [
      _day(2026, 12, 30),
      _day(2026, 12, 31),
      _day(2027, 1, 1),
      _day(2027, 1, 2),
    ]);
  });

  test('coversDay und Zeitraum-Überlappung mit Fenster', () {
    final e = _entry(start: _l(2026, 7, 11, 9), end: _l(2026, 7, 12, 18));
    final span = calendarEntrySpan(e);
    expect(span.coversDay(DateTime(2026, 7, 12, 15)), isTrue);
    expect(span.coversDay(_day(2026, 7, 13)), isFalse);
  });
}
