import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/week_schedule_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEntry _lesson({
  required String id,
  required DateTime start,
  required DateTime end,
  BackendSchoolTrack schoolTrack = BackendSchoolTrack.ntg,
}) {
  return CalendarEntry(
    id: id,
    eventName: id,
    startTime: start,
    endTime: end,
    accentColor: Colors.blue,
    type: CalendarEntryType.lesson,
    schoolTrack: schoolTrack,
  );
}

void main() {
  test('buildWeekEntryPlacements ordnet eigenen Schulzweig links', () {
    final day = DateTime(2024, 6, 15);
    final start = DateTime(2024, 6, 15, 8);
    final end = DateTime(2024, 6, 15, 9);
    final own = _lesson(
      id: 'own',
      start: start,
      end: end,
      schoolTrack: BackendSchoolTrack.musisch,
    );
    final other = _lesson(
      id: 'other',
      start: start,
      end: end,
      schoolTrack: BackendSchoolTrack.ntg,
    );

    final placements = buildWeekEntryPlacements(
      entries: [other, own],
      day: day,
      bounds: const WeekScheduleBounds(startMinute: 8 * 60, endMinute: 18 * 60),
      hourHeight: 72,
      ownSchoolTracks: ['musisch'],
    );

    expect(placements, hasLength(2));
    expect(placements.firstWhere((p) => p.entry.id == 'own').lane, 0);
    expect(placements.firstWhere((p) => p.entry.id == 'other').lane, 1);
  });

  group('mehrtägige Termine (R16)', () {
    DateTime l(int d, [int h = 0, int m = 0]) =>
        DateTime(2026, 7, d, h, m).toUtc();
    final kaufungen = CalendarEntry(
      id: 'k',
      eventName: 'Kaufungen',
      startTime: l(12, 16),
      endTime: l(12, 18),
      accentColor: Colors.blue,
      type: CalendarEntryType.event,
      isTrip: true,
      firstScheduleStart: l(11, 9, 15),
      lastScheduleEnd: l(13),
    );
    final concert = CalendarEntry(
      id: 'c',
      eventName: 'Konzert',
      startTime: l(14, 16),
      endTime: l(14, 18),
      accentColor: Colors.blue,
      type: CalendarEntryType.event,
    );
    final days = [for (var d = 6; d <= 12; d++) DateTime(2026, 7, d)];

    test('Bounds: Abfahrt zählt, 24:00 und Mitteltage nicht', () {
      final byDay = [
        for (final d in days) [if (d.day == 11 || d.day == 12) kaufungen],
      ];
      final b = computeWeekScheduleBounds(byDay, days: days)!;
      expect(b.startMinute, 9 * 60 + 15);
      expect(b.endMinute, greaterThanOrEqualTo(18 * 60));
      expect(b.endMinute, lessThanOrEqualTo(24 * 60));
    });

    test(
      'Platzierung: erster Tag ab Abfahrt bis Rasterende, letzter Tag ab Rasterbeginn',
      () {
        const bounds = WeekScheduleBounds(
          startMinute: 9 * 60,
          endMinute: 20 * 60,
        );
        final first = buildWeekEntryPlacements(
          entries: [kaufungen],
          day: DateTime(2026, 7, 11),
          bounds: bounds,
          hourHeight: 60,
        ).single;
        expect(first.top, 15);
        expect(first.height, (20 * 60 - (9 * 60 + 15)).toDouble());
        expect(first.continuesBefore, isFalse);
        expect(first.continuesAfter, isTrue);
        final last = buildWeekEntryPlacements(
          entries: [kaufungen],
          day: DateTime(2026, 7, 12),
          bounds: bounds,
          hourHeight: 60,
        ).single;
        expect(last.top, 0);
        expect(last.height, 11 * 60.0);
        expect(last.continuesBefore, isTrue);
        expect(last.continuesAfter, isFalse);
        expect(
          buildWeekEntryPlacements(
            entries: [kaufungen],
            day: DateTime(2026, 7, 13),
            bounds: bounds,
            hourHeight: 60,
          ),
          isEmpty,
        );
      },
    );

    test('eintägiger Termin unverändert', () {
      const bounds = WeekScheduleBounds(
        startMinute: 8 * 60,
        endMinute: 18 * 60,
      );
      final p = buildWeekEntryPlacements(
        entries: [concert],
        day: DateTime(2026, 7, 14),
        bounds: bounds,
        hourHeight: 60,
      ).single;
      expect(p.top, 8 * 60.0);
      expect(p.height, 120.0);
      expect(p.continuesBefore || p.continuesAfter, isFalse);
      final b = computeWeekScheduleBounds(
        [
          [concert],
        ],
        days: [DateTime(2026, 7, 14)],
      )!;
      expect((b.startMinute, b.endMinute), (16 * 60.0, 18 * 60.0));
    });
  });
}
