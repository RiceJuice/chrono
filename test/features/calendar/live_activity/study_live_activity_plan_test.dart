import 'dart:convert';

import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_filters_state.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/live_activity/data/live_activity_study_time.dart';
import 'package:chronoapp/features/calendar/live_activity/data/schedule_live_activity_service.dart';
import 'package:chronoapp/features/calendar/live_activity/data/study_live_activity_push_store.dart';
import 'package:chronoapp/features/calendar/live_activity/domain/study_live_activity_plan.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/domain/timetable_live_activity_resolver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_live_activities.dart';

/// Studienversion R12: geplante Server-Updates für gesperrte Handys.
void main() {
  // Echte Zeit: Sa 05.12.2026, 10:00. Studienzeit: Do 02.07.2026, 08:15.
  final realNow = DateTime(2026, 12, 5, 10);
  final studyNow = DateTime(2026, 7, 2, 8, 15);
  final offset = studyNow.toUtc().difference(realNow.toUtc());

  tearDown(AppClock.debugReset);

  CalendarEntry lesson(String id, String name, DateTime start) => CalendarEntry(
    id: id,
    eventName: name,
    startTime: start,
    endTime: start.add(const Duration(minutes: 45)),
    accentColor: const Color(0xFF124E30),
    type: CalendarEntryType.lesson,
    subjectId: 'sub-$id',
    choir: BackendChoir.unknown,
    voice: BackendVoice.unknown,
    schoolTrack: BackendSchoolTrack.unknown,
    diet: BackendDiet.unknown,
  );

  final day = DateTime(2026, 7, 2);
  final entries = [
    lesson('l1', 'Mathe', DateTime(2026, 7, 2, 8)),
    lesson('l2', 'Deutsch', DateTime(2026, 7, 2, 8, 45)),
    lesson('l3', 'Musik', DateTime(2026, 7, 2, 9, 45)),
  ];

  StudyLiveActivityState? timetableAt(DateTime at) {
    final snapshot = TimetableLiveActivityResolver.resolve(
      day: day,
      entries: entries,
      filters: const CalendarFiltersState(),
      resolveAccent: (entry) => entry.accentColor,
      now: at,
    );
    if (snapshot == null) return null;
    return (
      payload: snapshot.toActivityPayload(),
      fingerprint: snapshot.contentFingerprint,
    );
  }

  List<DateTime> boundaries() => [
    for (final entry in entries) ...[entry.startTime, entry.endTime],
  ];

  group('planStudyLiveActivityUpdates', () {
    test('plant jeden Stundenwechsel und das Ende des Tages', () {
      final plan = planStudyLiveActivityUpdates(
        boundaries: boundaries(),
        now: studyNow,
        resolveAt: timetableAt,
      );

      expect(plan.map((u) => (u.at, u.ended, u.payload['currentTitle'])), [
        (DateTime(2026, 7, 2, 8, 45), false, 'Deutsch'),
        // Pause von 09:30 bis 09:45: Vorlauf auf Musik.
        (DateTime(2026, 7, 2, 9, 30), false, 'Musik'),
        (DateTime(2026, 7, 2, 9, 45), false, 'Musik'),
        (DateTime(2026, 7, 2, 10, 30), true, 'Musik'),
      ]);
      expect(plan[1].payload['isPreStart'], isTrue);
      expect(plan[2].payload['isPreStart'], isFalse);
    });

    test('vergangene Zeitpunkte und doppelte fallen weg', () {
      final plan = planStudyLiveActivityUpdates(
        boundaries: [...boundaries(), ...boundaries()],
        now: DateTime(2026, 7, 2, 9, 50),
        resolveAt: timetableAt,
      );
      expect(plan.map((u) => (u.at, u.ended)), [
        (DateTime(2026, 7, 2, 10, 30), true),
      ]);
    });

    test('ohne laufende Activity gibt es keinen Plan', () {
      final plan = planStudyLiveActivityUpdates(
        boundaries: boundaries(),
        now: DateTime(2026, 7, 2, 12),
        resolveAt: timetableAt,
      );
      expect(plan, isEmpty);
    });
  });

  group('Zeilen für das Backend', () {
    test('Zeitpunkte in echter Zeit, Inhalt wie für das System', () {
      final plan = planStudyLiveActivityUpdates(
        boundaries: boundaries(),
        now: studyNow,
        resolveAt: timetableAt,
      );
      final rows = studyLiveActivityUpdateRows(
        deviceId: 'device-1',
        activityId: 'study_timetable_2026-07-02',
        updates: plan,
        offset: offset,
        realNow: realNow,
      );

      expect(rows, hasLength(4));
      final first = rows.first;
      expect(first['device_id'], 'device-1');
      expect(first['activity_id'], 'study_timetable_2026-07-02');
      expect(first['event'], 'update');
      // 08:45 Studienzeit liegt 30 Minuten nach 08:15, also 10:30 echt.
      expect(
        DateTime.parse(first['deliver_at'] as String).millisecondsSinceEpoch,
        realNow.add(const Duration(minutes: 30)).millisecondsSinceEpoch,
      );
      final state = first['content_state'] as Map<String, dynamic>;
      expect(
        state['segmentStartMs'],
        DateTime(2026, 7, 2, 8, 45).millisecondsSinceEpoch -
            offset.inMilliseconds,
      );
      expect(state[kLiveActivityDisplayOffsetKey], offset.inMilliseconds);
      expect(rows.last['event'], 'end');
      // Das Backend speichert JSON.
      expect(() => jsonEncode(rows), returnsNormally);
    });

    test('bereits vergangene Updates werden nicht gespeichert', () {
      final rows = studyLiveActivityUpdateRows(
        deviceId: 'device-1',
        activityId: 'study_timetable_2026-07-02',
        updates: [
          StudyLiveActivityPlannedUpdate(
            at: studyNow.subtract(const Duration(minutes: 1)),
            ended: false,
            payload: const {'currentTitle': 'Mathe'},
          ),
        ],
        offset: offset,
        realNow: realNow,
      );
      expect(rows, isEmpty);
    });

    test('Push-Inhalt ohne segmentsJson und ohne Nicht-JSON-Werte', () {
      final state = studyLiveActivityPushContentState({
        'kind': 'timetable',
        'segmentsJson': '[]',
        'segmentStartMs': 1000,
        'currentTitle': 'Mathe',
        'isMeal': false,
        'mealImage': Object(),
      }, const Duration(seconds: 1));

      expect(state, {
        'kind': 'timetable',
        'segmentStartMs': 0,
        'currentTitle': 'Mathe',
        'isMeal': false,
        kLiveActivityDisplayOffsetKey: 1000,
      });
    });
  });

  group('Tokens von Studien-Activities', () {
    late FakeLiveActivities plugin;
    late ScheduleLiveActivityService service;
    late List<String> tokens;

    setUp(() async {
      ScheduleLiveActivityService.debugSupportsLiveActivities = true;
      AppClock.debugOverride(realNow: () => realNow, offset: offset);
      plugin = FakeLiveActivities()..createdActivityId = 'activitykit-1';
      service = ScheduleLiveActivityService(plugin: plugin);
      await service.init();
      tokens = [];
      service.onStudyActivityToken = (id, token) => tokens.add('$id=$token');
    });

    tearDown(() {
      ScheduleLiveActivityService.debugSupportsLiveActivities = null;
    });

    test('Token nach dem Anlegen wird der Studien-ID zugeordnet', () async {
      await service.createOrUpdatePayload('event_konzert', const {});
      plugin.emitToken('activitykit-1', 'abc');
      await pumpEventQueue();

      expect(tokens, ['study_event_konzert=abc']);
    });

    test('früher gemeldeter Token wird nachgereicht', () async {
      plugin.emitToken('activitykit-1', 'abc');
      await pumpEventQueue();
      expect(tokens, isEmpty);

      await service.createOrUpdatePayload('event_konzert', const {});
      expect(tokens, ['study_event_konzert=abc']);
    });

    test('ohne Studienzeit keine Zuordnung', () async {
      AppClock.debugOverride(offset: Duration.zero);
      await service.createOrUpdatePayload('timetable_2026-07-02', const {
        'kind': 'timetable',
      });
      plugin.emitToken('activitykit-1', 'abc');
      await pumpEventQueue();

      expect(tokens, isEmpty);
    });
  });
}
