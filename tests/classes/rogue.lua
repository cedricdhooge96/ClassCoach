-- The Rogue guides played with the client's own costs: the round of each spec, the first strike, poisons,
-- several enemies, and what must not be said.
local T = ...
local M, check, tick, target, look = T.M, T.check, T.tick, T.target, T.duel.look
local pull, leave, enemy = T.duel.pull, T.duel.leave, T.duel.enemy

-- energy, combo points; from foreverchanges.pro (22 December 2026)
local COST = { ["Sinister Strike"] = 45, ["Eviscerate"] = 35, ["Backstab"] = 60, ["Gouge"] = 45, ["Slice and Dice"] = 25, ["Expose Armor"] = 25, ["Garrote"] = 50,
  ["Ambush"] = 60, ["Rupture"] = 25, ["Cheap Shot"] = 60, ["Kidney Shot"] = 25, ["Shank"] = 5, ["Kick"] = 25, ["Feint"] = 20, ["Riposte"] = 10, ["Blade Flurry"] = 25,
  ["Mutilate"] = 60, ["Ghostly Strike"] = 40, ["Hemorrhage"] = 35, ["Death Mark"] = 25, ["Sap"] = 65, ["Blind"] = 30 }
local POINTS = { ["Sinister Strike"] = 1, ["Backstab"] = 1, ["Gouge"] = 1, ["Garrote"] = 1, ["Ambush"] = 1, ["Cheap Shot"] = 2, ["Mutilate"] = 2, ["Ghostly Strike"] = 1,
  ["Hemorrhage"] = 1, ["Premeditation"] = 2 }
local SPENDS = { ["Eviscerate"] = true, ["Slice and Dice"] = true, ["Expose Armor"] = true, ["Rupture"] = true, ["Kidney Shot"] = true, ["Death Mark"] = true }
local HIDDEN = { ["Garrote"] = true, ["Ambush"] = true, ["Cheap Shot"] = true, ["Sap"] = true }
local NOT_MELEE = { ["Stealth"] = true, ["Slice and Dice"] = true, ["Premeditation"] = true, ["Death Mark"] = true, ["Blade Flurry"] = true }
local DAGGER, SWORD = { 2, 15 }, { 2, 7 }

local ns, id, cost
local function s() return ns.C.lastState end
local function ring() return tick(ns).name.text end
local function why() return tick(ns).why.text end
local function ringWhy() return ring() .. ": " .. why() end
local function missing() local out = {} for _, item in ipairs(ns.C.lastView.missing) do out[#out + 1] = item.text end return table.concat(out, " | ") end
local function family(want) for _, f in ipairs(ns.Engine.choices(ns.C.profile, s())) do if f.id == want then return f end end end

-- A character who follows a build of this spec: its talents, and every spell of its level.
--   o  { main, off = the weapons; build = which (1); without = { [spell] = true } }
local function login(spec, level, o)
  o = o or {}
  if not ns then
    M.player({ class = "ROGUE", className = "Rogue", level = 1, spells = {}, book = {} })
    ns = T.load()
  end
  local profile
  for _, p in ipairs(ns.Profiles.forClass("ROGUE")) do if p.spec == spec then profile = p end end
  local build = profile.builds[o.build or 1]
  local order = build.points and ns.Engine.talentOrder(build.points) or ns.Engine.decodeBuild(build.link, "ROGUE", ns.TalentLinks)
  local rank, tree = {}, {}
  for i, t in ipairs(order) do
    rank[t.name] = rank[t.name] or 0
    if i + 9 <= level then rank[t.name] = rank[t.name] + 1 end
  end
  for name, r in pairs(rank) do tree[#tree + 1] = { name = name, max = 5, rank = r } end
  local cheaper = { ["Sinister Strike"] = { "Efficient Strikes", 3 }, ["Hemorrhage"] = { "Efficient Strikes", 3 }, ["Eviscerate"] = { "Flawless Execution", 15 },
    ["Cheap Shot"] = { "Dirty Deeds", 10 }, ["Garrote"] = { "Dirty Deeds", 10 } }
  id, cost = {}, {}
  for key, energy in pairs(COST) do cost[key] = energy - (cheaper[key] and (rank[cheaper[key][1]] or 0) * cheaper[key][2] or 0) end
  local spells, book = {}, {}
  for key, spell in pairs(profile.spells) do
    local data = ns.SpellData.ROGUE[key]
    if data and not (o.without and o.without[key]) and (data.talent and (rank[key] or 0) > 0 or not data.talent and level >= data.level) then
      id[key] = spell.ids[1]
      local hiding = HIDDEN[key] and not (spec == "Subtlety" and key == "Garrote")
      spells[id[key]] = { name = key, energy = cost[key], range = COST[key] and not NOT_MELEE[key] and 5 or nil, stealth = hiding, points = SPENDS[key] }
      book[#book + 1] = id[key]
    end
  end
  table.sort(book)
  M.player({ class = "ROGUE", className = "Rogue", level = level, spells = spells, book = book, powerType = 3, power = { [3] = 100 },
    equipped = { [16] = 1, [17] = level >= 10 and 2 or nil } })
  M.P.itemClass = { [1] = o.main or SWORD, [2] = o.off or o.main or SWORD }
  M.P.mainHand, M.P.offHand = 7, 7
  M.P.tree, M.P.items = tree, {}
  M.P.unusable = id["Riposte"] and { [id["Riposte"]] = true } or {}
  if id["Mutilate"] and o.main ~= DAGGER then M.P.unusable[id["Mutilate"]] = true end
  ClassCoachDB, ClassCoachCharDB = nil, { specChoice = spec, kill = o.kill and { n = 10, avg = o.kill, v = 2 } or nil }
  ns = T.load()
  M.advance(1); look(ns, 3)
  return ns
end

local rush = 0
local function pass(seconds)
  M.advance(seconds)
  M.P.power[3] = math.min(100, M.P.power[3] + (M.now < rush and 20 or 10) * seconds)
end
-- What the game counts with these talents
local function points(key)
  local function full(talent, rank) return (s():talent(talent) or 0) >= rank end
  if key == "Shank" then return full("Boot Knife", 5) and 2 or 0 end
  return (POINTS[key] or 0) + ((key == "Garrote" or key == "Cheap Shot" or key == "Ambush") and full("Initiative", 3) and 1 or 0)
end
-- The spell goes off; the game takes the energy, counts the points and starts the cooldown.
local function go(key)
  local P = M.P
  P.power[3] = P.power[3] - (cost[key] or 0)
  if key == "Shank" then P.power[3] = math.min(100, P.power[3] + (s().level >= 44 and 25 or 15) + 3 * (s():talent("Flash of Steel") or 0)) end
  local meta = ns.C.profile.spells[key]
  local cooldown = s():cooldown(key)
  T.cast(id[key])
  if P.target then P.target.points = meta.spends and 0 or math.min(5, (P.target.points or 0) + points(key)) end
  if cooldown then P.cooldowns[id[key]] = M.now + cooldown end
  if key == "Adrenaline Rush" then rush = M.now + 15 end
  if key == "Stealth" or key == "Vanish" then M.stealth(true, 1)
  elseif P.stealthed and COST[key] then M.stealth(false) end
end
-- Presses what the ring says for so many seconds of a fight; returns what was pressed, "." for a second of waiting.
local function play(seconds)
  local out, ends = {}, M.now + seconds
  while M.now < ends do
    look(ns, 0.05)
    local now = ring()
    if id[now] and not ns.C.lastView.chain[1].wait then
      go(now)
      out[#out + 1] = now
      if not M.P.combat and COST[now] then pull() end
      pass(ns.C.profile.spells[now].offGcd and 0.1 or 1)
    else
      if out[#out] ~= "." then out[#out + 1] = "." end
      pass(0.5)
    end
  end
  return table.concat(out, " > ")
end

-- One fight as the ring plays it.
--   more  fields of the enemy; o.group, o.two: in a group, or two enemies
local function fight(spec, level, seconds, more, o)
  o = o or {}
  login(spec, level, o)
  local t = enemy({ level = level, inMelee = true, threat = o.group and 0 or 3 })
  for k, v in pairs(more or {}) do t[k] = v end
  M.P.group = o.group
  target(t); look(ns)
  if o.group then
    check(spec .. " in a group: hide before the pull", ring() == "Stealth" and why():find("while the tank pulls", 1, true) ~= nil, ringWhy())
    go("Stealth"); look(ns)
    check("...and strike after the tank", ns.C.lastView.chain[1].wait == true and why():find("tank", 1, true) ~= nil, ringWhy())
    t.fighting = true
  end
  if o.two then M.plate("nameplate1", t); M.plate("nameplate2", enemy({ level = level, threat = 3 })) end
  local out = play(seconds)
  M.plate("nameplate1", nil); M.plate("nameplate2", nil)
  return out
end
local function starts(what, got, expected) check(what, got:find(expected, 1, true) == 1, got) end
local function has(what, got, ...) for _, word in ipairs({ ... }) do check(what .. ": " .. word, got:find(word, 1, true) ~= nil, got) end end
local function never(what, got, ...) for _, word in ipairs({ ... }) do check(what .. ": no " .. word, got:find(word, 1, true) == nil, got) end end
local function done() M.P.group = nil; leave() end

---------------------------------------------------------------------------
-- The first levels: the same for the three specs
---------------------------------------------------------------------------

for _, spec in ipairs({ "Combat", "Assassination", "Subtlety" }) do
  local round = fight(spec, 4, 40, nil, { main = DAGGER })
  starts(spec .. " 4: walk up and hit", round, "Sinister Strike > Sinister Strike")
  has(spec .. " 4: five points, then the big hit", round, "Sinister Strike > . > Eviscerate")
  never(spec .. " 4: hiding is only slow", round, "Stealth", "Backstab")
  check(spec .. ": no mistake in the guide", #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, " | "))
  done()
end
starts("12: faster swings from two points, and only once on a normal enemy", fight("Combat", 12, 16, nil, { kill = 16 }), "Sinister Strike > Sinister Strike > Slice and Dice > . > Sinister Strike")
done()
local round = fight("Combat", 8, 16, nil, { kill = 16 })
has("a fight that is nearly over: spend three points before they are lost", round, "Eviscerate"); done()
round = fight("Combat", 8, 10, nil, { two = true })
has("two enemies at level 8", round, "Evasion"); done()

---------------------------------------------------------------------------
-- Combat
---------------------------------------------------------------------------

round = fight("Combat", 60, 16, nil, { kill = 16 })
starts("Combat alone: stun it first", round, "Stealth > Cheap Shot > Slice and Dice")
has("Combat alone", round, "Shank", "Eviscerate")
never("Combat alone: the long cooldowns are for hard fights", round, "Blade Flurry", "Adrenaline Rush", "Evasion", "Rupture"); done()
round = fight("Combat", 60, 40, { elite = true })
starts("Combat, an elite: everything", round, "Stealth > Cheap Shot > Blade Flurry > Slice and Dice > Adrenaline Rush > Evasion"); done()
round = fight("Combat", 60, 40, { elite = true }, { group = true })
starts("Combat in a group: the bleed, no stun", round, "Garrote > Blade Flurry > Slice and Dice")
never("Combat in a group: nobody hits you", round, "Evasion", "Cheap Shot", "Feint"); done()
round = fight("Combat", 42, 20, nil, { two = true, kill = 16 })
has("Combat, two enemies", round, "Blade Flurry", "Evasion"); done()
check("raid build: no Adrenaline Rush, no word about it", (function()
  local got = fight("Combat", 60, 20, { elite = true }, { build = 4 })
  return got:find("Blade Flurry", 1, true) ~= nil and not got:find("Adrenaline Rush", 1, true)
end)()); done()
round = fight("Combat", 60, 40, { elite = true }, { build = 5, group = true, main = DAGGER })
has("with a dagger and the talent, behind the enemy", round, "Backstab"); never("...it waits for its energy", round, "Sinister Strike"); done()

-- Riposte, a cast, threat
login("Combat", 32)
target(enemy({ level = 32, inMelee = true, threat = 3 })); pull(); look(ns)
check("no Riposte before you parry", ring() == "Sinister Strike", ring())
M.P.unusable[id["Riposte"]] = nil; look(ns)
check("you parried: Riposte", ring() == "Riposte", ring())
M.P.unusable[id["Riposte"]] = true
M.P.target.casts = "cast"; look(ns)
check("it casts: Kick", ring() == "Kick", ring())
go("Kick"); look(ns, 1)
check("...Kick is not ready: Gouge", ring() == "Gouge" and why():find("casting", 1, true) ~= nil, ringWhy())
go("Gouge"); M.P.target.casts = nil; leave()
login("Combat", 10)
target(enemy({ level = 10, inMelee = true })); pull(); M.P.target.casts = "cast"; look(ns)
check("before you learn Kick: Gouge", ring() == "Gouge", ring()); M.P.target.casts = nil; leave()
login("Combat", 32); M.P.group = true
target(enemy({ level = 32, elite = true, inMelee = true, threat = 3, fighting = true })); pull(); go("Sinister Strike"); look(ns)
check("in a group, on you from the start: nobody may be there to take it", ring() ~= "Feint" and ring() ~= "Evasion", ring())
pass(5); look(ns)
check("...it turns to you later: Feint", ring() == "Feint", ring())
go("Feint"); look(ns, 1)
check("...still on you: Evasion", ring() == "Evasion", ring())
go("Evasion"); pass(12); look(ns)
check("...Feint did not help: not again", ring() ~= "Feint", ring())
M.P.target.threat, M.P.target.casts = 0, "cast"; go("Kick"); look(ns, 1)
check("in a group it casts and looks at the tank: Gouge needs its face", ring() == "Kidney Shot", ringWhy())
go("Kidney Shot"); look(ns, 1)
check("...with no points left: Gouge, and where to stand", ring() == "Gouge" and why():find("in front of it", 1, true) ~= nil, ringWhy())
M.P.target.casts = nil; done()
-- The group chose its roles
local friend = { class = "WARRIOR", role = "TANK", level = 32, friend = true, guid = "Player-1", buffs = {} }
login("Combat", 32); M.P.party = { friend }
target(enemy({ level = 32, elite = true, inMelee = true, threat = 3, fighting = true })); pull(); go("Sinister Strike"); look(ns)
check("a tank is with you: Feint at once", s().groupTank == true and ring() == "Feint", ring()); done()
friend.role = "HEALER"; login("Combat", 32); M.P.party = { friend }
target(enemy({ level = 32, elite = true, inMelee = true, threat = 3, fighting = true })); pull(); go("Sinister Strike"); pass(5); look(ns)
check("nobody is the tank: no Feint", s().groupTank == false and ring() ~= "Feint", ring()); done()
-- Expose Armor on a boss, when no Warrior does it
for class, wants in pairs({ PRIEST = "Expose Armor", WARRIOR = "Eviscerate" }) do
  friend.class = class; login("Combat", 42); M.P.party = { friend }
  target(enemy({ level = -1, elite = true, inMelee = true, threat = 0, fighting = true })); pull(); look(ns)
  for _ = 1, 3 do go("Sinister Strike"); pass(5) end
  go("Slice and Dice"); pass(1); ns.C.tracker.points, M.P.target.points = { [s().target.key] = 5 }, 5
  for _, key in ipairs({ "Blade Flurry", "Adrenaline Rush", "Shank" }) do if id[key] then M.P.cooldowns[id[key]] = M.now + 60 end end
  M.P.power[3] = 100; look(ns)
  check("a boss, with a " .. class .. " in the group: " .. wants, ring() == wants, ring()); done()
end
login("Combat", 32); M.P.group = true
target(enemy({ level = 32, inMelee = true, threat = 3, fighting = true })); pull(); go("Sinister Strike"); pass(5); go("Feint"); look(ns, 1)
check("two friends, an enemy like any other: no Evasion", ring() ~= "Evasion", ring()); done()

-- Every guide's main finisher has to come up, and no point goes into an enemy that holds five
local function pressed(round, word) return select(2, round:gsub(word, "")) end
for _, x in ipairs({ { "Combat", 16 }, { "Combat", 22 }, { "Combat", 40 }, { "Combat", 60 }, { "Assassination", 30 }, { "Subtlety", 24 } }) do
  local got = fight(x[1], x[2], 60, { elite = true })
  has(("%s %d, a long fight"):format(x[1], x[2]), got, "Eviscerate", "Slice and Dice"); done()
end
for _, x in ipairs({ { "Combat", 32 }, { "Assassination", 60 }, { "Subtlety", 60 } }) do
  login(x[1], x[2], { main = DAGGER, kill = 20 })
  target(enemy({ kind = "Elemental", level = x[2], inMelee = true, threat = 3 })); look(ns); pull(); look(ns); go("Shank"); go("Slice and Dice")
  M.P.target.points, M.P.cooldowns[id["Shank"]] = 5, M.now + 60
  ns.C.tracker.points = { [s().target.key] = 5 }
  if id["Death Mark"] then M.P.cooldowns[id["Death Mark"]] = M.now + 60 end
  local waits = true
  for energy = 0, 70, 2 do
    M.P.power[3] = energy; look(ns, 0.01)
    waits = waits and (s():comboPoints() == 5) and not ({ ["Sinister Strike"] = true, ["Mutilate"] = true, ["Hemorrhage"] = true })[ring()]
  end
  check(x[1] .. ": at five points it waits for the finisher", waits, ring()); leave()
end
login("Combat", 32, { kill = 20 })
target(enemy({ level = 32, inMelee = true, threat = 3 })); pull(); look(ns); go("Sinister Strike"); pass(15)
ns.C.tracker.points = { [s().target.key] = 3 }; M.P.power[3] = 100; look(ns)
check("nearly over, three points: the finisher, no new point", ring() == "Eviscerate", ringWhy())
leave()

-- Shank without a number for the energy
login("Combat", 52)
target(enemy({ level = 52, inMelee = true, threat = 3 })); pull(); go("Sinister Strike"); pass(1); look(ns)
check("just after a strike: Shank has room", ring() == "Shank", ring())
pass(9); look(ns)
check("a long walk later, energy full again: strike first", ring() == "Sinister Strike", ring())
M.P.power[3] = 30; look(ns)
check("the game says you cannot pay for a strike: Shank", ring() == "Shank", ring()); leave()

-- Vanish hides you again: the first strike is back
login("Combat", 60); M.P.group = true
target(enemy({ level = 60, elite = true, inMelee = true, threat = 0, fighting = true })); pull(); go("Sinister Strike"); pass(8); look(ns)
M.stealth(true, 1); look(ns)
check("hidden in the fight: Garrote", ring() == "Garrote", ring()); M.stealth(false); done()

-- With a client that shows energy: Shank never overflows
login("Combat", 60); M.readable.power = true
target(enemy({ level = 60, inMelee = true, threat = 3 })); pull(); go("Sinister Strike")
M.P.power[3] = 90; look(ns); local full = ring()
M.P.power[3] = 60; look(ns)
check("Shank only with room for its energy", full ~= "Shank" and ring() == "Shank", full .. " " .. ring())
M.P.power[3] = 3; look(ns)
check("no energy: wait", ring() == "Melee" and why() == "Wait for energy: your swings still hit.", ringWhy())
M.readable.power = nil; leave()

---------------------------------------------------------------------------
-- Assassination
---------------------------------------------------------------------------

round = fight("Assassination", 60, 40, { elite = true }, { group = true, main = DAGGER })
starts("Assassination in a group", round, "Garrote > Slice and Dice")
has("Assassination: a full Eviscerate behind Cold Blood", round, "Mutilate > Cold Blood", "Eviscerate", "Shank")
never("Assassination: it waits for Mutilate", round, "Sinister Strike", "Rupture"); done()
starts("Assassination alone", fight("Assassination", 60, 16, nil, { main = DAGGER }), "Stealth > Garrote > Slice and Dice"); done()
starts("...on something that dies quickly", fight("Assassination", 60, 16, nil, { main = DAGGER, kill = 12 }), "Stealth > Ambush"); done()
round = fight("Assassination", 42, 20)
has("Assassination without daggers", round, "Sinister Strike"); never("Assassination without daggers", round, "Mutilate")
done(); look(ns, 2)
check("...and it says why", missing():find("No dagger", 1, true) ~= nil, missing())
round = fight("Assassination", 32, 30, nil, { main = DAGGER })
has("Assassination before 40 plays Combat's round", round, "Sinister Strike", "Slice and Dice", "Shank"); done()
-- a dagger in one hand only
login("Assassination", 42, { main = DAGGER, off = SWORD }); look(ns, 2)
check("a sword in the left hand: said before the pull", missing():find("No dagger", 1, true) ~= nil, missing())
target(enemy({ level = 42, inMelee = true })); pull(); go("Shank"); M.P.power[3] = 45; look(ns)
check("...and no waiting for Mutilate", ring() == "Sinister Strike", ring()); leave()
-- the game does not say what is in the left hand: with energy enough and still no Mutilate
login("Assassination", 42, { main = DAGGER, off = { 9, 9 } }); M.P.unusable[id["Mutilate"]] = true
check("unknown is not wrong", s().offHandType == nil and not missing():find("No dagger", 1, true), missing())
target(enemy({ level = 42, inMelee = true })); pull(); go("Shank"); M.P.power[3] = 45; look(ns)
check("a dagger: wait for Mutilate's energy", ring() == "Melee", ring())
M.P.power[3] = 80; look(ns)
check("...it cannot be used at all: Sinister Strike", ring() == "Sinister Strike", ring()); leave()

---------------------------------------------------------------------------
-- Subtlety
---------------------------------------------------------------------------

round = fight("Subtlety", 60, 40, { elite = true }, { group = true })
starts("Subtlety in a group: the bleeds, then Death Mark", round, "Garrote > Shank > Rupture > Premeditation")
has("Subtlety in a group", round, "Death Mark", "Hemorrhage", "Shank", "Ghostly Strike")
never("Subtlety", round, "Slice and Dice", "Sinister Strike"); done()
round = fight("Subtlety", 60, 60, nil, { group = true })
check("Garrote comes back after Ghostly Strike", round:find("Ghostly Strike.*Garrote") ~= nil, round); done()
starts("Subtlety alone: Death Mark first", fight("Subtlety", 60, 16, nil, { kill = 16 }), "Stealth > Garrote > Shank > Death Mark"); done()
round = fight("Subtlety", 40, 60, { elite = true })
check("Subtlety at 40, a long fight: Death Mark is the main finisher", pressed(round, "Death Mark") >= 3 and pressed(round, "Rupture") <= 2, round); done()
-- The points his talents add: the game hides them in a fight, so the coach has to count right
login("Subtlety", 40); target(enemy({ level = 40, inMelee = true })); go("Garrote"); pull(); look(ns)
check("Garrote with all of Initiative: two points", s():comboPoints() == 2 and M.P.target.points == 2, s():comboPoints())
go("Shank"); look(ns)
check("...and two from Shank with all of Boot Knife", s():comboPoints() == 4, s():comboPoints())
check("...four: the finisher, no strike more", ring() == "Death Mark", ring()); leave()
login("Subtlety", 21); target(enemy({ level = 21, inMelee = true })); go("Garrote"); pull(); look(ns)
check("Garrote before the last point of Initiative: one is sure", s():comboPoints() == 1, s():comboPoints()); leave()
login("Subtlety", 34); target(enemy({ level = 34, inMelee = true })); pull(); go("Hemorrhage"); look(ns)
target(enemy({ level = 34, inMelee = true })); look(ns); go("Shank"); look(ns)
check("Shank without Boot Knife on a second enemy: the points on the first stay", next(ns.C.tracker.points) ~= nil and ns.C.tracker.points[s().target.key] == nil); leave()
login("Subtlety", 60)
target(enemy({ level = 60, elite = true, inMelee = true, threat = 3 })); pull(); look(ns); go("Hemorrhage")
ns.C.tracker.immune = { [s().target.key .. "|Garrote"] = true }; pass(5); go("Shank"); look(ns)
check("it cannot bleed: Ghostly Strike opens no door for Garrote", play(20):find("Ghostly Strike", 1, true) == nil); leave()
round = fight("Subtlety", 32, 16, nil, { kill = 16 })
has("Subtlety at 32: Rupture", round, "Hemorrhage", "Rupture"); never("Subtlety at 32", round, "Slice and Dice", "Sinister Strike"); done()
round = fight("Subtlety", 60, 40, { kind = "Elemental" })
starts("something that does not bleed", round, "Stealth > Cheap Shot > Shank > Death Mark"); never("...", round, "Garrote", "Rupture"); has("...", round, "Death Mark"); done()
round = fight("Subtlety", 20, 30, nil, {})
has("Subtlety before Hemorrhage", round, "Garrote", "Sinister Strike", "Slice and Dice"); never("Subtlety before Hemorrhage", round, "Rupture"); done()

---------------------------------------------------------------------------
-- Which poison now
---------------------------------------------------------------------------

login("Combat", 32)
M.P.mainHand, M.P.offHand = false, false; look(ns, 2)
check("no poison on either weapon", missing() == "No main-hand poison | No off-hand poison", missing())
check("...none carried: brew it", ns.C.lastView.missing[1].hint:find("brew some first", 1, true) ~= nil, ns.C.lastView.missing[1].hint)
M.P.items = { [6949] = 5 }; look(ns, 2)
check("...carried: where to click", ns.C.lastView.missing[1].hint:find("right hand", 1, true) ~= nil and ns.C.lastView.missing[2].hint:find("left hand", 1, true) ~= nil, ns.C.lastView.missing[1].hint)
local function made(name) for _, m in ipairs(ns.Engine.macros(ns.C.profile, s())) do if m.name == name then return m.body end end end
check("the poison macro takes the one you carry", made("CC Poison") == "#showtooltip Instant Poison\n/use item:6949", made("CC Poison"))
check("alone: Instant on both", family("mainpoison").pick == "Instant Poison" and family("offpoison").pick == "Instant Poison")
M.P.group = true; look(ns, 2)
check("in a group: Deadly on the off hand", family("mainpoison").pick == "Instant Poison" and family("offpoison").pick == "Deadly Poison", family("offpoison").pick)
-- the game gives a poison a number; the cast that comes with it gives it a name
T.cast(id["Instant Poison"]); M.P.offHand = 21; M.fire("WEAPON_ENCHANT_CHANGED"); look(ns)
check("...Instant is on it: better is Deadly", missing():find("Better: Deadly Poison", 1, true) ~= nil, missing())
M.P.group = nil; look(ns, 2)
check("...alone again it is right", family("offpoison").ok == true and not missing():find("off-hand", 1, true), missing())
T.cast(id["Crippling Poison"]); M.P.offHand = 22; M.fire("WEAPON_ENCHANT_CHANGED"); look(ns)
check("a slowing poison was put there on purpose", family("offpoison").now == "Crippling Poison" and family("offpoison").ok == true, tostring(family("offpoison").now))
login("Combat", 60)
check("at 60: Deadly on the off hand, also alone", family("offpoison").pick == "Deadly Poison")
login("Combat", 24, { without = { ["Instant Poison"] = true, ["Crippling Poison"] = true, ["Mind-numbing Poison"] = true } })
M.P.mainHand = false; look(ns, 2)
check("a client that does not list the recipes: still a word", missing() == "No poison", missing())
login("Combat", 12); M.P.mainHand, M.P.offHand = false, false; look(ns, 2)
check("before the quest: no word about poison", missing() == "", missing())

---------------------------------------------------------------------------
-- The other two families, keys, buttons, tips
---------------------------------------------------------------------------

local function strike(spec, level, o, more)
  login(spec, level, o); M.P.group = o and o.group
  target(enemy(more)); look(ns)
  local key = family("opener") and family("opener").pick
  done()
  return key
end
check("first strike: alone the stun", strike("Combat", 60) == "Cheap Shot")
check("first strike: in a group the bleed", strike("Combat", 60, { group = true }) == "Garrote")
check("first strike: alone with a dagger", strike("Combat", 60, { main = DAGGER }) == "Ambush")
check("first strike: Subtlety", strike("Subtlety", 60) == "Garrote" and strike("Subtlety", 60, nil, { elite = true }) == "Cheap Shot")
check("first strike: Subtlety's own words", (function()
  login("Subtlety", 32); target(enemy()); look(ns)
  for _, row in ipairs(family("opener").rows) do if row.key == "Garrote" then return row.text:find("Your usual one", 1, true) ~= nil end end
end)()); done()
login("Combat", 8); check("first strike: with a sword nothing to hide for", family("opener").pick == nil and family("opener").note:find("walk up, no need to hide", 1, true) ~= nil, family("opener").why)
check("finisher: before Slice and Dice no word about faster swings", family("finisher").why == "With five points: your big hit.", family("finisher").why)
login("Combat", 16); target(enemy()); look(ns)
check("first strike at 16: not needed", ring() == "Sinister Strike" and family("opener").why:find("hidden already", 1, true) ~= nil, family("opener").why)
M.stealth(true, 1); look(ns); check("...hidden anyway: Garrote", ring() == "Garrote", ring()); M.stealth(false); leave()
login("Combat", 60); check("finisher: first the swings", family("finisher").pick == "Slice and Dice" and family("finisher").ok == nil)
login("Subtlety", 32); check("finisher: Subtlety at 32", family("finisher").pick == "Rupture", family("finisher").pick)
login("Subtlety", 60); check("finisher: Subtlety at 60", family("finisher").pick == "Death Mark", family("finisher").pick)

for spec, main in pairs({ Combat = "Sinister Strike", Assassination = "Mutilate", Subtlety = "Hemorrhage" }) do
  login(spec, 60, { main = DAGGER })
  local steps = ns.Engine.smartSteps(ns.C.profile, s(), {})
  local only = #steps.entries > 0
  for _, e in ipairs(steps.entries) do only = only and e.key == main end
  check(spec .. ": the smart key is the main attack", only, steps.sequence)
  check(spec .. ": CC Pull from hiding and from the open", made("CC Pull") == ("#showtooltip\n/startattack [nostealth]\n/cast [stealth] %s; %s"):format(spec == "Combat" and "Ambush" or "Garrote", main), made("CC Pull"))
  for _, m in ipairs(ns.Engine.macros(ns.C.profile, s())) do check(spec .. " " .. m.name .. ": short, no modifier", #m.body <= 255 and not m.body:find("mod", 1, true), m.body) end
  for _, group in ipairs({ "fight", "react", "prep" }) do check(spec .. ": room on the bar " .. group, #ns.C.profile.bars[group] <= 12, #ns.C.profile.bars[group]) end
  check(spec .. ": every first strike has a button in Stealth", #ns.C.profile.bars.forms.stealth <= 12)
end

for _, x in ipairs({ { "Combat", 60, SWORD, "Cheap Shot" }, { "Combat", 16, SWORD, "Garrote" }, { "Combat", 8, DAGGER, "Backstab" }, { "Assassination", 32, SWORD, "Cheap Shot" },
  { "Assassination", 32, DAGGER, "Ambush" }, { "Subtlety", 32, SWORD, "Garrote" } }) do
  login(x[1], x[2], { main = x[3] })
  check(("CC Pull, %s %d: the strike of the ring"):format(x[1], x[2]), made("CC Pull"):find("[stealth] " .. x[4] .. ";", 1, true) ~= nil, made("CC Pull"))
end
-- Its button is on the bar of the open, and its place is after the strike
login("Subtlety", 24); M.P.group = true
local tanked = enemy({ inMelee = true, threat = 0, fighting = true })
target(tanked); M.stealth(true, 1); look(ns); M.P.cooldowns[id["Garrote"]] = M.now + 5; look(ns)
check("hidden: no Premeditation", ring() ~= "Premeditation", ring())
M.stealth(false); pull(); look(ns)
check("...in the open it comes", ring() == "Premeditation", ringWhy())
leave(); M.P.group = nil; target(nil)
login("Combat", 8); check("CC Pull: nothing for a sword at 8", not made("CC Pull"):find("[stealth]", 1, true), made("CC Pull"))

local function tips(spec, level, summary, before)
  login(spec, level, { main = DAGGER })
  if before then T.cast(id[before]); M.advance(40); look(ns) end   -- longer ago than the fight
  local f = { duration = 25, casts = {}, castCount = {}, spent = 0, spentBy = {}, swings = 10, targets = 1, missed = 0, missedBy = {} }
  for k, v in pairs(summary) do f[k] = v end
  f.most = f.most or f.targets
  return table.concat(ns.Engine.report(ns.C.profile, f, s()).tips, " | ")
end
local good = { ["Sinister Strike"] = 5, ["Eviscerate"] = 1, ["Slice and Dice"] = 1, ["Shank"] = 2 }
check("a good fight: nothing to say", tips("Combat", 60, { castCount = good }) == "", tips("Combat", 60, { castCount = good }))
has("points never spent", tips("Combat", 8, { castCount = { ["Sinister Strike"] = 8 } }), "five combo points at most")
never("...three enemies died on them, which nobody can help", tips("Combat", 1, { targets = 3, castCount = { ["Sinister Strike"] = 14 } }), "five combo points")
has("spent too early", tips("Combat", 8, { castCount = { ["Sinister Strike"] = 6, ["Eviscerate"] = 4 } }), "Wait for more combo points")
has("two enemies", tips("Combat", 60, { targets = 2, castCount = good }), "Blade Flurry")
never("...but it was not ready", tips("Combat", 60, { targets = 2, castCount = good }, "Blade Flurry"), "Blade Flurry")
local cold = { ["Mutilate"] = 5, ["Eviscerate"] = 1, ["Slice and Dice"] = 1, ["Shank"] = 2 }
has("Cold Blood", tips("Assassination", 60, { elite = true, castCount = cold }), "Cold Blood was ready")
cold["Eviscerate"] = nil
never("...without the points for it", tips("Assassination", 60, { elite = true, castCount = cold }), "Cold Blood")
never("one Rupture on a weak enemy: the ring asked for it", tips("Subtlety", 32, { duration = 11, castCount = { ["Hemorrhage"] = 4, ["Rupture"] = 1 } }), "Rupture")
has("Slice and Dice, Shank", tips("Combat", 60, { castCount = { ["Sinister Strike"] = 4, ["Eviscerate"] = 1 } }), "Slice and Dice was never on", "Shank gives you")
never("...not with several enemies: the points go to each of them", tips("Combat", 60, { targets = 3, castCount = { ["Sinister Strike"] = 9, ["Eviscerate"] = 1 } }), "Slice and Dice")
local mark = { ["Hemorrhage"] = 9, ["Rupture"] = 3, ["Death Mark"] = 1, ["Shank"] = 2 }
has("Death Mark", tips("Subtlety", 60, { elite = true, castCount = mark }), "Death Mark is ready again")
never("...not with several enemies", tips("Subtlety", 60, { elite = true, targets = 3, castCount = mark }), "Death Mark")
has("Mutilate", tips("Assassination", 60, { castCount = { ["Sinister Strike"] = 4, ["Mutilate"] = 1, ["Eviscerate"] = 1 } }), "Mutilate gives two")
has("Hemorrhage", tips("Subtlety", 60, { castCount = { ["Sinister Strike"] = 4, ["Eviscerate"] = 1 } }), "Hemorrhage does the work")
check("no errors logged", T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
