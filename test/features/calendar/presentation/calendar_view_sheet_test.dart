import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/domain/preview/calendar_settings_kind.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_filter_bottom_sheet.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_filter_deviation_icon.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_settings_filter_widgets.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_view_deviation_line.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_view_summary.dart';
import 'package:chronoapp/features/login/domain/models/profile_gate_data.dart';
import 'package:chronoapp/features/login/presentation/providers/profile_gate_provider.dart';
import 'package:chronoapp/features/settings/data/models/profile_snapshot.dart';
import 'package:chronoapp/features/settings/presentation/providers/settings_profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _gate = ProfileGateData(
  hasSession: true,
  emailConfirmed: true,
  firstName: 'Max',
  lastName: 'Test',
  className: null,
  schoolTrack: null,
  role: 'Schüler',
  voice: null,
  choir: null,
  diet: null,
  onboardingCompletedAt: null,
  activeChildId: null,
  hasAnyGuardianLink: false,
  hasConfirmedGuardianLink: false,
  hasPendingGuardianLink: false,
);

/// Profil: Giehl, Bass, Klasse 11a, NTG, keine Ernährungsangabe.
void _initProfile(ProviderContainer container) {
  container
      .read(calendarFiltersProvider.notifier)
      .initializeDefaults(
        choirs: const ['giehl'],
        voices: const ['bass'],
        classNames: const ['11a'],
        schoolTracks: const ['ntg'],
        diets: const [],
      );
}

Future<ProviderContainer> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(430, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      profileGateDataProvider.overrideWithValue(_gate),
      syncedProfileProvider.overrideWith(
        (ref) => Stream<ProfileSnapshot?>.value(null),
      ),
      calendarClassFilterOptionsProvider.overrideWithValue(
        const AsyncData<List<String>>(['11a', '11b']),
      ),
    ],
  );
  addTearDown(container.dispose);
  _initProfile(container);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 600));
  return container;
}

const _sheet = CalendarFilterBottomSheet(
  mode: CalendarFilterBottomSheetMode.calendarSettings,
);

Finder _resetButton() => find.ancestor(
  of: find.text('Zurück zu meinem Profil'),
  matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
);

void main() {
  group('Zusammenfassung und Abweichung (Logik)', () {
    const profile = CalendarFiltersState(
      choirs: ['giehl'],
      voices: ['bass'],
      classNames: ['11a'],
      schoolTracks: ['ntg'],
      defaultChoirs: ['giehl'],
      defaultVoices: ['bass'],
      defaultClassNames: ['11a'],
      defaultSchoolTracks: ['ntg'],
      hasInitializedDefaults: true,
    );

    test('Zusammenfassung pro Bereich', () {
      expect(
        calendarViewAreaSummary(profile, CalendarSettingsKind.choir),
        'Giehl · Bass',
      );
      expect(
        calendarViewAreaSummary(profile, CalendarSettingsKind.meal),
        'Keine Einschränkung',
      );
      expect(
        calendarViewAreaSummary(profile, CalendarSettingsKind.school),
        'Klasse 11A · NTG',
      );
    });

    test('Mehrfachauswahl mit Komma, Alle mit Alle-Text', () {
      final multi = profile.copyWith(
        choirs: ['giehl', 'raedlinger'],
        voices: const [],
      );
      expect(
        calendarViewAreaSummary(multi, CalendarSettingsKind.choir),
        'Giehl, Rädlinger · Alle Stimmen',
      );
    });

    test('keine Abweichung im Profilzustand, auch nach erneutem Antippen', () {
      expect(calendarViewHasDeviation(profile), isFalse);
      final explicitSame = profile.copyWith(isChoirExplicit: true);
      expect(calendarViewHasDeviation(explicitSame), isFalse);
      expect(calendarViewDeviationLabel(profile), isNull);
    });

    test('Alle statt Profilwert zählt als Abweichung', () {
      final all = profile.copyWith(choirs: const [], isChoirExplicit: true);
      expect(calendarViewAreaDeviates(all, CalendarSettingsKind.choir), isTrue);
    });

    test('Abweichungstext nennt nur abweichende Bereiche', () {
      final other = profile.copyWith(
        choirs: ['raedlinger'],
        voices: ['sopran'],
      );
      expect(calendarViewDeviationLabel(other), 'Ansicht: Rädlinger · Sopran');
    });
  });

  group('Fenster Kalender-Ansicht', () {
    testWidgets('Titel, Hinweis und Zusammenfassung pro Zeile', (tester) async {
      await _pump(tester, const SingleChildScrollView(child: _sheet));
      expect(find.text('Kalender-Ansicht'), findsOneWidget);
      expect(find.text('Kalender-Einstellungen'), findsNothing);
      expect(
        find.text(
          'Gilt nur für das, was du gerade siehst. '
          'Dein Profil bleibt, wie es ist.',
        ),
        findsOneWidget,
      );
      expect(find.text('Was soll der Kalender zeigen?'), findsOneWidget);
      expect(find.text('Giehl · Bass'), findsOneWidget);
      expect(find.text('Keine Einschränkung'), findsOneWidget);
      expect(find.text('Klasse 11A · NTG'), findsOneWidget);
      expect(find.text('Farben anpassen'), findsOneWidget);
      expect(find.byIcon(Icons.settings_rounded), findsNothing);
      expect(find.byType(Switch), findsNWidgets(3));
    });

    testWidgets('Switch blendet den Bereich aus', (tester) async {
      final container = await _pump(
        tester,
        const SingleChildScrollView(child: _sheet),
      );
      expect(find.bySemanticsLabel('Chor anzeigen'), findsOneWidget);
      await tester.tap(find.byType(Switch).first);
      await tester.pump();
      expect(container.read(calendarFiltersProvider).showChoirCalendar, false);
    });

    testWidgets('Profil-Schild am Profilwert, auch wenn nicht ausgewählt', (
      tester,
    ) async {
      final container = await _pump(
        tester,
        const SingleChildScrollView(child: _sheet),
      );
      await tester.tap(find.text('Giehl · Bass'));
      await tester.pumpAndSettle();

      Finder tagIn(String label) => find.descendant(
        of: find.widgetWithText(ChoiceChip, label),
        matching: find.byType(CalendarProfileTag),
      );
      expect(tagIn('Giehl'), findsOneWidget);
      expect(tagIn('Bass'), findsOneWidget);
      expect(tagIn('Rädlinger'), findsNothing);
      expect(
        find.text('„Profil“ markiert, was in Dein Chrono gespeichert ist.'),
        findsOneWidget,
      );

      // Anderen Chor wählen und Giehl abwählen: Schild bleibt an Giehl.
      final notifier = container.read(calendarFiltersProvider.notifier);
      notifier.toggleChoir('raedlinger');
      notifier.toggleChoir('giehl');
      await tester.pumpAndSettle();
      final giehl = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Giehl'),
      );
      expect(giehl.selected, isFalse);
      expect(tagIn('Giehl'), findsOneWidget);
    });

    testWidgets('Abweichung: Zusatz in der Zeile, Profil-Knopf aktiv', (
      tester,
    ) async {
      final container = await _pump(
        tester,
        const SingleChildScrollView(child: _sheet),
      );
      ElevatedButton button() => tester.widget<ElevatedButton>(_resetButton());
      expect(button().onPressed, isNull);

      container.read(calendarFiltersProvider.notifier)
        ..toggleChoir('raedlinger')
        ..toggleChoir('giehl');
      await tester.pump();
      expect(find.text('Rädlinger · Bass · nicht dein Profil'), findsOneWidget);
      expect(button().onPressed, isNotNull);

      await tester.tap(_resetButton());
      await tester.pump();
      expect(find.text('Giehl · Bass'), findsOneWidget);
      expect(button().onPressed, isNull);
    });
  });

  group('Kalenderkopf', () {
    testWidgets('Zeile erscheint bei Abweichung und ✕ setzt zurück', (
      tester,
    ) async {
      final container = await _pump(
        tester,
        Column(
          children: [
            CalendarFilterDeviationIcon(onPressed: () {}),
            const CalendarViewDeviationLine(),
          ],
        ),
      );
      expect(find.textContaining('Ansicht:'), findsNothing);
      expect(
        find.byKey(const ValueKey('calendar-view-deviation-dot')),
        findsNothing,
      );

      container.read(calendarFiltersProvider.notifier)
        ..toggleChoir('raedlinger')
        ..toggleChoir('giehl')
        ..toggleVoice('sopran')
        ..toggleVoice('bass');
      await tester.pumpAndSettle();
      expect(find.text('Ansicht: Rädlinger · Sopran'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('calendar-view-deviation-dot')),
        findsOneWidget,
      );

      // Solange das Fenster offen ist, bleibt die Zeile verborgen.
      container.read(calendarViewSheetOpenProvider.notifier).set(isOpen: true);
      await tester.pumpAndSettle();
      expect(find.textContaining('Ansicht:'), findsNothing);
      container.read(calendarViewSheetOpenProvider.notifier).set(isOpen: false);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Zurück zu meinem Profil'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ansicht:'), findsNothing);
      expect(container.read(calendarFiltersProvider).choirs, ['giehl']);
      expect(container.read(calendarFiltersProvider).voices, ['bass']);
    });

    testWidgets('✕ hat mindestens 44 px Tippfläche', (tester) async {
      final container = await _pump(
        tester,
        const Column(children: [CalendarViewDeviationLine()]),
      );
      container.read(calendarFiltersProvider.notifier).toggleDiet('vegetarian');
      await tester.pumpAndSettle();
      final size = tester.getSize(find.byTooltip('Zurück zu meinem Profil'));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
    });
  });
}
