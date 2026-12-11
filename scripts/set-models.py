#!/usr/bin/env python3
"""Office model migration: legacy lite model -> Gemini 4 Hydrogen (free tier).

Runs at boot right after the state restore. Idempotent and self-retiring: it
only rewrites a config that still points at a legacy model, so a later
deliberate model change is never undone by a reboot.
"""
import glob
import os
import re

LEGACY = {
    "gemini-3.5-flash-lite",
    "gemini-3.1-flash-lite",
    "gemini-3.6-flash",
    "gemini-3.5-flash",
}
NEW = "gemini-4-hydrogen"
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
    if cur not in LEGACY:
        print("skip %s: model=%s" % (path, cur))
        rows.append((path, cur, "unchanged"))
        continue
    new = ROOT_RE.sub("model: " + NEW, text, count=1)
    new = PROF_RE.sub(lambda mm: mm.group(0).replace(cur, NEW), new, count=1)
    new = FB_RE.sub(FALLBACKS, new, count=1)
    with open(path, "w", encoding="utf-8") as f:
        f.write(new)
    print("set  %s: %s -> %s" % (path, cur, NEW))
    rows.append((path, NEW, "migrated"))

print("--- office model map ---")
for path, model, state in rows:
    label = os.path.basename(os.path.dirname(path)) if "/profiles/" in path else "gateway(default)"
    print("%-12s %-22s %s" % (label, model, state))
