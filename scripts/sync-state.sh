#!/usr/bin/env bash
# Save the office to the private state repo (incremental: clone, copy, commit, push).
# Excluded on purpose: .git, .env, logs, sessions, cache, auth.json (credentials are
# rebuilt from Actions secrets on every boot, so no key ever lands in git).
set -uo pipefail
[ -n "${STATE_REPO:-}" ] && [ -n "${STATE_TOKEN:-}" ] || { echo "no state repo configured"; exit 0; }
WORK=/tmp/statepush; rm -rf "$WORK"
URL="https://x-access-token:${STATE_TOKEN}@github.com/${STATE_REPO}.git"
if git clone -q --depth 1 --branch state "$URL" "$WORK" 2>/dev/null; then
  echo "state branch found"
else
  mkdir -p "$WORK"; git -C "$WORK" init -q -b state; git -C "$WORK" remote add origin "$URL"
fi
git -C "$WORK" config user.email "office@gbc.local"; git -C "$WORK" config user.name "hermes office"
rsync -a --checksum --delete \
  --exclude '.git' --exclude '.env' --exclude 'logs/' --exclude 'sessions/' \
  --exclude 'cache/' --exclude 'auth.json' --exclude '*.lock' --exclude 'kanban/' \
  "$HOME/.hermes/" "$WORK"/
git -C "$WORK" add -A
if git -C "$WORK" diff --cached --quiet; then echo "nothing to save"; exit 0; fi
git -C "$WORK" commit -qm "state ${1:-tick} $(date -u +%FT%TZ)"
git -C "$WORK" push -q origin state && echo "state saved ($(git -C "$WORK" ls-files | wc -l) files)"
