import 'dart:convert';

import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_filters_state.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/live_activity/data/live_activity_study_time.dart';
import 'package:chronoapp/features/calendar/live_activity/data/schedule_live_activity_service.dart';
import 'package:chronoapp/features/calendar/live_activity/domain/schedule_live_activity_event.dart';
import 'package:chronoapp/features/calendar/live_activity/domain/schedule_live_activity_resolver.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/domain/timetable_live_activity_resolver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_live_activities.dart';

/// Studienversion R12: Live Activities folgen der Studienzeit.
void main() {
  // Echte Zeit: Sa 05.12.2026, 10:00 (MEZ). Studienzeit: Do 02.07.2026,
  // 08:15 (MESZ), also mitten in einer Stunde von 08:00 bis 09:00.
  final realNow = DateTime(2026, 12, 5, 10);
  final studyNow = DateTime(2026, 7, 2, 8, 15);
  final offset = studyNow.toUtc().difference(realNow.toUtc());

  int ms(DateTime value) => value.millisecondsSinceEpoch;
  int realMs(DateTime studyTime) => ms(studyTime) - offset.inMilliseconds;

  void useStudyTime() {
    AppClock.debugOverride(realNow: () => realNow, offset: offset);
  }

  void useRealTime() {
    AppClock.debugOverride(realNow: () => realNow, offset: Duration.zero);
  }

  tearDown(AppClock.debugReset);

  Map<String, dynamic> timetablePayload() => {
    'kind': 'timetable',
    'dayDate': '2026-07-02',
    'segmentsJson': jsonEncode([
      {
        'id': 'l1',
        'title': 'Mathe',
        'startMs': ms(DateTime(2026, 7, 2, 8)),
        'endMs': ms(DateTime(2026, 7, 2, 9)),
      },
    ]),
    'activityStartMs': ms(DateTime(2026, 7, 2, 7, 45)),
    'dayEndMs': ms(DateTime(2026, 7, 2, 9)),
    'segmentStartMs': ms(DateTime(2026, 7, 2, 8)),
    'segmentEndMs': ms(DateTime(2026, 7, 2, 9)),
    'currentTitle': 'Mathe',
  };

  Map<String, dynamic> schedulePayload() => {
    'currentTitle': 'Einsingen',
    'segmentStartMs': ms(DateTime(2026, 7, 2, 8)),
    'segmentEndMs': ms(DateTime(2026, 7, 2, 8, 30)),
    'eventId': 'konzert',
  };

  group('Payload für das System', () {
    test('ohne Versatz bleibt alles unverändert', () {
      final payload = timetablePayload();
      expect(
        liveActivityPayloadForSystem(payload, Duration.zero),
        same(payload),
      );
      expect(
        liveActivitySystemId('timetable_2026-07-02', simulated: false),
        'timetable_2026-07-02',
      );
    });

    test('Zeitpunkte werden in echte Zeit umgerechnet', () {
      final result = liveActivityPayloadForSystem(timetablePayload(), offset);

      expect(result['segmentStartMs'], realMs(DateTime(2026, 7, 2, 8)));
      expect(result['segmentEndMs'], realMs(DateTime(2026, 7, 2, 9)));
      expect(result['activityStartMs'], realMs(DateTime(2026, 7, 2, 7, 45)));
      expect(result['dayEndMs'], realMs(DateTime(2026, 7, 2, 9)));
      expect(result[kLiveActivityDisplayOffsetKey], offset.inMilliseconds);
      expect(result['currentTitle'], 'Mathe');
      expect(result['dayDate'], '2026-07-02');
    });

    test('Start und Ende in segmentsJson werden umgerechnet', () {
      final result = liveActivityPayloadForSystem(timetablePayload(), offset);
      final segments = jsonDecode(result['segmentsJson'] as String) as List;
      final first = segments.single as Map<String, dynamic>;

      expect(first['startMs'], realMs(DateTime(2026, 7, 2, 8)));
      expect(first['endMs'], realMs(DateTime(2026, 7, 2, 9)));
      expect(first['title'], 'Mathe');
    });

    test('kaputtes segmentsJson bleibt stehen', () {
      final payload = timetablePayload()..['segmentsJson'] = 'kein json';
      final result = liveActivityPayloadForSystem(payload, offset);
      expect(result['segmentsJson'], 'kein json');
    });

    test('Restzeit und Fortschritt bleiben gleich', () {
      final result = liveActivityPayloadForSystem(timetablePayload(), offset);
      final remainingStudy = ms(DateTime(2026, 7, 2, 9)) - ms(studyNow);
      final remainingReal = (result['segmentEndMs'] as int) - ms(realNow);
      expect(remainingReal, remainingStudy);
      expect(remainingReal, const Duration(minutes: 45).inMilliseconds);
    });

    test('Studien-Activities bekommen eine eigene ID', () {
      expect(
        liveActivitySystemId('event_konzert', simulated: true),
        'study_event_konzert',
      );
    });
  });

  group('ScheduleLiveActivityService', () {
    late FakeLiveActivities plugin;
    late ScheduleLiveActivityService service;

    setUp(() async {
      ScheduleLiveActivityService.debugSupportsLiveActivities = true;
      plugin = FakeLiveActivities();
      service = ScheduleLiveActivityService(plugin: plugin);
      await service.init();
    });

    tearDown(() {
      ScheduleLiveActivityService.debugSupportsLiveActivities = null;
    });

    test('ohne Studienzeit: Stundenplan unverändert, Ablaufplan gesperrt', () async {
      useRealTime();
      await service.createOrUpdatePayload(
        'timetable_2026-07-02',
        timetablePayload(),
      );
      await service.createOrUpdatePayload('event_konzert', schedulePayload());

      expect(plugin.created, hasLength(1));
      expect(plugin.created.single.id, 'timetable_2026-07-02');
      expect(
        plugin.created.single.data['segmentStartMs'],
        ms(DateTime(2026, 7, 2, 8)),
      );
      expect(
        plugin.created.single.data.containsKey(kLiveActivityDisplayOffsetKey),
        isFalse,
      );
    });

    test('unter Studienzeit: Stundenplan in echter Zeit mit eigener ID', () async {
      useStudyTime();
      await service.createOrUpdatePayload(
        'timetable_2026-07-02',
        timetablePayload(),
      );

      final created = plugin.created.single;
      expect(created.id, 'study_timetable_2026-07-02');
      expect(created.data['segmentStartMs'], realMs(DateTime(2026, 7, 2, 8)));
      expect(created.data[kLiveActivityDisplayOffsetKey], offset.inMilliseconds);
    });

    test('unter Studienzeit: Ablaufplan-Activities starten', () async {
      useStudyTime();
      await service.createOrUpdatePayload('event_konzert', schedulePayload());

      final created = plugin.created.single;
      expect(created.id, 'study_event_konzert');
      expect(created.data['segmentEndMs'], realMs(DateTime(2026, 7, 2, 8, 30)));
    });

    test('Ende nutzt dieselbe ID wie der Start', () async {
      useStudyTime();
      await service.end('timetable_2026-07-02');
      useRealTime();
      await service.end('timetable_2026-07-02');

      expect(plugin.ended, [
        'study_timetable_2026-07-02',
        'timetable_2026-07-02',
      ]);
    });

    test('merkt sich den Push-to-Start-Token', () async {
      final tokens = <String>[];
      service.onPushToStartToken = tokens.add;
      plugin.pushToStartTokens.add('abc123');
      await pumpEventQueue();

      expect(tokens, ['abc123']);
      expect(service.lastPushToStartToken, 'abc123');
    });
  });

  group('Resolver mit Studienzeit', () {
    const filters = CalendarFiltersState();

    CalendarEntry lesson(DateTime start) => CalendarEntry(
      id: 'l1',
      eventName: 'Mathe',
      startTime: start,
      endTime: start.add(const Duration(hours: 1)),
      accentColor: const Color(0xFF124E30),
      type: CalendarEntryType.lesson,
      subjectId: 'sub-1',
      choir: BackendChoir.unknown,
      voice: BackendVoice.unknown,
      schoolTrack: BackendSchoolTrack.unknown,
      diet: BackendDiet.unknown,
    );

    test('Stundenplan: laufende Stunde der Studienzeit', () {
      final entries = [lesson(DateTime(2026, 7, 2, 8))];
      TimetableLiveActivitySnapshotProbe? resolve() {
        final snapshot = TimetableLiveActivityResolver.resolve(
          day: DateTime(2026, 7, 2),
          entries: entries,
          filters: filters,
          resolveAccent: (entry) => entry.accentColor,
        );
        if (snapshot == null) return null;
        return (
          customId: snapshot.customId,
          isPreStart: snapshot.isPreStart,
          title: snapshot.currentTitle,
        );
      }

      useRealTime();
      expect(resolve(), isNull);

      useStudyTime();
      final snapshot = resolve();
      expect(snapshot, isNotNull);
      expect(snapshot!.customId, 'timetable_2026-07-02');
      expect(snapshot.isPreStart, isFalse);
      expect(snapshot.title, 'Mathe');
    });

    test('Ablaufplan: Termin läuft zur Studienzeit', () {
      final event = ScheduleLiveActivityEvent(
        id: 'konzert',
        eventName: 'Konzert',
        startTime: DateTime(2026, 7, 2, 8),
        endTime: DateTime(2026, 7, 2, 10),
      );

      useRealTime();
      expect(
        ScheduleLiveActivityResolver.resolveFromEvent(
          event: event,
          filters: filters,
        ),
        isNull,
      );

      useStudyTime();
      final snapshot = ScheduleLiveActivityResolver.resolveFromEvent(
        event: event,
        filters: filters,
      );
      expect(snapshot, isNotNull);
      expect(snapshot!.currentTitle, 'Konzert');
    });
  });
}

typedef TimetableLiveActivitySnapshotProbe = ({
  String customId,
  bool isPreStart,
  String title,
});
