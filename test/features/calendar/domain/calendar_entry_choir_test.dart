import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/calendar_entry_choir.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_display_filters.dart';
import 'package:chronoapp/features/calendar/domain/filter/calendar_filter_defaults.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEntry _entry(List<BackendChoir> choirs) => CalendarEntry(
  id: 'e',
  eventName: 'Konzert',
  startTime: DateTime.utc(2026, 7, 12, 14),
  endTime: DateTime.utc(2026, 7, 12, 16),
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
  choirs: choirs,
);

void main() {
  const own = ['giehl'];

  test('Treffer, wenn irgendein Chor des Termins ein eigener ist', () {
    expect(
      calendarEntryMatchesOwnChoirs(
        _entry([BackendChoir.dkm, BackendChoir.giehl]),
        own,
      ),
      isTrue,
    );
    expect(
      calendarEntryMatchesOwnChoirs(
        _entry([BackendChoir.dkm, BackendChoir.schola]),
        own,
      ),
      isFalse,
    );
    expect(calendarEntryMatchesOwnChoirs(_entry(const []), own), isTrue);
  });

  test('Anzeige-Chor ist der eigene, sonst der erste', () {
    final e = _entry([BackendChoir.dkm, BackendChoir.giehl]);
    expect(calendarEntryDisplayChoir(e, own), BackendChoir.giehl);
    expect(calendarEntryDisplayChoir(e, const ['schola']), BackendChoir.dkm);
  });

  test('eigener Chor wird nach vorn gestellt, nichts geht verloren', () {
    final e = calendarEntryWithOwnChoirFirst(
      _entry([BackendChoir.dkm, BackendChoir.giehl]),
      own,
    );
    expect(e.choir, BackendChoir.giehl);
    expect(e.choirs, [BackendChoir.giehl, BackendChoir.dkm]);
  });

  test(
    'Anzeige-Pipeline nutzt den eigenen Chor für Farbe und Beschriftung',
    () {
      final filters = calendarFiltersStateFromProfileFields(
        choir: 'Giehl',
        voice: 'Bass',
        className: '10',
      );
      final result = applyCalendarDisplayFilters(
        entries: [
          _entry([BackendChoir.dkm, BackendChoir.giehl]),
        ],
        filters: filters,
        hideUnknownWhenFilterActive: false,
        forEventList: true,
      );
      expect(result.single.choir, BackendChoir.giehl);
    },
  );
}
