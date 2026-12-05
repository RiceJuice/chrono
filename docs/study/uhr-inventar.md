# Uhr-Inventar der Studienversion „Chrono neu“

Stand: 05.12.2026. Analysiert auf `study/chrono-neu` bei Commit `1363b16`.

Dieses Inventar gehört zu Teil 2 des Auftrags (zentrale Uhr und simulierte
Studienzeit). Es listet jede Stelle in `lib/`, die `DateTime.now()` aufruft,
und entscheidet je Stelle:

- **Fachzeit**: Die Stelle meint „heute“, „jetzt“, „vergangen“ oder „als
  Nächstes“. Sie liest künftig die zentrale Uhr `AppClock.now()`
  (`lib/core/time/app_clock.dart`), direkt oder über die Standardwerte von
  `AppDateTime`.
- **Echtzeit**: Animationen, Gesten, Entprellung, Ablaufzeiten von Caches und
  signierten URLs, Anmeldung und Tokens, Zeitstempel beim Schreiben in die
  Datenbank, Dateinamen und IDs, Push-Registrierung. Diese Stellen bleiben
  `DateTime.now()`.

Zeitpunkte, die das Betriebssystem auswertet (ActivityKit, lokale
Benachrichtigungen), werden in Fachzeit berechnet und erst an der Übergabe mit
`AppClock.toRealTime()` in echte Zeit umgerechnet (Teil 3). Timer-Dauern sind
in beiden Zeiten gleich lang.

## Zusammenfassung

| | Aufrufe | Dateien |
| --- | --- | --- |
| Gesamt | 76 | 40 |
| Fachzeit (wird umgestellt) | 33 | 17 |
| Echtzeit (bleibt) | 43 | 24 |

`calendar_event_form_page.dart` enthält beide Arten.

## Alle Aufrufe (Zeilen bei `1363b16`)

| Nr. | Stelle | Zweck | Entscheidung | Umstellung |
| --- | --- | --- | --- | --- |
| 1 | `core/haptics/app_haptics.dart:15` | Entprellung Picker-Ticken | Echtzeit | bleibt |
| 2 | `core/haptics/app_haptics.dart:26` | Entprellung Auswahl-Haptik | Echtzeit | bleibt |
| 3 | `core/push/push_device_repository.dart:58` | Push-Registrierung, `updated_at` beim Schreiben | Echtzeit | bleibt |
| 4 | `core/time/app_date_time.dart:6` | `AppDateTime.nowLocal()` | Fachzeit | Teil 2 |
| 5 | `core/time/app_date_time.dart:66` | Standardwert von `todayLocal()` | Fachzeit | Teil 2 |
| 6 | `core/time/app_date_time.dart:77` | Standardwert von `isTodayLocal()` | Fachzeit | Teil 2 |
| 7 | `core/time/app_date_time.dart:85` | Standardwert von `isPastInstant()` | Fachzeit | Teil 2 |
| 8 | `core/widgets/main_navigation_bar.dart:85` | Heute-Knopf (zweiter Tipp auf den Kalender-Tab) | Fachzeit | Teil 2 |
| 9 | `features/calendar/data/calendar_signed_url_cache.dart:43` | Ablaufzeit signierter URLs | Echtzeit | bleibt |
| 10 | `features/calendar/data/calendar_signed_url_cache.dart:63` | Ablaufzeit signierter URLs (Laden) | Echtzeit | bleibt |
| 11 | `features/calendar/data/calendar_signed_url_cache.dart:96` | Ablaufzeit signierter URLs (Speichern) | Echtzeit | bleibt |
| 12 | `features/calendar/data/calendar_signed_url_cache.dart:121` | Ablaufzeit signierter URLs (Erneuern) | Echtzeit | bleibt |
| 13 | `features/calendar/domain/preview/calendar_settings_preview_entry.dart:66` | Platzhalter „kein bevorstehender Termin“ (Vorschau) | Fachzeit | Teil 2 |
| 14 | `features/calendar/domain/preview/calendar_settings_preview_entry.dart:116` | Platzhalter „kein bevorstehender Termin“ (Vorschau) | Fachzeit | Teil 2 |
| 15 | `features/calendar/domain/repositories/calendar_repository.dart:103` | Suchfenster ±365 Tage um jetzt | Fachzeit | Teil 2 |
| 16 | `features/calendar/domain/repositories/calendar_repository.dart:115` | Fenster ±365 Tage um jetzt (alle Einträge, z. B. nächste Stunde) | Fachzeit | Teil 2 |
| 17 | `features/calendar/event_editor/data/calendar_event_image_upload_service.dart:99` | Dateiname beim Hochladen | Echtzeit | bleibt |
| 18 | `features/calendar/event_editor/data/calendar_event_image_upload_service.dart:100` | Dateiname beim Hochladen | Echtzeit | bleibt |
| 19 | `features/calendar/event_editor/data/calendar_event_source_upload_service.dart:54` | Dateiname beim Hochladen | Echtzeit | bleibt |
| 20 | `features/calendar/event_editor/data/calendar_event_source_upload_service.dart:55` | Dateiname beim Hochladen | Echtzeit | bleibt |
| 21 | `features/calendar/event_editor/presentation/pages/calendar_event_form_page.dart:146` | Vorgabetag „heute“ für einen neuen Termin | Fachzeit | Teil 2 |
| 22 | `features/calendar/event_editor/presentation/pages/calendar_event_form_page.dart:323` | ID eines Anhangs | Echtzeit | bleibt |
| 23 | `features/calendar/event_editor/presentation/pages/calendar_event_form_page.dart:420` | Vorgabetag „heute“ beim Wiederöffnen nach der Dateiauswahl | Fachzeit | Teil 2 |
| 24 | `features/calendar/event_editor/presentation/utils/event_attachment_picker.dart:95` | Dateiname eines Anhangs | Echtzeit | bleibt |
| 25 | `features/calendar/event_editor/presentation/utils/event_attachment_picker.dart:161` | Dateiname eines Anhangs | Echtzeit | bleibt |
| 26 | `features/calendar/event_editor/presentation/utils/event_attachment_picker.dart:166` | Dateiname eines Anhangs | Echtzeit | bleibt |
| 27 | `features/calendar/home_widget/presentation/calendar_home_widget_coordinator.dart:103` | Mitternachts-Aktualisierung des Home-Widgets (nicht Teil des Auftrags) | Echtzeit | bleibt |
| 28 | `features/calendar/live_activity/data/schedule_live_activity_local_scheduler.dart:102` | Lokale Benachrichtigung zum Start eines Ablaufpunkts | Fachzeit | Teil 3 (Umrechnung in Echtzeit für das System) |
| 29 | `features/calendar/live_activity/data/schedule_live_activity_local_scheduler.dart:181` | Lokale Benachrichtigung zum Tagesende | Fachzeit | Teil 3 (Umrechnung in Echtzeit für das System) |
| 30 | `features/calendar/live_activity/data/schedule_live_activity_repository.dart:81` | Token-Sync, `updated_at` beim Schreiben | Echtzeit | bleibt |
| 31 | `features/calendar/live_activity/data/schedule_segment_timer_scheduler.dart:22` | In-App-Timer bis zur nächsten Grenze | Fachzeit | Teil 3 |
| 32 | `features/calendar/live_activity/domain/schedule_live_activity_resolver.dart:23` | Laufender Ablaufpunkt | Fachzeit | Teil 3 |
| 33 | `features/calendar/live_activity/domain/schedule_live_activity_resolver.dart:68` | Termin ohne Ablaufplan läuft gerade | Fachzeit | Teil 3 |
| 34 | `features/calendar/live_activity/domain/schedule_live_activity_resolver.dart:149` | Ablauf des Tages beendet | Fachzeit | Teil 3 |
| 35 | `features/calendar/live_activity/presentation/schedule_live_activity_coordinator.dart:141` | Heute und übermorgen für die Planung | Fachzeit | Teil 3 |
| 36 | `features/calendar/live_activity/presentation/schedule_live_activity_coordinator.dart:212` | Tagesende je Termin | Fachzeit | Teil 3 |
| 37 | `features/calendar/live_activity/presentation/schedule_live_activity_coordinator.dart:279` | Abgleich laufender Activities | Fachzeit | Teil 3 |
| 38 | `features/calendar/presentation/widgets/event_list/calendar_now_anchor.dart:17` | Jetzt-Anker in der Tagesliste | Fachzeit | Teil 2 |
| 39 | `features/calendar/presentation/widgets/event_list/calendar_now_anchor.dart:29` | Jetzt-Anker im Ablaufplan | Fachzeit | Teil 2 |
| 40 | `features/calendar/presentation/widgets/event_list/calendar_now_anchor.dart:85` | Ablaufplan hat schon begonnen | Fachzeit | Teil 2 |
| 41 | `features/calendar/presentation/widgets/event_list/event_list.dart:47` | Wisch-Geschwindigkeit | Echtzeit | bleibt |
| 42 | `features/calendar/presentation/widgets/event_list/event_list.dart:75` | Wisch-Geschwindigkeit (Gültigkeit 240 ms) | Echtzeit | bleibt |
| 43 | `features/calendar/presentation/widgets/event_list/event_list.dart:89` | Wisch-Geschwindigkeit (Gültigkeit 240 ms) | Echtzeit | bleibt |
| 44 | `features/calendar/presentation/widgets/event_list/modals/widgets/schedule_scroll_edge_hint.dart:169` | Entprellung Haptik am Listenende | Echtzeit | bleibt |
| 45 | `features/calendar/timetable_live_activity/data/timetable_live_activity_local_scheduler.dart:100` | Lokale Benachrichtigung Stundenplan-Start/-Ende | Fachzeit | Teil 3 (Umrechnung in Echtzeit für das System) |
| 46 | `features/calendar/timetable_live_activity/domain/timetable_live_activity_resolver.dart:31` | Aktuelle Stunde / Pause | Fachzeit | Teil 3 |
| 47 | `features/calendar/timetable_live_activity/presentation/timetable_live_activity_coordinator.dart:118` | Heute und übermorgen für die Planung | Fachzeit | Teil 3 |
| 48 | `features/calendar/timetable_live_activity/presentation/timetable_live_activity_coordinator.dart:196` | Abgleich der laufenden Activity | Fachzeit | Teil 3 |
| 49 | `features/homework/data/homework_contribution_repository.dart:123` | Zeitstempel beim Schreiben | Echtzeit | bleibt |
| 50 | `features/homework/data/homework_local_repository.dart:51` | Lokale ID | Echtzeit | bleibt |
| 51 | `features/homework/data/homework_peer_dismissal_repository.dart:39` | Zeitstempel beim Schreiben | Echtzeit | bleibt |
| 52 | `features/homework/data/homework_syntax_suggestion_repository.dart:35` | Zeitstempel beim Schreiben | Echtzeit | bleibt |
| 53 | `features/homework/data/homework_task_repository.dart:48` | Zeitstempel beim Schreiben | Echtzeit | bleibt |
| 54 | `features/homework/data/homework_task_repository.dart:99` | Zeitstempel beim Schreiben | Echtzeit | bleibt |
| 55 | `features/homework/data/homework_task_repository.dart:118` | Zeitstempel beim Schreiben | Echtzeit | bleibt |
| 56 | `features/homework/presentation/helpers/homework_due_display.dart:36` | Hausaufgabe fällig | Fachzeit | Teil 2 |
| 57 | `features/homework/presentation/helpers/homework_due_display.dart:55` | Hausaufgabe überfällig | Fachzeit | Teil 2 |
| 58 | `features/homework/presentation/providers/homework_providers.dart:198` | Uhr der Hausaufgabenliste | Fachzeit | Teil 2 |
| 59 | `features/homework/presentation/providers/homework_providers.dart:199` | Uhr der Hausaufgabenliste (jede Minute) | Fachzeit | Teil 2 |
| 60 | `features/homework/presentation/widgets/homework_create_form_sheet.dart:136` | Nächste Stunde je Fach (Fälligkeit) | Fachzeit | Teil 2 |
| 61 | `features/homework/presentation/widgets/homework_due_section.dart:80` | Heute in der Datumsauswahl der Fälligkeit | Fachzeit | Teil 2 |
| 62 | `features/login/data/guardian_link_repository.dart:317` | Zeitstempel beim Schreiben | Echtzeit | bleibt |
| 63 | `features/login/data/guardian_link_repository.dart:335` | Zeitstempel beim Schreiben (lokale Kopie) | Echtzeit | bleibt |
| 64 | `features/login/data/guardian_link_repository.dart:405` | 24-Stunden-Sperre gegen Server-Zeitstempel | Echtzeit | bleibt |
| 65 | `features/login/presentation/pages/select_personal_data/personal_data.dart:67` | Gültige Fächerwahl im Profil-Formular (wird gespeichert) | Echtzeit | bleibt |
| 66 | `features/login/presentation/pages/select_personal_data/personal_data.dart:75` | Gültige Fächerwahl im Profil-Formular (wird gespeichert) | Echtzeit | bleibt |
| 67 | `features/login/presentation/providers/profile_gate_notifier.dart:59` | Wartezeit beim Start | Echtzeit | bleibt |
| 68 | `features/login/presentation/providers/profile_gate_notifier.dart:60` | Wartezeit beim Start | Echtzeit | bleibt |
| 69 | `features/login/presentation/widgets/login_dropdown_menu.dart:12` | Entprellung Haptik | Echtzeit | bleibt |
| 70 | `features/school_assessments/data/school_assessment_repository.dart:36` | Zeitstempel beim Schreiben | Echtzeit | bleibt |
| 71 | `features/settings/data/profile_avatar_repository.dart:44` | Dateiname beim Hochladen | Echtzeit | bleibt |
| 72 | `features/settings/presentation/helpers/calendar_defaults_display.dart:69` | Anzeige der gespeicherten Fächerwahl, wie im Profil-Formular | Echtzeit | bleibt |
| 73 | `features/settings/presentation/helpers/calendar_defaults_display.dart:80` | Anzeige der gespeicherten Fächerwahl, wie im Profil-Formular | Echtzeit | bleibt |
| 74 | `features/settings/presentation/helpers/calendar_defaults_display.dart:132` | Anzeige der gespeicherten Fächerwahl, wie im Profil-Formular | Echtzeit | bleibt |
| 75 | `features/settings/presentation/helpers/calendar_defaults_display.dart:143` | Anzeige der gespeicherten Fächerwahl, wie im Profil-Formular | Echtzeit | bleibt |
| 76 | `features/settings/presentation/widgets/settings_footer.dart:21` | Drei Taps in 1,2 s öffnen den Studienmodus | Echtzeit | bleibt |

## Zeitquellen ohne `DateTime.now()` im App-Code

Diese Stellen fragen die Zeit indirekt ab und werden ebenfalls auf Fachzeit
gestellt:

| Stelle | Quelle | Entscheidung |
| --- | --- | --- |
| `AppDateTime.nowLocal()`, `todayLocal()`, `isTodayLocal()`, `isBeforeTodayLocal()`, `isPastInstant()` ohne `now:` (rund 50 Aufrufer, z. B. Heute-Markierung in `calendar_day_cell.dart`, `week_timetable_mobile_day_header.dart`, Vergangenheits-Darstellung in `day_page.dart`, Jetzt-Linie in `week_schedule_timeline.dart` und `week_schedule_day_columns.dart`, Startmonat und Starttag in `calendar_providers.dart`) | Standardwert in `app_date_time.dart` | Fachzeit über die Standardwerte (Teil 2) |
| `TableCalendar` in `custom_table_calendar.dart` | `currentDay` fehlt, das Paket nimmt dann `DateTime.now()` für die Heute-Markierung im Monatsraster | Fachzeit, `currentDay` wird übergeben (Teil 2) |
| `showDatePicker` in `homework_due_section.dart` | `currentDate` fehlt, Heute-Ring auf dem echten Datum | Fachzeit, `currentDate` wird übergeben (Teil 2) |
| `CalendarDatePicker` in `event_inline_date_picker.dart` | `currentDate` fehlt | Fachzeit, `currentDate` wird übergeben (Teil 2) |
| Home-Widget (`calendar_home_widget_service.dart`, `calendar_home_widget_layout.dart`) | `AppDateTime.todayLocal()` | Folgt über die Standardwerte der zentralen Uhr. Das Home-Widget gehört nicht zum Auftrag; die Mitternachts-Aktualisierung bleibt Echtzeit. |
| iOS-Widget-Extension (`ChronoWidgetExtensionLiveActivity.swift`) | `Date()`, `Text(timerInterval:)`, `ProgressView(timerInterval:)` | Echtzeit durch iOS. Deshalb rechnet die App die Zeitpunkte vor der Übergabe in echte Zeit um (Teil 3). |
| Backend (Edge Function `live-activity`, pg_cron) | `new Date()`, `now()` in SQL | Echtzeit; das Backend kennt die Studienzeit nicht (siehe `phase0-analyse.md`). |
| SQL in der lokalen PowerSync-Datenbank | kein `now()` oder `CURRENT_TIMESTAMP` gefunden | nichts zu tun |

## Stand nach Teil 2 (R00b)

- Die zentrale Uhr steht in `lib/core/time/app_clock.dart` (`AppClock.now()`,
  `appClockProvider`, `bootstrapAppClock()`). `AppDateTime.nowLocal()`,
  `todayLocal()`, `isTodayLocal()`, `isBeforeTodayLocal()` und
  `isPastInstant()` nutzen sie als Standardwert.
- Alle Fachzeit-Stellen mit „Teil 2“ aus der Tabelle oben sind umgestellt,
  ebenso `currentDay` des Monatsrasters und `currentDate` der
  Datumsauswahlen.
- Provider, die „heute“ oder „jetzt“ nur beim Aufbau lesen, beobachten
  `appClockProvider`: Tagesauswahl (`selectedDayProvider`,
  `focusedDayProvider`), Suchfenster und Gesamtfenster des Kalenders,
  laufende Stunde, nächste Stunde je Fach, Vorschläge aus der Klasse und die
  Uhr der Hausaufgabenliste.
- Widgets, die „heute“ beim Aufbau lesen, baut `AppClockRebuildScope`
  (`lib/core/time/app_clock_rebuild_scope.dart`) bei einer neuen
  Studienzeit sofort neu auf, ohne Zustand zu verlieren.
- Die Live-Activity-Stellen (Nr. 28, 29, 31 bis 37, 45 bis 48) rechnen bis
  Teil 3 weiter mit echter Zeit. Sie stehen deshalb vorübergehend in der
  erlaubten Liste und werden in Teil 3 zusammen mit der Umrechnung in echte
  Zeit für ActivityKit und lokale Benachrichtigungen umgestellt.

## Erlaubte `DateTime.now()`-Stellen

Der Test `test/core/time/datetime_now_guard_test.dart` liest diese Tabelle und
schlägt fehl, sobald eine Datei in `lib/` mehr oder weniger `DateTime.now()`-
oder `DateTime.timestamp()`-Aufrufe enthält als hier eingetragen (Kommentare
zählen nicht). Neue Stellen mit Fachzeit-Bedeutung nutzen `AppClock.now()`.
Echte Echtzeit-Stellen werden hier mit Begründung eingetragen.

<!-- datetime-now-allowlist:start -->
| Datei | Anzahl | Grund |
| --- | --- | --- |
| `lib/core/time/app_clock.dart` | 1 | Einzige Quelle der echten Zeit für die zentrale Uhr |
| `lib/core/haptics/app_haptics.dart` | 2 | Entprellung der Haptik |
| `lib/core/push/push_device_repository.dart` | 1 | Push-Registrierung, Zeitstempel beim Schreiben |
| `lib/features/calendar/data/calendar_signed_url_cache.dart` | 4 | Ablaufzeit signierter URLs |
| `lib/features/calendar/event_editor/data/calendar_event_image_upload_service.dart` | 2 | Dateiname beim Hochladen |
| `lib/features/calendar/event_editor/data/calendar_event_source_upload_service.dart` | 2 | Dateiname beim Hochladen |
| `lib/features/calendar/event_editor/presentation/pages/calendar_event_form_page.dart` | 1 | ID eines Anhangs |
| `lib/features/calendar/event_editor/presentation/utils/event_attachment_picker.dart` | 3 | Dateiname eines Anhangs |
| `lib/features/calendar/home_widget/presentation/calendar_home_widget_coordinator.dart` | 1 | Mitternachts-Aktualisierung des Home-Widgets |
| `lib/features/calendar/live_activity/data/schedule_live_activity_repository.dart` | 1 | Token-Sync, Zeitstempel beim Schreiben |
| `lib/features/calendar/presentation/widgets/event_list/event_list.dart` | 3 | Wisch-Geschwindigkeit |
| `lib/features/calendar/presentation/widgets/event_list/modals/widgets/schedule_scroll_edge_hint.dart` | 1 | Entprellung der Haptik |
| `lib/features/homework/data/homework_contribution_repository.dart` | 1 | Zeitstempel beim Schreiben |
| `lib/features/homework/data/homework_local_repository.dart` | 1 | Lokale ID |
| `lib/features/homework/data/homework_peer_dismissal_repository.dart` | 1 | Zeitstempel beim Schreiben |
| `lib/features/homework/data/homework_syntax_suggestion_repository.dart` | 1 | Zeitstempel beim Schreiben |
| `lib/features/homework/data/homework_task_repository.dart` | 3 | Zeitstempel beim Schreiben |
| `lib/features/login/data/guardian_link_repository.dart` | 3 | Zeitstempel beim Schreiben, 24-Stunden-Sperre |
| `lib/features/login/presentation/pages/select_personal_data/personal_data.dart` | 2 | Fächerwahl im Profil-Formular |
| `lib/features/login/presentation/providers/profile_gate_notifier.dart` | 2 | Wartezeit beim Start |
| `lib/features/login/presentation/widgets/login_dropdown_menu.dart` | 1 | Entprellung der Haptik |
| `lib/features/school_assessments/data/school_assessment_repository.dart` | 1 | Zeitstempel beim Schreiben |
| `lib/features/settings/data/profile_avatar_repository.dart` | 1 | Dateiname beim Hochladen |
| `lib/features/settings/presentation/helpers/calendar_defaults_display.dart` | 4 | Anzeige der Fächerwahl wie im Profil-Formular |
| `lib/features/settings/presentation/widgets/settings_footer.dart` | 1 | Drei Taps öffnen den Studienmodus |
| `lib/features/calendar/live_activity/data/schedule_live_activity_local_scheduler.dart` | 2 | Vorübergehend: wird in Teil 3 umgestellt |
| `lib/features/calendar/live_activity/data/schedule_segment_timer_scheduler.dart` | 1 | Vorübergehend: wird in Teil 3 umgestellt |
| `lib/features/calendar/live_activity/domain/schedule_live_activity_resolver.dart` | 3 | Vorübergehend: wird in Teil 3 umgestellt |
| `lib/features/calendar/live_activity/presentation/schedule_live_activity_coordinator.dart` | 3 | Vorübergehend: wird in Teil 3 umgestellt |
| `lib/features/calendar/timetable_live_activity/data/timetable_live_activity_local_scheduler.dart` | 1 | Vorübergehend: wird in Teil 3 umgestellt |
| `lib/features/calendar/timetable_live_activity/domain/timetable_live_activity_resolver.dart` | 1 | Vorübergehend: wird in Teil 3 umgestellt |
| `lib/features/calendar/timetable_live_activity/presentation/timetable_live_activity_coordinator.dart` | 2 | Vorübergehend: wird in Teil 3 umgestellt |
<!-- datetime-now-allowlist:end -->
