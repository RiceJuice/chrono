-- Studienversion "Chrono neu", Runde 2 (R16): mehrtaegige Termine.
--
-- Mehrtaegigkeit braucht keine eigene Spalte: Ein Termin gilt als
-- mehrtaegig, wenn sein Zeitraum (start_time..end_time der Zeile, erweitert
-- um Beginn des ersten und Ende des letzten Ablaufplan-Punkts) mehr als einen
-- Kalendertag in Europe/Berlin umfasst. Ein Ende genau um 00:00 zaehlt zum
-- Vortag.
--
-- Neu ist nur die Markierung als Konzert-/Reisetermin. An den Tagen, die ein
-- solcher Termin abdeckt, blendet die App Stundenplan, Mahlzeiten und die
-- Stundenplan-Live-Activity aus.
--
-- Konstanter Default: in Postgres 11+ nur eine Katalogaenderung, kein
-- Neuschreiben der Tabelle.

ALTER TABLE public.calendar_events
  ADD COLUMN is_trip boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.calendar_events.is_trip IS
  'Konzert-/Reisetermin. An den Tagen, die der Termin abdeckt (inkl. Ablaufplan, Europe/Berlin, Ende 00:00 zaehlt zum Vortag), blendet die App Stundenplan, Mahlzeiten und Stundenplan-Live-Activity aus.';

-- Fuer die Spanne je Termin (erster/letzter Ablaufplan-Punkt). Existiert seit
-- 20260703120000_disk_io_indexes_and_purge.sql; hier nur zur Sicherheit.
CREATE INDEX IF NOT EXISTS event_schedules_event_id_start_time_idx
  ON public.event_schedules (event_id, start_time);
