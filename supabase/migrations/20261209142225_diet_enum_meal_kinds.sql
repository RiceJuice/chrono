-- R18 (Studienbranch): Gerichte koennen im Diaet-Feld genauer gekennzeichnet
-- werden, damit die Detailansicht das passende Badge zeigt (Vegan, Mit
-- Fleisch, Mit Fisch). Bestehende Werte bleiben unveraendert.
--
-- Hinweis: Werte eines Enums lassen sich in PostgreSQL nicht wieder
-- entfernen. Die App vor R18 liest die neuen Werte als "unbekannt".
ALTER TYPE public.diet ADD VALUE IF NOT EXISTS 'Vegan';
ALTER TYPE public.diet ADD VALUE IF NOT EXISTS 'Mit Fleisch';
ALTER TYPE public.diet ADD VALUE IF NOT EXISTS 'Mit Fisch';
