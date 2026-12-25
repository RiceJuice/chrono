import '../../../core/database/backend_enums.dart';
import 'filter/calendar_filter_text.dart';
import 'models/calendar_entry.dart';

/// Ob [choir] einer der eigenen Chöre ist (normalisierte Filterwerte).
bool _isOwnChoir(BackendChoir choir, Iterable<String> ownChoirs) {
  final normalized = normalizeCalendarFilterText(choir.toBackend());
  return normalized != null && ownChoirs.contains(normalized);
}

/// Treffer, wenn der Termin keinen Chor hat oder irgendein Chor des Termins
/// ein eigener ist.
bool calendarEntryMatchesOwnChoirs(
  CalendarEntry entry,
  Iterable<String> ownChoirs,
) {
  if (entry.choirs.isEmpty) return true;
  return entry.choirs.any((choir) => _isOwnChoir(choir, ownChoirs));
}

/// Chor für Farbe und Beschriftung: der erste eigene Chor des Termins, sonst
/// der erste Chor.
BackendChoir calendarEntryDisplayChoir(
  CalendarEntry entry,
  Iterable<String> ownChoirs,
) {
  for (final choir in entry.choirs) {
    if (_isOwnChoir(choir, ownChoirs)) return choir;
  }
  return entry.choir;
}

/// Stellt einen eigenen Chor an die erste Stelle, damit [CalendarEntry.choir]
/// (Farbe, Beschriftung) ihn zeigt. Gibt [entry] unverändert zurück, wenn
/// nichts zu ändern ist.
CalendarEntry calendarEntryWithOwnChoirFirst(
  CalendarEntry entry,
  Iterable<String> ownChoirs,
) {
  if (entry.choirs.length < 2 || ownChoirs.isEmpty) return entry;
  final display = calendarEntryDisplayChoir(entry, ownChoirs);
  if (display == entry.choir) return entry;
  return entry.copyWith(
    choirs: [display, ...entry.choirs.where((choir) => choir != display)],
  );
}
