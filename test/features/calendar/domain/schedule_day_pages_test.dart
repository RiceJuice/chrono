import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/domain/models/event_schedule.dart';
import 'package:chronoapp/features/calendar/domain/schedule_day_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _l(int y, int m, int d, [int h = 0, int min = 0]) =>
    DateTime(y, m, d, h, min).toUtc();

EventSchedule _s(String id, DateTime start, [DateTime? end]) => EventSchedule(
  id: id,
  eventId: 'e',
  title: id,
  startTime: start,
  endTime: end,
);

CalendarEntry _trip() => CalendarEntry(
  id: 'e',
  eventName: 'Kaufungen',
  startTime: _l(2026, 7, 12, 16),
  endTime: _l(2026, 7, 12, 18),
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
  firstScheduleStart: _l(2026, 7, 11, 9, 15),
  lastScheduleEnd: _l(2026, 7, 13),
);

void main() {
  test('Punkte werden ihrem Starttag zugeordnet, auch ueber Mitternacht', () {
    final pages = scheduleDayPages(_trip(), [
      _s('a', _l(2026, 7, 11, 9, 15)),
      _s('b', _l(2026, 7, 11, 23), _l(2026, 7, 12, 1)),
      _s('c', _l(2026, 7, 12, 16), _l(2026, 7, 13)),
    ]);
    expect(pages.map((p) => p.day), [
      DateTime(2026, 7, 11),
      DateTime(2026, 7, 12),
    ]);
    expect(pages[0].schedules.map((s) => s.id), ['a', 'b']);
    expect(pages[1].schedules.map((s) => s.id), ['c']);
  });

  test('Startseite: angetippter Tag, sonst heute, sonst erster Tag', () {
    final days = [DateTime(2026, 7, 11), DateTime(2026, 7, 12)];
    final today = DateTime(2026, 7, 12);
    expect(
      scheduleInitialDayIndex(
        days,
        tappedDay: _l(2026, 7, 12, 10),
        today: DateTime(2026, 1, 1),
      ),
      1,
    );
    expect(scheduleInitialDayIndex(days, today: today), 1);
    expect(
      scheduleInitialDayIndex(
        days,
        tappedDay: DateTime(2026, 8, 1),
        today: DateTime(2026, 1, 1),
      ),
      0,
    );
  });

  test('Zeitbereich ohne Ende endet nicht ueber die Tagesgrenze', () {
    final a = _s('a', _l(2026, 7, 11, 22));
    final sameDay = _s('b', _l(2026, 7, 11, 23));
    final nextDay = _s('c', _l(2026, 7, 12, 9));
    expect(scheduleTimeRangeLabel(a, sameDay), '22:00 – 23:00');
    expect(scheduleTimeRangeLabel(a, nextDay), '22:00');
    expect(scheduleTimeRangeLabel(a, null), '22:00');
    expect(
      scheduleTimeRangeLabel(
        _s('d', _l(2026, 7, 11, 22), _l(2026, 7, 12, 1)),
        nextDay,
      ),
      '22:00 – 01:00',
    );
  });

  test('Beginn 00:00 ohne Ende ist ganztaegig', () {
    expect(scheduleTimeRangeLabel(_s('a', _l(2026, 7, 11)), null), 'ganztägig');
  });
}
