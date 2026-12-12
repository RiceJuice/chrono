import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_day_marker_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 12, 10);
  CalendarExamMarker exam(String id, int hour, Color color) =>
      CalendarExamMarker(
        id: id,
        startTime: DateTime(2026, 12, 10, hour),
        endTime: DateTime(2026, 12, 10, hour, 45),
        color: color,
        label: id,
      );

  test(
    'exam before the default timeline extends it and preserves subject color',
    () {
      final marker = buildCalendarDayMarkers(
        [],
        exams: [exam('math', 8, Colors.blue)],
      )[day]!;
      expect(marker.timelineDurationMinutes, 12 * 60);
      expect(marker.segments.single.startMinute, 0);
      expect(marker.segments.single.endMinute, 45);
      expect(marker.segments.single.pointColor, Colors.blue);
      expect(marker.eventCount, 1);
    },
  );

  test(
    'simultaneous exams stay distinct from each other and concert segments',
    () {
      final markers = buildCalendarDayMarkers(
        [
          CalendarEntry(
            id: 'concert',
            eventName: 'Konzert',
            startTime: DateTime(2026, 12, 10, 12),
            endTime: DateTime(2026, 12, 10, 13),
            accentColor: Colors.red,
            type: CalendarEntryType.event,
          ),
        ],
        exams: [
          exam('math', 12, Colors.blue),
          exam('german', 12, Colors.green),
        ],
      );
      final marker = markers[day]!;
      expect(marker.eventCount, 3);
      expect(marker.segments.where((s) => s.pointColor != null), hasLength(2));
      expect(marker.segments.where((s) => s.pointColor == null), hasLength(1));
    },
  );

  test('midnight end does not create an extra day', () {
    final marker = CalendarExamMarker(
      id: 'late',
      startTime: DateTime(2026, 12, 10, 23),
      endTime: DateTime(2026, 12, 11),
      color: Colors.blue,
      label: 'Klausur',
    );
    final markers = buildCalendarDayMarkers([], exams: [marker]);
    expect(markers.keys, [day]);
    expect(
      markers[day]!.segments.single.endMinute,
      markers[day]!.timelineDurationMinutes,
    );
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'exam dots render with semantics in $brightness at large text',
      (tester) async {
        final markers = buildCalendarDayMarkers(
          [],
          exams: [exam('Mathematik, Klausur, 08:00', 8, Colors.blue)],
        );
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Center(child: CalendarDayMarkerPill(marker: markers[day])),
            ),
          ),
        );
        expect(
          find.bySemanticsLabel('Mathematik, Klausur, 08:00'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        semantics.dispose();
      },
    );
  }

  testWidgets('simultaneous exam dots occupy separate visible positions', (
    tester,
  ) async {
    final markers = buildCalendarDayMarkers(
      [],
      exams: [exam('Math', 8, Colors.blue), exam('Deutsch', 8, Colors.green)],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Center(child: CalendarDayMarkerPill(marker: markers[day])),
      ),
    );
    final mathDot = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Math',
      ),
    );
    final germanDot = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Deutsch',
      ),
    );
    expect(mathDot.overlaps(germanDot), isFalse);
    expect(mathDot.width, greaterThan(0));
    expect(germanDot.width, greaterThan(0));
  });
}
