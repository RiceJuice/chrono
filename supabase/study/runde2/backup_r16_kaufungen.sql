-- Sicherung R16 (Runde 2): Konzertreise Kaufungen, Stand 08.12.2026 vor der
-- Zusammenfuehrung. Inhalt identisch mit den Sicherungstabellen
--   study_backup.r2_r16_calendar_events  (2 Zeilen)
--   study_backup.r2_r16_event_schedules (10 Zeilen)
-- Zeitstempel in UTC (+00). Berlin = UTC+2 (Sommerzeit), z. B.
-- 2026-07-11 07:15+00 = 11.07.2026 09:15 Berlin.
--
-- Nur Sicherung, nicht ausfuehren. Zum Zuruecksetzen:
-- supabase/study/runde2/undo_r16_kaufungen.sql

-- calendar_events (is_trip existiert seit Migration 20261208104225, Wert vorher false)
INSERT INTO public.calendar_events (id, type, event_name, description, start_time, end_time, location, choir, voices, schooltrack, class, image_paths, series_id, note, diet, recurrence_id, is_trip) VALUES (
  '35d91116-964c-46d2-8efc-ab851c578ce1', 'event', 'Konzert Kaufungen – „DOMSPATZEN, JAZZ & SOUL“',
  'Bach-Woche-Quartett',
  '2026-07-12 14:00:00+00', '2026-07-12 16:00:00+00', 'Stiftskirche Kaufungen, Zur Schönen Aussicht, 34260 Kaufungen', '{Giehl}', '{}', NULL, NULL, '{calendar_images/Kaufungen_1.jpg,calendar_images/Kaufungen_2.jpg,calendar_images/Kaufungen_3.jpg}', NULL, NULL, NULL, NULL, false);
INSERT INTO public.calendar_events (id, type, event_name, description, start_time, end_time, location, choir, voices, schooltrack, class, image_paths, series_id, note, diet, recurrence_id, is_trip) VALUES (
  'be1c19da-6099-4971-ae61-d069ec73f7f9', 'event', 'Konzertreise Kaufungen: Anreise',
  'Busreise nach Kassel mit Halt an der Sommerrodelbahn Wasserkuppe, Übernachtung in der DJH Kassel.',
  '2026-07-11 07:15:00+00', '2026-07-11 17:00:00+00', 'Chorsaal Regensburg', '{Giehl}', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, false);

-- event_schedules (5 Punkte an be1c19da, 5 Punkte an 35d91116)
INSERT INTO public.event_schedules (id, event_id, title, description, start_time, end_time, location, choir, voices, created_at) VALUES ('b6c1e839-b269-4b59-9e59-bef57062afa8', 'be1c19da-6099-4971-ae61-d069ec73f7f9', 'Treffpunkt und Busbereitstellung', NULL, '2026-07-11 07:15:00+00', '2026-07-11 07:30:00+00', 'Chorsaal Regensburg', '{Giehl}', NULL, '2026-11-29 21:29:56.963553+00');
INSERT INTO public.event_schedules (id, event_id, title, description, start_time, end_time, location, choir, voices, created_at) VALUES ('c93705c2-8ce3-4651-8895-18ff2955df4a', 'be1c19da-6099-4971-ae61-d069ec73f7f9', 'Busfahrt zur Sommerrodelbahn Wasserkuppe', NULL, '2026-07-11 07:30:00+00', '2026-07-11 11:30:00+00', 'Wasserkuppe, D-36115 Ehrenberg', '{Giehl}', NULL, '2026-11-29 21:29:56.963553+00');
INSERT INTO public.event_schedules (id, event_id, title, description, start_time, end_time, location, choir, voices, created_at) VALUES ('9e81a522-cc8c-4691-9da7-0dcfd8dd1c26', 'be1c19da-6099-4971-ae61-d069ec73f7f9', 'Mittagessen und Freizeit', NULL, '2026-07-11 11:30:00+00', '2026-07-11 13:30:00+00', 'Sommerrodelbahn Wasserkuppe', '{Giehl}', NULL, '2026-11-29 21:29:56.963553+00');
INSERT INTO public.event_schedules (id, event_id, title, description, start_time, end_time, location, choir, voices, created_at) VALUES ('45becfe5-fa24-4f96-a740-b98e6fda5d49', 'be1c19da-6099-4971-ae61-d069ec73f7f9', 'Weiterfahrt nach Kassel', NULL, '2026-07-11 13:30:00+00', '2026-07-11 15:45:00+00', 'DJH Kassel', '{Giehl}', NULL, '2026-11-29 21:29:56.963553+00');
INSERT INTO public.event_schedules (id, event_id, title, description, start_time, end_time, location, choir, voices, created_at) VALUES ('592aa85b-9391-4359-8e57-dfdf0e6c6c8c', 'be1c19da-6099-4971-ae61-d069ec73f7f9', 'Abendessen und Check-In', NULL, '2026-07-11 16:30:00+00', '2026-07-11 17:00:00+00', 'DJH Kassel', '{Giehl}', NULL, '2026-11-29 21:29:56.963553+00');
INSERT INTO public.event_schedules (id, event_id, title, description, start_time, end_time, location, choir, voices, created_at) VALUES ('bbbf8ef9-6f18-45fc-9d70-5ee9a37632a4', '35d91116-964c-46d2-8efc-ab851c578ce1', 'Stellprobe', NULL, '2026-07-12 11:15:00+00', '2026-07-12 12:15:00+00', 'Stiftskirche Oberkaufungen', '{Giehl}', NULL, '2026-11-29 21:29:56.963553+00');
INSERT INTO public.event_schedules (id, event_id, title, description, start_time, end_time, location, choir, voices, created_at) VALUES ('d727caeb-e985-4a3b-8f11-66e9572d8512', '35d91116-964c-46d2-8efc-ab851c578ce1', 'Imbiss', NULL, '2026-07-12 12:15:00+00', '2026-07-12 13:15:00+00', 'Stiftskirche Oberkaufungen', '{Giehl}', NULL, '2026-11-29 21:29:56.963553+00');
INSERT INTO public.event_schedules (id, event_id, title, description, start_time, end_time, location, choir, voices, created_at) VALUES ('9c152bf3-ff47-47ea-88d4-aebc7afebb21', '35d91116-964c-46d2-8efc-ab851c578ce1', 'Einsingen', NULL, '2026-07-12 13:15:00+00', '2026-07-12 14:00:00+00', 'Pfarrsaal Oberkaufungen', '{Giehl}', NULL, '2026-11-29 21:29:56.963553+00');
INSERT INTO public.event_schedules (id, event_id, title, description, start_time, end_time, location, choir, voices, created_at) VALUES ('d4ec291e-f0c7-4cec-8372-f50292227a7b', '35d91116-964c-46d2-8efc-ab851c578ce1', 'Konzert „DOMSPATZEN, JAZZ & SOUL“', NULL, '2026-07-12 14:00:00+00', '2026-07-12 16:00:00+00', 'Stiftskirche Kaufungen, Zur Schönen Aussicht, 34260 Kaufungen', '{Giehl}', NULL, '2026-11-29 21:29:56.963553+00');
INSERT INTO public.event_schedules (id, event_id, title, description, start_time, end_time, location, choir, voices, created_at) VALUES ('4da71f07-99be-4221-adec-3d4b258e5792', '35d91116-964c-46d2-8efc-ab851c578ce1', 'Busrückfahrt nach Regensburg', NULL, '2026-07-12 16:00:00+00', '2026-07-12 22:00:00+00', NULL, '{Giehl}', NULL, '2026-11-29 21:29:56.963553+00');
