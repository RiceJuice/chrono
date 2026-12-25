-- Ausdrueckliche Markierung ausgefallener Termine (z. B. Serien-Ausnahme "Giehl entfaellt").
-- Die App kann den Termin damit durchgestrichen anzeigen. Standard: nicht ausgefallen.
ALTER TABLE public.calendar_events
  ADD COLUMN IF NOT EXISTS is_cancelled boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.calendar_events.is_cancelled IS
  'Termin (meist Serien-Ausnahme) ist ausdruecklich ausgefallen; die App zeigt ihn durchgestrichen.';
