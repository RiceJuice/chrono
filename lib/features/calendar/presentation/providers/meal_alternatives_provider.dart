import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/domain/meal_alternatives.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Alle Mahlzeiten eines Tages, unabhängig vom Ernährungsfilter des Nutzers.
///
/// Die gefilterte Tagesliste enthält die andere Alternative nicht, das
/// Detail-Modal braucht sie aber für das Umschalten.
final mealEntriesOnDayProvider = Provider.autoDispose
    .family<List<CalendarEntry>, DateTime>((ref, day) {
      final start = AppDateTime.localDay(day);
      final range = (
        startInclusive: start,
        endExclusive: AppDateTime.addLocalCalendarDays(start, 1),
      );
      return ref
          .watch(calendarEntriesInLocalRangeProvider(range))
          .maybeWhen(
            data: (entries) => entries
                .where((e) => e.type == CalendarEntryType.meal)
                .toList(growable: false),
            orElse: () => const <CalendarEntry>[],
          );
    });

/// Alternativen von [entry] (gleicher Tag, gleiche Mahlzeit), die zur
/// Ernährungseinstellung passende zuerst.
MealAlternatives watchMealAlternatives(WidgetRef ref, CalendarEntry entry) {
  if (entry.type != CalendarEntryType.meal) {
    return MealAlternatives.single(entry);
  }
  final dayMeals = ref.watch(
    mealEntriesOnDayProvider(AppDateTime.localDay(entry.startTime)),
  );
  final diets = ref.watch(calendarFiltersProvider.select((s) => s.diets));
  return resolveMealAlternatives(
    dayEntries: dayMeals,
    anchor: entry,
    preferredDiets: diets,
  );
}
