/// Studienversion R12: geplante Updates einer Live Activity unter einer
/// Studienzeit.
///
/// Läuft die App nicht (Handy gesperrt), sendet das Backend diese Updates zur
/// richtigen Zeit an die Activity (Edge Function `study-live-activity`).
/// Alle Zeitpunkte hier sind App-Zeit (Studienzeit); umgerechnet wird erst
/// beim Speichern.
class StudyLiveActivityPlannedUpdate {
  const StudyLiveActivityPlannedUpdate({
    required this.at,
    required this.ended,
    required this.payload,
  });

  /// Zeitpunkt in App-Zeit.
  final DateTime at;

  /// `true`: Activity zu diesem Zeitpunkt beenden.
  final bool ended;

  /// Payload wie für `createOrUpdatePayload` (App-Zeit).
  final Map<String, dynamic> payload;
}

/// Zustand einer Activity zu einem Zeitpunkt: Payload und Fingerabdruck.
typedef StudyLiveActivityState = ({
  Map<String, dynamic> payload,
  String fingerprint,
});

/// Plant die Updates nach [now].
///
/// [boundaries]: Zeitpunkte, an denen sich die Anzeige ändern kann (mehr
/// schadet nicht; Zeitpunkte ohne Änderung fallen weg). [resolveAt] liefert
/// den Zustand zu einem Zeitpunkt; `null` heißt: nichts mehr anzuzeigen,
/// die Activity endet dort.
List<StudyLiveActivityPlannedUpdate> planStudyLiveActivityUpdates({
  required Iterable<DateTime> boundaries,
  required DateTime now,
  required StudyLiveActivityState? Function(DateTime at) resolveAt,
}) {
  final current = resolveAt(now);
  if (current == null) return const [];

  final times =
      boundaries.where((at) => at.isAfter(now)).map((at) => at.toUtc()).toSet()
          .toList()
        ..sort();

  final updates = <StudyLiveActivityPlannedUpdate>[];
  var last = current;
  for (final at in times) {
    final state = resolveAt(at.toLocal());
    if (state == null) {
      updates.add(
        StudyLiveActivityPlannedUpdate(
          at: at.toLocal(),
          ended: true,
          payload: last.payload,
        ),
      );
      break;
    }
    if (state.fingerprint == last.fingerprint) continue;
    updates.add(
      StudyLiveActivityPlannedUpdate(
        at: at.toLocal(),
        ended: false,
        payload: state.payload,
      ),
    );
    last = state;
  }
  return updates;
}

/// Kurzer Fingerabdruck eines Plans, um unveränderte Pläne nicht erneut zu
/// speichern.
String studyLiveActivityPlanSignature(
  List<StudyLiveActivityPlannedUpdate> updates,
) {
  return updates
      .map(
        (u) =>
            '${u.at.millisecondsSinceEpoch}:${u.ended ? 'end' : 'update'}:'
            '${u.payload['segmentStartMs']}-${u.payload['segmentEndMs']}:'
            '${u.payload['currentTitle']}',
      )
      .join('|');
}
