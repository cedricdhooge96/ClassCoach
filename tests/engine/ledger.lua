-- The coach's own count of your mana, on a client that never shows the number (as Cedric's).
local T = ...
local M = T.M
local check, load, tick, cast, target, missing = T.check, T.frozen, T.tick, T.cast, T.target, T.missing

M.manaSecret = true
local n = 0
local function login(more)
  local p = { class = "WARLOCK", className = "Warlock", level = 13, mana = 300, maxMana = 300,
    spells = { [686] = { name = "Shadow Bolt", cost = 25 }, [348] = { name = "Immolate", cost = 25 }, [172] = { name = "Corruption", cost = 35 },
      [980] = { name = "Bane of Agony", cost = 25 }, [1454] = { name = "Life Tap", cost = 0 }, [687] = { name = "Demon Skin", cost = 50 },
      [697] = { name = "Summon Voidwalker", cost = 250 }, [5019] = { name = "Shoot", cost = 0 } },
    book = { 686, 348, 172, 980, 1454, 687, 697, 5019 }, equipped = { [18] = 11287 } }
  for k, v in pairs(more or {}) do p[k] = v end
  M.player(p)
  M.P.buffs, M.P.pet = { ["Demon Skin"] = true }, { family = "Voidwalker" }
  local ns = load()
  M.advance(0.5); tick(ns)
  return ns
end
local function enemy(ns, more)
  n = n + 1
  local t = { name = "Boar", level = 12, hostile = true, guid = "Creature-" .. n }
  for k, v in pairs(more or {}) do t[k] = v end
  target(t); M.advance(0.5); return tick(ns)
end
local function pull() M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED") end
local function leave() M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5) end
-- The real mana, spent and won back as the game does it. The coach never sees it.
local lastSpend = -100
local function press(ns, id) if M.P.spells[id].cost > 0 then lastSpend = M.now end; cast(id); M.advance(0.1); return tick(ns) end
local function pass(ns, seconds)
  local f
  for _ = 1, seconds * 10 do
    M.advance(0.1)
    if M.now - lastSpend > 5 then M.P.mana = math.min(M.P.maxMana, M.P.mana + (M.P.regenIdle or 3) * 0.1) end
    f = tick(ns)
  end
  return f
end
local function off(ns) return math.abs((ns.C.lastState.manaPct or -999) - M.P.mana / M.P.maxMana * 100) end

-- 1. After a login nobody knows your mana: no number, and no "ready"
ClassCoachDB, ClassCoachCharDB = nil, nil
local ns = login({ mana = 260 })
local f = tick(ns)
check("after a login the count is unknown, not full", ns.C.lastState.manaPct == nil, tostring(ns.C.lastState.manaPct))
check("and the coach says so instead of 'ready'", f.status.text:find("mana bar", 1, true) ~= nil and f.status.text:find("Ready", 1, true) == nil, f.status.text)
check("no mana warning made up either", missing(ns):find("Mana", 1, true) == nil, missing(ns))
pass(ns, 101)   -- 3 mana a second: from nothing to 300 in 100 seconds
check("after a rest that fills any bar it is known: full", ns.C.lastState.manaPct ~= nil and ns.C.lastState.manaPct > 99, tostring(ns.C.lastState.manaPct))

ns = login({ mana = 100 })
check("a spell you cannot pay for says how much you have at most", ns.C.lastState.manaPct ~= nil and ns.C.lastState.manaPct < 84, tostring(ns.C.lastState.manaPct))

-- 2. /reload: the count goes on where it was
M.P.mana = 120; ns.C.ledger.mana = 120; tick(ns)
M.fire("PLAYER_LOGOUT"); local saved = ClassCoachCharDB.mana
ns = login({ mana = 120 })
check("a /reload keeps the count", saved ~= nil and ns.C.lastState.manaPct ~= nil and math.abs(ns.C.lastState.manaPct - 40) < 2, tostring(ns.C.lastState.manaPct))
M.fire("PLAYER_LOGOUT"); M.advance(3600)
ns = login({ mana = 260 })
check("an hour later it says nothing any more", ns.C.lastState.manaPct == nil, tostring(ns.C.lastState.manaPct))

-- 3. The level can rise again in a fight
ns.C.ledger.mana, ns.C.ledger.known = 300, true; M.P.mana = 300
enemy(ns, { elite = true }); pull()
for _, id in ipairs({ 980, 172, 348 }) do press(ns, id); pass(ns, 1.5) end
for _ = 1, 6 do f = press(ns, 686); f = pass(ns, 1.5) end
check("low mana: Life Tap", ns.C.lastState.manaLevel == "low" and f.name.text == "Life Tap", f.name.text .. " " .. tostring(ns.C.lastState.manaPct))
local taps = 0
while f.name.text == "Life Tap" and taps < 10 do
  taps = taps + 1
  M.P.mana = math.min(300, M.P.mana + 45); f = press(ns, 1454); f = pass(ns, 1.5)
end
check("two or three taps and it is enough", taps >= 1 and taps <= 3, taps .. " taps, " .. tostring(ns.C.lastState.manaPct))
check("the line is wide, so the level does not go back and forth", ns.C.lastState.manaLevel == "medium" and ns.C.lastState.manaPct >= 40, tostring(ns.C.lastState.manaPct))
f = pass(ns, 25)
check("later in the fight the damage over time comes back", f.name.text == "Bane of Agony", f.name.text)
local s = ns.C.lastState
check("the plan leaves 'low' at the same line as the ring", s.manaPad == 15 and ns.Mana.level(30, { low = 25, medium = 55 }, "low", s.manaPad) == "low"
  and ns.Mana.level(41, { low = 25, medium = 55 }, "low", s.manaPad) == "medium")
check("from low straight past the middle line it still waits for the wide line", ns.Mana.level(60, { low = 25, medium = 55 }, "low", 15) == "medium")

-- 4. The report knows how much was left
leave()
check("the report uses the count when the game says nothing", ns.C.tracker.last.endPct ~= nil and off(ns) < 8, tostring(ns.C.tracker.last.endPct))
target(nil)

-- 5. Regen: the rate read before the pull goes on in the fight, not a guess
M.P.regenIdle = 9; pass(ns, 40); enemy(ns, { elite = true }); pull()
for _, id in ipairs({ 980, 172, 348, 686, 686, 686 }) do press(ns, id); pass(ns, 1.5) end
pass(ns, 15)
check("a long wand phase: the count stays with your real mana", off(ns) < 5, ("%s, really %d"):format(tostring(ns.C.lastState.manaPct), M.P.mana / 3))
leave(); target(nil)

-- 6. Drinking: as much as this water gives, and its regen is not taken for yours
M.P.maxMana, M.P.mana, M.P.regenIdle = 1200, 300, 2
M.advance(0.5); tick(ns); ns.C.ledger.mana = 300
M.P.spells[430] = { name = "Drink", text = "Restores 151 mana over 18 sec. Must remain seated while drinking." }
M.P.buffs["Drink"] = { left = 18, lasts = 18, spell = 430 }; M.fire("UNIT_AURA", "player"); M.P.regenIdle = 25
for _ = 1, 36 do M.advance(0.5); M.P.mana = M.P.mana + 151 / 36 + 1; f = tick(ns) end
M.P.buffs["Drink"] = nil; M.P.regenIdle = 2; M.fire("UNIT_AURA", "player"); M.advance(0.1); f = tick(ns)
check("one drink of cheap water does not fill a big bar", off(ns) < 4, ("%s, really %d"):format(tostring(ns.C.lastState.manaPct), M.P.mana / 12))
check("so the coach still asks you to drink", missing(ns):find("Mana", 1, true) ~= nil, missing(ns))
M.P.buffs["Drink"] = { left = 18, lasts = 18, spell = 430 }; M.P.regenIdle = 25; M.fire("UNIT_AURA", "player"); M.advance(0.1); tick(ns)
enemy(ns); pull(); M.P.regenIdle = 2; M.P.buffs["Drink"] = nil
local before = ns.C.lastState.manaPct
for _ = 1, 100 do M.advance(0.1); tick(ns) end
check("pulled off a drink: the rate read while drinking is not used in the fight", ns.C.lastState.manaPct - before < 3, before .. " -> " .. tostring(ns.C.lastState.manaPct))
leave()

check("no errors logged", T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
