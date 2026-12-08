import 'dart:async';

import 'package:chronoapp/core/database/database_provider.dart';
import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/live_activity/data/schedule_segment_timer_scheduler.dart';
import 'package:chronoapp/features/calendar/live_activity/data/study_live_activity_push_store.dart';
import 'package:chronoapp/features/calendar/live_activity/domain/study_live_activity_plan.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_accent_overrides_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/subjects_providers.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/data/timetable_live_activity_data_source.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/data/timetable_live_activity_local_scheduler.dart';
import 'package:chronoapp/features/calendar/live_activity/data/schedule_live_activity_service_provider.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/data/timetable_live_activity_service.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/domain/timetable_live_activity_resolver.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/domain/timetable_live_activity_snapshot.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/timetable_live_activity_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Steuert Start/Ende der Stundenplan-Live-Activity (voller Tagesplan im Payload).
class TimetableLiveActivityCoordinator {
  TimetableLiveActivityCoordinator({
    required TimetableLiveActivityDataSource dataSource,
    required TimetableLiveActivityService service,
    required TimetableLiveActivityLocalScheduler localScheduler,
    required ScheduleSegmentTimerScheduler segmentTimerScheduler,
    required Ref ref,
    StudyLiveActivityPushStore? studyPushStore,
  }) : _dataSource = dataSource,
       _service = service,
       _localScheduler = localScheduler,
       _segmentTimerScheduler = segmentTimerScheduler,
       _ref = ref,
       _studyPushStore = studyPushStore;

  final TimetableLiveActivityDataSource _dataSource;
  final TimetableLiveActivityService _service;
  final TimetableLiveActivityLocalScheduler _localScheduler;
  final ScheduleSegmentTimerScheduler _segmentTimerScheduler;
  final Ref _ref;
  final StudyLiveActivityPushStore? _studyPushStore;

  /// Zuletzt gespeicherter Plan je Activity (Studienzeit, R12).
  final Map<String, String> _studyPlanSignatures = {};

  final Set<String> _activeCustomIds = {};
  final Map<String, String> _lastContentFingerprint = {};
  StreamSubscription<void>? _dbSub;
  ProviderSubscription<CalendarFiltersState>? _filterSub;
  bool _running = false;
  bool _syncRunning = false;
  bool _syncAgain = false;

  bool get isRunning => _running;

  /// `true`, solange die App eine Stundenplan-Activity führt.
  bool get hasActiveActivity => _activeCustomIds.isNotEmpty;

  static TimetableLiveActivityCoordinator? instance;

  /// Vergisst die geführte Activity, damit der nächste Abgleich sie neu
  /// anlegt (nach „Alle Live Activities beenden“ oder neuer Studienzeit).
  void forgetActivity() {
    _activeCustomIds.clear();
    _lastContentFingerprint.clear();
    _studyPlanSignatures.clear();
  }

  Future<void> start() async {
    if (_running) return;
    final enabled = await _service.init();
    if (!enabled) return;

    await _localScheduler.init(onPayload: handleLocalNotificationPayload);
    _running = true;

    _dbSub = watchTimetableCalendarChanges(_ref.read(dbProvider)).listen((_) {
      unawaited(_refresh());
    });

    _filterSub = _ref.listen(calendarFiltersProvider, (previous, next) {
      if (previous != next) {
        unawaited(_refresh());
      }
    });

    unawaited(_refresh());
  }

  Future<void> refreshNow() async {
    if (!_running) return;
    await _refresh();
    await _reconcileActiveState();
  }

  Future<void> dispose() async {
    _running = false;
    await _dbSub?.cancel();
    _filterSub?.close();
    _dbSub = null;
    _filterSub = null;
    _segmentTimerScheduler.dispose();
    await _localScheduler.cancelAll();
    forgetActivity();
  }

  Future<void> handleLocalNotificationPayload(String payload) async {
    final parts = payload.split('|');
    if (parts.length != 2) return;
    final dayDateKey = parts[0];
    if (parts[1] == TimetableLiveActivityLocalScheduler.endPayloadMarker) {
      await _endForDay(dayDateKey);
      return;
    }
    await _activateForDay(dayDateKey);
  }

  Future<void> handleFcmData(Map<String, String> data) async {
    final type = data['type'];
    if (type != 'timetable_live_activity') return;
    // Server-Pushes rechnen mit echter Zeit; unter einer Studienzeit
    // steuert nur die App die Activity (R12).
    if (AppClock.isSimulated) return;

    final event = data['event'] ?? 'update';
    final dayDateKey = data['day_date'] ?? data['event_id'];
    if (dayDateKey == null || dayDateKey.isEmpty) return;

    if (event == 'end') {
      await _endForDay(dayDateKey, customId: data['activity_id']);
      return;
    }

    await _activateForDay(dayDateKey);
  }

  Future<void> _refresh() async {
    if (!_running) return;

    final now = AppClock.now();
    final today = AppDateTime.localDay(now);
    final dayAfterTomorrow = AppDateTime.addLocalCalendarDays(today, 2);
    final filters = _ref.read(calendarFiltersProvider);

    final starts = await _dataSource.upcomingActivityStarts(
      rangeStart: today,
      rangeEndExclusive: dayAfterTomorrow,
      filters: filters,
    );
    final ends = await _dataSource.upcomingDayEnds(
      rangeStart: today,
      rangeEndExclusive: dayAfterTomorrow,
      filters: filters,
    );
    final boundaries = await _dataSource.upcomingSegmentBoundaries(
      rangeStart: today,
      rangeEndExclusive: dayAfterTomorrow,
      filters: filters,
    );

    await _localScheduler.reschedule(
      starts: starts
          .map((s) => (dayDateKey: s.dayDateKey, start: s.at))
          .toList(),
      ends: ends.map((e) => (dayDateKey: e.dayDateKey, end: e.end)).toList(),
    );

    _segmentTimerScheduler.reschedule(
      starts: [
        ...starts.map(
          (s) => (
            eventId: s.dayDateKey,
            scheduleId: 'start',
            at: AppDateTime.toLocal(s.at),
          ),
        ),
        ...boundaries.map(
          (b) => (
            eventId: b.dayDateKey,
            scheduleId: b.segmentId,
            at: AppDateTime.toLocal(b.at),
          ),
        ),
      ],
      dayEnds: ends
          .map((e) => (eventId: e.dayDateKey, at: AppDateTime.toLocal(e.end)))
          .toList(),
      onSegmentStart: (dayDateKey) {
        unawaited(_activateForDay(dayDateKey));
      },
      onDayEnd: (dayDateKey) {
        unawaited(_endForDay(dayDateKey));
      },
    );

    await _reconcileActiveState();
  }

  Future<void> _reconcileActiveState() async {
    if (_syncRunning) {
      _syncAgain = true;
      return;
    }
    _syncRunning = true;
    try {
      do {
        _syncAgain = false;
        await _reconcileActiveStateLocked();
      } while (_syncAgain && _running);
    } finally {
      _syncRunning = false;
    }
  }

  Future<void> _reconcileActiveStateLocked() async {
    if (!_running) return;

    final now = AppClock.now();
    final today = AppDateTime.localDay(now);
    final dayDateKey = timetableDayDateKey(today);
    final customId = liveActivityCustomIdForTimetableDay(dayDateKey);

    final snapshot = await _resolveSnapshot(day: today, now: now);
    if (snapshot != null) {
      await _applySnapshotIfNeeded(snapshot);
      _activeCustomIds
        ..clear()
        ..add(customId);
      await _planStudyUpdates(day: today, snapshot: snapshot, now: now);
      return;
    }

    if (_activeCustomIds.contains(customId)) {
      await _service.end(customId);
      _activeCustomIds.remove(customId);
      _lastContentFingerprint.remove(customId);
      await _removeStudyPlan(customId);
    }
  }

  /// Unter einer Studienzeit: Stundenwechsel des Tages im Backend ablegen,
  /// damit sie auch bei gesperrtem Handy ankommen (R12).
  Future<void> _planStudyUpdates({
    required DateTime day,
    required TimetableLiveActivitySnapshot snapshot,
    required DateTime now,
  }) async {
    final store = _studyPushStore;
    if (store == null || !AppClock.isSimulated) return;

    final entries = await _dataSource.entriesForDay(day);
    final filters = _ref.read(calendarFiltersProvider);
    final plan = planStudyLiveActivityUpdates(
      boundaries: [
        for (final segment in snapshot.segments) ...[
          DateTime.fromMillisecondsSinceEpoch(segment.startMs),
          DateTime.fromMillisecondsSinceEpoch(segment.endMs),
        ],
      ],
      now: now,
      resolveAt: (at) {
        final state = TimetableLiveActivityResolver.resolve(
          day: day,
          entries: entries,
          filters: filters,
          resolveAccent: _resolveAccent,
          now: at,
        );
        if (state == null) return null;
        return (
          payload: state.toActivityPayload(),
          fingerprint: state.contentFingerprint,
        );
      },
    );

    final signature = studyLiveActivityPlanSignature(plan);
    if (_studyPlanSignatures[snapshot.customId] == signature) return;
    _studyPlanSignatures[snapshot.customId] = signature;
    await store.replacePlan(snapshot.customId, plan);
  }

  Future<void> _removeStudyPlan(String customId) async {
    if (_studyPlanSignatures.remove(customId) == null) return;
    await _studyPushStore?.removePlan(customId);
  }

  Future<void> _activateForDay(String dayDateKey) async {
    if (_syncRunning) {
      _syncAgain = true;
      return;
    }

    final day = _parseDayDateKey(dayDateKey);
    if (day == null) return;

    final snapshot = await _resolveSnapshot(day: day);
    if (snapshot == null) return;

    await _applySnapshot(snapshot);
    _activeCustomIds.add(snapshot.customId);
    _lastContentFingerprint[snapshot.customId] = snapshot.contentFingerprint;
  }

  Future<void> _endForDay(String dayDateKey, {String? customId}) async {
    final id = customId ?? liveActivityCustomIdForTimetableDay(dayDateKey);
    await _service.end(id);
    _activeCustomIds.remove(id);
    _lastContentFingerprint.remove(id);
    await _removeStudyPlan(id);
  }

  Future<void> _applySnapshotIfNeeded(
    TimetableLiveActivitySnapshot snapshot,
  ) async {
    final lastFingerprint = _lastContentFingerprint[snapshot.customId];
    if (_activeCustomIds.contains(snapshot.customId) &&
        lastFingerprint == snapshot.contentFingerprint) {
      return;
    }
    await _applySnapshot(snapshot);
    _lastContentFingerprint[snapshot.customId] = snapshot.contentFingerprint;
  }

  Future<void> _applySnapshot(TimetableLiveActivitySnapshot snapshot) async {
    final activitiesEnabled = await _service.areActivitiesEnabled();
    if (!activitiesEnabled) return;
    await _service.createOrUpdate(snapshot);
  }

  Future<TimetableLiveActivitySnapshot?> _resolveSnapshot({
    required DateTime day,
    DateTime? now,
  }) async {
    final entries = await _dataSource.entriesForDay(day);
    final filters = _ref.read(calendarFiltersProvider);

    return TimetableLiveActivityResolver.resolve(
      day: day,
      entries: entries,
      filters: filters,
      resolveAccent: (entry) => _resolveAccent(entry),
      now: now,
    );
  }

  Color _resolveAccent(CalendarEntry entry) {
    if (entry.type == CalendarEntryType.lesson && entry.subjectId != null) {
      final subjectOverrides =
          _ref.read(subjectAccentOverridesProvider).value ??
          const <String, Color>{};
      final subjectOverride = subjectOverrides[entry.subjectId!];
      if (subjectOverride != null) return subjectOverride;
      return entry.accentColor;
    }

    final overrides = _ref.read(calendarAccentOverridesProvider);
    return overrides[entry.type] ?? entry.accentColor;
  }

  DateTime? _parseDayDateKey(String dayDateKey) {
    final parts = dayDateKey.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    return DateTime(year, month, day);
  }
}

final timetableLiveActivityCoordinatorProvider =
    Provider<TimetableLiveActivityCoordinator>((ref) {
      ref.keepAlive();
      return TimetableLiveActivityCoordinator(
        dataSource: TimetableLiveActivityDataSource(
          ref.watch(calendarRepositoryProvider),
        ),
        service: TimetableLiveActivityService(
          sharedService: ref.watch(scheduleLiveActivityServiceProvider),
        ),
        localScheduler: TimetableLiveActivityLocalScheduler(),
        segmentTimerScheduler: ScheduleSegmentTimerScheduler(),
        ref: ref,
        studyPushStore: ref.watch(studyLiveActivityPushStoreProvider),
      );
    });
