#!/usr/bin/env python3
"""Tests of the daily Forever check, offline: python3 tools/test_forever.py

The pages are made from ClassCoach/Data/Spells.lua in the site's shape, git pushes to a
folder, and a small fake `gh` plays GitHub. Needs git, jq and lua5.1.
"""
import json, os, re, shutil, subprocess, sys, tempfile, unittest
import forever_spells as forever

ROOT = forever.ROOT
SITE_RACES = {"NightElf": "Night Elf", "Scourge": "Undead", "Skyborne": "High Order Skyborne"}

def page(cls, book, date="2026-12-22"):
    spells, prices = [], {}
    for i, (name, s) in enumerate(book.items()):
        levels = [s["level"], *(level or s["level"] for level in s["rankLevels"])]
        ranks = [{"rank": n, "forever": {"spell_id": spell_id, "cost": "1 Mana", "text": "Hits.", "level": levels[n - 1],
                                         "cooldown": s["cooldown"] and f"{s['cooldown']:g} sec cooldown"}} for n, spell_id in enumerate(s["ids"], 1)]
        spells.append({"id": f"{cls}-{i}", "name": name, "level": s["level"], "status": "talent" if s["talent"] else "same",
                       "races": s["races"] and [SITE_RACES.get(r, r) for r in s["races"]], "ranks": ranks} | ({"pet": True} if s["taughtBy"] == "demon" else {}))
        sold = s["ids"][1 if s["taughtBy"] or s["talent"] else 0 : -1 if s["topRank"] else None]
        unsold = {spell_id for spell_id, level in zip(s["ids"][1:], s["rankLevels"]) if not level}
        prices |= {str(spell_id): [100, "forever"] for spell_id in sold if spell_id not in unsold}
    data = json.dumps({"book": spells, "prices": prices, "nav": [{"data-updated": "spellbook", "data-stamp": f"hotfix-{date}-1526"}]}, separators=(",", ":"))
    return f"<script>self.__next_f.push([1,{json.dumps(data)}])</script>"

class Reading(unittest.TestCase):
    def setUp(self):
        self.table = forever.table()

    def test_the_table_survives_the_site_and_the_file(self):
        self.assertEqual(9, len(self.table))
        for cls, book in self.table.items():
            read, date = forever.spells(page(cls, book), cls)
            self.assertEqual((book, "2026-12-22"), (read, date))

    def test_what_the_trainer_does_not_sell(self):
        def got(cls, name): return self.table[cls][name]["taughtBy"], self.table[cls][name]["topRank"], self.table[cls][name]["races"]
        self.assertEqual(("quest", "book", None), got("paladin", "Holy Light"))
        self.assertEqual((None, "quest", None), got("mage", "Conjure Water"))
        self.assertEqual((None, "unknown", None), got("priest", "Renew"))
        self.assertEqual(("demon", None, None), got("warlock", "Firebolt"))
        self.assertEqual(("quest", None, ["Dwarf"]), got("priest", "Desperate Prayer"))
        self.assertEqual(("quest", None, ["Scourge"]), got("priest", "Touch of Weakness"))
        self.assertEqual((None, None, ["Gnome", "Human", "Skyborne"]), got("mage", "Portal: Stormwind"))
        self.assertEqual((None, None, None), got("shaman", "Riptide"))

    def test_a_level_the_site_has_wrong(self):
        rogue = self.table["rogue"]
        site = page("rogue", rogue | {"Pick Lock": rogue["Pick Lock"] | {"level": 1}})
        self.assertEqual(rogue, forever.spells(site, "rogue")[0])

    def test_a_label_or_a_text_is_no_change(self):
        other = page("mage", self.table["mage"]).replace('\\"status\\":\\"same\\"', '\\"status\\":\\"changed\\"').replace("Hits.", "Hits hard.")
        self.assertNotEqual(page("mage", self.table["mage"]), other)
        self.assertEqual(self.table["mage"], forever.spells(other, "mage")[0])

    def test_a_page_without_a_spellbook_is_broken(self):
        few = dict(list(self.table["mage"].items())[:19])
        for html in "", "<html>Back soon</html>", page("mage", few), page("mage", self.table["mage"]).replace("prices", "costs"):
            self.assertRaises(forever.Broken, forever.spells, html, "mage")

    def test_three_tries(self):
        tries, good = [], page("mage", self.table["mage"])
        def answers(*pages):
            tries.clear()
            def fetch(cls):
                tries.append(cls)
                answer = pages[len(tries) - 1]
                if isinstance(answer, Exception): raise answer
                return answer
            return fetch
        real, forever.fetch = forever.fetch, answers(OSError("timed out"), "<html>Back soon</html>", good)
        pause, forever.PAUSE = forever.PAUSE, 0
        try:
            self.assertEqual(self.table["mage"], forever.read("mage")[0])
            forever.fetch = answers(OSError("timed out"), OSError("timed out"), OSError("timed out"), good)
            self.assertRaises(forever.Broken, forever.read, "mage")
            self.assertEqual(3, len(tries))
        finally:
            forever.fetch, forever.PAUSE = real, pause

class News(unittest.TestCase):
    """The words. The profiles are made up: a class file may change without changing this."""
    def news(self, change, profiles):
        old, new = forever.table(), forever.table()
        change(new)
        title, body = forever.news(old, new, "2026-12-15", profiles).split("\n", 1)
        return title, body

    def profiles(self, **more):
        return [{"class": "shaman", "spec": "Restoration", "names": {"Riptide"}, "spells": {"Riptide": {}}, "sources": []} | more,
                {"class": "shaman", "spec": "Enhancement", "names": {"Stormstrike"}, "spells": {"Riptide": {}, "Purge": {}}, "sources": []}]

    def test_the_title_is_the_news_for_the_player(self):
        def change(new):
            new["shaman"]["Riptide"]["cooldown"] = 6
            new["mage"]["Mana Shield"]["level"] = 22
        title, body = self.news(change, self.profiles())
        self.assertEqual("Forever changed Riptide: cooldown 8 to 6 s (Shaman Restoration)", title)
        shown, folded = body.split("<details>")
        self.assertNotIn("Mana Shield", shown)
        self.assertIn("1 spell that no profile uses", folded)
        self.assertIn("Mage Mana Shield: learned at level 22, it was 20", folded)

    def test_more_than_one_change(self):
        def change(new):
            new["shaman"]["Riptide"].update(cooldown=None, level=42)
            new["shaman"]["Purge"]["ids"].append(999)
            del new["shaman"]["Stormstrike"]
        title, body = self.news(change, self.profiles())
        self.assertEqual("Forever changed Riptide: no cooldown any more, it was 8 s, learned at level 42, it was 40 (Shaman Restoration), and 2 more", title)
        self.assertIn("**Purge**: 3 ranks, it had 2 (Shaman Enhancement)", body)
        self.assertIn("**Stormstrike**: gone from the spellbook (Shaman Enhancement)", body)
        self.assertNotIn("<details>", body)

    def test_nothing_a_profile_uses(self):
        def change(new): new["mage"]["Mana Shield"]["cooldown"] = 60
        self.assertEqual("Forever changed 1 spell that no profile uses", self.news(change, self.profiles())[0])

    def test_guides_read_before_the_change(self):
        def change(new): new["shaman"]["Riptide"]["cooldown"] = 6
        sources = [("Icy Veins", "2026-12-14"), ("Method", "2026-12-15"), ("Maxroll", "2026-12-16")]
        body = self.news(change, self.profiles(sources=sources))[1]
        self.assertIn("Shaman Restoration: Icy Veins (2026-12-14), Method (2026-12-15)", body)
        self.assertNotIn("Maxroll", body)
        self.assertNotIn("Enhancement", body)
        self.assertIn("Shaman Restoration: notes no reading dates", self.news(change, self.profiles())[1])

    def test_a_number_typed_in_the_profile_wins_over_the_table(self):
        def change(new): new["shaman"]["Riptide"]["cooldown"] = 6
        self.assertIn("types 8 itself", self.news(change, self.profiles(spells={"Riptide": {"cooldown": 8}}))[1])
        self.assertNotIn("itself", self.news(change, self.profiles(spells={"Riptide": {"cooldown": 6}}))[1])

    def test_the_real_profiles_can_be_read(self):
        found = {(p["class"], p["spec"]): p for p in forever.profiles()}
        self.assertIn("Riptide", found["shaman", "Restoration"]["names"])
        self.assertIn("Riptide", found["shaman", "Restoration"]["spells"])

FAKE_GH = r'''#!/usr/bin/env python3
# Plays `gh api` on a JSON file. For GitHub a pull request is an issue too, in one numbering.
import json, os, subprocess, sys
args, fields, opts = sys.argv[2:], {}, {}
path = args.pop(0).replace("repos/{owner}/{repo}/", "")
while args:
    flag = args.pop(0)
    if flag == "--paginate": continue
    value = args.pop(0)
    if flag in ("-f", "-F"):
        k, v = value.split("=", 1)
        if flag == "-F" and v.startswith("@"): v = open(v[1:]).read()
        if k.endswith("[]"): fields.setdefault(k[:-2], []).append(v)
        else: fields[k] = v
    else: opts[flag] = value
state = json.load(open(os.environ["FAKE_GH"]))
if state["down"]: sys.exit("gh: HTTP 502")
method = opts.get("-X", "POST" if fields else "GET")
if method != "GET": state["calls"].append(f"{method} {path}")
code, answer = 0, None
if path in state["refused"]:
    code, answer = 1, {"message": "GitHub Actions is not permitted to create or approve pull requests.", "status": "403"}
elif path in ("pulls", "issues"):
    answer = {"number": len(state["items"]) + 1, "kind": path, "state": "open", "user": {"login": "github-actions[bot]"}, "comments": []} | fields
    state["items"].append(answer)
elif path.startswith("issues?"):
    assert "state=open" in path
    answer = [i for i in state["items"] if i["state"] == "open"]
else:
    _, number, *rest = path.split("/")
    answer = state["items"][int(number) - 1]
    if rest: answer["comments"].append(fields["body"])
    else: answer.update(fields)
json.dump(state, open(os.environ["FAKE_GH"], "w"))
if "--jq" in opts and code == 0:
    sys.exit(subprocess.run(["jq", "-r", opts["--jq"]], input=json.dumps(answer), text=True).returncode)
print(json.dumps(answer))
sys.exit(code)
'''

class PullRequest(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)
        self.work, self.site, self.gh = (os.path.join(self.dir, n) for n in ("work", "site", "gh.json"))
        for part in "ClassCoach", "tools", "tests":
            shutil.copytree(os.path.join(ROOT, part), os.path.join(self.work, part), ignore=shutil.ignore_patterns("__pycache__"))
        self.stub("tests/run.sh", "echo 'ui: 55 passed, 0 failed'")
        self.stub("tests/compare.sh", "echo 'same    SHAMAN/Restoration'")
        os.makedirs(os.path.join(self.dir, "bin"))
        self.stub("../bin/gh", FAKE_GH, "")
        self.save_gh({"items": [], "calls": [], "refused": [], "down": False})
        self.git("init", "-q", "-b", "main")
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "start")
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", os.path.join(self.dir, "origin")], check=True)
        self.git("remote", "add", "origin", os.path.join(self.dir, "origin"))
        self.git("push", "-q", "origin", "main")
        self.table = forever.table()
        os.makedirs(self.site)
        self.publish()

    def stub(self, path, text, head="#!/bin/sh\n"):
        path = os.path.join(self.work, path)
        with open(path, "w") as f: f.write(head + text + "\n")
        os.chmod(path, 0o755)

    def git(self, *args, cwd=None):
        who = ["-c", "user.name=A Person", "-c", "user.email=person@example.com"]
        return subprocess.run(["git", *who, *args], cwd=cwd or self.work, check=True, capture_output=True, text=True).stdout.strip()

    def save_gh(self, state):
        with open(self.gh, "w") as f: json.dump(state, f)

    def state(self):
        with open(self.gh) as f: return json.load(f)

    def publish(self, **changes):
        """The site as the table has it, with riptide=6 (cooldown), felfire=50 (level) or everything=77 (cooldown) on top."""
        for cls, book in self.table.items():
            book = {name: dict(s) for name, s in book.items()}
            if cls == "shaman" and "riptide" in changes: book["Riptide"]["cooldown"] = changes["riptide"]
            if cls == "mage" and "felfire" in changes: book["Felfire"]["level"] = changes["felfire"]
            for s in book.values(): s["cooldown"] = changes.get("everything", s["cooldown"])
            with open(os.path.join(self.site, cls + ".html"), "w") as f: f.write(page(cls, book))

    def run_job(self, expect=0):
        """One day's run, from a fresh checkout of main as GitHub makes it."""
        checkout = os.path.join(self.dir, "checkout")
        shutil.rmtree(checkout, ignore_errors=True)
        subprocess.run(["git", "clone", "-q", os.path.join(self.dir, "origin"), checkout], check=True)
        env = os.environ | {"PATH": os.path.join(self.dir, "bin") + ":" + os.environ["PATH"], "FAKE_GH": self.gh, "GH_REPO": "someone/ClassCoach",
                            "GITHUB_REPOSITORY_OWNER": "someone", "SPELLBOOK_URL": f"file://{self.site}/{{}}.html"}
        run = subprocess.run(["tools/forever_pr.sh", "main"], cwd=checkout, env=env, capture_output=True, text=True)
        self.assertEqual(expect, run.returncode, run.stdout + run.stderr)
        return run.stdout + run.stderr

    def branch(self):
        return self.git("ls-remote", "--heads", "origin", "forever-data").split("\t")[0]

    def on_branch(self, path):
        return self.git("show", self.branch() + ":" + path, cwd=os.path.join(self.dir, "origin"))

    def test_no_change_is_silent(self):
        self.run_job()
        self.assertEqual(([], ""), (self.state()["calls"], self.branch()))

    def test_one_pull_request_told_once(self):
        self.publish(riptide=6, felfire=50)
        self.run_job()
        [pull] = self.state()["items"]
        self.assertEqual(("pulls", "open", "forever-data", "main", ["someone"]), tuple(pull[k] for k in ("kind", "state", "head", "base", "assignees")))
        self.assertTrue(pull["title"].startswith("Forever changed Riptide: cooldown 8 to 6 s (Shaman Restoration"), pull["title"])
        self.assertIn("All tests pass", pull["body"])
        self.assertIn("1 spell that no profile uses", pull["body"])
        self.assertIn('["Riptide"] = { ids = { 408521, 1239242, 1239243 }, level = 40, cooldown = 6, talent = true, rankLevels = {', self.on_branch("ClassCoach/Data/Spells.lua"))
        self.assertEqual("ClassCoach/Data/Spells.lua", self.git("diff", "--name-only", "main", self.branch(), cwd=os.path.join(self.dir, "origin")))
        before = self.state(), self.branch()
        self.run_job()
        self.assertEqual(before, (self.state(), self.branch()))

    def test_a_second_change_refreshes_it_and_keeps_a_persons_repair(self):
        self.publish(riptide=6)
        self.run_job()
        self.git("fetch", "-q")
        self.git("checkout", "-q", "forever-data")
        self.stub("tests/repair.lua", "-- repaired", "")
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "repair")
        self.git("push", "-q", "origin", "forever-data")
        self.git("checkout", "-q", "main")
        self.stub("tests/later.lua", "-- main moved on", "")
        with open(os.path.join(self.work, "ClassCoach/Data/Spells.lua")) as f: text = f.read()
        self.stub("ClassCoach/Data/Spells.lua", re.sub(r'(\["Riptide"\].*cooldown = )8', r"\g<1>7", text), "")   # and in the same row
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "later")
        self.git("push", "-q", "origin", "main")
        self.publish(riptide=5)
        self.run_job()
        [pull] = self.state()["items"]
        self.assertIn("cooldown 7 to 5 s", pull["title"])
        self.assertIn("cooldown = 5", self.on_branch("ClassCoach/Data/Spells.lua"))
        self.assertEqual(("-- repaired", "-- main moved on"), (self.on_branch("tests/repair.lua"), self.on_branch("tests/later.lua")))

    def test_the_site_takes_it_back(self):
        self.publish(riptide=6)
        self.run_job()
        self.publish()
        self.run_job()
        [pull] = self.state()["items"]
        self.assertEqual(("closed", 1, ""), (pull["state"], len(pull["comments"]), self.branch()))
        self.publish(riptide=6)
        self.run_job()
        self.assertEqual(["closed", "open"], [i["state"] for i in self.state()["items"]])

    def test_closed_by_a_person_means_no(self):
        self.publish(riptide=6)
        self.run_job()
        state = self.state()
        state["items"][0]["state"] = "closed"
        self.save_gh(state)
        self.run_job()
        self.assertEqual(state, self.state())
        self.publish(riptide=5)
        self.run_job()
        self.assertEqual(["closed", "open"], [i["state"] for i in self.state()["items"]])

    def test_one_issue_where_pull_requests_are_not_allowed(self):
        self.save_gh(self.state() | {"refused": ["pulls"]})
        for cooldown in 6, 5:
            self.publish(riptide=cooldown)
            self.run_job()
        [issue] = self.state()["items"]
        self.assertEqual("issues", issue["kind"])
        self.assertIn("cooldown 8 to 5 s", issue["title"])
        self.assertIn("https://github.com/someone/ClassCoach/compare/main...forever-data?expand=1", issue["body"])
        self.assertIn("cooldown = 5", self.on_branch("ClassCoach/Data/Spells.lua"))

    def test_a_report_that_failed_is_made_again(self):
        self.publish(riptide=6)
        self.save_gh(self.state() | {"refused": ["pulls", "issues"]})
        self.run_job(expect=1)
        self.save_gh(self.state() | {"refused": []})
        self.run_job()
        self.assertEqual(1, len(self.state()["items"]))

    def test_a_strangers_issue_is_not_ours(self):
        stranger = {"number": 1, "kind": "issues", "state": "open", "user": {"login": "stranger"}, "title": "Hello", "body": "<!-- forever-data -->", "comments": []}
        self.save_gh(self.state() | {"items": [stranger]})
        self.publish(riptide=6)
        self.run_job()
        items = self.state()["items"]
        self.assertEqual((stranger, "pulls", 2), (items[0], items[1]["kind"], len(items)))

    def test_failing_tests_are_told_not_red(self):
        self.stub("tests/run.sh", "echo 'FAIL Riptide is late'; echo 'ui: 54 passed, 1 failed'; exit 1")
        self.stub("tests/compare.sh", "echo 'DIFFERS SHAMAN/Restoration: 1 lines gone, 1 new'; exit 1")
        self.git("commit", "-q", "-a", "-m", "tests that fail")
        self.git("push", "-q", "origin", "main")
        self.publish(riptide=6)
        self.run_job()
        body = self.state()["items"][0]["body"]
        self.assertIn("FAIL Riptide is late", body)
        self.assertIn("DIFFERS SHAMAN/Restoration", body)

    def test_no_answer_from_github_is_red_and_opens_nothing(self):
        self.save_gh(self.state() | {"down": True})
        self.publish(riptide=6)
        self.run_job(expect=1)
        self.assertEqual(([], ""), (self.state()["items"], self.branch()))

    def test_the_biggest_patch_fits(self):
        self.stub("tests/run.sh", "for i in $(seq 200); do printf 'FAIL %0400d\\n' $i; done; exit 1")
        self.stub("tests/compare.sh", "for i in $(seq 200); do printf 'DIFFERS %0400d\\n' $i; done; exit 1")
        self.git("commit", "-q", "-a", "-m", "long answers")
        self.git("push", "-q", "origin", "main")
        self.publish(everything=77)
        self.run_job()
        [pull] = self.state()["items"]
        self.assertLess(len(pull["title"]), 256)
        self.assertLess(len(pull["body"]), 65536)
        self.assertIn("<!-- forever-data -->", pull["body"])

    def test_an_unreadable_site_is_red_and_touches_nothing(self):
        os.remove(os.path.join(self.site, "druid.html"))
        self.assertIn("::error::druid", self.run_job(expect=2))
        self.assertEqual(([], ""), (self.state()["calls"], self.branch()))

if __name__ == "__main__":
    unittest.main()
