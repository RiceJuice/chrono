import '../../../core/database/powersync_schema.dart';

/// Parameter für [calendarEventsWindowSql]: `?1` = Fensterbeginn,
/// `?2` = Fensterende (exklusiv), `?3` = Datum des Fensterendes, `?4` = Datum
/// des Fensterbeginns (für Serien).
List<Object?> calendarEventsWindowParameters({
  required DateTime startUtc,
  required DateTime endExclusiveUtc,
}) {
  return [
    startUtc.toUtc().toIso8601String(),
    endExclusiveUtc.toUtc().toIso8601String(),
    endExclusiveUtc.toUtc().toIso8601String().split('T').first,
    startUtc.toUtc().toIso8601String().split('T').first,
  ];
}

/// Ablaufplan-Punkt ohne Chor- und Stimmenangabe (gilt für alle).
const String _kScheduleForAll = """
(voices IS NULL OR trim(voices) IN ('', '[]', '{}', 'null'))
AND (choir IS NULL OR trim(choir) IN ('', '[]', '{}', 'null'))""";

/// Aggregierte Ablaufplan-Grenzen je Termin (Beginn des ersten, Ende des
/// letzten Punkts; ohne Ende zählt der Beginn). Verglichen wird über
/// `julianday`, nicht als Text.
///
/// Maßgeblich sind die Punkte für alle (ohne Chor- und Stimmenangabe). Punkte
/// nur für einzelne Stimmen (zum Beispiel „Probe Sopran/Alt“ vor einem
/// Auftritt) verschieben Abfahrt und Ankunft in der Zeitspalte sonst für alle
/// anderen. Hat ein Termin nur solche Punkte, zählen alle.
///
/// Größenordnung: `event_schedules` hat rund 800 Zeilen; die Gruppierung läuft
/// über den Index auf `event_id` und ist damit unkritisch.
const String kCalendarEventScheduleBoundsJoin =
    '''
LEFT JOIN (
  SELECT event_id,
         COALESCE(
           MIN(CASE WHEN $_kScheduleForAll THEN julianday(start_time) END),
           MIN(julianday(start_time))
         ) AS first_j,
         COALESCE(
           MAX(CASE WHEN $_kScheduleForAll
                    THEN julianday(COALESCE(end_time, start_time)) END),
           MAX(julianday(COALESCE(end_time, start_time)))
         ) AS last_j
  FROM $kEventSchedulesTable
  GROUP BY event_id
) sch ON sch.event_id = e.id
''';

/// Spalten eines Termins aus `calendar_events` inklusive Ablaufplan-Grenzen
/// (als ISO-Text in UTC) und `is_trip`.
const String kCalendarEventSelectColumns = '''
'event' AS source,
e.id, e.event_name, e.description, e.location, e.note, e.start_time,
e.end_time, e.type, e.choir, e.voices, e.schooltrack, e.class, e.diet,
e.image_paths, e.series_id, e.recurrence_id, e.is_trip, e.is_cancelled,
CASE WHEN sch.first_j IS NULL THEN NULL
     ELSE strftime('%Y-%m-%dT%H:%M:%fZ', sch.first_j) END AS first_schedule_start,
CASE WHEN sch.last_j IS NULL THEN NULL
     ELSE strftime('%Y-%m-%dT%H:%M:%fZ', sch.last_j) END AS last_schedule_end,
NULL AS rrule, NULL AS series_start, NULL AS series_end,
NULL AS subject_id, NULL AS subject_name, NULL AS subject_default_color
''';

/// SQL für Termine und Serien im Fenster.
///
/// Termine aller Typen werden über die Überlappung ihres Zeitraums (Start/Ende
/// und Ablaufplan) mit dem Fenster gewählt. Ein Eintrag ohne Ende zählt zum
/// Fenster, wenn er darin beginnt; ein Eintrag, der genau am Fensterbeginn
/// endet, nicht. Ferien (`break`) behalten ihre bisherige Auswahl.
String calendarEventsWindowSql() =>
    '''
SELECT
    source,
    id, event_name, description, location, note, start_time, end_time, type,
    choir, voices, schooltrack, class, diet, image_paths, series_id, recurrence_id,
    is_trip, is_cancelled, first_schedule_start, last_schedule_end,
    rrule, series_start, series_end,
    subject_id, subject_name, subject_default_color
FROM (
  SELECT
      $kCalendarEventSelectColumns,
      MIN(julianday(e.start_time), COALESCE(sch.first_j, julianday(e.start_time))) AS eff_start_j,
      MAX(julianday(COALESCE(e.end_time, e.start_time)),
          COALESCE(sch.last_j, julianday(COALESCE(e.end_time, e.start_time)))) AS eff_end_j,
      julianday(e.start_time) AS start_j,
      julianday(COALESCE(e.end_time, e.start_time)) AS end_j
  FROM $kCalendarEventsTable e
  $kCalendarEventScheduleBoundsJoin
)
WHERE (
    type = 'break'
    AND start_j < julianday(?2)
    AND end_j >= julianday(?1)
  )
   OR (
    type != 'break'
    AND (
      (
        eff_start_j < julianday(?2)
        AND (
          eff_end_j > julianday(?1)
          OR (eff_end_j <= eff_start_j AND eff_start_j >= julianday(?1))
        )
      )
      OR (
        series_id IS NOT NULL
        AND recurrence_id IS NOT NULL
        AND trim(recurrence_id) != ''
        AND julianday(recurrence_id) >= julianday(?1)
        AND julianday(recurrence_id) < julianday(?2)
      )
    )
  )

UNION ALL

SELECT
    'series' AS source,
    cs.id,
    cs.event_name,
    NULL AS description,
    cs.location,
    NULL AS note,
    cs.start_time,
    cs.end_time,
    cs.type,
    cs.choir,
    cs.voices,
    cs.schooltrack,
    cs.class,
    NULL AS diet,
    NULL AS image_paths,
    cs.id AS series_id,
    NULL AS recurrence_id,
    NULL AS is_trip,
    NULL AS is_cancelled,
    NULL AS first_schedule_start,
    NULL AS last_schedule_end,
    cs.rrule,
    cs.series_start,
    cs.series_end,
    cs.subject_id,
    s.name AS subject_name,
    s.default_color AS subject_default_color
FROM $kCalendarSeriesTable cs
LEFT JOIN $kSubjectsTable s ON s.id = cs.subject_id
WHERE date(cs.series_start) <= date(?3)
  AND (cs.series_end IS NULL OR date(cs.series_end) >= date(?4))
''';
