#!/usr/bin/env bash
# Pull the last saved office (memories, projects, corpus, configs) from the
# private state repo into $HOME/.hermes. Uses a write-scoped deploy key, so the
# key can only touch this one repo. Falls back to a bare install.
set -euo pipefail
STATE_TOKEN="$(printf '%s' "${STATE_TOKEN:-}" | tr -d '\r\n')"
STATE_REPO="$(printf '%s' "${STATE_REPO:-}" | tr -d '\r\n')"
mkdir -p "$HOME/.hermes"
if [ -z "${STATE_REPO:-}" ] || { [ -z "${STATE_TOKEN:-}" ] && [ -z "${STATE_KEY:-}" ]; }; then
  echo "no STATE_REPO/STATE_TOKEN - starting with an empty office"; exit 0
fi
if [ -n "${STATE_TOKEN:-}" ]; then
  URL="https://x-access-token:${STATE_TOKEN}@github.com/${STATE_REPO}.git"
else
  mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
  printf '%s' "$STATE_KEY" | base64 -d > "$HOME/.ssh/id_ed25519"
  chmod 600 "$HOME/.ssh/id_ed25519"
  ssh-keyscan -t ed25519 github.com >> "$HOME/.ssh/known_hosts" 2>/dev/null || true
  export GIT_SSH_COMMAND="ssh -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$HOME/.ssh/known_hosts -i $HOME/.ssh/id_ed25519"
  URL="git@github.com:${STATE_REPO}.git"
fi
rm -rf /tmp/state
echo "state token length: ${#STATE_TOKEN}, repo: ${STATE_REPO}"
if ! git clone --depth 1 --branch state "$URL" /tmp/state > /tmp/clone.log 2>&1; then
  echo "state branch missing - empty office. git said:"
  sed -E 's#x-access-token:[^@]*#x-access-token:***#g' /tmp/clone.log | head -6
  exit 0
fi
git -C /tmp/state log -1 --format="%cI  %s" > /tmp/state/.state_head 2>/dev/null || true
rm -rf /tmp/state/.git
cp -a /tmp/state/. "$HOME/.hermes"/
echo "state restored: $(find "$HOME/.hermes" -type f | wc -l) files"
