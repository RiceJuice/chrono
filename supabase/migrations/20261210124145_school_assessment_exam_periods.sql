-- Preserve existing assessments while adding explicit exam durations and kinds.
ALTER TABLE public.school_assessments
  ADD COLUMN ended_at timestamptz;

ALTER TABLE public.school_assessments
  DROP CONSTRAINT school_assessments_kind_check,
  ADD CONSTRAINT school_assessments_kind_check
    CHECK (kind IN ('schulaufgabe', 'referat', 'stegreifaufgabe', 'muendliche_note', 'klausur')),
  ADD CONSTRAINT school_assessments_period_check
    CHECK (ended_at IS NULL OR ended_at > scheduled_at);

COMMENT ON COLUMN public.school_assessments.ended_at IS
  'Explicit exam end; legacy assessments without an end use one lesson in the client.';

-- RLS already limits writes to the owner and guardian reads to shared school data.
-- Limit API privileges to the operations used by the app.
REVOKE ALL ON public.school_assessments FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.school_assessments TO authenticated;
