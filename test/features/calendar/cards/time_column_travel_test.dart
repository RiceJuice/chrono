import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/domain/calendar_entry_time_rows.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/time_column.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/text_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _l(int d, [int h = 0, int m = 0]) =>
    DateTime(2026, 7, d, h, m).toUtc();

final _kaufungen = CalendarEntry(
  id: 'k',
  eventName: 'Konzertreise Kaufungen',
  startTime: _l(12, 16),
  endTime: _l(12, 18),
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
  isTrip: true,
  firstScheduleStart: _l(11, 9, 15),
  lastScheduleEnd: _l(13),
);

final _noClock = CalendarEntry(
  id: 'n',
  eventName: 'Ohne Uhrzeit',
  startTime: _l(12),
  endTime: _l(12),
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  ThemeData? theme,
  double scale = 1,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: Center(child: SizedBox(height: 120, child: child)),
        ),
      ),
    ),
  );
}

void main() {
  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('Kaufungen Tag 2, ${dark ? 'dunkel' : 'hell'}, x$scale', (
        tester,
      ) async {
        await _pump(
          tester,
          TimeColumn(
            entry: _kaufungen,
            day: DateTime(2026, 7, 12),
            alignToContentHeight: true,
            textColor: dark ? Colors.white : Colors.black,
          ),
          theme: dark ? AppTheme.dark : AppTheme.light,
          scale: scale,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('16:00'), findsOneWidget);
        expect(find.text('18:00'), findsOneWidget);
        expect(find.text('24:00'), findsOneWidget);
        final concert = tester.widget<Text>(find.text('16:00'));
        final arrival = tester.widget<Text>(find.text('24:00'));
        expect(concert.style?.color, arrival.style?.color);
        expect(concert.style?.fontWeight, isNot(FontWeight.w700));
        expect(arrival.style?.fontWeight, FontWeight.w700);
        final concertEnd = tester.widget<Text>(find.text('18:00'));
        expect(concertEnd.style?.fontWeight, isNot(FontWeight.w700));
      });
    }
  }

  testWidgets('Tag 1: Abfahrt fett, gleiche Farbe, Semantik', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      TimeColumn(
        entry: _kaufungen,
        day: DateTime(2026, 7, 11),
        textColor: Colors.black,
      ),
    );
    final dep = tester.widget<Text>(find.text('09:15'));
    expect(dep.style?.fontWeight, FontWeight.w700);
    expect(dep.style?.color, Colors.black);
    expect(find.bySemanticsLabel('Abfahrt 09:15'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('ohne Tag: Semantik liest alle Zeiten', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, TimeColumn(entry: _kaufungen));
    expect(
      find.bySemanticsLabel(
        'Abfahrt 09:15, Konzert 16:00, Konzertende 18:00, Ankunft 24:00',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('Termin ohne Uhrzeit: ganztägig, nie 00:00', (tester) async {
    await _pump(tester, TimeColumn(entry: _noClock));
    expect(find.text('ganztägig'), findsOneWidget);
    expect(find.text('00:00'), findsNothing);
  });

  testWidgets('Mitteltag: ganztägig', (tester) async {
    final entry = CalendarEntry(
      id: 'm',
      eventName: 'Freizeit',
      startTime: _l(6, 14),
      endTime: _l(8, 11),
      accentColor: Colors.blue,
      type: CalendarEntryType.event,
    );
    await _pump(tester, TimeColumn(entry: entry, day: DateTime(2026, 7, 7)));
    expect(find.text('ganztägig'), findsOneWidget);
  });

  testWidgets('Inline-Zeit ohne Uhrzeit: ganztägig', (tester) async {
    await _pump(
      tester,
      CalendarEntryTimeRangeRow(entry: _noClock, mutedColor: Colors.grey),
    );
    expect(find.text('ganztägig'), findsOneWidget);
    expect(find.textContaining('00:00'), findsNothing);
    expect(calendarEntryTimeRangeText(_noClock), 'ganztägig');
  });

  testWidgets('eintägig ohne Ablaufplan: Beginn und Ende wie bisher', (
    tester,
  ) async {
    final entry = CalendarEntry(
      id: 's',
      eventName: 'Probe',
      startTime: _l(12, 16),
      endTime: _l(12, 18),
      accentColor: Colors.blue,
      type: CalendarEntryType.event,
    );
    await _pump(tester, TimeColumn(entry: entry, day: DateTime(2026, 7, 12)));
    expect(find.text('16:00'), findsOneWidget);
    expect(find.text('18:00'), findsOneWidget);
  });
}
