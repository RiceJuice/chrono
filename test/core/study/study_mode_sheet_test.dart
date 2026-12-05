import 'package:chronoapp/core/study/study_mode_sheet.dart';
import 'package:chronoapp/core/study/study_time_section.dart';
import 'package:chronoapp/core/time/app_clock.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Menü „Studienmodus“ auf einem Telefon: klein genug, jederzeit zu
/// schließen, neue Zeit erst nach dem Schließen.
void main() {
  late DateTime realNow;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    realNow = DateTime(2026, 12, 5, 10);
    AppClock.debugReset();
    AppClock.debugOverride(realNow: () => realNow);
  });

  tearDown(AppClock.debugReset);

  Future<void> openSheet(WidgetTester tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => showStudyModeSheet(context),
                  child: const Text('Öffnen'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Öffnen'));
    await tester.pumpAndSettle();
  }

  testWidgets('Menü bleibt unter der Statusleiste und lässt Platz darüber', (
    tester,
  ) async {
    await openSheet(tester);
    final rect = tester.getRect(find.byType(StudyModeSheet));
    expect(rect.top, greaterThan(852 * 0.3));

    // Auch mit offenem Rad bleibt oben Platz zum Tippen neben das Menü.
    await tester.tap(find.byKey(StudyTimeSection.dateFieldKey));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(StudyModeSheet)).top, greaterThan(59));
  });

  testWidgets('„Fertig“ schließt das Menü ohne Änderung', (tester) async {
    await openSheet(tester);
    await tester.tap(find.byKey(StudyModeSheet.closeButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(StudyModeSheet), findsNothing);
    expect(AppClock.isSimulated, isFalse);
  });

  testWidgets('Wischen nach unten schließt das Menü', (tester) async {
    await openSheet(tester);
    await tester.drag(find.text('Studienmodus'), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(find.byType(StudyModeSheet), findsNothing);
  });

  testWidgets('Tap neben das Menü schließt es', (tester) async {
    await openSheet(tester);
    await tester.tapAt(const Offset(200, 100));
    await tester.pumpAndSettle();
    expect(find.byType(StudyModeSheet), findsNothing);
  });

  testWidgets('„Studienzeit setzen“ schließt und stellt danach die Uhr', (
    tester,
  ) async {
    await openSheet(tester);
    await tester.tap(find.byKey(StudyTimeSection.dateFieldKey));
    await tester.pumpAndSettle();
    tester
        .widget<CupertinoDatePicker>(
          find.descendant(
            of: find.byKey(StudyTimeSection.dateWheelKey),
            matching: find.byType(CupertinoDatePicker),
          ),
        )
        .onDateTimeChanged(DateTime(2026, 7, 2));
    await tester.pump();

    await tester.tap(find.text('Studienzeit setzen'));
    await tester.pump();
    // Während das Menü ausblendet, gilt noch die alte Zeit.
    expect(AppClock.isSimulated, isFalse);

    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(find.byType(StudyModeSheet), findsNothing);
    expect(AppClock.now(), DateTime(2026, 7, 2, 10));
  });

  testWidgets('„Echte Zeit“ schließt und stellt die Uhr zurück', (
    tester,
  ) async {
    await tester.runAsync(
      () => ProviderContainer()
          .read(appClockProvider.notifier)
          .setAppTime(DateTime(2026, 7, 2, 8, 15)),
    );
    expect(AppClock.isSimulated, isTrue);

    await openSheet(tester);
    await tester.tap(find.text('Echte Zeit'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(find.byType(StudyModeSheet), findsNothing);
    expect(AppClock.isSimulated, isFalse);
  });
}
