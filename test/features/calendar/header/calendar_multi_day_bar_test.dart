import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_day_marker_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _l(int y, int m, int d, [int h = 0, int min = 0]) =>
    DateTime(y, m, d, h, min).toUtc();

CalendarEntry _trip({
  required String id,
  required DateTime start,
  required DateTime end,
}) => CalendarEntry(
  id: id,
  eventName: 'Reise',
  startTime: start,
  endTime: end,
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
  isTrip: true,
);

CalendarEntry _event(String id, DateTime start, DateTime end) => CalendarEntry(
  id: id,
  eventName: 'Termin',
  startTime: start,
  endTime: end,
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
);

void main() {
  test('Reise 11.12. 08:00 bis 13.12. 17:00: Teilstücke je Tag', () {
    final markers = buildCalendarDayMarkers([
      _trip(id: 't', start: _l(2026, 12, 11, 8), end: _l(2026, 12, 13, 17)),
    ]);
    expect(markers.keys.toSet(), {
      DateTime(2026, 12, 11),
      DateTime(2026, 12, 12),
      DateTime(2026, 12, 13),
    });
    final d1 = markers[DateTime(2026, 12, 11)]!;
    final d2 = markers[DateTime(2026, 12, 12)]!;
    final d3 = markers[DateTime(2026, 12, 13)]!;
    for (final m in [d1, d2, d3]) {
      expect(m.timelineDurationMinutes, 1440);
      expect(m.segments, hasLength(1));
    }
    expect(
      (d1.segments.single.startMinute, d1.segments.single.endMinute),
      (480, 1440),
    );
    expect(
      (d2.segments.single.startMinute, d2.segments.single.endMinute),
      (0, 1440),
    );
    expect(
      (d3.segments.single.startMinute, d3.segments.single.endMinute),
      (0, 1020),
    );
    expect(d1.segments.single.type, CalendarEntryType.event);
  });

  test('Ende exakt 00:00 erzeugt kein Teilstück am Folgetag', () {
    final markers = buildCalendarDayMarkers([
      _trip(id: 't', start: _l(2026, 12, 11, 8), end: _l(2026, 12, 13)),
    ]);
    expect(markers.keys.toSet(), {
      DateTime(2026, 12, 11),
      DateTime(2026, 12, 12),
    });
    final last = markers[DateTime(2026, 12, 12)]!.segments.single;
    expect((last.startMinute, last.endMinute), (0, 1440));
  });

  test('Ablaufplan erweitert Abfahrt und Ankunft', () {
    final entry = CalendarEntry(
      id: 'k',
      eventName: 'Kaufungen',
      startTime: _l(2026, 7, 12, 16),
      endTime: _l(2026, 7, 12, 18),
      accentColor: Colors.blue,
      type: CalendarEntryType.event,
      isTrip: true,
      firstScheduleStart: _l(2026, 7, 11, 9, 15),
      lastScheduleEnd: _l(2026, 7, 13),
    );
    final markers = buildCalendarDayMarkers([entry]);
    expect(markers.keys.toSet(), {
      DateTime(2026, 7, 11),
      DateTime(2026, 7, 12),
    });
    final first = markers[DateTime(2026, 7, 11)]!.segments.single;
    expect((first.startMinute, first.endMinute), (555, 1440));
  });

  test('Tag ohne Reise bleibt unverändert (10-20 Uhr Standard)', () {
    final markers = buildCalendarDayMarkers([
      _trip(id: 't', start: _l(2026, 12, 11, 8), end: _l(2026, 12, 13, 17)),
      _event('e', _l(2026, 12, 15, 12), _l(2026, 12, 15, 14)),
    ]);
    final m = markers[DateTime(2026, 12, 15)]!;
    expect(m.timelineDurationMinutes, 600);
    final s = m.segments.single;
    expect((s.startMinute, s.endMinute), (120, 240));
  });

  test('normaler Termin an einem Reisetag liegt auf der 0-24-Skala', () {
    final markers = buildCalendarDayMarkers([
      _trip(id: 't', start: _l(2026, 12, 11, 8), end: _l(2026, 12, 13, 17)),
      _event('e', _l(2026, 12, 12, 12), _l(2026, 12, 12, 14)),
    ]);
    final m = markers[DateTime(2026, 12, 12)]!;
    expect(m.timelineDurationMinutes, 1440);
    expect(m.eventCount, 2);
    // Gleicher Typ und Chor: Teilstücke werden verschmolzen, der volle Tag
    // deckt den Termin ab.
    expect(m.segments.single.startMinute, 0);
    expect(m.segments.single.endMinute, 1440);
  });

  test('Termin und Reisestück verschiedener Typen auf 0-24', () {
    final markers = buildCalendarDayMarkers([
      _trip(id: 't', start: _l(2026, 12, 11, 8), end: _l(2026, 12, 13, 17)),
      CalendarEntry(
        id: 'c',
        eventName: 'Probe',
        startTime: _l(2026, 12, 11, 18),
        endTime: _l(2026, 12, 11, 20),
        accentColor: Colors.blue,
        type: CalendarEntryType.choir,
      ),
    ]);
    final m = markers[DateTime(2026, 12, 11)]!;
    expect(m.timelineDurationMinutes, 1440);
    final choir = m.segments.firstWhere(
      (s) => s.type == CalendarEntryType.choir,
    );
    expect((choir.startMinute, choir.endMinute), (1080, 1200));
  });

  test('eintägige Termine zählen nicht als mehrtägig', () {
    expect(
      isCalendarMultiDayBarEntry(
        _event('e', _l(2026, 12, 12, 12), _l(2026, 12, 12, 14)),
      ),
      isFalse,
    );
    expect(
      isCalendarMultiDayBarEntry(
        _trip(id: 't', start: _l(2026, 12, 11, 8), end: _l(2026, 12, 13, 17)),
      ),
      isTrue,
    );
  });
}
