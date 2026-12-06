import 'package:intl/intl.dart';

/// Formatierung für Datum/Uhrzeit im Event-Editor.
class EventDateTimePickers {
  EventDateTimePickers._();

  static final DateFormat _dateFormat = DateFormat('dd.MM.yyyy', 'de');
  static final DateFormat _shortDateFormat = DateFormat('d. MMM y', 'de');

  static String formatDate(DateTime value) =>
      _dateFormat.format(value.toLocal());

  /// Kompakte Datumsangabe wie in der Apple-Kalender-App („6. Dez. 2026").
  static String formatDateShort(DateTime value) =>
      _shortDateFormat.format(value.toLocal());
}
