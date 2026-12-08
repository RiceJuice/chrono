-- Rueckgaengig R16 (Runde 2): Zusammenfuehrung Konzertreise Kaufungen.
--
-- Stellt den Stand vom 08.12.2026 vor der Aenderung wieder her:
--   1. Zeile be1c19da ("Konzertreise Kaufungen: Anreise") neu anlegen,
--   2. ihre 5 Ablaufplan-Punkte von 35d91116 zurueckhaengen,
--   3. Name, Beschreibung und is_trip von 35d91116 zuruecksetzen.
-- Werte aus supabase/study/runde2/backup_r16_kaufungen.sql
-- (= study_backup.r2_r16_calendar_events / r2_r16_event_schedules).
-- Die Spalte is_trip (Migration 20261208104225) bleibt bestehen.
--
-- Auf den Tabellen gibt es keine Nutzertrigger (Stand 08.12.2026), es werden
-- also keine Benachrichtigungen ausgeloest. Vor dem Ausfuehren pruefen:
--   SELECT tgname FROM pg_trigger
--   WHERE tgrelid IN ('public.calendar_events'::regclass,
--                     'public.event_schedules'::regclass)
--     AND NOT tgisinternal;   -- muss leer sein

BEGIN;

-- 1. Anreise-Termin wieder anlegen (Zeiten UTC: 11.07.2026 09:15-19:00 Berlin)
INSERT INTO public.calendar_events (
  id, type, event_name, description, start_time, end_time, location,
  choir, voices, schooltrack, class, image_paths, series_id, note, diet,
  recurrence_id, is_trip
) VALUES (
  'be1c19da-6099-4971-ae61-d069ec73f7f9', 'event',
  'Konzertreise Kaufungen: Anreise',
  'Busreise nach Kassel mit Halt an der Sommerrodelbahn Wasserkuppe, Übernachtung in der DJH Kassel.',
  '2026-07-11 07:15:00+00', '2026-07-11 17:00:00+00', 'Chorsaal Regensburg',
  '{Giehl}', NULL, NULL, NULL, NULL, NULL, NULL, NULL,
  NULL, false
);

-- 2. Die 5 Punkte des Anreisetags zurueckhaengen
UPDATE public.event_schedules
SET event_id = 'be1c19da-6099-4971-ae61-d069ec73f7f9'
WHERE event_id = '35d91116-964c-46d2-8efc-ab851c578ce1'
  AND id IN (
    'b6c1e839-b269-4b59-9e59-bef57062afa8',  -- Treffpunkt und Busbereitstellung
    'c93705c2-8ce3-4651-8895-18ff2955df4a',  -- Busfahrt zur Sommerrodelbahn Wasserkuppe
    '9e81a522-cc8c-4691-9da7-0dcfd8dd1c26',  -- Mittagessen und Freizeit
    '45becfe5-fa24-4f96-a740-b98e6fda5d49',  -- Weiterfahrt nach Kassel
    '592aa85b-9391-4359-8e57-dfdf0e6c6c8c'   -- Abendessen und Check-In
  );

-- 3. Konzerttermin zuruecksetzen
UPDATE public.calendar_events
SET event_name  = 'Konzert Kaufungen – „DOMSPATZEN, JAZZ & SOUL“',
    description = 'Bach-Woche-Quartett',
    is_trip     = false
WHERE id = '35d91116-964c-46d2-8efc-ab851c578ce1';

-- Kontrolle: erwartet je 5 Punkte
SELECT event_id, count(*) AS punkte
FROM public.event_schedules
WHERE event_id IN ('be1c19da-6099-4971-ae61-d069ec73f7f9',
                   '35d91116-964c-46d2-8efc-ab851c578ce1')
GROUP BY event_id;

COMMIT;
