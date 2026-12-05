-- Studienversion "Chrono neu" (R12): Live-Activity-Updates fuer Testgeraete
-- unter einer Studienzeit.
--
-- Unter einer Studienzeit aktualisiert die App ihre Live Activities selbst.
-- Laeuft die App nicht (Handy gesperrt), kaemen Stundenwechsel erst beim
-- naechsten Oeffnen an. Deshalb legt die App ihre geplanten Updates
-- (Zeitpunkt in echter Zeit und fertiger Inhalt) hier ab; die Edge Function
-- study-live-activity sendet sie zur richtigen Zeit an genau diese Activity.
--
-- Getrennt von der Produktion: eigene Tabellen, eigene Edge Function, eigener
-- Cron-Job. Die App schreibt nur Activity-IDs mit dem Prefix "study_", die
-- das Produktions-Backend nicht kennt.
--
-- Rueckbau: supabase/study/rollback_study_live_activity_push.sql

CREATE TABLE public.study_live_activity_tokens (
  user_id uuid NOT NULL DEFAULT auth.uid()
    REFERENCES auth.users (id) ON DELETE CASCADE,
  device_id text NOT NULL,
  activity_id text NOT NULL CHECK (activity_id LIKE 'study\_%'),
  token text NOT NULL CHECK (token ~ '^[0-9a-f]{32,512}$'),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, device_id, activity_id)
);

CREATE TABLE public.study_live_activity_updates (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id uuid NOT NULL DEFAULT auth.uid()
    REFERENCES auth.users (id) ON DELETE CASCADE,
  device_id text NOT NULL,
  activity_id text NOT NULL CHECK (activity_id LIKE 'study\_%'),
  event text NOT NULL CHECK (event IN ('update', 'end')),
  content_state jsonb NOT NULL CHECK (pg_column_size(content_state) < 4000),
  deliver_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX study_live_activity_updates_deliver_at_idx
  ON public.study_live_activity_updates (deliver_at);
CREATE INDEX study_live_activity_updates_owner_idx
  ON public.study_live_activity_updates (user_id, device_id, activity_id);

ALTER TABLE public.study_live_activity_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_live_activity_updates ENABLE ROW LEVEL SECURITY;

-- Jede Nutzer:in sieht und aendert nur die eigenen Zeilen.
CREATE POLICY study_live_activity_tokens_own
  ON public.study_live_activity_tokens
  FOR ALL TO authenticated
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

CREATE POLICY study_live_activity_updates_own
  ON public.study_live_activity_updates
  FOR ALL TO authenticated
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

REVOKE ALL ON TABLE public.study_live_activity_tokens FROM anon;
REVOKE ALL ON TABLE public.study_live_activity_updates FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE
  ON TABLE public.study_live_activity_tokens TO authenticated;
GRANT SELECT, INSERT, DELETE
  ON TABLE public.study_live_activity_updates TO authenticated;

-- Ruft die Edge Function nur, wenn in der naechsten Minute etwas faellig ist.
-- Ohne Studien-Updates kostet der Takt eine leere Index-Abfrage.
CREATE OR REPLACE FUNCTION public.study_live_activity_dispatch()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_secret text;
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM public.study_live_activity_updates
    WHERE deliver_at <= now() + interval '75 seconds'
  ) THEN
    RETURN;
  END IF;

  SELECT decrypted_secret INTO v_secret
  FROM vault.decrypted_secrets
  WHERE name = 'schedule_live_activity_cron_secret'
  LIMIT 1;

  IF coalesce(v_secret, '') = '' THEN
    RAISE EXCEPTION 'study_live_activity_dispatch: Vault-Secret schedule_live_activity_cron_secret fehlt';
  END IF;

  PERFORM net.http_post(
    url := 'https://chrbvfaknykaycwumuba.supabase.co/functions/v1/study-live-activity',
    body := jsonb_build_object('mode', 'dispatch'),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', v_secret
    ),
    timeout_milliseconds := 30000
  );
END;
$$;

REVOKE ALL ON FUNCTION public.study_live_activity_dispatch()
  FROM PUBLIC, anon, authenticated;

SELECT cron.schedule(
  'study-live-activity-dispatch',
  '* * * * *',
  'SELECT public.study_live_activity_dispatch()'
);
