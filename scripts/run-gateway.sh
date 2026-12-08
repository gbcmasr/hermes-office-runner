#!/usr/bin/env bash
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
