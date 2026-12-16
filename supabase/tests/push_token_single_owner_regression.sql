-- Run with a database-owner connection. All writes are rolled back.
BEGIN;
DO $$
DECLARE
  v_a uuid;
  v_b uuid;
BEGIN
  SELECT p.id INTO STRICT v_a FROM public.profiles p ORDER BY p.id LIMIT 1;
  SELECT p.id INTO STRICT v_b FROM public.profiles p
  WHERE p.id <> v_a ORDER BY p.id LIMIT 1;

  EXECUTE 'SET LOCAL ROLE authenticated';

  -- Konto A: zwei Geraete.
  PERFORM set_config('request.jwt.claim.sub', v_a::text, true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_a)::text, true);
  INSERT INTO public.profile_push_devices (user_id, device_id, fcm_token, platform)
  VALUES (v_a, 'zz-test-1', 'zz-token-1', 'ios'), (v_a, 'zz-test-2', 'zz-token-2', 'ios');

  -- Konto B uebernimmt Geraet 1, Upsert wie in der App.
  PERFORM set_config('request.jwt.claim.sub', v_b::text, true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_b)::text, true);
  FOR i IN 1..2 LOOP
    INSERT INTO public.profile_push_devices (user_id, device_id, fcm_token, platform)
    VALUES (v_b, 'zz-test-1', 'zz-token-1', 'ios')
    ON CONFLICT (user_id, device_id) DO UPDATE SET fcm_token = EXCLUDED.fcm_token;
  END LOOP;

  EXECUTE 'RESET ROLE';
  IF (SELECT array_agg(d.user_id) FROM public.profile_push_devices d
    WHERE d.fcm_token = 'zz-token-1') IS DISTINCT FROM ARRAY[v_b] THEN
    RAISE EXCEPTION 'Token must belong to the current account only';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profile_push_devices d
    WHERE d.user_id = v_a AND d.fcm_token = 'zz-token-2') THEN
    RAISE EXCEPTION 'Other devices of the previous account must be kept';
  END IF;

  -- Altbestand: Doppeleintrag ohne Trigger, danach unveraenderter Token.
  ALTER TABLE public.profile_push_devices
    DISABLE TRIGGER profile_push_devices_single_token_owner;
  INSERT INTO public.profile_push_devices (user_id, device_id, fcm_token, platform)
  VALUES (v_a, 'zz-test-1', 'zz-token-1', 'ios');
  ALTER TABLE public.profile_push_devices
    ENABLE TRIGGER profile_push_devices_single_token_owner;
  UPDATE public.profile_push_devices SET fcm_token = fcm_token
  WHERE user_id = v_b AND device_id = 'zz-test-1';
  IF EXISTS (SELECT 1 FROM public.profile_push_devices d
    WHERE d.user_id = v_a AND d.fcm_token = 'zz-token-1') THEN
    RAISE EXCEPTION 'Existing duplicates must disappear on the next save';
  END IF;
END;
$$;
ROLLBACK;
