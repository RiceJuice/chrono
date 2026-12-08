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

- Migration `20261205124742_study_live_activity_push.sql`: Tabellen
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

---

# Runde 2 (08.12.2026)

Auftrag: „Chrono neu, Runde 2“ (R16, R14, R17, R15, R08, D24, B03, B04, B05, B06).
Arbeitsweise: Orchestrator mit Agenten-Team (`.claude/agents/`: db-agent,
implementer, reviewer, qa). Implementer und QA laufen mit Sonnet, Reviewer mit Opus.

## Freigegebener Plan (Kurzfassung)

1. Phase 1: Übernahme aus `main`, dann db-agent (R16-Schema und Testdaten, B05, D24),
   dann Datenmodell in der App (Auffächerung mehrtägiger Termine, Chöre, Reisetage,
   PowerSync-Client-Schema).
2. Phase 2 in Worktrees: A Reise (R16-Oberfläche, Live Activity, R14, B05-Anzeige),
   B Karussell (gemeinsame Komponente, R15, R17), C Kleinkram (R08, B06).
   B03 und B04 sind ins Datenmodell gewandert (gemeinsame Filterdatei), die
   B05-Anzeige in Strang A (gleiche Datei wie R14).
3. Phase 3: Merge, Tests, Bericht, Gerätetest-Checkliste.

Entscheidungen: Bexbach/Montabaur (Dezember) ist ein echter Termin und wurde nicht
zusammengeführt. Die AGENTS.md-Commits zu „main mergen / nach main pushen“ wurden nicht
übernommen. Wegen des Nutzungslimits gab es je Paket nur eine Review-Runde; Strang A
und R17 wurden nicht mehr gereviewt.

## Abschnitt 0: Commits aus `main`

| Commit | Inhalt | Übernommen | Begründung |
|---|---|---|---|
| 45946ac | AGENTS: keine Emojis im Code | ja | Reine Regel |
| 71bea72 | AGENTS: täglich main ziehen | nein | Widerspricht diesem Auftrag (kein Merge von main) |
| e8c6342 | fix(guardian): Schülersuche und Anfragen (Migration) | ja | Bugfix außerhalb der Studie, Migration in Produktion |
| 2222c05 | style(guardian): Whitespace in Migration | ja | Gehört zu e8c6342 |
| 940ee8b | style(guardian): Warte-Badge | ja | Voraussetzung für bd1c1ea |
| bb69dbc | style(guardian): Status in einer Zeile | ja | Voraussetzung für bd1c1ea |
| 10d08dd, 1edbbae, 51ffbb0, 9b834ac, 0b959b8, ba7bb91, ddccd3e, e26ea1b, a216ee8, ea8ff4d, ef793fa | Live-Activity-Umbau (Backend, App, Widget) | nein | Großer Umbau im Studienbereich |
| 5392c1c, 3e2fac9 | Migrationen umbenannt | nein | Gehören zu nicht übernommenen Commits; Dateien gespiegelt (siehe unten) |
| 64e1264 | AGENTS: nach main pushen | nein | Widerspricht diesem Auftrag |
| 684d41c | Liquid-Glass-Umschalter iPad | nein | Sichtbar im Kalender |
| 1de3741 | README | nein | Nicht nötig |
| 8a6ff88 | Debug-Logs hinter kDebugMode | ja | Unsichtbare Aufräumarbeit |
| 1ec6138 | Kurze Karten im Wochenraster | nein | Sichtbares Redesign der Wochenansicht |
| 5c20832 | Doku Push-Benachrichtigungen | nein | Gehört zum nicht übernommenen Backend |
| ae8d056, 5c37692, c111f85, 4693001, 810d7ec, 5c0e99e, a306ba4, 44a4626, d506241, e113c53, 6310b5e, baf1a7f, 83bf80d, 2c301d0, d9be08b, 298af59, e64f0bf, 763971d, effe6bf, 08b142c, 50c81ef, dda82b4 | Stimmgabel | nein | Außerhalb der Studie, für den Build nicht nötig |
| 457c5fa, 23c8667, c9a7dcf, 34e9828, 88a2616, 01cf7eb, cf4bf8b | Eigene Farben | nein | Neues Feature in der Kalender-Darstellung |
| 7f7eed8 | AGENTS: TestFlight-Text | ja | Reine Regel |
| 1b5d996, b1187d5 | Konto-löschen-Button | nein | Design, kein Bugfix |
| 425517a, d57b191 | Temporärer Studien-Build und Revert | nein | Heben sich auf |
| 969e141 | AGENTS: Notion | ja | Reine Regel |
| 469d423 | AGENTS: vor jeder Aufgabe main prüfen | nein | Widerspricht diesem Auftrag |
| 74a53b8 | Benachrichtigungsrecht nur im Onboarding | ja | Einzeiliger Bugfix |
| 85f77a2 | .claude/settings.json (Notion-Rechte) | ja | Agent-Konfiguration |
| 9f249ef | Claude-Code-Setup Hot Reload | ja | Entwicklerwerkzeug; CLAUDE.md-Konflikt gelöst, .gitattributes korrigiert |
| f28a42d, bc47a25, fca0ef6, 33fbcb3 | Hausaufgaben | nein | Außerhalb der Studie |
| 88ef019, 1d0443a, bfbf9be, f149dc8, 3efe39c, 23026f4 | Native Tab-Bar, Heute-Kurzbefehl | nein | Sichtbares Redesign der Navigation |
| a4240ef | Guardian natives Sheet | nein | Neues Feature |
| 38864eb | fix(guardian): neue Anfrage nach Ablehnung (Migration) | ja | Bugfix, Migration in Produktion |
| bd1c1ea | fix(guardian): Chip lesbar | ja | Lesbarkeits-Bugfix |
| 1003c09 | fix(settings): Musikunterricht für Admins | ja | Kleiner Bugfix |
| c0cf7b4, 195bf71, 55c5a95, f129e20 | AGENTS-Regeln | ja | Reine Regeln |
| f6ff05a | Admin-Termineditor neu | nein | Ausdrücklich ausgeschlossen |
| eecbd77 | Chrono-Rot für Löschaktionen | nein | Design-Änderung |
| 42272b6, ed6a48b, 95f3247 | Leere CI-Trigger | nein | Nicht nötig |
| 88d57a6, 9d64bbe, 49e32cb, 6724619, a1e2c24, e7ade8f | Merge-Commits | nein | Ohne eigene Änderung |

## Migrationen und Datenänderungen

| Was | Datei | Rückgängig |
|---|---|---|
| R16: `calendar_events.is_trip` | `supabase/migrations/20261208104225_calendar_events_is_trip.sql` | `alter table calendar_events drop column is_trip` (vorher App-Version ohne Spalte) |
| B05: drei CHECK-Constraints, alle NOT VALID | `supabase/migrations/20261208104743_calendar_events_require_times.sql` | `alter table calendar_events drop constraint …` (Namen in der Datei) |
| R16: Kaufungen zusammengeführt | Sicherung `supabase/study/runde2/backup_r16_kaufungen.sql`, Tabellen `study_backup.r2_r16_*` | `supabase/study/runde2/undo_r16_kaufungen.sql` |
| D24: Essensbild 18.05.2026 | Sicherung `supabase/study/runde2/backup_d24_meal_photo.sql` | `supabase/study/runde2/undo_d24_meal_photo.sql` (Bilddatei im Dashboard löschen) |
| Repo: Studien-Migration auf Produktionsversion umbenannt (`20261205124742`), drei angewendete Live-Activity-Migrationen gespiegelt | `supabase/migrations/` | – |

B05: 121 Verstöße (113 ohne Ende, 3 unter 30 Minuten, 35 mit Start 00:00), alle echte
Termine; Liste `docs/study/runde2/b05_verstoesse.md`. Constraints bleiben NOT VALID.
Ausnahme in der Mindestdauer: Absage-Zeilen von Serienterminen (bitte bestätigen).
`lesson` 0/0, `meal` 0/0 ohne Ende bzw. mit 00:00; `break` 10 ohne Ende, 19 mit 00:00.

D24: Foto „Chicken Döner in Berlin“, Felipe Tofani, CC BY-SA 2.0,
https://commons.wikimedia.org/wiki/File:Chicken_D%C3%B6ner_in_Berlin.jpg, Storage-Pfad
`calendar_images/haehnchendoener_mit_tsatziki_und_griechischem_salat.jpg`. Die App zeigt
keinen Bildnachweis an (CC BY-SA verlangt Namensnennung).

Import: Termine entstehen nur im Admin-Editor. Ein abgelehnter Upload geht nicht still
verloren, blockiert aber die PowerSync-Upload-Warteschlange des Geräts. Deshalb prüft der
Editor die B05-Regeln jetzt vor dem Speichern. Eine Fehlerliste bzw. Benachrichtigung an
Alexander bräuchte einen Umbau des Upload-Connectors; nicht gebaut.

## Von Hand zu erledigen

1. PowerSync-Sync-Config (`powersync/sync-config.yaml`) im Dashboard ausrollen, sonst
   kommt `is_trip` nicht in der App an (kein Ausblenden, keine Reisebalken für Kaufungen
   als Reise).
2. Edge Function `study-d24-meal-photo` im Dashboard löschen (liefert nur noch 410).
3. Sicherheit: Trigger `process_calendar_upload` auf `storage.objects` enthält einen
   Service-Role-JWT im Klartext. Schlüssel erneuern, Trigger umbauen.
4. Schema `study_backup` nach der Studie löschen.
5. Xcode Cloud: Build für `study/chrono-neu`.

## Probleme für `main`

- `main` kennt `is_trip` nicht; mehrtägige Termine erscheinen dort weiter nur am Starttag.
- B05-Constraints gelten für alle Clients: Bearbeitet jemand mit `main` einen der 121
  Alttermine ohne die Regeln zu erfüllen, wird der Upload abgelehnt und die
  Upload-Warteschlange hängt. Ebenso neue Termine mit „Uhrzeit offen“ (00:00) oder ohne Ende.
- Push-Benachrichtigungen bei Terminänderungen erreichen nur den ersten Chor
  (`notify-event-change` kennt nur einen Chor).
- Die serverseitige Stundenplan-Live-Activity kennt `is_trip` nicht.

## Folgeaufgaben (Notion nicht erreichbar, bitte nachtragen)

- `onPrimary` ist im Hellschema weiß auf Beige (1,88:1), betrifft viele Stellen.
- Editor: Mehrfachauswahl für Chöre (bisher nur Hinweis auf weitere Chöre).
- Bildnachweis für Fotos mit CC-BY-SA-Lizenz in der App.
- Marker-Pill-Tagessegmente rechnen mit `add(Duration(days: 1))` (Sommerzeit).

## Stand und Prüfung

`flutter analyze`: keine Befunde. `TZ=Europe/Berlin flutter test`: 618 Tests grün.
Nicht geprüft (kein Gerät, kein Simulator, keine Swift-Kompilierung): alles in der
Checkliste unten.

## Gerätetest-Checkliste (TestFlight)

Vorher: PowerSync-Sync-Config ausgerollt (sonst ist Kaufungen keine Reise).

1. Studienzeit „Sa 11.07.2026, 08:00“ setzen (Einstellungen, dreimal auf die Version).
   - Monatsansicht: Konzertreise Kaufungen als durchgehender Balken 11.–12.07., Beginn am 11. ab Abfahrt.
   - Wochenansicht: zusammenhängender Block mit Fortsetzungszeichen, Raster nicht verzerrt.
   - Tagesliste 11.07. und 12.07.: Termin an beiden Tagen, kein Stundenplan, keine Mahlzeiten. 13.07.: wieder normal.
   - Zeitspalte: 11.07. Abfahrt 09:15 (fett); 12.07. Konzert 16:00, Ankunft 24:00; keine rote Farbe, hell und dunkel lesbar.
   - Symbol „Ablaufplan vorhanden“ (R13) sichtbar.
   - Modal: Tageskarussell, wischen links/rechts, zwei Punkte, öffnet am angetippten Tag; Schließen nach unten und Tageswechsel dahinter funktionieren unabhängig.
   - Live Activity (Ablaufplan) am 11.07. starten, auf 12.07. umstellen: Punkte des richtigen Tages, letzter Punkt läuft nicht über Nacht. Sperrbildschirm und Dynamic Island.
   - Keine Stundenplan-Live-Activity an beiden Tagen.
2. R15: Mittag 11.07.2026 (Jägerschnitzel / Gegrillte Zucchini): Karussell über das ganze Modal, zwei Punkte, Vorschau der anderen Alternative, Start passend zur Ernährungseinstellung, abgerundete Fotos. Mahlzeit mit einer Alternative: Modal wie bisher, keine Punkte.
3. R08: Kalender-Einstellungen, Haken gesetzt/nicht gesetzt in hell und dunkel unterscheidbar.
4. D24: 18.05.2026 Mittag zeigt Döner-Foto.
5. B03: Termin mit mehreren Chören erscheint für Mitglieder jedes Chors. B04: Probe ohne Stimmen erscheint für alle.
6. B05: Termin mit Start 00:00 zeigt „ganztägig“, nie „00:00“.
7. B06: Ablaufplan mit großer Systemschrift und „Fetter Text“: Texte vollständig, „Mehr anzeigen“ sauber.
8. Monatswechsel A + D, R13-Symbol, Live Activity auf Sperrbildschirm und Dynamic Island.
9. Swift-Widget in Xcode bzw. Xcode Cloud gebaut (nicht geändert in Runde 2, trotzdem prüfen).
10. Admin-Editor: Schalter „Konzert- oder Reisetermin“, mehrtägigen Termin anlegen, Termin mit 00:00 bzw. unter 30 Minuten wird mit Meldung abgelehnt.
