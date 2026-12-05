# Übergabe: Studienversion „Chrono neu“ – offener Rest des Auftrags

**Nachtrag 05.12.2026 (zweite Sitzung):** Teil 3 (R12), `docs/study/README.md`
und `docs/study/abschlussbericht.md` sind erledigt. Aktueller Stand, offene
Punkte und Risiken stehen im Abschlussbericht. Der Rest dieser Datei ist der
Stand vor der zweiten Sitzung.

Stand: 05.12.2026. Überarbeitete Fassung des Auftrags vom 05.12.2026
(Alexander Ottmann). Erledigte Teile sind nur noch kurz zusammengefasst;
**offen ist Teil 3 (R12) und der Abschlussbericht**. Wer weitermacht, liest
zuerst diese Datei, dann `docs/study/phase0-analyse.md` und
`docs/study/uhr-inventar.md`.

## Termine

- **Mi 09.12.2026, 14:20:** Testsitzung. Teil 1, Teil 4 und die App-Seite von
  Teil 2 müssen auf dem Testhandy laufen (sind fertig, siehe unten; auf einem
  Gerät noch nicht geprüft).
- **Sa 12.12.2026:** Version wird eingefroren.
- **14.–16.12.2026:** Hauptstudie.

## Regeln (unverändert aus dem Auftrag)

- **Nur auf `study/chrono-neu` arbeiten.** Nichts auf `main` oder `release`
  committen, nichts nach `main` mergen.
- `AGENTS.md` gilt: Conventional Commits, nur eigene Änderungen committen,
  kein `git add -A`, kein Force-Push, Hot Reload prüfen.
- Ein Commit pro Teil oder sinnvollem Schritt, mit ID, z. B.
  `feat(study): live activities follow study time (R12)`.
- **Produktion darf sich nicht ändern.** Echte Nutzer, echte Daten und das
  Verhalten des Supabase-Backends für alle anderen bleiben unberührt.
- **Backend: erst Plan, dann Freigabe.** Vor jeder Änderung an Supabase
  (Migration, Edge Function, Secret, Deployment) Alexander den Plan zeigen
  und auf sein ausdrückliches OK warten. Nichts selbst deployen.
- Keine Messlogik, kein Tracking, keine Analytics.
- Texte in der App: Deutsch, Sentence case, keine Ausrufezeichen.
- Im Zweifel fragen statt raten, vor allem bei Teil 3.

## Stand der Branches

| Commit | Inhalt |
| --- | --- |
| `4a3b7ee` | Phase 0: `docs/study/phase0-analyse.md`, `docs/study/uhr-inventar.md` |
| `2d8e57c` | Teil 1 (R01a): Monatswechsel fest A + D, Variante C gelöscht |
| `f52e908` | Teil 4 (R13): Anzeige „Ablaufplan vorhanden“ |
| `78149d5` | Teil 2 (R00b): zentrale Uhr und Studienzeit |

`study/chrono-neu` und `claude/great-allen-uqj0wd` stehen auf demselben Stand
(dieser Commit). Gepusht wurde nur per Fast-Forward. `main` wurde bewusst
nicht in `study/chrono-neu` gemergt (Regel oben).

## Arbeitsumgebung

- Flutter 3.41.5, Dart 3.11.3.
- Tests immer mit deutscher Zeitzone: `TZ=Europe/Berlin flutter test`
  (390 Tests grün). In UTC schlägt der schon vorher vorhandene Test
  „localCalendarDaysBetween differs from Duration.inDays after DST“ in
  `test/core/time/app_date_time_test.dart` fehl; die Sommerzeit-Tests der Uhr
  werden dort übersprungen.
- `flutter analyze`: keine Befunde.
- Kein Gerät und kein Simulator in der bisherigen Umgebung: Hot Reload und
  Sichtprüfung auf dem Testhandy fehlen noch.

## Erledigt (kurz)

### Teil 1 – Monatswechsel A + D (R01a)
Schalter `StudyFeature.nav` und `lib/core/study/study_variants.dart` entfernt,
Variante C (`calendar_handle_pills.dart`, Test) gelöscht. Alte Werte
`study_variant_*` werden beim Start entfernt (`study_preferences.dart`), ohne
Fehler. Studienmodus-Menü (drei Taps auf die Version) bleibt.

### Teil 4 – Anzeige „Ablaufplan vorhanden“ (R13)
Eigenes Widget `.../event_list/cards/widgets/event_schedule_indicator.dart`
(Symbol, 15 dp, Abstand, Farbe, Semantics an einer Stelle). Eine gebündelte
PowerSync-Abfrage (`eventIdsWithSchedulesProvider`, `SELECT DISTINCT
event_id`), nur in der Tagesliste (`DayPage`).
**Abweichung, bitte von Alexander bestätigen lassen:** `onSurfaceVariant` ist in
diesem Theme reines Schwarz/Weiß und erreicht auf der blauen Standardkarte
im Hellmodus nur etwa 2,7:1. Die Anzeige nimmt deshalb die Schriftfarbe der
Karte, so weit gedämpft, dass mindestens 3:1 bleibt (getestet für alle
Kartenfarben).

### Teil 2 – Zentrale Uhr (R00b), App-Seite
- `lib/core/time/app_clock.dart`: `AppClock.now()`, `realNow()`,
  `toRealTime()`, `toAppTime()`, `appClockProvider`, `bootstrapAppClock()`
  (vor `runApp`). Versatz in UTC, gespeichert unter `study_time_offset_ms`.
- `AppDateTime`-Standardwerte lesen die Uhr; alle Fachzeit-Stellen „Teil 2“
  aus dem Inventar sind umgestellt.
- `AppClockRebuildScope` (in `MaterialApp.router(builder:)`) baut bei neuer
  Studienzeit alles neu auf; Tagesauswahl springt auf den neuen heutigen Tag.
- Menü „Studienmodus“: Abschnitt „Studienzeit“ (laufende App-Zeit, Räder für
  Datum und Uhrzeit, „Studienzeit setzen“, „Echte Zeit“):
  `lib/core/study/study_time_section.dart`.
- Prüftest `test/core/time/datetime_now_guard_test.dart` liest die erlaubte
  Liste aus `docs/study/uhr-inventar.md` und schlägt bei neuen
  `DateTime.now()` an (geprüft).
- Home-Widget folgt über die Standardwerte der Studienzeit; die
  Mitternachts-Aktualisierung bleibt echte Zeit (nicht Teil des Auftrags).

**Für die Testleitung (Text für den Abschlussbericht):** In den Einstellungen
dreimal auf die Versionsnummer unten tippen; es öffnet sich „Studienmodus“.
Unter „Studienzeit“ Datum und Uhrzeit an den Rädern wählen und „Studienzeit
setzen“ tippen; die App springt sofort auf diesen Tag, die Uhr läuft weiter
und die Einstellung bleibt nach einem Neustart erhalten. „Echte Zeit“ stellt
alles zurück.

## Offen: Teil 3 – Live Activities mit Studienzeit (R12)

Ausgangslage aus Phase 0 (Details in `phase0-analyse.md`): Stundenplan-
Activities starten nur lokal aus der App. Ablaufplan-Activities starten in
diesem Build nie (Bootstrap startet nur den Stundenplan-Coordinator, und
`createOrUpdatePayload` lässt nur `kind == 'timetable'` durch). Das
Produktions-Backend kann laufende Stundenplan-Activities des Testgeräts über
den gespeicherten Push-Token mit echter Zeit überschreiben oder beenden.

### Soll (App-Seite, ohne Backend)
1. **Resolver, Coordinator, Scheduler auf die Uhr umstellen** (`DateTime.now()`
   durch `AppClock.now()` ersetzen) und die vorübergehenden Einträge
   („Vorübergehend: wird in Teil 3 umgestellt“) aus der erlaubten Liste in
   `docs/study/uhr-inventar.md` entfernen:
   - `lib/features/calendar/live_activity/data/schedule_live_activity_local_scheduler.dart` (2)
   - `lib/features/calendar/live_activity/data/schedule_segment_timer_scheduler.dart` (1)
   - `lib/features/calendar/live_activity/domain/schedule_live_activity_resolver.dart` (3)
   - `lib/features/calendar/live_activity/presentation/schedule_live_activity_coordinator.dart` (3)
   - `lib/features/calendar/timetable_live_activity/data/timetable_live_activity_local_scheduler.dart` (1)
   - `lib/features/calendar/timetable_live_activity/domain/timetable_live_activity_resolver.dart` (1)
   - `lib/features/calendar/timetable_live_activity/presentation/timetable_live_activity_coordinator.dart` (2)
2. **An der Übergabe an das System in echte Zeit umrechnen**
   (`AppClock.toRealTime`, echte Zeit = Studienzeit − Versatz), an einer
   Stelle: `createOrUpdatePayload` in
   `.../live_activity/data/schedule_live_activity_service.dart` (Stundenplan
   über `.../timetable_live_activity/data/timetable_live_activity_service.dart`
   prüfen). Betroffene Felder: `segmentStartMs`, `segmentEndMs`,
   `activityStartMs`, `dayEndMs`, Start/Ende in `segmentsJson`. Ebenso die
   Zeitpunkte der lokalen Benachrichtigungen (`zonedSchedule` in beiden
   `*_local_scheduler.dart`). Timer-Dauern bleiben gleich lang (aus
   `AppClock.now()` berechnen).
3. **Angezeigte Uhrzeiten im Widget:** `ChronoWidgetExtensionLiveActivity.swift`
   formatiert die Zeitstempel selbst (`formatTime`, HH:mm). Nach der
   Umrechnung zeigte es echte Uhrzeiten. Vorschlag: Feld `displayOffsetMs` im
   Payload; Swift addiert es nur für angezeigte Uhrzeiten,
   `Text(timerInterval:)` und `ProgressView(timerInterval:)` bleiben auf
   echten Zeitstempeln. Native Änderung: vollständiger Neubau nötig, in Xcode
   prüfen (in der bisherigen Umgebung nicht kompilierbar).
4. **Ablaufplan-Activities** (Termin mit Ablaufplan) starten: Schedule-
   Coordinator im Bootstrap (`schedule_live_activity_bootstrap.dart`) starten
   und die Sperre `kind != 'timetable'` öffnen. Vorschlag: nur solange eine
   Studienzeit gesetzt ist, damit sich für echte Nutzer nichts ändert. **Mit
   Alexander klären.**
5. **Bei neuer Studienzeit** laufende Activities beenden (`endAll`) und die
   Coordinators neu starten (im Bootstrap `appClockProvider` beobachten).
6. **Menü „Studienmodus“:** Knöpfe „Live Activity jetzt starten“ und „Alle Live
   Activities beenden“ (unter „Studienzeit“ in `study_mode_sheet.dart`).
7. **Schutz vor Überschreiben durch das Backend, App-seitig:** solange eine
   Studienzeit gilt, keine Live-Activity-Push-Tokens synchronisieren
   (`syncLiveActivityPushToken`, `syncPushToStartToken` in
   `schedule_live_activity_repository.dart`) und vorhandene löschen
   (`clearLiveActivityTokens()` existiert, wird nicht genutzt). Das schreibt
   nur die eigene Gerätezeile in `profile_push_devices`. **Vor dem Einbau
   Alexander fragen, ob das als App-Verhalten genügt.**
8. Tests: Umrechnung im Payload (mit `AppClock.debugOverride`), Resolver mit
   Studienzeit, Ende und Neustart bei neuer Studienzeit; Prüftest muss ohne
   die vorübergehenden Einträge grün sein.

### Backend (nur nach ausdrücklicher Freigabe durch Alexander)
Plan steht in `phase0-analyse.md` (Abschnitt Vorschlag für Teil 3):
Testgerät vor Überschreiben mit echter Zeit schützen (z. B. Tabelle
`study_devices`, nur falls die App-Seite nicht reicht), eigenes Secret oder
Login eines Testkontos, **nie** der Service-Role-Key in der App, Migrationen
`…_study_…` mit Rückbau-Skript, Testprojekt oder Produktion klären. Nichts
deployen.

### Akzeptanz Teil 3 (aus dem Auftrag)
- Stundenplan- und Ablaufplan-Activities folgen der Studienzeit; Fortschritt
  und Restzeit stimmen auf dem Sperrbildschirm.
- Neue Studienzeit beendet laufende Activities und startet passende neu.
- Die beiden Knöpfe im Menü funktionieren.
- Echte Nutzer merken nichts.

## Offen: `docs/study/README.md`
Anlegen. Inhalt: was die Studienversion ändert, wie man die Studienzeit
setzt, und **wie der Studiencode nach der Hauptstudie wieder entfernt wird**:
`lib/core/study/`, `lib/core/time/app_clock_rebuild_scope.dart`, Abschnitt
„Studienzeit“, `bootstrapAppClock()` in `main.dart`, Live-Activity-Teile aus
Teil 3, gegebenenfalls Backend-Rückbau. `AppClock` selbst kann als zentrale
Uhr bleiben.

## Offen: Abschlussbericht an Alexander
Je Teil die Änderungen mit Commits (Tabelle oben), die drei Sätze für die
Testleitung (oben), Backend-Änderungen bzw. ausstehende Freigaben, Rückbau
des Studiencodes, offene Punkte und Risiken für den 09.12.

## Fragen an Alexander
1. Farbe der Ablaufplan-Anzeige: Abweichung von `onSurfaceVariant` (Kontrast)
   in Ordnung?
2. Ablaufplan-Activities nur bei gesetzter Studienzeit starten?
3. Reicht der App-seitige Schutz (Tokens zurückhalten/löschen), oder soll das
   Backend geändert werden? Testprojekt oder Produktion?
4. War auf dem Testhandy früher die Produktions-App mit demselben Konto
   installiert (alte Tokens im Backend)?
5. `main` ist seit dem Abzweig weitergelaufen und wurde nicht übernommen. So
   lassen?

## Risiken für den 09.12.
- Noch nicht auf dem Testhandy geprüft (kein Gerät in der bisherigen
  Umgebung). Vor der Sitzung einmal bauen, Studienzeit „Sa 11.07.2026, 12:30“
  setzen und Kalender, Tagesliste, Wochenraster und Ablaufplan ansehen.
- Bis Teil 3 laufen Live Activities mit echter Zeit, auch wenn eine
  Studienzeit gesetzt ist. Für die Sitzung am 09.12. Live Activities nicht
  testen oder vorher Teil 3 fertigstellen.
- Die Tagesliste rechnet ihre Seiten ab „heute minus 500 Tage“ beim Öffnen;
  Studienzeiten mehr als 500 Tage vor dem echten Datum vermeiden.
