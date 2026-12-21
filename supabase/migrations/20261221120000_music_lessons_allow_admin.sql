-- Musikunterricht auch fuer Admin-Konten speichern.
--
-- Die App zeigt Stimmbildung und Instrumentalunterricht fuer Schueler und die
-- versteckte Admin-Rolle (LoginFlowRoleIds.hasMusicLessons). Die Policy aus
-- 20261110191830_student_music_lessons.sql liess Schreiben aber nur fuer
-- 'Schüler' zu, sodass Admins beim Speichern einen Fehler bekamen.

drop policy if exists "Students manage their own music lessons"
on public.student_music_lessons;

create policy "Students manage their own music lessons"
on public.student_music_lessons
for all to authenticated
using (profile_id = (select auth.uid()))
with check (
  profile_id = (select auth.uid())
  and exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role in ('Schüler'::public.role, 'Admin'::public.role)
  )
);
