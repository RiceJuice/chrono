import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/core/widgets/app_smooth_event_modal_sheet.dart';
import 'package:chronoapp/features/calendar/domain/preview/calendar_settings_kind.dart';
import 'package:chronoapp/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_filter_bottom_sheet.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_filter_deviation_icon.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_settings_filter_widgets.dart';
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
    });

    test('Alle statt Profilwert zählt als Abweichung', () {
      final all = profile.copyWith(choirs: const [], isChoirExplicit: true);
      expect(calendarViewAreaDeviates(all, CalendarSettingsKind.choir), isTrue);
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

  group('Wegwischen', () {
    Future<void> open(WidgetTester tester, {required double height}) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => AppSmoothModalSheet.showFitted<void>(
              context: context,
              builder: (_) => _sheet,
            ),
            child: const Text('Öffnen'),
          ),
        ),
      );
      tester.view.physicalSize = Size(430, height);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();
      expect(find.text('Kalender-Ansicht'), findsOneWidget);
    }

    ScrollPosition position(WidgetTester tester) => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(CalendarFilterBottomSheet),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;

    testWidgets('schließt das Fenster ohne Scrollinhalt', (tester) async {
      await open(tester, height: 1000);
      expect(position(tester).maxScrollExtent, 0);
      await tester.fling(find.text('Chor'), const Offset(0, 200), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Kalender-Ansicht'), findsNothing);
      expect(find.text('Öffnen'), findsOneWidget);
    });

    testWidgets('schließt auch bei scrollbarem Inhalt vom oberen Rand', (
      tester,
    ) async {
      await open(tester, height: 600);
      expect(position(tester).maxScrollExtent, greaterThan(0));
      await tester.fling(find.text('Chor'), const Offset(0, 200), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Kalender-Ansicht'), findsNothing);
    });

    testWidgets('langsames Ziehen über ein Drittel schließt', (tester) async {
      await open(tester, height: 600);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Chor')),
      );
      for (var i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(seconds: 1));
      await gesture.up(timeStamp: const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Kalender-Ansicht'), findsNothing);
    });

    testWidgets('kurzes langsames Ziehen schließt nicht', (tester) async {
      await open(tester, height: 600);
      await tester.timedDrag(
        find.text('Chor'),
        const Offset(0, 60),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kalender-Ansicht'), findsOneWidget);
    });

    testWidgets('gescrollter Inhalt scrollt zuerst zurück', (tester) async {
      await open(tester, height: 600);
      position(tester).jumpTo(position(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      final before = position(tester).pixels;
      await tester.timedDrag(
        find.text('Farben anpassen'),
        const Offset(0, 40),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(position(tester).pixels, lessThan(before));
      expect(find.text('Fertig'), findsOneWidget);
    });
  });

  testWidgets('Fenster läuft bei großer Schrift im Dunkelmodus nicht über', (
    tester,
  ) async {
    await _pump(
      tester,
      Theme(
        data: AppTheme.dark,
        child: const MediaQuery(
          data: MediaQueryData(
            size: Size(430, 1400),
            textScaler: TextScaler.linear(2),
          ),
          child: SingleChildScrollView(child: _sheet),
        ),
      ),
    );
    await tester.tap(find.text('Giehl · Bass'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Kopf-Symbol zeigt den Punkt nur bei Abweichung', (tester) async {
    final container = await _pump(
      tester,
      CalendarFilterDeviationIcon(onPressed: () {}),
    );
    final dot = find.byKey(const ValueKey('calendar-view-deviation-dot'));
    expect(dot, findsNothing);

    final notifier = container.read(calendarFiltersProvider.notifier);
    notifier.toggleChoir('raedlinger');
    await tester.pump();
    expect(dot, findsOneWidget);

    notifier.resetToDefaults();
    await tester.pump();
    expect(dot, findsNothing);
  });
}
