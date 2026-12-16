-- Ein FCM-Token gehoert zu genau einer App-Installation und damit nur zu dem
-- Konto, das dort gerade angemeldet ist.
--
-- Meldet sich ein Konto ohne Netz ab, kann die App seine Zeile nicht loeschen.
-- Speichert danach ein anderes Konto denselben Token, entstand bisher nur eine
-- zweite Zeile, und das Geraet bekam weiter Pushes und Live Activities des
-- alten Kontos. Die RLS erlaubt der App nur eigene Zeilen, deshalb raeumt der
-- Server beim Speichern auf.
--
-- Abgleich bewusst nur ueber fcm_token, nicht ueber device_id: Die
-- Installations-ID wandert mit einem Geraete-Backup auf ein zweites Geraet, ein
-- Konto dort wuerde sonst das andere abmelden. Weitere Geraete desselben Kontos
-- haben eigene Tokens und bleiben unberuehrt.
--
-- Bestehende Doppeleintraege verschwinden beim naechsten App-Start des
-- aktuellen Kontos, weil die App den Token dann erneut speichert.

CREATE OR REPLACE FUNCTION public.release_push_token_from_other_rows()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  DELETE FROM public.profile_push_devices d
  WHERE d.fcm_token = NEW.fcm_token
    AND d.id <> NEW.id;
  RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION public.release_push_token_from_other_rows()
  FROM PUBLIC, anon, authenticated;

COMMENT ON FUNCTION public.release_push_token_from_other_rows() IS
  'Entfernt andere Zeilen mit demselben FCM-Token (Kontowechsel auf einem Geraet).';

-- Feuert auch, wenn der Upsert einen unveraenderten Token schreibt.
DROP TRIGGER IF EXISTS profile_push_devices_single_token_owner
  ON public.profile_push_devices;
CREATE TRIGGER profile_push_devices_single_token_owner
  AFTER INSERT OR UPDATE OF fcm_token ON public.profile_push_devices
  FOR EACH ROW
  EXECUTE FUNCTION public.release_push_token_from_other_rows();
