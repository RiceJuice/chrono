import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_display_filters.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEntry _entry(
  String id,
  CalendarEntryType type,
  DateTime start,
  DateTime end, {
  bool isTrip = false,
  bool isCancelled = false,
}) => CalendarEntry(
  id: id,
  eventName: id,
  startTime: start,
  endTime: end,
  accentColor: Colors.blue,
  type: type,
  isTrip: isTrip,
  isCancelled: isCancelled,
  choir: BackendChoir.unknown,
);

void main() {
  CalendarEntry lesson(int day) => _entry(
    'stunde$day',
    CalendarEntryType.lesson,
    DateTime(2026, 7, day, 10),
    DateTime(2026, 7, day, 11),
  );
  CalendarEntry event({bool isTrip = false, bool isCancelled = false}) =>
      _entry(
        'termin',
        CalendarEntryType.event,
        DateTime(2026, 7, 11, 9),
        DateTime(2026, 7, 13, 18),
        isTrip: isTrip,
        isCancelled: isCancelled,
      );
  List<String> visible(CalendarEntry event) => hideCalendarEntriesOnTripDays(
    suppressCalendarEntriesOverlappedByEvents([event, lesson(11), lesson(12)]),
  ).map((entry) => entry.id).toList();

  test('mehrtägiger Termin ohne Reise verdrängt nur am Starttag', () {
    expect(visible(event()), ['termin', 'stunde12']);
  });

  test('Reise blendet den Stundenplan an jedem Reisetag aus', () {
    expect(visible(event(isTrip: true)), ['termin']);
  });

  test('ausgefallene Termine und Reisen blenden nichts aus', () {
    expect(visible(event(isCancelled: true)), [
      'termin',
      'stunde11',
      'stunde12',
    ]);
    expect(visible(event(isTrip: true, isCancelled: true)), [
      'termin',
      'stunde11',
      'stunde12',
    ]);
  });
}
