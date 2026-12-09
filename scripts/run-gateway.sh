#!/usr/bin/env bash
# HALT guard: while OFFICE_HALT exists, never start the gateway (no Telegram traffic).
if [ -f "${GITHUB_WORKSPACE:-$PWD}/OFFICE_HALT" ]; then
  echo "OFFICE HALTED at $(date -u +%FT%TZ) - gateway not started (see OFFICE_HALT)"
  bash scripts/sync-state.sh final || true
  exit 0
fi
# Evidence gate: the office may only speak when it can show files. No artifacts = no gateway.
if ! bash scripts/status-check.sh; then
  echo "NO EVIDENCE: no artifact files in the office - gateway will not start"
  touch "${GITHUB_WORKSPACE:-$PWD}/NO_EVIDENCE"
  bash scripts/sync-state.sh final || true
  exit 0
fi
# Run the gateway for ~5h40m, syncing state every 5 minutes and restarting the
# process if it dies. GitHub kills the job at 6h; the workflow then dispatches
# the next run, so the office is never down for more than a couple of minutes.
set -uo pipefail
export PATH="$HOME/.local/bin:$PATH"
END=$(( $(date +%s) + 20400 ))          # 5h40m
LAST_SYNC=0
while [ "$(date +%s)" -lt "$END" ]; do
  hermes gateway run >> "$HOME/.hermes/logs/gateway.log" 2>&1 &
  GW=$!
  # Status lines only (never message content): did Telegram connect, and why not.
  START_LINE=$(wc -l < "$HOME/.hermes/logs/gateway.log" 2>/dev/null || echo 0)
  CONNECTED=0
  for i in $(seq 1 90); do
    if tail -n +$((START_LINE+1)) "$HOME/.hermes/logs/gateway.log" 2>/dev/null | grep -q "telegram connected"; then
      echo "TELEGRAM: connected at $(date -u +%FT%TZ)"; CONNECTED=1; break
    fi
    sleep 2
  done
  if [ "$CONNECTED" = "0" ]; then
    echo "TELEGRAM: NOT connected after 180s - adapter lines follow (token-masked):"
    tail -n +$((START_LINE+1)) "$HOME/.hermes/logs/gateway.log" 2>/dev/null \
      | grep -iE "telegram" \
      | sed -E 's/[0-9]{6,12}:[A-Za-z0-9_-]{25,}/<BOT_TOKEN>/g' | head -20
  fi
  while kill -0 "$GW" 2>/dev/null && [ "$(date +%s)" -lt "$END" ]; do
    sleep 20
    NOW=$(date +%s)
    if [ $(( NOW - LAST_SYNC )) -ge 300 ]; then
      bash scripts/sync-state.sh tick || true
      LAST_SYNC=$NOW
    fi
  done
  kill "$GW" 2>/dev/null || true
  wait "$GW" 2>/dev/null || true
  bash scripts/sync-state.sh restart || true
  [ "$(date +%s)" -lt "$END" ] && { echo "gateway exited — restarting in 10s"; sleep 10; }
done
# The window is over: end cleanly so the job succeeds and the final state save
# + next-run dispatch still run. Without this the last test returns 1 and the
# whole run is marked failed, skipping "Save state one last time".
echo "window finished at $(date -u +%FT%TZ) - exiting clean"
exit 0
