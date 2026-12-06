#!/usr/bin/env bash
# Loest in der laufenden Chrono-Flutter-Sitzung (gestartet mit
# scripts/sim_run.sh) einen Hot Reload oder Hot Restart aus und prueft das
# Ergebnis anhand des Sitzungs-Logs.
#
# Aufruf:
#   ./scripts/hot_reload.sh            # Hot Reload
#   ./scripts/hot_reload.sh --restart  # Hot Restart
#
# Exit-Codes: 0 Erfolg, 1 Fehler beim Neuladen, 2 keine laufende Sitzung,
# 3 keine Rueckmeldung innerhalb des Zeitlimits.

set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PID_FILE="$ROOT/.dart_tool/chrono_flutter.pid"
LOG_FILE="$ROOT/.dart_tool/chrono_flutter.log"
TIMEOUT_SECONDS="${HOT_RELOAD_TIMEOUT:-60}"

MODE="reload"
SIGNAL="USR1"
if [[ "${1:-}" == "--restart" ]]; then
  MODE="restart"
  SIGNAL="USR2"
fi

if [[ ! -f "$PID_FILE" ]]; then
  echo "Keine laufende Chrono-Flutter-Sitzung gefunden ($PID_FILE fehlt)." >&2
  echo "Starte sie in einem eigenen Terminal mit ./scripts/sim_run.sh." >&2
  exit 2
fi

PID="$(cat "$PID_FILE")"
if ! kill -0 "$PID" 2>/dev/null; then
  echo "Die Flutter-Sitzung (PID $PID) laeuft nicht mehr." >&2
  echo "Starte sie neu mit ./scripts/sim_run.sh." >&2
  exit 2
fi

START_LINE=0
[[ -f "$LOG_FILE" ]] && START_LINE="$(wc -l < "$LOG_FILE" | tr -d ' ')"

kill -s "$SIGNAL" "$PID"
echo "Hot ${MODE} an PID $PID gesendet, warte auf Rueckmeldung ..."

if [[ "$MODE" == "reload" ]]; then
  OK_PATTERN='Reloaded [0-9]+ of [0-9]+ libraries'
else
  OK_PATTERN='Restarted application'
fi
ERR_PATTERN='(\.dart:[0-9]+:[0-9]+: Error:|Hot reload was rejected|Hot restart failed|Try performing a hot restart|Compilation failed|requires a full restart)'

for ((i = 0; i < TIMEOUT_SECONDS * 2; i++)); do
  sleep 0.5
  NEW="$(tail -n "+$((START_LINE + 1))" "$LOG_FILE" 2>/dev/null)"
  if grep -Eq "$ERR_PATTERN" <<< "$NEW"; then
    echo "Hot ${MODE} fehlgeschlagen:" >&2
    echo "$NEW" >&2
    exit 1
  fi
  if grep -Eq "$OK_PATTERN" <<< "$NEW"; then
    grep -E "$OK_PATTERN" <<< "$NEW" | tail -n 1
    exit 0
  fi
done

echo "Keine Rueckmeldung nach ${TIMEOUT_SECONDS}s. Letzte Log-Zeilen:" >&2
tail -n 20 "$LOG_FILE" >&2
exit 3
