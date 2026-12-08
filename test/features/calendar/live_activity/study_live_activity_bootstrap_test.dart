import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/features/calendar/live_activity/data/schedule_live_activity_repository.dart';
import 'package:chronoapp/features/calendar/live_activity/data/schedule_live_activity_service.dart';
import 'package:chronoapp/features/calendar/live_activity/data/schedule_live_activity_service_provider.dart';
import 'package:chronoapp/features/calendar/live_activity/data/study_live_activity_push_store.dart';
import 'package:chronoapp/features/calendar/live_activity/domain/study_live_activity_plan.dart';
import 'package:chronoapp/features/calendar/live_activity/presentation/schedule_list_filter_provider.dart';
import 'package:chronoapp/features/calendar/live_activity/presentation/schedule_live_activity_bootstrap.dart';
import 'package:chronoapp/features/calendar/live_activity/presentation/schedule_live_activity_coordinator.dart';
import 'package:chronoapp/features/calendar/timetable_live_activity/presentation/timetable_live_activity_coordinator.dart';
import 'package:chronoapp/features/login/domain/models/profile_gate_data.dart';
import 'package:chronoapp/features/login/presentation/providers/profile_gate_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:live_activities/models/url_scheme_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_live_activities.dart';

/// Studienversion R12: Eine neue Studienzeit beendet laufende Activities und
/// startet die passenden neu; das Menü kann alles beenden und neu starten.
void main() {
  final realNow = DateTime(2026, 12, 5, 10);
  final studyTime = DateTime(2026, 7, 2, 8, 15);

  late FakeLiveActivities plugin;
  late ScheduleLiveActivityService service;
  late _FakeTimetableCoordinator timetable;
  late _FakeScheduleCoordinator schedule;
  late _FakeRepository repository;
  late _FakePushStore pushStore;
  late ProviderContainer container;
  ScheduleLiveActivityBootstrap? bootstrap;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppClock.debugOverride(realNow: () => realNow, offset: Duration.zero);
    ScheduleLiveActivityService.debugSupportsLiveActivities = true;
    plugin = FakeLiveActivities();
    service = ScheduleLiveActivityService(plugin: plugin);
    await service.init();
    timetable = _FakeTimetableCoordinator();
    schedule = _FakeScheduleCoordinator();
    repository = _FakeRepository();
    pushStore = _FakePushStore();
  });

  tearDown(() {
    bootstrap?.dispose();
    bootstrap = null;
    ScheduleLiveActivityService.debugSupportsLiveActivities = null;
    AppClock.debugReset();
  });

  Future<void> pumpBootstrap(WidgetTester tester) async {
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, _) => const SizedBox())],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          scheduleLiveActivityServiceProvider.overrideWithValue(service),
          timetableLiveActivityCoordinatorProvider.overrideWithValue(timetable),
          scheduleLiveActivityCoordinatorProvider.overrideWithValue(schedule),
          scheduleLiveActivityRepositoryProvider.overrideWithValue(repository),
          studyLiveActivityPushStoreProvider.overrideWithValue(pushStore),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            container = ProviderScope.containerOf(context);
            bootstrap ??= ScheduleLiveActivityBootstrap(
              profileGate: _FakeProfileGate(),
              ref: ref,
              router: router,
            );
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
  }

  testWidgets('ohne Studienzeit nur Stundenplan, Tokens bleiben', (
    tester,
  ) async {
    await pumpBootstrap(tester);

    expect(timetable.calls, ['start']);
    expect(schedule.calls, isEmpty);
    expect(repository.cleared, 0);
    expect(plugin.endAllCount, 0);
  });

  testWidgets('neue Studienzeit beendet alles und startet neu', (
    tester,
  ) async {
    await pumpBootstrap(tester);
    timetable.calls.clear();

    await container.read(appClockProvider.notifier).setAppTime(studyTime);
    await settle(tester);

    expect(plugin.endAllCount, 1);
    expect(timetable.calls, ['dispose', 'start']);
    expect(schedule.calls, ['start', 'refresh']);
    expect(repository.cleared, 1);
    expect(pushStore.clearAllCount, 1);
    expect(ScheduleLiveActivityCoordinator.instance, same(schedule));

    // Eine weitere Studienzeit: wieder beenden und neu starten.
    timetable.calls.clear();
    schedule.calls.clear();
    await container
        .read(appClockProvider.notifier)
        .setAppTime(studyTime.add(const Duration(hours: 2)));
    await settle(tester);

    expect(plugin.endAllCount, 2);
    expect(timetable.calls, ['dispose', 'start']);
    expect(schedule.calls, ['dispose', 'start', 'refresh']);
  });

  testWidgets('echte Zeit beendet Ablaufplan und meldet Token wieder', (
    tester,
  ) async {
    plugin.pushToStartTokens.add('push-to-start');
    await tester.pump();
    await pumpBootstrap(tester);
    await container.read(appClockProvider.notifier).setAppTime(studyTime);
    await settle(tester);
    expect(repository.syncedPushToStart, isEmpty);
    schedule.calls.clear();

    await container.read(appClockProvider.notifier).useRealTime();
    await settle(tester);

    expect(plugin.endAllCount, 2);
    expect(schedule.calls, ['dispose']);
    expect(schedule.isRunning, isFalse);
    expect(ScheduleLiveActivityCoordinator.instance, isNull);
    expect(repository.syncedPushToStart, ['push-to-start']);
    expect(pushStore.clearAllCount, 2);
  });

  testWidgets('Token einer Studien-Activity geht an den Store', (
    tester,
  ) async {
    await pumpBootstrap(tester);
    await container.read(appClockProvider.notifier).setAppTime(studyTime);
    await settle(tester);

    plugin.createdActivityId = 'activitykit-1';
    await service.createOrUpdatePayload('timetable_2026-07-02', {
      'kind': 'timetable',
    });
    plugin.emitToken('activitykit-1', 'abcdef');
    await settle(tester);

    expect(pushStore.tokens, ['study_timetable_2026-07-02=abcdef']);
  });

  testWidgets('Menü: beenden pausiert, jetzt starten startet neu', (
    tester,
  ) async {
    await pumpBootstrap(tester);
    await container.read(appClockProvider.notifier).setAppTime(studyTime);
    await settle(tester);
    timetable.calls.clear();
    schedule.calls.clear();

    await bootstrap!.endAll();
    expect(plugin.endAllCount, 2);
    expect(pushStore.clearAllCount, 2);
    expect(timetable.calls, ['dispose']);
    expect(schedule.calls, ['dispose']);

    // Rückkehr in die App startet nach „beenden“ nichts neu.
    bootstrap!.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await settle(tester);
    expect(timetable.calls, ['dispose']);

    timetable.active = true;
    final result = await bootstrap!.startNow();
    expect(result, StudyLiveActivityStartResult.started);
    expect(timetable.calls, ['dispose', 'forget', 'start']);
    expect(schedule.calls, ['dispose', 'forget', 'start', 'refresh']);
  });

  testWidgets('jetzt starten meldet, wenn nichts ansteht', (tester) async {
    await pumpBootstrap(tester);
    expect(
      await bootstrap!.startNow(),
      StudyLiveActivityStartResult.nothingDue,
    );

    plugin.enabled = false;
    expect(await bootstrap!.startNow(), StudyLiveActivityStartResult.disabled);
  });
}

class _FakeProfileGate extends ChangeNotifier implements ProfileGateNotifier {
  @override
  bool get isReady => true;

  @override
  ProfileGateData get data => _SignedInData();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SignedInData implements ProfileGateData {
  @override
  bool get hasSession => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTimetableCoordinator implements TimetableLiveActivityCoordinator {
  final calls = <String>[];
  var _running = false;
  var active = false;

  @override
  bool get isRunning => _running;

  @override
  bool get hasActiveActivity => active;

  @override
  Future<void> start() async {
    calls.add('start');
    _running = true;
  }

  @override
  Future<void> refreshNow() async => calls.add('refresh');

  @override
  Future<void> dispose() async {
    calls.add('dispose');
    _running = false;
  }

  @override
  void forgetActivity() => calls.add('forget');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeScheduleCoordinator implements ScheduleLiveActivityCoordinator {
  final calls = <String>[];
  var _running = false;

  @override
  bool get isRunning => _running;

  @override
  bool get hasActiveActivities => false;

  @override
  Future<void> start({void Function(UrlSchemeData data)? onUrlScheme}) async {
    calls.add('start');
    _running = true;
  }

  @override
  Future<void> refreshNow() async => calls.add('refresh');

  @override
  Future<void> dispose() async {
    calls.add('dispose');
    _running = false;
  }

  @override
  void forgetActivities() => calls.add('forget');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRepository implements ScheduleLiveActivityRepository {
  var cleared = 0;
  final syncedPushToStart = <String>[];

  @override
  Future<void> clearLiveActivityTokens() async => cleared++;

  @override
  Future<void> syncPushToStartToken(String token) async {
    if (AppClock.isSimulated) return;
    syncedPushToStart.add(token);
  }

  @override
  Future<void> syncLiveActivityPushToken(String token) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePushStore implements StudyLiveActivityPushStore {
  var clearAllCount = 0;
  final tokens = <String>[];

  @override
  Future<void> clearAll() async => clearAllCount++;

  @override
  Future<void> saveToken(String systemActivityId, String token) async {
    tokens.add('$systemActivityId=$token');
  }

  @override
  Future<void> replacePlan(
    String customId,
    List<StudyLiveActivityPlannedUpdate> updates,
  ) async {}

  @override
  Future<void> removePlan(String customId) async {}
}
