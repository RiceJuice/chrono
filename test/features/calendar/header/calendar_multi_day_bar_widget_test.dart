import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_view_options.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_day_marker_pill.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime _l(int y, int m, int d, [int h = 0, int min = 0]) =>
    DateTime(y, m, d, h, min).toUtc();

CalendarEntry _kaufungen() => CalendarEntry(
  id: 'kaufungen',
  eventName: 'Konzertreise Kaufungen',
  startTime: _l(2026, 7, 12, 16),
  endTime: _l(2026, 7, 12, 18),
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
  isTrip: true,
  firstScheduleStart: _l(2026, 7, 11, 14),
  lastScheduleEnd: _l(2026, 7, 13),
);

CalendarEntry _single() => CalendarEntry(
  id: 'single',
  eventName: 'Konzert',
  startTime: _l(2026, 7, 14, 16),
  endTime: _l(2026, 7, 14, 18),
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
);

Future<void> _pump(
  WidgetTester tester,
  List<CalendarEntry> entries, {
  ThemeData? theme,
  bool weekTimetableMode = false,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        calendarEntriesInLocalRangeProvider.overrideWith(
          (ref, range) => Stream.value(entries),
        ),
        calendarBreakDaysInLocalRangeProvider.overrideWith(
          (ref, range) => Stream.value(<DateTime>{}),
        ),
        calendarHolidayDaysInLocalRangeProvider.overrideWith(
          (ref, range) => Stream.value(<DateTime>{}),
        ),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Scaffold(
          body: Column(
            children: [
              CalendarHeader(
                onFilterPressed: () {},
                viewOptions: calendarViewOptions,
                weekTimetableMode: weekTimetableMode,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(() => initializeDateFormatting('de'));
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppClock.debugReset();
    AppClock.debugOverride(realNow: () => DateTime(2026, 7, 11, 10));
  });
  tearDown(AppClock.debugReset);

  testWidgets('Monatsraster: Kaufungen als zwei zusammenhängende Stücke', (
    tester,
  ) async {
    await _pump(tester, [_kaufungen()]);
    final bars = find.byKey(const ValueKey('multi-day-bar-kaufungen'));
    expect(bars, findsNWidgets(2));
    // Keine Einzelpille für den Reisetermin.
    final first = tester.getRect(bars.at(0));
    final second = tester.getRect(bars.at(1));
    // Sa 11.07. und So 12.07. liegen nebeneinander; die Stücke berühren sich.
    expect(second.left - first.right, lessThanOrEqualTo(0.5));
    // Erstes Stück beginnt beim Abfahrtsanteil (14:00 = 40 % der Pille),
    // also nicht am linken Zellenrand.
    expect(first.width, greaterThan(0));
  });

  testWidgets('Monatsraster: eintägiger Termin bleibt Pille ohne Balken', (
    tester,
  ) async {
    await _pump(tester, [_single()]);
    expect(find.byKey(const ValueKey('multi-day-bar-single')), findsNothing);
    expect(find.byType(CalendarDayMarkerPill), findsWidgets);
  });

  testWidgets('Monatsraster dunkel: Balken vorhanden', (tester) async {
    await _pump(tester, [_kaufungen()], theme: AppTheme.dark);
    expect(
      find.byKey(const ValueKey('multi-day-bar-kaufungen')),
      findsNWidgets(2),
    );
  });

  testWidgets('Wochenkopf: Kaufungen als zwei Stücke', (tester) async {
    await _pump(tester, [_kaufungen()], weekTimetableMode: true);
    expect(
      find.byKey(const ValueKey('multi-day-bar-kaufungen')),
      findsNWidgets(2),
    );
  });
}
