import 'package:chronoapp/features/calendar/domain/calendar_entry_clock_time.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEntry _entry(DateTime start, {CalendarEntryType? type}) {
  return CalendarEntry(
    id: 'e',
    eventName: 'x',
    startTime: start.toUtc(),
    endTime: start.toUtc(),
    accentColor: Colors.blue,
    type: type ?? CalendarEntryType.event,
  );
}

void main() {
  test('Beginn um 00:00 lokal hat keine Uhrzeit', () {
    expect(calendarEntryHasClockTime(_entry(DateTime(2026, 7, 12))), isFalse);
  });

  test('Beginn mit Uhrzeit hat eine Uhrzeit, auch 00:01', () {
    expect(
      calendarEntryHasClockTime(_entry(DateTime(2026, 7, 12, 9, 30))),
      isTrue,
    );
    expect(
      calendarEntryHasClockTime(_entry(DateTime(2026, 7, 12, 0, 1))),
      isTrue,
    );
  });

  test('00:00 lokal zählt in UTC-Darstellung (Sommerzeit) richtig', () {
    // 22:00 UTC im Juli ist 00:00 lokal.
    expect(
      calendarEntryHasClockTime(_entry(DateTime.utc(2026, 7, 11, 22))),
      isFalse,
    );
    // 00:00 UTC im Juli ist 02:00 lokal.
    expect(
      calendarEntryHasClockTime(_entry(DateTime.utc(2026, 7, 12))),
      isTrue,
    );
  });

  test('Ferien bleiben unverändert (immer true)', () {
    expect(
      calendarEntryHasClockTime(
        _entry(DateTime(2026, 7, 12), type: CalendarEntryType.breakType),
      ),
      isTrue,
    );
  });
}
