import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/domain/repositories/calendar_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_sqlite_connection.dart';

const _columns = [
  'source',
  'id',
  'event_name',
  'description',
  'location',
  'note',
  'start_time',
  'end_time',
  'type',
  'choir',
  'voices',
  'schooltrack',
  'class',
  'diet',
  'image_paths',
  'series_id',
  'recurrence_id',
  'rrule',
  'series_start',
  'series_end',
  'subject_id',
  'subject_name',
  'subject_default_color',
];

Map<String, Object?> _row(Map<String, Object?> values) => {
  for (final column in _columns) column: values[column],
};

Map<String, Object?> _event(
  String id, {
  required String start,
  String? end,
  String name = 'Termin',
  String type = 'event',
  String? location,
  String? seriesId,
  String? recurrenceId,
}) => _row({
  'source': 'event',
  'id': id,
  'event_name': name,
  'start_time': start,
  'end_time': end,
  'type': type,
  'location': location,
  'series_id': seriesId,
  'recurrence_id': recurrenceId,
});

Map<String, Object?> _series(
  String id, {
  required String start,
  required String end,
  required String seriesStart,
  String? seriesEnd,
  String? rrule,
  String name = 'Mathe',
  String type = 'lesson',
}) => _row({
  'source': 'series',
  'id': id,
  'event_name': name,
  'start_time': start,
  'end_time': end,
  'type': type,
  'rrule': rrule,
  'series_start': seriesStart,
  'series_end': seriesEnd,
});

CalendarRepository _repo(List<Map<String, Object?>> rows) {
  final db = FakeSqliteConnection(
    onQuery: (_) => resultSetFromMaps(rows.isEmpty ? [] : rows),
  );
  return CalendarRepository(db);
}

Future<List<CalendarEntry>> _range(
  List<Map<String, Object?>> rows,
  DateTime from,
  DateTime to,
) => _repo(
  rows,
).watchEntriesInLocalRange(startInclusive: from, endExclusive: to).first;

void main() {
  // Berlin-Zeit (TZ=Europe/Berlin): 10. Maerz 2026 ist Winterzeit (UTC+1).
  final weekStart = DateTime(2026, 3, 2);
  final weekEnd = DateTime(2026, 3, 16);

  group('Zeilen auf Eintraege abbilden', () {
    test('Einzeltermin wird gemappt, unbekannter Typ wird zu event', () async {
      final entries = await _range(
        [
          _event(
            'e1',
            start: '2026-03-10T09:00:00Z',
            end: '2026-03-10T10:00:00Z',
            name: 'Probe',
            type: 'chor',
            location: 'Aula',
          ),
          _event('e2', start: '2026-03-10 11:00:00', type: 'unbekannt'),
        ],
        weekStart,
        weekEnd,
      );

      expect(entries.map((e) => e.id), ['e1', 'e2']);
      expect(entries[0].eventName, 'Probe');
      expect(entries[0].type, CalendarEntryType.choir);
      expect(entries[0].location, 'Aula');
      expect(entries[0].startTime.toUtc(), DateTime.utc(2026, 3, 10, 9));
      // Ohne Zeitzone gilt UTC, ohne end_time ist das Ende der Start.
      expect(entries[1].type, CalendarEntryType.event);
      expect(entries[1].startTime.toUtc(), DateTime.utc(2026, 3, 10, 11));
      expect(entries[1].endTime, entries[1].startTime);
    });

    test('defekte Zeile wird uebersprungen, der Rest bleibt', () async {
      final entries = await _range(
        [
          _event('kaputt', start: ''),
          _event('ok', start: '2026-03-10T09:00:00Z'),
        ],
        weekStart,
        weekEnd,
      );

      expect(entries.map((e) => e.id), ['ok']);
    });

    test('Ergebnis ist nach Startzeit sortiert', () async {
      final entries = await _range(
        [
          _event('spaet', start: '2026-03-12T09:00:00Z'),
          _event('frueh', start: '2026-03-03T09:00:00Z'),
        ],
        weekStart,
        weekEnd,
      );

      expect(entries.map((e) => e.id), ['frueh', 'spaet']);
    });

    test('Tagesabfrage uebergibt die UTC-Grenzen des lokalen Tags', () async {
      final db = FakeSqliteConnection();
      final day = DateTime(2026, 3, 10, 15, 30);

      await CalendarRepository(db).watchEntriesForDay(day).first;

      final (startUtc, endUtc) = AppDateTime.utcBoundsForLocalDay(day);
      final params = db.reads.single.parameters;
      expect(params[0], startUtc.toIso8601String());
      expect(params[1], endUtc.toIso8601String());
      expect(params[2], '2026-03-10');
    });
  });

  group('Serien expandieren', () {
    // Montags 08:00-08:45 Berlin (= 07:00Z), ab 2. Maerz 2026.
    Map<String, Object?> weekly({String? seriesEnd, String? rrule}) => _series(
      'S1',
      start: '2026-03-02T07:00:00Z',
      end: '2026-03-02T07:45:00Z',
      seriesStart: '2026-03-02',
      seriesEnd: seriesEnd,
      rrule: rrule ?? 'FREQ=WEEKLY;BYDAY=MO',
    );

    test('woechentliche Regel liefert Instanzen im Fenster', () async {
      final entries = await _range([weekly()], weekStart, weekEnd);

      expect(entries.map((e) => e.startTime.toUtc()), [
        DateTime.utc(2026, 3, 2, 7),
        DateTime.utc(2026, 3, 9, 7),
      ]);
      final first = entries.first;
      expect(first.id, 'series:S1:2026-03-02T07:00:00.000Z');
      expect(first.seriesId, 'S1');
      expect(first.isRecurringInstance, isTrue);
      expect(
        first.endTime.difference(first.startTime),
        const Duration(minutes: 45),
      );
      expect(first.recurrenceId, DateTime.utc(2026, 3, 2, 7));
    });

    test('Instanzen behalten alle Choere der Serie', () async {
      final entries = await _range(
        [
          {...weekly(), 'choir': '["Giehl","Rädlinger"]'},
        ],
        weekStart,
        weekEnd,
      );

      expect(entries.first.choirs, hasLength(2));
    });

    test('series_end schliesst den letzten Tag noch ein', () async {
      final entries = await _range(
        [weekly(seriesEnd: '2026-03-09')],
        weekStart,
        DateTime(2026, 3, 30),
      );

      expect(entries.map((e) => e.startTime.toUtc().day), [2, 9]);
    });

    test('Fenster vor dem Serienstart liefert nichts', () async {
      final entries = await _range(
        [weekly()],
        DateTime(2026, 2, 16),
        DateTime(2026, 3, 2),
      );

      expect(entries, isEmpty);
    });

    test('RRULE-Zeile mit Praefix und mehreren Zeilen wird erkannt', () async {
      final entries = await _range(
        [weekly(rrule: 'DTSTART:20260302T070000Z\nRRULE:FREQ=WEEKLY;BYDAY=MO')],
        weekStart,
        weekEnd,
      );

      expect(entries, hasLength(2));
    });

    test(
      'ungueltige oder fehlende Regel einer Unterrichtsserie ergibt nichts',
      () async {
        final entries = await _range(
          [weekly(rrule: 'kaputt'), weekly(rrule: '')],
          weekStart,
          weekEnd,
        );

        expect(entries, isEmpty);
      },
    );

    test('Override ersetzt die Instanz, Storno blendet sie aus', () async {
      final entries = await _range(
        [
          weekly(),
          // 9. Maerz verschoben auf 09:00 Berlin.
          _event(
            'o1',
            start: '2026-03-09T08:00:00Z',
            end: '2026-03-09T08:45:00Z',
            name: 'Mathe verschoben',
            seriesId: 'S1',
            recurrenceId: '2026-03-09T07:00:00Z',
          ),
          // 2. Maerz entfaellt: Ende nicht nach dem Start.
          _event(
            'o2',
            start: '2026-03-02T07:00:00Z',
            end: '2026-03-02T07:00:00Z',
            seriesId: 'S1',
            recurrenceId: '2026-03-02T07:00:00Z',
          ),
        ],
        weekStart,
        weekEnd,
      );

      expect(entries.map((e) => e.id), ['o1']);
      expect(entries.single.eventName, 'Mathe verschoben');
    });
  });

  group('Ferien und freie Tage', () {
    Map<String, Object?> lessonSeries() => _series(
      'S1',
      start: '2026-03-02T07:00:00Z',
      end: '2026-03-02T07:45:00Z',
      seriesStart: '2026-03-02',
      rrule: 'FREQ=DAILY',
    );

    test('Ferien-Event blendet Unterricht dieses Tages aus', () async {
      // 10. Maerz, ganztaegig Berlin: 00:00 bis 00:00 Folgetag.
      final entries = await _range(
        [
          lessonSeries(),
          _event(
            'ferien',
            start: '2026-03-09T23:00:00Z',
            end: '2026-03-10T23:00:00Z',
            type: 'break',
            name: 'Ferientag',
          ),
        ],
        DateTime(2026, 3, 9),
        DateTime(2026, 3, 12),
      );

      final lessonDays = entries
          .where((e) => e.type == CalendarEntryType.lesson)
          .map((e) => AppDateTime.localDay(e.startTime).day);
      expect(lessonDays, [9, 11]);
      expect(entries.any((e) => e.type == CalendarEntryType.breakType), isTrue);
    });

    test(
      'Ferienserie ohne Regel wird pro Tag expandiert und gekappt',
      () async {
        final entries = await _range(
          [
            _series(
              'F1',
              start: '2026-03-10T00:00:00Z',
              end: '2026-03-10T00:00:00Z',
              seriesStart: '2026-03-10',
              seriesEnd: '2026-03-20',
              type: 'break',
              name: 'Ferien',
            ),
          ],
          DateTime(2026, 3, 9),
          DateTime(2026, 3, 13),
        );

        expect(entries.map((e) => AppDateTime.localDay(e.startTime).day), [
          10,
          11,
          12,
        ]);
        expect(
          entries.every((e) => e.type == CalendarEntryType.breakType),
          isTrue,
        );
        expect(entries.first.id.startsWith('series:F1:'), isTrue);
      },
    );

    test(
      'watchBreakDaysInLocalRange expandiert und kappt auf das Fenster',
      () async {
        final db = FakeSqliteConnection(
          onQuery: (_) => resultSetFromMaps([
            {
              'id': 'F1',
              'event_name': 'Ferien',
              'series_start': '2026-03-05',
              'series_end': '2026-03-11',
            },
            {
              'id': 'F2',
              'event_name': 'Brueckentag',
              'series_start': '2026-03-10',
              'series_end': null,
            },
            {
              'id': 'F3',
              'event_name': 'kaputt',
              'series_start': null,
              'series_end': null,
            },
          ]),
        );

        final days = await CalendarRepository(db)
            .watchBreakDaysInLocalRange(
              startInclusive: DateTime(2026, 3, 9),
              endExclusive: DateTime(2026, 3, 11),
            )
            .first;

        expect(days, {DateTime(2026, 3, 9), DateTime(2026, 3, 10)});
        expect(db.reads.single.parameters, ['2026-03-11', '2026-03-09']);
      },
    );

    test(
      'watchHolidayDaysInLocalRange behandelt Mitternacht als exklusiv',
      () async {
        final db = FakeSqliteConnection(
          onQuery: (_) => resultSetFromMaps([
            // 10. Maerz ganztaegig (Ende = 11. Maerz 00:00 Berlin).
            {
              'id': 'h1',
              'start_time': '2026-03-09T23:00:00Z',
              'end_time': '2026-03-10T23:00:00Z',
            },
            // Mehrtaegig mit Ende um 12:00: 12. bis 13. Maerz.
            {
              'id': 'h2',
              'start_time': '2026-03-12T08:00:00Z',
              'end_time': '2026-03-13T11:00:00Z',
            },
            // Ohne Ende: nur der Starttag.
            {'id': 'h3', 'start_time': '2026-03-16 10:00:00', 'end_time': null},
            {'id': 'h4', 'start_time': null, 'end_time': null},
          ]),
        );

        final days = await CalendarRepository(db)
            .watchHolidayDaysInLocalRange(
              startInclusive: DateTime(2026, 3, 9),
              endExclusive: DateTime(2026, 3, 18),
            )
            .first;

        expect(days, {
          DateTime(2026, 3, 10),
          DateTime(2026, 3, 12),
          DateTime(2026, 3, 13),
          DateTime(2026, 3, 16),
        });
      },
    );
  });

  group('Suche', () {
    test(
      'leere Anfrage liefert nichts und liest nicht aus der Datenbank',
      () async {
        final db = FakeSqliteConnection();

        final entries = await CalendarRepository(
          db,
        ).watchEntriesByQuery('   ').first;

        expect(entries, isEmpty);
        expect(db.reads, isEmpty);
      },
    );

    test('filtert ohne Gross-/Kleinschreibung ueber Name und Ort', () async {
      final repo = _repo([
        _event('a', start: '2026-03-10T09:00:00Z', name: 'Chorprobe'),
        _event(
          'b',
          start: '2026-03-11T09:00:00Z',
          name: 'Mathe',
          location: 'Aula CHOR',
        ),
        _event('c', start: '2026-03-12T09:00:00Z', name: 'Sport'),
      ]);

      final entries = await repo.watchEntriesByQuery('  chor ').first;

      expect(entries.map((e) => e.id), ['a', 'b']);
    });
  });

  group('entryById', () {
    test(
      'liefert den Eintrag, bei fehlender oder defekter Zeile null',
      () async {
        final found = await CalendarRepository(
          FakeSqliteConnection(
            onQuery: (_) => resultSetFromMaps([
              _event('e1', start: '2026-03-10T09:00:00Z', name: 'Probe'),
            ]),
          ),
        ).entryById('e1');
        final missing = await CalendarRepository(
          FakeSqliteConnection(),
        ).entryById('x');
        final broken = await CalendarRepository(
          FakeSqliteConnection(
            onQuery: (_) => resultSetFromMaps([_event('e2', start: '')]),
          ),
        ).entryById('e2');

        expect(found?.eventName, 'Probe');
        expect(missing, isNull);
        expect(broken, isNull);
      },
    );
  });
}
