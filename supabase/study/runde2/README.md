# Studienversion Runde 2: Datenbank-Protokoll

Projekt `chrbvfaknykaycwumuba` (Produktion). Zeiten in Europe/Berlin.

## Trigger-Befund (08.12.2026)

- `calendar_events` und `event_schedules` haben **keine Nutzertrigger**, nur
  die internen FK-Trigger (u. a. `event_schedules.event_id → calendar_events`,
  `ON DELETE CASCADE`). Keine Regeln, keine Database-Webhooks auf diesen
  Tabellen.
- Beide Tabellen hängen an der Publikation `powersync`: Änderungen erreichen
  die App-Geräte über PowerSync. Das ist gewollt (Testdaten sollen in der App
  erscheinen) und löst keine Benachrichtigung aus.
- Cron `live-activity-tick` (jede Minute) liest über `_live_activity_plans`
  nur Ablaufplan-Punkte (Typ `event`) von **gestern und heute**; ein Push
  entsteht nur bei Änderungen in diesem Fenster. Alle Datenänderungen dieser
  Runde liegen im Mai/Juli 2026, also außerhalb. Jede Änderung prüft das im
  selben Block (Abbruch bei Treffern im Fenster ±2 Tage) und bricht ab, falls
  doch ein Nutzertrigger auf den Tabellen existiert.
- `notify_event_change_targets` ist eine RPC, die nur die App beim Bearbeiten
  aufruft; direkte SQL-Änderungen lösen sie nicht aus.
- `SET LOCAL session_replication_role = replica` wurde bewusst **nicht**
  verwendet: Ohne Nutzertrigger hätte es nur die FK-Prüfungen abgeschaltet.

## Sicherungen

Schema `study_backup` (nur `postgres`, keine Rechte für `anon`/
`authenticated`, von PostgREST nicht ausgeliefert). Nach der Studie löschen:
`DROP SCHEMA study_backup CASCADE;`

## R16: mehrtägige Termine

- Migration `supabase/migrations/20261208104225_calendar_events_is_trip.sql`
  (Spalte `is_trip boolean not null default false`). Der Index
  `event_schedules(event_id, start_time)` bestand schon.
- Keine Constraints oder Trigger verhindern mehrtägige Termine (nur PK, FKs
  und `unique_event_detailed_constraint`).
- PowerSync: `is_trip` im Stream `appointments_calendar`
  (`powersync/sync-config.yaml`, `backend/powersync-sync-streams.yaml`),
  Client-Spalte `Column.integer('is_trip')`. `calendar_series` ist eine
  eigene Client-Tabelle und bekommt die Spalte nicht.
  **Offen:** Die Sync-Config muss im PowerSync-Dashboard ausgerollt werden.
  Bis dahin liefert PowerSync `is_trip` nicht, die Client-Spalte bleibt NULL.
- Testdaten Konzertreise Kaufungen: `be1c19da…` (Anreise 11.07.) in
  `35d91116…` (Konzert 12.07.) zusammengeführt; 10 Ablaufplan-Punkte,
  Spanne 11.07. 09:15 bis 13.07. 00:00 (= 11. und 12.07.).
  - Sicherung: `study_backup.r2_r16_calendar_events`,
    `study_backup.r2_r16_event_schedules`, `backup_r16_kaufungen.sql`
  - Rückgängig: `undo_r16_kaufungen.sql` (in einem zurückgerollten Testlauf
    geprüft: stellt die Sicherung exakt wieder her)

## B05: Termine immer mit Uhrzeit

- Migration `supabase/migrations/20261208104743_calendar_events_require_times.sql`:
  drei CHECK-Constraints `NOT VALID` für `event`/`choir`
  (`calendar_events_timed_end_required`, `calendar_events_timed_min_duration`,
  `calendar_events_timed_not_midnight`).
- Abweichung von der Vorgabe: Regel 2 nimmt die Absage-Zeile eines
  Serientermins aus (`series_id` und `recurrence_id` gesetzt, Name leer,
  `end_time = start_time`). Ohne diese Ausnahme würde das Absagen einer
  einzelnen Chorprobe (80 Chorserien) in der Produktions-App abgelehnt.
- `VALIDATE CONSTRAINT` für alle drei versucht: scheitert (echte Altdaten).
  Keine Datenänderung. Liste: `docs/study/runde2/b05_verstoesse.md`.
- In einem zurückgerollten Testlauf geprüft: Absage-Zeile und normaler Termin
  gehen durch, `break` ohne Ende geht durch; ohne Ende, 20 Minuten und Start
  00:00 werden abgelehnt.
- Rückbau (nur Schema, keine Daten betroffen):

  ```sql
  ALTER TABLE public.calendar_events
    DROP CONSTRAINT calendar_events_timed_end_required,
    DROP CONSTRAINT calendar_events_timed_min_duration,
    DROP CONSTRAINT calendar_events_timed_not_midnight;
  ```

## D24: Essensbild 18.05.2026

- Gericht `4e716d6f-fb77-4c43-9ffe-70fe72861c3c` („Hähnchen-Döner mit
  Tsatziki und griechischem Salat“, 18.05.2026 12:50).
- Konvention der Essensbilder: privater Bucket `calendar_images`, Objekt
  `<slug>.jpg` im Wurzelordner, `image_paths = {calendar_images/<slug>.jpg}`,
  `image_index (file_path, name)`. Den `image_index`-Eintrag legt der Trigger
  `on_image_upload` (`public.sync_image_index`) beim Upload selbst an.
- Bild: Wikimedia Commons, „Chicken Döner in Berlin“ von Felipe Tofani,
  Lizenz CC BY-SA 2.0
  (https://commons.wikimedia.org/wiki/File:Chicken_D%C3%B6ner_in_Berlin.jpg,
  ursprünglich https://www.flickr.com/photos/gastaum/38194685736/).
  Verwendet: Wikimedia-Vorschau mit 960 px Breite (960×1280 JPEG, 414 940
  Bytes, SHA-256 `8785f73e…cfc47f`), unverändert.
  Die App zeigt keine Bildnachweise an; der Nachweis steht nur hier.
- Storage: `calendar_images/haehnchendoener_mit_tsatziki_und_griechischem_salat.jpg`
  (storage.objects id `3a7b5519-9026-461d-aee9-5175312ec3f6`).
- Upload über die temporäre Edge Function `study-d24-meal-photo`: ohne
  Eingaben, feste Quell-URL, Prüfung der SHA-256, fester Zielpfad,
  `x-upsert: false`. Einmal aufgerufen (200), danach sofort durch eine
  No-op-Version ersetzt (antwortet 410, geprüft).
  **Offen:** Funktion im Dashboard löschen.
- Trigger auf `storage.objects`, die beim Upload liefen:
  - `on_image_upload` (nur `calendar_images`): legt `image_index` an. Gewollt.
  - `process_calendar_upload` (jeder Bucket): ruft die Edge Function
    `swift-service` (calendar-import). Antwort `{"skipped":true}`, weil sie
    nur den Bucket `Raw-Schedules` verarbeitet. Keine Wirkung.
  - `on_storage_upload` (n8n-Webhook): nur Bucket `uploads`, nicht ausgelöst.
  Keine Benachrichtigung an Nutzer.
- Sicherung: `study_backup.r2_d24_calendar_events`,
  `study_backup.r2_d24_image_index`, `backup_d24_meal_photo.sql`
- Rückgängig: `undo_d24_meal_photo.sql` (Schritte 1 und 2 in einem
  zurückgerollten Testlauf geprüft; die Datei selbst muss über Dashboard oder
  CLI gelöscht werden)

## R18: Diät-Kennzeichnung der Mahlzeiten (09.12.2026)

- Migration `20261209142225_diet_enum_meal_kinds.sql`: Enum `public.diet`
  um `Vegan`, `Mit Fleisch`, `Mit Fisch` erweitert (für das Foto-Badge im
  Speiseplan-Modal).
- Testdaten: 53 der 60 Studien-Mahlzeiten (01.05.–31.07.2026) mit
  „Keine Einschränkung“ umgestellt, 50 auf `Mit Fleisch`, 3 auf `Mit Fisch`
  (Fischstäbchen, Buffet mit Lachs, Fish and Chips). Nachtrag 09.12.: die
  „Zitronen-Kräuterpasta mit Grana Padano“ (18.05.2026 18:00) auf
  `Vegetarisch`. Die übrigen 6 Gerichte ohne Fleisch und Fisch bleiben
  „Keine Einschränkung“ und zeigen kein Badge.
- Die App ordnet `Vegan` für Profil und Filter als vegetarisch,
  `Mit Fleisch`/`Mit Fisch` als „Keine Einschränkung“ ein.
- Nebenwirkung: Ältere App-Versionen (main) kennen die neuen Werte nicht und
  lesen sie als unbekannt; der Ernährungsfilter dort zeigt in diesen Slots
  beide Gerichte. Der Editor bietet die neuen Werte nicht an und würde sie beim
  Speichern überschreiben.
- Sicherung: `study_backup.r2_r18_meal_diet`, `backup_r18_meal_diet.sql`
- Rückgängig: `undo_r18_meal_diet.sql` (Enum-Werte bleiben bestehen)
