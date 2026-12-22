-- Hauptstudie: woertliche Uebertragung der Papier-Antwortboegen, ohne Wertung.
-- Eine Zeile je Abschnitt des Bogens (Mittagessen, Abendessen, Kleidung) bzw.
-- je beschriebener Terminzeile. Mittagessen, Abendessen und Kleidung bekommen
-- immer eine Zeile, auch wenn sie leer sind: So ist "leer gelassen" von
-- "noch nicht uebertragen" zu unterscheiden. NULL = Feld leer.
-- Nur Pseudonyme. Kein Zugriff fuer anon und authenticated; Auswertung ueber
-- das Supabase-Dashboard bzw. die service_role.

CREATE TABLE public.study_answer_sheet_entries (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  participant_code text NOT NULL
    CHECK (participant_code ~ '^[A-Z]{1,3}[0-9]{2,3}$'),
  part             smallint NOT NULL CHECK (part IN (1, 2)),
  condition        text NOT NULL CHECK (condition IN ('A', 'B')),
  material_set     smallint NOT NULL CHECK (material_set IN (1, 2)),
  -- gleiche Kennung wie in study_time_measurements
  task_id          text NOT NULL CHECK (task_id ~ '^S[12]-(U|A1|A2)$'),
  section          text NOT NULL
    CHECK (section IN ('mittagessen', 'abendessen', 'termin', 'kleidung')),
  line_no          smallint NOT NULL DEFAULT 1 CHECK (line_no BETWEEN 1 AND 20),
  time_text        text,
  place_text       text,
  content_text     text,
  struck_text      text,
  margin_note      text,
  remark           text,
  needs_review     boolean NOT NULL DEFAULT false,
  verified_at      timestamptz,
  created_at       timestamptz NOT NULL DEFAULT now(),
  UNIQUE (participant_code, task_id, section, line_no),
  CHECK (left(task_id, 2) = 'S' || material_set),
  CHECK (section = 'termin' OR line_no = 1)
);

COMMENT ON TABLE public.study_answer_sheet_entries IS
  'Hauptstudie: woertliche Uebertragung der Papier-Antwortboegen, ohne Wertung. Kein Zugriff fuer anon/authenticated.';
COMMENT ON COLUMN public.study_answer_sheet_entries.content_text IS
  'Gericht, Feld "Was" oder Kleidung, woertlich.';
COMMENT ON COLUMN public.study_answer_sheet_entries.struck_text IS
  'Durchgestrichenes mit Feldname, z. B. "Uhrzeit: 9:00".';
COMMENT ON COLUMN public.study_answer_sheet_entries.needs_review IS
  'true = Lesung unsicher, noch am Original zu pruefen.';
COMMENT ON COLUMN public.study_answer_sheet_entries.verified_at IS
  'Zeitpunkt, zu dem die Zeile mit dem Papier abgeglichen wurde.';

ALTER TABLE public.study_answer_sheet_entries ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.study_answer_sheet_entries FROM PUBLIC, anon, authenticated;
