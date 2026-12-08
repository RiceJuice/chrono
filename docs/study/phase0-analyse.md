# Phase 0: Analyse für den Umbau der Studienversion „Chrono neu“

Stand: 05.12.2026. Analysiert auf `study/chrono-neu` bei Commit `1363b16`.
Grundlage ist der Arbeitsauftrag vom 05.12.2026 (Teile 1 bis 4).

## 1. Variantenschalter `nav`

Definiert in `lib/core/study/study_variants.dart` (`StudyFeature.nav`,
`StudyNavVariant`, `StudyVariantsController`, `studyVariantProvider`).
Gespeichert in SharedPreferences unter `study_variant_nav`. Das Menü
„Studienmodus“ (`lib/core/study/study_mode_sheet.dart`) öffnet sich mit drei
Taps auf die Version im Einstellungs-Footer (`settings_footer.dart`).

Der Schalter wird an genau zwei Stellen gelesen:

| Stelle | Wirkung |
| --- | --- |
| `calendar_header.dart:141` | Titel mit Monatsmenü (A) ja oder nein; Griffzeile als Striche (C), Nachbarmonate (D) oder bisheriger Griff |
| `calendar_page.dart:584` | Blendet die Monats- und Jahresauswahl von A ein |

Code, der nur zu Variante C (`handle_pills`, Strich-Karussell) gehört:

- `lib/features/calendar/presentation/widgets/calendar_header/study/calendar_handle_pills.dart`
  (Widget `CalendarHandlePills`, `_StrokesPainter`, Maße, Deckkraft, Animation)
- `calendar_month_navigation.dart`: `calendarPageIndex` (nur für das Karussell)
- `calendar_header.dart`: Import und Zweig `hasHandlePills` mit `CalendarHandlePills`
- `study_variants.dart`: Wert `handlePills`, `hasHandlePills`, Menüeintrag „C: Striche neben dem Griff“
- Test `test/features/calendar/header/handle_pills_test.dart` und die C-Fälle in `test/core/study/study_mode_test.dart`

Von C eingeführt, aber von D weiter genutzt (bleibt):

- `CalendarHandlePill` in `calendar_handle.dart` (der Strich des Griffs mit
  Press-Animation). Wird in `CalendarHandleGrip` umbenannt, damit kein Name
  mehr an C erinnert.
- `_navigateByPills` in `calendar_header.dart` (Wechsel um eine Seite, auch von
  D benutzt). Wird in `_navigateByOffset` umbenannt.
- `calendarPageStart`, `isCalendarPageInRange`, `calendarSwipeTargetDay`,
  `isoWeekNumber` in `calendar_month_navigation.dart`.

Nur von „bisher“ genutzt: `CalendarHandle` (einfacher Griff). Entfällt, weil D
den Griff selbst zeichnet.

Weitere Treffer von `grep -ri pill` im Kalender gehören nicht zu C:
`calendar_day_marker_pill.dart` (Tagesmarkierung im Raster), `AppRadius.pill`
(Eckenradius) und Kommentare zu den Marker-Pillen.

## 2. Inventar der `DateTime.now()`-Aufrufe

Siehe `docs/study/uhr-inventar.md`: 76 Aufrufe in 40 Dateien, davon 33 Fachzeit
(17 Dateien) und 43 Echtzeit (24 Dateien). Dazu kommen indirekte Zeitquellen,
die ebenfalls umgestellt werden: die Standardwerte von `AppDateTime`, die
Heute-Markierung von `TableCalendar` (Parameter `currentDay` fehlt bisher) und
zwei Datumsauswahlen.

## 3. Wie Live Activities in diesem Build starten

### Stundenplan

App:

- `ScheduleLiveActivityBootstrap` startet nach Anmeldung und Profilprüfung nur
  den `TimetableLiveActivityCoordinator`.
- Der Coordinator berechnet den Tagesplan lokal (`TimetableLiveActivityResolver`)
  und startet, aktualisiert und beendet die Activity über `createOrUpdate` und
  `end` des Plugins `live_activities` (ActivityKit). Lokal starten kann iOS
  eine Activity nur, solange die App im Vordergrund ist.
- Auslöser: App-Start, Rückkehr in die App (`resumed` → `refreshNow`),
  Änderungen in PowerSync, Filteränderungen und In-App-Timer an den
  Stundengrenzen (`ScheduleSegmentTimerScheduler`, nur solange der Prozess
  läuft).
- Die lokalen Benachrichtigungen (`TimetableLiveActivityLocalScheduler`) sind
  auf iOS stumm. Sie lösen nur beim Antippen etwas aus und spielen damit für
  den Start praktisch keine Rolle.
- Das Plugin meldet den Update-Token jeder lokal gestarteten Activity; die App
  schreibt ihn nach `profile_push_devices.live_activity_push_token`, den
  Push-to-Start-Token nach `push_to_start_token`.

Backend:

- Code im Studien-Branch: pg_cron-Jobs in `live_activity_jobs` rufen die Edge
  Function `live-activity` auf. Sie verarbeitet nur `kind = timetable`
  (sonst `lessons_only`) und sendet über FCM an APNs: Start per
  Push-to-Start-Token, Update und Ende per `live_activity_push_token`.
- Produktion: Laut `main` ist seit dem 03./04.12.2026 ein anderer Stand
  ausgerollt (Minuten-Takt statt `live_activity_jobs`, die Tabelle wird
  gelöscht; Edge Function `live-activity` mit `mode: tick`). Ich konnte das
  Projekt aus dieser Sitzung nicht abfragen (Supabase-Zugang nicht verbunden).
  Die Commits „align migration with applied version“ sprechen dafür, dass
  dieser Stand angewendet ist. In diesem Stand bekommt ein Gerät ohne
  `live_activity_push_start` (die Studien-App setzt das Feld nicht) keinen
  Push-to-Start, aber Updates und das Ende über `live_activity_push_token`.

Folge: In beiden Backend-Ständen kann das Backend eine lokal gestartete
Stundenplan-Activity des Testgeräts an echten Stundengrenzen mit dem echten
Tagesplan überschreiben oder beenden, sobald das Testkonto eine Klasse mit
Unterricht am echten Tag hat. Mit dem älteren Stand wäre zusätzlich ein
Push-to-Start mit echtem Inhalt möglich.

### Ablaufplan (Termin)

App:

- `ScheduleLiveActivityCoordinator` existiert, wird aber nirgends gestartet:
  Der Bootstrap startet nur den Stundenplan, `ScheduleLiveActivityCoordinator.instance`
  wird nie gesetzt.
- Zusätzlich verwirft `ScheduleLiveActivityService.createOrUpdatePayload` jede
  Payload ohne `kind = timetable`. Ablaufplan-Snapshots haben kein `kind`.
- Ergebnis: In diesem Build startet die App keine Ablaufplan-Activity.
- Die Widget-Extension kann Ablaufplan-Activities darstellen (`readKind`,
  Standardwert `schedule`).

Backend:

- Studien-Branch: `lessons_only`, also nichts.
- Produktion (Stand `main`): Ablaufplan-Activities nur per Push-to-Start an
  Geräte mit `live_activity_push_start = true` und Updates an Tokens in
  `live_activity_tokens`. Die Studien-App liefert beides nicht. Ausnahme: Lief
  auf dem Testhandy vorher die Produktions-App, kann die Gerätezeile noch
  `live_activity_push_start = true` und einen Push-to-Start-Token haben.

### Stale- und Dismissal-Zeitpunkte

Die App setzt kein `staleIn`; `end` beendet sofort. Es gibt in diesem Build
keine Stale- oder Dismissal-Zeitpunkte, die umgerechnet werden müssten.

### Angezeigte Uhrzeiten im Widget

Countdown (`Text(timerInterval:)`) und Fortschritt (`ProgressView(timerInterval:)`)
rechnet iOS mit der echten Zeit. Das Widget zeigt aber auch Uhrzeiten an
(`formatTime`, z. B. Beginn und Ende). Rechnet man nur die Zeitpunkte um,
stünden dort echte statt simulierte Uhrzeiten.

## 4. Vorschlag für Teil 3

App (ohne Freigabe umsetzbar):

1. Coordinator und Resolver lesen `AppClock.now()`. Snapshots werden in
   Studienzeit berechnet.
2. An genau einer Stelle (`ScheduleLiveActivityService.createOrUpdatePayload`,
   durch die Stundenplan und Ablaufplan laufen) werden alle Zeitpunkte der
   Payload in echte Zeit umgerechnet: `segmentStartMs`, `segmentEndMs`,
   `activityStartMs`, `dayEndMs` und `startMs`/`endMs` in `segmentsJson`.
   Lokale Benachrichtigungen werden ebenfalls in echter Zeit geplant;
   Timer-Dauern sind in beiden Zeiten gleich.
3. Die Payload bekommt zusätzlich `displayOffsetMs` (den Versatz). Die
   Widget-Extension addiert ihn nur für angezeigte Uhrzeiten. Fehlt der Wert,
   ist alles wie bisher. Das ist eine kleine Änderung an
   `ChronoWidgetExtensionLiveActivity.swift` und braucht einen vollständigen
   Neubau der App, keinen Hot Reload.
4. Ablaufplan-Activities: Nur solange eine Studienzeit gesetzt ist, startet die
   App zusätzlich den `ScheduleLiveActivityCoordinator` und lässt
   Ablaufplan-Payloads durch. Mit „Echte Zeit“ ist alles wie bisher.
5. Beim Ändern der Studienzeit werden alle Activities beendet und passend neu
   gestartet. Im Menü „Studienmodus“: „Live Activity jetzt starten“ und
   „Alle Live Activities beenden“.

Schutz vor dem Backend (Pflichtpunkt), Vorschlag ohne Backend-Änderung:

6. Solange eine Studienzeit gesetzt ist, meldet die App keine
   Live-Activity-Tokens und leert beim Setzen der Studienzeit die beiden
   Token-Spalten ihrer eigenen Gerätezeile (`live_activity_push_token`,
   `push_to_start_token`). Ohne Token kann keiner der beiden Backend-Stände die
   Activities des Testgeräts starten, aktualisieren oder beenden. Backend-Code,
   Schema und alle anderen Geräte bleiben unverändert. Mit „Echte Zeit“ meldet
   die App ihre Tokens wieder wie bisher (spätestens beim nächsten Start einer
   Activity bzw. der App).

Backend (nur nach Freigabe, nach meiner Analyse nicht nötig):

7. Push-to-Start über das Backend ist nicht nötig, weil die Testleitung die
   Activity in der App im Vordergrund startet. Ein Studienpfad in der Edge
   Function (`study-live-activity`) entfällt deshalb.
8. Falls Alexander den Schutz zusätzlich im Backend haben möchte: Tabelle
   `study_devices` (Geräte-ID, Ablaufdatum) per Migration
   `…_study_devices.sql` mit Rücknahme-Skript, und die Edge Function
   `live-activity` überspringt diese Geräte beim Versand. Das erfordert eine
   Migration und ein Deployment im Produktionsprojekt und wird erst nach
   ausdrücklichem OK gebaut.

## 5. Offene Fragen

- Testprojekt: Die App ist fest auf das Produktionsprojekt
  `chrbvfaknykaycwumuba` eingestellt (`lib/main.dart`). Ein Testprojekt ist im
  Repository nicht konfiguriert. Der Test läuft also mit einem Testkonto gegen
  Produktion, sofern es kein separates Projekt gibt.
- Reicht der App-seitige Schutz (Punkt 6), oder soll zusätzlich Punkt 8 gebaut
  werden?
- Lief auf dem Testhandy vorher die Produktions-App? Dann empfiehlt sich vor
  der Sitzung eine Neuinstallation der Studien-App oder einmal die Studienzeit
  setzen, damit die Tokens der Gerätezeile geleert sind.
- `AGENTS.md` verlangt, am ersten Arbeitstag `main` in den Arbeitsbranch zu
  holen. `main` hat 35 Commits, die nicht im Studien-Branch sind (u. a.
  Stimmgabel, neue Live-Activity-Logik mit nativer Token-Meldung). Ich habe
  `main` bewusst nicht eingemischt, weil die Studienversion stabil bleiben und
  am 12.12. eingefroren werden soll. Bitte entscheiden, ob das so bleiben soll.
