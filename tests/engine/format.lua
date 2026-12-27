-- The profile format: what a class author may write, what is filled in for him, and what he is told
-- about a mistake. (docs/EXTENDING.md)
local T = ...
local M, check = T.M, T.check

M.player({ class = "DUELIST", className = "Duelist", level = 20 })
local ns = T.frozen()
local Profiles = ns.Profiles
ns.SpellData.DUELIST = {
  ["Cut"]    = { ids = { 9001 }, level = 4, cooldown = 8 },
  ["Shout"]  = { ids = { 9002 }, level = 4 },
  ["Hide"]   = { ids = { 9003 }, level = 4, taughtBy = "quest" },
  ["Leap"]   = { ids = { 9004 }, level = 4, talent = true },
  ["Far Step"] = { ids = { 9005 }, level = 4, races = { "Troll" } },
  ["Bear Shape"] = { ids = { 9006 }, level = 10 },
  ["Great Bear Shape"] = { ids = { 9007 }, level = 40 },
}
for i = 1, 7 do ns.SpellData.DUELIST["Extra " .. i] = { ids = { 9100 + i }, level = 6 } end
local count = 0
local function register(fields)
  count = count + 1
  local p = { class = "DUELIST", spec = "Test " .. count, spells = { ["Cut"] = {}, ["Hide"] = {}, ["Leap"] = {}, ["Bear Shape"] = { isForm = "bear" }, ["Great Bear Shape"] = { isForm = "bear" } } }
  for k, v in pairs(fields or {}) do p[k] = v end
  Profiles.problems = {}
  return ns.RegisterProfile(p), table.concat(Profiles.problems, " | ")
end

-- What the spell table fills in
local p, problems = register()
check("a profile without mistakes", p ~= nil and problems == "", problems)
local cut = p.spells.Cut
check("ids, level and cooldown come from Data/Spells.lua", cut.ids[1] == 9001 and cut.learn == 4 and cut.cdTime == 8 and cut.cd == true, tostring(cut.learn) .. " " .. tostring(cut.cdTime))
check("a quest or a talent is not the trainer's: no level to be nagged at", p.spells.Hide.learn == nil and p.spells.Hide.taughtBy == "quest" and p.spells.Leap.learn == nil)
check("the trainer's list: your own spells first, no quest, talent or race", p.trainer[4] == "Cut, Shout", p.trainer[4])
check("a long list is cut off", p.trainer[6] == "Extra 1, Extra 2, Extra 3, Extra 4, Extra 5 and 2 more", p.trainer[6])
check("the best spell of a form comes first", table.concat(p.forms.bear, ", ") == "Great Bear Shape, Bear Shape", table.concat(p.forms.bear, ", "))
check("a form is a spell on yourself", p.spells["Bear Shape"].self == true)
check("defaults: damage, mana", p.role == "damage" and p.power == "mana")
p = register({ spells = { ["Cut"] = { learn = 12, cdTime = 7 } } })
check("a value in the profile wins", p.spells.Cut.learn == 12 and p.spells.Cut.cdTime == 7)
check("no mana potion on the bars: nothing says to buy one", register({ bars = { react = { { "item:manapotion" } } } }).manaPotion == true
  and register({ bars = { fight = { { "Cut" } } } }).manaPotion == false)

-- A mistake is named, and the profile stays
local function mistake(what, fields, expected)
  local got, said = register(fields)
  check(what, got ~= nil and said:find(expected, 1, true) ~= nil, said)
end
mistake("a misspelled field of the profile", { prority = {} }, 'there is no field "prority"')
mistake("...of a spell", { spells = { Cut = { debuf = 12 } } }, 'spell Cut: there is no field "debuf"')
mistake("...of an entry", { priority = { { spell = "Cut", wen = 1 } } }, 'priority entry 1: there is no field "wen"')
mistake("...of a choice", { choices = { { id = "x", name = "X", of = {}, rows = {}, pik = 1 } } }, 'choices entry 1: there is no field "pik"')
mistake("a field that went away", { trainer = {} }, 'there is no field "trainer"')
mistake("a role that does not exist", { role = "healer" }, 'role cannot be "healer"')
mistake("a form nobody brings", { priority = { { spell = "Cut", form = "cat" } } }, 'no spell brings the form "cat"')
mistake("a bar for such a form", { bars = { forms = { cat = {} } } }, 'no spell brings the form "cat"')
mistake("a choice between spells the profile lacks", { choices = { { id = "x", name = "X", of = { "Cutt" }, rows = { { "Cutt", "" } } } } }, "choice x: unknown spell Cutt")
mistake("a build with a link and points", { builds = { { name = "B", link = "x", points = {} } } }, "build B: either link or points")

-- Nothing works without these: the profile is left out
local function refused(what, fields, expected)
  local got, said = register(fields)
  check(what, got == nil and said:find(expected, 1, true) ~= nil, said)
end
refused("an entry with a spell nobody defined", { support = { { spell = "Cutt" } } }, "support entry 1 uses unknown spell Cutt")
refused("an entry without a spell", { opener = { { why = "?" } } }, "opener entry 1 needs spell")
