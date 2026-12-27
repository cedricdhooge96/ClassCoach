-- Everything the coach shows and says, for one profile, as text: the ring, the plan, the
-- checklist, the journey list, macros, bars, commands and reports at every level, in
-- eight situations. tests/compare.sh records two commits with it and prints the difference.
--
-- Why it exists: the scenarios check rules, not sameness. Of nine typical refactoring
-- mistakes, made on purpose, the suite saw one. A move of code must give no difference
-- here; a change of one profile may only change that profile.
--
--   lua5.1 tests/snapshot.lua <root> --list             the profiles of <root>, "CLASS/Spec"
--   lua5.1 tests/snapshot.lua <root> CLASS/Spec         its recording
--
-- <root> is the checkout under test. This script, the fake game and what the character
-- has learned come from the script's own checkout, so both sides play the same game.
--
-- What it cannot show: frame layout, colours, key bindings, the settings window, and
-- anything the real game does that tests/mock.lua does not.
local ROOT, WANT = arg[1], arg[2]
local HERE = arg[0]:match("^(.*)/tests/[^/]+$") or "."
local M = dofile(HERE .. "/tests/mock.lua")
local World = assert(loadfile(HERE .. "/tests/world.lua"))(M)
M.readable.mana = "rest"   -- this test sets your mana and looks at the advice that follows
date = function() return "00:00:00" end   -- the log's clock

---------------------------------------------------------------------------
-- The fake character: Forever's own data, never the profile under test
---------------------------------------------------------------------------

local NAMES = { SHAMAN = "Shaman", PRIEST = "Priest", WARLOCK = "Warlock", PALADIN = "Paladin", MAGE = "Mage", WARRIOR = "Warrior",
  ROGUE = "Rogue", HUNTER = "Hunter", DRUID = "Druid" }
local TALENT_LEVEL = 30   -- for a talent spell the data gives no level

local function shipped(file)
  local data = {}
  assert(loadfile(HERE .. "/ClassCoach/Data/" .. file))("ClassCoach", data)
  return data
end

-- name -> { ids, level, cooldown }. A profile spell the data lacks (the wand, the mana gems) is known from level 1.
local function classSpells(class, profile)
  local out = {}
  for name, sp in pairs(shipped("Spells.lua").SpellData[class]) do
    if sp.taughtBy ~= "demon" then out[name] = { ids = sp.ids, level = sp.level or TALENT_LEVEL, cooldown = sp.cooldown } end
  end
  local names = {}
  for key, meta in pairs(profile.spells) do if not out[key] and not meta.racial then names[#names + 1] = key end end
  table.sort(names)
  for i, key in ipairs(names) do out[key] = { ids = profile.spells[key].ids or { 900000 + i }, level = 1 } end
  return out
end

-- Every talent of the class once, by name; none learned.
local function classTalents(class)
  local seen, names = {}, {}
  for _, name in pairs(shipped("TalentLinks.lua").TalentLinks.iv[class]) do if not seen[name] then seen[name] = true; names[#names + 1] = name end end
  table.sort(names)
  return names
end

---------------------------------------------------------------------------
-- Writing it down
---------------------------------------------------------------------------

local function sorted(t)
  local keys = {}
  for k in pairs(t) do if type(k) == "string" or type(k) == "number" then keys[#keys + 1] = k end end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  return keys
end
local function dump(v, depth)
  if rawequal(v, M.SECRET) then return "SECRET" end
  if type(v) == "string" then return ("%q"):format(v):gsub("\\\n", "\\n") end
  if type(v) == "number" then return (v % 1 == 0 and "%d" or "%.6g"):format(v) end
  if type(v) ~= "table" then return type(v) == "function" and "fn" or tostring(v) end
  if (depth or 0) > 5 then return "..." end
  local parts = {}
  for _, k in ipairs(sorted(v)) do parts[#parts + 1] = tostring(k) .. "=" .. dump(v[k], (depth or 0) + 1) end
  return "{" .. table.concat(parts, ", ") .. "}"
end

local tag, last = "", {}
-- One line per thing shown, and only when it differs from the one before it: a tenth of the size, nothing lost.
local function rec(kind, text)
  if last[kind] == text then return end
  last[kind] = text
  io.write(tag, " ", kind, " ", text, "\n")
end
local seen = {}
local function recEach(kind, t)
  t = t or {}
  seen[kind] = seen[kind] or {}
  for _, k in ipairs(sorted(t)) do seen[kind][k] = true end
  for _, k in ipairs(sorted(seen[kind])) do rec(kind .. "." .. k, dump(t[k])) end   -- "nil" when it is gone
end
local function said(kind)
  for i, l in ipairs(M.printed) do io.write(tag, " ", kind, " ", i, " ", (l:gsub("\n", "\\n")), "\n") end
  M.printed = {}
end

---------------------------------------------------------------------------
-- Playing
---------------------------------------------------------------------------

local function load()
  local ns = {}
  for line in io.lines(ROOT .. "/ClassCoach/ClassCoach.toc") do
    line = line:gsub("%s+$", "")
    if line:match("^[^#].*%.lua$") then assert(loadfile(ROOT .. "/ClassCoach/" .. line:gsub("\\", "/")))("ClassCoach", ns) end
  end
  ns.C.rescanGap, ns.C.macroGap = 0, 0
  M.fire("ADDON_LOADED", "ClassCoach"); M.fire("PLAYER_ENTERING_WORLD"); M.advance(1)
  return ns
end

local function look(ns)
  ns.C.driver.scripts.OnUpdate(ns.C.driver, 1)
  local v, f = ns.C.lastView or {}, ns.Panel.frame
  local nexts = {}
  for _, u in ipairs(f.upcoming) do if u.shown then nexts[#nexts + 1] = tostring(rawget(u, "title")) .. " " .. tostring(u.key.text.text) end end
  rec("ring", table.concat({ tostring(f.name.text), tostring(f.why.text), tostring(f.status.text), tostring(f.dots.text), table.concat(nexts, ", ") }, " | "))
  local shown = {}
  for k, x in pairs(v) do if k ~= "next" then shown[k] = x end end
  recEach("view", shown)
  rec("lit", tostring(ns.BarGlow.slot))
  return v
end

local WAND, SMART_BINDING = { [18] = 5240 }, "CLICK ClassCoachSmartButton:LeftButton"
local BAG = { { id = 159, count = 3, class = 0, sub = 5, use = "Drink", name = "Refreshing Spring Water", min = 1 },
  { id = 118, count = 2, class = 0, sub = 1, name = "Minor Healing Potion", min = 1 }, { id = 1251, count = 4, class = 0, sub = 7, name = "Linen Bandage", min = 1 },
  { id = 6948, count = 1, class = 15, sub = 0, name = "Hearthstone", min = 1 } }
local SITUATIONS = {
  { mana = 300, wand = true, pet = true, buffs = { "Well Fed" }, talents = 0 },
  { mana = 900, talents = 1, bag = BAG },                          -- a full bar of mana, no wand, no demon
  { mana = 120, wand = true, smart = true },
  { mana = 30, pet = true },
  { mana = 300, wand = true, pet = true, group = true, smart = true, racial = true },
  { mana = 140, group = true },
  { mana = 300, wand = true, pet = true, hidden = true },          -- the game hides your buffs out of a fight too
  { mana = 900, pack = "Undead", smart = true },                   -- several Undead at once
}
-- The commands that change nothing for good, and the ones whose change the recording should see.
local COMMANDS = { "", "help", "nonsense", "macros", "bar preview", "bar", "bar replace", "bar reset", "bar undo", "bars", "smart", "smart 7", "build", "build 1",
  "build 2", "build 99", "build custom", "build https://nowhere", "build words", "build auto", "professions", "tips", "talents", "last", "layout", "fonts", "trace", "trace clear",
  "trace consent", "trace export", "spec", "spec nonsense", "spec auto", "set", "set compact", "set compact off", "set opacity 40", "set cueSound ready", "set cueSound no", "setup", "share",
  "lock", "unlock", "scale 1.2", "scale 1", "scale", "set scale banana", "smart nope F1", "journey", "hide", "show", "journey off", "journey on", "journey reset", "reset", "pages", "errors", "errors on", "errors off", "demo", "check" }

local function record(class, spec)
  M.player({ class = class, className = NAMES[class], level = 1, spells = {}, book = {} })
  ClassCoachDB, ClassCoachCharDB, ClassCoachTrace = nil, { specChoice = spec }, { settings = { consent = true } }
  local ns = load()
  local profile = ns.C.profile
  assert(profile.class == class and profile.spec == spec, "no profile " .. class .. "/" .. spec)
  M.advance(11); M.printed = {}   -- what the addon does in the seconds after login: the trace starts, the setup page opens
  local game, talents = classSpells(class, profile), classTalents(class)
  local world = World.new(profile)
  C_Secrets.ShouldAurasBeSecret = function() return M.P.combat or M.P.hidden == true end

  local function player(level, o)
    local spells, book = {}, {}
    for _, name in ipairs(sorted(game)) do
      local sp = game[name]
      if level >= sp.level then
        for i = 1, math.min(#sp.ids, 1 + math.floor((level - sp.level) / 8)) do
          local spell = world:needs(name)
          spell.name, spell.cost = name, (name == "Shoot" or name == "Life Tap" or spell.rage or spell.energy) and 0 or 15 + 5 * i
          spells[sp.ids[i]] = spell
          book[#book + 1] = sp.ids[i]
        end
      end
    end
    if o.racial then spells[20572] = { name = "Blood Fury", cost = 0 }; book[#book + 1] = 20572 end
    M.advance(3)   -- a rescan still waiting on its timer would read the next character's spells as this one's
    M.macros = {}
    M.player(world:player({ class = class, className = NAMES[class], level = level, mana = o.mana, maxMana = math.max(300, o.mana), spells = spells, book = book,
      equipped = o.wand and level >= 5 and WAND or {}, pet = o.pet and {} or nil, bindings = o.smart and { [SMART_BINDING] = "7" } or {} }))
    local function first(name) return game[name] and game[name].ids[1] end
    world:enter(function(name) return first(name) ~= nil and spells[first(name)] ~= nil end, first)
    world:bind(spells, first)
    for _, b in ipairs(o.buffs or {}) do M.P.buffs[b] = true end
    M.P.group, M.P.hidden, M.P.bag = o.group, o.hidden, o.bag
    if o.talents then
      local left = math.max(0, level - 9)
      M.P.tree, M.P.talentPoints = {}, o.talents == 0 and left or 0
      for i, name in ipairs(talents) do
        local rank = o.talents == 0 and 0 or math.min(5, left)
        left = left - rank
        M.P.tree[i] = { name = name, max = 5, rank = rank }
      end
    end
  end

  -- The coach's step goes off. Which spells share its cooldown is the one thing taken from the profile: the data does not say.
  local function press(step)
    local sp = step and step.key and ns.C.spells[step.key]
    if not sp then return end
    M.P.mana = math.max(0, M.P.mana - (M.P.spells[sp.id] and M.P.spells[sp.id].cost or 0))
    local group, wait = (profile.spells[step.key] or {}).cd, game[step.key] and game[step.key].cooldown
    for key, meta in pairs(wait and profile.spells or {}) do
      local other = ns.C.spells[key]
      if other and (key == step.key or (type(group) == "string" and meta.cd == group)) then M.P.cooldowns[other.id] = M.now + wait end
    end
    M.gcdUntil = M.now + 1.5
    M.fire("UNIT_SPELLCAST_START", "player", "g", sp.id)
    M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", sp.id)
    world:pressed(step.key)
  end

  local function fight(level, i, o, elite)
    local function enemy(name, lvl, n)
      M.P.target = { name = name, level = lvl, hostile = true, guid = ("Creature-%d-%d-%d-%s"):format(level, i, n, tostring(elite)), elite = elite, inMelee = true,
        kind = o.pack or (level % 2 == 0 and "Undead" or "Beast") }
      M.fire("PLAYER_TARGET_CHANGED")
    end
    M.P.mana = o.mana
    enemy("Boar", math.max(1, level + (elite and 0 or (level * 7 + i) % 16 - 10)), 1)
    local v = look(ns)
    if o.pack then   -- one spell on the first, then the second is the target when the fight starts: its type was still readable
      press(v.chain and v.chain[1]); M.advance(1.5)
      enemy("Ghoul", level, 2)
      v = look(ns)
      press(v.chain and v.chain[1]); M.advance(0.5)
    end
    M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
    for n = 1, 12 do
      tag = tag:gsub(" %+%d+$", "") .. " +" .. n
      M.P.unusable = {}   -- the one spell the game only allows on a nearly dead enemy
      for _, id in ipairs(game["Hammer of Wrath"] and game["Hammer of Wrath"].ids or {}) do M.P.unusable[id] = n < 11 end
      press(v.chain and v.chain[1])
      if n == 4 then M.fire("UNIT_COMBAT", "target", i % 2 == 0 and "IMMUNE" or "RESIST") end
      M.fire("PLAYER_SWING", 3.6, 0)
      if o.pack then if n == 8 then enemy("Ghoul", level, 3) end elseif n == 5 and i % 2 == 0 then enemy("Wolf", level, 2) end
      M.advance(0.4); look(ns)   -- during the global cooldown the game cannot say what is ready
      M.advance(n % 3 == 0 and 4 or 1.2); world:wait(n % 3 == 0 and 4.4 or 1.6, true)
      v = look(ns)
    end
    M.P.target.dead = true
    M.P.combat, M.gcdUntil = false, nil
    M.fire("PLAYER_REGEN_ENABLED"); M.advance(1)
    recEach("report", ns.C.lastReport)
    M.P.target = nil; M.fire("PLAYER_TARGET_CHANGED"); M.printed = {}
  end

  for level = 1, 60 do
    for i, o in ipairs(SITUATIONS) do
      tag = ("L%02d v%d"):format(level, i)
      player(level, o)
      M.fire("PLAYER_LEVEL_UP", level); M.fire("SPELLS_CHANGED"); M.fire("PLAYER_EQUIPMENT_CHANGED"); M.fire("BAG_UPDATE_DELAYED")
      M.fire("TRAIT_CONFIG_UPDATED"); M.fire("UNIT_AURA", "player"); M.advance(3)
      if i <= 2 then said("levelup") else M.printed = {} end
      look(ns)
      recEach("journey", ns.C.lastJourney and ns.C.lastJourney.lines)
      rec("xp", dump(ns.C.lastJourney and ns.C.lastJourney.xp))
      local s = ns.C.lastState
      for _, m in ipairs(ns.Engine.macros(profile, s)) do rec("macro." .. m.name, dump(m)) end
      rec("smart", dump((ns.Engine.smartSteps(profile, s, { shoot = "!Shoot" }))))
      local t = ns.C.talentState
      rec("talents", t and dump({ t.build.name, t.how, t.plan.next, t.plan.extra, t.plan.ahead, t.plan.taken, t.unspent }) or "nil")
      if o.smart then
        SlashCmdList.CLASSCOACH("smart"); said("smart says")
        rec("smart button", dump(ns.Smart.button and rawget(ns.Smart.button, "attrs")))
        M.advance(3); look(ns)   -- the ring that follows the key
      end
      if i <= 2 then SlashCmdList.CLASSCOACH("bar preview"); said("bar preview") end
      if i <= 2 and level % 20 == 0 then
        if i == 2 then for slot = 1, 10 do M.P.actions[slot] = 6603 end end   -- a main bar full of the player's own things
        for _, c in ipairs(COMMANDS) do
          SlashCmdList.CLASSCOACH(c); M.advance(1); look(ns)
          said("/coach " .. c)
          rec("bars", dump(M.P.actions))
          rec("bindings", dump({ M.P.keyActions, M.P.bindings }))
          recEach("macros", M.macros)
          for name, saved in pairs({ db = ClassCoachDB, char = ClassCoachCharDB }) do
            for _, k in ipairs(sorted(saved)) do if k ~= "log" and k ~= "report" then rec(name .. "." .. k, dump(saved[k])) end end
          end
        end
        SlashCmdList.CLASSCOACH("demo"); SlashCmdList.CLASSCOACH("spec " .. spec)   -- the demo off, and back to this profile
      end
      fight(level, i, o, false)
      if level % 5 == 0 then
        tag = ("L%02d v%d elite"):format(level, i)
        fight(level, i, o, true)
      end
    end
  end
  tag = "end"
  for _, l in ipairs(ClassCoachDB.log or {}) do io.write("log ", l, "\n") end
  for _, l in ipairs(ns.Trace.session.events) do io.write("trace ", l, "\n") end
  io.write("violations ", dump(M.violations), "\n")
end

if WANT == "--list" then
  M.player({ class = "NONE", className = "None", level = 1, spells = {}, book = {} })
  for _, p in ipairs(load().Profiles.list) do if p.class ~= "ANY" then io.write(p.class, "/", p.spec, "\n") end end
else
  record(WANT:match("^(.-)/(.+)$"))
end
