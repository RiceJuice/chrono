import '../../../../core/time/app_date_time.dart';
import '../calendar_entry_choir.dart';
import '../calendar_entry_span.dart';
import '../models/calendar_entry.dart';
import 'calendar_filters_logic.dart';
import 'calendar_filters_state.dart';
import 'calendar_meal_diet_filter.dart';

bool calendarEntriesOverlap(CalendarEntry a, CalendarEntry b) {
  return a.startTime.isBefore(b.endTime) && b.startTime.isBefore(a.endTime);
}

/// Blendet Nicht-Event-Termine aus, die zeitlich mit einem Event kollidieren.
List<CalendarEntry> suppressCalendarEntriesOverlappedByEvents(
  List<CalendarEntry> entries,
) {
  final events = entries
      .where((entry) => entry.type == CalendarEntryType.event)
      .toList(growable: false);
  if (events.isEmpty) {
    return entries;
  }

  return entries
      .where((entry) {
        if (entry.type == CalendarEntryType.event ||
            entry.type == CalendarEntryType.breakType) {
          return true;
        }
        return !events.any((event) => calendarEntriesOverlap(entry, event));
      })
      .toList(growable: false);
}

/// Blendet Stundenplan (`lesson`) und Internatsmahlzeiten (`meal`) an Tagen
/// aus, die ein mehrtägiger Konzert- oder Reisetermin (`isTrip`) abdeckt.
///
/// [entries] müssen bereits nach Chor/Stimme gefiltert sein: Nur ein für den
/// Nutzer sichtbarer Reisetermin blendet etwas aus.
List<CalendarEntry> hideCalendarEntriesOnTripDays(List<CalendarEntry> entries) {
  final tripDays = <DateTime>{};
  for (final entry in entries) {
    if (!entry.isTrip) continue;
    final span = calendarEntrySpan(entry);
    // Nur mehrtägige Reisen blenden aus; ein eintägiges Konzert nicht.
    if (span.isMultiDay) tripDays.addAll(span.days);
  }
  if (tripDays.isEmpty) return entries;

  return entries
      .where((entry) {
        if (entry.type != CalendarEntryType.lesson &&
            entry.type != CalendarEntryType.meal) {
          return true;
        }
        return !tripDays.contains(AppDateTime.localDay(entry.startTime));
      })
      .toList(growable: false);
}

List<CalendarEntry> applyCalendarDisplayFilters({
  required List<CalendarEntry> entries,
  required CalendarFiltersState filters,
  required bool hideUnknownWhenFilterActive,
  required bool forEventList,
}) {
  final mealSlotsWithAlternatives = collectMealSlotsWithDietAlternatives(
    entries,
  );
  final filtered = entries
      .where(
        (entry) => forEventList
            ? calendarEntryVisibleInEventList(
                entry: entry,
                filters: filters,
                hideUnknownWhenFilterActive: hideUnknownWhenFilterActive,
                mealSlotsWithDietAlternatives: mealSlotsWithAlternatives,
              )
            : calendarEntryMatchesFilters(
                entry: entry,
                filters: filters,
                hideUnknownWhenFilterActive: hideUnknownWhenFilterActive,
                mealSlotsWithDietAlternatives: mealSlotsWithAlternatives,
              ),
      )
      .map(
        (entry) => calendarEntryWithOwnChoirFirst(entry, filters.defaultChoirs),
      )
      .toList(growable: false);
  return hideCalendarEntriesOnTripDays(
    suppressCalendarEntriesOverlappedByEvents(
      replaceHouseMealsWithChoirMeals(filtered),
    ),
  );
}
