import 'package:chronoapp/core/database/powersync_schema.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/domain/repositories/calendar_repository.dart';
import 'package:powersync/powersync.dart';

/// Lokale Abfragen für Stundenplan-Live-Activities.
class TimetableLiveActivityDataSource {
  TimetableLiveActivityDataSource(this._repository);

  final CalendarRepository _repository;

  Future<List<CalendarEntry>> entriesForDay(DateTime day) {
    return _repository.watchEntriesForDay(day).first;
  }
}

/// Triggert auf Kalenderänderungen (Events + Serien).
Stream<void> watchTimetableCalendarChanges(PowerSyncDatabase db) {
  return db
      .watch(
        'SELECT COUNT(*) AS c FROM $kCalendarEventsTable',
        triggerOnTables: const {
          kCalendarEventsTable,
          kCalendarSeriesTable,
          kSubjectsTable,
        },
      )
      .map((_) {});
}
