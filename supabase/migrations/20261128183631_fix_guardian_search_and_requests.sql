-- Legacy student profiles already satisfy complete_user_onboarding, but their
-- completion timestamp was never recorded. Preserve incomplete registrations.
UPDATE public.profiles
SET onboarding_completed_at = now(), updated_at = now()
WHERE role = 'Schüler'::public.role
  AND onboarding_completed_at IS NULL
  AND nullif(trim(first_name), '') IS NOT NULL
  AND nullif(trim(last_name), '') IS NOT NULL
  AND nullif(trim(voice::text), '') IS NOT NULL
  AND nullif(trim(choir::text), '') IS NOT NULL
  AND (school_completed_at IS NOT NULL OR (
    nullif(trim(class_name), '') IS NOT NULL
    AND nullif(trim(schooltrack::text), '') IS NOT NULL
  ));

CREATE OR REPLACE FUNCTION public.list_searchable_students_for_guardian(
  p_class_names text[] DEFAULT NULL
)
RETURNS TABLE (
  student_id uuid,
  first_name text,
  last_name text,
  class_name text,
  profile_name text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
SET row_security = off
AS $$
  SELECT
    p.id AS student_id,
    p.first_name,
    p.last_name,
    p.class_name,
    trim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, '')) AS profile_name
  FROM public.profiles p
  WHERE public.auth_is_guardian_or_admin()
    AND auth.uid() IS NOT NULL
    AND p.role IN ('Schüler'::public.role, 'Admin'::public.role)
    AND p.onboarding_completed_at IS NOT NULL
    AND p.id <> auth.uid()
    AND (
      p_class_names IS NULL
      OR cardinality(p_class_names) = 0
      OR p.class_name = ANY(p_class_names)
    )
  ORDER BY p.last_name NULLS LAST, p.first_name NULLS LAST
  LIMIT 200;
$$;

-- Search all eligible profiles before limiting the matching results.
CREATE OR REPLACE FUNCTION public.search_students_for_guardian(
  p_query text,
  p_class_names text[] DEFAULT NULL
)
RETURNS TABLE (
  student_id uuid,
  first_name text,
  last_name text,
  class_name text,
  profile_name text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    p.id,
    p.first_name,
    p.last_name,
    p.class_name,
    trim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, ''))
  FROM public.profiles p
  WHERE auth.uid() IS NOT NULL
    AND public.auth_is_guardian_or_admin()
    AND p.id <> auth.uid()
    AND p.role IN ('Schüler'::public.role, 'Admin'::public.role)
    AND p.onboarding_completed_at IS NOT NULL
    AND (p_class_names IS NULL OR cardinality(p_class_names) = 0
      OR p.class_name = ANY(p_class_names))
    AND length(trim(coalesce(p_query, ''))) >= 2
    AND (
      trim(coalesce(p.first_name, '') || ' ' || coalesce(p.last_name, ''))
        ILIKE ('%' || replace(trim(p_query), ' ', '%') || '%')
      OR p.first_name ILIKE ('%' || trim(p_query) || '%')
      OR p.last_name ILIKE ('%' || trim(p_query) || '%')
    )
  ORDER BY 5, p.id
  LIMIT 20;
$$;

-- Qualify columns that share names with the RETURNS TABLE variables.
CREATE OR REPLACE FUNCTION public.request_guardian_links(p_child_ids uuid[])
RETURNS TABLE (
  id uuid,
  guardian_id uuid,
  child_id uuid,
  status text,
  created_at timestamptz,
  was_inserted boolean
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_guardian_id uuid := auth.uid();
BEGIN
  IF v_guardian_id IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING ERRCODE = '28000';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE profiles.id = v_guardian_id
      AND profiles.role = 'Elternteil'::public.role
  ) THEN
    RAISE EXCEPTION 'Forbidden' USING ERRCODE = '42501';
  END IF;

  IF p_child_ids IS NULL OR cardinality(p_child_ids) = 0 THEN
    RETURN;
  END IF;

  RETURN QUERY
  WITH requested AS (
    SELECT DISTINCT requested_child.child_id
    FROM unnest(p_child_ids) AS requested_child(child_id)
    WHERE requested_child.child_id IS NOT NULL
      AND requested_child.child_id <> v_guardian_id
  ),
  inserted AS (
    INSERT INTO public.guardian_child_links (guardian_id, child_id, status)
    SELECT v_guardian_id, r.child_id, 'pending'
    FROM requested r
    WHERE EXISTS (
      SELECT 1 FROM public.profiles c
      WHERE c.id = r.child_id
        AND c.role IN ('Schüler'::public.role, 'Admin'::public.role)
        AND c.onboarding_completed_at IS NOT NULL
    )
    ON CONFLICT ON CONSTRAINT guardian_child_links_guardian_id_child_id_key
      DO NOTHING
    RETURNING
      guardian_child_links.id,
      guardian_child_links.guardian_id,
      guardian_child_links.child_id,
      guardian_child_links.status,
      guardian_child_links.created_at
  )
  SELECT
    i.id,
    i.guardian_id,
    i.child_id,
    i.status,
    i.created_at,
    true AS was_inserted
  FROM inserted i
  UNION ALL
  SELECT
    gcl.id,
    gcl.guardian_id,
    gcl.child_id,
    gcl.status,
    gcl.created_at,
    false AS was_inserted
  FROM requested r
  INNER JOIN public.guardian_child_links gcl
    ON gcl.guardian_id = v_guardian_id
   AND gcl.child_id = r.child_id
  WHERE NOT EXISTS (
    SELECT 1 FROM inserted i WHERE i.child_id = r.child_id
  );
END;
$$;

REVOKE ALL ON FUNCTION public.request_guardian_links(uuid[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.request_guardian_links(uuid[]) TO authenticated;

REVOKE ALL ON FUNCTION public.list_searchable_students_for_guardian(text[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_searchable_students_for_guardian(text[]) TO authenticated;
REVOKE ALL ON FUNCTION public.search_students_for_guardian(text, text[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.search_students_for_guardian(text, text[]) TO authenticated;
REVOKE ALL ON FUNCTION public.request_guardian_links(uuid[]) FROM anon;

