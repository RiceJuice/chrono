import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_provider.dart';
import '../../data/event_schedules_repository.dart';
import '../../domain/models/event_schedule.dart';

final eventSchedulesRepositoryProvider = Provider<EventSchedulesRepository>((
  ref,
) {
  return EventSchedulesRepository(ref.watch(dbProvider));
});

/// Ablaufplanpunkte für einen Termin (alle, ohne Filter).
///
/// Später: [eventScheduleVisible] aus Domain vor dem Yield anwenden.
final eventSchedulesForEntryProvider =
    StreamProvider.family<List<EventSchedule>, String>((ref, eventId) {
      return ref.watch(eventSchedulesRepositoryProvider).watchForEvent(eventId);
    });

/// IDs aller Termine mit Ablaufplan (Studienversion R13).
///
/// Eine Abfrage für alle Karten der Tagesliste. Bleibt bestehen, damit die
/// Anzeige beim Blättern zwischen Tagen nicht kurz verschwindet.
final eventIdsWithSchedulesProvider = StreamProvider<Set<String>>((ref) {
  return ref
      .watch(eventSchedulesRepositoryProvider)
      .watchEventIdsWithSchedules();
});

/// Hat der Termin [eventId] mindestens einen Ablaufplan-Eintrag?
///
/// Liest aus [eventIdsWithSchedulesProvider]; die Karte baut nur neu, wenn
/// sich ihr eigener Wert ändert.
bool watchEventHasSchedule(WidgetRef ref, String eventId) {
  return ref.watch(
    eventIdsWithSchedulesProvider.select(
      (ids) => ids.asData?.value.contains(eventId) ?? false,
    ),
  );
}
