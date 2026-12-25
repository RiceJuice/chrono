import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/meal_alternatives.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEntry _meal(
  String id,
  BackendDiet diet, {
  int hour = 12,
  int day = 11,
  CalendarEntryType type = CalendarEntryType.meal,
}) => CalendarEntry(
  id: id,
  eventName: 'Gericht $id',
  startTime: DateTime(2026, 7, day, hour, 30),
  endTime: DateTime(2026, 7, day, hour + 1),
  accentColor: Colors.orange,
  type: type,
  diet: diet,
);

List<String> _ids(MealAlternatives a) => a.entries.map((e) => e.id).toList();

void main() {
  final regular = _meal('r', BackendDiet.noRestriction);
  final veggie = _meal('v', BackendDiet.vegetarian);

  test('Fleischgericht passt zur Einstellung ohne Einschränkung', () {
    final meat = _meal('m', BackendDiet.withMeat);
    final result = resolveMealAlternatives(
      dayEntries: [veggie, meat],
      anchor: meat,
      preferredDiets: const ['keine einschränkung'],
    );
    expect(_ids(result), ['m', 'v']);
    expect(result.startIndex, 0);
  });

  test('Paar im selben Slot: beide Alternativen', () {
    final result = resolveMealAlternatives(
      dayEntries: [regular, veggie],
      anchor: regular,
    );
    expect(result.hasMultiple, isTrue);
    expect(_ids(result), unorderedEquals(['r', 'v']));
  });

  test(
    'Einstellung vegetarisch: vegetarische Alternative zuerst, Startindex 0',
    () {
      final result = resolveMealAlternatives(
        dayEntries: [regular, veggie],
        anchor: veggie,
        preferredDiets: const ['vegetarisch'],
      );
      expect(_ids(result), ['v', 'r']);
      expect(result.startIndex, 0);
    },
  );

  test('Einstellung keine Einschränkung: diese zuerst', () {
    final result = resolveMealAlternatives(
      dayEntries: [veggie, regular],
      anchor: regular,
      preferredDiets: const ['keine einschränkung'],
    );
    expect(_ids(result), ['r', 'v']);
    expect(result.startIndex, 0);
  });

  test(
    'ohne Einstellung: stabile Reihenfolge, Startindex = angetippte Karte',
    () {
      final a = resolveMealAlternatives(
        dayEntries: [veggie, regular],
        anchor: veggie,
      );
      final b = resolveMealAlternatives(
        dayEntries: [regular, veggie],
        anchor: veggie,
      );
      expect(_ids(a), _ids(b));
      expect(a.entries[a.startIndex].id, 'v');
    },
  );

  test('Einstellung leer: angetippte Karte bestimmt den Startindex', () {
    for (final anchor in [regular, veggie]) {
      final result = resolveMealAlternatives(
        dayEntries: [regular, veggie],
        anchor: anchor,
      );
      expect(result.entries[result.startIndex].id, anchor.id);
    }
  });

  test('Einstellung passt nicht zur angetippten Karte: Start = passende', () {
    final result = resolveMealAlternatives(
      dayEntries: [regular, veggie],
      anchor: regular,
      preferredDiets: const ['vegetarisch'],
    );
    expect(_ids(result), ['v', 'r']);
    expect(result.startIndex, 0);
  });

  test('unbekannte Ernährung zählt nicht als Alternative', () {
    final unknown = _meal('u', BackendDiet.unknown);
    final result = resolveMealAlternatives(
      dayEntries: [regular, unknown],
      anchor: regular,
    );
    expect(result.hasMultiple, isFalse);
    expect(_ids(result), ['r']);
  });

  test('angetippte Karte mit unbekannter Ernährung bleibt allein', () {
    final unknown = _meal('u', BackendDiet.unknown);
    final result = resolveMealAlternatives(
      dayEntries: [regular, veggie, unknown],
      anchor: unknown,
    );
    expect(_ids(result), ['u']);
  });

  test('anderer Slot oder anderer Tag zählt nicht', () {
    final dinner = _meal('d', BackendDiet.vegetarian, hour: 18);
    final nextDay = _meal('n', BackendDiet.vegetarian, day: 12);
    final result = resolveMealAlternatives(
      dayEntries: [regular, dinner, nextDay],
      anchor: regular,
    );
    expect(result.hasMultiple, isFalse);
  });

  test('Nicht-Mahlzeiten werden ignoriert', () {
    final lesson = _meal(
      'l',
      BackendDiet.vegetarian,
      type: CalendarEntryType.lesson,
    );
    final result = resolveMealAlternatives(
      dayEntries: [regular, lesson],
      anchor: regular,
    );
    expect(result.hasMultiple, isFalse);
  });

  test('mehrere bekannte Alternativen und doppelte Ids', () {
    final veggie2 = _meal('v2', BackendDiet.vegetarian);
    final result = resolveMealAlternatives(
      dayEntries: [regular, veggie, veggie2, veggie],
      anchor: veggie2,
      preferredDiets: const ['vegetarisch'],
    );
    expect(result.entries.length, 3);
    expect(result.entries[result.startIndex].id, 'v2');
    expect(_ids(result).last, 'r');
  });

  test('angetippte Karte fehlt in der Tagesliste: wird ergänzt', () {
    final result = resolveMealAlternatives(
      dayEntries: [veggie],
      anchor: regular,
    );
    expect(_ids(result), unorderedEquals(['r', 'v']));
    expect(result.entries[result.startIndex].id, 'r');
  });
}
