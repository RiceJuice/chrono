#!/usr/bin/env bash
# Startet Chrono im iOS-Simulator als Flutter-Debug-Sitzung, die Claude Code
# per scripts/hot_reload.sh neu laden kann.
#
# Aufruf (im Repo-Wurzelverzeichnis, in einem eigenen Terminal):
#   ./scripts/sim_run.sh                 # erstes gebootetes iPhone, sonst neuestes iPhone booten
#   ./scripts/sim_run.sh "iPhone 17 Pro" # bestimmtes Geraet nach Name
#
# Die Sitzung schreibt ihre Prozess-ID nach .dart_tool/chrono_flutter.pid und
# die Ausgabe nach .dart_tool/chrono_flutter.log. Tastenbefehle (r, R, q)
# funktionieren in diesem Terminal weiterhin.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

STATE_DIR="$ROOT/.dart_tool"
PID_FILE="$STATE_DIR/chrono_flutter.pid"
LOG_FILE="$STATE_DIR/chrono_flutter.log"
DEFINES="$ROOT/config/dart_defines.local.json"
mkdir -p "$STATE_DIR"

if [[ "$(uname)" != "Darwin" ]]; then
  echo "Fehler: Dieses Skript laeuft nur auf macOS (Xcode und iOS-Simulator noetig)." >&2
  exit 1
fi

if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
  echo "Es laeuft bereits eine Chrono-Flutter-Sitzung (PID $(cat "$PID_FILE"))." >&2
  echo "Nutze ./scripts/hot_reload.sh oder beende sie zuerst mit q in ihrem Terminal." >&2
  exit 1
fi

WANTED="${1:-}"

# UDID eines Simulators nach Name und Zustand suchen.
find_udid() {
  local name_filter="$1" state_filter="$2"
  xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, sys
name_filter, state_filter = sys.argv[1], sys.argv[2]
data = json.load(sys.stdin)["devices"]
hits = []
for runtime, devices in data.items():
    if "iOS" not in runtime:
        continue
    for d in devices:
        if name_filter and d["name"] != name_filter:
            continue
        if not name_filter and not d["name"].startswith("iPhone"):
            continue
        if state_filter and d["state"] != state_filter:
            continue
        hits.append((runtime, d["udid"]))
hits.sort()
print(hits[-1][1] if hits else "")
' "$name_filter" "$state_filter"
}

UDID="$(find_udid "$WANTED" "Booted")"
if [[ -z "$UDID" ]]; then
  UDID="$(find_udid "$WANTED" "")"
  if [[ -z "$UDID" ]]; then
    echo "Fehler: Kein passender iOS-Simulator gefunden${WANTED:+ fuer \"$WANTED\"}." >&2
    echo "Verfuegbare Geraete: xcrun simctl list devices available" >&2
    exit 1
  fi
  echo "Boote Simulator $UDID ..."
  xcrun simctl boot "$UDID" || true
fi
open -a Simulator

ARGS=(run -d "$UDID" --pid-file "$PID_FILE")
if [[ -f "$DEFINES" ]]; then
  ARGS+=("--dart-define-from-file=$DEFINES")
else
  echo "Hinweis: $DEFINES fehlt, die App startet ohne lokale dart-defines." >&2
fi

: > "$LOG_FILE"
echo "Starte: flutter ${ARGS[*]}"
echo "Log: $LOG_FILE"

cleanup() { rm -f "$PID_FILE"; }
trap cleanup EXIT

flutter "${ARGS[@]}" 2>&1 | tee -a "$LOG_FILE"
