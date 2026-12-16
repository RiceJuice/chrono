import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/base_calendar_card.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/calendar_short_entry_line.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _accent = Color(0xFFC62828);

CalendarEntry _lesson() => CalendarEntry(
  id: 'exam:1',
  eventName: 'Mathematik',
  location: '1.01',
  startTime: DateTime(2030, 1, 7, 8),
  endTime: DateTime(2030, 1, 7, 8, 45),
  accentColor: _accent,
  type: CalendarEntryType.lesson,
);

Future<void> _pump(
  WidgetTester tester,
  Widget card, {
  required double width,
  double? height,
  double textScale = 1,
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
              data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
              child: card,
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _dayCard({int openHomeworkCount = 0}) => BaseCalendarCard(
  entry: _lesson(),
  leadingIndicatorColor: _accent,
  assessmentKind: SchoolAssessmentKind.stegreifaufgabe,
  titleOverride: SchoolAssessmentKind.stegreifaufgabe.label,
  openHomeworkCount: openHomeworkCount,
);

Widget _weekCard() => BaseCalendarCard(
  entry: _lesson(),
  weekGridCompact: true,
  showTimeColumn: false,
  leadingIndicatorColor: _accent,
  assessmentKind: SchoolAssessmentKind.stegreifaufgabe,
  titleOverride: SchoolAssessmentKind.stegreifaufgabe.label,
);

void main() {
  testWidgets('Tageskarte nennt Art als Titel und darunter das Fach', (
    tester,
  ) async {
    await _pump(tester, _dayCard(), width: 400);

    expect(find.text('Stegreifaufgabe'), findsOneWidget);
    expect(find.text('Mathematik'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Mathematik')).dy,
      greaterThan(tester.getTopLeft(find.text('Stegreifaufgabe')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tageskarte läuft mit großer Schrift und Aufgaben nicht über', (
    tester,
  ) async {
    await _pump(
      tester,
      _dayCard(openHomeworkCount: 2),
      width: 320,
      textScale: 2,
    );

    expect(find.text('Mathematik'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Wochenkarte nennt das Fach und darunter die Art', (
    tester,
  ) async {
    await _pump(tester, _weekCard(), width: 100, height: 60, textScale: 0.92);

    expect(find.text('Mathe'), findsOneWidget);
    expect(find.text('Stegreifaufgabe'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Stegreifaufgabe')).dy,
      greaterThan(tester.getTopLeft(find.text('Mathe')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sehr kurze Wochenkarte nennt beides in einer Zeile', (
    tester,
  ) async {
    await _pump(tester, _weekCard(), width: 260, height: 20, textScale: 0.92);

    final text = tester.widget<Text>(
      find.descendant(
        of: find.byType(CalendarShortEntryLine),
        matching: find.byType(Text),
      ),
    );
    expect(text.textSpan!.toPlainText(), startsWith('Mathe · Stegreifaufgabe'));
    expect(tester.takeException(), isNull);
  });
}
