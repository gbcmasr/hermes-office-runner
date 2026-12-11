#!/usr/bin/env bash
# طابور المكتب: بيبعت رسايل الـoutbox لأحمد على تليجرام، وبيشغّل أوامر الشغل اللي في الـinbox
# (عبر الجوكر، زي قاعدة المكتب: hermes -p joker -z). آمن: مكررش، ومش بيفشّل الوظيفة.
set +e
export PATH="$HOME/.local/bin:$PATH"

H="$HOME/.hermes"
[ -d "$H" ] || { echo "no office home - skip"; exit 0; }

# ── ١) رسايل جاهزة لأحمد ────────────────────────────────────────────────
mkdir -p "$H/memories/outbox/sent"
for f in "$H"/memories/outbox/*.md; do
  [ -f "$f" ] || continue
  # ملف اتبعت قبل كده ورجع مع الاسترجاع: اتمسح محليًا وميتبعتش تاني
  if [ -f "$H/memories/outbox/sent/$(basename "$f")" ]; then
    rm -f "$f"; echo "already sent, removed resurrected copy: $(basename "$f")"; continue
  fi
  echo "outbox: $(basename "$f")"
  python3 - "$f" "$TELEGRAM_BOT_TOKEN" "$TELEGRAM_ALLOWED_USERS" <<'PY'
import sys, pathlib, urllib.parse, urllib.request
f, token, chat = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "", sys.argv[3] if len(sys.argv) > 3 else ""
if not token or not chat:
    print("no telegram creds - keep in outbox"); sys.exit(1)
text = pathlib.Path(f).read_text(encoding="utf-8")
chunks, cur = [], ""
for line in text.splitlines(True):
    if len(cur) + len(line) > 3400:
        chunks.append(cur); cur = line
    else:
        cur += line
if cur:
    chunks.append(cur)
for i, c in enumerate(chunks, 1):
    data = urllib.parse.urlencode({"chat_id": chat, "text": c, "disable_web_page_preview": "true"}).encode()
    req = urllib.request.Request("https://api.telegram.org/bot%s/sendMessage" % token, data=data)
    try:
        with urllib.request.urlopen(req, timeout=25) as r:
            print("chunk %d sent (%s)" % (i, r.status))
    except Exception as e:
        print("chunk %d failed: %s" % (i, getattr(e, "code", type(e).__name__)))
        sys.exit(1)
PY
  if [ $? -eq 0 ]; then
    mv "$f" "$H/memories/outbox/sent/" 2>/dev/null && echo "sent -> sent/"
  else
    echo "kept in outbox for the next run"
  fi
done

# ── ٢) أوامر شغل تتنفّذ ─────────────────────────────────────────────────
mkdir -p "$H/memories/inbox/dispatched"
if ! command -v hermes >/dev/null 2>&1; then
  echo "hermes not on PATH - inbox left for the next run"
  exit 0
fi
for f in "$H"/memories/inbox/*.md; do
  [ -f "$f" ] || continue
  if [ -f "$H/memories/inbox/dispatched/$(basename "$f")" ]; then
    rm -f "$f"; echo "already dispatched, removed resurrected copy: $(basename "$f")"; continue
  fi
  # أول سطر في أمر الشغل يقدر يحدد البروفايل: "profile: platform"
  prof="$(head -1 "$f" | sed -n 's/^profile:[[:space:]]*\([a-z0-9_-]*\).*/\1/p')"
  [ -n "$prof" ] || prof="joker"
  echo "dispatch: $(basename "$f") -> profile $prof"
  echo "dispatch $(basename "$f") -> $prof at $(date -u +%FT%TZ)" >> "$H/memories/inbox/dispatch.log"
  setsid nohup bash -c 'timeout 5400 hermes -p "$1" -z "$2" >> "$3" 2>&1; echo "exit=$?" >> "$3"' \
    _ "$prof" "$(cat "$f")" "$H/memories/inbox/dispatch.log" >/dev/null 2>&1 &
  sleep 1
  mv "$f" "$H/memories/inbox/dispatched/" 2>/dev/null && echo "dispatched -> dispatched/"
done

echo "queue done"
exit 0
