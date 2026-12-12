@AGENTS.md

# Ergaenzungen fuer Claude Code

Die Regeln in `AGENTS.md` gelten fuer Claude Code genauso wie fuer Codex.

## Hot Reload im iOS-Simulator

- Die Debug-Sitzung startet der Mensch selbst in einem eigenen Terminal mit `./scripts/sim_run.sh`. Starte sie nicht selbst und beende sie nicht.
- Nach einer zusammenhaengenden Dart-Aenderung fuehre `./scripts/hot_reload.sh` aus und werte den Exit-Code aus:
  - `0`: erfolgreich, melde die Zeile `Reloaded ...`.
  - `1`: Fehler beim Neuladen. Behebe Kompilierfehler; wenn ein Hot Restart noetig ist, nutze ohne Rueckfrage `./scripts/hot_reload.sh --restart`.
  - `2`: keine laufende Sitzung. Melde das knapp und bitte darum, `./scripts/sim_run.sh` zu starten.
  - `3`: keine Rueckmeldung. Melde die ausgegebenen Log-Zeilen.
- Das Log der Sitzung liegt in `.dart_tool/chrono_flutter.log`, falls du Laufzeitfehler nachlesen musst.
- Nach Aenderungen an `ios/`, `android/`, `pubspec.yaml` oder App-Konfiguration reicht Hot Reload nicht. Weise auf einen vollstaendigen Neustart hin.

## Pruefen vor dem Commit

- `flutter analyze` fuer die geaenderten Dateien und, wo vorhanden, passende Tests mit `flutter test`.
- Warte nicht auf eine Bestaetigung im Simulator. Laeuft eine Sitzung, Hot Reload ausfuehren; danach committen und pushen nach `AGENTS.md`. Was nur am Geraet pruefbar ist, steht im Abschlussbericht unter **Offen**.
