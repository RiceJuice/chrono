-- Rueckgaengig R18 (Runde 2): Diät-Feld der Studien-Mahlzeiten zurueck auf
-- den Stand vor dem 09.12.2026 ("Keine Einschränkung").
-- Werte aus study_backup.r2_r18_meal_diet (siehe backup_r18_meal_diet.sql).
--
-- Die Enum-Werte 'Vegan', 'Mit Fleisch', 'Mit Fisch' (Migration
-- 20261209142225) lassen sich in Postgres nicht entfernen; sie bleiben
-- ungenutzt bestehen.

BEGIN;

UPDATE public.calendar_events e
SET diet = b.diet
FROM study_backup.r2_r18_meal_diet b
WHERE e.id = b.id;

-- Kontrolle: erwartet 0
SELECT count(*) AS noch_gekennzeichnet
FROM public.calendar_events
WHERE diet::text IN ('Mit Fleisch', 'Mit Fisch', 'Vegan');

COMMIT;
