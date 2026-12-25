import '../../../core/database/backend_enums.dart';
import 'filter/calendar_filter_text.dart';
import 'filter/calendar_meal_diet_filter.dart';
import 'models/calendar_entry.dart';

/// Die Alternativen einer Mahlzeit (derselbe Tag, Mittag oder Abend) für die
/// Detailansicht.
class MealAlternatives {
  const MealAlternatives({required this.entries, required this.startIndex});

  /// Nur das angetippte Gericht, keine Alternative.
  factory MealAlternatives.single(CalendarEntry entry) =>
      MealAlternatives(entries: [entry], startIndex: 0);

  /// Gerichte in Anzeigereihenfolge (passend zur Ernährungseinstellung zuerst).
  final List<CalendarEntry> entries;

  /// Index des angetippten Gerichts in [entries].
  final int startIndex;

  bool get hasMultiple => entries.length > 1;
}

/// Bestimmt die Alternativen von [anchor] aus allen (ungefilterten)
/// Mahlzeiten des Tages.
///
/// Als Alternative gilt jedes weitere Gericht mit bekannter Ernährung im
/// selben Slot (Tag + Mittag/Abend) – bewusst die breitere Definition: es
/// müssen nicht genau ein vegetarisches und ein Gericht ohne Einschränkung
/// sein, auch mehrere Gerichte derselben Ernährung zählen. Gerichte mit
/// unbekannter Ernährung zählen nicht als Alternative. Hat das
/// angetippte Gericht selbst keine bekannte Ernährung oder gibt es keine zweite
/// bekannte Alternative im selben Slot, bleibt es allein.
///
/// Reihenfolge: Gerichte, die zu [preferredDiets] passen (normalisierte
/// Filterwerte wie „vegetarisch“), zuerst; sonst stabil nach Startzeit,
/// Ernährung und Id. Startseite ist das angetippte Gericht, außer es passt
/// nicht zur Einstellung: dann das erste passende.
MealAlternatives resolveMealAlternatives({
  required Iterable<CalendarEntry> dayEntries,
  required CalendarEntry anchor,
  Iterable<String> preferredDiets = const <String>[],
}) {
  if (anchor.type != CalendarEntryType.meal ||
      anchor.diet == BackendDiet.unknown) {
    return MealAlternatives.single(anchor);
  }

  final slot = mealDietSlotKey(anchor);
  final byId = <String, CalendarEntry>{};
  for (final entry in dayEntries) {
    if (entry.type != CalendarEntryType.meal ||
        entry.diet == BackendDiet.unknown ||
        mealDietSlotKey(entry) != slot) {
      continue;
    }
    byId.putIfAbsent(entry.id, () => entry);
  }
  byId.putIfAbsent(anchor.id, () => anchor);
  if (byId.length < 2) return MealAlternatives.single(anchor);

  final sorted = byId.values.toList()
    ..sort((a, b) {
      final byStart = a.startTime.compareTo(b.startTime);
      if (byStart != 0) return byStart;
      final byDiet = a.diet.index.compareTo(b.diet.index);
      if (byDiet != 0) return byDiet;
      return a.id.compareTo(b.id);
    });

  final preferred = preferredDiets
      .map(normalizeCalendarFilterText)
      .whereType<String>()
      .toSet();
  bool matches(CalendarEntry e) => preferred.contains(
    normalizeCalendarFilterText(e.diet.filterDiet.toBackend()),
  );
  final ordered = [
    ...sorted.where(matches),
    ...sorted.where((e) => !matches(e)),
  ];

  // Startseite: das angetippte Gericht, solange es zur Ernährungseinstellung
  // passt (oder keine gesetzt ist); sonst das erste passende Gericht.
  var startIndex = ordered.indexWhere((e) => e.id == anchor.id);
  if (preferred.isNotEmpty && !matches(anchor) && ordered.any(matches)) {
    startIndex = 0;
  }
  return MealAlternatives(
    entries: ordered,
    startIndex: startIndex < 0 ? 0 : startIndex,
  );
}
