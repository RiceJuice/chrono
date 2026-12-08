-- Sicherung D24 (Runde 2): Essensbild 18.05.2026, Stand 08.12.2026 vor der
-- Verknuepfung. Inhalt identisch mit
--   study_backup.r2_d24_calendar_events (1 Zeile)
--   study_backup.r2_d24_image_index     (1 Zeile, siehe unten)
-- Zeitstempel in UTC (+00): 2026-05-18 10:50+00 = 18.05.2026 12:50 Berlin.
--
-- Nur Sicherung, nicht ausfuehren. Zum Zuruecksetzen:
-- supabase/study/runde2/undo_d24_meal_photo.sql

-- calendar_events: image_paths war NULL
INSERT INTO public.calendar_events (id, type, event_name, description, start_time, end_time, location, choir, voices, schooltrack, class, image_paths, series_id, note, diet, recurrence_id, is_trip) VALUES (
  '4e716d6f-fb77-4c43-9ffe-70fe72861c3c', 'meal', 'Hähnchen-Döner mit Tsatziki und griechischem Salat',
  'Tagessuppe; Döner mit Hähnchen Kebab, Eisbergsalat, Weichkäse und Tsatziki, dazu eine griechische Salatbar; Dessert: Naturjoghurt mit Honigsahne',
  '2026-05-18 10:50:00+00', '2026-05-18 11:15:00+00', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'Keine Einschränkung', NULL, false);

-- image_index: Vor dem Upload gab es fuer diesen Pfad KEINEN Eintrag (Suche
-- um 10:52 UTC). Der folgende Eintrag entstand automatisch beim Upload
-- (Trigger on_image_upload -> public.sync_image_index) und ist hier nur zur
-- Dokumentation festgehalten.
-- INSERT INTO public.image_index (id, file_path, name, created_at) VALUES ('9035f36e-b1e3-4841-b085-a06a4f30c5c1', 'calendar_images/haehnchendoener_mit_tsatziki_und_griechischem_salat.jpg', 'haehnchendoener_mit_tsatziki_und_griechischem_salat.jpg', '2026-12-08 11:42:39.913723+00');

-- storage.objects: Vor dem Upload gab es die Datei nicht. Neu:
--   Bucket calendar_images, Name haehnchendoener_mit_tsatziki_und_griechischem_salat.jpg,
--   id 3a7b5519-9026-461d-aee9-5175312ec3f6, 414940 Bytes, image/jpeg.
