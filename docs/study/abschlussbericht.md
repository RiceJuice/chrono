# Abschlussbericht: Studienversion „Chrono neu“

Stand: 05.12.2026. Branch: `study/chrono-neu`. `main` wurde weder
übernommen noch geändert.

## Kurzfassung

Alle vier Teile des Auftrags sind auf der App-Seite umgesetzt und mit Tests
abgedeckt (`flutter analyze` ohne Befunde, 422 Tests grün mit
`TZ=Europe/Berlin flutter test`). Am Backend kam ein eigener, von der
Produktion getrennter Weg für Stundenwechsel bei gesperrtem Handy dazu. Nicht
geprüft ist die App auf dem Testhandy; die Änderung am Swift-Widget wurde
nicht kompiliert (keine Xcode-Umgebung). Beides muss vor dem 09.12. einmal
auf dem Gerät geprüft werden.

## Änderungen je Teil

| Teil | ID | Commit | Inhalt |
| --- | --- | --- | --- |
| Phase 0 | R00b, R12 | `4a3b7ee` | Analyse und Uhr-Inventar |
| 1 | R01a | `2d8e57c` | Monatswechsel fest A + D, Variante C und Schalter entfernt |
| 4 | R13 | `f52e908` | Anzeige „Ablaufplan vorhanden“ in der Tagesliste |
| 2 | R00b | `78149d5` | Zentrale Uhr `AppClock` und Studienzeit |
| 3 | R12 | `d6c9382` | Live Activities folgen der Studienzeit |
| 3 | R12 | `f9c06fd` | Knöpfe „Live Activity jetzt starten“ und „Alle Live Activities beenden“ |
| 3 | R12 | `24695f1` | Widget zeigt die Uhrzeiten der Studienzeit (`displayOffsetMs`) |
| 3 | R12 | `efcbbb8` | Server-Updates bei gesperrtem Handy (eigene Tabellen, Edge Function, Cron-Job) |

### Teil 3 im Einzelnen

- Resolver, Coordinators und Scheduler beider Live Activities lesen
  `AppClock.now()`. Die vorübergehenden Einträge sind aus der erlaubten Liste
  in `uhr-inventar.md` entfernt; der Prüftest ist grün.
- An der Übergabe an ActivityKit werden alle Zeitpunkte in echte Zeit
  umgerechnet (`segmentStartMs`, `segmentEndMs`, `activityStartMs`,
  `dayEndMs`, Start und Ende in `segmentsJson`), an einer Stelle:
  `liveActivityPayloadForSystem` in
  `lib/features/calendar/live_activity/data/live_activity_study_time.dart`,
  aufgerufen aus `ScheduleLiveActivityService.createOrUpdatePayload`. Die
  lokalen Benachrichtigungen werden mit `AppClock.toRealTime` geplant.
  Timer-Dauern bleiben gleich lang.
- Das Widget addiert `displayOffsetMs` nur für angezeigte Uhrzeiten;
  `Text(timerInterval:)` und `ProgressView(timerInterval:)` bleiben auf echten
  Zeitstempeln.
- Ablaufplan-Activities startet die App nur unter einer Studienzeit; mit
  echter Zeit bleibt alles wie bisher.
- Eine neue Studienzeit und „Echte Zeit“ beenden alle Activities (`endAll`)
  und starten die Coordinators neu.
- Schutz vor dem Produktions-Backend, nur App-seitig: Unter einer Studienzeit
  meldet die App keine Live-Activity-Tokens und leert die beiden
  Token-Spalten ihrer eigenen Gerätezeile. Studien-Activities haben eigene
  IDs (`study_…`), die das Backend nicht adressiert. Server-Pushes für Live
  Activities ignoriert die App unter einer Studienzeit.

## Text für die Testleitung

In den Einstellungen dreimal auf die Versionsnummer unten tippen; es öffnet
sich „Studienmodus“. Unter „Studienzeit“ Datum und Uhrzeit an den Rädern
wählen und „Studienzeit setzen“ tippen; die App springt sofort auf diesen Tag,
die Uhr läuft weiter und die Einstellung bleibt nach einem Neustart erhalten.
„Echte Zeit“ stellt alles zurück.

Live Activities: Nach dem Setzen der Studienzeit startet die passende
Activity von selbst. Mit „Live Activity jetzt starten“ lässt sie sich jederzeit
neu starten, mit „Alle Live Activities beenden“ alles beenden.

## Backend

Neu und von der Produktion getrennt (freigegeben am 05.12.2026):

- Migration `20261205140000_study_live_activity_push.sql`: Tabellen
  `study_live_activity_updates` und `study_live_activity_tokens` (RLS: nur
  eigene Zeilen), Funktion `study_live_activity_dispatch()` und Cron-Job
  `study-live-activity-dispatch` (jede Minute; ruft die Edge Function nur,
  wenn etwas fällig ist).
- Edge Function `study-live-activity` (eigenständig, nutzt das vorhandene
  Cron-Secret und den Firebase-Zugang).
- Geprüft: Cron-Job, Secret und Edge Function laufen; eine Testzeile ohne
  Gerät wurde abgeholt und verworfen, ohne etwas zu senden. Der
  Sicherheits-Advisor meldet zu den neuen Objekten nichts.
- Rückbau: `supabase/study/rollback_study_live_activity_push.sql` und
  `supabase functions delete study-live-activity`.

Produktionstabellen und -funktionen wurden nicht geändert. Geprüft (nur
lesend): Das Produktionsprojekt hat den
Cron-Job `live-activity-tick` (jede Minute) und die Edge Function
`live-activity`. Auf iOS-Geräte wirken sie nur über gemeldete Tokens und
nur auf Activities mit den IDs `timetable_<Tag>` und `event_<id>`. Beides
liefert das Testgerät unter einer Studienzeit nicht, deshalb reicht der
App-seitige Schutz. Android-Datenpushes ignoriert die App unter einer
Studienzeit.

## Rückbau

Siehe `docs/study/README.md`, Abschnitt „Rückbau nach der Hauptstudie“.
`AppClock` kann als zentrale Uhr bleiben.

## Bitte bestätigen

1. Farbe der Ablaufplan-Anzeige: Abweichung von `onSurfaceVariant` wegen
   Kontrast (siehe `handoff.md`, Teil 4) in Ordnung?
2. Ablaufplan-Activities nur bei gesetzter Studienzeit: so umgesetzt.
3. App-seitiger Schutz statt Backend-Änderung: so umgesetzt.
4. War auf dem Testhandy früher die Produktions-App installiert? Falls ja:
   einmal die Studienzeit setzen, dann sind die alten Tokens der Gerätezeile
   geleert.
5. `main` bleibt draußen. Für den Test am 09.12. wurde die Studienversion
   am 05.12.2026 einmalig über `main` gebaut: Commit `425517a` (Stand von
   `study/chrono-neu` bei `0021de4`, Xcode Cloud erfolgreich), danach `main`
   mit `d57b191` auf den vorherigen Code (`44a4626`) zurückgesetzt, ohne
   Force-Push. In TestFlight ist der Studien-Build der aus `425517a`; der
   Build danach enthält wieder den normalen Stand von `main`.

## Offene Punkte und Risiken für den 09.12.

- **Nicht auf dem Gerät geprüft.** Vor der Sitzung einmal aus
  `study/chrono-neu` bauen (Xcode Cloud auf diesen Branch einstellen),
  Studienzeit setzen, zum Beispiel „Do 02.07.2026, 08:15“ bei einer Klasse mit
  Unterricht, und Kalender, Tagesliste, Wochenraster, Ablaufplan und die
  Live Activity auf Sperrbildschirm und Dynamic Island ansehen.
- **Swift nicht kompiliert.** Die Änderung am Widget ist klein (ein
  optionales Feld, ein Parameter mit Standardwert), muss aber in Xcode
  einmal gebaut werden.
- **Stundenwechsel bei gesperrtem Handy** kommen über den neuen Server-Weg.
  Ein Push an das echte Gerät ist noch nicht geprüft; bitte auf dem Testhandy
  einmal eine Studienzeit kurz vor einem Stundenwechsel setzen, das Handy
  sperren und den Wechsel abwarten. Fallback: App kurz öffnen oder „Live
  Activity jetzt starten“ tippen.
- Der Start einer Activity in der Zukunft (15 Minuten vor der ersten Stunde)
  geschieht nur in der App, nicht über den Server.
- Beide lokalen Benachrichtigungs-Planer (Stundenplan, Ablaufplan) nutzen
  dasselbe Plugin. Laufen beide (nur unter einer Studienzeit), löscht jeder
  beim Neuplanen auch die Einträge des anderen. Auf iOS sind diese
  Benachrichtigungen stumm und lösen ohne Antippen nichts aus; für die Studie
  hat das keine Wirkung.
- Studienzeiten mehr als 500 Tage vor dem echten Datum vermeiden.
