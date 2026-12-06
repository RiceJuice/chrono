-- Erneute Eltern-Kind-Anfrage nach Ablehnung oder Widerruf.
--
-- Bisher blieb ein abgelehnter oder widerrufener Eintrag bestehen und
-- blockierte wegen UNIQUE (guardian_id, child_id) jede neue Anfrage desselben
-- Elternteils (ON CONFLICT DO NOTHING). Jetzt wird ein solcher Eintrag wieder
-- auf 'pending' gesetzt, Antwortzeit, Erinnerung und Freigaben werden
-- zurueckgesetzt, und die Zeile wird als neu gesendet zurueckgegeben, damit die
-- App die Push-Benachrichtigung an das Kind ausloest.
-- Offene und bestaetigte Verknuepfungen bleiben unveraendert.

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
  upserted AS (
    INSERT INTO public.guardian_child_links AS gcl_target
      (guardian_id, child_id, status)
    SELECT v_guardian_id, r.child_id, 'pending'
    FROM requested r
    WHERE EXISTS (
      SELECT 1 FROM public.profiles c
      WHERE c.id = r.child_id
        AND c.role IN ('Schüler'::public.role, 'Admin'::public.role)
        AND c.onboarding_completed_at IS NOT NULL
    )
    ON CONFLICT ON CONSTRAINT guardian_child_links_guardian_id_child_id_key
      DO UPDATE SET
        status = 'pending',
        created_at = now(),
        responded_at = NULL,
        reminder_sent_at = NULL,
        child_share_permissions = '{}'::jsonb
      WHERE gcl_target.status IN ('rejected', 'revoked')
    RETURNING
      gcl_target.id,
      gcl_target.guardian_id,
      gcl_target.child_id,
      gcl_target.status,
      gcl_target.created_at
  )
  SELECT
    u.id,
    u.guardian_id,
    u.child_id,
    u.status,
    u.created_at,
    true AS was_inserted
  FROM upserted u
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
    SELECT 1 FROM upserted u WHERE u.child_id = r.child_id
  );
END;
$$;

REVOKE ALL ON FUNCTION public.request_guardian_links(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_guardian_links(uuid[]) TO authenticated;
