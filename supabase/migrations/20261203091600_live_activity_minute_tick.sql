-- Stundenplan-Live-Activities: ein Minuten-Takt statt tausender Einmal-cron-Jobs.
--
-- Vorher wurde jede Stundengrenze als eigener pg_cron-Job angelegt und bei jeder
-- Kalender- oder Profilaenderung (FOR EACH ROW) fuer 15 Tage neu geplant. Das hat
-- ueber 100.000 Inserts/Deletes in cron.job und live_activity_jobs erzeugt.
--
-- Jetzt ruft ein einziger Job jede Minute live_activity_tick() auf. Die Funktion
-- berechnet den heutigen Stundenplan je Kohorte (Klasse, Zweig, Sprache,
-- Kunst/Musik), vergleicht ihn mit live_activity_cohorts und ruft die Edge
-- Function nur auf, wenn eine Stundengrenze erreicht ist oder sich der laufende
-- Tagesplan geaendert hat. Im Normalfall schreibt der Takt nichts.

-- 1. Alte Planung entfernen -------------------------------------------------

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT jobid
    FROM cron.job
    WHERE jobname LIKE 'la-%'
       OR jobname LIKE 'sla-%'
       OR jobname IN (
         'schedule-live-activity',
         'timetable-live-activity',
         'purge-live-activity-dispatches',
         'live-activity-tick',
         'purge-cron-run-details'
       )
  LOOP
    PERFORM cron.unschedule(r.jobid);
  END LOOP;
END $$;

-- Die Einmal-Jobs enthielten das Cron-Secret im Klartext.
DELETE FROM cron.job_run_details WHERE command LIKE '%x-cron-secret%';

DROP TRIGGER IF EXISTS schedule_live_activity_calendar_events_change ON public.calendar_events;
DROP TRIGGER IF EXISTS schedule_live_activity_event_schedules_change ON public.event_schedules;
DROP TRIGGER IF EXISTS timetable_live_activity_calendar_events_change ON public.calendar_events;
DROP TRIGGER IF EXISTS timetable_live_activity_calendar_series_change ON public.calendar_series;
DROP TRIGGER IF EXISTS profile_timetable_live_activity_sync ON public.profiles;

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT p.proname, pg_get_function_identity_arguments(p.oid) AS args
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = ANY (ARRAY[
        'trigger_schedule_live_activity_change',
        'trigger_timetable_live_activity_change',
        'trigger_profile_timetable_live_activity_sync',
        'sync_event_live_activity_jobs',
        'sync_timetable_live_activity_jobs',
        'sync_timetable_cohort_live_activity_jobs',
        'sync_all_timetable_jobs_for_day',
        'sync_timetable_jobs_horizon',
        '_schedule_live_activity_job',
        '_schedule_event_live_activity_job',
        '_clear_live_activity_jobs',
        '_clear_event_live_activity_jobs',
        '_invoke_live_activity_change',
        '_invoke_schedule_live_activity_change',
        '_log_live_activity_job_error',
        '_live_activity_vault_secret',
        '_timestamptz_to_cron_expr',
        '_timetable_cohort_reference_id',
        '_fill_la_timetable_segments',
        '_event_is_type_event',
        '_is_lunch_meal'
      ])
  LOOP
    EXECUTE format('DROP FUNCTION public.%I(%s)', r.proname, r.args);
  END LOOP;
END $$;

DROP TABLE IF EXISTS
  public.live_activity_jobs,
  public.live_activity_job_errors,
  public.schedule_live_activity_dispatches,
  public.timetable_live_activity_dispatches;

-- apply_school_year_promotions() ruft diese Funktion noch auf. Der Takt rechnet
-- ohnehin jede Minute neu, daher genuegt ein No-op.
CREATE FUNCTION public.sync_timetable_cohort_live_activity_jobs(
  p_class_name text,
  p_schooltrack text,
  p_day_date date
)
RETURNS void
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  RETURN;
END;
$$;

-- 2. Stundenplan einer Kohorte an einem Tag ------------------------------------

-- Nur Unterrichtsstunden, wie im Stundenplan der App: woechentliche Serien
-- (ohne Ferien- und Feiertage) plus einzelne Stunden und Ueberschreibungen.
CREATE OR REPLACE FUNCTION public._live_activity_lessons(
  p_day date,
  p_class text,
  p_track text,
  p_language text,
  p_arts text
)
RETURNS TABLE (
  id uuid,
  title text,
  location text,
  start_time timestamptz,
  end_time timestamptz
)
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  WITH free_day AS (
    SELECT EXISTS (
      SELECT 1
      FROM public.calendar_series b
      WHERE b.type = 'break'
        AND CASE
          WHEN b.rrule ~* 'FREQ=WEEKLY'
            THEN public._series_occurs_on_local_day(b.rrule, b.series_start, b.series_end, p_day)
          ELSE p_day BETWEEN b.series_start AND coalesce(b.series_end, b.series_start)
        END
    ) OR EXISTS (
      SELECT 1
      FROM public.calendar_events b
      CROSS JOIN LATERAL (
        SELECT
          b.start_time AT TIME ZONE 'Europe/Berlin' AS s,
          coalesce(b.end_time, b.start_time) AT TIME ZONE 'Europe/Berlin' AS e
      ) t
      WHERE b.type = 'break'
        AND t.s::date <= p_day
        -- Ein Eintrag bis 00:00 des Folgetags gilt nur fuer den Starttag.
        AND CASE
          WHEN t.e > t.s AND t.e::date = t.s::date + 1 AND t.e::time = time '00:00'
            THEN t.s::date
          ELSE t.e::date
        END >= p_day
    ) AS is_free
  ),
  -- Erst die wenigen Serien des Tages bestimmen (billiger Wochentag-Vorfilter,
  -- dann die exakte Regel), danach die teurere Faecherwahl pruefen. Das spart
  -- den Grossteil der Rechenzeit im Minuten-Takt.
  occurring AS MATERIALIZED (
    SELECT cs.id, cs.event_name, cs.location, cs.class, cs.schooltrack, cs.start_time, cs.end_time
    FROM public.calendar_series cs
    WHERE cs.type = 'lesson'
      AND cs.series_start <= p_day
      AND (cs.series_end IS NULL OR cs.series_end >= p_day)
      AND (
        cs.rrule !~* 'BYDAY='
        OR cs.rrule ~* ('BYDAY=[^;]*'
          || (ARRAY['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'])[extract(isodow FROM p_day)::int])
      )
      AND NOT (SELECT is_free FROM free_day)
      AND public._series_occurs_on_local_day(cs.rrule, cs.series_start, cs.series_end, p_day)
  ),
  series AS (
    SELECT
      o.id,
      o.event_name,
      o.location,
      public._series_instant_on_day(p_day, o.start_time) AS start_time,
      coalesce(
        public._series_instant_on_day(p_day, o.end_time),
        public._series_instant_on_day(p_day, o.start_time) + interval '45 minutes'
      ) AS end_time
    FROM occurring o
    WHERE public.resolve_school_lesson_subject(
      o.class, o.schooltrack::text, o.event_name, p_class, p_track, p_arts, p_language
    ) IS NOT NULL
  )
  SELECT s.id, s.event_name, s.location, s.start_time, s.end_time
  FROM series s
  WHERE s.end_time > s.start_time
    AND NOT EXISTS (
      SELECT 1
      FROM public.calendar_events o
      WHERE o.type = 'lesson'
        AND o.series_id = s.id
        AND CASE
          WHEN o.recurrence_id ~ '^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}'
            THEN o.recurrence_id::timestamptz
        END = s.start_time
    )
  UNION ALL
  SELECT ce.id, ce.event_name, ce.location, ce.start_time, ce.end_time
  FROM public.calendar_events ce
  WHERE ce.type = 'lesson'
    AND ce.start_time >= p_day::timestamp AT TIME ZONE 'Europe/Berlin'
    AND ce.start_time < (p_day + 1)::timestamp AT TIME ZONE 'Europe/Berlin'
    AND ce.end_time > ce.start_time
    AND (ce.series_id IS NULL OR coalesce(trim(ce.recurrence_id), '') <> '')
    AND public.resolve_school_lesson_subject(
      ce.class, ce.schooltrack::text, ce.event_name, p_class, p_track, p_arts, p_language
    ) IS NOT NULL
  ORDER BY 4, 5, 1;
$$;

-- 3. Zustand je Kohorte -------------------------------------------------------

-- Nur Apps, die den Update-Token einer per Push gestarteten Activity selbst
-- zurueckmelden, bekommen Push-to-Start. Aeltere Versionen wuerden sonst eine
-- Activity zeigen, die bis zum Oeffnen der App nicht mehr aktualisiert wird.
ALTER TABLE public.profile_push_devices
  ADD COLUMN IF NOT EXISTS live_activity_push_start boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.profile_push_devices.live_activity_push_start IS
  'iOS-App meldet Tokens per Push gestarteter Live Activities (setzt die App selbst).';

CREATE TABLE IF NOT EXISTS public.live_activity_cohorts (
  cohort text PRIMARY KEY,
  day date NOT NULL,
  plan_hash text NOT NULL,
  started boolean NOT NULL DEFAULT false,
  last_boundary timestamptz
);

ALTER TABLE public.live_activity_cohorts ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.live_activity_cohorts IS
  'Was die Geraete einer Kohorte (klasse|zweig|sprache|kunst) heute zuletzt per Live Activity erhalten haben.';

-- 4. Minuten-Takt -------------------------------------------------------------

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
  v_key text;
  v_lessons jsonb;
  v_hash text;
  v_start timestamptz;
  v_end timestamptz;
  v_boundary timestamptz;
  v_running boolean;
  v_action text;
  v_secret text;
BEGIN
  FOR c IN
    SELECT DISTINCT
      p.class_name,
      p.schooltrack::text AS track,
      p.language_subject AS language,
      p.arts_subject AS arts
    FROM public.profiles p
    WHERE p.school_completed_at IS NULL
      AND EXISTS (SELECT 1 FROM public.profile_push_devices d WHERE d.user_id = p.id)
  LOOP
    v_key := concat_ws('|',
      coalesce(c.class_name, ''), coalesce(c.track, ''),
      coalesce(c.language, ''), coalesce(c.arts, ''));

    SELECT
      coalesce(jsonb_agg(jsonb_build_object(
        'id', l.id,
        'title', l.title,
        'location', coalesce(l.location, ''),
        'start', l.start_time,
        'end', l.end_time
      ) ORDER BY l.start_time, l.end_time, l.id), '[]'::jsonb),
      min(l.start_time) - interval '15 minutes',
      max(l.end_time)
    INTO v_lessons, v_start, v_end
    FROM public._live_activity_lessons(v_today, c.class_name, c.track, c.language, c.arts) l;

    v_hash := md5(v_lessons::text);
    v_running := coalesce(p_now >= v_start AND p_now < v_end, false);

    -- Letzte erreichte Grenze: Activity-Start, Stundenbeginn oder Stundenende.
    SELECT max(b.t) INTO v_boundary
    FROM (
      SELECT v_start AS t
      UNION ALL SELECT (x ->> 'start')::timestamptz FROM jsonb_array_elements(v_lessons) x
      UNION ALL SELECT (x ->> 'end')::timestamptz FROM jsonb_array_elements(v_lessons) x
    ) b
    WHERE b.t <= p_now;

    SELECT * INTO s FROM public.live_activity_cohorts WHERE cohort = v_key;
    IF NOT FOUND THEN
      -- Neue Kohorte oder erster Takt nach dem Deploy: Zustand still uebernehmen,
      -- damit neben einer lokal gestarteten Activity keine zweite entsteht.
      INSERT INTO public.live_activity_cohorts (cohort, day, plan_hash, started, last_boundary)
      VALUES (v_key, v_today, v_hash, v_running, v_boundary);
      CONTINUE;
    END IF;

    IF s.day <> v_today THEN
      s.day := v_today;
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
        'cohort', v_key,
        'action', v_action,
        'lessons', v_lessons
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
    WHERE cohort = v_key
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
END;
$$;

REVOKE ALL ON TABLE public.live_activity_cohorts FROM anon, authenticated;
REVOKE ALL ON FUNCTION public.live_activity_tick(timestamptz) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public._live_activity_lessons(date, text, text, text, text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.sync_timetable_cohort_live_activity_jobs(text, text, date)
  FROM PUBLIC, anon, authenticated;

SELECT cron.schedule('live-activity-tick', '* * * * *', 'SELECT public.live_activity_tick()');

-- Der Minuten-Takt schreibt pro Lauf eine Zeile in cron.job_run_details.
SELECT cron.schedule(
  'purge-cron-run-details',
  '23 3 * * *',
  $$DELETE FROM cron.job_run_details WHERE start_time < now() - interval '2 days'$$
);
