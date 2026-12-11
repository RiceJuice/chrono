-- Hauptstudie: Zeitmessungen der Zeitstopp-Seite am Studien-PC.
-- Die Seite nutzt nur den öffentlichen anon-Schlüssel. Der darf neue Zeilen
-- anlegen, aber nichts lesen, ändern oder löschen. Auswertung über das
-- Supabase-Dashboard bzw. die service_role.
-- Gespeichert werden nur Pseudonyme, keine Namen.

CREATE TABLE public.study_time_measurements (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  client_id        uuid NOT NULL UNIQUE,
  participant_code text NOT NULL
    CHECK (participant_code ~ '^[A-Z]{1,3}[0-9]{2,3}$'),
  group_code       text CHECK (group_code ~ '^G[0-9]{1,2}$'),
  condition        text NOT NULL CHECK (condition IN ('A', 'B')),
  material_set     smallint NOT NULL CHECK (material_set BETWEEN 1 AND 9),
  task_id          text NOT NULL CHECK (char_length(task_id) BETWEEN 1 AND 40),
  task_position    smallint NOT NULL CHECK (task_position BETWEEN 1 AND 50),
  is_practice      boolean NOT NULL DEFAULT false,
  attempt          smallint NOT NULL DEFAULT 1 CHECK (attempt BETWEEN 1 AND 20),
  started_at       timestamptz NOT NULL,
  finished_at      timestamptz NOT NULL,
  duration_ms      integer NOT NULL CHECK (duration_ms >= 0 AND duration_ms < 7200000),
  note             text CHECK (char_length(note) <= 1000),
  station          text CHECK (char_length(station) <= 40),
  config_version   text CHECK (char_length(config_version) <= 40),
  created_at       timestamptz NOT NULL DEFAULT now(),
  CHECK (finished_at >= started_at)
);

COMMENT ON TABLE public.study_time_measurements IS
  'Hauptstudie: Start/Fertig-Messungen der Zeitstopp-Seite. anon darf nur einfuegen.';

ALTER TABLE public.study_time_measurements ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.study_time_measurements FROM anon, authenticated;
GRANT INSERT ON public.study_time_measurements TO anon;

CREATE POLICY study_time_measurements_anon_insert
  ON public.study_time_measurements
  FOR INSERT TO anon
  WITH CHECK (true);
