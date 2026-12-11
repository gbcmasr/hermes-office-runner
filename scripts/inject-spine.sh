#!/usr/bin/env bash
# يحط «ملف المشاريع المشترك» في أول قواعد كل وكيل قبل ما الجيت واي يقوم،
# وبيتأكد إن memories/PROJECTS.md موجود. آمن: مكررش، ومش بيفشّل الوظيفة.
set +e

H="$HOME/.hermes"
MARK="<!-- PROJECTS-SPINE -->"

[ -d "$H" ] || { echo "no office home - skip"; exit 0; }

read -r -d '' RULE <<'RULE_EOF'
## قبل أي رد: ملف المشاريع المشترك (أحمد، ١١ ديسمبر ٢٠٢٦)
قبل ما ترد على أحمد أو توزّع مهمة، اقرأ `memories/PROJECTS.md`.
- ممنوع تسأله عن «رقم ملف» ولا «المشروع إيه» ولا «فين الملف» — كله مكتوب هناك.
- كلامه زي «تاج» أو «بن علي» أو «القناة» أو «الموشن» = سطر في جدول الملف؛ افتح مجلد المشروع وكمّل. مفيش سؤال.
- مفيش مطابقة؟ سؤال واحد بس ومعاه ٢-٣ احتمالات من الجدول.
- أي كلام عن حالة يشاور على مسار ملف موجود جوّه مجلد المشروع.
RULE_EOF

if [ ! -s "$H/memories/PROJECTS.md" ]; then
  mkdir -p "$H/memories"
  cat > "$H/memories/PROJECTS.md" <<'STUB_EOF'
# ملف المشاريع المشترك

الملف الكامل لسه ما وصلش. لحد ما يوصل:
- كل مشروع له مجلد تحت `memories/projects/<المشروع>/`، واقرأ ملفاته قبل أي رد.
- ممنوع تسأل أحمد عن «رقم ملف» ولا «المشروع إيه» ولا «فين الملف».
- مفيش مطابقة؟ سؤال واحد بس.
STUB_EOF
  echo "stub written: memories/PROJECTS.md"
fi

ensure() {
  f="$1"
  [ -f "$f" ] || return 0
  grep -q "PROJECTS-SPINE" "$f" && return 0
  { printf '%s\n%s\n\n' "$MARK" "$RULE"; cat "$f"; } > "$f.tmp" && mv "$f.tmp" "$f" && echo "rule -> ${f#$H/}"
}

ensure "$H/AGENTS.md"
ensure "$H/SOUL.md"
ensure "$H/memories/MEMORY.md"
for prof in "$H"/profiles/*/; do
  [ -d "$prof" ] || continue
  ensure "${prof}SOUL.md"
  ensure "${prof}memories/MEMORY.md"
done

echo "spine injection done"
exit 0
