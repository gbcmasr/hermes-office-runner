#!/usr/bin/env bash
# Pull the last saved office (memories, projects, corpus, configs) from the
# private state repo into $HOME/.hermes. Falls back to a bare install.
set -euo pipefail
mkdir -p "$HOME/.hermes"
if [ -z "${STATE_REPO:-}" ] || [ -z "${STATE_TOKEN:-}" ]; then
  echo "no STATE_REPO/STATE_TOKEN — starting with an empty office"; exit 0
fi
URL="https://x-access-token:${STATE_TOKEN}@github.com/${STATE_REPO}.git"
git clone --depth 1 --branch state "$URL" /tmp/state 2>/dev/null || { echo "state branch missing — empty office"; exit 0; }
rm -rf /tmp/state/.git
cp -a /tmp/state/. "$HOME/.hermes"/
echo "state restored: $(find "$HOME/.hermes" -type f | wc -l) files"
