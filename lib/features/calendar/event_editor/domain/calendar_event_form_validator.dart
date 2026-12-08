import 'package:rrule/rrule.dart';

import '../../../../core/database/backend_enums.dart';
import '../../domain/models/calendar_entry.dart';
import 'calendar_event_form_mode.dart';
import 'calendar_event_form_state.dart';
import 'calendar_series_edit_state.dart';

class CalendarEventFormValidationResult {
  const CalendarEventFormValidationResult({this.errorMessage});

  final String? errorMessage;

  bool get isValid => errorMessage == null;
}

class CalendarEventFormValidator {
  CalendarEventFormValidator._();

  static const Duration minimumEventDuration = Duration(minutes: 30);

  static CalendarEventFormValidationResult validate({
    required String eventName,
    required DateTime startTime,
    required DateTime endTime,
    CalendarSeriesEditState? seriesEdit,
    CalendarEventFormMode mode = CalendarEventFormMode.edit,
    CalendarEntryType? type,
    BackendChoir choir = BackendChoir.unknown,
    List<BackendVoice> voices = const <BackendVoice>[],
    BackendSchoolTrack schoolTrack = BackendSchoolTrack.unknown,
    String? className,
  }) {
    if (eventName.trim().isEmpty) {
      return const CalendarEventFormValidationResult(
        errorMessage: 'Bitte einen Terminnamen eingeben.',
      );
    }
    if (!endTime.isAfter(startTime)) {
      return const CalendarEventFormValidationResult(
        errorMessage: 'Die Endzeit muss nach der Startzeit liegen.',
      );
    }

    // Die Datenbank lehnt Termine und Chor-Termine ohne brauchbare Zeit ab;
    // ein abgelehnter Upload würde die Upload-Warteschlange blockieren.
    if (seriesEdit == null &&
        (type == CalendarEntryType.event || type == CalendarEntryType.choir)) {
      final local = startTime.toLocal();
      if (local.hour == 0 && local.minute == 0) {
        return const CalendarEventFormValidationResult(
          errorMessage:
              'Bitte eine Uhrzeit für den Beginn wählen. 00:00 Uhr ist nicht erlaubt.',
        );
      }
      if (endTime.difference(startTime) < minimumEventDuration) {
        return const CalendarEventFormValidationResult(
          errorMessage: 'Ein Termin muss mindestens 30 Minuten dauern.',
        );
      }
    }

    if (mode == CalendarEventFormMode.create &&
        !CalendarEventFormState.audienceIsSet(
          choir: choir,
          voices: voices,
          schoolTrack: schoolTrack,
          className: className,
        )) {
      return const CalendarEventFormValidationResult(
        errorMessage:
            'Bitte mindestens eine Zuordnung wählen (Chor, Stimmen, Schulzweig oder Klasse).',
      );
    }

    final series = seriesEdit;
    if (series != null) {
      if (series.frequency == Frequency.weekly && series.weekdays.isEmpty) {
        return const CalendarEventFormValidationResult(
          errorMessage: 'Bitte mindestens einen Wochentag wählen.',
        );
      }
      final end = series.seriesEnd;
      if (end != null && end.isBefore(series.seriesStart)) {
        return const CalendarEventFormValidationResult(
          errorMessage: 'Das Serienende muss nach dem Serienbeginn liegen.',
        );
      }
    }

    return const CalendarEventFormValidationResult();
  }
}
