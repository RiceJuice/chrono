import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_meal_diet_filter.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Slots eines Tages, in denen es eine vegetarische und eine Alternative
/// ohne Einschränkung gibt – aus allen Einträgen des Tages, unabhängig vom
/// Ernährungsfilter des Nutzers.
final mealSlotsWithDietAlternativesOnDayProvider = Provider.autoDispose
    .family<Set<MealDietSlotKey>, DateTime>((ref, day) {
      final start = AppDateTime.localDay(day);
      final range = (
        startInclusive: start,
        endExclusive: AppDateTime.addLocalCalendarDays(start, 1),
      );
      return ref
          .watch(calendarEntriesInLocalRangeProvider(range))
          .maybeWhen(
            data: collectMealSlotsWithDietAlternatives,
            orElse: () => const <MealDietSlotKey>{},
          );
    });

/// Vegetarisch / nicht vegetarisch / keine Aussage für ein Gericht.
MealVegetarianStatus watchMealVegetarianStatus(
  WidgetRef ref,
  CalendarEntry entry,
) {
  if (entry.type != CalendarEntryType.meal) {
    return MealVegetarianStatus.unknown;
  }
  return resolveMealVegetarianStatus(
    entry,
    slotsWithAlternatives: ref.watch(
      mealSlotsWithDietAlternativesOnDayProvider(
        AppDateTime.localDay(entry.startTime),
      ),
    ),
  );
}
