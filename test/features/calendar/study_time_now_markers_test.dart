import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/domain/models/event_schedule.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/calendar_now_anchor.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/calendar_entry_temporal_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Abnahme Teil 2 (R00b): Mit der Studienzeit „Sa 11.07.2026, 12:30“ stimmen
/// Jetzt-Markierungen und vergangene Einträge, auch im Ablaufplan.
EventSchedule _point(String id, int hour, int minute, {DateTime? end}) {
  return EventSchedule(
    id: id,
    eventId: 'konzert',
    title: id,
    startTime: DateTime(2026, 7, 11, hour, minute),
    endTime: end,
  );
}

CalendarEntry _entry(String id, DateTime start, DateTime end) {
  return CalendarEntry(
    id: id,
    eventName: id,
    startTime: start,
    endTime: end,
    accentColor: Colors.blue,
    type: CalendarEntryType.event,
  );
}

void main() {
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppClock.debugReset();
    // Echte Zeit: Mittwoch, 09.12.2026, 14:20 (Testsitzung).
    AppClock.debugOverride(realNow: () => DateTime(2026, 12, 9, 14, 20));
    container = ProviderContainer();
    await container
        .read(appClockProvider.notifier)
        .setAppTime(DateTime(2026, 7, 11, 12, 30));
  });

  tearDown(() {
    container.dispose();
    AppClock.debugReset();
  });

  test('Ablaufplan des Konzerts: Jetzt-Anker am laufenden Punkt', () {
    final schedules = [
      _point('Treffpunkt', 10, 0),
      _point('Einsingen', 11, 0),
      _point('Stellprobe', 12, 15),
      _point('Konzert', 15, 0, end: DateTime(2026, 7, 11, 17)),
    ];

    expect(CalendarNowAnchor.scheduleAnchorIndex(schedules), 2);
    expect(CalendarNowAnchor.scheduleHasStarted(schedules), isTrue);
    expect(
      CalendarNowAnchor.scheduleIsPast(schedules[0], next: schedules[1]),
      isTrue,
    );
    expect(
      CalendarNowAnchor.scheduleIsPast(schedules[2], next: schedules[3]),
      isFalse,
    );
    expect(CalendarNowAnchor.scheduleApplyPastStyling(schedules[0]), isTrue);
  });

  test('Tagesliste: vergangene Einträge und Jetzt-Anker', () {
    final morning = _entry(
      'Probe',
      DateTime(2026, 7, 11, 9),
      DateTime(2026, 7, 11, 11),
    );
    final evening = _entry(
      'Konzert',
      DateTime(2026, 7, 11, 19),
      DateTime(2026, 7, 11, 21),
    );

    final morningState = CalendarEntryTemporalState.fromEntry(morning);
    expect(morningState.isPast, isTrue);
    expect(morningState.isToday, isTrue);
    expect(CalendarEntryTemporalState.fromEntry(evening).isPast, isFalse);
    expect(CalendarNowAnchor.entryIndexForNowAnchor([morning, evening]), 1);
  });

  test('ohne Studienzeit gilt wieder der echte Tag', () async {
    await container.read(appClockProvider.notifier).useRealTime();
    final schedules = [_point('Einsingen', 11, 0)];
    expect(CalendarNowAnchor.scheduleAnchorIndex(schedules), isNull);
    expect(
      CalendarEntryTemporalState.fromEntry(
        _entry('Konzert', DateTime(2026, 7, 11, 19), DateTime(2026, 7, 11, 21)),
      ).isToday,
      isFalse,
    );
  });
}
