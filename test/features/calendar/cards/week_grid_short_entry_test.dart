import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/base_calendar_card.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_short_entry_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEntry _voiceLesson() => CalendarEntry(
  id: 'music-lesson:voice:1',
  eventName: 'Stimmbildung',
  startTime: DateTime(2030, 1, 7, 14, 30),
  endTime: DateTime(2030, 1, 7, 14, 45),
  accentColor: const Color(0xFF7957B2),
  type: CalendarEntryType.lesson,
);

Future<void> _pumpWeekCard(
  WidgetTester tester, {
  required double width,
  required double height,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            height: height,
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(0.92)),
              child: BaseCalendarCard(
                entry: _voiceLesson(),
                weekGridCompact: true,
                showTimeColumn: false,
                leadingIndicatorColor: const Color(0xFF7957B2),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

String _visibleText(WidgetTester tester) {
  final rich = tester.widget<Text>(
    find.descendant(
      of: find.byType(CalendarShortEntryLine),
      matching: find.byType(Text),
    ),
  );
  return rich.textSpan!.toPlainText();
}

void main() {
  testWidgets('15-min-Karte auf dem iPad zeigt lesbaren Titel und Startzeit', (
    tester,
  ) async {
    await _pumpWeekCard(tester, width: 260, height: 16);

    expect(find.byType(CalendarShortEntryLine), findsOneWidget);
    expect(_visibleText(tester), 'Stimmbildung  14:30');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Schmale Kurz-Karte verzichtet auf die Startzeit', (
    tester,
  ) async {
    await _pumpWeekCard(tester, width: 90, height: 16);

    expect(_visibleText(tester), 'Stimmbildung');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Normale Stundenkarte behaelt das bisherige Layout', (
    tester,
  ) async {
    await _pumpWeekCard(tester, width: 260, height: 50);

    expect(find.byType(CalendarShortEntryLine), findsNothing);
    expect(find.text('Stimmbildung'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
