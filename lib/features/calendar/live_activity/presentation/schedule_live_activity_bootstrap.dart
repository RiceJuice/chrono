import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/time/app_clock.dart';
import '../../../login/presentation/providers/profile_gate_notifier.dart';
import '../data/schedule_live_activity_service_provider.dart';
import '../data/study_live_activity_push_store.dart';
import 'schedule_list_filter_provider.dart';
import 'schedule_live_activity_coordinator.dart';
import 'schedule_live_activity_deep_link_handler.dart';
import '../../timetable_live_activity/presentation/timetable_live_activity_coordinator.dart';

/// Ergebnis von „Live Activity jetzt starten“ im Menü „Studienmodus“.
enum StudyLiveActivityStartResult {
  /// Mindestens eine Activity läuft.
  started,

  /// Zur geltenden Zeit gibt es keine Stunde und keinen Ablaufplan.
  nothingDue,

  /// Live Activities sind auf dem Gerät ausgeschaltet.
  disabled,

  /// Nicht angemeldet oder Plattform ohne Live Activities.
  unavailable,
}

/// Startet Live-Activity-Coordinator nach Login/Profil-Gate.
///
/// Studienversion R12: Unter einer Studienzeit startet zusätzlich der
/// Ablaufplan-Coordinator. Eine neue Studienzeit beendet alle laufenden
/// Activities und startet die passenden neu; „Übernehmen“ im Menü
/// „Studienmodus“ ruft danach zusätzlich [startNow] auf.
class ScheduleLiveActivityBootstrap with WidgetsBindingObserver {
  ScheduleLiveActivityBootstrap({
    required ProfileGateNotifier profileGate,
    required WidgetRef ref,
    required GoRouter router,
  }) : _profileGate = profileGate,
       _ref = ref,
       _router = router {
    WidgetsBinding.instance.addObserver(this);
    _profileGate.addListener(_onProfileGateChanged);
    _clockSub = _ref.listenManual<Duration>(appClockProvider, (previous, next) {
      if (previous != next) {
        final change = _onStudyTimeChanged(next);
        _clockChange = change;
        unawaited(change);
      }
    });
    _onProfileGateChanged();
  }

  final ProfileGateNotifier _profileGate;
  final WidgetRef _ref;
  final GoRouter _router;
  ScheduleLiveActivityDeepLinkHandler? _deepLinkHandler;
  TimetableLiveActivityCoordinator? _timetableCoordinator;
  ScheduleLiveActivityCoordinator? _scheduleCoordinator;
  ProviderSubscription<Duration>? _clockSub;

  /// Laufender Neustart nach einer neuen Studienzeit; [startNow] wartet ihn
  /// ab, damit beide sich nicht überholen.
  Future<void>? _clockChange;

  /// Nach „Alle Live Activities beenden“ startet die App keine Activity, bis
  /// „Live Activity jetzt starten“, eine neue Studienzeit oder ein Neustart.
  bool _paused = false;

  /// Unter einer Studienzeit einmal je Prozess die Tokens der eigenen
  /// Gerätezeile leeren.
  bool _tokensClearedForStudy = false;

  static ScheduleLiveActivityBootstrap? _instance;

  static void start({
    required ProfileGateNotifier profileGate,
    required WidgetRef ref,
    required GoRouter router,
  }) {
    // Live Activities / Benachrichtigungs-Timer gibt es nur auf iOS/Android.
    if (kIsWeb) return;
    _instance?.dispose();
    _instance = ScheduleLiveActivityBootstrap(
      profileGate: profileGate,
      ref: ref,
      router: router,
    );
    unawaited(_instance!._startDeepLinkHandler());
  }

  static void disposeInstance() {
    final instance = _instance;
    _instance = null;
    unawaited(instance?._deepLinkHandler?.dispose());
    unawaited(instance?._timetableCoordinator?.dispose());
    unawaited(instance?._scheduleCoordinator?.dispose());
    instance?.dispose();
  }

  /// Laufende Instanz (für das Menü „Studienmodus“).
  static ScheduleLiveActivityBootstrap? get current => _instance;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_ensureCoordinator());
    }
  }

  Future<void> _startDeepLinkHandler() async {
    _deepLinkHandler ??= ScheduleLiveActivityDeepLinkHandler(
      router: _router,
      ref: _ref,
    );
    await _deepLinkHandler!.start();
  }

  void _onProfileGateChanged() {
    if (!_profileGate.isReady) return;
    if (!_profileGate.data.hasSession) return;
    unawaited(_ensureCoordinator());
  }

  bool get _hasSession => _profileGate.isReady && _profileGate.data.hasSession;

  Future<void> _ensureCoordinator() async {
    if (!_hasSession || _paused) return;

    try {
      final service = _ref.read(scheduleLiveActivityServiceProvider);
      final repository = _ref.read(scheduleLiveActivityRepositoryProvider);
      service.onLiveActivityPushToken = (token) {
        unawaited(repository.syncLiveActivityPushToken(token));
      };
      service.onPushToStartToken = (token) {
        unawaited(repository.syncPushToStartToken(token));
      };
      final studyPushStore = _ref.read(studyLiveActivityPushStoreProvider);
      service.onStudyActivityToken = (activityId, token) {
        unawaited(studyPushStore.saveToken(activityId, token));
      };

      service.onUrlScheme = _deepLinkHandler?.handleUrlSchemeData;

      if (AppClock.isSimulated && !_tokensClearedForStudy) {
        _tokensClearedForStudy = true;
        unawaited(repository.clearLiveActivityTokens());
      }

      final timetableCoordinator = _ref.read(
        timetableLiveActivityCoordinatorProvider,
      );
      _timetableCoordinator = timetableCoordinator;
      TimetableLiveActivityCoordinator.instance = timetableCoordinator;

      if (!timetableCoordinator.isRunning) {
        await timetableCoordinator.start();
      } else {
        await timetableCoordinator.refreshNow();
      }

      await _ensureScheduleCoordinator();
      return;
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[LiveActivity] bootstrap failed: $e\n$st');
      }
    }
  }

  /// Ablaufplan-Activities startet die App nur unter einer Studienzeit (R12).
  Future<void> _ensureScheduleCoordinator() async {
    final scheduleCoordinator = _ref.read(
      scheduleLiveActivityCoordinatorProvider,
    );
    if (!AppClock.isSimulated) {
      if (scheduleCoordinator.isRunning) await scheduleCoordinator.dispose();
      ScheduleLiveActivityCoordinator.instance = null;
      _scheduleCoordinator = null;
      return;
    }

    _scheduleCoordinator = scheduleCoordinator;
    ScheduleLiveActivityCoordinator.instance = scheduleCoordinator;
    if (!scheduleCoordinator.isRunning) {
      await scheduleCoordinator.start(
        onUrlScheme: _deepLinkHandler?.handleUrlSchemeData,
      );
    }
    await scheduleCoordinator.refreshNow();
  }

  Future<void> _stopCoordinators() async {
    await _timetableCoordinator?.dispose();
    await _scheduleCoordinator?.dispose();
  }

  /// Neue Studienzeit oder „Echte Zeit“: alles beenden, Tokens behandeln und
  /// die passenden Activities neu starten.
  Future<void> _onStudyTimeChanged(Duration offset) async {
    try {
      await _stopCoordinators();
      await _ref.read(scheduleLiveActivityServiceProvider).endAll();
      // Geplante Server-Updates der alten Studienzeit verwerfen.
      await _ref.read(studyLiveActivityPushStoreProvider).clearAll();

      final repository = _ref.read(scheduleLiveActivityRepositoryProvider);
      if (offset != Duration.zero) {
        _tokensClearedForStudy = true;
        await repository.clearLiveActivityTokens();
      } else {
        _tokensClearedForStudy = false;
        // Zurück zur echten Zeit: zurückgehaltenen Token wieder melden.
        final token = _ref
            .read(scheduleLiveActivityServiceProvider)
            .lastPushToStartToken;
        if (token != null) await repository.syncPushToStartToken(token);
      }
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[LiveActivity] study time change failed: $e\n$st');
      }
    }
    _paused = false;
    await _ensureCoordinator();
  }

  /// Menü „Studienmodus“: Activities zur geltenden Zeit sofort (neu) starten.
  Future<StudyLiveActivityStartResult> startNow() async {
    final pending = _clockChange;
    if (pending != null) await pending;
    if (!_hasSession) return StudyLiveActivityStartResult.unavailable;
    final service = _ref.read(scheduleLiveActivityServiceProvider);
    _paused = false;
    // Vergessen, damit auch eine weggewischte Activity neu erscheint.
    _timetableCoordinator?.forgetActivity();
    _scheduleCoordinator?.forgetActivities();
    await _ensureCoordinator();

    if (!await service.init()) return StudyLiveActivityStartResult.unavailable;
    if (!await service.areActivitiesEnabled()) {
      return StudyLiveActivityStartResult.disabled;
    }
    final running =
        (_timetableCoordinator?.hasActiveActivity ?? false) ||
        (_scheduleCoordinator?.hasActiveActivities ?? false);
    return running
        ? StudyLiveActivityStartResult.started
        : StudyLiveActivityStartResult.nothingDue;
  }

  /// Menü „Studienmodus“: Alle Live Activities beenden. Bis „Live Activity
  /// jetzt starten“, einer neuen Studienzeit oder einem Neustart startet die
  /// App keine neue Activity.
  Future<void> endAll() async {
    _paused = true;
    await _stopCoordinators();
    await _ref.read(scheduleLiveActivityServiceProvider).endAll();
    await _ref.read(studyLiveActivityPushStoreProvider).clearAll();
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _profileGate.removeListener(_onProfileGateChanged);
    _clockSub?.close();
    _clockSub = null;
    unawaited(_deepLinkHandler?.dispose());
    _deepLinkHandler = null;
  }
}
