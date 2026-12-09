import 'package:chronoapp/core/study/study_mode_sheet.dart';
import 'package:chronoapp/core/study/study_time_section.dart';
import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/features/calendar/live_activity/presentation/schedule_live_activity_bootstrap.dart';
import 'package:chronoapp/features/calendar/live_activity/presentation/study_live_activity_section.dart';
import 'package:chronoapp/core/time/app_clock_rebuild_scope.dart';
import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingControls implements StudyLiveActivityControls {
  final calls = <String>[];

  @override
  Future<StudyLiveActivityStartResult> startNow() async {
    calls.add('start');
    return StudyLiveActivityStartResult.started;
  }

  @override
  Future<void> endAll() async => calls.add('endAll');
}

class _FakeRealClock {
  _FakeRealClock(this.now);
  DateTime now;
}

Future<ProviderContainer> _pumpSheet(
  WidgetTester tester, {
  TargetPlatform platform = TargetPlatform.iOS,
  _RecordingControls? controls,
}) async {
  final container = ProviderContainer(
    overrides: [
      studyLiveActivityControlsProvider.overrideWithValue(
        controls ?? _RecordingControls(),
      ),
    ],
  );
  addTearDown(container.dispose);
  tester.view.physicalSize = const Size(393, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: ThemeData(platform: platform),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showStudyModeSheet(context),
                child: const Text('öffnen'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('öffnen'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  return container;
}

Future<void> _pick(
  WidgetTester tester,
  Key rowKey,
  Key wheelKey,
  DateTime value,
) async {
  await tester.tap(find.byKey(rowKey));
  await tester.pump();
  final picker = tester.widget<CupertinoDatePicker>(
    find.descendant(
      of: find.byKey(wheelKey),
      matching: find.byType(CupertinoDatePicker),
    ),
  );
  picker.onDateTimeChanged(value);
  await tester.pump();
}

Future<void> _apply(WidgetTester tester) async {
  await tester.tap(find.byKey(StudyModeSheet.applyButtonKey));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Liest „heute“ beim Aufbau, ohne einen Provider zu beobachten.
class _TodayLabel extends StatelessWidget {
  const _TodayLabel();

  @override
  Widget build(BuildContext context) {
    final today = AppDateTime.todayLocal();
    return Text(
      '${today.day}.${today.month}.',
      textDirection: TextDirection.ltr,
    );
  }
}

void main() {
  late _FakeRealClock real;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    real = _FakeRealClock(DateTime(2026, 12, 5, 10));
    AppClock.debugReset();
    AppClock.debugOverride(realNow: () => real.now);
  });

  tearDown(AppClock.debugReset);

  testWidgets('zeigt die geltende App-Zeit, die mitläuft', (tester) async {
    await _pumpSheet(tester);

    expect(find.text('Studienmodus'), findsOneWidget);
    expect(find.text('Sa 05.12.2026, 10:00:00'), findsOneWidget);
    expect(find.text('Es gilt die echte Zeit'), findsOneWidget);
    // Ohne Studienzeit gibt es nichts zurückzusetzen.
    expect(find.text('Echte Zeit'), findsNothing);
    // Räder sind zu, bis eine Zeile angetippt wird.
    expect(find.byType(CupertinoDatePicker), findsNothing);

    real.now = real.now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Sa 05.12.2026, 10:00:01'), findsOneWidget);
  });

  testWidgets('„Übernehmen“ setzt die Zeit, schließt und startet die Live '
      'Activity', (tester) async {
    final controls = _RecordingControls();
    await _pumpSheet(tester, controls: controls);

    await _pick(
      tester,
      StudyTimeSection.dateRowKey,
      StudyTimeSection.dateWheelKey,
      DateTime(2026, 7, 11),
    );
    await _pick(
      tester,
      StudyTimeSection.timeRowKey,
      StudyTimeSection.timeWheelKey,
      DateTime(2026, 12, 5, 12, 30),
    );
    expect(find.text('Sa 11.07.2026'), findsOneWidget);
    expect(find.text('12:30'), findsOneWidget);
    expect(AppClock.isSimulated, isFalse);

    await _apply(tester);

    expect(AppClock.now(), DateTime(2026, 7, 11, 12, 30));
    expect(find.byType(StudyModeSheet), findsNothing);
    expect(controls.calls, ['start']);
    expect(
      find.text(
        'Studienzeit gilt ab Sa 11.07.2026, 12:30. Live Activity läuft',
      ),
      findsOneWidget,
    );
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getInt(kStudyTimeOffsetPreferenceKey), isNotNull);
  });

  testWidgets('Android öffnet die Material-Picker statt der Räder', (
    tester,
  ) async {
    await _pumpSheet(tester, platform: TargetPlatform.android);

    await tester.tap(find.byKey(StudyTimeSection.dateRowKey));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(find.byType(CupertinoDatePicker), findsNothing);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(StudyTimeSection.timeRowKey));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
  });

  testWidgets('Schließen verwirft die Auswahl', (tester) async {
    await _pumpSheet(tester);
    await _pick(
      tester,
      StudyTimeSection.dateRowKey,
      StudyTimeSection.dateWheelKey,
      DateTime(2026, 7, 11),
    );

    await tester.tap(find.byKey(StudyModeSheet.closeButtonKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(StudyModeSheet), findsNothing);
    expect(AppClock.isSimulated, isFalse);
  });

  testWidgets('„Echte Zeit“ stellt alles zurück', (tester) async {
    await _pumpSheet(tester);
    await _pick(
      tester,
      StudyTimeSection.dateRowKey,
      StudyTimeSection.dateWheelKey,
      DateTime(2026, 7, 11),
    );
    await _apply(tester);
    expect(AppClock.isSimulated, isTrue);

    await tester.tap(find.text('öffnen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Es gilt die Studienzeit'), findsOneWidget);
    await tester.tap(find.text('Echte Zeit'));
    await tester.pump();

    expect(AppClock.isSimulated, isFalse);
    expect(find.text('Sa 05.12.2026, 10:00:00'), findsOneWidget);
    expect(find.text('Es gilt die echte Zeit'), findsOneWidget);
    expect(find.text('Sa 05.12.2026'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.containsKey(kStudyTimeOffsetPreferenceKey), isFalse);
  });

  testWidgets('neue Studienzeit baut die Oberfläche sofort neu auf', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AppClockRebuildScope(child: Center(child: _TodayLabel())),
      ),
    );
    expect(find.text('5.12.'), findsOneWidget);

    await container
        .read(appClockProvider.notifier)
        .setAppTime(DateTime(2026, 7, 11, 12, 30));
    await tester.pump();
    expect(find.text('11.7.'), findsOneWidget);

    await container.read(appClockProvider.notifier).useRealTime();
    await tester.pump();
    expect(find.text('5.12.'), findsOneWidget);
  });

  test('Format der Zeit', () {
    expect(formatStudyDay(DateTime(2026, 7, 11, 12, 30)), 'Sa 11.07.2026');
    expect(formatStudyClock(DateTime(2026, 7, 11, 8, 5)), '08:05');
    expect(
      formatStudyTime(DateTime(2026, 7, 11, 12, 30)),
      'Sa 11.07.2026, 12:30:00',
    );
    expect(
      formatStudyTime(DateTime(2026, 12, 14, 8, 5, 9)),
      'Mo 14.12.2026, 08:05:09',
    );
  });
}
