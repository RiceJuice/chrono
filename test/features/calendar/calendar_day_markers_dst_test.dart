import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_day_marker_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mehrtägiger Termin markiert jeden Tag, auch bei Zeitumstellung', () {
    final markers = buildCalendarDayMarkers([
      CalendarEntry(
        id: 'reise',
        eventName: 'Konzertreise',
        startTime: DateTime(2026, 10, 24, 9),
        endTime: DateTime(2026, 10, 27, 18),
        accentColor: Colors.blue,
        type: CalendarEntryType.event,
      ),
    ]);

    expect(markers.keys, [
      DateTime(2026, 10, 24),
      DateTime(2026, 10, 25),
      DateTime(2026, 10, 26),
      DateTime(2026, 10, 27),
    ]);
  });
}
