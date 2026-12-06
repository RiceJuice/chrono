-- Run with a database-owner connection. All request writes are rolled back.
BEGIN;
DO $$
DECLARE
  v_guardian uuid;
  v_student uuid;
  v_admin uuid;
  v_class text;
  v_count integer;
  v_inserted integer;
  v_existing integer;
  v_profile record;
BEGIN
  SELECT p.id INTO STRICT v_guardian FROM public.profiles p
  WHERE p.role::text = 'Elternteil' ORDER BY p.id LIMIT 1;
  SELECT p.id, p.class_name INTO STRICT v_student, v_class
  FROM public.profiles p
  WHERE p.role::text = 'Schüler' AND p.onboarding_completed_at IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM public.guardian_child_links g
      WHERE g.guardian_id = v_guardian AND g.child_id = p.id)
  ORDER BY p.id LIMIT 1;
  SELECT p.id INTO STRICT v_admin FROM public.profiles p
  WHERE p.role::text = 'Admin' AND p.onboarding_completed_at IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM public.guardian_child_links g
      WHERE g.guardian_id = v_guardian AND g.child_id = p.id)
  ORDER BY p.id LIMIT 1;

  EXECUTE 'SET LOCAL ROLE authenticated';
  PERFORM set_config('request.jwt.claim.sub', v_guardian::text, true);
  FOR v_profile IN SELECT p.id, p.first_name, p.last_name FROM public.profiles p
    WHERE p.role::text IN ('Schüler', 'Admin')
      AND p.onboarding_completed_at IS NOT NULL
  LOOP
    IF NOT EXISTS (SELECT 1 FROM public.search_students_for_guardian(
      trim(v_profile.first_name) || ' ' || trim(v_profile.last_name)) s
      WHERE s.student_id = v_profile.id) THEN
      RAISE EXCEPTION 'Exact-name search missed an eligible profile';
    END IF;
  END LOOP;
  IF EXISTS (SELECT 1 FROM public.search_students_for_guardian('a')) THEN
    RAISE EXCEPTION 'Short search must return no results';
  END IF;
  IF EXISTS (SELECT 1 FROM public.search_students_for_guardian('%%', ARRAY[v_class]) s
    WHERE s.class_name IS DISTINCT FROM v_class) THEN
    RAISE EXCEPTION 'Class filter returned another class';
  END IF;

  SELECT count(*), count(*) FILTER (WHERE r.was_inserted)
  INTO v_count, v_inserted FROM public.request_guardian_links(
    ARRAY[v_student, v_student, v_admin, v_guardian, NULL::uuid]) r;
  IF v_count <> 2 OR v_inserted <> 2 THEN
    RAISE EXCEPTION 'Bulk request must insert one pending link per eligible child';
  END IF;
  IF (SELECT count(*) FROM public.guardian_child_links g
    WHERE g.guardian_id = v_guardian AND g.child_id IN (v_student, v_admin)
      AND g.status = 'pending') <> 2 THEN
    RAISE EXCEPTION 'Requests were not persisted as pending';
  END IF;
  SELECT count(*), count(*) FILTER (WHERE NOT r.was_inserted)
  INTO v_count, v_existing FROM public.request_guardian_links(
    ARRAY[v_student, v_admin]) r;
  IF v_count <> 2 OR v_existing <> 2 THEN
    RAISE EXCEPTION 'Retry must return existing links without duplicates';
  END IF;

  -- Child rejects, guardian asks again: only the rejected link reopens.
  PERFORM set_config('request.jwt.claim.sub', v_student::text, true);
  UPDATE public.guardian_child_links g
  SET status = 'rejected', responded_at = now(),
      child_share_permissions = '{"school": true}'::jsonb
  WHERE g.guardian_id = v_guardian AND g.child_id = v_student;
  PERFORM set_config('request.jwt.claim.sub', v_guardian::text, true);
  SELECT count(*), count(*) FILTER (WHERE r.was_inserted AND r.status = 'pending')
  INTO v_count, v_inserted FROM public.request_guardian_links(
    ARRAY[v_student, v_admin]) r;
  IF v_count <> 2 OR v_inserted <> 1 THEN
    RAISE EXCEPTION 'Re-request after rejection must reopen only the rejected link';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.guardian_child_links g
    WHERE g.guardian_id = v_guardian AND g.child_id = v_student
      AND g.status = 'pending' AND g.responded_at IS NULL
      AND g.child_share_permissions = '{}'::jsonb) THEN
    RAISE EXCEPTION 'Reopened link must be pending with reset permissions';
  END IF;
  IF EXISTS (SELECT 1 FROM public.request_guardian_links(ARRAY[]::uuid[])) THEN
    RAISE EXCEPTION 'Empty selection must return no links';
  END IF;

  PERFORM set_config('request.jwt.claim.sub', v_student::text, true);
  IF EXISTS (SELECT 1 FROM public.search_students_for_guardian('%%')) OR
     EXISTS (SELECT 1 FROM public.list_searchable_students_for_guardian()) THEN
    RAISE EXCEPTION 'Student must not enumerate child profiles';
  END IF;
  BEGIN
    PERFORM public.request_guardian_links(ARRAY[v_admin]);
    RAISE EXCEPTION 'Student request unexpectedly accepted';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  PERFORM set_config('request.jwt.claim.sub', '', true);
  IF EXISTS (SELECT 1 FROM public.search_students_for_guardian('%%')) THEN
    RAISE EXCEPTION 'Unauthenticated search must return no profiles';
  END IF;
  BEGIN
    PERFORM public.request_guardian_links(ARRAY[v_student]);
    RAISE EXCEPTION 'Unauthenticated request unexpectedly accepted';
  EXCEPTION WHEN invalid_authorization_specification THEN NULL;
  END;
END;
$$;
ROLLBACK;
SELECT 'guardian search, class filter, bulk insert, retry, re-request after rejection, and authorization passed; test writes rolled back' AS result;
