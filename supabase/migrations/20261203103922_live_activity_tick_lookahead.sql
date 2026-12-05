-- Der Takt schaut eine Minute voraus: Um 11:19:00 erkennt er die Grenze 11:20 und
-- uebergibt sie mit dem Zeitpunkt 11:20:00 an die Edge Function. Diese wartet bis
-- kurz vor die Grenze und pusht dann, damit die neue Stunde zur Sekunde erscheint.
SELECT cron.schedule(
  'live-activity-tick',
  '* * * * *',
  $$SELECT public.live_activity_tick(date_trunc('minute', now()) + interval '1 minute')$$
);
