import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';
import 'package:chronoapp/features/calendar/event_editor/domain/calendar_event_form_validator.dart';
import 'package:chronoapp/features/calendar/event_editor/domain/calendar_series_edit_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rrule/rrule.dart';

CalendarEventFormValidationResult _validate({
  required DateTime start,
  required DateTime end,
  CalendarEntryType type = CalendarEntryType.event,
}) {
  return CalendarEventFormValidator.validate(
    eventName: 'Konzert',
    startTime: start.toUtc(),
    endTime: end.toUtc(),
    type: type,
    choir: BackendChoir.giehl,
  );
}

void main() {
  group('Termine und Chor-Termine (B05)', () {
    for (final type in [CalendarEntryType.event, CalendarEntryType.choir]) {
      test('${type.name}: gültiger Termin', () {
        final r = _validate(
          start: DateTime(2026, 7, 12, 16),
          end: DateTime(2026, 7, 12, 17),
          type: type,
        );
        expect(r.isValid, isTrue);
      });

      test('${type.name}: genau 30 Minuten sind erlaubt', () {
        final r = _validate(
          start: DateTime(2026, 7, 12, 16),
          end: DateTime(2026, 7, 12, 16, 30),
          type: type,
        );
        expect(r.isValid, isTrue);
      });

      test('${type.name}: unter 30 Minuten wird abgelehnt', () {
        final r = _validate(
          start: DateTime(2026, 7, 12, 16),
          end: DateTime(2026, 7, 12, 16, 29),
          type: type,
        );
        expect(r.errorMessage, 'Ein Termin muss mindestens 30 Minuten dauern.');
      });

      test('${type.name}: Beginn um 00:00 wird abgelehnt', () {
        final r = _validate(
          start: DateTime(2026, 7, 12),
          end: DateTime(2026, 7, 12, 10),
          type: type,
        );
        expect(
          r.errorMessage,
          'Bitte eine Uhrzeit für den Beginn wählen. 00:00 Uhr ist nicht erlaubt.',
        );
      });

      test('${type.name}: Ende gleich Beginn bleibt abgelehnt', () {
        final r = _validate(
          start: DateTime(2026, 7, 12, 16),
          end: DateTime(2026, 7, 12, 16),
          type: type,
        );
        expect(r.errorMessage, 'Die Endzeit muss nach der Startzeit liegen.');
      });
    }

    test('mehrtägig über getrennte Start- und Enddaten ist gültig', () {
      final r = _validate(
        start: DateTime(2026, 7, 11, 9, 15),
        end: DateTime(2026, 7, 13, 18),
      );
      expect(r.isValid, isTrue);
    });
  });

  group('Serien-Termine', () {
    CalendarEventFormValidationResult series(DateTime s, DateTime e) {
      return CalendarEventFormValidator.validate(
        eventName: 'Probe',
        startTime: s.toUtc(),
        endTime: e.toUtc(),
        type: CalendarEntryType.choir,
        choir: BackendChoir.giehl,
        seriesEdit: CalendarSeriesEditState(
          frequency: Frequency.daily,
          interval: 1,
          weekdays: const {},
          seriesStart: DateTime(2026, 7, 1),
        ),
      );
    }

    test('Einzel-Override mit Beginn 00:00 wird abgelehnt', () {
      final r = series(DateTime(2026, 7, 12), DateTime(2026, 7, 12, 10));
      expect(r.isValid, isFalse);
    });

    test('Einzel-Override unter 30 Minuten wird abgelehnt', () {
      final r = series(DateTime(2026, 7, 12, 9), DateTime(2026, 7, 12, 9, 10));
      expect(r.errorMessage, 'Ein Termin muss mindestens 30 Minuten dauern.');
    });

    test('gültige Serien-Zeit wird akzeptiert', () {
      final r = series(DateTime(2026, 7, 12, 9), DateTime(2026, 7, 12, 10));
      expect(r.isValid, isTrue);
    });
  });

  group('andere Typen', () {
    test('Unterricht darf kürzer als 30 Minuten sein', () {
      final r = _validate(
        start: DateTime(2026, 7, 12, 8),
        end: DateTime(2026, 7, 12, 8, 20),
        type: CalendarEntryType.lesson,
      );
      expect(r.isValid, isTrue);
    });
  });
}
