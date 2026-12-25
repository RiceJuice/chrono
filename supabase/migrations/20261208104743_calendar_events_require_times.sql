-- Studienversion "Chrono neu", Runde 2 (B05): Termine und Proben immer mit
-- Uhrzeit.
--
-- Gilt nur fuer type 'event' und 'choir'. lesson, meal und break bleiben
-- unbeschraenkt (break-Zeilen haben kein Ende, darum kein Spalten-NOT-NULL).
--
-- Alle drei Constraints sind NOT VALID: Bestehende echte Termine (Importe
-- Sep-Dez 2026 mit UUID v5, Eintraege Dez 2025 und Juni 2026) verletzen sie
-- und werden nicht angepasst. Neue und geaenderte Zeilen werden geprueft.
-- Verstossliste: docs/study/runde2/b05_verstoesse.md
--
-- Ausnahme in Regel 2: Die App sagt einen einzelnen Serientermin ab, indem
-- sie eine Zeile mit series_id, recurrence_id, leerem Namen und
-- end_time = start_time schreibt (calendar_event_write_repository.dart).
-- Bei Chorserien (type 'choir') wuerde Regel 2 diese Absage sonst ablehnen.

ALTER TABLE public.calendar_events
  ADD CONSTRAINT calendar_events_timed_end_required
  CHECK (type::text NOT IN ('event', 'choir') OR end_time IS NOT NULL)
  NOT VALID;

ALTER TABLE public.calendar_events
  ADD CONSTRAINT calendar_events_timed_min_duration
  CHECK (
    type::text NOT IN ('event', 'choir')
    OR end_time >= start_time + interval '30 minutes'
    OR (
      series_id IS NOT NULL
      AND recurrence_id IS NOT NULL
      AND event_name = ''
      AND end_time = start_time
    )
  )
  NOT VALID;

ALTER TABLE public.calendar_events
  ADD CONSTRAINT calendar_events_timed_not_midnight
  CHECK (
    type::text NOT IN ('event', 'choir')
    OR (start_time AT TIME ZONE 'Europe/Berlin')::time <> time '00:00'
  )
  NOT VALID;

COMMENT ON CONSTRAINT calendar_events_timed_end_required ON public.calendar_events IS
  'B05: event/choir brauchen ein Ende. NOT VALID wegen echter Altdaten.';
COMMENT ON CONSTRAINT calendar_events_timed_min_duration ON public.calendar_events IS
  'B05: event/choir dauern mindestens 30 Minuten (ausser Absage-Zeile eines Serientermins). NOT VALID wegen echter Altdaten.';
COMMENT ON CONSTRAINT calendar_events_timed_not_midnight ON public.calendar_events IS
  'B05: event/choir beginnen nicht um 00:00 Europe/Berlin (kein Platzhalter fuer "Uhrzeit offen"). NOT VALID wegen echter Altdaten.';
