# Claude Code lokal am Mac mit iOS-Simulator

Ziel: Claude Code arbeitet direkt in deinem lokalen Chrono-Ordner, laedt
Aenderungen per Hot Reload in den laufenden iOS-Simulator, und du pruefst sie
dort, bevor committet und gepusht wird.

## Einmalige Einrichtung

1. Voraussetzungen pruefen: Xcode mit iOS-Simulator, Flutter (`flutter doctor`),
   Node.js 18 oder neuer.
2. Claude Code installieren und anmelden:

   ```bash
   npm install -g @anthropic-ai/claude-code
   ```

   Alternativ die Claude Desktop App fuer macOS verwenden (Bereich Claude Code)
   und dort den Chrono-Ordner oeffnen.
3. Repo holen oder aktualisieren:

   ```bash
   git clone https://github.com/RiceJuice/chrono.git
   cd chrono
   git checkout main && git pull
   ```

4. GitHub-Zugang fuer Push einrichten (falls noch nicht geschehen):

   ```bash
   gh auth login
   ```

5. Lokale Konfiguration anlegen: `config/dart_defines.local.json` aus
   `config/dart_defines.example.json` erstellen und ausfuellen.
6. Notion verbinden, damit Claude die Planungszentrale pflegen kann: In Claude
   Code `/mcp` aufrufen und den Notion-Server hinzufuegen bzw. anmelden. Der
   Supabase-Server aus `.mcp.json` wird ebenfalls dort angemeldet.

## Taeglicher Ablauf

Terminal 1 (Simulator, laeuft dauerhaft):

```bash
./scripts/sim_run.sh
```

Optional mit Geraetename, zum Beispiel `./scripts/sim_run.sh "iPhone 17 Pro"`.
Das Skript bootet den Simulator, startet `flutter run` und merkt sich die
Prozess-ID, damit Claude Code die Sitzung neu laden kann.

Terminal 2 (Claude Code):

```bash
claude
```

Dann einfach die Aufgabe beschreiben. Claude
1. holt den aktuellen Stand von `main` und prueft die Notion-Planungszentrale,
2. aendert den Code und fuehrt `./scripts/hot_reload.sh` aus,
3. meldet, ob der Hot Reload geklappt hat, und wartet auf deine Pruefung im
   Simulator,
4. committet und pusht nach deinem OK und liefert den TestFlight-Text.

## Optional: vom Handy oder Browser aus steuern

```bash
claude remote-control
```

Im Chrono-Ordner ausfuehren. Die Sitzung erscheint in der Claude-App und laeuft
weiter auf deinem Mac, mit Zugriff auf Simulator und lokale Dateien.

## Hinweise

- Hot Reload reicht nur fuer Dart-Code. Nach Aenderungen an `ios/`,
  `android/`, `pubspec.yaml` oder App-Konfiguration die Sitzung in Terminal 1
  mit `q` beenden und `./scripts/sim_run.sh` neu starten.
- Manuell neu laden geht weiterhin mit `r` (Reload) und `R` (Restart) in
  Terminal 1.
- Das Sitzungs-Log liegt in `.dart_tool/chrono_flutter.log`.
