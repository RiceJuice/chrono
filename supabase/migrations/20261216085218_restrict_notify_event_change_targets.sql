-- notify_event_change_targets liefert Nutzer-IDs und FCM-Tokens und umgeht als
-- SECURITY DEFINER die RLS. Die urspruengliche Migration entzog die Rechte nur
-- PUBLIC; Supabase vergibt EXECUTE aber per Default-Privileges zusaetzlich
-- direkt an anon und authenticated. Aufrufer ist ausschliesslich die Edge
-- Function notify-event-change mit dem Service-Role-Schluessel.

REVOKE ALL ON FUNCTION public.notify_event_change_targets(jsonb, jsonb, text, uuid)
  FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.notify_event_change_targets(jsonb, jsonb, text, uuid)
  TO service_role;
