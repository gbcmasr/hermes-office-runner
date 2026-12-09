#!/usr/bin/env bash
# Build memories/STATUS.md out of what is actually in the repo, and fail when
# there is no artifact at all. The gateway refuses to start on a failure.
set -uo pipefail
H="$HOME/.hermes"
python3 - "$H" "$H/memories/STATUS.md" <<'PY'
import sys
from pathlib import Path

home, out = Path(sys.argv[1]), Path(sys.argv[2])
head_file = home / ".state_head"
head = head_file.read_text(encoding="utf-8").strip() if head_file.exists() else "غير معروف"

rows, total = [], 0
for proj in sorted(p for p in (home / "memories" / "projects").glob("*") if p.is_dir()):
    files = [f for f in proj.rglob("*") if f.is_file()]
    art = [f for f in files if not f.name.startswith("_")]
    total += len(art)
    if not files:
        rows.append("| %s | 0 | 0 | — | فاضي |" % proj.name)
        continue
    newest = max(files, key=lambda f: f.stat().st_size)
    size = sum(f.stat().st_size for f in files)
    rows.append("| %s | %d | %s | `%s` | %s |" % (
        proj.name, len(files), format(size, ","), newest.relative_to(home),
        "فيه ملفات" if art else "مفيش أثر حقيقي"))

corpus = home / "memories" / "corpus"
c = len([f for f in corpus.rglob("*") if f.is_file()]) if corpus.exists() else 0

body = ["# حالة المكتب — محسوبة من الملفات، مش من الكلام", "",
        "آخر حفظ لريبو الحالة: `%s`" % head, "",
        "| المشروع | عدد الملفات | الحجم (بايت) | أكبر ملف | الحالة |",
        "|---|---|---|---|---|"]
body += rows or ["| — | 0 | 0 | — | مفيش مشاريع |"]
body += ["", "ملفات المكتبة (corpus): **%d**" % c,
         "إجمالي الملفات اللي بتتعد كأثر: **%d**" % total, "",
         "أي كلام عن حالة لازم يشاور على مسار من الجدول ده. مفيش مسار = «مش عارف»."]

out.parent.mkdir(parents=True, exist_ok=True)
out.write_text("\n".join(body) + "\n", encoding="utf-8")
print("\n".join(body))
sys.exit(0 if (total + c) > 0 else 1)
PY
