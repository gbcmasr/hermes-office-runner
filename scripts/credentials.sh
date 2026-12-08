#!/usr/bin/env bash
# Rebuild the Gemini credential pool from Actions secrets (nothing stored in git).
set -uo pipefail
export PATH="$HOME/.local/bin:$PATH"
[ -n "${GEMINI_API_KEY:-}" ] && hermes auth add gemini --type api-key --api-key "$GEMINI_API_KEY" --label "project 1" >/dev/null 2>&1 || true
[ -n "${GEMINI_API_KEY_2:-}" ] && hermes auth add gemini --type api-key --api-key "$GEMINI_API_KEY_2" --label "project 2" >/dev/null 2>&1 || true
hermes auth list 2>&1 | grep -cE "gemini|api-key" | sed "s/^/credentials rebuilt: /"
