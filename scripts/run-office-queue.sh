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
# قاعدة: الأمر مايتحسبش «خلص» غير لما نعرف نتيجة تشغيله.
#  - ok       : اتنفّذ بنجاح → ميتكررش
#  - fail     : فشل حقيقي (قطع، خطأ في الكود) → محاولة تانية، بحد أقصى مرتين
#  - blocked  : حاجز من بره (كوته الموديل / 429) → يتعاد في أول إقلاع بعده من غير ما يتحسب عليه
#
# سياسة الموديل (قرار أحمد، ١٦ ديسمبر ٢٠٢٦ ١٠:٣٩ م): الافتراضي موديل خفيف لكل
# المكتب، والأمر التقيل بيطلب القوي بنفسه بسطر "# model: <اسم الموديل>" في أول الأمر.
#
# التعامل مع الـ429:
#  - لو الرسالة بتقول «per minute» / input_token_count (حد الدقيقة) → نستنى الدقيقة
#    تعدي ونعيد نفس الموديل، لأن تبديل الموديل مش بيحل حد بالدقيقة.
#  - لو حاجز تاني (كوته يومية) → ننزل على السلّم: 3.8-flash وبعده groq.
#  - ملاحظة: مدخلات النداء الواحد في المكتب كبيرة (~٨٠ ألف توكن)، وحد الدقيقة في
#    الموديل الخفيف ٢٥٠ ألف، يعني ٣ نداءات في الدقيقة بتعدّيه. عشان كده الاستنان.
LADDER="gemini-3.8-flash| openai/gpt-oss-120b|groq"
mkdir -p "$H/memories/inbox/dispatched" "$H/memories/inbox/status"
if ! command -v hermes >/dev/null 2>&1; then
  echo "hermes not on PATH - inbox left for the next run"
  exit 0
fi
for f in "$H"/memories/inbox/*.md; do
  [ -f "$f" ] || continue
  b="$(basename "$f")"
  st="$H/memories/inbox/status/$b"
  tries_file="$H/memories/inbox/status/$b.tries"
  tries="$(cat "$tries_file" 2>/dev/null || echo 0)"
  state="$(head -1 "$st" 2>/dev/null || true)"
  if [ -f "$H/memories/inbox/dispatched/$b" ]; then
    case "$state" in
      ok)
        rm -f "$f"; echo "already done (ok), removed resurrected copy: $b"; continue ;;
      blocked*)
        echo "previous attempt was blocked ($state) - retrying $b" ;;
      fail*)
        if [ "$tries" -lt 2 ]; then
          echo "previous attempt failed ($state) - retry $((tries + 1)) of 2 for $b"
          echo $((tries + 1)) > "$tries_file"
        else
          rm -f "$f"; echo "gave up after 2 failed attempts: $b"; continue
        fi ;;
      *)
        rm -f "$f"; echo "already dispatched (no status recorded), removed resurrected copy: $b"; continue ;;
    esac
  fi
  # أول سطر في أمر الشغل يقدر يحدد البروفايل: "profile: platform"
  prof="$(head -1 "$f" | sed -n 's/^profile:[[:space:]]*\([a-z0-9_-]*\).*/\1/p')"
  [ -n "$prof" ] || prof="joker"
  # وسطر "# model:" بيحدد موديل الأمر (للشغل التقيل بس)
  model="$(head -5 "$f" | sed -n 's/^#\?[[:space:]]*model:[[:space:]]*\([A-Za-z0-9._\/-]*\).*/\1/p' | head -1)"
  echo "dispatch: $b -> profile $prof${model:+ (model $model)}"
  echo "dispatch $b -> $prof${model:+ model=$model} at $(date -u +%FT%TZ)" >> "$H/memories/inbox/dispatch.log"
  setsid nohup bash -c '
    prof="$1"; order="$2"; st="$3"; log="$4"; model="$5"; ladder="$6"
    WAIT="${OFFICE_TPM_WAIT:-90}"
    run_one() {   # $1=موديل  $2=مزوّد  $3=مهلة  $4=ملف الخرج
      if [ -n "$1" ] && [ -n "$2" ]; then
        timeout "$3" hermes -p "$prof" --provider "$2" -m "$1" -z "$order" > "$4" 2>&1
      elif [ -n "$1" ]; then
        timeout "$3" hermes -p "$prof" -m "$1" -z "$order" > "$4" 2>&1
      else
        timeout "$3" hermes -p "$prof" -z "$order" > "$4" 2>&1
      fi
    }
    failed() { printf "%s" "$(cat "$out")" | grep -qiE "HTTP 429|quota|rate.?limit"; }
    perminute() { printf "%s" "$(cat "$out")" | grep -qiE "per minute|per_minute|input_token_count|tokens per minute|TPM"; }
    out="/tmp/office-order-$$.log"
    echo "--- attempt 1 model=${model:-profile-default} at $(date -u +%FT%TZ)" >> "$log"
    if [ -n "$model" ]; then run_one "$model" "" 5400 "$out"; else run_one "" "" 5400 "$out"; fi
    rc=$?
    cat "$out" >> "$log"
    set -- $ladder
    n=0; waited=0
    while failed; do
      n=$((n + 1))
      [ "$n" -gt 3 ] && break
      if [ "$waited" = "0" ] && perminute; then
        waited=1
        echo "--- per-minute limit hit: waiting ${WAIT}s then retrying the same model at $(date -u +%FT%TZ)" >> "$log"
        sleep "$WAIT"
        run_one "$model" "" 5400 "$out"
        rc=$?
        cat "$out" >> "$log"
        continue
      fi
      [ $# -eq 0 ] && break
      entry="$1"; shift
      m="${entry%%|*}"; p="${entry#*|}"
      echo "--- attempt $((n + 1)) model=$m${p:+ ($p)} after a quota/429 block at $(date -u +%FT%TZ)" >> "$log"
      run_one "$m" "$p" 2400 "$out"
      rc=$?
      cat "$out" >> "$log"
    done
    last="$(cat "$out")"
    if printf "%s" "$last" | grep -qiE "HTTP 429|quota|rate.?limit"; then
      printf "blocked:quota %s\n" "$(date -u +%FT%TZ)" > "$st"
    elif [ $rc -ne 0 ] || printf "%s" "$last" | grep -qiE "Response truncated due to output length|Traceback|API call failed"; then
      printf "fail:rc=%s %s\n" "$rc" "$(date -u +%FT%TZ)" > "$st"
    else
      printf "ok %s\n" "$(date -u +%FT%TZ)" > "$st"
    fi
    echo "exit=$rc" >> "$log"
  ' _ "$prof" "$(cat "$f")" "$st" "$H/memories/inbox/dispatch.log" "$model" "$LADDER" >/dev/null 2>&1 &
  sleep 1
  mv "$f" "$H/memories/inbox/dispatched/" 2>/dev/null && echo "dispatched -> dispatched/"
done

echo "queue done"
exit 0
