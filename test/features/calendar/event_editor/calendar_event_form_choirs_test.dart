import 'dart:convert';

import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/event_editor/data/calendar_event_form_codec.dart';
import 'package:chronoapp/features/calendar/event_editor/domain/calendar_event_form_factory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEntry _entry(List<BackendChoir> choirs) {
  return CalendarEntry(
    id: 'e',
    eventName: 'Konzert',
    startTime: DateTime.utc(2026, 7, 12, 14),
    endTime: DateTime.utc(2026, 7, 12, 16),
    accentColor: Colors.blue,
    type: CalendarEntryType.event,
    choir: choirs.isEmpty ? BackendChoir.unknown : choirs.first,
    choirs: choirs,
  );
}

List<String> _choirsOf(Map<String, Object?> row) {
  final raw = row['choir'] as String?;
  if (raw == null) return const [];
  return (jsonDecode(raw) as List).cast<String>();
}

void main() {
  tripTests();
  test('Factory lädt alle Chöre, Codec schreibt alle zurück', () {
    final entry = _entry([BackendChoir.dkm, BackendChoir.giehl]);
    final state = CalendarEventFormFactory.fromEntry(entry);
    expect(state.choir, BackendChoir.dkm);
    expect(state.allChoirs, [BackendChoir.dkm, BackendChoir.giehl]);
    expect(_choirsOf(CalendarEventFormCodec.toEventRow(state)), [
      'DKM',
      'Giehl',
    ]);
  });

  test('Änderung des ersten Chors erhält die weiteren Chöre', () {
    final state = CalendarEventFormFactory.fromEntry(
      _entry([BackendChoir.dkm, BackendChoir.giehl]),
    ).copyWith(choir: BackendChoir.schola);
    expect(_choirsOf(CalendarEventFormCodec.toEventRow(state)), [
      'Schola',
      'Giehl',
    ]);
  });

  test(
    'Auswahl eines schon vorhandenen weiteren Chors erzeugt kein Duplikat',
    () {
      final state = CalendarEventFormFactory.fromEntry(
        _entry([BackendChoir.dkm, BackendChoir.giehl]),
      ).copyWith(choir: BackendChoir.giehl);
      expect(_choirsOf(CalendarEventFormCodec.toEventRow(state)), ['Giehl']);
    },
  );

  test('Termin ohne Chor schreibt null', () {
    final state = CalendarEventFormFactory.fromEntry(_entry(const []));
    expect(CalendarEventFormCodec.toEventRow(state)['choir'], isNull);
  });
}

void tripTests() {
  group('is_trip im Codec (R16)', () {
    test('Round-Trip über Factory und Codec', () {
      final entry = _entry([BackendChoir.dkm]).copyWith(isTrip: true);
      final state = CalendarEventFormFactory.fromEntry(entry);
      expect(state.isTrip, isTrue);
      expect(CalendarEventFormCodec.toEventRow(state)['is_trip'], 1);
      expect(
        CalendarEventFormCodec.toEventRow(
          state.copyWith(isTrip: false),
        )['is_trip'],
        0,
      );
    });

    test('Nur Typ event kann Reisetermin sein', () {
      final state = CalendarEventFormFactory.fromEntry(
        _entry([BackendChoir.dkm]).copyWith(isTrip: true),
      ).copyWith(type: CalendarEntryType.choir);
      expect(CalendarEventFormCodec.toEventRow(state)['is_trip'], 0);
    });

    test(
      'Mehrtägiger Termin über getrennte Start- und Enddaten bleibt erhalten',
      () {
        final state = CalendarEventFormFactory.fromEntry(_entry(const []))
            .copyWith(
              startTime: DateTime.utc(2026, 7, 11, 7),
              endTime: DateTime.utc(2026, 7, 13, 16),
            );
        final row = CalendarEventFormCodec.toEventRow(state);
        expect(row['start_time'], '2026-07-11T07:00:00.000Z');
        expect(row['end_time'], '2026-07-13T16:00:00.000Z');
      },
    );
  });
}
