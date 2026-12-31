-- The coach's own count of your mana, on a client that never shows the number (as Cedric's).
local T = ...
local M = T.M
local check, load, tick, cast, target, missing = T.check, T.frozen, T.tick, T.cast, T.target, T.missing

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

-- 6b. "Suggest drinking below" is yours to set
target(nil); M.P.buffs = { ["Demon Skin"] = true }; M.fire("UNIT_AURA", "player")
ns.C.ledger.mana = 600; ClassCoachDB.drinkAt = 60; M.advance(0.5); tick(ns)
check("half your mana, and you want to hear it under 60%", missing(ns):find("Mana about 5%d%%") ~= nil, missing(ns))
ClassCoachDB.drinkAt = 40; M.advance(0.5); tick(ns)
check("...under 40%: no word", not missing(ns):find("Mana", 1, true), missing(ns))
ClassCoachDB.drinkAt = 60

-- 7. A spell you cannot cast now for another reason says nothing about your mana
ns = login({ mana = 300 }); target(nil)
M.P.spells[697].cost = 200; M.P.unusable = { [697] = true }; M.fire("SPELLS_CHANGED"); M.advance(3); tick(ns)
ns.C.ledger.mana, ns.C.ledger.known = 300, true
enemy(ns, { elite = true }); pull()
for _ = 1, 10 do f = press(ns, 686); f = pass(ns, 1.5) end
check("the count follows your casts down, past a spell that is no use in a fight", off(ns) < 5 and ns.C.lastState.manaLevel == "low", tostring(ns.C.lastState.manaPct))
M.P.unusable = nil

-- 8. The game fills your mana by itself
M.P.level, M.P.maxMana, M.P.mana = 14, 330, 330
M.fire("PLAYER_LEVEL_UP", 14); M.advance(0.5); tick(ns)
check("a level-up in the fight: full, and the coach knows", ns.C.lastState.manaPct == 100 and ns.C.lastState.manaLevel == "high", tostring(ns.C.lastState.manaPct))
for _ = 1, 10 do press(ns, 686); pass(ns, 1.5) end
local empty = ns.C.lastState.manaPct
M.P.spells[438] = { name = "Restore Mana", cost = 0, text = "Restores 140 to 180 mana." }
M.P.mana = M.P.mana + 160; M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 438); M.advance(0.5); tick(ns)
check("a mana potion counts, by the least it gives", ns.C.lastState.manaPct - empty > 40 and off(ns) < 10, empty .. " -> " .. ns.C.lastState.manaPct)
M.fire("PLAYER_ALIVE"); tick(ns)
check("PLAYER_ALIVE without a death (at login) keeps the count", ns.C.ledger.known == true)
M.fire("PLAYER_DEAD"); leave(); M.fire("PLAYER_ALIVE"); M.advance(0.5); tick(ns)
check("back from the dead: nobody knows how much you have", ns.C.lastState.manaPct == nil, tostring(ns.C.lastState.manaPct))
ns.C.ledger.mana, ns.C.ledger.known = 300, true; M.fire("PLAYER_UNGHOST"); M.advance(0.5); tick(ns)
check("also when you walked back to your body", ns.C.lastState.manaPct == nil, tostring(ns.C.lastState.manaPct))
target(nil)

-- 8b. The ring that answers your cast already knows what it cost
ns = login({ mana = 300 }); ns.C.ledger.mana, ns.C.ledger.known = 300, true; M.advance(0.5); tick(ns)
local full = ns.C.lastState.manaPct
press(ns, 686)
check("right after a cast: the new count, not the one of a quarter second ago", ns.C.lastState.manaPct < full, full .. " -> " .. ns.C.lastState.manaPct)

-- 8c. A cast that is free for now (Clearcasting)
do
  leave()
  local L, id = ns.C.ledger, 686
  L.mana, L.known, L.lastSpend = L.max * 0.8, true, M.now; M.advance(0.3); tick(ns)
  local had, cost = L.mana, M.P.spells[id].cost
  M.P.spells[id].cost = 0
  M.fire("UNIT_SPELLCAST_SENT", "player", "Boar", "guid", id); M.P.spells[id].cost = cost
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id)
  check("a free cast takes nothing from the count", math.abs(L.mana - had) < 1, had .. " " .. L.mana)
  M.fire("UNIT_SPELLCAST_SENT", "player", "Boar", "guid", id); M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id)
  check("the next one does", math.abs(had - L.mana - cost) < 1, had .. " " .. L.mana)
  local dear = M.P.spells[697]
  local usual = dear.cost
  L.mana, dear.cost = 60, 0; M.P.mana = 60; M.advance(0.5); tick(ns)
  check("a dear spell that is free for now does not lift the count", L.mana < 120, L.mana)
  dear.cost = usual
end

-- 8d. The same with the game's own order of things: the buff is up until the cast is done
do
  target(nil); M.P.mana = 120
  local L = ns.C.ledger
  local function set() L.mana, L.known, L.at, L.lastSpend = 120, true, M.now, M.now; ns.C.manaAt = nil end   -- just spent some: nothing comes back
  local function sent(id, guid) M.fire("UNIT_SPELLCAST_SENT", "player", "", guid, id) end
  local function done(id, guid) M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", guid, id) end
  set(); M.P.free = true; M.advance(0.3); tick(ns)
  check("everything is free: that says nothing about how much you have", math.abs(L.mana - 120) < 1, L.mana)
  local planned = ns.C.spells["Shadow Bolt"].cost
  M.fire("SPELLS_CHANGED"); M.advance(3); tick(ns)
  check("read again while a cast is free: the plan still knows the costs, and so do the questions about your mana", planned == 25
    and ns.C.spells["Shadow Bolt"].cost == 25 and ns.C.costById[686] == 25 and #ns.C.probes > 2, tostring(ns.C.spells["Shadow Bolt"].cost) .. " " .. #ns.C.probes)
  set(); sent(686, "a"); M.fire("UNIT_SPELLCAST_START", "player", "a", 686); M.P.cast = { id = 686, from = M.now, ends = M.now + 2 }
  sent(172, "b"); M.advance(2); M.P.cast, M.P.free = nil, nil; done(686, "a")
  check("a free cast with a cast time, and the next one pressed during it: still free", math.abs(L.mana - 120) < 1, L.mana)
  done(172, "b")
  check("...and the next one is not, though the buff was still up when you pressed it", math.abs(L.mana - 85) < 1, L.mana)
  set(); M.P.free = true; sent(172, "c"); M.P.free = nil; done(980, "d")
  check("a cast that nobody announced costs what the last scan said", math.abs(L.mana - 95) < 1, L.mana)
  done(172, "c")
  check("...and does not use up the word about another one", math.abs(L.mana - 95) < 1, L.mana)
  M.P.free = nil; set(); sent(686, "e"); M.fire("UNIT_SPELLCAST_START", "player", "e", 686); M.advance(1)
  M.P.free = true; sent(686, "f"); M.P.free = nil; done(686, "f")
  check("broken off, then the same spell at once and free: free", math.abs(L.mana - 120) < 1, L.mana)
  set(); M.P.channel = { id = 686, from = M.now, ends = M.now + 5 }; M.P.free = true; sent(172, "h"); M.P.channel, M.P.free = nil, nil; done(172, "h")
  check("a free one pressed in a channel: free", math.abs(L.mana - 120) < 1, L.mana)
end

-- 9. A Druid rests in his form: his mana comes back, not his energy or rage
for _, form in ipairs({ { "a cat", 3 }, { "a bear", 1 } }) do
  ns = login({ powerType = 0, manaToo = true, mana = 100, maxMana = 1000 })
  M.P.powerType, M.P.power = form[2], { [form[2]] = 0 }
  M.advance(0.5); ns.C.ledger.mana, ns.C.ledger.known, ns.C.regen = 100, true, nil
  M.P.regenIdle = 4; tick(ns); f = pass(ns, 60)
  check(form[1] .. " rests: the count stays with his real mana", math.abs(ns.C.ledger.mana / 10 - M.P.mana / 10) < 5, ns.C.ledger.mana .. ", really " .. M.P.mana)
end

-- 10. A channel that gives mana back does so bit by bit
local D = T.duel
ns = D.login("Archer"); M.readable.mana = nil
ns.C.profile.spells.Volley.restores = 0.5
T.target(D.enemy({ elite = true })); D.look(ns, 1); D.pull()
local function pct() return ns.C.lastState.manaPct end
local function begin()
  ns.C.ledger.mana, ns.C.ledger.known, M.P.mana = 200, true, 200; ns.C.manaAt = nil; D.look(ns); D.channel("Volley", 5); M.P.mana = 200; D.look(ns)
end
begin()
check("its first moment: hardly anything yet", pct() < 15, pct())
D.look(ns, 2.5)
local chain = ns.C.lastView.chain
check("the plan behind it counts on the whole of it: no Tonic for low mana", ns.C.lastState.manaLevel == "low" and chain[1].key == "Volley" and chain[2].key ~= "Tonic", chain[2] and chain[2].key)
M.P.mana = 700; D.look(ns, 0.1)
check("halfway: half of it", pct() > 30 and pct() < 45, pct())
M.P.mana = 1200; for _ = 1, 30 do D.look(ns, 0.1) end
check("done: all of it, once", pct() > 55 and pct() < 65, pct())
begin(); D.look(ns, 1); M.P.channel, M.P.mana = nil, 450; for _ = 1, 10 do D.look(ns, 0.4) end
check("cut short: only what it gave", pct() < 30, pct())
begin(); local channel = M.P.channel; M.P.channel = nil; D.look(ns, 0.3); M.P.channel = channel; M.P.mana = 1200; for _ = 1, 50 do D.look(ns, 0.1) end
check("the game calls it a channel a moment late: all of it", pct() > 50, pct())

-- 11. The bar is full and the count is not: a free cast or a totem it knows nothing of
leave(); target(nil); M.advance(20); tick(ns)
local L = ns.C.ledger
L.mana, L.known, L.lastSpend, L.told = L.max * 0.53, true, M.now, 0
M.P.regenIdle = 0.01; M.P.combat = false
local real = ns.API.manaRegen; ns.API.manaRegen = function() return 0.01, 0 end; ns.C.regen = { idle = 0.01, casting = 0 }
M.advance(30); tick(ns)
check("a client that never tells of a change: silence says nothing", ns.C.lastState.manaPct < 60, ns.C.lastState.manaPct)
for _ = 1, 4 do M.advance(2); M.fire("UNIT_POWER_UPDATE", "player", "MANA"); tick(ns) end
check("mana still comes back: not full yet", ns.C.lastState.manaPct < 60, ns.C.lastState.manaPct)
M.fire("UNIT_POWER_UPDATE", "party1", "MANA"); M.advance(6); tick(ns)
check("it stopped by itself: the bar is full, and nobody has to drink", ns.C.lastState.manaPct > 99 and not missing(ns):find("Mana", 1, true), ns.C.lastState.manaPct)
L.mana = L.max * 0.53; M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, next(M.P.spells)); L.lastSpend = M.now; M.advance(4); tick(ns)
check("right after a cast silence says nothing: mana waits five seconds", ns.C.lastState.manaPct < 60, ns.C.lastState.manaPct)
M.advance(7); tick(ns)
check("then it does, also when nothing had to come back", ns.C.lastState.manaPct > 99, ns.C.lastState.manaPct)
L.mana = L.max * 0.53; M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); M.advance(12); tick(ns)
check("in a fight it is not asked", ns.C.lastState.manaPct < 60, ns.C.lastState.manaPct)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED")
ns.API.manaRegen = real

check("no errors logged", T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
