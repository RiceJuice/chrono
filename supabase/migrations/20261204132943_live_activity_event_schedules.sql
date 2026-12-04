-- Ablaufplan-Live-Activities (Konzerte, Reisen) im selben Minuten-Takt wie der
-- Stundenplan.
--
-- Ein Event vom Typ 'event' mit Punkten in event_schedules bekommt pro Tag eine
-- Live Activity: Start am ersten Punkt, Wechsel an jedem Punkt, Ende nach dem
-- letzten. Punkte ohne Endzeit laufen bis zum naechsten Punkt (oder 45 Minuten).
-- Events ohne Ablaufplan (z. B. Proben) bekommen bewusst keine Activity.
--
-- Da an einem Tag Stundenplan und Ablaufplan gleichzeitig laufen koennen,
-- speichert live_activity_tokens den Update-Token pro Activity statt pro Geraet.

CREATE TABLE IF NOT EXISTS public.live_activity_tokens (
  device_id text NOT NULL,
  activity_uuid uuid NOT NULL,
  token text NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (device_id, activity_uuid)
);

ALTER TABLE public.live_activity_tokens ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.live_activity_tokens FROM anon, authenticated;

COMMENT ON TABLE public.live_activity_tokens IS
  'Update-Token je Geraet (Installations-ID) und Live Activity (attributes.id).';

-- Alle Activities, die heute laufen koennen: Stundenplan je Kohorte und
-- Ablaufplaene je Event und Tag. lessons enthaelt die Punkte mit Start und
-- (effektivem) Ende, info die Event-Daten fuer Zielgruppe und Anzeige.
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
      s.end_time AS raw_end,
      coalesce(
        s.end_time,
        lead(s.start_time) OVER w,
        s.start_time + interval '45 minutes'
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
        'voices', coalesce(to_jsonb(e.voices), '[]'::jsonb)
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

CREATE OR REPLACE FUNCTION public.live_activity_tick(p_now timestamptz DEFAULT now())
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
-- Feste Zeitzone, damit plan_hash und die Zeitstempel im Payload stabil bleiben.
SET timezone = 'UTC'
AS $$
DECLARE
  v_today date := (p_now AT TIME ZONE 'Europe/Berlin')::date;
  v_items jsonb := '[]'::jsonb;
  c record;
  s public.live_activity_cohorts%ROWTYPE;
  v_hash text;
  v_boundary timestamptz;
  v_running boolean;
  v_action text;
  v_secret text;
BEGIN
  FOR c IN SELECT * FROM public._live_activity_plans(p_now) LOOP
    v_hash := md5(c.lessons::text || coalesce(c.info::text, ''));
    v_running := coalesce(p_now >= c.starts_at AND p_now < c.ends_at, false);

    -- Letzte erreichte Grenze: Activity-Start, Beginn oder Ende eines Punkts.
    SELECT max(b.t) INTO v_boundary
    FROM (
      SELECT c.starts_at AS t
      UNION ALL SELECT (x ->> 'start')::timestamptz FROM jsonb_array_elements(c.lessons) x
      UNION ALL SELECT (x ->> 'end')::timestamptz FROM jsonb_array_elements(c.lessons) x
    ) b
    WHERE b.t <= p_now;

    SELECT * INTO s FROM public.live_activity_cohorts WHERE cohort = c.key;
    IF NOT FOUND THEN
      -- Neue Activity oder erster Takt nach dem Deploy: Zustand still
      -- uebernehmen, damit neben einer lokal gestarteten keine zweite entsteht.
      INSERT INTO public.live_activity_cohorts (cohort, day, plan_hash, started, last_boundary)
      VALUES (c.key, c.day, v_hash, v_running, v_boundary);
      CONTINUE;
    END IF;

    IF s.day <> c.day THEN
      s.day := c.day;
      s.plan_hash := v_hash;
      s.started := false;
      s.last_boundary := NULL;
    END IF;

    v_action := NULL;
    IF s.started THEN
      IF NOT v_running THEN
        v_action := 'end';
      ELSIF v_boundary > coalesce(s.last_boundary, '-infinity')
         OR v_hash IS DISTINCT FROM s.plan_hash THEN
        v_action := 'update';
      END IF;
    ELSIF v_running AND v_boundary > coalesce(s.last_boundary, '-infinity') THEN
      v_action := 'start';
    END IF;

    IF v_action IS NOT NULL THEN
      v_items := v_items || jsonb_build_object(
        'cohort', c.key,
        'kind', CASE WHEN c.info IS NULL THEN 'timetable' ELSE 'event' END,
        'day', c.day,
        'action', v_action,
        'lessons', c.lessons,
        'info', c.info
      );
      s.started := v_action <> 'end';
      s.last_boundary := greatest(s.last_boundary, v_boundary);
    END IF;
    s.plan_hash := v_hash;

    UPDATE public.live_activity_cohorts
    SET day = s.day,
        plan_hash = s.plan_hash,
        started = s.started,
        last_boundary = s.last_boundary
    WHERE cohort = c.key
      AND (day, plan_hash, started, last_boundary)
        IS DISTINCT FROM (s.day, s.plan_hash, s.started, s.last_boundary);
  END LOOP;

  IF jsonb_array_length(v_items) > 0 THEN
    SELECT decrypted_secret INTO v_secret
    FROM vault.decrypted_secrets
    WHERE name = 'schedule_live_activity_cron_secret'
    LIMIT 1;

    -- Ohne Secret zuruecksetzen statt den Zustand weiterzuschalten.
    IF coalesce(v_secret, '') = '' THEN
      RAISE EXCEPTION 'live_activity_tick: Vault-Secret schedule_live_activity_cron_secret fehlt';
    END IF;

    PERFORM net.http_post(
      url := 'https://chrbvfaknykaycwumuba.supabase.co/functions/v1/live-activity',
      body := jsonb_build_object(
        'mode', 'tick',
        'day', v_today,
        'at', p_now,
        'items', v_items
      ),
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'x-cron-secret', v_secret
      ),
      timeout_milliseconds := 30000
    );
  END IF;

  DELETE FROM public.live_activity_cohorts WHERE day < v_today - 7;
  DELETE FROM public.live_activity_tokens WHERE updated_at < p_now - interval '3 days';
END;
$$;

REVOKE ALL ON FUNCTION public.live_activity_tick(timestamptz) FROM PUBLIC, anon, authenticated;

COMMENT ON TABLE public.live_activity_cohorts IS
  'Was die Geraete einer Activity (Stundenplan: klasse|zweig|sprache|kunst, Ablaufplan: event:<id>:<tag>) zuletzt erhalten haben.';
