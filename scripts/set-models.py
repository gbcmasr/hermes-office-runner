#!/usr/bin/env python3
"""Office model policy: light model by default, strong model only for heavy orders.

Ahmed's decision, 16 Dec 2026 10:39 PM (option 1 of two): the office goes back to
the light free model for everyday work, and the strong model is used only when a
heavy order asks for it. Heavy orders carry a `# model: gemini-4-hydrogen` header
that scripts/run-office-queue.sh reads; nothing here needs to change for them.

Runs at boot right after the state restore. Idempotent and narrow: it only
rewrites a config whose model is still the strong one, so a later deliberate
change to any other model is never undone by a reboot.
"""
import glob
import os
import re

STRONG = "gemini-4-hydrogen"
LIGHT = "gemini-3.5-flash-lite"
FALLBACKS = """fallback_providers:
  - provider: google
    model: gemini-3.8-flash
  - provider: google
    model: gemini-3.6-flash
  - provider: groq
    model: openai/gpt-oss-120b
  - provider: groq
    model: openai/gpt-oss-20b
"""
FB_RE = re.compile(r"(?ms)^fallback_providers:\n(?:[ \t]+.*\n|\n)*")
ROOT_RE = re.compile(r"(?m)^model:[ \t]*(\S+)[ \t]*$")
PROF_RE = re.compile(r"(?m)^[ \t]+default:[ \t]*(\S+)[ \t]*$")

HOME = os.path.expanduser("~/.hermes")
targets = [os.path.join(HOME, "config.yaml")]
targets += sorted(glob.glob(os.path.join(HOME, "profiles", "*", "config.yaml")))

rows = []
for path in targets:
    if not os.path.isfile(path):
        continue
    with open(path, encoding="utf-8") as f:
        text = f.read()
    m = ROOT_RE.search(text) or PROF_RE.search(text)
    cur = m.group(1) if m else None
    if cur != STRONG:
        print("skip %s: model=%s" % (path, cur))
        rows.append((path, cur, "unchanged"))
        continue
    if PROF_RE.search(text):
        new = PROF_RE.sub(lambda mm: mm.group(0).replace(cur, LIGHT), text, count=1)
    else:
        new = ROOT_RE.sub("model: " + LIGHT, text, count=1)
    if FB_RE.search(new):
        new = FB_RE.sub(FALLBACKS, new, count=1)
    with open(path, "w", encoding="utf-8") as f:
        f.write(new)
    print("set  %s: %s -> %s" % (path, cur, LIGHT))
    rows.append((path, LIGHT, "migrated"))

print("--- office model map ---")
for path, model, state in rows:
    label = os.path.basename(os.path.dirname(path)) if "/profiles/" in path else "gateway(default)"
    print("%-12s %-22s %s" % (label, model, state))
