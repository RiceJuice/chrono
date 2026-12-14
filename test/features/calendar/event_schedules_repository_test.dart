import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/data/event_schedules_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_sqlite_connection.dart';

Map<String, Object?> _row(
  String id, {
  Object? start = '2026-03-10T09:00:00Z',
  Object? end,
  String title = 'Einsingen',
  Object? description,
  Object? location,
  Object? choir,
  Object? voices,
}) => {
  'id': id,
  'event_id': 'ev-1',
  'title': title,
  'description': description,
  'start_time': start,
  'end_time': end,
  'location': location,
  'choir': choir,
  'voices': voices,
};

void main() {
  group('EventSchedulesRepository.watchForEvent', () {
    test('fragt mit der Termin-ID und mappt Zeilen auf Ablaufpunkte', () async {
      final db = FakeSqliteConnection(
        onQuery: (_) => resultSetFromMaps([
          _row(
            's1',
            end: '2026-03-10T09:30:00Z',
            title: '  Einsingen ',
            description: '  Aufwaermen ',
            location: ' Aula ',
            choir: '["Giehl"]',
            voices: '{Sopran,Alt}',
          ),
        ]),
      );

      final schedules = await EventSchedulesRepository(
        db,
      ).watchForEvent('ev-1').first;

      expect(db.reads.single.parameters, ['ev-1']);
      final s = schedules.single;
      expect(s.id, 's1');
      expect(s.eventId, 'ev-1');
      expect(s.title, 'Einsingen');
      expect(s.description, 'Aufwaermen');
      expect(s.location, 'Aula');
      expect(s.startTime, DateTime.utc(2026, 3, 10, 9));
      expect(s.endTime, DateTime.utc(2026, 3, 10, 9, 30));
      expect(s.choirs, [BackendChoir.giehl]);
      expect(s.voices, [BackendVoice.sopran, BackendVoice.alt]);
    });

    test('Zeit ohne Zeitzone gilt als UTC, leere Felder werden null', () async {
      final db = FakeSqliteConnection(
        onQuery: (_) => resultSetFromMaps([
          _row(
            's1',
            start: '2026-03-10 09:00:00',
            description: '   ',
            location: '',
            choir: '["Unbekannt"]',
            voices: '',
          ),
        ]),
      );

      final s = (await EventSchedulesRepository(
        db,
      ).watchForEvent('ev-1').first).single;

      expect(s.startTime, DateTime.utc(2026, 3, 10, 9));
      expect(s.description, isNull);
      expect(s.location, isNull);
      expect(s.choirs, isEmpty);
      expect(s.voices, isEmpty);
    });

    test('Ende nicht nach dem Start gilt als nicht angegeben', () async {
      final db = FakeSqliteConnection(
        onQuery: (_) => resultSetFromMaps([
          _row('gleich', end: '2026-03-10T09:00:00Z'),
          _row('davor', end: '2026-03-10T08:00:00Z'),
        ]),
      );

      final schedules = await EventSchedulesRepository(
        db,
      ).watchForEvent('ev-1').first;

      expect(schedules.map((s) => s.endTime), [null, null]);
    });

    test('ungueltige Zeilen werden uebersprungen', () async {
      final db = FakeSqliteConnection(
        onQuery: (_) => resultSetFromMaps([
          _row('ohne-start', start: null),
          _row('kaputte-zeit', start: 'morgen'),
          _row('ok'),
        ]),
      );

      final schedules = await EventSchedulesRepository(
        db,
      ).watchForEvent('ev-1').first;

      expect(schedules.map((s) => s.id), ['ok']);
    });
  });
}
