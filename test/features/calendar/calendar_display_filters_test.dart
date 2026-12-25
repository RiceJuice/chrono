import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_display_filters.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_filter_defaults.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_filters_logic.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_filters_state.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_meal_diet_filter.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/filter/calendar/calendar_filter_options_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEntry _meal({
  required String id,
  BackendDiet diet = BackendDiet.noRestriction,
  DateTime? startTime,
}) {
  final start = startTime ?? DateTime(2024, 6, 15, 12);
  return CalendarEntry(
    id: id,
    eventName: id,
    startTime: start,
    endTime: start.add(const Duration(hours: 1)),
    accentColor: Colors.green,
    type: CalendarEntryType.meal,
    diet: diet,
  );
}

CalendarEntry _event({
  required String id,
  DateTime? startTime,
  DateTime? endTime,
  CalendarEntryType type = CalendarEntryType.event,
}) {
  final start = startTime ?? DateTime(2024, 6, 15, 10);
  final end = endTime ?? start.add(const Duration(hours: 2));
  return CalendarEntry(
    id: id,
    eventName: id,
    startTime: start,
    endTime: end,
    accentColor: Colors.blue,
    type: type,
  );
}

void main() {
  group('collectMealSlotsWithDietAlternatives', () {
    test('erkennt Slot mit vegetarischer und fleischhaltiger Alternative', () {
      final lunch = DateTime(2024, 6, 15, 12);
      final slots = collectMealSlotsWithDietAlternatives([
        _meal(id: 'veg', diet: BackendDiet.vegetarian, startTime: lunch),
        _meal(id: 'meat', diet: BackendDiet.noRestriction, startTime: lunch),
      ]);

      expect(slots, {mealDietSlotKey(_meal(id: 'x', startTime: lunch))});
    });

    test('ignoriert Slot mit nur einer Alternative', () {
      final lunch = DateTime(2024, 6, 15, 12);
      final slots = collectMealSlotsWithDietAlternatives([
        _meal(id: 'veg', diet: BackendDiet.vegetarian, startTime: lunch),
      ]);

      expect(slots, isEmpty);
    });
  });

  group('Diätfilter mit Alternativen', () {
    late CalendarFiltersState filters;

    setUp(() {
      filters = calendarFiltersStateFromProfileFields(
        diet: 'Keine Einschränkung',
      );
    });

    test(
      'zeigt vegetarisches Essen wenn keine fleischhaltige Alternative existiert',
      () {
        final lunch = DateTime(2024, 6, 15, 12);
        final vegetarian = _meal(
          id: 'veg',
          diet: BackendDiet.vegetarian,
          startTime: lunch,
        );
        final entries = [vegetarian];
        final slots = collectMealSlotsWithDietAlternatives(entries);

        expect(
          calendarEntryMatchesFilters(
            entry: vegetarian,
            filters: filters,
            hideUnknownWhenFilterActive: false,
            mealSlotsWithDietAlternatives: slots,
          ),
          isTrue,
        );
      },
    );

    test(
      'blendet vegetarisches Essen aus wenn beide Alternativen existieren',
      () {
        final lunch = DateTime(2024, 6, 15, 12);
        final vegetarian = _meal(
          id: 'veg',
          diet: BackendDiet.vegetarian,
          startTime: lunch,
        );
        final meat = _meal(
          id: 'meat',
          diet: BackendDiet.noRestriction,
          startTime: lunch,
        );
        final entries = [vegetarian, meat];
        final slots = collectMealSlotsWithDietAlternatives(entries);

        expect(
          calendarEntryMatchesFilters(
            entry: vegetarian,
            filters: filters,
            hideUnknownWhenFilterActive: false,
            mealSlotsWithDietAlternatives: slots,
          ),
          isFalse,
        );
        expect(
          calendarEntryMatchesFilters(
            entry: meat,
            filters: filters,
            hideUnknownWhenFilterActive: false,
            mealSlotsWithDietAlternatives: slots,
          ),
          isTrue,
        );
      },
    );
  });

  group('Diätfilter mit Fleisch- und Fischgerichten', () {
    final lunch = DateTime(2024, 6, 15, 12);

    for (final (raw, diet) in [
      ('Mit Fleisch', BackendDiet.withMeat),
      ('Mit Fisch', BackendDiet.withFish),
    ]) {
      final dish = _meal(
        id: raw,
        diet: BackendDietCodec.fromBackend(raw),
        startTime: lunch,
      );
      final vegetarian = _meal(
        id: 'veg',
        diet: BackendDiet.vegetarian,
        startTime: lunch,
      );

      List<String> visibleIds(String profileDiet, List<CalendarEntry> entries) {
        final slots = collectMealSlotsWithDietAlternatives(entries);
        return [
          for (final entry in entries)
            if (calendarEntryMatchesFilters(
              entry: entry,
              filters: calendarFiltersStateFromProfileFields(diet: profileDiet),
              hideUnknownWhenFilterActive: false,
              mealSlotsWithDietAlternatives: slots,
            ))
              entry.id,
        ];
      }

      test('"$raw" bleibt beim Lesen und Speichern erhalten', () {
        expect(dish.diet, diet);
        expect(dish.diet.toBackend(), raw);
      });

      test('"$raw" ist für Vegetarier ausgeblendet', () {
        expect(visibleIds('Vegetarisch', [dish, vegetarian]), ['veg']);
      });

      test('"$raw" ist ohne Einschränkung sichtbar', () {
        expect(visibleIds('Keine Einschränkung', [dish, vegetarian]), [raw]);
      });

      test('"$raw" bleibt ohne vegetarische Alternative sichtbar', () {
        expect(visibleIds('Vegetarisch', [dish]), [raw]);
      });
    }

    test('Filterauswahl bietet nur die zwei Ernährungsweisen an', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(calendarDietFilterOptionsProvider), [
        'vegetarisch',
        'keine einschränkung',
      ]);
    });
  });

  group('suppressCalendarEntriesOverlappedByEvents', () {
    test('blendet gleichzeitige Nicht-Event-Termine aus', () {
      final event = _event(id: 'event');
      final lesson = _event(id: 'lesson', type: CalendarEntryType.lesson);

      final result = suppressCalendarEntriesOverlappedByEvents([event, lesson]);

      expect(result, [event]);
    });

    test('lässt nicht überlappende Termine sichtbar', () {
      final event = _event(
        id: 'event',
        startTime: DateTime(2024, 6, 15, 8),
        endTime: DateTime(2024, 6, 15, 9),
      );
      final lesson = _event(
        id: 'lesson',
        type: CalendarEntryType.lesson,
        startTime: DateTime(2024, 6, 15, 10),
        endTime: DateTime(2024, 6, 15, 11),
      );

      final result = suppressCalendarEntriesOverlappedByEvents([event, lesson]);

      expect(result, [event, lesson]);
    });

    test('belässt Ferien auch bei Event-Überlappung', () {
      final event = _event(id: 'event');
      final holiday = _event(
        id: 'holiday',
        type: CalendarEntryType.breakType,
        startTime: DateTime(2024, 6, 15),
        endTime: DateTime(2024, 6, 16),
      );

      final result = suppressCalendarEntriesOverlappedByEvents([
        event,
        holiday,
      ]);

      expect(result, [event, holiday]);
    });
  });

  group('hideCalendarEntriesOnTripDays', () {
    CalendarEntry trip({List<BackendChoir>? choirs}) {
      return CalendarEntry(
        id: 'trip',
        eventName: 'Konzertreise',
        startTime: DateTime(2026, 7, 12, 16),
        endTime: DateTime(2026, 7, 12, 18),
        accentColor: Colors.blue,
        type: CalendarEntryType.event,
        choir: choirs?.first ?? BackendChoir.unknown,
        choirs: choirs,
        isTrip: true,
        firstScheduleStart: DateTime(2026, 7, 11, 9, 15),
        lastScheduleEnd: DateTime(2026, 7, 13),
      );
    }

    CalendarEntry lessonAt(int day) {
      final start = DateTime(2026, 7, day, 9);
      return CalendarEntry(
        id: 'lesson-$day',
        eventName: 'Mathe',
        startTime: start,
        endTime: start.add(const Duration(hours: 1)),
        accentColor: Colors.green,
        type: CalendarEntryType.lesson,
      );
    }

    CalendarEntry mealAt(int day) =>
        _meal(id: 'meal-$day', startTime: DateTime(2026, 7, day, 12));

    List<String> ids(List<CalendarEntry> entries) =>
        entries.map((e) => e.id).toList();

    test(
      'entfernt Unterricht und Mahlzeiten am 11. und 12.07., nicht am 13.07.',
      () {
        final all = [
          trip(),
          for (final d in [10, 11, 12, 13]) ...[lessonAt(d), mealAt(d)],
        ];
        final result = hideCalendarEntriesOnTripDays(all);
        expect(ids(result), [
          'trip',
          'lesson-10',
          'meal-10',
          'lesson-13',
          'meal-13',
        ]);
      },
    );

    test('eintägiger Trip blendet nichts aus', () {
      final single = trip().copyWith(
        clearFirstScheduleStart: true,
        clearLastScheduleEnd: true,
      );
      final all = [single, lessonAt(11), mealAt(12), lessonAt(13)];
      expect(hideCalendarEntriesOnTripDays(all), all);
    });

    test('mehrtägige Termine ohne is_trip blenden nichts aus', () {
      final notTrip = trip().copyWith(isTrip: false);
      final all = [notTrip, lessonAt(11), mealAt(12)];
      expect(hideCalendarEntriesOnTripDays(all), all);
    });

    test('Ferien und Chor-Termine bleiben an Reisetagen', () {
      final holiday = _event(
        id: 'ferien',
        type: CalendarEntryType.breakType,
        startTime: DateTime(2026, 7, 11),
      );
      final probe = _event(
        id: 'probe',
        type: CalendarEntryType.choir,
        startTime: DateTime(2026, 7, 11, 15),
      );
      final result = hideCalendarEntriesOnTripDays([
        trip(),
        holiday,
        probe,
        lessonAt(11),
      ]);
      expect(ids(result), ['trip', 'ferien', 'probe']);
    });

    test('Nutzer, der die Reise nicht sieht, behält Stundenplan', () {
      final filters = calendarFiltersStateFromProfileFields(
        choir: 'Giehl',
        voice: 'Bass',
        className: '10',
      );
      final entries = [
        trip(choirs: [BackendChoir.dkm]),
        lessonAt(11),
        mealAt(11),
      ];
      final result = applyCalendarDisplayFilters(
        entries: entries,
        filters: filters,
        hideUnknownWhenFilterActive: true,
        forEventList: true,
      );
      expect(ids(result), ['lesson-11', 'meal-11']);
    });

    test('Nutzer, der die Reise sieht, verliert Stundenplan am Reisetag', () {
      final filters = calendarFiltersStateFromProfileFields(
        choir: 'Giehl',
        voice: 'Bass',
        className: '10',
      );
      final entries = [
        trip(choirs: [BackendChoir.dkm, BackendChoir.giehl]),
        lessonAt(11),
        mealAt(11),
        lessonAt(13),
      ];
      final result = applyCalendarDisplayFilters(
        entries: entries,
        filters: filters,
        hideUnknownWhenFilterActive: true,
        forEventList: true,
      );
      expect(ids(result), ['trip', 'lesson-13']);
    });
  });

  group('Mahlzeiten für einen Chor (Konzerttage)', () {
    CalendarEntry meal(
      String id,
      int hour,
      int minute, {
      List<BackendChoir> choirs = const [],
      BackendDiet diet = BackendDiet.noRestriction,
    }) {
      final start = DateTime(2025, 12, 12, hour, minute);
      return CalendarEntry(
        id: id,
        eventName: id,
        startTime: start,
        endTime: start.add(const Duration(minutes: 30)),
        accentColor: Colors.green,
        type: CalendarEntryType.meal,
        choirs: choirs,
        diet: diet,
      );
    }

    final houseLunch = meal(
      'haus-mittag',
      12,
      50,
      diet: BackendDiet.vegetarian,
    );
    final houseDinner = meal('haus-abend', 17, 15);
    final houseDinnerVeg = meal(
      'haus-abend-veg',
      17,
      15,
      diet: BackendDiet.vegetarian,
    );
    final concertLunch = meal(
      'konzert-mittag',
      12,
      5,
      choirs: [BackendChoir.giehl],
      diet: BackendDiet.vegetarian,
    );
    final concertDinner = meal(
      'konzert-abend',
      17,
      0,
      choirs: [BackendChoir.giehl],
      diet: BackendDiet.unknown,
    );
    final all = [
      houseLunch,
      houseDinner,
      houseDinnerVeg,
      concertLunch,
      concertDinner,
    ];

    List<String> visibleFor(String choir) => applyCalendarDisplayFilters(
      entries: all,
      filters: calendarFiltersStateFromProfileFields(
        choir: choir,
        voice: 'Tenor',
        className: '11a',
      ),
      hideUnknownWhenFilterActive: true,
      forEventList: true,
    ).map((e) => e.id).toList();

    test('Konzertbesetzung sieht nur die Mahlzeiten ihres Chors', () {
      expect(visibleFor('Giehl'), ['konzert-mittag', 'konzert-abend']);
    });

    test('andere Chöre sehen das Hausessen', () {
      expect(visibleFor('DKM'), [
        'haus-mittag',
        'haus-abend',
        'haus-abend-veg',
      ]);
    });

    test('Chor-Mahlzeit und Hausessen sind keine Alternativen', () {
      expect(mealDietSlotKey(concertLunch), isNot(mealDietSlotKey(houseLunch)));
    });
  });
}
