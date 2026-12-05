# Studienversion „Chrono neu“

Branch: `study/chrono-neu`. Die Studienversion wird am 12.12.2026
eingefroren; die Hauptstudie läuft vom 14. bis 16.12.2026. Sie wird nicht nach
`main` gemergt. Xcode Cloud baut sie direkt aus `study/chrono-neu`.

Weitere Unterlagen:

- `docs/study/phase0-analyse.md`: Ausgangslage und Vorschläge
- `docs/study/uhr-inventar.md`: alle `DateTime.now()`-Stellen und die
  erlaubte Liste für den Prüftest
- `docs/study/abschlussbericht.md`: Stand aller Teile, offene Punkte, Risiken
- `docs/study/handoff.md`: Übergabe zwischen den Arbeitssitzungen

## Was die Studienversion ändert

| Teil | ID | Änderung |
| --- | --- | --- |
| 1 | R01a | Monatswechsel fest: Monatsname öffnet die Monatsauswahl, Nachbarmonate stehen am Griff (A + D). Variante C und der Variantenschalter sind entfernt. |
| 2 | R00b | Zentrale Uhr `AppClock` mit Studienzeit. Alles, was „heute“, „jetzt“ oder „vergangen“ bedeutet, folgt der Studienzeit. |
| 3 | R12 | Live Activities (Stundenplan und Ablaufplan) folgen der Studienzeit. |
| 4 | R13 | Anzeige „Ablaufplan vorhanden“ auf Terminkarten in der Tagesliste. |

## Studienzeit setzen (für die Testleitung)

In den Einstellungen dreimal auf die Versionsnummer unten tippen; es öffnet
sich „Studienmodus“. Unter „Studienzeit“ Datum und Uhrzeit an den Rädern
wählen und „Studienzeit setzen“ tippen; die App springt sofort auf diesen Tag,
die Uhr läuft weiter und die Einstellung bleibt nach einem Neustart erhalten.
„Echte Zeit“ stellt alles zurück.

Studienzeiten mehr als 500 Tage vor dem echten Datum vermeiden: Die
Tagesliste rechnet ihre Seiten ab „heute minus 500 Tage“.

## Live Activities in der Studienversion

Unter „Live Activities“ im Menü „Studienmodus“:

- **Live Activity jetzt starten**: startet die passende Activity zur
  geltenden Zeit (Stundenplan und, unter einer Studienzeit, Ablaufplan). Eine
  weggewischte Activity erscheint dabei wieder. Unter dem Knopf steht das
  Ergebnis, zum Beispiel „Zur geltenden Zeit gibt es keine Stunde und keinen
  Termin“.
- **Alle Live Activities beenden**: beendet alle Activities. Danach startet
  die App keine neue, bis „Live Activity jetzt starten“ getippt, eine neue
  Studienzeit gesetzt oder die App neu gestartet wird.

Verhalten:

- Eine neue Studienzeit (und „Echte Zeit“) beendet alle laufenden Activities
  und startet die passenden neu.
- Countdown und Fortschritt stimmen auf dem Sperrbildschirm: Die App rechnet
  in Studienzeit und gibt dem System echte Zeitpunkte
  (echte Zeit = Studienzeit - Versatz). Das Widget zeigt die Uhrzeiten der
  Studienzeit (Feld `displayOffsetMs`).
- Ablaufplan-Activities startet die App nur unter einer Studienzeit. Mit
  echter Zeit verhält sich die App wie bisher.
- Schutz vor dem Produktions-Backend: Unter einer Studienzeit meldet die App
  keine Live-Activity-Tokens und leert die Token-Spalten ihrer eigenen
  Gerätezeile in `profile_push_devices` (`live_activity_push_token`,
  `push_to_start_token`). Studien-Activities haben eigene IDs
  (`study_timetable_<Tag>`, `study_event_<id>`), die das Backend nicht
  kennt. Server-Pushes für Live Activities ignoriert die App unter einer
  Studienzeit. Nach „Echte Zeit“ meldet sie den Push-to-Start-Token wieder.
- Einschränkung: Stundenwechsel kommen nur an, solange die App läuft oder
  beim nächsten Öffnen. Ist das Handy gesperrt, bleibt die Activity nach dem
  Ende einer Stunde auf „0:00“ stehen, bis die App wieder geöffnet wird.

Änderungen am Swift-Widget brauchen einen vollständigen Neubau der App (kein
Hot Reload).

## Rückbau nach der Hauptstudie

`AppClock` (`lib/core/time/app_clock.dart`) kann als zentrale Uhr bleiben;
ohne gespeicherten Versatz liefert sie die echte Zeit. Zu entfernen ist der
Studienanteil:

Studienmenü und Studienzeit (Teil 2):

- `lib/core/study/` (Menü, Abschnitt „Studienzeit“, Aufräumen alter Werte)
- Drei Taps auf die Version in
  `lib/features/settings/presentation/widgets/settings_footer.dart`
- `removeLegacyStudyPreferences()` und `bootstrapAppClock()` in
  `lib/main.dart`; ohne `bootstrapAppClock()` gilt immer die echte Zeit
- `lib/core/time/app_clock_rebuild_scope.dart` und sein Einsatz in
  `MaterialApp.router(builder:)` in `lib/main.dart`
- Optional: `appClockProvider`, `AppClockController`,
  `kStudyTimeOffsetPreferenceKey` in `app_clock.dart`, falls niemand mehr die
  Zeit verstellen soll

Live Activities (Teil 3):

- `lib/features/calendar/live_activity/data/live_activity_study_time.dart`
  und sein Einsatz in `ScheduleLiveActivityService` (`createOrUpdatePayload`,
  `end`): Sperre wieder auf `kind == 'timetable'` ohne Ausnahme
- `lastPushToStartToken` und `debugSupportsLiveActivities` in
  `schedule_live_activity_service.dart`
- `AppClock.isSimulated`-Abfragen in `schedule_live_activity_repository.dart`
  und in `handleFcmData` beider Coordinators
- Im Bootstrap (`schedule_live_activity_bootstrap.dart`): Beobachtung von
  `appClockProvider`, Start des Ablaufplan-Coordinators, `startNow`, `endAll`,
  `current`, `StudyLiveActivityStartResult`
- `lib/features/calendar/live_activity/presentation/study_live_activity_section.dart`
- `displayOffsetMs` in
  `ios/ChronoWidgetExtension/ChronoWidgetExtensionLiveActivity.swift`
  (Feld in `ContentState`, Parameter von `formatTime` und der Views)
- Tests: `test/features/calendar/live_activity/live_activity_study_time_test.dart`,
  `study_live_activity_bootstrap_test.dart`,
  `study_live_activity_section_test.dart`, `fake_live_activities.dart`

Die Umstellung von Resolvern, Coordinators und Schedulern auf
`AppClock.now()` und `AppClock.toRealTime()` kann bleiben; ohne Versatz ist
sie wirkungslos.

Tests und Doku für Teil 2: `test/core/study/`,
`test/core/time/app_clock_test.dart`,
`test/features/calendar/study_time_now_markers_test.dart`. Der Prüftest
`test/core/time/datetime_now_guard_test.dart` mit `docs/study/uhr-inventar.md`
kann als Schutz gegen neue `DateTime.now()`-Stellen bleiben.

Teil 1 und Teil 4 sind Produktänderungen, kein Studiengerüst. Ob sie
bleiben, ist eine Produktentscheidung.

Backend: Für die Studie wurde am Backend nichts geändert. Es gibt nichts
zurückzubauen. Nach der Studie meldet die App mit echter Zeit ihre Tokens
wieder von selbst.
