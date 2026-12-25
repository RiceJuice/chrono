import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/domain/schedule_day_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

DateTime _d(int d) => DateTime(2026, 12, d);

CalendarEntry _trip() => CalendarEntry(
  id: 'e',
  eventName: 'Reise',
  startTime: DateTime(2026, 12, 11, 8).toUtc(),
  endTime: DateTime(2026, 12, 13, 17).toUtc(),
  accentColor: Colors.blue,
  type: CalendarEntryType.event,
);

void main() {
  setUpAll(() => initializeDateFormatting('de'));

  final days = [_d(11), _d(12), _d(13)];

  test('erster Tag: ab Startzeit, Gesamtspanne bleibt sichtbar', () {
    final h = scheduleDayHeader(_trip(), days, 0)!;
    expect(h.dateText, 'Freitag, 11. Dezember');
    expect(h.timeText, 'ab 08:00 Uhr');
    expect(h.rangeText, 'Tag 1 von 3 · 11.–13. Dezember');
  });

  test('mittlerer Tag: ganztägig', () {
    final h = scheduleDayHeader(_trip(), days, 1)!;
    expect(h.dateText, 'Samstag, 12. Dezember');
    expect(h.timeText, 'ganztägig');
    expect(h.rangeText, 'Tag 2 von 3 · 11.–13. Dezember');
  });

  test('letzter Tag: bis Endzeit', () {
    final h = scheduleDayHeader(_trip(), days, 2)!;
    expect(h.timeText, 'bis 17:00 Uhr');
  });

  test('monatsübergreifend und ungültige Werte', () {
    final h = scheduleDayHeader(_trip(), [_d(11), _d(12), _d(13)], 0)!;
    expect(h.rangeText.contains('Dezember'), isTrue);
    expect(scheduleDayHeader(_trip(), days, 5), isNull);
    expect(scheduleDayHeader(_trip(), [_d(11)], 0), isNull);
  });
}
