#!/usr/bin/env bash
# Save the office to the private state repo (incremental: clone, copy, commit, push).
# Auth is a deploy key scoped to that repo only. Excluded on purpose: .git, .env,
# *.env, auth.json, logs, sessions, cache - credentials are rebuilt from Actions
# secrets on every boot, so no key ever lands in git.
set -uo pipefail
STATE_TOKEN="$(printf '%s' "${STATE_TOKEN:-}" | tr -d '\r\n')"
STATE_REPO="$(printf '%s' "${STATE_REPO:-}" | tr -d '\r\n')"
[ -n "${STATE_REPO:-}" ] || { echo "no state repo configured"; exit 0; }
if [ -n "${STATE_TOKEN:-}" ]; then
  URL="https://x-access-token:${STATE_TOKEN}@github.com/${STATE_REPO}.git"
elif [ -n "${STATE_KEY:-}" ]; then
  mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
  [ -f "$HOME/.ssh/id_ed25519" ] || { printf '%s' "$STATE_KEY" | base64 -d > "$HOME/.ssh/id_ed25519"; chmod 600 "$HOME/.ssh/id_ed25519"; ssh-keyscan -t ed25519 github.com >> "$HOME/.ssh/known_hosts" 2>/dev/null || true; }
  URL="git@github.com:${STATE_REPO}.git"
  export GIT_SSH_COMMAND="ssh -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$HOME/.ssh/known_hosts -i $HOME/.ssh/id_ed25519"
else
  echo "no state repo configured"; exit 0
fi
WORK=/tmp/statepush; rm -rf "$WORK"
if git clone -q --depth 1 --branch state "$URL" "$WORK" 2>/dev/null; then
  echo "state branch found"
else
  mkdir -p "$WORK"; git -C "$WORK" init -q -b state; git -C "$WORK" remote add origin "$URL"
fi
git -C "$WORK" config user.email "office@gbc.local"; git -C "$WORK" config user.name "hermes office"
rsync -a --checksum --delete \
  --exclude '.git' --exclude '.env' --exclude '*.env' --exclude 'auth.json' \
  --exclude 'logs/' --exclude 'sessions/' --exclude 'cache/' --exclude '*.lock' \
  --exclude 'kanban/' --exclude 'tirith' --exclude 'models_dev_cache.json' \
  "$HOME/.hermes/" "$WORK"/
git -C "$WORK" add -A
if git -C "$WORK" diff --cached --quiet; then echo "nothing to save"; exit 0; fi
git -C "$WORK" commit -qm "state ${1:-tick} $(date -u +%FT%TZ)"
git -C "$WORK" push -q origin state && echo "state saved ($(git -C "$WORK" ls-files | wc -l) files)"
