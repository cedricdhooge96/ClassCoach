-- The profile format: what a class author may write, what is filled in for him, and what he is told
-- about a mistake. (docs/EXTENDING.md)
local T = ...
local M, check = T.M, T.check

M.player({ class = "DUELIST", className = "Duelist", level = 20 })
local ns = T.frozen()
local Profiles = ns.Profiles
ns.SpellData.DUELIST = {
  ["Cut"]    = { ids = { 9001, 9011 }, level = 4, cooldown = 8, rankLevels = { 12 } },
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
  local p = { class = "DUELIST", spec = "Test " .. count, spells = { ["Cut"] = {}, ["Hide"] = {}, ["Leap"] = {}, ["Far Step"] = {}, ["Bear Shape"] = { isForm = "bear" }, ["Great Bear Shape"] = { isForm = "bear" } } }
  for k, v in pairs(fields or {}) do p[k] = v end
  Profiles.problems = {}
  return ns.RegisterProfile(p), table.concat(Profiles.problems, " | ")
end

-- What the spell table fills in
local p, problems = register()
check("a profile without mistakes", p ~= nil and problems == "", problems)
local cut = p.spells.Cut
check("ids, level and cooldown come from Data/Spells.lua", cut.ids[1] == 9001 and cut.learn == 4 and cut.cdTime == 8 and cut.cd == true, tostring(cut.learn) .. " " .. tostring(cut.cdTime))
local typed = register({ spells = { ["Cut"] = { ids = { 9001, 9002, 9003 } } } })
check("the levels of the ranks come with the ids of the table, never with ids the profile types", cut.rankLevels[1] == 12 and typed.spells.Cut.rankLevels == nil)
check("a quest or a talent is not the trainer's, and he refuses another race: no level to be nagged at", p.spells.Hide.learn == nil
  and p.spells.Hide.taughtBy == "quest" and p.spells.Leap.learn == nil and p.spells["Far Step"].learn == nil)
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
check("a word in priority; nowhere else but in filler", register({ priority = { { label = "Other enemy" } } }) ~= nil and register({ priority = { {} } }) == nil
  and register({ opener = { { label = "Wait" } } }) == nil)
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

-- The documentation is what class authors work from: it names every field, its examples are Lua, and
-- what it says `s` can answer exists
local file = io.open(T.ROOT .. "/docs/EXTENDING.md")
local doc = file:read("*a")
file:close()
for what, names in pairs(Profiles.fields) do
  for name in pairs(names) do
    check(("docs/EXTENDING.md names `%s` (%s)"):format(name, what), doc:find("%f[%w_]" .. name .. "%f[^%w_]") ~= nil)
  end
end
local blocks = 0
for block in doc:gmatch("```lua\n(.-)```") do
  blocks = blocks + 1
  local fine, why = loadstring("return {" .. block .. "}")
  check("example " .. blocks .. " of docs/EXTENDING.md is Lua", fine ~= nil, why)
  local example = fine and fine()
  if example then
    example.spells = example.spells or {}
    local own = {}
    for _, list in ipairs({ "priority", "opener", "support", "filler" }) do
      for _, entry in ipairs(example[list] or {}) do if entry.spell and not example.spells[entry.spell] then own[entry.spell] = {} end end
    end
    for _, choice in ipairs(example.choices or {}) do for _, key in ipairs(choice.of) do own[key] = {} end end
    for key, spell in pairs(own) do example.spells[key] = spell end
    if example.bars then for form in pairs(example.bars.forms) do example.spells["To " .. form] = { isForm = form } end end
    local got, said = register(example)
    said = said:gsub("[^|]*has cd but no cdTime[^|]*|?", "")   -- there is no table of spells for a class that does not exist
    check("...and a profile takes it without a word", got ~= nil and said:gsub("%s", "") == "", said)
  end
end
check("the documentation has examples", blocks >= 10, blocks)
local s = ns.C.lastState or (T.tick(ns) and ns.C.lastState)
for name in doc:gmatch("s:([%a]+)%(") do check("s:" .. name .. "() exists", type(s[name]) == "function") end
