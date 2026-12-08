import 'dart:async';

import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/app_theme.dart';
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

  Finder dot(int i) => find.byKey(ValueKey('chrono_page_dot_$i'));
  final carouselDots = find.byKey(const ValueKey('chrono_page_carousel_dots'));

  testWidgets('zwei Alternativen: zwei Punkte, Startseite nach Einstellung, '
      'Vorschau der anderen', (tester) async {
    await _pump(
      tester,
      entry: _zucchini,
      dayEntries: [_schnitzel, _zucchini],
      diets: const ['vegetarisch'],
    );
    await tester.pump();

    expect(carouselDots, findsOneWidget);
    expect(dot(0), findsOneWidget);
    expect(dot(1), findsOneWidget);
    expect(dot(2), findsNothing);
    expect(tester.getSize(dot(0)).width, 24);
    expect(tester.getSize(dot(1)).width, 12);
    // Vorschau: die andere Alternative ist schon im Baum und angeschnitten.
    expect(find.textContaining('Gegrillte Zucchini'), findsOneWidget);
    expect(find.textContaining('Jägerschnitzel'), findsOneWidget);
    final zucchiniLeft = tester
        .getTopLeft(find.textContaining('Gegrillte Zucchini'))
        .dx;
    final schnitzelLeft = tester
        .getTopLeft(find.textContaining('Jägerschnitzel'))
        .dx;
    expect(zucchiniLeft, lessThan(100));
    expect(schnitzelLeft, greaterThan(300));
    expect(find.text('vegetarisch'), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.textContaining('Jägerschnitzel')).dx,
      lessThan(100),
    );
    expect(find.text('nicht vegetarisch'), findsOneWidget);
  });

  testWidgets('Einstellung leer: angetippte Karte ist die Startseite', (
    tester,
  ) async {
    // Stabile Reihenfolge: Zucchini (vegetarisch) vor Schnitzel. Angetippt
    // wird das Schnitzel, also ist die zweite Seite die Startseite.
    await _pump(
      tester,
      entry: _schnitzel,
      dayEntries: [_schnitzel, _zucchini],
      diets: const [],
    );
    await tester.pump();
    expect(tester.getSize(dot(1)).width, 24);
    expect(
      tester.getTopLeft(find.textContaining('Jägerschnitzel')).dx,
      lessThan(100),
    );
  });

  testWidgets('Semantik: sprechende Seitenbezeichnung, nur aktive Seite', (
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
    final pageValue = find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.value == 'Vegetarisch, 1 von 2',
    );
    expect(pageValue, findsOneWidget);
    expect(find.semantics.byLabel(RegExp('Gegrillte Zucchini')), findsWidgets);
    expect(find.semantics.byLabel(RegExp('Jägerschnitzel')), findsNothing);

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            w.properties.value == 'Ohne Einschränkung, 2 von 2',
      ),
      findsOneWidget,
    );
    expect(find.semantics.byLabel(RegExp('Gegrillte Zucchini')), findsNothing);
    semantics.dispose();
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
    expect(
      tester.getTopLeft(find.textContaining('Jägerschnitzel')).dx,
      lessThan(100),
    );
  });

  testWidgets('eine Alternative: keine Punkte, einfache Ansicht', (
    tester,
  ) async {
    await _pump(
      tester,
      entry: _schnitzel,
      dayEntries: [_schnitzel],
      diets: const ['vegetarisch'],
    );
    await tester.pump();
    expect(carouselDots, findsNothing);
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
    expect(carouselDots, findsNothing);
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
    expect(carouselDots, findsOneWidget);
  });
}
