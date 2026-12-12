import 'dart:async';

import 'package:chronoapp/core/database/database_provider.dart';
import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_accent_overrides_provider.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/providers/subjects_providers.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/data/timetable_live_activity_data_source.dart';
import 'package:chronoapp/features/calendar/live_activity/data/schedule_live_activity_service_provider.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/data/timetable_live_activity_service.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/domain/timetable_live_activity_resolver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hält die Stundenplan-Live-Activity aktuell, solange die App läuft.
///
/// Start, Stundenwechsel und Ende im Hintergrund kommen per Push vom Server
/// (live_activity_tick). Die App plant deshalb keine Benachrichtigungen,
/// sondern nur einen einzigen Timer bis zur nächsten Stundengrenze.
class TimetableLiveActivityCoordinator {
  TimetableLiveActivityCoordinator({
    required TimetableLiveActivityDataSource dataSource,
    required TimetableLiveActivityService service,
    required Ref ref,
  }) : _dataSource = dataSource,
       _service = service,
       _ref = ref;

  /// Sammelt Änderungs-Bursts (z. B. beim Sync) zu einem Abgleich.
  static const Duration _changeDebounce = Duration(seconds: 2);

  final TimetableLiveActivityDataSource _dataSource;
  final TimetableLiveActivityService _service;
  final Ref _ref;

  String? _activeCustomId;
  String? _lastFingerprint;
  Timer? _boundaryTimer;
  Timer? _changeTimer;
  StreamSubscription<void>? _dbSub;
  ProviderSubscription<CalendarFiltersState>? _filterSub;
  bool _running = false;
  bool _disposed = false;
  bool _syncRunning = false;
  bool _syncAgain = false;

  bool get isRunning => _running;

  static TimetableLiveActivityCoordinator? instance;

  Future<void> start() async {
    if (_running || _disposed) return;
    final enabled = await _service.init();
    // Waehrend init kann der Provider entsorgt worden sein: Ref nicht mehr nutzen.
    if (!enabled || _disposed) return;
    _running = true;

    _dbSub = watchTimetableCalendarChanges(
      _ref.read(dbProvider),
    ).listen((_) => _syncSoon());
    _filterSub = _ref.listen(calendarFiltersProvider, (previous, next) {
      if (previous != next) _syncSoon();
    });

    await refreshNow();
  }

  /// Sofortiger Abgleich, z. B. nach App-Resume.
  Future<void> refreshNow() async {
    if (!_running) return;
    if (_syncRunning) {
      _syncAgain = true;
      return;
    }
    _syncRunning = true;
    try {
      do {
        _syncAgain = false;
        await _sync();
      } while (_syncAgain && _running);
    } finally {
      _syncRunning = false;
    }
  }

  /// Push im Vordergrund (Android): lokal neu abgleichen.
  Future<void> handleFcmData(Map<String, String> data) async {
    if (data['type'] != 'timetable_live_activity') return;
    await refreshNow();
  }

  Future<void> dispose() async {
    _disposed = true;
    _running = false;
    if (identical(instance, this)) instance = null;
    _boundaryTimer?.cancel();
    _changeTimer?.cancel();
    await _dbSub?.cancel();
    _filterSub?.close();
    _boundaryTimer = null;
    _changeTimer = null;
    _dbSub = null;
    _filterSub = null;
  }

  void _syncSoon() {
    _changeTimer?.cancel();
    _changeTimer = Timer(_changeDebounce, () => unawaited(refreshNow()));
  }

  Future<void> _sync() async {
    final now = DateTime.now();
    final today = AppDateTime.localDay(now);
    final entries = await _dataSource.entriesForDay(today);
    // Nach dem await kann dispose() gelaufen sein; dann ist der Ref ungueltig.
    if (_disposed) return;
    final filters = _ref.read(calendarFiltersProvider);

    final snapshot = TimetableLiveActivityResolver.resolve(
      day: today,
      entries: entries,
      filters: filters,
      resolveAccent: _resolveAccent,
      now: now,
    );

    if (snapshot != null) {
      final unchanged =
          _activeCustomId == snapshot.customId &&
          _lastFingerprint == snapshot.contentFingerprint;
      if (!unchanged && await _service.areActivitiesEnabled()) {
        if (_disposed) return;
        await _service.createOrUpdate(snapshot);
        _activeCustomId = snapshot.customId;
        _lastFingerprint = snapshot.contentFingerprint;
      }
    } else if (_activeCustomId != null) {
      await _service.end(_activeCustomId!);
      _activeCustomId = null;
      _lastFingerprint = null;
    }

    _scheduleBoundary(
      TimetableLiveActivityResolver.nextBoundaryAfter(
        day: today,
        entries: entries,
        filters: filters,
        now: now,
      ),
    );
  }

  void _scheduleBoundary(DateTime? at) {
    _boundaryTimer?.cancel();
    _boundaryTimer = null;
    if (at == null || !_running) return;
    final delay = at.difference(DateTime.now());
    _boundaryTimer = Timer(
      delay.isNegative ? Duration.zero : delay,
      () => unawaited(refreshNow()),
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
}

final timetableLiveActivityCoordinatorProvider =
    Provider<TimetableLiveActivityCoordinator>((ref) {
      ref.keepAlive();
      final coordinator = TimetableLiveActivityCoordinator(
        dataSource: TimetableLiveActivityDataSource(
          ref.watch(calendarRepositoryProvider),
        ),
        service: TimetableLiveActivityService(
          sharedService: ref.watch(scheduleLiveActivityServiceProvider),
        ),
        ref: ref,
      );
      // Wird der Provider neu gebaut, darf der alte Koordinator nicht mit
      // ungueltigem Ref weiterlaufen.
      ref.onDispose(() => unawaited(coordinator.dispose()));
      return coordinator;
    });
