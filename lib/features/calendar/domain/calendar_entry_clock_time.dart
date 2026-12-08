import 'models/calendar_entry.dart';

/// Ob ein Eintrag eine Uhrzeit hat.
///
/// `false`, wenn der Beginn lokal genau 00:00 ist (Termin ohne Uhrzeit,
/// Anzeige „ganztägig“). Ferien (`break`) sind ohnehin ganztägig und bleiben
/// unverändert (`true`).
bool calendarEntryHasClockTime(CalendarEntry entry) {
  if (entry.type == CalendarEntryType.breakType) return true;
  final start = entry.startTime.toLocal();
  return !(start.hour == 0 &&
      start.minute == 0 &&
      start.second == 0 &&
      start.millisecond == 0 &&
      start.microsecond == 0);
}
