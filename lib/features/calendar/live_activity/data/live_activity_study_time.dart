import 'dart:convert';

/// Studienversion R12: Live Activities unter einer Studienzeit.
///
/// Die App rechnet Live Activities in Studienzeit. ActivityKit wertet
/// Zeitpunkte aber nach der echten Uhr aus (Countdown, Fortschritt). Deshalb
/// werden alle Zeitpunkte an der Übergabe an das System in echte Zeit
/// umgerechnet (echte Zeit = Studienzeit - Versatz). Damit das Widget trotzdem
/// die Uhrzeiten der Studienzeit anzeigt, bekommt es den Versatz als
/// [kLiveActivityDisplayOffsetKey] mit.

/// Prefix der Activity-ID unter einer Studienzeit. Das Backend adressiert
/// Activities über `timetable_<Tag>` bzw. `event_<id>`; mit eigenem Prefix
/// kann es eine Studien-Activity weder aktualisieren noch beenden.
const String kStudyLiveActivityIdPrefix = 'study_';

/// Feld im Payload: Versatz der Studienzeit in Millisekunden. Das Widget
/// addiert ihn nur für angezeigte Uhrzeiten.
const String kLiveActivityDisplayOffsetKey = 'displayOffsetMs';

/// Zeitpunkte im Payload (Millisekunden seit Epoche).
const List<String> _timestampKeys = [
  'segmentStartMs',
  'segmentEndMs',
  'activityStartMs',
  'dayEndMs',
];

/// Activity-ID für das System. Ohne Studienzeit unverändert.
String liveActivitySystemId(String customId, {required bool simulated}) {
  if (!simulated) return customId;
  return '$kStudyLiveActivityIdPrefix$customId';
}

/// Payload für das System: Zeitpunkte in echter Zeit plus
/// [kLiveActivityDisplayOffsetKey]. Ohne Versatz unverändert.
Map<String, dynamic> liveActivityPayloadForSystem(
  Map<String, dynamic> payload,
  Duration offset,
) {
  if (offset == Duration.zero) return payload;
  final shiftMs = offset.inMilliseconds;
  final result = Map<String, dynamic>.of(payload);

  for (final key in _timestampKeys) {
    final value = result[key];
    if (value is num) result[key] = value.toInt() - shiftMs;
  }

  final segmentsJson = result['segmentsJson'];
  if (segmentsJson is String && segmentsJson.isNotEmpty) {
    result['segmentsJson'] = _shiftSegmentsJson(segmentsJson, shiftMs);
  }

  result[kLiveActivityDisplayOffsetKey] = shiftMs;
  return result;
}

String _shiftSegmentsJson(String segmentsJson, int shiftMs) {
  final Object? decoded;
  try {
    decoded = jsonDecode(segmentsJson);
  } catch (_) {
    return segmentsJson;
  }
  if (decoded is! List) return segmentsJson;

  final shifted = decoded.map((segment) {
    if (segment is! Map) return segment;
    final copy = Map<String, dynamic>.from(segment);
    for (final key in const ['startMs', 'endMs']) {
      final value = copy[key];
      if (value is num) copy[key] = value.toInt() - shiftMs;
    }
    return copy;
  }).toList();
  return jsonEncode(shifted);
}

/// Felder, die ein Server-Push nicht mitschickt: `segmentsJson` ist groß
/// (APNs erlaubt 4 KB) und das Widget nutzt es nur als Rückfall; dafür liegt
/// der Wert vom App-Start noch in den App-Group-Daten.
const Set<String> _pushOmittedKeys = {'segmentsJson'};

/// `content-state` für einen Server-Push an eine Studien-Activity: wie
/// [liveActivityPayloadForSystem], aber nur JSON-Werte und ohne große Felder.
Map<String, dynamic> studyLiveActivityPushContentState(
  Map<String, dynamic> payload,
  Duration offset,
) {
  final system = liveActivityPayloadForSystem(payload, offset);
  return {
    for (final entry in system.entries)
      if (!_pushOmittedKeys.contains(entry.key) &&
          (entry.value is String || entry.value is num || entry.value is bool))
        entry.key: entry.value,
  };
}
