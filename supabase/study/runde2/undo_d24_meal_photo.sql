-- Rueckgaengig D24 (Runde 2): Essensbild fuer "Hähnchen-Döner mit Tsatziki
-- und griechischem Salat" (18.05.2026 12:50).
--
-- Stellt den Stand vor dem 08.12.2026 wieder her:
--   1. image_paths der Zeile 4e716d6f zurueck auf NULL,
--   2. automatisch angelegten image_index-Eintrag loeschen,
--   3. Datei im Storage loeschen (nicht per SQL, siehe unten).
-- Werte aus supabase/study/runde2/backup_d24_meal_photo.sql.
--
-- calendar_events und image_index haben keine Nutzertrigger (Stand
-- 08.12.2026); es werden keine Benachrichtigungen ausgeloest.

BEGIN;

-- 1. Verknuepfung entfernen (nur wenn noch genau unser Bild eingetragen ist)
UPDATE public.calendar_events
SET image_paths = NULL
WHERE id = '4e716d6f-fb77-4c43-9ffe-70fe72861c3c'
  AND image_paths = ARRAY['calendar_images/haehnchendoener_mit_tsatziki_und_griechischem_salat.jpg'];

-- 2. Index-Eintrag entfernen (vom Upload-Trigger angelegt)
DELETE FROM public.image_index
WHERE id = '9035f36e-b1e3-4841-b085-a06a4f30c5c1'
  AND file_path = 'calendar_images/haehnchendoener_mit_tsatziki_und_griechischem_salat.jpg';

-- Kontrolle: erwartet image_paths NULL und 0 Index-Eintraege
SELECT image_paths,
       (SELECT count(*) FROM public.image_index
        WHERE file_path = 'calendar_images/haehnchendoener_mit_tsatziki_und_griechischem_salat.jpg') AS index_eintraege
FROM public.calendar_events
WHERE id = '4e716d6f-fb77-4c43-9ffe-70fe72861c3c';

COMMIT;

-- 3. Datei loeschen: Direktes DELETE auf storage.objects verhindert der
-- Trigger storage.protect_delete. Stattdessen im Dashboard
-- (Storage > calendar_images > haehnchendoener_mit_tsatziki_und_griechischem_salat.jpg > Delete)
-- oder mit der Supabase-CLI:
--   supabase storage rm --experimental \
--     ss:///calendar_images/haehnchendoener_mit_tsatziki_und_griechischem_salat.jpg
