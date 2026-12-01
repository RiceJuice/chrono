import 'package:chronoapp/core/study/study_mode_sheet.dart';
import 'package:chronoapp/core/study/study_variants.dart';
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

  test('alle Features starten auf der ersten Variante', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    for (final feature in StudyFeature.values) {
      expect(
        container.read(studyVariantProvider(feature)),
        feature.variants.first.value,
      );
    }
    expect(
      container.read(studyVariantProvider(StudyFeature.nav)),
      StudyNavVariant.current,
    );
  });

  testWidgets('zwei Taps auf die Version öffnen nichts', (tester) async {
    await _pumpFooter(tester);
    await tester.tap(find.text(_version));
    await tester.tap(find.text(_version));
    await tester.pumpAndSettle();
    expect(find.byType(StudyModeSheet), findsNothing);
  });

  testWidgets('drei Taps öffnen den Studienmodus, Umschalten wirkt sofort', (
    tester,
  ) async {
    final container = await _pumpFooter(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text(_version));
    }
    await tester.pumpAndSettle();
    expect(find.byType(StudyModeSheet), findsOneWidget);

    await tester.tap(find.text('C: Striche neben dem Griff'));
    await tester.pumpAndSettle();
    expect(
      container.read(studyVariantProvider(StudyFeature.nav)),
      StudyNavVariant.handlePills,
    );
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('study_variant_nav'), 'handle_pills');

    await tester.tap(find.text('Alle auf bisher'));
    await tester.pumpAndSettle();
    expect(
      container.read(studyVariantProvider(StudyFeature.nav)),
      StudyNavVariant.current,
    );
  });

  testWidgets('D ist wählbar, bleibt gespeichert und wird zurückgesetzt', (
    tester,
  ) async {
    final container = await _pumpFooter(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text(_version));
    }
    await tester.pumpAndSettle();

    await tester.tap(find.text('D – Nachbarmonate am Griff'));
    await tester.pumpAndSettle();
    expect(
      container.read(studyVariantProvider(StudyFeature.nav)),
      StudyNavVariant.handleLabels,
    );
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('study_variant_nav'), 'handle_labels');

    // Nach Neustart: neuer Container liest den gespeicherten Wert.
    final restarted = ProviderContainer();
    addTearDown(restarted.dispose);
    restarted.read(studyVariantsProvider);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(
      restarted.read(studyVariantProvider(StudyFeature.nav)),
      StudyNavVariant.handleLabels,
    );

    await tester.ensureVisible(find.text('Alle auf bisher'));
    await tester.tap(find.text('Alle auf bisher'));
    await tester.pumpAndSettle();
    expect(
      container.read(studyVariantProvider(StudyFeature.nav)),
      StudyNavVariant.current,
    );
    expect(preferences.getString('study_variant_nav'), 'current');
  });

  test('Kombination A + D: Titel wie A, Griffzeile wie D', () {
    const combo = StudyNavVariant.monthTitleHandleLabels;
    expect(StudyNavVariant.hasMonthTitleMenu(combo), isTrue);
    expect(StudyNavVariant.hasHandleLabels(combo), isTrue);
    expect(StudyNavVariant.hasHandlePills(combo), isFalse);
    // Einzelvarianten bleiben getrennt.
    expect(
      StudyNavVariant.hasHandleLabels(StudyNavVariant.monthTitle),
      isFalse,
    );
    expect(
      StudyNavVariant.hasMonthTitleMenu(StudyNavVariant.handleLabels),
      isFalse,
    );
    expect(
      StudyNavVariant.hasMonthTitleMenu(StudyNavVariant.handlePills),
      isFalse,
    );
    expect(StudyNavVariant.hasHandleLabels(StudyNavVariant.current), isFalse);
    expect(StudyFeature.nav.allows(combo), isTrue);
  });

  testWidgets('A + D ist im Menü wählbar, bleibt gespeichert, Reset wirkt', (
    tester,
  ) async {
    final container = await _pumpFooter(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text(_version));
    }
    await tester.pumpAndSettle();

    final option = find.text('A + D – Monatsmenü und Nachbarmonate');
    await tester.ensureVisible(option);
    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(
      container.read(studyVariantProvider(StudyFeature.nav)),
      StudyNavVariant.monthTitleHandleLabels,
    );
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString('study_variant_nav'),
      'month_title_handle_labels',
    );

    await tester.ensureVisible(find.text('Alle auf bisher'));
    await tester.tap(find.text('Alle auf bisher'));
    await tester.pumpAndSettle();
    expect(
      container.read(studyVariantProvider(StudyFeature.nav)),
      StudyNavVariant.current,
    );
  });

  test('gespeicherte Auswahl wird geladen', () async {
    SharedPreferences.setMockInitialValues({
      'study_variant_nav': 'month_title',
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(studyVariantsProvider);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(studyVariantProvider(StudyFeature.nav)),
      StudyNavVariant.monthTitle,
    );
  });
}
