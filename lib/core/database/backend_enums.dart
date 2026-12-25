enum CalendarEventType { lesson, event, meal, choir, breakType, unknown }

enum BackendChoir { dkm, raedlinger, giehl, szuczies, schola, unknown }

enum BackendVoice { sopran, alt, tenor, bass, unknown }

enum BackendSchoolTrack { ntg, musisch, unknown }

/// Entspricht dem Postgres-Enum `diet` (Anzeige = gespeicherter Wert).
enum BackendDiet { vegetarian, noRestriction, withMeat, withFish, unknown }

extension CalendarEventTypeCodec on CalendarEventType {
  static CalendarEventType fromBackend(String? raw) {
    final value = _normalize(raw);
    return switch (value) {
      'lesson' => CalendarEventType.lesson,
      // Legacy-Tippfehler aus älteren DB-Ständen.
      'lession' => CalendarEventType.lesson,
      'event' => CalendarEventType.event,
      'meal' => CalendarEventType.meal,
      'choir' => CalendarEventType.choir,
      'break' => CalendarEventType.breakType,
      // Legacy-Schreibweise aus altem App-Enum.
      'chor' => CalendarEventType.choir,
      _ => CalendarEventType.unknown,
    };
  }

  String? toBackend() {
    return switch (this) {
      CalendarEventType.lesson => 'lesson',
      CalendarEventType.event => 'event',
      CalendarEventType.meal => 'meal',
      CalendarEventType.choir => 'choir',
      CalendarEventType.breakType => 'break',
      CalendarEventType.unknown => null,
    };
  }
}

extension BackendChoirCodec on BackendChoir {
  static BackendChoir fromBackend(String? raw) {
    final value = _normalize(raw);
    return switch (value) {
      'dkm' => BackendChoir.dkm,
      'raedlinger' || 'rädlinger' => BackendChoir.raedlinger,
      'giehl' => BackendChoir.giehl,
      'szuczies' => BackendChoir.szuczies,
      'schola' => BackendChoir.schola,
      _ => BackendChoir.unknown,
    };
  }

  String? toBackend() {
    return switch (this) {
      BackendChoir.dkm => 'DKM',
      BackendChoir.raedlinger => 'Rädlinger',
      BackendChoir.giehl => 'Giehl',
      BackendChoir.szuczies => 'Szuczies',
      BackendChoir.schola => 'Schola',
      BackendChoir.unknown => null,
    };
  }
}

extension BackendVoiceCodec on BackendVoice {
  static BackendVoice fromBackend(String? raw) {
    final value = _normalize(raw);
    return switch (value) {
      'sopran' => BackendVoice.sopran,
      'alt' => BackendVoice.alt,
      'tenor' => BackendVoice.tenor,
      'bass' => BackendVoice.bass,
      _ => BackendVoice.unknown,
    };
  }

  String? toBackend() {
    return switch (this) {
      BackendVoice.sopran => 'Sopran',
      BackendVoice.alt => 'Alt',
      BackendVoice.tenor => 'Tenor',
      BackendVoice.bass => 'Bass',
      BackendVoice.unknown => null,
    };
  }
}

extension BackendSchoolTrackCodec on BackendSchoolTrack {
  static BackendSchoolTrack fromBackend(String? raw) {
    final value = _normalize(raw);
    return switch (value) {
      'ntg' => BackendSchoolTrack.ntg,
      'musisch' => BackendSchoolTrack.musisch,
      _ => BackendSchoolTrack.unknown,
    };
  }

  String? toBackend() {
    return switch (this) {
      BackendSchoolTrack.ntg => 'NTG',
      BackendSchoolTrack.musisch => 'Musisch',
      BackendSchoolTrack.unknown => null,
    };
  }
}

extension BackendDietCodec on BackendDiet {
  static BackendDiet fromBackend(String? raw) {
    final value = _normalize(raw);
    return switch (value) {
      // Vegan zählt für Profil und Filter als vegetarisch.
      'vegetarisch' || 'vegetarian' || 'vegan' => BackendDiet.vegetarian,
      'keine einschränkung' ||
      'keine einschraenkung' ||
      'omnivore' ||
      'alles' => BackendDiet.noRestriction,
      'mit fleisch' => BackendDiet.withMeat,
      'mit fisch' => BackendDiet.withFish,
      _ => BackendDiet.unknown,
    };
  }

  String? toBackend() {
    return switch (this) {
      BackendDiet.vegetarian => 'Vegetarisch',
      BackendDiet.noRestriction => 'Keine Einschränkung',
      BackendDiet.withMeat => 'Mit Fleisch',
      BackendDiet.withFish => 'Mit Fisch',
      BackendDiet.unknown => null,
    };
  }

  /// Filterwert, zu dem ein Gericht gehört. Nutzer wählen nur zwischen
  /// "Vegetarisch" und "Keine Einschränkung"; Fleisch- und Fischgerichte
  /// zählen deshalb als Alternative ohne Einschränkung.
  BackendDiet get filterDiet {
    return switch (this) {
      BackendDiet.withMeat || BackendDiet.withFish => BackendDiet.noRestriction,
      BackendDiet.vegetarian ||
      BackendDiet.noRestriction ||
      BackendDiet.unknown => this,
    };
  }
}

extension BackendChoirLabel on BackendChoir {
  String get displayLabel {
    return switch (this) {
      BackendChoir.dkm => 'DKM',
      BackendChoir.raedlinger => 'Rädlinger',
      BackendChoir.giehl => 'Giehl',
      BackendChoir.szuczies => 'Szuczies',
      BackendChoir.schola => 'Schola',
      BackendChoir.unknown => 'Unbekannt',
    };
  }
}

extension BackendVoiceLabel on BackendVoice {
  String get displayLabel {
    return switch (this) {
      BackendVoice.sopran => 'Sopran',
      BackendVoice.alt => 'Alt',
      BackendVoice.tenor => 'Tenor',
      BackendVoice.bass => 'Bass',
      BackendVoice.unknown => 'Unbekannt',
    };
  }
}

extension BackendSchoolTrackLabel on BackendSchoolTrack {
  String get displayLabel {
    return switch (this) {
      BackendSchoolTrack.ntg => 'NTG',
      BackendSchoolTrack.musisch => 'Musisch',
      BackendSchoolTrack.unknown => 'Unbekannt',
    };
  }
}

extension BackendDietLabel on BackendDiet {
  String get displayLabel {
    return switch (this) {
      BackendDiet.vegetarian => 'Vegetarisch',
      BackendDiet.noRestriction => 'Keine Einschränkung',
      BackendDiet.withMeat => 'Mit Fleisch',
      BackendDiet.withFish => 'Mit Fisch',
      BackendDiet.unknown => 'Unbekannt',
    };
  }
}

/// Genaue Kennzeichnung eines Gerichts für das Foto-Badge im Speiseplan.
///
/// [BackendDiet] bleibt die grobe Einteilung für Profil und Filter; diese Art
/// unterscheidet zusätzlich vegan sowie Fleisch und Fisch.
enum MealDietKind { vegetarian, vegan, meat, fish, unknown }

extension MealDietKindCodec on MealDietKind {
  static MealDietKind fromBackend(String? raw) {
    return switch (_normalize(raw)) {
      'vegetarisch' || 'vegetarian' => MealDietKind.vegetarian,
      'vegan' => MealDietKind.vegan,
      'mit fleisch' || 'fleisch' || 'meat' => MealDietKind.meat,
      'mit fisch' || 'fisch' || 'fish' => MealDietKind.fish,
      _ => MealDietKind.unknown,
    };
  }

  /// Badge-Text; `null`, wenn kein Badge gezeigt wird.
  String? get badgeLabel {
    return switch (this) {
      MealDietKind.vegetarian => 'Vegetarisch',
      MealDietKind.vegan => 'Vegan',
      MealDietKind.meat => 'Mit Fleisch',
      MealDietKind.fish => 'Mit Fisch',
      MealDietKind.unknown => null,
    };
  }
}

String _normalize(String? raw) {
  if (raw == null) return '';
  var trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  // Wrapper aus Postgres/Serialisierung entfernen, z. B. "{NTG}" oder "[NTG]".
  while ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
      (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
    trimmed = trimmed.substring(1, trimmed.length - 1).trim();
    if (trimmed.isEmpty) return '';
  }
  // Falls ein Einzelelement als CSV o. ä. serialisiert wurde, erstes Token nutzen.
  if (trimmed.contains(',')) {
    trimmed = trimmed
        .split(',')
        .map((part) => part.trim())
        .firstWhere((part) => part.isNotEmpty, orElse: () => '');
    if (trimmed.isEmpty) return '';
  }
  // Support für Werte wie "CalendarEntryType.lesson" oder "public.type.lesson".
  if (trimmed.contains('.')) {
    trimmed = trimmed.split('.').last;
  }
  // Quotes aus serialisierten/geloggten Werten entfernen.
  trimmed = trimmed.replaceAll('"', '').replaceAll("'", '');
  return trimmed.toLowerCase();
}
