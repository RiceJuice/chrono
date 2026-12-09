import 'dart:async';

import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/event_editor/presentation/providers/is_admin_provider.dart';
import 'package:chronoapp/features/calendar/event_editor/presentation/widgets/admin_edit_button.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/event_schedules_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/meal_images_preference_provider.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/base_bottom_modal.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/meal_diet_pill.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/widgets/meal_pager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

CalendarEntry _meal(String id, String name, BackendDiet diet) => CalendarEntry(
  id: id,
  eventName: name,
  startTime: DateTime(2026, 7, 11, 12, 30),
  endTime: DateTime(2026, 7, 11, 13, 30),
  accentColor: Colors.orange,
  type: CalendarEntryType.meal,
  diet: diet,
);

class _FakeDay extends CalendarEntriesForDay {
  _FakeDay(this.entries);
  final List<CalendarEntry> entries;

  @override
  Stream<List<CalendarEntry>> build(DateTime day) => Stream.value(entries);
}

final _schnitzel = _meal('r', 'Jägerschnitzel', BackendDiet.noRestriction);
final _zucchini = _meal('v', 'Gegrillte Zucchini', BackendDiet.vegetarian);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late StreamController<List<CalendarEntry>> dayEntries;

  setUp(() => dayEntries = StreamController<List<CalendarEntry>>.broadcast());
  tearDown(() => dayEntries.close());

  Future<void> pump(
    WidgetTester tester,
    CalendarEntry entry,
    List<CalendarEntry> initial,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          showMealImagesProvider.overrideWithValue(false),
          isAdminProvider.overrideWithValue(true),
          calendarEntriesForDayProvider.overrideWith2(
            (day) => _FakeDay([entry]),
          ),
          calendarAllEntriesProvider.overrideWith(
            (ref) => Stream.value([entry]),
          ),
          calendarEntriesInLocalRangeProvider.overrideWith((ref, range) async* {
            yield initial;
            yield* dayEntries.stream;
          }),
          eventSchedulesForEntryProvider.overrideWith(
            (ref, id) => Stream.value(const []),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: BaseBottomModal(entry: entry),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Color? sheetColor(WidgetTester tester) {
    final box = tester.widget<ColoredBox>(
      find
          .descendant(
            of: find.byType(BaseBottomModal),
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    return box.color;
  }

  int segments() => find
      .descendant(of: find.byType(MealDietPill), matching: find.byType(Icon))
      .evaluate()
      .length;

  String adminEntryId(WidgetTester tester) =>
      tester.widget<AdminEditButton>(find.byType(AdminEditButton)).entry.id;

  testWidgets('eine Alternative: einfache Ansicht ohne Umschalter', (
    tester,
  ) async {
    await pump(tester, _schnitzel, [_schnitzel]);
    expect(segments(), 1);
    expect(find.text('Jägerschnitzel'), findsOneWidget);
    expect(sheetColor(tester), AppTheme.light.colorScheme.surface);
    expect(adminEntryId(tester), 'r');
  });

  testWidgets('zwei Alternativen: Pille und Seiten auf normalem Grund, '
      'Sheet so hoch wie der Inhalt', (tester) async {
    await pump(tester, _zucchini, [_schnitzel, _zucchini]);
    expect(find.byType(MealPager), findsOneWidget);
    expect(find.byType(MealDietPill), findsOneWidget);
    expect(find.byType(Scrollable), findsNothing);
    expect(sheetColor(tester), AppTheme.light.colorScheme.surface);
    final modal = tester.getRect(find.byType(BaseBottomModal));
    final pill = tester.getRect(find.byType(MealDietPill));
    // Mindesthöhe 60 % des Displays, Pille knapp über der Home-Leiste.
    expect(modal.height, greaterThanOrEqualTo(600 * 0.6));
    expect(modal.bottom - pill.bottom, lessThan(20));
  });

  testWidgets('Bearbeiten sitzt oben rechts und folgt der '
      'sichtbaren Seite; nach Wegfall der Alternative zurück auf die '
      'angetippte', (tester) async {
    await pump(tester, _zucchini, [_schnitzel, _zucchini]);
    expect(adminEntryId(tester), 'v');
    final button = tester.getRect(find.byType(AdminEditButton));
    final modal = tester.getRect(find.byType(BaseBottomModal));
    expect(button.top - modal.top, 6);
    expect(modal.right - button.right, 6);

    await tester.fling(find.byType(MealPager), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(adminEntryId(tester), 'r');
    expect(tester.getRect(find.byType(AdminEditButton)), button);

    // Antippen der Pille blättert zurück.
    await tester.tapAt(
      tester.getTopLeft(find.byType(MealDietPill)) +
          const Offset(
            kMealDietPillInset + kMealDietPillSegmentWidth / 2,
            kMealDietPillHeight / 2,
          ),
    );
    await tester.pumpAndSettle();
    expect(adminEntryId(tester), 'v');

    dayEntries.add([_zucchini]);
    await tester.pumpAndSettle();
    expect(segments(), 1);
    expect(adminEntryId(tester), 'v');
  });
}
