-- When a fight starts and ends, who is in it, and what a kill teaches.
local T = ...
local M = T.M
local check, load, tick, cast, target = T.check, T.frozen, T.tick, T.cast, T.target

local n = 0
local function enemy(more)
  n = n + 1
  local t = { name = "Boar", level = 12, hostile = true, guid = "Creature-" .. n }
  for k, v in pairs(more or {}) do t[k] = v end
  return t
end
local function warlock()
  M.player({ class = "WARLOCK", className = "Warlock", level = 13, mana = 900, maxMana = 900,
    spells = { [686] = { name = "Shadow Bolt", cost = 25 }, [348] = { name = "Immolate", cost = 25 }, [172] = { name = "Corruption", cost = 35 },
      [980] = { name = "Bane of Agony", cost = 25 }, [1454] = { name = "Life Tap", cost = 0 }, [687] = { name = "Demon Skin", cost = 50 },
      [5697] = { name = "Unending Breath", cost = 50 }, [5019] = { name = "Shoot", cost = 0 } },
    book = { 686, 348, 172, 980, 1454, 687, 5697, 5019 }, equipped = { [18] = 11287 } })
  M.P.buffs, M.P.pet = { ["Demon Skin"] = true }, { family = "Voidwalker" }
end
local function pull() M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED") end
local function leave() M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED") end
local function run(ns, seconds) local f; for _ = 1, seconds * 2 do M.advance(0.5); f = tick(ns) end return f end

warlock()
local ns = load()
local tracker = ns.C.tracker
run(ns, 1)
local function here(key) return tracker:debuffLeft(ns.C.targetKey, key, M.now) end

-- 1. A spell cast right after a kill belongs to the next fight
target(enemy()); run(ns, 1); pull(); cast(980); M.advance(1.5); cast(172); run(ns, 10)
leave(); target(enemy()); M.advance(0.2); cast(980); tick(ns)
M.advance(0.2); pull(); M.advance(0.5); tick(ns)
check("a pull 0.2 s after a kill keeps its timer", here("Bane of Agony") > 20, here("Bane of Agony"))
check("and the first fight was reported", ns.C.lastReport ~= nil)
leave(); run(ns, 3)

-- 2. The next enemy is on you 0.1 s after a kill: the late report does not close that fight
target(enemy()); pull(); cast(980); run(ns, 10); leave(); M.advance(0.1)
target(enemy()); pull(); cast(980); M.advance(0.5); tick(ns)
check("a fight that starts at once is not closed by the last one", tracker.fight ~= nil and here("Bane of Agony") > 20 and ns.C.lastState:castsOnTarget("Bane of Agony") == 1)
run(ns, 5); leave(); run(ns, 1)
check("and it gets its own report", tracker.last and tracker.last.castCount["Bane of Agony"] == 1 and math.abs(tracker.last.duration - 5.5) < 0.6, tracker.last and tracker.last.duration)

-- 3. The two combat flags differ for a moment at the end of a fight: no ghost fight
target(enemy()); pull(); cast(980); run(ns, 5)
M.P.combatLingers = true; leave(); for _ = 1, 30 do M.advance(0.1); tick(ns) end
M.P.combatLingers = nil; run(ns, 5)
check("a combat flag that lingers starts no fight", tracker.fight == nil and ns.C.lastState.inCombat == false)
target(nil); run(ns, 5)

-- 4. What a kill teaches: only an enemy seen dead counts
ClassCoachCharDB.kill = nil
for _ = 1, 5 do target(enemy()); run(ns, 1); pull(); cast(980); M.advance(1.6); cast(172); run(ns, 4); leave(); run(ns, 3) end
check("five fights without a kill (you died, or it ran) teach no kill time", ClassCoachCharDB.kill == nil, ClassCoachCharDB.kill and ClassCoachCharDB.kill.n)
for _ = 1, 5 do
  local e = enemy(); target(e); run(ns, 1); pull(); cast(980); M.advance(1.6); cast(172); run(ns, 8)
  e.dead = true; leave(); run(ns, 3)
end
check("five kills do, also when the enemy dies in the last moment", ClassCoachCharDB.kill and ClassCoachCharDB.kill.n == 5, ClassCoachCharDB.kill and ClassCoachCharDB.kill.n)
check("the time is right", math.abs(ClassCoachCharDB.kill.avg - 9.6) < 0.5, ClassCoachCharDB.kill.avg)
ClassCoachCharDB.kill = nil
-- ...and only one that says something about the next: alone, one enemy, not an elite
local function killed(more, other)
  local e = enemy(more); target(e); run(ns, 1); pull(); cast(980); run(ns, 4)
  if other then local second = enemy(); target(second); cast(980); run(ns, 4); second.dead = true; run(ns, 1); target(e) end
  e.dead = true; leave(); run(ns, 3)
  return ClassCoachCharDB.kill and ClassCoachCharDB.kill.n
end
check("two enemies in one fight teach nothing", killed(nil, true) == nil, ClassCoachCharDB.kill and ClassCoachCharDB.kill.avg)
check("nor does an elite", killed({ elite = true }) == nil, ClassCoachCharDB.kill and ClassCoachCharDB.kill.avg)
M.P.group = true; check("nor a kill with others", killed() == nil, ClassCoachCharDB.kill and ClassCoachCharDB.kill.avg); M.P.group = nil
check("a plain one does", killed() == 1, ClassCoachCharDB.kill and ClassCoachCharDB.kill.n)
ClassCoachCharDB.kill = nil

-- 5. Who counts as an enemy
local a, b = enemy(), enemy()
target(a); run(ns, 1); pull(); cast(980); run(ns, 2)
check("one enemy", ns.C.lastState:enemies() == 1, ns.C.lastState:enemies())
target({ name = "Friend", level = 12, hostile = false, player = true, guid = "Player-7" }); cast(5697); run(ns, 1)
check("a spell on a friend makes no enemy of him", ns.C.lastState:enemies() == 1, ns.C.lastState:enemies())
target(nil); cast(5697); run(ns, 1)
check("nor does a spell on nobody", ns.C.lastState:enemies() == 1, ns.C.lastState:enemies())
target(b); cast(980); cast(172); run(ns, 1)
check("two enemies", ns.C.lastState:enemies() == 2, ns.C.lastState:enemies())
b.dead = true; run(ns, 1)
check("one of them dies: one left, and nothing ticks on the dead one", ns.C.lastState:enemies() == 1 and #tracker:dotsOn(ns.C.targetKey, M.now) == 0, ns.C.lastState:enemies())
check("...and no icon says \"0s\" about it", T.timers(tick(ns)):find("%d+s") == nil, T.timers(ns.Panel.frame))
target(a); local f = run(ns, 1)
check("no 'other enemy still ticking' for a corpse", f.dots.text:find("other enem", 1, true) == nil, f.dots.text)
target(enemy()); cast(980); run(ns, 16)
check("an enemy you did not touch for 15 seconds, with a spell still ticking on it, counts", ns.C.lastState:enemies() == 2, ns.C.lastState:enemies())
for _ = 1, 8 do cast(5019); run(ns, 1) end
check("nothing ticking any more: it died to your damage over time, or it is gone", ns.C.lastState:enemies() == 1, ns.C.lastState:enemies())
run(ns, 20)
check("the one in front of you counts as long as it lives", ns.C.lastState:enemies() == 1, ns.C.lastState:enemies())
leave(); run(ns, 1)
check("the report still knows you fought three", tracker.last.targets == 3, tracker.last.targets)
check("...and that it was never more than two at a time", tracker.last.most == 2, tracker.last.most)
target(nil)
-- Two that attack you while you cast at one of them
target(enemy()); pull(); cast(980); run(ns, 1)
M.P.plates = { nameplate1 = M.P.target, nameplate2 = enemy({ threat = 3 }) }; M.P.target.threat = 3
for i = 1, 2 do M.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
run(ns, 4); M.P.plates = nil; run(ns, 1); leave(); run(ns, 1)
check("the report knows about the second one", tracker.last.targets == 1 and tracker.last.most == 2, tracker.last.targets .. " " .. tracker.last.most)
target(nil)

-- 5b. One dies to your damage over time while you look at another: its nameplate tells, and nobody waits for the timer
for _, dungeon in ipairs({ false, true }) do   -- told apart by the game's id, and by the nameplate where that is hidden
  local where = dungeon and " (in a dungeon)" or ""
  local far, near, stranger = enemy({ threat = 3 }), enemy({ threat = 3 }), enemy()
  local function two()
    far.dead, near.dead, stranger.dead = nil, nil, nil
    M.P.instance = dungeon or nil
    M.plate("nameplate1", far); M.plate("nameplate2", near); M.plate("nameplate3", stranger)
    target(far); run(ns, 1); pull(); cast(980); run(ns, 1); target(near); cast(980); run(ns, 1)
  end
  local function over() leave(); run(ns, 1); target(nil); for i = 1, 3 do M.plate("nameplate" .. i, nil) end; run(ns, 6) end
  local function count() return ns.C.lastState:enemies(), ns.C.lastView.otherDotted end
  two()
  local living, ticking = count()
  check("two enemies, a spell on both" .. where, living == 2 and ticking == 1, living .. " " .. ticking)
  stranger.dead = true; tick(ns)
  check("one dies that you never cast at: not your kill" .. where, tracker.fight.lastDeath == nil and count() == 2)
  far.dead = true; tick(ns); living, ticking = count()
  check("the other one dies: gone at the next look" .. where, living == 1 and ticking == 0 and tracker.fight.lastDeath == M.now, living .. " " .. ticking)
  over(); two()
  far.dead = true; M.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1"); M.P.plates.nameplate1 = nil; tick(ns); living, ticking = count()
  check("it dies and its plate goes between two looks: the same" .. where, living == 1 and ticking == 0, living .. " " .. ticking)
  over(); two()
  M.plate("nameplate1", nil); far.threat = nil; tick(ns); living, ticking = count()
  check("a living one walks out of sight: it still counts, and so does its timer" .. where, living == 2 and ticking == 1, living .. " " .. ticking)
  M.P.plates.nameplate2 = nil; target(nil); M.P.plates.nameplate2 = near; near.dead = true
  leave()
  check("the last one dies as the fight ends, with nobody targeted: a kill" .. where, tracker.last.killed == true)
  over()
end
M.P.instance, M.P.plates = nil, nil; ClassCoachCharDB.kill = nil

-- 6. An immunity is remembered for the whole fight, however many spells you cast
target(enemy({ elite = true })); run(ns, 1); pull()
for _ = 1, 2 do cast(348); M.fire("UNIT_COMBAT", "target", "IMMUNE"); run(ns, 1) end
check("immune to Immolate", ns.C.lastState:immune("Immolate") == true)
for _ = 1, 45 do cast(172); M.advance(1.5) end; tick(ns)
check("still, 45 spells later", ns.C.lastState:immune("Immolate") == true)
leave(); run(ns, 1); target(nil)
-- 6b. You press Tab while a spell is still on its way to the enemy before
M.P.mana = 900; ns.C.ledger.mana, ns.C.manaLevel = 900, nil
local first, second = enemy({ elite = true }), enemy({ elite = true })
target(second); run(ns, 1); pull(); cast(980); cast(172); run(ns, 1)
check("the second enemy only wants Immolate", tick(ns).name.text == "Immolate", tick(ns).name.text)
target(first); M.P.cast = { id = 348, from = M.now, ends = M.now + 2 }; M.fire("UNIT_SPELLCAST_START", "player", "g", 348)
check("cast at the one in front of you: it counts as there", tick(ns).name.text ~= "Immolate")
target(second); M.advance(0.5)
local wants = tick(ns)
check("cast at the first, the second in front of you: it still wants it", wants.name.text == "Immolate", wants.name.text)
M.advance(1.6); M.P.cast = nil; cast(348)
check("and also once it landed on the first", tick(ns).name.text == "Immolate" and here("Immolate") == 0)
leave(); target(nil); run(ns, 6)

-- ...before a fight too: a cast at another enemy is not the pull of this one, but a buff on yourself is on you
target(first); run(ns, 1)
local function asked(spell, at, meta)
  local yours = setmetatable({ opener = { { spell = "Corruption" } }, priority = { { spell = "Shadow Bolt" } }, choices = {},
    spells = setmetatable({ Ward = meta }, { __index = ns.C.profile.spells }) }, { __index = ns.C.profile })
  if meta then yours.opener = { { spell = "Ward", when = function(s) return s:buffLeft("Ward") == 0 end }, { spell = "Corruption" } } end
  local state = setmetatable({ inCombat = false, meta = yours.spells, spells = setmetatable({ Ward = { name = "Ward", id = 172 } }, { __index = ns.C.lastState.spells }),
    casting = { key = spell, name = spell, left = 1, target = at } }, { __index = ns.C.lastState })
  local step = ns.Engine.next(yours, state)
  return step and step.key
end
check("your pull is on its way: the fight has begun", asked("Immolate", ns.C.targetKey) == "Shadow Bolt", asked("Immolate", ns.C.targetKey))
check("on its way to another enemy: here it has not", asked("Immolate", "np:elsewhere") == "Corruption", asked("Immolate", "np:elsewhere"))
check("a buff begun with another enemy in front of you is not asked for again", asked("Ward", "np:elsewhere", { buff = 300, self = true }) == "Corruption",
  asked("Ward", "np:elsewhere", { buff = 300, self = true }))
target(nil); run(ns, 1)

-- 6c. Somebody of your group dies
M.P.group = true; pull(); run(ns, 1)
target({ name = "Friend", level = 12, player = true, class = "MAGE", dead = true, guid = "Player-1" })
f = tick(ns); local early = f.name.text .. " " .. f.why.text; f = run(ns, 3)
check("a dead friend is not a dead enemy", tracker:sinceDeath(M.now) == math.huge and not (early .. f.name.text):find("dead", 1, true) and not early:find("ending", 1, true), early .. " / " .. f.name.text)
leave(); run(ns, 1)
check("and no kill", tracker.last.killed == false)
M.P.group = nil; target(nil); run(ns, 1)
target(enemy({ hostile = false, dead = true })); M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); f = tick(ns)
check("a dead enemy that the game no longer calls an enemy is still a kill", tracker:sinceDeath(M.now) < 1)
leave(); run(ns, 1); target(nil)
check("no errors so far", ns.C.lastError == nil and T.errors() == 0, ns.C.lastError)

target({ name = "Rival", level = 13, hostile = true, player = true, dead = true, guid = "Player-8" }); M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); f = tick(ns)
check("so is a dead player of the other side", tracker:sinceDeath(M.now) < 1)
leave(); run(ns, 1); target(nil)
-- 6d. The report: whom you fought, and what it must not push away
local function said() return T.note(tick(ns)) end
target(enemy({ name = "Old Boar", level = 11 })); run(ns, 1); pull(); cast(980); run(ns, 5); leave(); run(ns, 1)
check("the report names the enemy, though a fight hides his name", said():find("^Old Boar %(11%): ") ~= nil, said())
target({ name = "Rival", level = 13, hostile = true, player = true, guid = "Player-9" }); run(ns, 1)
check("another player's name is never kept", ns.C.targetName == nil, tostring(ns.C.targetName))
M.P.instance = true; target(enemy({ name = "Second Boar" })); run(ns, 1); pull(); cast(980); run(ns, 5); leave(); run(ns, 1)
check("a name nobody could read is not the one of the enemy before", said():find("^Fight: ") ~= nil, said())
M.P.instance = nil; target(nil); run(ns, 20)
target(enemy()); run(ns, 1); pull(); cast(980); run(ns, 5); M.P.level = 14; M.fire("PLAYER_LEVEL_UP", 14); leave(); run(ns, 1)
check("a level-up in the fight: its note stays, the report waits", said():find("Level 14", 1, true) ~= nil and ns.C.lastReport.headline:find("Boar", 1, true) ~= nil, said())
M.printed = {}; SlashCmdList.CLASSCOACH("last")
check("in /coach last", table.concat(M.printed, " "):find("Boar", 1, true) ~= nil, table.concat(M.printed, " "))
target(enemy()); run(ns, 1); pull(); cast(980); run(ns, 5); leave(); run(ns, 1)
check("the next fight has its report again, however soon", said():find("Boar", 1, true) ~= nil and said():find("Level 14", 1, true) == nil, said())
M.P.level = 13; M.fire("PLAYER_LEVEL_UP", 13); target(nil); run(ns, 30)

-- 6e. "Let your wand do the work" is no advice for who has none
local spent = { duration = 20, spent = 400, spentPct = 60, endPct = 20, targets = 1, missedBy = {}, spentBy = {}, castCount = {},
  casts = { { name = "Shadow Bolt", count = 6, mana = 400 } } }
local function goal(hasWand, free)
  local p, s = setmetatable({ tips = {}, freeDamage = free }, { __index = ns.C.profile }), setmetatable({ hasWand = hasWand }, { __index = ns.C.lastState })
  return ns.Engine.report(p, spent, s).goal or ""
end
check("with a wand: the wand", goal(true, "your wand"):find("let your wand do the work", 1, true) ~= nil, goal(true, "your wand"))
check("without one it is not named", not goal(false, "your wand"):find("wand", 1, true), goal(false, "your wand"))
check("something else that is free still is", goal(false, "your melee swings"):find("your melee swings", 1, true) ~= nil)
local function either(s) return s.hasWand and "your wand" or nil end
check("a profile may decide by itself", goal(true, either):find("your wand", 1, true) ~= nil and not goal(false, either):find("Use it less", 1, true), goal(false, either))
check("a profile that says nothing: your attacks", goal(true):find("your demon", 1, true) ~= nil or goal(true):find("your attacks", 1, true) ~= nil, goal(true))

local function tips(hint)
  local p = setmetatable({ tips = {}, restHint = hint }, { __index = ns.C.profile })
  return table.concat(ns.Engine.report(p, spent, ns.C.lastState).tips, " | ")
end
check("little mana left: the report says the same as the checklist", tips(function() return "Life Tap, then eat." end):find("Life Tap, then eat.", 1, true) ~= nil
  and not tips("Life Tap, then eat."):find("Drink before", 1, true), tips("Life Tap, then eat."))

-- 6g. A skull: alone it is far too strong, in a group it is mostly the boss you came for
local function skull(inGroup)
  local s = setmetatable({ inGroup = inGroup, inCombat = false, target = { exists = true, hostile = true, level = -1, elite = true } }, { __index = ns.C.lastState })
  local list = ns.Engine.checklist(ns.C.profile, s)
  return list[1], list[#list]
end
local alone, _, last = (skull(false)), skull(true)
check("alone: walk away", alone.kind == "danger" and alone.hint:find("Walk away", 1, true) ~= nil, alone.hint)
check("in a group: good to know, after what you can do about it", last.soft == true and last.kind == "info" and not last.hint:find("Walk away", 1, true), last.hint)

-- 6f. One resist in a fight is nothing to talk about, two are
local function noted(missed)
  return ns.Engine.report(ns.C.profile, setmetatable({ missed = missed, casts = { { name = "Corruption", count = 4, mana = 100 } } }, { __index = spent }), ns.C.lastState).note
end
check("one of four casts resisted: no word", noted(1) == nil, noted(1))
check("two of four: bad luck, or a higher enemy", noted(2) ~= nil and noted(2):find("2 of your 4 casts were resisted", 1, true) ~= nil, noted(2))

-- 7. /reload in a fight: no event says that a fight is on
warlock(); M.P.combat = true; M.P.target = enemy({ elite = true })
ns = load(); tracker = ns.C.tracker
check("the spells are read, though a fight is on", next(ns.C.spells) ~= nil and ns.C.lastError == nil, ns.C.lastError)
f = run(ns, 3)
check("the fight is known soon", tracker.fight ~= nil and f.name.text == "Bane of Agony", f.name.text)
cast(980); cast(172); M.advance(1); tick(ns)
check("and followed as any other", ns.C.lastState:castsOnTarget("Corruption") == 1 and ns.C.lastState:enemies() == 1)
leave(); run(ns, 3)
check("and it ends", tracker.fight == nil and ns.C.lastState.inCombat == false and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
