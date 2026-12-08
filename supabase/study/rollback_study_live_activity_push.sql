-- Rueckbau der Studienversion R12 (Migration
-- 20261205124742_study_live_activity_push.sql). Nach der Hauptstudie einmal
-- ausfuehren und danach die Edge Function study-live-activity loeschen:
--
--   supabase functions delete study-live-activity
--
-- Beruehrt keine Produktionstabellen.

SELECT cron.unschedule('study-live-activity-dispatch')
WHERE EXISTS (
  SELECT 1 FROM cron.job WHERE jobname = 'study-live-activity-dispatch'
);

DROP FUNCTION IF EXISTS public.study_live_activity_dispatch();
DROP TABLE IF EXISTS public.study_live_activity_updates;
DROP TABLE IF EXISTS public.study_live_activity_tokens;
