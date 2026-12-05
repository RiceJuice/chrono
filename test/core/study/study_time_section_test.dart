import 'package:chronoapp/core/study/study_time_section.dart';
import 'package:chronoapp/core/time/app_clock.dart';
import 'package:chronoapp/core/time/app_clock_rebuild_scope.dart';
import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRealClock {
  _FakeRealClock(this.now);
  DateTime now;
}

Future<ProviderContainer> _pumpSection(WidgetTester tester) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  tester.view.physicalSize = const Size(393, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: StudyTimeSection(),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return container;
}

Future<void> _pick(WidgetTester tester, Key wheelKey, DateTime value) async {
  final fieldKey = wheelKey == StudyTimeSection.dateWheelKey
      ? StudyTimeSection.dateFieldKey
      : StudyTimeSection.timeFieldKey;
  if (find.byKey(wheelKey).evaluate().isEmpty) {
    await tester.tap(find.byKey(fieldKey));
    await tester.pumpAndSettle();
  }
  final picker = tester.widget<CupertinoDatePicker>(
    find.descendant(
      of: find.byKey(wheelKey),
      matching: find.byType(CupertinoDatePicker),
    ),
  );
  picker.onDateTimeChanged(value);
  await tester.pump();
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
    await _pumpSection(tester);

    expect(find.text('Studienzeit'), findsOneWidget);
    expect(find.text('Sa 05.12.2026, 10:00:00'), findsOneWidget);
    expect(find.text('Es gilt die echte Zeit'), findsOneWidget);
    final realTimeButton = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Echte Zeit'),
    );
    expect(realTimeButton.onPressed, isNull);

    real.now = real.now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Sa 05.12.2026, 10:00:01'), findsOneWidget);
  });

  testWidgets('Studienzeit setzen wirkt sofort und wird gespeichert', (
    tester,
  ) async {
    await _pumpSection(tester);

    await _pick(tester, StudyTimeSection.dateWheelKey, DateTime(2026, 7, 11));
    await _pick(
      tester,
      StudyTimeSection.timeWheelKey,
      DateTime(2026, 12, 5, 12, 30),
    );
    await tester.tap(find.text('Studienzeit setzen'));
    await tester.pump();

    expect(AppClock.now(), DateTime(2026, 7, 11, 12, 30));
    expect(find.text('Sa 11.07.2026, 12:30:00'), findsOneWidget);
    expect(find.text('Es gilt die Studienzeit'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getInt(kStudyTimeOffsetPreferenceKey), isNotNull);
  });

  testWidgets('„Echte Zeit“ stellt alles zurück', (tester) async {
    await _pumpSection(tester);
    await _pick(tester, StudyTimeSection.dateWheelKey, DateTime(2026, 7, 11));
    await tester.tap(find.text('Studienzeit setzen'));
    await tester.pump();
    expect(AppClock.isSimulated, isTrue);

    await tester.tap(find.text('Echte Zeit'));
    await tester.pump();

    expect(AppClock.isSimulated, isFalse);
    expect(find.text('Sa 05.12.2026, 10:00:00'), findsOneWidget);
    expect(find.text('Es gilt die echte Zeit'), findsOneWidget);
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

  testWidgets('Räder sind zu und klappen einzeln auf', (tester) async {
    await _pumpSection(tester);
    expect(find.byKey(StudyTimeSection.dateWheelKey), findsNothing);
    expect(find.byKey(StudyTimeSection.timeWheelKey), findsNothing);
    expect(find.text('Sa 05.12.2026'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);

    await tester.tap(find.byKey(StudyTimeSection.dateFieldKey));
    await tester.pumpAndSettle();
    expect(find.byKey(StudyTimeSection.dateWheelKey), findsOneWidget);

    await tester.tap(find.byKey(StudyTimeSection.timeFieldKey));
    await tester.pumpAndSettle();
    expect(find.byKey(StudyTimeSection.dateWheelKey), findsNothing);
    expect(find.byKey(StudyTimeSection.timeWheelKey), findsOneWidget);

    await tester.tap(find.byKey(StudyTimeSection.timeFieldKey));
    await tester.pumpAndSettle();
    expect(find.byKey(StudyTimeSection.timeWheelKey), findsNothing);
  });

  testWidgets('gewählter Wert steht sofort in der Zeile', (tester) async {
    await _pumpSection(tester);
    await _pick(tester, StudyTimeSection.dateWheelKey, DateTime(2026, 7, 11));
    expect(find.text('Sa 11.07.2026'), findsOneWidget);
    // Noch nicht gesetzt.
    expect(AppClock.isSimulated, isFalse);
  });

  test('Format der Zeit', () {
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
