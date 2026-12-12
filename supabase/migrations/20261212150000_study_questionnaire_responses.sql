-- Hauptstudie: Antworten der Kurzfragebögen auf der Zeitstopp-Seite
-- (SEQ nach jeder Aufgabe, Antworten auf die Kurzfragen, Raw-TLX je
-- Bedingung, Abschlussfragen). Langformat: eine Zeile je Item.
-- Die Seite nutzt nur den öffentlichen anon-Schlüssel. Der darf neue Zeilen
-- anlegen, aber nichts lesen, ändern oder löschen. Auswertung über das
-- Supabase-Dashboard bzw. die service_role.
-- Gespeichert werden nur Pseudonyme, keine Namen.

CREATE TABLE public.study_questionnaire_responses (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  client_id        uuid NOT NULL UNIQUE,
  participant_code text NOT NULL
    CHECK (participant_code ~ '^[A-Z]{1,3}[0-9]{2,3}$'),
  group_code       text CHECK (group_code ~ '^G[0-9]{1,2}$'),
  condition        text CHECK (condition IN ('A', 'B')),
  material_set     smallint CHECK (material_set BETWEEN 1 AND 9),
  questionnaire    text NOT NULL
    CHECK (questionnaire IN ('seq', 'kurzfrage', 'tlx', 'abschluss')),
  task_id          text CHECK (char_length(task_id) <= 40),
  item_id          text NOT NULL CHECK (char_length(item_id) BETWEEN 1 AND 40),
  value_int        smallint CHECK (value_int BETWEEN 0 AND 100),
  value_text       text CHECK (char_length(value_text) <= 1000),
  answered_at      timestamptz NOT NULL,
  station          text CHECK (char_length(station) <= 40),
  config_version   text CHECK (char_length(config_version) <= 40),
  created_at       timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.study_questionnaire_responses IS
  'Hauptstudie: Fragebogen-Antworten der Zeitstopp-Seite (SEQ, Kurzfrage, Raw-TLX, Abschluss), eine Zeile je Item. anon darf nur einfuegen.';

ALTER TABLE public.study_questionnaire_responses ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.study_questionnaire_responses FROM anon, authenticated;
GRANT INSERT ON public.study_questionnaire_responses TO anon;

CREATE POLICY study_questionnaire_responses_anon_insert
  ON public.study_questionnaire_responses
  FOR INSERT TO anon
  WITH CHECK (true);
