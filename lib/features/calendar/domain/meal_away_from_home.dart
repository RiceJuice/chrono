import 'package:chronoapp/core/database/backend_enums.dart';
import 'package:chronoapp/features/calendar/domain/models/calendar_entry.dart';

/// Ort einer Mahlzeit außer Haus, sonst `null`.
///
/// Außer Haus ist eine Mahlzeit, die nur für bestimmte Chöre gilt (zum
/// Beispiel das Abendessen der Konzertbesetzung am Konzertort) und einen Ort
/// hat. Das Essen im Haus hat keinen Chor; vorgezogene Chor-Mahlzeiten im
/// Speisesaal haben keinen Ort und gelten deshalb nicht als außer Haus.
String? mealAwayFromHomeLocation(CalendarEntry entry) {
  if (entry.type != CalendarEntryType.meal) return null;
  final hasChoir = entry.choirs.any((c) => c != BackendChoir.unknown);
  if (!hasChoir) return null;
  final location = (entry.location ?? '').trim();
  return location.isEmpty ? null : location;
}

/// Anzeigetext, zum Beispiel „Außer Haus: Schulaula St. Wolfgang“.
String? mealAwayFromHomeLabel(CalendarEntry entry) {
  final location = mealAwayFromHomeLocation(entry);
  return location == null ? null : 'Außer Haus: $location';
}
