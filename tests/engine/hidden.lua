-- What the game hides from the coach, and what the coach does with what is left. The fake
-- client hides what Blizzard's documentation says it hides (see the top of tests/mock.lua).
local T = ...
local M = T.M
local check, load, tick, cast, target, timers = T.check, T.frozen, T.tick, T.cast, T.target, T.timers

local function warlock(more)
  local p = { class = "WARLOCK", className = "Warlock", level = 13, mana = 300, maxMana = 300,
    spells = { [686] = { name = "Shadow Bolt", cost = 25 }, [172] = { name = "Corruption", cost = 35 }, [980] = { name = "Bane of Agony", cost = 25 },
      [687] = { name = "Demon Skin", cost = 50 }, [5019] = { name = "Shoot", cost = 0 } },
    book = { 686, 172, 980, 687, 5019 }, equipped = { [18] = 11287 } }
  for k, v in pairs(more or {}) do p[k] = v end
  M.player(p)
  return p
end
local function boar(n) return { name = "Boar", level = 12, hostile = true, guid = "Creature-" .. n } end
local function pull() M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED") end
local function leave() M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1) end

warlock()
local ns = load()

-- Your buffs: read with their end time before the fight, counted down in it
M.P.buffs = { ["Demon Skin"] = { left = 20, lasts = 1800, spell = 687 }, ["Well Fed"] = true }
M.fire("UNIT_AURA", "player"); tick(ns)
local s = ns.C.lastState
check("out of a fight: the time the game gives", s:buffLeft("Demon Skin") == 20 and s:buff("Demon Skin") == true, tostring(s:buffLeft("Demon Skin")))
check("a buff without an end", s:buffLeft("Well Fed") == math.huge)
check("a buff that is not there: not up, for sure", s:buffLeft("Corruption") == 0 and s:buff("Corruption") == false)
target(boar(1)); pull(); M.advance(5); tick(ns); s = ns.C.lastState
check("in the fight it goes on counting", s:buffLeft("Demon Skin") == 15 and s:buff("Demon Skin") == true, tostring(s:buffLeft("Demon Skin")))
check("a buff nobody saw before the fight is unknown, not missing", s:buff("Corruption") == nil)
M.P.buffs["Demon Skin"] = nil; M.fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 1 } }); tick(ns)
check("the game does not say what fell off in a fight, and nothing breaks", ns.C.lastState:buff("Demon Skin") == true and ns.C.lastError == nil, ns.C.lastError)
M.advance(16); tick(ns)
check("its time is over: not up", ns.C.lastState:buff("Demon Skin") == false)
cast(687); tick(ns)
check("cast again in the fight: up for its whole length", ns.C.lastState:buffLeft("Demon Skin") == 1800, tostring(ns.C.lastState:buffLeft("Demon Skin")))
leave(); tick(ns)
check("after the fight the game's own answer counts again", ns.C.lastState:buff("Demon Skin") == false)

-- Buffs are read once a second: one cast just before a reading may not be in it yet
do
  local t = ns.Tracker.new()
  t:cast(10, "Ward", 0, { buff = 300 }, "self", { lasts = 300 })
  local state = ns.Engine.newState({ now = 12, meta = { Ward = { buff = 300 } }, spells = { Ward = { name = "Ward" } }, buffs = { Ward = { ends = 15 } }, buffsAt = 10.3, tracker = t })
  check("a buff renewed 0.3 seconds before the reading: the new one", state:buffLeft("Ward") == 298, state:buffLeft("Ward"))
  state.buffsAt = 11.5
  check("a reading well after the cast is right", state:buffLeft("Ward") == 3, state:buffLeft("Ward"))
end

-- Weapon buffs stay readable in a fight
M.P.mainHand = true; M.fire("WEAPON_ENCHANT_CHANGED"); target(boar(2)); pull(); tick(ns)
check("the weapon buff in a fight", ns.C.lastState.mainHandBuff == true)
M.P.mainHand = false; M.fire("WEAPON_ENCHANT_CHANGED"); tick(ns)
check("it runs out in the fight: seen", ns.C.lastState.mainHandBuff == false)
leave(); target(nil)

-- In a dungeon an enemy's id is hidden: the nameplates tell enemies apart
M.P.instance = true
local a, b = boar(3), boar(4)
M.plate("nameplate1", a); M.plate("nameplate2", b)
target(a); tick(ns)
check("told apart by nameplate", ns.C.targetMode == "nameplate", tostring(ns.C.targetMode))
check("name and type hidden there too", ns.C.lastState.target.name == nil and ns.C.lastState.target.kind == nil)
pull(); cast(980); cast(172); M.advance(1); tick(ns)
target(b); tick(ns)
check("the second enemy starts clean", ns.C.lastState:debuffLeft("Corruption") == 0)
target(a); local f = tick(ns)
check("back to the first: its timers are still there", ns.C.lastState:debuffLeft("Corruption") > 10 and timers(f):find("Corruption", 1, true) ~= nil, timers(f))
leave(); target(nil)

-- An enemy whose nameplate appears after your first spells is still the same enemy
local late = boar(5)
target(late); tick(ns); cast(980); pull(); M.advance(1.5); cast(172); M.advance(0.5); f = tick(ns)
check("no nameplate yet: counted by target changes", ns.C.targetMode == "count" and ns.C.lastState:debuffLeft("Bane of Agony") > 0, tostring(ns.C.targetMode))
local casts = ns.C.lastState:castsOnTarget("Corruption")
M.fire("UNIT_SPELLCAST_START", "player", "g", 686)
M.plate("nameplate3", late); M.advance(0.5); cast(686)
check("a cast under way when its nameplate appears lands on that enemy", ns.C.tracker:castsOnTarget(ns.C.targetKey, "Shadow Bolt", M.now) == 1 and ns.C.targetMode == "nameplate",
  tostring(ns.C.targetMode))
; f = tick(ns); s = ns.C.lastState
check("its nameplate appears: the timers and the casts move along", ns.C.targetMode == "nameplate" and s:debuffLeft("Bane of Agony") > 0
  and s:debuffLeft("Corruption") > 0 and s:castsOnTarget("Corruption") == casts and s:timeOnTarget() > 1, timers(f))
check("and it is not also 'another enemy'", s:enemies() == 1 and f.dots.text:find("other enem", 1, true) == nil, f.dots.text)
M.plate("nameplate3", nil); M.advance(0.5); tick(ns)
check("its nameplate goes: still the same enemy", ns.C.lastState:debuffLeft("Corruption") > 0)
leave(); target(nil)

-- /coach check asks the client what it hides
M.P.instance = nil; M.plate("nameplate1", nil); M.plate("nameplate2", nil)
M.secrecy.power = { [0] = 1, [1] = 0, [2] = 1, [3] = 2, [4] = 0 }
local ids = ns.SpellData.WARLOCK
M.secrecy.spell = { [ids["Corruption"].ids[#ids["Corruption"].ids]] = 0, [ids["Shadow Bolt"].ids[#ids["Shadow Bolt"].ids]] = 1 }
ns.Trace.answer(true)
target({ name = "Somebody", level = 12, hostile = false, player = true, guid = "Player-9" }); tick(ns)
SlashCmdList.CLASSCOACH("check")
local report = table.concat(ClassCoachDB.report, "\n")
check("the power types", report:find("mana always, rage never, focus always, energy it depends, combo points never", 1, true) ~= nil, report:match("[^\n]*combo points[^\n]*"))
check("only the spells that are never hidden", report:find("never hidden: Corruption (buff, cast, cooldown)\n", 1, true) ~= nil, report:match("never hidden[^\n]*"))
check("what it reads of the target now, without the name of a player", report:find("your target's name readable, type nothing, id readable", 1, true) ~= nil
  and not report:find("Somebody", 1, true), report:match("[^\n]*target's name[^\n]*"))
local trace = table.concat(ns.Trace.session.events, "\n")
check("the whole list goes to the trace, every class", trace:find("secrets WARLOCK: ", 1, true) ~= nil and trace:find("Shadow Bolt 111", 1, true) ~= nil and trace:find("Corruption 000", 1, true) ~= nil
  and trace:find("secrets SHAMAN: ", 1, true) ~= nil and trace:find("Earth Shock 222", 1, true) ~= nil and not trace:find("secrets [^\n]*%.%.%.\n"), trace:match("[^\n]*secrets W[^\n]*"))
target(nil)

check("no errors logged", T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
