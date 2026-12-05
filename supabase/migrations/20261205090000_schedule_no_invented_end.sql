-- Ablaufplan ohne Endzeit: keine erfundenen 45 Minuten mehr.
--
-- Ein Punkt ohne eingetragene Endzeit laeuft bis zum naechsten Punkt. Der letzte
-- Punkt eines Tages ohne Endzeit hat kein Ende: die Activity zeigt keinen
-- Countdown und endet erst mit dem Kalendertag. Endzeiten, die nicht nach dem
-- Start liegen (z. B. 12:00 - 12:00), gelten als nicht eingetragen.

CREATE OR REPLACE FUNCTION public._live_activity_plans(p_now timestamptz)
RETURNS TABLE (
  key text,
  day date,
  starts_at timestamptz,
  ends_at timestamptz,
  lessons jsonb,
  info jsonb
)
LANGUAGE sql
STABLE
SET search_path = ''
SET timezone = 'UTC'
AS $$
  WITH today AS (
    SELECT (p_now AT TIME ZONE 'Europe/Berlin')::date AS d
  ),
  cohorts AS (
    SELECT DISTINCT
      p.class_name,
      p.schooltrack::text AS track,
      p.language_subject AS language,
      p.arts_subject AS arts
    FROM public.profiles p
    WHERE p.school_completed_at IS NULL
      AND EXISTS (SELECT 1 FROM public.profile_push_devices d WHERE d.user_id = p.id)
  ),
  timetable AS (
    SELECT
      concat_ws('|',
        coalesce(c.class_name, ''), coalesce(c.track, ''),
        coalesce(c.language, ''), coalesce(c.arts, '')) AS key,
      t.d AS day,
      l.starts_at,
      l.ends_at,
      l.lessons,
      NULL::jsonb AS info
    FROM cohorts c
    CROSS JOIN today t
    CROSS JOIN LATERAL (
      SELECT
        coalesce(jsonb_agg(jsonb_build_object(
          'id', x.id,
          'title', x.title,
          'location', coalesce(x.location, ''),
          'start', x.start_time,
          'end', x.end_time
        ) ORDER BY x.start_time, x.end_time, x.id), '[]'::jsonb) AS lessons,
        min(x.start_time) - interval '15 minutes' AS starts_at,
        max(x.end_time) AS ends_at
      FROM public._live_activity_lessons(t.d, c.class_name, c.track, c.language, c.arts) x
    ) l
  ),
  -- Punkte von gestern und heute, damit ein Ablauf ueber Mitternacht sauber endet.
  points AS (
    SELECT
      s.event_id,
      (s.start_time AT TIME ZONE 'Europe/Berlin')::date AS day,
      s.id,
      s.title,
      coalesce(s.location, '') AS location,
      s.start_time,
      -- Nur echte Endzeiten (nach dem Start) zaehlen als eingetragen.
      CASE WHEN s.end_time > s.start_time THEN s.end_time END AS raw_end,
      -- Laeuft bis: Endzeit, sonst naechster Punkt, sonst Tagesende. Es wird
      -- keine Dauer erfunden; das Tagesende dient nur dem Beenden der Activity.
      coalesce(
        CASE WHEN s.end_time > s.start_time THEN s.end_time END,
        lead(s.start_time) OVER w,
        ((s.start_time AT TIME ZONE 'Europe/Berlin')::date + 1)::timestamp
          AT TIME ZONE 'Europe/Berlin'
      ) AS end_time,
      coalesce(to_jsonb(s.choir), '[]'::jsonb) AS choir,
      coalesce(to_jsonb(s.voices), '[]'::jsonb) AS voices
    FROM public.event_schedules s
    JOIN public.calendar_events e ON e.id = s.event_id AND e.type = 'event'
    CROSS JOIN today t
    WHERE s.start_time >= (t.d - 1)::timestamp AT TIME ZONE 'Europe/Berlin'
      AND s.start_time < (t.d + 1)::timestamp AT TIME ZONE 'Europe/Berlin'
    WINDOW w AS (
      PARTITION BY s.event_id, (s.start_time AT TIME ZONE 'Europe/Berlin')::date
      ORDER BY s.start_time, s.id
    )
  ),
  events AS (
    SELECT
      'event:' || pt.event_id || ':' || pt.day AS key,
      pt.day,
      min(pt.start_time) AS starts_at,
      max(pt.end_time) AS ends_at,
      jsonb_agg(jsonb_build_object(
        'id', pt.id,
        'title', pt.title,
        'location', pt.location,
        'start', pt.start_time,
        'end', pt.end_time,
        'raw_end', pt.raw_end,
        'choir', pt.choir,
        'voices', pt.voices
      ) ORDER BY pt.start_time, pt.id) AS lessons,
      jsonb_build_object(
        'event_id', e.id,
        'title', e.event_name,
        'location', coalesce(e.location, ''),
        'choir', coalesce(to_jsonb(e.choir), '[]'::jsonb),
        'voices', coalesce(to_jsonb(e.voices), '[]'::jsonb),
        'day_end', (pt.day + 1)::timestamp AT TIME ZONE 'Europe/Berlin'
      ) AS info
    FROM points pt
    JOIN public.calendar_events e ON e.id = pt.event_id
    GROUP BY pt.event_id, pt.day, e.id
  )
  SELECT * FROM timetable
  UNION ALL
  SELECT * FROM events;
$$;

REVOKE ALL ON FUNCTION public._live_activity_plans(timestamptz) FROM PUBLIC, anon, authenticated;
