import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/event_schedules_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_images_preference_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_pager_nudge_provider.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/types/meal_bottom_modal.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/meal_diet_badge.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/meal_diet_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _longDescription =
    'Gegrillte Zucchini aus regionalem Anbau mit Kräuterquark, dazu '
    'knusprige Kartoffelkroketten, ein kleiner Beilagensalat mit '
    'Joghurtdressing und als Nachtisch Vanillepudding mit Kirschen. '
    'Allergene: Milch, Ei, Gluten, Sellerie und Senf.';

CalendarEntry _meal(
  String id,
  String name,
  String? dietRaw, {
  int hour = 12,
  String? description,
}) => CalendarEntry(
  id: id,
  eventName: name,
  description: description,
  startTime: DateTime(2026, 7, 11, hour, 30),
  endTime: DateTime(2026, 7, 11, hour + 1),
  accentColor: Colors.orange,
  type: CalendarEntryType.meal,
  diet: BackendDietCodec.fromBackend(dietRaw),
  dietKind: MealDietKindCodec.fromBackend(dietRaw),
);

class _FakeFilters extends CalendarFiltersNotifier {
  _FakeFilters(this._diets);
  final List<String> _diets;

  @override
  CalendarFiltersState build() => CalendarFiltersState(diets: _diets);
}

class _FixedNudge extends MealPagerNudgeNotifier {
  _FixedNudge(this._pending);
  final bool _pending;

  @override
  Future<bool> build() async => _pending;

  @override
  Future<void> markDone() async => state = const AsyncData(false);
}

final _schnitzel = _meal(
  'r',
  'Jägerschnitzel mit Kartoffelkroketten',
  'Mit Fleisch',
);
final _zucchini = _meal(
  'v',
  'Gegrillte Zucchini mit Kartoffelkroketten',
  'Vegetarisch',
  description: _longDescription,
);

Future<void> _pump(
  WidgetTester tester, {
  required CalendarEntry entry,
  required List<CalendarEntry> dayEntries,
  List<String> diets = const [],
  ThemeData? theme,
  double textScale = 1,
  bool nudge = false,
  bool disableAnimations = false,
  double height = 800,
  ValueChanged<String>? onVisible,
}) {
  return tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        showMealImagesProvider.overrideWithValue(false),
        mealPagerNudgePendingProvider.overrideWith(() => _FixedNudge(nudge)),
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
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: disableAnimations,
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: 390,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: height),
                child: MealBottomModal(
                  entry: entry,
                  onVisibleEntryIdChanged: onVisible,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Sichtbarer (antippbarer) Text; Nachbarseiten sind gebaut, aber nicht
/// sichtbar.
Finder _visible(String text) => find.textContaining(text).hitTestable();

final _thumb = find.byKey(const ValueKey('meal-diet-pill-thumb'));

double _thumbOffset(WidgetTester tester) =>
    tester.getTopLeft(_thumb).dx -
    tester.getTopLeft(find.byType(MealDietPill)).dx;

double _thumbAt(int index) =>
    kMealDietPillInset + index * kMealDietPillSegmentWidth;

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Foto-Badge je Diät', () {
    const cases = {
      'Vegetarisch': 'Vegetarisch',
      'Vegan': 'Vegan',
      'Mit Fleisch': 'Mit Fleisch',
      'Mit Fisch': 'Mit Fisch',
    };
    for (final MapEntry(key: raw, value: label) in cases.entries) {
      testWidgets('$raw zeigt „$label“ mit Symbol', (tester) async {
        final meal = _meal('m', 'Tagesgericht', raw);
        await _pump(tester, entry: meal, dayEntries: [meal]);
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(MealDietBadge),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(MealDietBadge),
            matching: find.byType(Icon),
          ),
          findsOneWidget,
        );
      });
    }

    for (final raw in ['Keine Einschränkung', null]) {
      testWidgets('$raw zeigt kein Badge', (tester) async {
        final meal = _meal('m', 'Tagesgericht', raw);
        await _pump(tester, entry: meal, dayEntries: [meal]);
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(MealDietBadge),
            matching: find.byType(Text),
          ),
          findsNothing,
        );
      });
    }

    testWidgets('kein Ortstext und kein „nicht vegetarisch“', (tester) async {
      final meal = CalendarEntry(
        id: 'm',
        eventName: 'Tagesgericht',
        location: 'Speisesaal',
        startTime: DateTime(2026, 7, 11, 12, 30),
        endTime: DateTime(2026, 7, 11, 13),
        accentColor: Colors.orange,
        type: CalendarEntryType.meal,
        diet: BackendDiet.noRestriction,
      );
      await _pump(tester, entry: meal, dayEntries: [meal, _zucchini]);
      await tester.pump();
      expect(find.textContaining('Speisesaal'), findsNothing);
      expect(find.textContaining('nicht vegetarisch'), findsNothing);
    });
  });

  group('Schiebepille', () {
    testWidgets('Startseite nach Einstellung, Thumb auf ihrer Position', (
      tester,
    ) async {
      // Angetippt: Schnitzel; Einstellung vegetarisch → Zucchini zuerst.
      await _pump(
        tester,
        entry: _schnitzel,
        dayEntries: [_schnitzel, _zucchini],
        diets: const ['vegetarisch'],
      );
      await tester.pump();
      expect(_visible('Gegrillte Zucchini'), findsOneWidget);
      expect(_visible('Jägerschnitzel'), findsNothing);
      expect(_thumbOffset(tester), moreOrLessEquals(_thumbAt(0)));
    });

    testWidgets('ohne Einstellung: angetippte Karte ist Startseite', (
      tester,
    ) async {
      await _pump(
        tester,
        entry: _schnitzel,
        dayEntries: [_schnitzel, _zucchini],
      );
      await tester.pump();
      expect(_visible('Jägerschnitzel'), findsOneWidget);
      expect(_thumbOffset(tester), moreOrLessEquals(_thumbAt(1)));
    });

    testWidgets('Thumb folgt dem Wischen stufenlos, Antippen wechselt', (
      tester,
    ) async {
      final visible = <String>[];
      await _pump(
        tester,
        entry: _zucchini,
        dayEntries: [_schnitzel, _zucchini],
        onVisible: visible.add,
      );
      await tester.pump();
      expect(_thumbOffset(tester), moreOrLessEquals(_thumbAt(0)));

      // Halb gewischt: Thumb steht dazwischen, Seite noch nicht gewechselt.
      final gesture = await tester.startGesture(
        tester.getCenter(find.textContaining('Gegrillte Zucchini')),
      );
      await gesture.moveBy(const Offset(-20, 0));
      await gesture.moveBy(const Offset(-120, 0));
      await tester.pump();
      final mid = _thumbOffset(tester);
      expect(mid, greaterThan(_thumbAt(0) + 5));
      expect(mid, lessThan(_thumbAt(1) - 5));
      await gesture.moveBy(const Offset(-160, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_visible('Jägerschnitzel'), findsOneWidget);
      expect(_thumbOffset(tester), moreOrLessEquals(_thumbAt(1)));
      expect(visible.last, 'r');

      await tester.tapAt(
        tester.getTopLeft(find.byType(MealDietPill)) +
            Offset(_thumbAt(0) + 20, kMealDietPillHeight / 2),
      );
      await tester.pumpAndSettle();
      expect(_visible('Gegrillte Zucchini'), findsOneWidget);
      expect(_thumbOffset(tester), moreOrLessEquals(_thumbAt(0)));
      expect(visible.last, 'v');
    });

    testWidgets('Pille nur mit Symbolen, Semantik nennt Diät und Gericht', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        entry: _zucchini,
        dayEntries: [_schnitzel, _zucchini],
      );
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(MealDietPill),
          matching: find.byType(Text),
        ),
        findsNothing,
      );
      expect(
        find.semantics.byLabel(
          'Vegetarisch: Gegrillte Zucchini mit Kartoffelkroketten',
        ),
        findsOneWidget,
      );
      expect(
        find.semantics.byLabel(
          'Mit Fleisch: Jägerschnitzel mit Kartoffelkroketten',
        ),
        findsOneWidget,
      );
      // Nur die aktive Seite ist für Bedienungshilfen sichtbar.
      expect(find.semantics.byLabel(RegExp('^Jägerschnitzel')), findsNothing);
      semantics.dispose();
    });

    testWidgets('eine Alternative: keine Pille', (tester) async {
      await _pump(tester, entry: _schnitzel, dayEntries: [_schnitzel]);
      await tester.pump();
      expect(find.byType(MealDietPill), findsNothing);
      expect(_visible('Jägerschnitzel'), findsOneWidget);
    });

    testWidgets('Anstupser wischt kurz an und federt zurück', (tester) async {
      await _pump(
        tester,
        entry: _zucchini,
        dayEntries: [_schnitzel, _zucchini],
        nudge: true,
      );
      await tester.pump();
      final start = tester.getTopLeft(find.textContaining('Gegrillte')).dx;
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump(const Duration(milliseconds: 260));
      final peak = tester.getTopLeft(find.textContaining('Gegrillte')).dx;
      expect(
        start - peak,
        moreOrLessEquals(kMealPagerNudgeDistance, epsilon: 1),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.textContaining('Gegrillte')).dx,
        moreOrLessEquals(start),
      );
    });

    testWidgets('kein Anstupser bei reduzierter Bewegung', (tester) async {
      await _pump(
        tester,
        entry: _zucchini,
        dayEntries: [_schnitzel, _zucchini],
        nudge: true,
        disableAnimations: true,
      );
      await tester.pump();
      final start = tester.getTopLeft(find.textContaining('Gegrillte')).dx;
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        tester.getTopLeft(find.textContaining('Gegrillte')).dx,
        moreOrLessEquals(start),
      );
      await tester.pumpAndSettle();
    });
  });

  group('Modal ohne Scrollen', () {
    testWidgets('kein Scrollable im Modal', (tester) async {
      await _pump(
        tester,
        entry: _zucchini,
        dayEntries: [_schnitzel, _zucchini],
      );
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(MealBottomModal),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
      );

      await _pump(tester, entry: _schnitzel, dayEntries: [_schnitzel]);
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(MealBottomModal),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
      );
    });

    testWidgets('„Mehr anzeigen“ nur bei Überlänge', (tester) async {
      final short = _meal(
        's',
        'Kaiserschmarrn',
        'Vegetarisch',
        description: 'Mit Apfelmus.',
      );
      await _pump(tester, entry: short, dayEntries: [short]);
      await tester.pump();
      expect(
        find.textContaining('Mehr anzeigen', findRichText: true),
        findsNothing,
      );

      await _pump(tester, entry: _zucchini, dayEntries: [_zucchini]);
      await tester.pump();
      final more = find.textContaining('Mehr anzeigen', findRichText: true);
      expect(more, findsOneWidget);
    });

    testWidgets('Ausklappen lässt das Modal wachsen', (tester) async {
      await _pump(tester, entry: _zucchini, dayEntries: [_zucchini]);
      await tester.pump();
      final before = tester.getSize(find.byType(MealBottomModal)).height;
      await tester.tapOnText(find.textRange.ofSubstring('Mehr anzeigen'));
      await tester.pumpAndSettle();
      final after = tester.getSize(find.byType(MealBottomModal)).height;
      expect(after, greaterThan(before));
    });

    for (final dark in [false, true]) {
      testWidgets(
        'textScaler 2.0 ohne Überlauf (${dark ? 'dunkel' : 'hell'})',
        (tester) async {
          await _pump(
            tester,
            entry: _zucchini,
            dayEntries: [_schnitzel, _zucchini],
            theme: dark ? AppTheme.dark : AppTheme.light,
            textScale: 2,
            height: 560,
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.byType(MealDietPill), findsOneWidget);
          expect(
            tester.getBottomLeft(find.byType(MealDietPill)).dy,
            lessThanOrEqualTo(tester.getBottomLeft(find.byType(Scaffold)).dy),
          );
        },
      );
    }

    testWidgets('große Schrift: erst kleineres Foto, dann weniger Zeilen', (
      tester,
    ) async {
      late MealPagePlan roomy;
      late MealPagePlan tight;
      late MealPagePlan veryTight;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Builder(
              builder: (context) {
                MealPagePlan plan(double h) => planMealPage(
                  context: context,
                  entry: _zucchini,
                  width: 390,
                  maxHeight: h,
                  showImage: true,
                );
                roomy = plan(2000);
                tight = plan(560);
                veryTight = plan(380);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(roomy.photoHeight, kMealPhotoHeight);
      expect(roomy.descriptionLines, kMealDescriptionMaxLines);
      expect(tight.photoHeight, lessThan(kMealPhotoHeight));
      expect(tight.photoHeight, greaterThanOrEqualTo(kMealPhotoMinHeight));
      expect(veryTight.photoHeight, kMealPhotoMinHeight);
      expect(veryTight.descriptionLines, lessThan(kMealDescriptionMaxLines));
    });
  });
}
