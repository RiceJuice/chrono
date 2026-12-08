import 'dart:async';

import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/core/widgets/chrono_segmented_switcher.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/event_schedules_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_images_preference_provider.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/types/meal_bottom_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

CalendarEntry _meal(
  String id,
  String name,
  BackendDiet diet, {
  int hour = 12,
}) => CalendarEntry(
  id: id,
  eventName: name,
  startTime: DateTime(2026, 7, 11, hour, 30),
  endTime: DateTime(2026, 7, 11, hour + 1),
  accentColor: Colors.orange,
  type: CalendarEntryType.meal,
  diet: diet,
);

class _FakeFilters extends CalendarFiltersNotifier {
  _FakeFilters(this._diets);
  final List<String> _diets;

  @override
  CalendarFiltersState build() => CalendarFiltersState(diets: _diets);
}

final _schnitzel = _meal(
  'r',
  'Jägerschnitzel mit Kartoffelkroketten',
  BackendDiet.noRestriction,
);
final _zucchini = _meal(
  'v',
  'Gegrillte Zucchini mit Kartoffelkroketten',
  BackendDiet.vegetarian,
);

Future<void> _pump(
  WidgetTester tester, {
  required CalendarEntry entry,
  required List<CalendarEntry> dayEntries,
  required List<String> diets,
  ThemeData? theme,
  double textScale = 1,
}) {
  return tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        showMealImagesProvider.overrideWithValue(false),
        calendarFiltersProvider.overrideWith(() => _FakeFilters(diets)),
        calendarEntriesInLocalRangeProvider.overrideWith(
          (ref, range) => Stream.value(dayEntries),
        ),
        eventSchedulesForEntryProvider.overrideWith(
          (ref, id) => Stream.value(const []),
        ),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 600,
            child: MealBottomModal(entry: entry),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final switcher = find.byType(ChronoSegmentedSwitcher);

  double left(WidgetTester tester, String text) =>
      tester.getTopLeft(find.textContaining(text)).dx;

  testWidgets('zwei Alternativen: Umschalter, Startseite nach Einstellung, '
      'volle Seiten ohne Vorschau', (tester) async {
    await _pump(
      tester,
      entry: _zucchini,
      dayEntries: [_schnitzel, _zucchini],
      diets: const ['vegetarisch'],
    );
    await tester.pump();

    expect(switcher, findsOneWidget);
    expect(find.text('Klassisch'), findsOneWidget);
    expect(find.text('Vegetarisch'), findsOneWidget);
    // Keine Vorschau: nur die aktive Seite ist im Baum.
    expect(find.textContaining('Gegrillte Zucchini'), findsOneWidget);
    expect(find.textContaining('Jägerschnitzel'), findsNothing);
    expect(find.text('vegetarisch'), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.textContaining('Jägerschnitzel'), findsOneWidget);
    expect(find.textContaining('Gegrillte Zucchini'), findsNothing);
    expect(find.text('nicht vegetarisch'), findsOneWidget);
  });

  testWidgets('Umschalter liegt je Seite im PageView (ganze Seite wischt)', (
    tester,
  ) async {
    await _pump(
      tester,
      entry: _zucchini,
      dayEntries: [_schnitzel, _zucchini],
      diets: const ['vegetarisch'],
    );
    await tester.pump();

    expect(
      find.descendant(of: find.byType(PageView), matching: switcher),
      findsOneWidget,
    );
  });

  testWidgets('Antippen des Umschalters blättert, Wischen folgt dem '
      'Umschalter', (tester) async {
    final visible = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          showMealImagesProvider.overrideWithValue(false),
          calendarFiltersProvider.overrideWith(() => _FakeFilters(const [])),
          calendarEntriesInLocalRangeProvider.overrideWith(
            (ref, range) => Stream.value([_schnitzel, _zucchini]),
          ),
          eventSchedulesForEntryProvider.overrideWith(
            (ref, id) => Stream.value(const []),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SizedBox(
              width: 390,
              height: 600,
              child: MealBottomModal(
                entry: _schnitzel,
                onVisibleEntryIdChanged: visible.add,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    // Zucchini (vegetarisch) steht vor Schnitzel; Start: Schnitzel.
    expect(find.textContaining('Jägerschnitzel'), findsOneWidget);

    await tester.tap(find.text('Vegetarisch'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Gegrillte Zucchini'), findsOneWidget);
    expect(visible.last, 'v');

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.textContaining('Jägerschnitzel'), findsOneWidget);
    expect(visible.last, 'r');
  });

  testWidgets('Einstellung leer: angetippte Karte ist die Startseite', (
    tester,
  ) async {
    await _pump(
      tester,
      entry: _schnitzel,
      dayEntries: [_schnitzel, _zucchini],
      diets: const [],
    );
    await tester.pump();
    expect(find.textContaining('Jägerschnitzel'), findsOneWidget);
    expect(find.textContaining('Gegrillte Zucchini'), findsNothing);
    expect(left(tester, 'Jägerschnitzel'), lessThan(100));
  });

  testWidgets('Semantik: Umschalter nennt das Gericht, nur aktive Seite', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      entry: _zucchini,
      dayEntries: [_schnitzel, _zucchini],
      diets: const ['vegetarisch'],
    );
    await tester.pump();
    expect(
      find.semantics.byLabel(
        'Vegetarisch: Gegrillte Zucchini mit Kartoffelkroketten',
      ),
      findsOneWidget,
    );
    expect(
      find.semantics.byLabel(
        'Klassisch: Jägerschnitzel mit Kartoffelkroketten',
      ),
      findsOneWidget,
    );
    expect(find.semantics.byLabel(RegExp('^Jägerschnitzel')), findsNothing);
    semantics.dispose();
  });

  test('wiederholte Bezeichnungen werden nummeriert', () {
    final labels = mealAlternativeLabels([
      _schnitzel,
      _meal('r2', 'Kasspatzen', BackendDiet.noRestriction),
      _zucchini,
      _meal('u', 'Salat', BackendDiet.unknown),
    ]);
    expect(labels, ['Klassisch 1', 'Klassisch 2', 'Vegetarisch', 'Gericht']);
  });

  testWidgets('Einstellung keine Einschränkung: Schnitzel zuerst', (
    tester,
  ) async {
    await _pump(
      tester,
      entry: _schnitzel,
      dayEntries: [_zucchini, _schnitzel],
      diets: const ['keine einschränkung'],
    );
    await tester.pump();
    expect(find.textContaining('Jägerschnitzel'), findsOneWidget);
    expect(find.textContaining('Gegrillte Zucchini'), findsNothing);
  });

  testWidgets('eine Alternative: kein Umschalter, einfache Ansicht', (
    tester,
  ) async {
    await _pump(
      tester,
      entry: _schnitzel,
      dayEntries: [_schnitzel],
      diets: const ['vegetarisch'],
    );
    await tester.pump();
    expect(switcher, findsNothing);
    expect(find.byType(PageView), findsNothing);
    expect(find.textContaining('Jägerschnitzel'), findsOneWidget);
  });

  testWidgets('unbekannte Ernährung zählt nicht als Alternative', (
    tester,
  ) async {
    final unknown = _meal('u', 'Salatbuffet', BackendDiet.unknown);
    await _pump(
      tester,
      entry: _schnitzel,
      dayEntries: [_schnitzel, unknown],
      diets: const [],
    );
    await tester.pump();
    expect(switcher, findsNothing);
  });

  testWidgets('dunkel und große Schrift ohne Überlauf', (tester) async {
    await _pump(
      tester,
      entry: _zucchini,
      dayEntries: [_schnitzel, _zucchini],
      diets: const ['vegetarisch'],
      theme: AppTheme.dark,
      textScale: 2,
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(switcher, findsOneWidget);
  });
}
