import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_view_options.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_header.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_handle_labels.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/study/calendar_month_title_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpHeader(
  WidgetTester tester, {
  required Size size,
  bool weekTimetableMode = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        calendarEntriesInLocalRangeProvider.overrideWith(
          (ref, range) => Stream.value(const <CalendarEntry>[]),
        ),
        calendarBreakDaysInLocalRangeProvider.overrideWith(
          (ref, range) => Stream.value(<DateTime>{}),
        ),
        calendarHolidayDaysInLocalRangeProvider.overrideWith(
          (ref, range) => Stream.value(<DateTime>{}),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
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
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('ohne Einstellung: Monatsmenü am Titel und Nachbarmonate', (
    tester,
  ) async {
    await _pumpHeader(tester, size: const Size(393, 852));
    expect(find.byType(CalendarMonthTitleButton), findsOneWidget);
    expect(find.byType(CalendarHandleLabels), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
  });

  testWidgets('alter Wert des Variantenschalters ändert nichts', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'study_variant_nav': 'current'});
    await _pumpHeader(tester, size: const Size(393, 852));
    expect(find.byType(CalendarMonthTitleButton), findsOneWidget);
    expect(find.byType(CalendarHandleLabels), findsOneWidget);
  });

  testWidgets('Wochenraster bleibt ohne Monatsmenü und Nachbarmonate', (
    tester,
  ) async {
    await _pumpHeader(
      tester,
      size: const Size(393, 852),
      weekTimetableMode: true,
    );
    expect(find.byType(CalendarMonthTitleButton), findsNothing);
    expect(find.byType(CalendarHandleLabels), findsNothing);
  });
}
