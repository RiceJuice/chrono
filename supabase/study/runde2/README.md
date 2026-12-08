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
