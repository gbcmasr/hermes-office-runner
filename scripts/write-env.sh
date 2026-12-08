#!/usr/bin/env bash
set -euo pipefail
ENVF="$HOME/.hermes/.env"
umask 077; touch "$ENVF"
for v in TELEGRAM_BOT_TOKEN TELEGRAM_ALLOWED_USERS GEMINI_API_KEY GOOGLE_API_KEY GROQ_API_KEY; do
  val="${!v:-}"
  [ -n "$val" ] && printf '%s=%s\n' "$v" "$val" >> "$ENVF"
done
chmod 600 "$ENVF"
echo ".env written with $(grep -c '=' "$ENVF") entries"
