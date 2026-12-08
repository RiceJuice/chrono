import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/calendar_entry_span.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_day_marker_pill.dart';
import 'package:chronoapp/features/calendar/presentation/widgets/calendar_header/calendar_multi_day_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _l(int y, int m, int d, [int h = 0, int min = 0]) =>
    DateTime(y, m, d, h, min).toUtc();

CalendarEntry _kaufungen() => CalendarEntry(
  id: 'kaufungen',
  eventName: 'Konzertreise Kaufungen',
  startTime: _l(2026, 7, 12, 16),
  endTime: _l(2026, 7, 12, 18),
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
  isTrip: true,
  firstScheduleStart: _l(2026, 7, 11, 9, 15),
  lastScheduleEnd: _l(2026, 7, 13),
);

CalendarEntry _single() => CalendarEntry(
  id: 'single',
  eventName: 'Konzert',
  startTime: _l(2026, 7, 12, 16),
  endTime: _l(2026, 7, 12, 18),
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
);

CalendarEntry _threeDays() => CalendarEntry(
  id: 'three',
  eventName: 'Freizeit',
  startTime: _l(2026, 7, 6, 14),
  endTime: _l(2026, 7, 8, 11, 0),
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
);

void main() {
  test('Zeitanteil auf der Pillen-Zeitachse 10 bis 20 Uhr', () {
    expect(multiDayBarFractionForMinute(9 * 60 + 15), 0.0);
    expect(multiDayBarFractionForMinute(10 * 60), 0.0);
    expect(multiDayBarFractionForMinute(14 * 60), closeTo(0.4, 1e-9));
    expect(multiDayBarFractionForMinute(20 * 60), 1.0);
    expect(multiDayBarFractionForMinute(24 * 60), 1.0);
  });

  test('Kaufungen: zwei Stücke, erstes ab Abfahrt, letztes bis Ankunft', () {
    final pieces = buildMultiDayBarPieces([_kaufungen()]);
    expect(pieces.keys, [DateTime(2026, 7, 11), DateTime(2026, 7, 12)]);
    final first = pieces[DateTime(2026, 7, 11)]!.single;
    expect(first.segment, CalendarDaySegment.first);
    expect(first.startFraction, 0.0);
    expect(first.endFraction, 1.0);
    expect(first.continuesFromPrevious, isFalse);
    expect(first.continuesToNext, isTrue);
    final last = pieces[DateTime(2026, 7, 12)]!.single;
    expect(last.segment, CalendarDaySegment.last);
    expect(last.startFraction, 0.0);
    expect(last.endFraction, 1.0);
    expect(last.continuesFromPrevious, isTrue);
    expect(last.continuesToNext, isFalse);
  });

  test('drei Tage: Anteile und Segmentarten', () {
    final pieces = buildMultiDayBarPieces([_threeDays()]);
    expect(pieces.length, 3);
    final a = pieces[DateTime(2026, 7, 6)]!.single;
    final b = pieces[DateTime(2026, 7, 7)]!.single;
    final c = pieces[DateTime(2026, 7, 8)]!.single;
    expect(a.segment, CalendarDaySegment.first);
    expect(a.startFraction, closeTo(0.4, 1e-9));
    expect(b.segment, CalendarDaySegment.middle);
    expect((b.startFraction, b.endFraction), (0.0, 1.0));
    expect(c.segment, CalendarDaySegment.last);
    expect(c.endFraction, closeTo(0.1, 1e-9));
  });

  test(
    'eintägige Termine, Ferien, Unterricht und Mahlzeiten bleiben außen',
    () {
      expect(isCalendarMultiDayBarEntry(_single()), isFalse);
      expect(buildMultiDayBarPieces([_single()]), isEmpty);
      expect(isCalendarMultiDayBarEntry(_kaufungen()), isTrue);
    },
  );

  test('mehrtägige Termine sind keine Tagespillen mehr, eintägige schon', () {
    final markers = buildCalendarDayMarkers([_kaufungen(), _single()]);
    expect(markers.keys, [DateTime(2026, 7, 12)]);
    expect(markers[DateTime(2026, 7, 12)]!.eventCount, 1);
    expect(buildCalendarDayMarkers([_kaufungen()]), isEmpty);
  });

  group('Geometrie', () {
    const w = 40.0; // Pille 24 breit, links/rechts je 8
    CalendarMultiDayBarPiece piece(
      CalendarDaySegment s, {
      double start = 0,
      double end = 1,
    }) => CalendarMultiDayBarPiece(
      entryId: 'x',
      type: CalendarEntryType.event,
      choir: BackendChoir.unknown,
      day: DateTime(2026, 7, 8),
      segment: s,
      startFraction: start,
      endFraction: end,
    );

    test('erster Tag beginnt beim Zeitanteil und läuft zum rechten Rand', () {
      final g = calendarMultiDayBarGeometry(
        piece: piece(CalendarDaySegment.first, start: 0.5),
        cellWidth: w,
        isRowStart: false,
        isRowEnd: false,
      );
      expect(g.left, 8 + 12);
      expect(g.right, -2.0);
      expect(g.roundLeft, isTrue);
      expect(g.roundRight, isFalse);
    });

    test('mittlerer Tag füllt die Zelle und reicht in die Nachbarn', () {
      final g = calendarMultiDayBarGeometry(
        piece: piece(CalendarDaySegment.middle),
        cellWidth: w,
        isRowStart: false,
        isRowEnd: false,
      );
      expect((g.left, g.right), (-2.0, -2.0));
      expect((g.roundLeft, g.roundRight), (false, false));
    });

    test('letzter Tag endet beim Ankunftsanteil', () {
      final g = calendarMultiDayBarGeometry(
        piece: piece(CalendarDaySegment.last, end: 0.25),
        cellWidth: w,
        isRowStart: false,
        isRowEnd: false,
      );
      expect(g.left, -2.0);
      expect(g.right, w - 8 - 6);
      expect(g.roundLeft, isFalse);
      expect(g.roundRight, isTrue);
    });

    test('Zeilenumbruch: Sonntag rechts und Montag links abgerundet', () {
      final sunday = calendarMultiDayBarGeometry(
        piece: piece(CalendarDaySegment.middle),
        cellWidth: w,
        isRowStart: false,
        isRowEnd: true,
      );
      expect(sunday.right, 0.0);
      expect(sunday.roundRight, isTrue);
      expect(sunday.roundLeft, isFalse);
      final monday = calendarMultiDayBarGeometry(
        piece: piece(CalendarDaySegment.last, end: 1),
        cellWidth: w,
        isRowStart: true,
        isRowEnd: false,
      );
      expect(monday.left, 0.0);
      expect(monday.roundLeft, isTrue);
    });
  });
}
