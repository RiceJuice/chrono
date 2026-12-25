import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_meal_diet_filter.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_images_preference_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_vegetarian_status_provider.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/meal_card.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_meal_diet_tag.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/meal_diet_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEntry _meal(String id, BackendDiet diet, {int hour = 12}) =>
    CalendarEntry(
      id: id,
      eventName: 'Gericht $id',
      startTime: DateTime(2026, 12, 14, hour, 30),
      endTime: DateTime(2026, 12, 14, hour + 1),
      accentColor: Colors.orange,
      type: CalendarEntryType.meal,
      diet: diet,
    );

void main() {
  group('resolveMealVegetarianStatus', () {
    final veggie = _meal('v', BackendDiet.vegetarian);
    final regular = _meal('r', BackendDiet.noRestriction);
    final dinnerRegular = _meal('d', BackendDiet.noRestriction, hour: 18);
    final unknown = _meal('u', BackendDiet.unknown);
    final slots = collectMealSlotsWithDietAlternatives([
      veggie,
      regular,
      dinnerRegular,
      unknown,
    ]);

    test('vegetarisch ist immer vegetarisch', () {
      expect(
        resolveMealVegetarianStatus(veggie, slotsWithAlternatives: const {}),
        MealVegetarianStatus.vegetarian,
      );
    });

    test('Fleisch und Fisch sind auch ohne Alternative nicht vegetarisch', () {
      for (final diet in [BackendDiet.withMeat, BackendDiet.withFish]) {
        expect(
          resolveMealVegetarianStatus(
            _meal('x', diet),
            slotsWithAlternatives: const {},
          ),
          MealVegetarianStatus.notVegetarian,
        );
      }
    });

    test('keine Einschränkung neben vegetarischer Alternative', () {
      expect(
        resolveMealVegetarianStatus(regular, slotsWithAlternatives: slots),
        MealVegetarianStatus.notVegetarian,
      );
    });

    test('keine Einschränkung ohne Alternative: keine Aussage', () {
      expect(
        resolveMealVegetarianStatus(
          dinnerRegular,
          slotsWithAlternatives: slots,
        ),
        MealVegetarianStatus.unknown,
      );
    });

    test('unbekannt bleibt ohne Aussage', () {
      expect(
        resolveMealVegetarianStatus(unknown, slotsWithAlternatives: slots),
        MealVegetarianStatus.unknown,
      );
    });
  });

  group('MealCard zeigt die Ernährung', () {
    Future<void> pump(
      WidgetTester tester,
      CalendarEntry entry,
      Set<MealDietSlotKey> slots,
    ) {
      return tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            showMealImagesProvider.overrideWithValue(false),
            mealSlotsWithDietAlternativesOnDayProvider.overrideWith(
              (ref, day) => slots,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: SizedBox(width: 360, child: MealCard(entry: entry)),
            ),
          ),
        ),
      );
    }

    testWidgets('vegetarisch als Blatt-Symbol ohne Text', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, _meal('v', BackendDiet.vegetarian), const {});
      expect(find.text('vegetarisch'), findsNothing);
      expect(find.byIcon(Icons.eco), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'(^|\s)vegetarisch')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('nicht vegetarisch nur neben einer Alternative', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final regular = _meal('r', BackendDiet.noRestriction);
      await pump(tester, regular, {mealDietSlotKey(regular)});
      expect(
        find.bySemanticsLabel(RegExp('nicht vegetarisch')),
        findsOneWidget,
      );
      expect(find.byType(MealDietIcon), findsOneWidget);
      expect(find.byIcon(Icons.eco), findsNothing);

      await pump(tester, regular, const {});
      expect(find.byType(MealDietIcon), findsNothing);
      semantics.dispose();
    });
  });

  testWidgets('Fischgericht zeigt das Fischsymbol', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CalendarMealDietTag(
          status: MealVegetarianStatus.notVegetarian,
          dietKind: MealDietKind.fish,
        ),
      ),
    );
    expect(find.byIcon(Icons.set_meal), findsOneWidget);
    expect(find.byTooltip('Mit Fisch'), findsOneWidget);
  });
}
