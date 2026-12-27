#!/usr/bin/env python3
"""Reads WoW Forever's class spellbooks from foreverchanges.pro (client data) for ClassCoach.

    python3 tools/forever_spells.py            is ClassCoach/Data/Spells.lua still what the site says?
                                               prints each difference; exit 1 when there is one
    python3 tools/forever_spells.py --write    writes ClassCoach/Data/Spells.lua from the site

Compared: rank ids, level, cooldown and "is a talent". Never the site's own label for a
spell ("changed", "new"): it turned the daily check red for 16 days over a spell no
profile uses, while a cooldown that did matter changed unseen.

The site is a Next.js page: the spellbook sits in its streamed data (self.__next_f.push),
one JSON object per spell with its ranks. If the site cannot be read, the run warns and
passes: that is not a change. A page that reads but holds no spellbook exits 2.
"""
import json, os, re, sys, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TABLE = os.path.join(ROOT, "ClassCoach", "Data", "Spells.lua")
PROFILE = os.path.join(ROOT, "ClassCoach", "Profiles", "{}.lua")
CLASSES = ["warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid"]
URL = os.environ.get("SPELLBOOK_URL", "https://foreverchanges.pro/spellbook/{}")   # or saved pages: file:///.../{}.html

# How you get a spell the trainer does not sell. The site has a trainer price for every
# spell he does sell; a spell above level 1 without one is a class quest's, except these.
# That is an inference: look a new one up before the coach names a quest for it.
BOOKS = {"Prayer of Fortitude", "Prayer of Shadow Protection", "Arcane Brilliance", "Gift of the Wild",
         "Tranquilizing Shot", "Polymorph: Cow", "Deadly Poison V"}
# No price, and no guide says where it comes from (Comprehend Scroll: a guide says the trainer).
UNKNOWN = {"Lacerate", "Lightwell", "Comprehend Scroll", "Felfire", "Teleport: Dalaran", "Portal of Summoning"}
# Quests the prices do not show: the Imp's is at level 1, and the druid's cat spells and
# Growl come with the form's quest although the site lists a price.
QUESTS = {"Summon Imp", "Cat Form", "Claw", "Prowl", "Rip", "Growl"}

def fetch(cls):
    req = urllib.request.Request(URL.format(cls), headers={"User-Agent": "spellbook-check/1.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read().decode("utf-8")

def stream(html):
    """The page's streamed data as one text (each push is a JSON string literal)."""
    return "".join(json.loads(m.group(1)) for m in re.finditer(r'self\.__next_f\.push\(\[1,("(?:[^"\\]|\\.)*")\]\)', html))

def seconds(text):
    m = isinstance(text, str) and re.match(r"([\d.]+) (sec|min|hr|hour)", text)
    return float(m[1]) * {"sec": 1, "min": 60, "hr": 3600, "hour": 3600}[m[2]] if m else None

def spells(html, cls):
    """{name: {ids, level, cooldown, talent, taughtBy}} of one class: trainer spells ("paladin-...")
    and the ones only a talent gives ("calc-paladin-retribution-...")."""
    text, decoder, book = stream(html), json.JSONDecoder(), {}
    at = text.find('"prices":{')
    prices = decoder.raw_decode(text, at + len('"prices":'))[0] if at >= 0 else {}
    for m in re.finditer(r'\{"id":"(?:calc-)?%s-[^"]+","name":' % cls, text):
        try:
            obj, _ = decoder.raw_decode(text, m.start())
        except ValueError:
            continue
        # a "rank" with no text and no cost is an effect (Reincarnation's 21169), not a spell you cast
        ranks = [r["forever"] for r in obj.get("ranks") or [] if isinstance(r, dict) and isinstance(r.get("forever"), dict)]
        ranks = [r for r in ranks if isinstance(r.get("spell_id"), int) and (r.get("text") or r.get("cost"))]
        name = obj.get("name")
        if not isinstance(name, str) or not ranks:
            continue
        # the same name twice is one spell for ClassCoach (Lash of Pain, of the Succubus and the Incubus)
        spell = book.setdefault(name, {"ids": [], "level": None, "cooldown": None, "talent": obj.get("status") == "talent", "taughtBy": None})
        spell["ids"] += [r["spell_id"] for r in ranks if r["spell_id"] not in spell["ids"]]
        levels = [n for n in [obj.get("level"), *(r.get("level") for r in ranks), spell["level"]] if isinstance(n, int)]
        spell["level"] = min(levels) if levels else None
        spell["cooldown"] = spell["cooldown"] or next(filter(None, (seconds(r.get("cooldown")) for r in ranks)), None)
        if obj.get("pet"): spell["taughtBy"] = "demon"
        elif name in BOOKS: spell["taughtBy"] = "book"
        elif name in QUESTS: spell["taughtBy"] = "quest"
        elif spell["level"] != 1 and not spell["talent"] and str(ranks[0]["spell_id"]) not in prices:
            spell["taughtBy"] = "unknown" if name in UNKNOWN else "quest"
    if len(book) < 20 or not prices:
        raise SystemExit(f"{cls}: {len(book)} spells and {len(prices)} prices read: the site's page changed, fix the parser")
    return book

def row(name, s):
    parts = ["ids = { %s }" % ", ".join(map(str, s["ids"]))]
    if s["level"] is not None: parts.append(f"level = {s['level']}")
    if s["cooldown"]: parts.append(f"cooldown = {s['cooldown']:g}")
    if s["talent"]: parts.append("talent = true")
    if s["taughtBy"]: parts.append(f'taughtBy = "{s["taughtBy"]}"')
    return f"    [{json.dumps(name, ensure_ascii=False)}] = {{ {', '.join(parts)} }},"

HEAD = """-- Every class spell in WoW Forever. Generated by tools/forever_spells.py --write from
-- foreverchanges.pro (client data); do not edit by hand.
--   ids       every rank, lowest first
--   level     when you can learn the first rank; missing for a talent without a row of its own
--   cooldown  in seconds, before talents
--   talent    the first rank comes from a talent point
--   taughtBy  not sold by the trainer: "quest", "book", "demon" (a spell of the Warlock's demon),
--             or "unknown": no source says how you get it, so do not tell the player
local _, ns = ...

ns.SpellData = {
"""

def write(current):
    out = [HEAD.rstrip("\n")]
    for cls, book in current.items():
        out += [f"  {cls.upper()} = {{", *(row(name, book[name]) for name in sorted(book)), "  },"]
    with open(TABLE, "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n}\n")

def table():
    """The table as it is now, read back from the lines row() writes."""
    out, cls = {}, None
    for line in open(TABLE, encoding="utf-8"):
        if m := re.match(r"  ([A-Z]+) = \{$", line): cls = out.setdefault(m[1].lower(), {})
        elif m := re.match(r'    \["(.+?)"\] = \{ ids = \{ ([\d, ]*) \}(.*) \},$', line):
            def number(field):
                n = re.search(field + r" = ([\d.]+)", m[3])
                return float(n[1]) if n else None
            cls[m[1]] = {"ids": [int(n) for n in m[2].split(", ")], "level": number("level"), "cooldown": number("cooldown"), "talent": "talent = true" in m[3]}
    return out

def differences(old, new):
    for cls, book in new.items():
        path = PROFILE.format(cls.capitalize())
        profile = open(path, encoding="utf-8").read() if os.path.exists(path) else ""
        for name in sorted(set(book) | set(old.get(cls, {}))):
            a, b = old.get(cls, {}).get(name), book.get(name)
            what = "new" if a is None else "gone" if b is None else ", ".join(
                f"{k} {a[k]} -> {b[k]}" for k in ("ids", "level", "cooldown", "talent") if a[k] != b[k])
            if what: yield f'"{name}"' in profile, f"{cls.capitalize()} {name}: {what}"

def main():
    try:
        pages = {cls: fetch(cls) for cls in CLASSES}
    except Exception as e:   # the site is down or slow: say so, it is not a Forever change
        print(f"::warning::could not read foreverchanges.pro ({e}); nothing compared today")
        return 0
    try:
        current = {cls: spells(page, cls) for cls, page in pages.items()}
    except SystemExit as e:
        print(e)
        return 2
    if "--write" in sys.argv:
        write(current)
        print("written:", ", ".join(f"{c} {len(b)}" for c, b in current.items()))
        return 0
    found = sorted(differences(table(), current), reverse=True)   # a profile's own spells first
    for used, text in found: print(text + ("   <- a profile uses it" if used else ""))
    print(f"{len(found)} difference(s). After reading them: python3 tools/forever_spells.py --write" if found else "Data/Spells.lua is what the site says.")
    return 1 if found else 0

if __name__ == "__main__":
    sys.exit(main())
