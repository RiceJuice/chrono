import 'package:chronoapp/core/study/study_mode_sheet.dart';
import 'package:chronoapp/core/study/study_preferences.dart';
import 'package:chronoapp/features/settings/presentation/helpers/settings_app_metadata.dart';
import 'package:chronoapp/features/settings/presentation/widgets/settings_footer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _version = 'Version 1.0.0 (1)';

Future<ProviderContainer> _pumpFooter(WidgetTester tester) async {
  final container = ProviderContainer(
    overrides: [
      settingsAppMetadataProvider.overrideWith(
        (ref) async =>
            const SettingsAppMetadata(version: '1.0.0', buildNumber: '1'),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: SettingsFooter())),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('zwei Taps auf die Version öffnen nichts', (tester) async {
    await _pumpFooter(tester);
    await tester.tap(find.text(_version));
    await tester.tap(find.text(_version));
    await tester.pumpAndSettle();
    expect(find.byType(StudyModeSheet), findsNothing);
  });

  testWidgets('drei Taps öffnen den Studienmodus ohne Variantenwahl', (
    tester,
  ) async {
    await _pumpFooter(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text(_version));
    }
    await tester.pumpAndSettle();
    expect(find.byType(StudyModeSheet), findsOneWidget);
    expect(find.text('Studienmodus'), findsOneWidget);
    // Teil 2 (R00b): Abschnitt „Studienzeit“ im versteckten Menü.
    expect(find.text('Neue Studienzeit'), findsOneWidget);
    expect(find.byKey(StudyModeSheet.applyButtonKey), findsOneWidget);
    expect(find.byKey(StudyModeSheet.closeButtonKey), findsOneWidget);
    // Monatswechsel ist fest: keine Auswahl und kein Zurücksetzen mehr.
    expect(find.byType(RadioListTile<String>), findsNothing);
    expect(find.text('Alle auf bisher'), findsNothing);
    expect(find.textContaining('Striche'), findsNothing);
  });

  test('alte Werte des Variantenschalters werden entfernt', () async {
    SharedPreferences.setMockInitialValues({
      'study_variant_nav': 'handle_pills',
      'schedule_list_filter': 'mine',
    });
    await removeLegacyStudyPreferences();
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.containsKey('study_variant_nav'), isFalse);
    // Andere Einstellungen bleiben unberührt.
    expect(preferences.getString('schedule_list_filter'), 'mine');
  });

  test('unbekannte alte Werte lösen keinen Fehler aus', () async {
    SharedPreferences.setMockInitialValues({
      'study_variant_nav': 42,
      'study_variant_unknown': true,
    });
    await expectLater(removeLegacyStudyPreferences(), completes);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getKeys(), isEmpty);
  });

  test('ohne alte Werte passiert nichts', () async {
    await expectLater(removeLegacyStudyPreferences(), completes);
  });
}
