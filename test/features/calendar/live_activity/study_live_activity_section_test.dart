import 'package:chronoapp/core/study/study_mode_sheet.dart';
import 'package:chronoapp/features/calendar/live_activity/presentation/schedule_live_activity_bootstrap.dart';
import 'package:chronoapp/features/calendar/live_activity/presentation/study_live_activity_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Studienversion R12: Knöpfe für Live Activities im Menü „Studienmodus“.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<_RecordingControls> pumpSheet(
    WidgetTester tester, {
    StudyLiveActivityStartResult result = StudyLiveActivityStartResult.started,
  }) async {
    final controls = _RecordingControls(result);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studyLiveActivityControlsProvider.overrideWithValue(controls),
        ],
        child: const MaterialApp(home: Scaffold(body: StudyModeSheet())),
      ),
    );
    await tester.pump();
    return controls;
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    final button = find.text(label);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
  }

  testWidgets('das Menü zeigt beide Knöpfe', (tester) async {
    await pumpSheet(tester);
    expect(find.text('Live Activities'), findsOneWidget);
    expect(find.text('Live Activity jetzt starten'), findsOneWidget);
    expect(find.text('Alle Live Activities beenden'), findsOneWidget);
  });

  testWidgets('„jetzt starten“ startet und meldet das Ergebnis', (
    tester,
  ) async {
    final controls = await pumpSheet(tester);
    await tapButton(tester, 'Live Activity jetzt starten');

    expect(controls.calls, ['start']);
    expect(find.text('Live Activity läuft'), findsOneWidget);
  });

  testWidgets('„jetzt starten“ ohne passende Stunde', (tester) async {
    await pumpSheet(
      tester,
      result: StudyLiveActivityStartResult.nothingDue,
    );
    await tapButton(tester, 'Live Activity jetzt starten');

    expect(
      find.text('Zur geltenden Zeit gibt es keine Stunde und keinen Termin'),
      findsOneWidget,
    );
  });

  testWidgets('„Alle beenden“ beendet alles', (tester) async {
    final controls = await pumpSheet(tester);
    await tapButton(tester, 'Alle Live Activities beenden');

    expect(controls.calls, ['endAll']);
    expect(find.textContaining('Alle Live Activities beendet'), findsOneWidget);
  });
}

class _RecordingControls implements StudyLiveActivityControls {
  _RecordingControls(this.result);

  final StudyLiveActivityStartResult result;
  final calls = <String>[];

  @override
  Future<StudyLiveActivityStartResult> startNow() async {
    calls.add('start');
    return result;
  }

  @override
  Future<void> endAll() async => calls.add('endAll');
}
