import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/core/widgets/chrono_page_carousel.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/domain/models/event_schedule.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/event_schedules_providers.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/modals/base_bottom_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

DateTime _l(int d, int h, [int m = 0]) => DateTime(2026, 7, d, h, m).toUtc();

EventSchedule _s(String id, DateTime start, [DateTime? end]) => EventSchedule(
  id: id,
  eventId: 'e',
  title: 'Punkt $id',
  startTime: start,
  endTime: end,
);

CalendarEntry _trip() => CalendarEntry(
  id: 'e',
  eventName: 'Kaufungen',
  startTime: _l(12, 16),
  endTime: _l(12, 18),
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
  firstScheduleStart: _l(11, 9, 15),
  lastScheduleEnd: _l(13, 0),
);

CalendarEntry _single() => CalendarEntry(
  id: 'e',
  eventName: 'Ausflug',
  startTime: _l(12, 10),
  endTime: _l(12, 12),
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
);

final _tripSchedules = [
  _s('A1', _l(11, 9, 15), _l(11, 10)),
  _s('A2', _l(11, 12)),
  _s('B1', _l(12, 16), _l(13, 0)),
];

Future<void> _pump(
  WidgetTester tester, {
  required CalendarEntry entry,
  required List<EventSchedule> schedules,
  DateTime? day,
  ThemeData? theme,
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        eventSchedulesForEntryProvider.overrideWith(
          (ref, id) => Stream.value(schedules),
        ),
        calendarEntriesInLocalRangeProvider.overrideWith(
          (ref, range) => Stream.value([entry]),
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
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  BaseBottomModal.show(context, entry: entry, day: day),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(() => initializeDateFormatting('de'));

  testWidgets('mehrtaegig: zwei Seiten, zwei Punkte, Start auf Tag 1', (
    tester,
  ) async {
    await _pump(tester, entry: _trip(), schedules: _tripSchedules);
    expect(find.byType(ChronoPageCarousel), findsOneWidget);
    expect(find.byKey(const ValueKey('chrono_page_dot_0')), findsOneWidget);
    expect(find.byKey(const ValueKey('chrono_page_dot_1')), findsOneWidget);
    expect(find.text('Punkt A1'), findsWidgets);
    expect(find.textContaining('Tag 1 von 2'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Startseite ist der angetippte Tag, Wischen wechselt', (
    tester,
  ) async {
    await _pump(
      tester,
      entry: _trip(),
      schedules: _tripSchedules,
      day: DateTime(2026, 7, 12),
    );
    expect(find.textContaining('Tag 2 von 2').hitTestable(), findsOneWidget);
    expect(find.text('Punkt B1').hitTestable(), findsOneWidget);

    await tester.drag(
      find.text('Punkt B1').hitTestable(),
      const Offset(300, 0),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Tag 1 von 2').hitTestable(), findsOneWidget);
    expect(find.text('Punkt A1').hitTestable(), findsOneWidget);
  });

  testWidgets('eintaegig: unveraendert, keine Punkte', (tester) async {
    await _pump(
      tester,
      entry: _single(),
      schedules: [_s('X1', _l(12, 10), _l(12, 11))],
    );
    expect(find.byType(ChronoPageCarousel), findsNothing);
    expect(find.byKey(const ValueKey('chrono_page_dot_0')), findsNothing);
    expect(find.text('Punkt X1'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('Textskalierung 2.0 ohne Overflow (dark=$dark)', (
      tester,
    ) async {
      await _pump(
        tester,
        entry: _trip(),
        schedules: _tripSchedules,
        theme: dark ? AppTheme.dark : AppTheme.light,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('chrono_page_dot_1')), findsOneWidget);
    });
  }
}
