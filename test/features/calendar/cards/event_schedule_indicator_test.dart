import 'dart:async';

import 'package:chronoapp/core/theme/app_color_schemes.dart';
import 'package:chronoapp/core/theme/app_theme.dart';
import 'package:chronoapp/features/calendar/data/event_schedules_repository.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/providers/event_schedules_providers.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_marker_color_palette.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/calendar_entry_card.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/event_list/cards/widgets/event_schedule_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Standardfarbe von Terminkarten (`calendar_entry_mapper.dart`).
const _eventBlue = Color(0xFF29509E);

CalendarEntry _event(String id, {String name = 'Sommerkonzert'}) {
  return CalendarEntry(
    id: id,
    eventName: name,
    location: 'Dom',
    startTime: DateTime(2030, 7, 11, 19),
    endTime: DateTime(2030, 7, 11, 21),
    accentColor: _eventBlue,
    type: CalendarEntryType.event,
  );
}

Future<void> _pumpCard(
  WidgetTester tester,
  CalendarEntry entry, {
  Stream<Set<String>>? schedules,
  bool showScheduleIndicator = true,
  bool weekGridCompact = false,
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        eventIdsWithSchedulesProvider.overrideWith(
          (ref) => schedules ?? Stream.value(const <String>{}),
        ),
      ],
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 360,
              height: weekGridCompact ? 80 : null,
              child: CalendarEntryCard(
                entry: entry,
                showScheduleIndicator: showScheduleIndicator,
                weekGridCompact: weekGridCompact,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() => initializeDateFormatting('de'));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Anzeige am Termin (R13)', () {
    testWidgets('Termin mit Ablaufplan zeigt die Anzeige', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpCard(
        tester,
        _event('konzert'),
        schedules: Stream.value({'konzert'}),
      );

      expect(find.byType(EventScheduleIndicator), findsOneWidget);
      // Die Karte ist ein einziger tippbarer Knoten; die Anzeige wird direkt
      // nach dem Titel vorgelesen.
      expect(
        find.bySemanticsLabel(RegExp('Sommerkonzert\nAblaufplan vorhanden')),
        findsOneWidget,
      );
      final icon = tester.widget<Icon>(
        find.byIcon(Icons.format_list_bulleted_rounded),
      );
      final size = tester.getSize(
        find.byIcon(Icons.format_list_bulleted_rounded),
      );
      expect(size.width, inInclusiveRange(14, 16));
      expect(
        EventScheduleIndicator.contrastOn(icon.color!, _eventBlue),
        greaterThanOrEqualTo(3),
      );
      semantics.dispose();
    });

    testWidgets('Termin ohne Ablaufplan zeigt keine Anzeige', (tester) async {
      await _pumpCard(
        tester,
        _event('probe'),
        schedules: Stream.value({'konzert'}),
      );

      expect(find.byType(EventScheduleIndicator), findsNothing);
      expect(find.text('Sommerkonzert'), findsOneWidget);
    });

    testWidgets('erscheint, sobald der Ablaufplan synchronisiert ist', (
      tester,
    ) async {
      final controller = StreamController<Set<String>>();
      addTearDown(controller.close);
      await _pumpCard(tester, _event('konzert'), schedules: controller.stream);

      controller.add(const <String>{});
      await tester.pump();
      expect(find.byType(EventScheduleIndicator), findsNothing);

      controller.add({'konzert'});
      await tester.pump();
      expect(find.byType(EventScheduleIndicator), findsOneWidget);
    });

    testWidgets('außerhalb der Tagesliste keine Anzeige', (tester) async {
      await _pumpCard(
        tester,
        _event('konzert'),
        schedules: Stream.value({'konzert'}),
        showScheduleIndicator: false,
      );
      expect(find.byType(EventScheduleIndicator), findsNothing);

      // Wochenraster bleibt unverändert.
      await _pumpCard(
        tester,
        _event('konzert'),
        schedules: Stream.value({'konzert'}),
        weekGridCompact: true,
      );
      expect(find.byType(EventScheduleIndicator), findsNothing);
    });

    testWidgets('die ganze Karte bleibt die Tippfläche', (tester) async {
      await _pumpCard(
        tester,
        _event('konzert'),
        schedules: Stream.value({'konzert'}),
      );

      final indicator = find.byType(EventScheduleIndicator);
      expect(
        find.descendant(
          of: indicator,
          matching: find.byWidgetPredicate(
            (widget) => widget is GestureDetector || widget is InkWell,
          ),
        ),
        findsNothing,
      );
      expect(
        find.ancestor(of: indicator, matching: find.byType(InkWell)),
        findsOneWidget,
      );
    });

    testWidgets('Dunkelmodus: Anzeige mit ausreichendem Kontrast', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        _event('konzert'),
        schedules: Stream.value({'konzert'}),
        theme: AppTheme.dark,
      );
      final icon = tester.widget<Icon>(
        find.byIcon(Icons.format_list_bulleted_rounded),
      );
      expect(
        EventScheduleIndicator.contrastOn(icon.color!, _eventBlue),
        greaterThanOrEqualTo(3),
      );
    });

    testWidgets('ein voller Monat nutzt eine einzige Abfrage', (tester) async {
      var queries = 0;
      final entries = [
        for (var day = 1; day <= 31; day++) _event('termin-$day'),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            eventIdsWithSchedulesProvider.overrideWith((ref) {
              queries++;
              return Stream.value({'termin-3', 'termin-17'});
            }),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: ListView(
                children: [
                  for (final entry in entries)
                    CalendarEntryCard(
                      entry: entry,
                      showScheduleIndicator: true,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pump();
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pump();

      expect(queries, 1);
    });
  });

  group('Kontrast der Anzeige (mindestens 3:1)', () {
    const palette = CalendarMarkerColorPalette.standard;
    final backgrounds = <String, Color>{
      'Termin-Blau': _eventBlue,
      'Chor-Beige': AppColorSchemes.accent,
      'Rückfallfarbe': palette.fallback,
      for (final entry in palette.byChoir.entries)
        'Chor ${entry.key.name}': entry.value,
      for (final entry in palette.byType.entries)
        'Typ ${entry.key.name}': entry.value,
    };

    for (final background in backgrounds.entries) {
      test(background.key, () {
        final color = EventScheduleIndicator.colorOn(background.value);
        expect(
          EventScheduleIndicator.contrastOn(color, background.value),
          greaterThanOrEqualTo(EventScheduleIndicator.minContrast),
        );
      });
    }

    test('vergangene Termine in Hell- und Dunkelmodus', () {
      for (final base in backgrounds.values) {
        for (final surface in [Colors.white, AppColorSchemes.darkSurface]) {
          // Wie CalendarPresentationTheme.dimmedSurface.
          final dimmed = Color.alphaBlend(
            surface.withValues(alpha: 0.5),
            base,
          );
          final color = EventScheduleIndicator.colorOn(dimmed);
          expect(
            EventScheduleIndicator.contrastOn(color, dimmed),
            greaterThanOrEqualTo(EventScheduleIndicator.minContrast),
          );
        }
      }
    });

    test('beliebige eigene Kartenfarben', () {
      for (var hue = 0.0; hue < 360; hue += 15) {
        for (final saturation in [0.0, 0.5, 1.0]) {
          for (var lightness = 0.0; lightness <= 1.0; lightness += 0.05) {
            final background = HSLColor.fromAHSL(
              1,
              hue,
              saturation,
              lightness.clamp(0.0, 1.0),
            ).toColor();
            final color = EventScheduleIndicator.colorOn(background);
            expect(
              EventScheduleIndicator.contrastOn(color, background),
              greaterThanOrEqualTo(EventScheduleIndicator.minContrast),
              reason: 'Hintergrund $background',
            );
          }
        }
      }
    });

    test('gedämpft, wo der Kontrast es erlaubt', () {
      final color = EventScheduleIndicator.colorOn(_eventBlue);
      expect(color.a, lessThan(1));
    });
  });

  group('Gebündelte Abfrage', () {
    test('liest jede Termin-ID einmal und überspringt leere Werte', () {
      final ids = EventSchedulesRepository.eventIdsFromRows(const [
        {'event_id': 'konzert'},
        {'event_id': 'konzert'},
        {'event_id': ''},
        {'event_id': null},
        {'event_id': 'probe'},
      ]);
      expect(ids, {'konzert', 'probe'});
    });
  });
}
