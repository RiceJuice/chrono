import 'package:chronoapp/core/time/app_date_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppDateTime.utcBoundsForLocalDay', () {
    test('Normaltag hat 24 Stunden', () {
      final (start, end) = AppDateTime.utcBoundsForLocalDay(
        DateTime(2026, 7, 1),
      );
      expect(start, DateTime.utc(2026, 6, 30, 22));
      expect(end, DateTime.utc(2026, 7, 1, 22));
    });

    test('29.03.2026 (Sommerzeit) hat 23 Stunden und endet um Mitternacht', () {
      final (start, end) = AppDateTime.utcBoundsForLocalDay(
        DateTime(2026, 3, 29),
      );
      expect(start, DateTime.utc(2026, 3, 28, 23));
      expect(end, DateTime.utc(2026, 3, 29, 22));
      expect(end.toLocal(), DateTime(2026, 3, 30));
    });

    test('25.10.2026 (Winterzeit) hat 25 Stunden und endet um Mitternacht', () {
      final (start, end) = AppDateTime.utcBoundsForLocalDay(
        DateTime(2026, 10, 25),
      );
      expect(start, DateTime.utc(2026, 10, 24, 22));
      expect(end, DateTime.utc(2026, 10, 25, 23));
      expect(end.toLocal(), DateTime(2026, 10, 26));
    });
  });

  group('AppDateTime local calendar', () {
    test('sameWeekdayInWeekOf keeps weekday across DST spring week', () {
      final monday = DateTime(2026, 3, 30);
      final friday = DateTime(2026, 3, 27);
      final result = AppDateTime.sameWeekdayInWeekOf(
        weekReference: monday,
        weekdaySource: friday,
      );
      expect(result.year, 2026);
      expect(result.month, 4);
      expect(result.day, 3);
    });

    test('localCalendarDaysBetween differs from Duration.inDays after DST', () {
      final anchor = DateTime(2018, 1, 1);
      final target = DateTime(2026, 3, 30);
      expect(
        AppDateTime.localCalendarDaysBetween(anchor, target),
        isNot(target.difference(anchor).inDays),
      );
    });
  });

  group('AppDateTime.formatLocalFullWeekdays', () {
    test('formats single weekday adverbially', () {
      expect(AppDateTime.formatLocalFullWeekdays({DateTime.monday}), 'Montags');
    });

    test('joins two weekdays with und', () {
      expect(
        AppDateTime.formatLocalFullWeekdays({
          DateTime.wednesday,
          DateTime.monday,
        }),
        'Montags und Mittwochs',
      );
    });

    test('formats weekdays in Monday-first order with und', () {
      expect(
        AppDateTime.formatLocalFullWeekdays({
          DateTime.wednesday,
          DateTime.monday,
          DateTime.friday,
        }),
        'Montags, Mittwochs und Freitags',
      );
    });
  });

  group('AppDateTime.parseDatabaseTimeOnDate', () {
    test('converts Postgres timetz values with hour-only offsets', () {
      final parsed = AppDateTime.parseDatabaseTimeOnDate(
        DateTime(2026, 5, 5),
        '10:35:00+02',
      );

      expect(parsed, DateTime.utc(2026, 5, 5, 8, 35));
    });

    test('converts Postgres timetz values with minute offsets', () {
      final parsed = AppDateTime.parseDatabaseTimeOnDate(
        DateTime(2026, 5, 5),
        '10:35:00+02:30',
      );

      expect(parsed, DateTime.utc(2026, 5, 5, 8, 5));
    });
  });
}
