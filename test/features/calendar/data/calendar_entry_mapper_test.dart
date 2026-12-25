import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/data/calendar_entry_mapper.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEntry _entry({
  List<BackendChoir>? choirs,
  BackendChoir choir = BackendChoir.unknown,
}) {
  return CalendarEntry(
    id: 'a',
    eventName: 'x',
    startTime: DateTime.utc(2026, 7, 12, 14),
    endTime: DateTime.utc(2026, 7, 12, 16),
    accentColor: Colors.blue,
    type: CalendarEntryType.event,
    choir: choir,
    choirs: choirs,
  );
}

void main() {
  group('CalendarEntryMapper.parseChoirs', () {
    test('liest alle Chöre aus JSON-Array', () {
      expect(CalendarEntryMapper.parseChoirs('["Giehl","DKM"]'), [
        BackendChoir.giehl,
        BackendChoir.dkm,
      ]);
    });

    test('liest Postgres-Array und Skalar', () {
      expect(CalendarEntryMapper.parseChoirs('{Giehl,Schola}'), [
        BackendChoir.giehl,
        BackendChoir.schola,
      ]);
      expect(CalendarEntryMapper.parseChoirs('Giehl'), [BackendChoir.giehl]);
    });

    test('leer und null ergeben leere Liste, unbekannte entfallen', () {
      expect(CalendarEntryMapper.parseChoirs(null), isEmpty);
      expect(CalendarEntryMapper.parseChoirs('[]'), isEmpty);
      expect(CalendarEntryMapper.parseChoirs('["Giehl","Xyz","Giehl"]'), [
        BackendChoir.giehl,
      ]);
    });
  });

  group('CalendarEntryMapper.parseIsTrip', () {
    test('liest 0/1, bool und Text robust', () {
      expect(CalendarEntryMapper.parseIsTrip(1), isTrue);
      expect(CalendarEntryMapper.parseIsTrip(0), isFalse);
      expect(CalendarEntryMapper.parseIsTrip(true), isTrue);
      expect(CalendarEntryMapper.parseIsTrip('true'), isTrue);
      expect(CalendarEntryMapper.parseIsTrip('1'), isTrue);
      expect(CalendarEntryMapper.parseIsTrip('false'), isFalse);
      expect(CalendarEntryMapper.parseIsTrip(null), isFalse);
    });
  });

  group('CalendarEntry', () {
    test('choirs folgt choir, wenn nicht gesetzt', () {
      expect(_entry(choir: BackendChoir.dkm).choirs, [BackendChoir.dkm]);
      expect(_entry().choirs, isEmpty);
    });

    test('choirs im Konstruktor und copyWith halten choir konsistent', () {
      final e = _entry(choirs: [BackendChoir.giehl, BackendChoir.dkm]);
      expect(e.choir, BackendChoir.giehl);
      final c = e.copyWith(choirs: [BackendChoir.dkm, BackendChoir.giehl]);
      expect(c.choir, BackendChoir.dkm);
      expect(e.copyWith(choirs: const []).choir, BackendChoir.unknown);
    });

    test('Ablaufplan-Grenzen lassen sich per Flag löschen', () {
      final e = _entry().copyWith(
        firstScheduleStart: DateTime.utc(2026, 7, 11),
        lastScheduleEnd: DateTime.utc(2026, 7, 13),
      );
      final cleared = e.copyWith(
        clearFirstScheduleStart: true,
        clearLastScheduleEnd: true,
      );
      expect(cleared.firstScheduleStart, isNull);
      expect(cleared.lastScheduleEnd, isNull);
    });

    test('copyWith behält und ersetzt neue Felder', () {
      final base = _entry(
        choirs: [BackendChoir.dkm, BackendChoir.giehl],
        choir: BackendChoir.dkm,
      ).copyWith(isTrip: true, lastScheduleEnd: DateTime.utc(2026, 7, 13));
      final copy = base.copyWith(note: 'n');
      expect(copy.choirs, [BackendChoir.dkm, BackendChoir.giehl]);
      expect(copy.isTrip, isTrue);
      expect(copy.lastScheduleEnd, DateTime.utc(2026, 7, 13));
    });
  });
}
