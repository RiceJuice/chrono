import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/filter/calendar_filters_state.dart';
import '../../../domain/preview/calendar_settings_kind.dart';
import 'calendar_settings_filter_widgets.dart';

/// Ob das Fenster "Kalender-Ansicht" gerade offen ist. Solange es offen ist,
/// blendet der Kalenderkopf die Abweichungszeile aus.
class CalendarViewSheetOpen extends Notifier<bool> {
  @override
  bool build() => false;

  void set({required bool isOpen}) => state = isOpen;
}

final calendarViewSheetOpenProvider =
    NotifierProvider<CalendarViewSheetOpen, bool>(CalendarViewSheetOpen.new);

bool _sameValues(List<String> a, List<String> b) {
  final setA = a.toSet();
  final setB = b.toSet();
  return setA.length == setB.length && setA.containsAll(setB);
}

/// Weicht die Auswahl eines Bereichs vom gespeicherten Profil ab?
///
/// Vergleicht die Werte unabhängig von Reihenfolge und davon, ob sie explizit
/// angetippt wurden. So zählt "Alle" bei gesetztem Profilwert als Abweichung,
/// das erneute Antippen des Profilwerts dagegen nicht.
bool calendarViewAreaDeviates(
  CalendarFiltersState filters,
  CalendarSettingsKind kind,
) {
  return switch (kind) {
    CalendarSettingsKind.choir =>
      !_sameValues(filters.choirs, filters.defaultChoirs) ||
          !_sameValues(filters.voices, filters.defaultVoices),
    CalendarSettingsKind.meal => !_sameValues(
      filters.diets,
      filters.defaultDiets,
    ),
    CalendarSettingsKind.school =>
      !_sameValues(filters.classNames, filters.defaultClassNames) ||
          !_sameValues(filters.schoolTracks, filters.defaultSchoolTracks),
  };
}

/// Bereiche mit Abweichung, in der Reihenfolge der Zeilen im Fenster.
List<CalendarSettingsKind> calendarViewDeviatingAreas(
  CalendarFiltersState filters,
) {
  return [
    for (final kind in CalendarSettingsKind.values)
      if (calendarViewAreaDeviates(filters, kind)) kind,
  ];
}

bool calendarViewHasDeviation(CalendarFiltersState filters) =>
    calendarViewDeviatingAreas(filters).isNotEmpty;

String _joinLabels(List<String> values, String Function(String) labelFor) =>
    values.map(labelFor).join(', ');

/// Kurze Zusammenfassung der aktuellen Auswahl eines Bereichs,
/// zum Beispiel "Giehl · Bass" oder "Klasse 11A · NTG".
String calendarViewAreaSummary(
  CalendarFiltersState filters,
  CalendarSettingsKind kind,
) {
  switch (kind) {
    case CalendarSettingsKind.choir:
      if (filters.choirs.isEmpty && filters.voices.isEmpty) return 'Alle';
      final choirs = filters.choirs.isEmpty
          ? 'Alle Chöre'
          : _joinLabels(filters.choirs, calendarFilterChoirLabel);
      final voices = filters.voices.isEmpty
          ? 'Alle Stimmen'
          : _joinLabels(filters.voices, calendarFilterVoiceLabel);
      return '$choirs · $voices';
    case CalendarSettingsKind.meal:
      if (filters.diets.isEmpty) return 'Keine Einschränkung';
      return _joinLabels(filters.diets, calendarFilterDietLabel);
    case CalendarSettingsKind.school:
      if (filters.classNames.isEmpty && filters.schoolTracks.isEmpty) {
        return 'Alle';
      }
      final classes = filters.classNames.isEmpty
          ? 'Alle Klassen'
          : 'Klasse ${_joinLabels(filters.classNames, calendarFilterClassLabel)}';
      final tracks = filters.schoolTracks.isEmpty
          ? 'Alle Zweige'
          : _joinLabels(filters.schoolTracks, calendarFilterSchoolTrackLabel);
      return '$classes · $tracks';
  }
}

/// Text der Abweichungszeile im Kalender, zum Beispiel
/// "Ansicht: Rädlinger · Sopran". `null`, wenn nichts abweicht.
String? calendarViewDeviationLabel(CalendarFiltersState filters) {
  final areas = calendarViewDeviatingAreas(filters);
  if (areas.isEmpty) return null;
  return 'Ansicht: ${areas.map((kind) => calendarViewAreaSummary(filters, kind)).join(' · ')}';
}
