# Chrono – dauerhafte Arbeitsregeln für Codex und Claude Code

## Arbeitsweise: autonom und sparsam

- Arbeite autonom. Frage nicht nach, sondern entscheide selbst und nenne nicht triviale Entscheidungen mit einem Satz Begründung im Abschlussbericht unter **Offen**. Halte nur an bei Unumkehrbarem, das die Aufgabe nicht abdeckt (echte Daten ändern oder löschen, Force-Push, Löschen außerhalb des Repositorys).
- Lege zu Beginn die Stufe der Aufgabe fest und nenne sie im Abschlussbericht:
  - **S – klein** (ein Bereich, wenige Dateien, keine Migration): alles selbst, keine Subagents.
  - **M – mittel** (ein Feature oder zusammenhängende Änderungen in denselben Dateien): selbst bauen, am Ende genau ein `reviewer` auf den Gesamt-Diff, höchstens eine Nachbesserungsrunde.
  - **L – groß** (mehrere unabhängige Stränge oder Schema und Oberfläche parallel): je Strang ein `implementer` im eigenen Worktree, `db-agent` für Supabase, ein `reviewer` je Strang; höchstens drei Subagents gleichzeitig, höchstens zwei Runden.
  - Im Zweifel die kleinere Stufe. Hochstufen nur, wenn sich der Umfang zeigt, mit Begründung im Bericht.
- Spare Tokens: erst gezielt suchen, dann nur die nötigen Ausschnitte lesen; generierte Dateien (`*.g.dart`, `*.freezed.dart`) nicht lesen. Subagents bekommen einen knappen Brief (Ziel, Abnahmekriterien, Pfade) und antworten in höchstens 15 Zeilen. Während der Arbeit nur betroffene Tests, die volle Suite einmal am Ende. Die Abschlussprüfung macht die Hauptsitzung selbst.

## Vor jeder Aufgabe den aktuellen Git-Stand sicherstellen

- Prüfe vor jeder Aufgabe, ob der aktuelle Arbeitsbranch den neuesten Stand von `main` des konfigurierten Chrono-Upstreams enthält. Rufe dafür die Remote-Referenzen frisch ab; ein früherer Pull oder die Prüfung nur einmal pro Tag genügt nicht.
- Falls Änderungen fehlen, hole und integriere sie vor Arbeitsbeginn in den aktuellen Arbeitsbranch. Führe die Aufgabe erst aus, wenn der neueste Stand integriert ist.
- Schütze dabei vorhandene lokale Änderungen. Überschreibe oder verwerfe sie nicht und führe keinen erzwungenen Reset aus. Falls Abruf oder Integration nicht möglich ist oder Konflikte auftreten, kläre zuerst den Zustand und melde das Hindernis, bevor du die Aufgabe bearbeitest.

## Aufgaben in Notion verwalten

- **Ausnahme Stufe S:** Bei kleinen Aufgaben entfallen alle Notion-Schritte dieses Abschnitts. Funde außerhalb der Aufgabe nennst du dann nur im Abschlussbericht unter **Offen**.
- Prüfe vor Beginn jeder Aufgabe in der Notion **Chrono Planungszentrale**, ob bereits eine gleiche oder ähnliche Aufgabe existiert. Diese Prüfung erfolgt immer vor der Bearbeitung.
- Nutze einen passenden vorhandenen Eintrag und vermeide doppelte Aufgaben.
- Falls kein passender Eintrag existiert, lege die Aufgabe vor Arbeitsbeginn in der Chrono Planungszentrale an.
- Erfasse auch notwendige Neben- und Folgeaufgaben, die du während der Arbeit erkennst. Prüfe für jede davon zuerst, ob bereits ein passender Eintrag existiert, und lege nur fehlende Aufgaben an.
- Markiere den zugehörigen Notion-Eintrag erst dann als abgeschlossen beziehungsweise hake ihn ab, wenn die Aufgabe vollständig erledigt ist. Offene Teilaufgaben bleiben offen.
- Bugs, TODOs oder technische Schulden, die du während der Arbeit außerhalb der eigentlichen Aufgabe entdeckst, behebst du nicht nebenbei. Lege sie stattdessen (nach der Duplikatprüfung) als eigenen Eintrag in der Chrono Planungszentrale an: ein aussagekräftiger Titel, eine kurze Beschreibung des Problems, die betroffenen Dateipfade und eine passende Planungspriorität. Nenne die angelegten Einträge im Abschlussbericht.

## Code-Stil

- Verwende keine Emojis in Quellcode, Kommentaren oder String-Literalen. Wenn ein Symbol nötig ist, nutze ein vorhandenes Icon oder eine passende Textbeschriftung.

## Codequalität und Automatisierung

- **Generierter Code:** Wenn du eine Datei mit Codegenerierungs-Annotationen (zum Beispiel `@riverpod`) oder einer `part '*.g.dart'`-Direktive änderst, führe anschließend selbst `dart run build_runner build --delete-conflicting-outputs` aus und prüfe, ob die erzeugten Dateien zum Code passen. Committe die erzeugten Dateien zusammen mit der Änderung, aus der sie entstanden sind.
- **Temporäre Hilfsdateien:** Gib temporären Debug- und Hilfsdateien das Präfix `zz_tmp_`. Lösche deine eigenen temporären Dateien, bevor du die Aufgabe abschließt, und committe sie niemals. Temporäre Dateien, die du nicht selbst angelegt hast, löschst du nicht, sondern erwähnst sie im Abschlussbericht.
- **Analyzer:** Committe keine Änderung, durch die `flutter analyze` für die geänderten Dateien neue Errors oder Warnings meldet. Behebe Lint-Hinweise, die durch deine Änderung entstehen, sofort. Einfache Fälle darfst du mit `dart fix --apply` beheben, solange es nur deine eigenen Dateien betrifft.
- **Formatierung:** Formatiere vor dem Commit alle von dir geänderten Dart-Dateien mit `dart format`. Formatiere keine fremden oder unveränderten Dateien, damit Diffs nicht aus reinen Formatierungsänderungen bestehen.
- **Tests:** Wenn du Geschäftslogik änderst (zum Beispiel Provider, Controller, Repositories, Datums- oder Wiederholungsberechnungen), ergänze oder aktualisiere passende Unit-Tests unter `test/` und führe sie mit `flutter test` aus. Reine UI- und Stilanpassungen sind davon ausgenommen.

## Datenbank: Supabase und PowerSync

- Jede Schemaänderung an der Datenbank erfolgt über eine neue Migrationsdatei unter `supabase/migrations/`. Ändere das Schema nie direkt in der Produktionsdatenbank, ohne dass eine entsprechende Migration im Repository liegt.
- Wenn eine Tabelle oder Spalte hinzukommt, umbenannt wird oder wegfällt, die die App offline synchronisiert, passe im selben Zug die PowerSync-Konfiguration unter `powersync/` (insbesondere `sync-config.yaml`) und das clientseitige PowerSync-Schema in `lib/core/database/powersync_schema.dart` an.
- Bearbeite bereits angewendete Migrationen nicht nachträglich, sondern lege für Korrekturen eine neue Migration an.

## Plattformspezifisches Design

- Wenn auf Apple-Plattformen ein natives Systemlayout verwendet wird (zum Beispiel Farbpicker, Datum-/Terminauswahl oder Zeitpicker), verwende auf Android ebenfalls die verfügbare native beziehungsweise offizielle plattformtypische Systemkomponente von Android/Material 3. Übertrage das Apple-Layout nicht auf Android; prüfe diese Entsprechung bei jeder solchen Änderung ausdrücklich.

- Chrono soll sich auf jeder Plattform wie eine native App anfühlen. Wenn du auf einer Plattform native Komponenten einsetzt (zum Beispiel Apple-Komponenten wie Cupertino-Widgets, Liquid Glass, native SwiftUI-Sheets oder die native Tab-Bar auf iOS), sieh für jede andere unterstützte Plattform ebenfalls die dort native Entsprechung vor.
- Verwende auf anderen Plattformen nicht einfach ein generisches Fallback-Design. Auf Android (zum Beispiel Samsung-Geräten) nutze die passenden Material-3-Komponenten beziehungsweise die nativen Android-Elemente (etwa Navigation Bar, Bottom Sheets, Material-Date- und Time-Picker, Dialoge, Snackbars). Entsprechendes gilt für weitere Plattformen wie Web, macOS oder Windows.
- Halte dabei die Chrono-Markenfarben und das grundlegende Layout bei, richte aber Bedienelemente, Gesten, Übergänge und Systemdialoge nach den Konventionen der jeweiligen Plattform aus.
- Wähle die Variante zur Laufzeit anhand der Zielplattform (zum Beispiel über `Theme.of(context).platform` oder adaptive Konstruktoren wie `.adaptive`). Falls es für eine Plattform keine sinnvolle native Entsprechung gibt, nutze die nächstliegende plattformtypische Lösung und weise im Abschlussbericht kurz darauf hin.

## Dark Mode, Schriftgröße und Barrierefreiheit

- Prüfe bei jeder sichtbaren UI-Änderung, ob das Ergebnis im hellen und im dunklen Modus gut lesbar ist und ausreichend Kontrast hat.
- Prüfe, ob das Layout auch bei vergrößerter Systemschrift funktioniert: kein abgeschnittener Text, keine Überläufe, Bedienelemente bleiben erreichbar.
- Interaktive Elemente und reine Icons brauchen verständliche Semantik-Labels für VoiceOver und TalkBack (zum Beispiel über `Semantics`, `tooltip` oder `semanticLabel`).
- Nimm Farben aus dem Theme beziehungsweise den Chrono-Farbdefinitionen und schreibe keine festen Farbwerte direkt in Widgets.
- Nenne im Abschlussbericht kurz, was davon geprüft wurde und was nur am Code und nicht im Simulator geprüft werden konnte.

## Hot Reload im iOS-Simulator

- Wenn du Dart-Code der App geändert hast und Chrono in einem iOS-Simulator über eine laufende Flutter-Debug-Sitzung geöffnet ist, führe nach der zusammenhängenden Änderung einen Hot Reload in dieser Sitzung aus.
- Verwende dafür die bereits laufende Flutter-Sitzung. Starte keinen zweiten Simulator oder `flutter run`-Prozess und beende die bestehende Sitzung nicht.
- Prüfe, ob der Hot Reload erfolgreich war. Wenn keine erreichbare Flutter-Debug-Sitzung besteht, der Simulator nicht verfügbar ist oder ein vollständiger Neustart nötig wäre, melde das knapp und starte nichts eigenmächtig neu.
- Änderungen an nativen iOS-/Android-Dateien, Abhängigkeiten oder App-Konfiguration können einen vollständigen Neustart erfordern. Weise darauf hin, statt sie als Hot-Reload-fähig darzustellen.

## Commits und GitHub

- Sobald du gebeten wirst zu committen, prüfe zuerst, ob Merge-Konflikte vorliegen: im Arbeitsverzeichnis (zum Beispiel mit `git status` und `git diff --name-only --diff-filter=U`, inklusive verbliebener Konfliktmarker) sowie gegenüber dem frisch abgerufenen Stand von `main` und dem Upstream des Arbeitsbranches.
- Liegt ein Konflikt vor, löse ihn sofort und ohne Rückfrage, sodass die Änderungen beider Seiten sinnvoll erhalten bleiben. Prüfe das Ergebnis danach mit `flutter analyze` (und passenden Tests, wo vorhanden) und fahre dann mit dem Commit fort. Melde nur dann, statt selbst zu entscheiden, wenn sich zwei Änderungen inhaltlich ausschließen und keine Lösung beide Absichten erhalten kann.
- Erstelle regelmäßig einen Commit, sobald eine zusammenhängende, sinnvolle Änderung abgeschlossen und – sofern für die Aufgabe verlangt – überprüft ist. Warte nicht bis zum Ende eines großen Vorhabens, aber erstelle auch keine Commits für einzelne Kleinstschritte.
- Verwende eine kurze, aussagekräftige Commit-Message im Conventional-Commits-Stil, zum Beispiel `feat(calendar): add event filters` oder `fix(login): handle expired sessions`.
- Committe ausschließlich Änderungen, die du in der aktuellen Aufgabe selbst vorgenommen hast. Übernimm keine bereits vorhandenen oder fremden Änderungen aus dem Arbeitsverzeichnis; verwende insbesondere nicht pauschal `git add -A`.
- Push den Commit zum konfigurierten GitHub-Upstream, wenn der aktuelle Branch und sein Upstream eindeutig sind und der Push ohne Force-Push möglich ist.
- Pushe direkt nach `main`, ohne Rückfrage, sobald eine zusammenhängende Änderung umgesetzt und geprüft ist (`flutter analyze` ohne neue Errors oder Warnings, passende Tests grün). Hole vorher den aktuellen Stand von `main` und integriere ihn per Merge; pushe dann ohne Force-Push. Das gilt auch, wenn du in einem anderen Arbeitsbranch arbeitest. Ausnahme: der Forschungsbranch `study/chrono-neu` mit eigenen Regeln.
- Führe niemals einen Force-Push aus und ändere oder überschreibe keine vorhandenen Commits. Wenn der Branch detached ist, kein klarer Upstream besteht oder der Push nicht sicher zugeordnet werden kann, erstelle keinen Push und melde kurz, was dafür fehlt.

## Abschlussbericht

- Gliedere jeden Abschlussbericht in dieser Reihenfolge und halte ihn knapp:
  1. **Geändert:** was sich für Nutzer oder im Code geändert hat.
  2. **Geprüft:** womit es überprüft wurde (zum Beispiel `flutter analyze`, Tests, Hot Reload, Sichtprüfung im Simulator) und was nicht geprüft werden konnte.
  3. **Offen:** was noch fehlt oder vom Menschen bestätigt werden muss, inklusive neu angelegter Notion-Einträge.
  4. **Commits:** Hash und Message jedes Commits sowie, wohin gepusht wurde (Arbeitsbranch, `main`).
- Lass einen Punkt weg, wenn er nichts enthält, statt „keine“ zu schreiben.

## TestFlight-Text im Abschlussbericht

- Wenn du für die Aufgabe mindestens einen Commit erstellt hast, beende den Abschlussbericht immer mit einem Abschnitt „TestFlight – Was soll getestet werden?“. Gib den fertigen Text in einem eigenen Klartext-Codeblock zum direkten Kopieren an.
- Schreibe kurz und verständlich für TestFlight-Tester. Fasse die sichtbaren Änderungen der Commits zusammen und nenne konkrete Schritte, wenn etwas gezielt getestet werden soll. Bei rein internen Änderungen gib einen kurzen, passenden Hinweis zum Build.
