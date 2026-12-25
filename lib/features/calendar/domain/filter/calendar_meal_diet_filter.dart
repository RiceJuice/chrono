import '../../../../core/database/backend_enums.dart';
import '../../../../core/time/app_date_time.dart';
import '../meal_period.dart';
import '../models/calendar_entry.dart';

typedef MealDietSlotKey = String;

/// Schlüssel für Tag + Mahlzeit (Mittag/Abend) + Zielgruppe, an dem
/// Diät-Alternativen existieren.
///
/// Die Zielgruppe trennt das Hausessen (ohne Chor) von Mahlzeiten, die nur
/// für bestimmte Chöre gelten (zum Beispiel vorgezogenes Mittagessen oder
/// Abendessen am Konzertort): Sie sind keine Alternativen zueinander.
MealDietSlotKey mealDietSlotKey(CalendarEntry entry) {
  final dayNumber = AppDateTime.localCalendarDayNumber(entry.startTime);
  final period = resolveMealPeriod(entry.startTime);
  return '$dayNumber|${period.name}|${mealAudienceKey(entry)}';
}

/// Zielgruppe einer Mahlzeit: leer für das Hausessen, sonst die Chöre.
String mealAudienceKey(CalendarEntry entry) {
  final names =
      entry.choirs
          .where((choir) => choir != BackendChoir.unknown)
          .map((choir) => choir.name)
          .toSet()
          .toList()
        ..sort();
  return names.join(',');
}

/// Mahlzeiten für bestimmte Chöre ersetzen das Hausessen derselben Mahlzeit.
///
/// [entries] müssen bereits nach Chor gefiltert sein: Eine sichtbare
/// Chor-Mahlzeit (zum Beispiel Mittagessen 12:05 für die Konzertbesetzung
/// oder Abendessen am Konzertort) blendet das Hausessen desselben Tages und
/// derselben Mahlzeit (Mittag/Abend) aus, damit keine Uhrzeit doppelt oder
/// falsch erscheint.
List<CalendarEntry> replaceHouseMealsWithChoirMeals(
  List<CalendarEntry> entries,
) {
  final replacedSlots = <String>{};
  for (final entry in entries) {
    if (entry.type != CalendarEntryType.meal) continue;
    if (mealAudienceKey(entry).isEmpty) continue;
    replacedSlots.add(_dayPeriodKey(entry));
  }
  if (replacedSlots.isEmpty) return entries;
  return entries
      .where(
        (entry) =>
            entry.type != CalendarEntryType.meal ||
            mealAudienceKey(entry).isNotEmpty ||
            !replacedSlots.contains(_dayPeriodKey(entry)),
      )
      .toList(growable: false);
}

String _dayPeriodKey(CalendarEntry entry) {
  final dayNumber = AppDateTime.localCalendarDayNumber(entry.startTime);
  return '$dayNumber|${resolveMealPeriod(entry.startTime).name}';
}

/// Slots mit mindestens einer vegetarischen und einer nicht vegetarischen
/// Alternative (Fleisch, Fisch oder ohne Einschränkung).
Set<MealDietSlotKey> collectMealSlotsWithDietAlternatives(
  Iterable<CalendarEntry> entries,
) {
  final vegetarianSlots = <MealDietSlotKey>{};
  final noRestrictionSlots = <MealDietSlotKey>{};

  for (final entry in entries) {
    if (entry.type != CalendarEntryType.meal) {
      continue;
    }
    final slot = mealDietSlotKey(entry);
    switch (entry.diet.filterDiet) {
      case BackendDiet.vegetarian:
        vegetarianSlots.add(slot);
      case BackendDiet.noRestriction:
        noRestrictionSlots.add(slot);
      case BackendDiet.withMeat:
      case BackendDiet.withFish:
      case BackendDiet.unknown:
        break;
    }
  }

  return vegetarianSlots.intersection(noRestrictionSlots);
}

/// Was die Karte zur Ernährung eines Gerichts sagen darf.
enum MealVegetarianStatus {
  /// Ausdrücklich vegetarisch (`diet == vegetarian`).
  vegetarian,

  /// Ausdrücklich mit Fleisch oder Fisch, oder die Alternative zu einem
  /// vegetarischen Gericht im selben Slot.
  notVegetarian,

  /// Keine belastbare Aussage: `unknown`, oder `noRestriction` ohne
  /// vegetarische Alternative.
  unknown,
}

/// `noRestriction` („Keine Einschränkung“) beschreibt bei Mahlzeiten die
/// Zielgruppe (für alle ohne Ernährungsvorgabe), nicht die Zutaten. Als
/// „nicht vegetarisch“ gilt ein solches Gericht nur, wenn es im selben Slot
/// eine vegetarische Alternative gibt – dieselbe Annahme, die der
/// Ernährungsfilter ([collectMealSlotsWithDietAlternatives]) trifft.
MealVegetarianStatus resolveMealVegetarianStatus(
  CalendarEntry entry, {
  required Set<MealDietSlotKey> slotsWithAlternatives,
}) {
  if (entry.type != CalendarEntryType.meal) return MealVegetarianStatus.unknown;
  return switch (entry.diet) {
    BackendDiet.vegetarian => MealVegetarianStatus.vegetarian,
    BackendDiet.withMeat ||
    BackendDiet.withFish => MealVegetarianStatus.notVegetarian,
    BackendDiet.noRestriction
        when slotsWithAlternatives.contains(mealDietSlotKey(entry)) =>
      MealVegetarianStatus.notVegetarian,
    _ => MealVegetarianStatus.unknown,
  };
}
