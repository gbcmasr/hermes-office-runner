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

def project_row(slug: str) -> tuple:
    """One table row for a project folder: real numbers, or an honest zero."""
    proj = home / "memories" / "projects" / slug
    if not proj.is_dir():
        return ("| %s | 0 | 0 | — | مفيش ملف |" % slug, 0)
    files = [f for f in proj.rglob("*") if f.is_file() and f.name != "README.md"]
    art = [f for f in files if not f.name.startswith("_")]
    if not files:
        return ("| %s | 0 | 0 | — | مفيش ملف |" % slug, 0)
    newest = max(files, key=lambda f: f.stat().st_size)
    size = sum(f.stat().st_size for f in files)
    return ("| %s | %d | %s | `%s` | %s |" % (
        slug, len(files), format(size, ","), newest.relative_to(home),
        "فيه ملفات" if art else "مفيش أثر حقيقي"), len(art))

# Every active project from the registry gets a line, even with zero files.
registry = home / "memories" / "projects" / "_REGISTRY.md"
slugs = []
if registry.exists():
    for line in registry.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line.startswith("|") or "---" in line or "المشروع" in line:
            continue
        cells = [c.strip().strip("`") for c in line.strip("|").split("|")]
        if len(cells) >= 2 and cells[1] and cells[1] != "-":
            slugs.append(cells[1])
for slug in slugs:
    row, n = project_row(slug)
    rows.append(row)
    total += n

# Any project folder that exists but is not in the registry still gets counted.
for proj in sorted(p for p in (home / "memories" / "projects").glob("*") if p.is_dir()):
    if proj.name in slugs:
        continue
    row, n = project_row(proj.name)
    rows.append(row)
    total += n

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
