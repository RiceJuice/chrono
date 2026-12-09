import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_day_markers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'study_account_marker_fixture.dart';

DateTime _l(int y, int m, int d, [int h = 0, int min = 0]) =>
    DateTime(y, m, d, h, min).toUtc();

CalendarEntry _trip({
  required String id,
  required DateTime start,
  required DateTime end,
  String name = 'Reise',
  CalendarEntryType type = CalendarEntryType.event,
}) => CalendarEntry(
  id: id,
  eventName: name,
  startTime: start,
  endTime: end,
  accentColor: Colors.blue,
  type: type,
  isTrip: true,
);

CalendarEntry _event(
  String id,
  DateTime start,
  DateTime end, {
  CalendarEntryType type = CalendarEntryType.event,
  BackendChoir choir = BackendChoir.unknown,
  bool recurring = false,
}) => CalendarEntry(
  id: id,
  eventName: 'Termin',
  startTime: start,
  endTime: end,
  accentColor: Colors.blue,
  type: type,
  choir: choir,
  isRecurringInstance: recurring,
);

const _eventTone = CalendarMarkerTone(
  type: CalendarEntryType.event,
  choir: BackendChoir.unknown,
);
const _choirTone = CalendarMarkerTone(
  type: CalendarEntryType.choir,
  choir: BackendChoir.unknown,
);

void main() {
  group('Punkte je Tag', () {
    test('eine Farbidentität je Typ und Chor, sortiert nach erstem Beginn', () {
      final markers = buildCalendarDayMarkers([
        _event('e1', _l(2026, 7, 8, 18), _l(2026, 7, 8, 19)),
        _event(
          'c1',
          _l(2026, 7, 8, 14),
          _l(2026, 7, 8, 15),
          type: CalendarEntryType.choir,
        ),
        _event('e2', _l(2026, 7, 8, 9), _l(2026, 7, 8, 10)),
      ]);
      final day = markers[DateTime(2026, 7, 8)]!;
      expect(day.tones, [_eventTone, _choirTone]);
      expect(day.eventCount, 3);
      expect(day.multiDay, isNull);
    });

    test('Mahlzeiten, Unterricht, Ferien und Chorserien erzeugen nichts', () {
      final markers = buildCalendarDayMarkers([
        _event(
          'm',
          _l(2026, 5, 18, 12, 50),
          _l(2026, 5, 18, 13, 15),
          type: CalendarEntryType.meal,
        ),
        _event(
          'l',
          _l(2026, 5, 18, 8),
          _l(2026, 5, 18, 9),
          type: CalendarEntryType.lesson,
        ),
        _event(
          'b',
          _l(2026, 5, 26),
          _l(2026, 5, 29),
          type: CalendarEntryType.breakType,
        ),
        _event(
          's',
          _l(2026, 5, 18, 17, 15),
          _l(2026, 5, 18, 18, 30),
          type: CalendarEntryType.choir,
          recurring: true,
        ),
      ]);
      expect(markers, isEmpty);
    });

    test('höchstens drei Punkte, ein Punkt je Farbe', () {
      final markers = buildCalendarDayMarkers([
        for (final (i, choir) in [
          BackendChoir.giehl,
          BackendChoir.dkm,
          BackendChoir.raedlinger,
          BackendChoir.szuczies,
        ].indexed)
          _event(
            'e$i',
            _l(2026, 7, 8, 9 + i),
            _l(2026, 7, 8, 10 + i),
            choir: choir,
          ),
      ]);
      final day = markers[DateTime(2026, 7, 8)]!;
      expect(day.tones, hasLength(4));

      const palette = CalendarMarkerColorPalette.standard;
      // Ein Chor im Filter: alle Termine haben die Typfarbe.
      expect(
        calendarDayMarkerDotColors(day, CalendarMarkerColorResolver.standard()),
        [palette.byType[CalendarEntryType.event]],
      );
      // Mehrere Chöre im Filter: Chorfarben, gekappt auf drei.
      expect(
        calendarDayMarkerDotColors(
          day,
          CalendarMarkerColorResolver.standard(distinguishChoirs: true),
        ),
        [
          palette.byChoir[BackendChoir.giehl],
          palette.byChoir[BackendChoir.dkm],
          palette.byChoir[BackendChoir.raedlinger],
        ],
      );
    });

    test('ohne Markierung keine Punkte', () {
      expect(
        calendarDayMarkerDotColors(
          null,
          CalendarMarkerColorResolver.standard(),
        ),
        isEmpty,
      );
    });
  });

  group('Mehrtägige Termine', () {
    test('Reise 11.12. bis 13.12.: je Tag ein Punkt, Linie links/rechts', () {
      final markers = buildCalendarDayMarkers([
        _trip(
          id: 't',
          name: 'Konzertreise',
          start: _l(2026, 12, 11, 8),
          end: _l(2026, 12, 13, 17),
        ),
      ]);
      expect(markers.keys.toSet(), {
        DateTime(2026, 12, 11),
        DateTime(2026, 12, 12),
        DateTime(2026, 12, 13),
      });
      final d1 = markers[DateTime(2026, 12, 11)]!.multiDay!;
      final d2 = markers[DateTime(2026, 12, 12)]!.multiDay!;
      final d3 = markers[DateTime(2026, 12, 13)]!.multiDay!;
      expect((d1.connectsBefore, d1.connectsAfter), (false, true));
      expect((d2.connectsBefore, d2.connectsAfter), (true, true));
      expect((d3.connectsBefore, d3.connectsAfter), (true, false));
      expect(d2.semanticsLabel, 'Konzertreise, Tag 2 von 3');
      expect(d1.tone, _eventTone);
    });

    test('an Reisetagen keine weiteren Punkte, Termine zählen weiter', () {
      final markers = buildCalendarDayMarkers([
        _trip(id: 't', start: _l(2026, 12, 11, 8), end: _l(2026, 12, 13, 17)),
        _event(
          'c',
          _l(2026, 12, 12, 18),
          _l(2026, 12, 12, 20),
          type: CalendarEntryType.choir,
        ),
      ]);
      final day = markers[DateTime(2026, 12, 12)]!;
      expect(day.tones, isEmpty);
      expect(day.multiDay, isNotNull);
      expect(day.eventCount, 2);
      expect(
        calendarDayMarkerDotColors(day, CalendarMarkerColorResolver.standard()),
        hasLength(1),
      );
    });

    test('Zeilenumbruch: Fr 17. bis Mo 20.07. verbindet So mit Mo', () {
      final markers = buildCalendarDayMarkers([
        _trip(id: 't', start: _l(2026, 7, 17, 8), end: _l(2026, 7, 20, 19)),
      ]);
      final sunday = markers[DateTime(2026, 7, 19)]!.multiDay!;
      final monday = markers[DateTime(2026, 7, 20)]!.multiDay!;
      expect(DateTime(2026, 7, 19).weekday, DateTime.sunday);
      expect(sunday.connectsAfter, isTrue);
      expect(monday.connectsBefore, isTrue);
      expect(monday.connectsAfter, isFalse);
      expect(monday.semanticsLabel, 'Reise, Tag 4 von 4');
    });

    test('Monatsrand: 30.06. bis 02.07. läuft über den Monatswechsel', () {
      final markers = buildCalendarDayMarkers([
        _trip(id: 't', start: _l(2026, 6, 30, 9), end: _l(2026, 7, 2, 16)),
      ]);
      final june30 = markers[DateTime(2026, 6, 30)]!.multiDay!;
      final july1 = markers[DateTime(2026, 7, 1)]!.multiDay!;
      expect((june30.connectsBefore, june30.connectsAfter), (false, true));
      expect((july1.connectsBefore, july1.connectsAfter), (true, true));
    });

    test('Ende exakt 00:00 zählt zum Vortag', () {
      final markers = buildCalendarDayMarkers([
        _trip(id: 't', start: _l(2026, 12, 11, 8), end: _l(2026, 12, 13)),
      ]);
      expect(markers.keys.toSet(), {
        DateTime(2026, 12, 11),
        DateTime(2026, 12, 12),
      });
      expect(markers[DateTime(2026, 12, 12)]!.multiDay!.connectsAfter, isFalse);
    });

    test('Überlappung: der früher beginnende Termin zählt', () {
      final markers = buildCalendarDayMarkers([
        _trip(
          id: 'b',
          name: 'B',
          type: CalendarEntryType.choir,
          start: _l(2026, 8, 11, 8),
          end: _l(2026, 8, 14, 18),
        ),
        _trip(
          id: 'a',
          name: 'A',
          start: _l(2026, 8, 10, 8),
          end: _l(2026, 8, 12, 18),
        ),
      ]);
      String winner(int d) => markers[DateTime(2026, 8, d)]!.multiDay!.title;
      expect(
        [for (var d = 10; d <= 14; d++) winner(d)],
        ['A', 'A', 'A', 'B', 'B'],
      );
      final a12 = markers[DateTime(2026, 8, 12)]!.multiDay!;
      final b13 = markers[DateTime(2026, 8, 13)]!.multiDay!;
      expect(a12.connectsAfter, isFalse);
      expect(b13.connectsBefore, isFalse);
      expect(b13.connectsAfter, isTrue);
      // B ist an seinem ersten sichtbaren Tag schon Tag 3 von 4.
      expect(b13.semanticsLabel, 'B, Tag 3 von 4');
    });

    test('eintägige Termine zählen nicht als mehrtägig', () {
      expect(
        isCalendarMultiDayBarEntry(
          _event('e', _l(2026, 12, 12, 12), _l(2026, 12, 12, 14)),
        ),
        isFalse,
      );
      expect(
        isCalendarMultiDayBarEntry(
          _trip(id: 't', start: _l(2026, 12, 11, 8), end: _l(2026, 12, 13, 17)),
        ),
        isTrue,
      );
    });
  });

  group('Testkonto (E02)', () {
    final markers = buildCalendarDayMarkers(studyAccountEntries);
    bool marked(int m, int d) => markers.containsKey(DateTime(2026, m, d));

    test('A2: Chor-Wochenenden 13./14. und 20./21. Juni markiert', () {
      for (final d in [13, 14, 20, 21]) {
        expect(marked(6, d), isTrue, reason: '$d. Juni');
        // Einzelkonzerte bleiben einzelne Punkte ohne Linie.
        expect(markers[DateTime(2026, 6, d)]!.multiDay, isNull);
      }
      for (final d in [6, 7, 27, 28]) {
        expect(marked(6, d), isFalse, reason: '$d. Juni');
      }
    });

    test('A4: Konzertreise 11./12. Juli verbunden', () {
      final sat = markers[DateTime(2026, 7, 11)]!.multiDay!;
      final sun = markers[DateTime(2026, 7, 12)]!.multiDay!;
      expect((sat.connectsBefore, sat.connectsAfter), (false, true));
      expect((sun.connectsBefore, sun.connectsAfter), (true, false));
      expect(sun.semanticsLabel, endsWith('Tag 2 von 2'));
      expect(marked(7, 13), isFalse);
    });

    test('A1: entfallene Chorprobe am 22. Juni behält ihren Punkt', () {
      // Die Overrides „entfällt“ waren schon in der Pille sichtbar.
      expect(markers[DateTime(2026, 6, 22)]!.tones, [_choirGiehl]);
    });

    test('A5: Mahlzeiten im Mai erzeugen keine Punkte', () {
      for (final d in [4, 5, 6, 7, 8, 10]) {
        expect(marked(5, d), isFalse, reason: '$d. Mai');
      }
    });
  });
}

const _choirGiehl = CalendarMarkerTone(
  type: CalendarEntryType.choir,
  choir: BackendChoir.giehl,
);
