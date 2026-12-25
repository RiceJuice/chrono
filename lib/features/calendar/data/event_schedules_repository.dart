// Schmale Basisklasse von PowerSyncDatabase, damit Tests ohne native DB laufen.
import 'package:sqlite_async/sqlite_async.dart' show SqliteConnection;
import 'package:sqlite3/common.dart';

import '../../../core/database/powersync_schema.dart';
import '../domain/models/event_schedule.dart';
import 'event_schedule_mapper.dart';

class EventSchedulesRepository {
  EventSchedulesRepository(this._db);

  final SqliteConnection _db;

  Stream<List<EventSchedule>> watchForEvent(String eventId) {
    return _db
        .watch(
          '''
          SELECT id, event_id, title, description, start_time, end_time,
                 location, choir, voices
          FROM $kEventSchedulesTable
          WHERE event_id = ?
          ORDER BY start_time ASC
          ''',
          parameters: [eventId],
          triggerOnTables: const {kEventSchedulesTable},
        )
        .map(_mapRows);
  }

  /// IDs aller Termine mit mindestens einem Ablaufplan-Eintrag.
  ///
  /// Eine gebündelte Abfrage für die Tagesliste statt
  /// eines Streams je Karte; nutzt den Index auf `event_id`.
  Stream<Set<String>> watchEventIdsWithSchedules() {
    return _db
        .watch(
          '''
          SELECT DISTINCT event_id
          FROM $kEventSchedulesTable
          WHERE event_id IS NOT NULL AND event_id != ''
          ''',
          triggerOnTables: const {kEventSchedulesTable},
        )
        .map(eventIdsFromRows);
  }

  /// Liest die Spalte `event_id` aus [rows]; leere Werte entfallen.
  static Set<String> eventIdsFromRows(Iterable<Map<String, Object?>> rows) {
    final ids = <String>{};
    for (final row in rows) {
      final id = row['event_id'];
      if (id is String && id.isNotEmpty) ids.add(id);
    }
    return ids;
  }

  List<EventSchedule> _mapRows(ResultSet rows) {
    final out = <EventSchedule>[];
    for (final row in rows) {
      try {
        out.add(EventScheduleMapper.fromRow(row));
      } catch (_) {
        // Ungültige Zeile überspringen — Modal soll nicht abbrechen.
      }
    }
    return out;
  }
}
