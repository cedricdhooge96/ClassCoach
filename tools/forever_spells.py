#!/usr/bin/env python3
"""Reads WoW Forever's class spellbooks from foreverchanges.pro (client data) for ClassCoach.

    python3 tools/forever_spells.py                    is ClassCoach/Data/Spells.lua still what the site says?
                                                       prints what changed; exit 1 when something did
    python3 tools/forever_spells.py --write            writes ClassCoach/Data/Spells.lua from the site
    python3 tools/forever_spells.py --write --news F   the same, and writes the news to file F when something
                                                       changed: the first line is a title (tools/forever_pr.sh)

Compared: everything the table holds. Never the site's own label for a spell ("changed",
"new"): it turned the daily check red for 16 days over a spell no profile uses, while a
cooldown that did matter changed unseen.

Exit 2: the check itself is broken. The site cannot be read, or a page holds no spellbook.

The site is a Next.js page: the spellbook sits in its streamed data (self.__next_f.push),
one JSON object per spell with its ranks.
"""
import datetime, http.client, json, os, re, subprocess, sys, time, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TABLE = os.path.join(ROOT, "ClassCoach", "Data", "Spells.lua")
CLASSES = ["warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid"]
URL = os.environ.get("SPELLBOOK_URL", "https://foreverchanges.pro/spellbook/{}")   # or saved pages: file:///.../{}.html
PAUSE = 30 if URL.startswith("http") else 0   # seconds between two tries

# How you get a spell the trainer does not sell. The site has a trainer price for every
# spell he does sell; a spell above level 1 without one is a class quest's, except these.
# That is an inference: look a new one up before the coach names a quest for it.
BOOKS = {"Prayer of Fortitude", "Prayer of Shadow Protection", "Arcane Brilliance", "Gift of the Wild",
         "Tranquilizing Shot", "Polymorph: Cow", "Deadly Poison V"}
# No price, and no guide says where it comes from (Comprehend Scroll: a guide says the trainer).
UNKNOWN = {"Lacerate", "Lightwell", "Comprehend Scroll", "Felfire", "Teleport: Dalaran", "Portal of Summoning"}
# Quests the prices do not show: the Imp's and Holy Light's (Zbuilds only) are at level 1, and
# the druid's cat spells and Growl come with the form's quest although the site lists a price.
QUESTS = {"Summon Imp", "Holy Light", "Cat Form", "Claw", "Prowl", "Rip", "Growl"}
# The last rank of a spell the trainer sells can lack a price too. A source names a book for
# these (Forever has the item, or Zbuilds says it drops) and a quest for Conjure Water; for
# the others nobody says it.
TOP_RANKS = dict.fromkeys(["Arcane Missiles", "Fireball", "Eviscerate", "Backstab", "Feint", "Holy Light",
                           "Blessing of Might", "Blessing of Wisdom"], "book") | {"Conjure Water": "quest"}
# The site has the client's own level 1, the trainer teaches it at 16 (Warcraft Tavern and Maxroll, read 27 December 2026).
LEVELS = {"Pick Lock": 16}
# The game's own names (UnitRace's second answer). Both kinds of Skyborne are "Skyborne" there.
RACES = {"Night Elf": "NightElf", "Undead": "Scourge", "High Order Skyborne": "Skyborne", "Windshaper Skyborne": "Skyborne"}

class Broken(Exception):
    """The check cannot do its work: not a change of Forever."""

# ---- The site

def fetch(cls):
    req = urllib.request.Request(URL.format(cls), headers={"User-Agent": "spellbook-check/1.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read().decode("utf-8")

def read(cls):
    for tries_left in 2, 1, 0:
        try:
            return spells(fetch(cls), cls)
        except (OSError, ValueError, http.client.HTTPException, Broken) as e:
            if not tries_left: raise Broken(f"{cls}: {e}, three times in a row") from e
            time.sleep(PAUSE)

def stream(html):
    """The page's streamed data as one text (each push is a JSON string literal)."""
    return "".join(json.loads(m.group(1)) for m in re.finditer(r'self\.__next_f\.push\(\[1,("(?:[^"\\]|\\.)*")\]\)', html))

def seconds(text):
    m = isinstance(text, str) and re.match(r"([\d.]+) (sec|min|hr|hour)", text)
    return float(m[1]) * {"sec": 1, "min": 60, "hr": 3600, "hour": 3600}[m[2]] if m else None

def spells(html, cls):
    """{name: {ids, level, cooldown, talent, taughtBy, topRank, races, rankLevels}} of one class, and the day the
    site last changed its spells. Trainer spells ("paladin-...") and the ones only a talent gives
    ("calc-paladin-retribution-...")."""
    text, decoder, book, rank_level = stream(html), json.JSONDecoder(), {}, {}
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
        spell = book.setdefault(name, {"ids": [], "level": None, "cooldown": None, "talent": obj.get("status") == "talent", "taughtBy": None, "topRank": None, "races": None, "rankLevels": []})
        for r in ranks: rank_level.setdefault(r["spell_id"], r.get("level"))
        spell["ids"] += [r["spell_id"] for r in ranks if r["spell_id"] not in spell["ids"]]
        levels = [n for n in [obj.get("level"), *(r.get("level") for r in ranks), spell["level"]] if isinstance(n, int)]
        spell["level"] = min(levels) if levels else None
        spell["cooldown"] = spell["cooldown"] or next(filter(None, (seconds(r.get("cooldown")) for r in ranks)), None)
        if obj.get("races"): spell["races"] = sorted(RACES.get(r, r.replace(" ", "")) for r in obj["races"])
        sold = [str(spell_id) in prices for spell_id in spell["ids"]]
        spell["rankLevels"] = [(rank_level.get(spell_id) or 0) if here and not obj.get("pet") else 0 for spell_id, here in zip(spell["ids"][1:], sold[1:])]
        if obj.get("pet"): spell["taughtBy"] = "demon"
        elif name in BOOKS: spell["taughtBy"] = "book"
        elif name in QUESTS: spell["taughtBy"] = "quest"
        elif spell["level"] != 1 and not spell["talent"] and not sold[0]:
            spell["taughtBy"] = "unknown" if name in UNKNOWN else "quest"
        if any(sold) and not sold[-1]: spell["topRank"] = TOP_RANKS.get(name, "unknown")
        spell["level"] = LEVELS.get(name, spell["level"])
    if len(book) < 20 or not prices:
        raise Broken(f"{len(book)} spells and {len(prices)} prices read (if the page looks well in a browser, its format changed: fix spells())")
    day = re.search(r'"data-updated":"spellbook","data-stamp":"[^"]*?(\d{4}-\d\d-\d\d)', text)
    return book, day[1] if day else datetime.date.today().isoformat()

# ---- The table

def row(name, s):
    parts = ["ids = { %s }" % ", ".join(map(str, s["ids"]))]
    if s["level"] is not None: parts.append(f"level = {s['level']}")
    if s["cooldown"]: parts.append(f"cooldown = {s['cooldown']:g}")
    if s["talent"]: parts.append("talent = true")
    for key in "taughtBy", "topRank":
        if s[key]: parts.append(f'{key} = "{s[key]}"')
    if s["races"]: parts.append("races = { %s }" % ", ".join(map(json.dumps, s["races"])))
    if any(s["rankLevels"]): parts.append("rankLevels = { %s }" % ", ".join(map(str, s["rankLevels"])))
    return f"    [{json.dumps(name, ensure_ascii=False)}] = {{ {', '.join(parts)} }},"

HEAD = """-- Every class spell in WoW Forever. Generated by tools/forever_spells.py --write from
-- foreverchanges.pro (client data); do not edit by hand.
--   ids       every rank, lowest first
--   level     when you can learn the first rank; missing for a talent without a row of its own
--   cooldown  in seconds, before talents
--   talent    the first rank comes from a talent point
--   taughtBy  not sold by the trainer: "quest", "book", "demon" (a spell of the Warlock's demon),
--             or "unknown": no source says how you get it, so do not tell the player
--   topRank   the trainer sells the spell, but not its last rank: "book" (it drops), "quest" or "unknown"
--   races     only these races can learn it, by the game's names (UnitRace's second answer)
--   rankLevels  when the trainer sells rank 2, 3 and so on; 0: not sold. Missing: none of them
local _, ns = ...

ns.SpellData = {
"""

def write(books):
    out = [HEAD.rstrip("\n")]
    for cls, book in books.items():
        out += [f"  {cls.upper()} = {{", *(row(name, book[name]) for name in sorted(book)), "  },"]
    with open(TABLE, "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n}\n")

def table():
    """The table as it is now, read back from the lines row() writes."""
    out, cls = {}, None
    with open(TABLE, encoding="utf-8") as f: lines = f.readlines()
    for line in lines:
        if m := re.match(r"  ([A-Z]+) = \{$", line): cls = out.setdefault(m[1].lower(), {})
        elif m := re.match(r'    \["(.+?)"\] = \{ ids = \{ ([\d, ]*) \}(.*) \},$', line):
            def field(name, value):
                found = re.search(rf"\b{name} = {value}", m[3])
                return found and found[1]
            level, cooldown, races = field("level", r"(\d+)"), field("cooldown", r"([\d.]+)"), field("races", r"(\{.*?\})")
            ids, sold = [int(n) for n in m[2].split(", ")], field("rankLevels", r"\{ (.*?) \}")
            cls[m[1]] = {"ids": ids, "rankLevels": [int(n) for n in sold.split(", ")] if sold else [0] * (len(ids) - 1), "level": level and int(level), "cooldown": cooldown and float(cooldown),
                         "talent": bool(field("talent", "(true)")), "taughtBy": field("taughtBy", '"(.+?)"'), "topRank": field("topRank", '"(.+?)"'),
                         "races": races and re.findall('"(.+?)"', races)}
    return out

# ---- The news: what changed, in the player's words

def cooldown_words(was, now):
    size, unit = (60, "min") if all(n % 60 == 0 for n in (was, now) if n) else (1, "s")
    if not now: return f"no cooldown any more, it was {was / size:g} {unit}"
    if not was: return f"now has a cooldown of {now / size:g} {unit}"
    return f"cooldown {was / size:g} to {now / size:g} {unit}"

def words(a, b):
    """What changed from row a to row b; "" when nothing did."""
    if a == b: return ""
    if a is None: return "new in the spellbook"
    if b is None: return "gone from the spellbook"
    out = []
    if a["cooldown"] != b["cooldown"]: out.append(cooldown_words(a["cooldown"], b["cooldown"]))
    if a["level"] != b["level"]: out.append(f"learned at level {b['level'] or 'unknown'}, it was {a['level'] or 'unknown'}")
    if len(a["ids"]) != len(b["ids"]): out.append(f"{len(b['ids'])} ranks, it had {len(a['ids'])}")
    elif a["ids"] != b["ids"]: out.append("other spell ids for its ranks")
    elif a["rankLevels"] != b["rankLevels"]: out.append("other levels for its ranks")
    if a["talent"] != b["talent"]: out.append("now a talent" if b["talent"] else "no longer a talent")
    elif a["taughtBy"] != b["taughtBy"]: out.append(f"now learned from: {b['taughtBy'] or 'the trainer'}")
    if a["topRank"] != b["topRank"]: out.append(f"the last rank now from: {b['topRank'] or 'the trainer'}")
    if a["races"] != b["races"]: out.append(f"now only for {', '.join(b['races'])}" if b["races"] else "now for every race")
    return ", ".join(out)

def profiles():
    """What each profile names, types itself and has read (tools/profile_facts.lua)."""
    lua = subprocess.run([os.environ.get("LUA", "lua5.1"), "tools/profile_facts.lua"], cwd=ROOT, stdout=subprocess.PIPE, text=True, check=True)
    out = {}
    for line in lua.stdout.splitlines():
        cls, spec, kind, *rest = line.split("|")
        p = out.setdefault((cls, spec), {"class": cls.lower(), "spec": spec, "names": set(), "spells": {}, "sources": []})
        if kind == "names": p["names"].add(rest[0])
        elif kind == "spell": p["spells"][rest[0]] = {k: float(v) for k, v in zip(("cooldown", "level"), rest[1:]) if v}
        elif kind == "source": p["sources"].append(tuple(rest))
    return list(out.values())

def news(old, new, day, all_profiles):
    """A title and a text in Markdown. Only spells of a profile count; the others are folded."""
    used, rest, touched = [], [], []   # used: (the news, more lines)
    for cls, book in new.items():
        mine, was, Class = [p for p in all_profiles if p["class"] == cls], old.get(cls, {}), cls.capitalize()
        for name in sorted(set(book) | set(was)):
            a, b = was.get(name), book.get(name)
            what = words(a, b)
            if not what: continue
            # a spell that only a function of the profile asks for stands in no list: then it is of every spec that holds it
            players = [p for p in mine if name in p["names"]] or [p for p in mine if name in p["spells"]]
            if not players:
                rest.append(f"- {Class} {name}: {what}")
                continue
            touched += [p for p in players if p not in touched]
            typed = {p["spells"].get(name, {}).get(key) for p in players for key in ("cooldown", "level") if a and b and a[key] != b[key]}
            used.append((name, f"{what} ({Class} {' and '.join(p['spec'] for p in players)})",
                         [f"  - `Profiles/{Class}.lua` types {n:g} itself, and that wins over the table: correct it there." for n in typed - {None, b and b["cooldown"], b and b["level"]}]))
    used.sort(key=lambda one: "cooldown" not in one[1])   # the title names the first, and a cooldown changes what you press
    count = f"{len(rest)} spell{'' if len(rest) == 1 else 's'} that no profile uses"
    title = "Forever changed " + (f"{used[0][0]}: {used[0][1]}" if used else count) + (f", and {len(used) - 1} more" if used[1:] else "")
    out = [title[:250], "", f"The spellbooks of foreverchanges.pro (data of {day}) are not what `ClassCoach/Data/Spells.lua` says. This branch holds the new table.", ""]   # GitHub refuses a title above 256 characters
    for name, what, more in used: out += [f"- **{name}**: {what}", *more]
    if used: out += ["", "### Guides read before this change", "", "Is their advice still right? Read them again, and set the new `read` date in the profile.", ""]
    for p in touched:
        before = [f"{site} ({read})" for site, read in p["sources"] if read <= day]
        if before or not p["sources"]: out.append(f"- {p['class'].capitalize()} {p['spec']}: {', '.join(before) or 'notes no reading dates'}")
    if rest: out += ["", f"<details><summary>{count}</summary>", "", *rest[:200], "", "</details>"]
    return "\n".join(out) + "\n"

def main(args):
    try:
        site = {cls: read(cls) for cls in CLASSES}
    except Broken as e:
        print(f"::error::{e}")   # GitHub shows it on top of the run
        return 2
    old, new, day = table(), {cls: book for cls, (book, _) in site.items()}, max(day for _, day in site.values())
    if "--write" in args: write(new)
    if old == new:
        print("Data/Spells.lua is what Forever's spellbooks say.")
        return 0
    text = news(old, new, day, profiles())
    if "--news" in args:
        with open(args[args.index("--news") + 1], "w", encoding="utf-8") as f: f.write(text)
    else: print(text)
    return 0 if "--write" in args else 1

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
