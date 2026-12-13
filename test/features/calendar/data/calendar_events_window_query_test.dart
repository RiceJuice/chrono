import 'package:chronoapp/features/calendar/data/calendar_events_window_query.dart';
import 'package:chronoapp/features/calendar/data/calendar_entry_mapper.dart';
import 'package:chronoapp/features/calendar/domain/calendar_entry_span.dart';
import 'package:chronoapp/features/calendar/domain/calendar_series_merge.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

DateTime _l(int y, int m, int d, [int h = 0, int min = 0]) =>
    DateTime(y, m, d, h, min).toUtc();

void main() {
  late Database db;

  setUp(() {
    db = sqlite3.openInMemory();
    db.execute('''
      CREATE TABLE calendar_events (
        id TEXT, event_name TEXT, description TEXT, location TEXT, note TEXT,
        start_time TEXT, end_time TEXT, type TEXT, choir TEXT, voices TEXT,
        schooltrack TEXT, class TEXT, diet TEXT, image_paths TEXT,
        series_id TEXT, recurrence_id TEXT, is_trip INTEGER,
        is_cancelled INTEGER NOT NULL DEFAULT 0
      );
      CREATE TABLE event_schedules (
        id TEXT, event_id TEXT, start_time TEXT, end_time TEXT,
        choir TEXT, voices TEXT
      );
      CREATE TABLE calendar_series (
        id TEXT, event_name TEXT, location TEXT, start_time TEXT,
        end_time TEXT, type TEXT, choir TEXT, voices TEXT, schooltrack TEXT,
        class TEXT, rrule TEXT, series_start TEXT, series_end TEXT,
        subject_id TEXT
      );
      CREATE TABLE subjects (id TEXT, name TEXT, default_color TEXT);
    ''');
  });

  tearDown(() => db.close());

  void addEvent(
    String id,
    DateTime start,
    DateTime? end, {
    String type = 'event',
    int isTrip = 0,
    String? seriesId,
    DateTime? recurrenceId,
  }) {
    db.execute(
      'INSERT INTO calendar_events (id, event_name, start_time, end_time, type, '
      'is_trip, series_id, recurrence_id) VALUES (?,?,?,?,?,?,?,?)',
      [
        id,
        id,
        start.toIso8601String(),
        end?.toIso8601String(),
        type,
        isTrip,
        seriesId,
        recurrenceId?.toIso8601String(),
      ],
    );
  }

  void addSchedule(
    String eventId,
    DateTime start,
    DateTime? end, {
    String? voices,
  }) {
    db.execute(
      'INSERT INTO event_schedules (id, event_id, start_time, end_time, '
      'voices) VALUES (?,?,?,?,?)',
      [
        '$eventId-${start.toIso8601String()}',
        eventId,
        start.toIso8601String(),
        end?.toIso8601String(),
        voices,
      ],
    );
  }

  List<String> idsInDay(DateTime day) {
    final start = DateTime(day.year, day.month, day.day).toUtc();
    final end = DateTime(day.year, day.month, day.day + 1).toUtc();
    final rows = db.select(
      calendarEventsWindowSql(),
      calendarEventsWindowParameters(startUtc: start, endExclusiveUtc: end),
    );
    return rows
        .where((r) => r['source'] == 'event')
        .map((r) => r['id'] as String)
        .toList();
  }

  test('Kaufungen erscheint am 11. und 12.07., nicht am 10. und 13.07.', () {
    addEvent('kauf', _l(2026, 7, 12, 16), _l(2026, 7, 12, 18), isTrip: 1);
    addSchedule('kauf', _l(2026, 7, 11, 9, 15), _l(2026, 7, 11, 10));
    addSchedule('kauf', _l(2026, 7, 12, 8), null);
    addSchedule('kauf', _l(2026, 7, 12, 22), _l(2026, 7, 13));
    expect(idsInDay(DateTime(2026, 7, 10)), isEmpty);
    expect(idsInDay(DateTime(2026, 7, 11)), ['kauf']);
    expect(idsInDay(DateTime(2026, 7, 12)), ['kauf']);
    expect(idsInDay(DateTime(2026, 7, 13)), isEmpty);
  });

  test('Ablaufplan-Grenzen und is_trip werden gemappt', () {
    addEvent('kauf', _l(2026, 7, 12, 16), _l(2026, 7, 12, 18), isTrip: 1);
    addSchedule('kauf', _l(2026, 7, 11, 9, 15), _l(2026, 7, 11, 10));
    addSchedule('kauf', _l(2026, 7, 12, 22), _l(2026, 7, 13));
    final rows = db.select(
      calendarEventsWindowSql(),
      calendarEventsWindowParameters(
        startUtc: _l(2026, 7, 11),
        endExclusiveUtc: _l(2026, 7, 12),
      ),
    );
    final e = CalendarEntryMapper.fromEventRow(rows.first);
    expect(e.isTrip, isTrue);
    expect(e.firstScheduleStart, _l(2026, 7, 11, 9, 15));
    expect(e.lastScheduleEnd, _l(2026, 7, 13));
    final span = calendarEntrySpan(e);
    expect(span.days.length, 2);
  });

  test('Punkte nur für einzelne Stimmen verschieben die Grenzen nicht', () {
    // Christkindlmarkt: Probe Sopran/Alt 15:45, Treffpunkt für alle 17:10.
    addEvent('ckm', _l(2025, 11, 24, 18), _l(2025, 11, 24, 18, 30));
    addSchedule(
      'ckm',
      _l(2025, 11, 24, 15, 45),
      _l(2025, 11, 24, 17),
      voices: '{Sopran,Alt}',
    );
    addSchedule('ckm', _l(2025, 11, 24, 17, 10), null);
    addSchedule('ckm', _l(2025, 11, 24, 17, 30), null, voices: '{Tenor,Bass}');
    addSchedule('ckm', _l(2025, 11, 24, 18, 30), null, voices: '[]');
    final rows = db.select(
      calendarEventsWindowSql(),
      calendarEventsWindowParameters(
        startUtc: _l(2025, 11, 24),
        endExclusiveUtc: _l(2025, 11, 25),
      ),
    );
    final e = CalendarEntryMapper.fromEventRow(rows.first);
    expect(e.firstScheduleStart, _l(2025, 11, 24, 17, 10));
    expect(e.lastScheduleEnd, _l(2025, 11, 24, 18, 30));
  });

  test('nur Punkte für einzelne Stimmen: alle zählen', () {
    addEvent('p', _l(2026, 7, 12, 16), _l(2026, 7, 12, 18));
    addSchedule('p', _l(2026, 7, 12, 14), null, voices: '{Sopran}');
    final rows = db.select(
      calendarEventsWindowSql(),
      calendarEventsWindowParameters(
        startUtc: _l(2026, 7, 12),
        endExclusiveUtc: _l(2026, 7, 13),
      ),
    );
    final e = CalendarEntryMapper.fromEventRow(rows.first);
    expect(e.firstScheduleStart, _l(2026, 7, 12, 14));
  });

  test('Eintrag ohne Ablaufplan hat keine Grenzen', () {
    addEvent('a', _l(2026, 7, 12, 16), _l(2026, 7, 12, 18));
    final rows = db.select(
      calendarEventsWindowSql(),
      calendarEventsWindowParameters(
        startUtc: _l(2026, 7, 12),
        endExclusiveUtc: _l(2026, 7, 13),
      ),
    );
    final e = CalendarEntryMapper.fromEventRow(rows.first);
    expect(e.firstScheduleStart, isNull);
    expect(e.lastScheduleEnd, isNull);
    expect(e.isTrip, isFalse);
  });

  test(
    'Fenstergrenzen: ohne Ende am Fensterbeginn drin, Ende am Fensterbeginn raus',
    () {
      addEvent('startsAtLo', _l(2026, 7, 12), null);
      addEvent('endsAtLo', _l(2026, 7, 11, 20), _l(2026, 7, 12));
      addEvent('startsAtHi', _l(2026, 7, 13), null);
      addEvent('overnight', _l(2026, 7, 11, 22), _l(2026, 7, 12, 2));
      expect(idsInDay(DateTime(2026, 7, 12)), ['startsAtLo', 'overnight']);
    },
  );

  test('Termin ohne Ende vor dem Fenster ist nicht dabei', () {
    addEvent('early', _l(2026, 7, 11, 23), null);
    expect(idsInDay(DateTime(2026, 7, 12)), isEmpty);
  });

  test('Serien-Override über recurrence_id bleibt erhalten', () {
    addEvent(
      'moved',
      _l(2026, 7, 20, 10),
      _l(2026, 7, 20, 11),
      seriesId: 's1',
      recurrenceId: _l(2026, 7, 12, 10),
    );
    expect(idsInDay(DateTime(2026, 7, 12)), ['moved']);
  });

  test('Ferien (break) behalten ihre bisherige Auswahl', () {
    addEvent('ferien', _l(2026, 7, 1), _l(2026, 7, 12), type: 'break');
    expect(idsInDay(DateTime(2026, 7, 12)), ['ferien']);
  });

  group('calendarEntryOverlapsUtcWindow', () {
    CalendarEntry entry(DateTime s, DateTime? e, {DateTime? f, DateTime? l}) {
      return CalendarEntry(
        id: 'x',
        eventName: 'x',
        startTime: s,
        endTime: e ?? s,
        accentColor: Colors.blue,
        type: CalendarEntryType.event,
        firstScheduleStart: f,
        lastScheduleEnd: l,
      );
    }

    bool overlaps(CalendarEntry e, int day) =>
        isCalendarEventVisibleInUtcWindow(
          e,
          startUtc: _l(2026, 7, day),
          endExclusiveUtc: _l(2026, 7, day + 1),
        );

    test('Mehrtägig über Ablaufplan', () {
      final e = entry(
        _l(2026, 7, 12, 16),
        _l(2026, 7, 12, 18),
        f: _l(2026, 7, 11, 9),
        l: _l(2026, 7, 13),
      );
      expect(
        [overlaps(e, 10), overlaps(e, 11), overlaps(e, 12), overlaps(e, 13)],
        [false, true, true, false],
      );
    });

    test('Grenzfälle', () {
      expect(overlaps(entry(_l(2026, 7, 12), null), 12), isTrue);
      expect(
        overlaps(entry(_l(2026, 7, 11, 20), _l(2026, 7, 12)), 12),
        isFalse,
      );
      expect(overlaps(entry(_l(2026, 7, 13), null), 12), isFalse);
    });
  });
}
