#!/usr/bin/env python3
"""Reads WoW Forever's class spellbooks from foreverchanges.pro and checks them.

    python3 tools/forever_spells.py            compare with tools/forever-spells.json; exit 1 on a change
    python3 tools/forever_spells.py --update   write the current data as the new baseline

Two reports:
  1. Forever changed: a spell added, removed, or with another level, status or
     rank ids than in the baseline (a patch). Then check the profiles.
  2. ClassCoach disagrees: a profile spell whose `learn` level or rank ids differ
     from the site (read with tools/profile_spells.lua). Talent spells and spells
     found by name are skipped where the site has no level.

The site is a Next.js page: the spellbook sits in its streamed data
(self.__next_f.push), one object per spell with its ranks' Forever spell ids.
"""
import json, os, re, subprocess, sys, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASELINE = os.path.join(ROOT, "tools", "forever-spells.json")
CLASSES = ["mage", "paladin", "priest", "shaman", "warlock"]   # the classes with a ClassCoach profile
URL = "https://foreverchanges.pro/spellbook/{}"

def fetch(cls):
    req = urllib.request.Request(URL.format(cls), headers={"User-Agent": "ClassCoach data check"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read().decode("utf-8")

def stream(html):
    """The page's streamed data as one text (each push is a JSON string literal)."""
    out = []
    for m in re.finditer(r'self\.__next_f\.push\(\[1,("(?:[^"\\]|\\.)*")\]\)', html):
        out.append(json.loads(m.group(1)))
    return "".join(out)

def spells(html, cls):
    text = stream(html)
    starts = [m for m in re.finditer(r'\{"id":"%s-[^"]+","name":"((?:[^"\\]|\\.)*)"' % re.escape(cls), text)]
    book = {}
    for i, m in enumerate(starts):
        end = starts[i + 1].start() if i + 1 < len(starts) else len(text)
        body = text[m.start():end]
        name = json.loads('"%s"' % m.group(1))
        level = re.search(r'"level":(\d+|null)', body)
        status = re.search(r'"status":"([^"]*)"', body)
        ids = sorted({int(x) for x in re.findall(r'"forever":\{"spell_id":(\d+)', body)})
        entry = {"level": int(level.group(1)) if level and level.group(1) != "null" else None,
                 "status": status.group(1) if status else None, "ids": ids}
        old = book.get(name)
        if old:   # the same spell listed twice (e.g. in two tabs): merge
            entry["ids"] = sorted(set(old["ids"]) | set(ids))
            entry["level"] = old["level"] if old["level"] is not None else entry["level"]
        book[name] = entry
    return book

def profiles():
    """Every profile spell: class, key, learn level, rank ids (from the Lua files)."""
    out = subprocess.run(["lua5.1", os.path.join(ROOT, "tools", "profile_spells.lua")], cwd=ROOT,
                         capture_output=True, text=True, check=True).stdout
    rows = []
    for line in out.splitlines():
        cls, key, learn, ids = line.split("|")
        rows.append((cls.lower(), key, int(learn) if learn else None, [int(x) for x in ids.split(",") if x]))
    return rows

def main():
    update = "--update" in sys.argv
    current = {cls: spells(fetch(cls), cls) for cls in CLASSES}
    for cls, book in current.items():
        if len(book) < 20:
            print(f"{cls}: only {len(book)} spells read: the site's page changed, fix the parser")
            return 2
    if update:
        with open(BASELINE, "w") as f:
            json.dump(current, f, indent=1, sort_keys=True)
            f.write("\n")
        print("baseline written:", ", ".join(f"{c} {len(b)}" for c, b in current.items()))
        return 0
    problems = []
    base = json.load(open(BASELINE)) if os.path.exists(BASELINE) else {}
    for cls, book in current.items():
        old = base.get(cls, {})
        for name in sorted(set(book) | set(old)):
            a, b = old.get(name), book.get(name)
            if a == b: continue
            if a is None: problems.append(f"Forever {cls}: new spell {name} (level {b['level']}, {b['status']})")
            elif b is None: problems.append(f"Forever {cls}: spell gone: {name}")
            else: problems.append(f"Forever {cls}: {name} changed: {a} -> {b}")
    for cls, key, learn, ids in profiles():
        b = current.get(cls, {}).get(key)
        if b is None:
            continue   # a racial, or a spell the site lists under another name
        if learn is not None and b["level"] is not None and learn != b["level"]:
            problems.append(f"ClassCoach {cls}: {key} learn = {learn}, Forever's level is {b['level']}")
        missing = [i for i in ids if b["ids"] and i not in b["ids"]]
        if missing:
            problems.append(f"ClassCoach {cls}: {key} has ids the site does not list: {missing}")
    for p in problems: print(p)
    print(f"{len(problems)} difference(s)" if problems else "Forever's spellbooks match the baseline and the profiles.")
    return 1 if problems else 0

if __name__ == "__main__":
    sys.exit(main())
