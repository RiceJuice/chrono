import 'models/calendar_entry.dart';

/// Ob ein Beginn eine Uhrzeit hat: `false`, wenn er lokal genau 00:00 ist.
bool calendarStartHasClockTime(DateTime start) {
  final local = start.toLocal();
  return !(local.hour == 0 &&
      local.minute == 0 &&
      local.second == 0 &&
      local.millisecond == 0 &&
      local.microsecond == 0);
}

/// Ob ein Eintrag eine Uhrzeit hat.
///
/// `false`, wenn der Beginn lokal genau 00:00 ist (Termin ohne Uhrzeit,
/// Anzeige „ganztägig“). Ferien (`break`) sind ohnehin ganztägig und bleiben
/// unverändert (`true`).
bool calendarEntryHasClockTime(CalendarEntry entry) {
  if (entry.type == CalendarEntryType.breakType) return true;
  return calendarStartHasClockTime(entry.startTime);
}
