import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/day_schedule_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _l(int d, [int h = 0, int m = 0]) =>
    DateTime(2026, 7, d, h, m).toUtc();

CalendarEntry _e(
  String id,
  DateTime s,
  DateTime e, {
  DateTime? first,
  DateTime? last,
}) => CalendarEntry(
  id: id,
  eventName: id,
  startTime: s,
  endTime: e,
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
  firstScheduleStart: first,
  lastScheduleEnd: last,
);

void main() {
  final trip = _e(
    'trip',
    _l(12, 16),
    _l(12, 18),
    first: _l(11, 9, 15),
    last: _l(13),
  );
  final morning = _e('morning', _l(11, 8), _l(11, 9));
  final noon = _e('noon', _l(12, 12), _l(12, 13));

  List<String> ids(DateTime day, List<CalendarEntry> entries) =>
      buildDayScheduleListItems(
        entries: entries,
        ownSchoolTracks: const [],
        day: day,
      ).map((i) => (i as DayScheduleSingleItem).entry.id).toList();

  test('Reisetag 1: nach Abfahrt sortiert', () {
    expect(ids(DateTime(2026, 7, 11), [trip, morning]), ['morning', 'trip']);
  });

  test('Reisetag 2: Tagesbeginn, vor dem Mittagstermin', () {
    expect(ids(DateTime(2026, 7, 12), [noon, trip]), ['trip', 'noon']);
  });

  test('eintägiges Konzert steht an seinem Beginn, nicht an der Abfahrt', () {
    // Konzert 18:30, Ablaufplan ab 12:05 (Mittagessen, Abfahrt 13:00).
    final concert = _e(
      'konzert',
      _l(10, 18, 30),
      _l(10, 20, 30),
      first: _l(10, 12, 5),
      last: _l(10, 22, 45),
    );
    final dinner = _e('abend', _l(10, 17), _l(10, 17, 45));
    final lesson = _e('vormittag', _l(10, 11, 20), _l(10, 12, 5));
    expect(ids(DateTime(2026, 7, 10), [dinner, concert, lesson]), [
      'vormittag',
      'abend',
      'konzert',
    ]);
  });
}
