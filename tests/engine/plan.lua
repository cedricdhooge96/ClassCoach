-- The plan: what the ring shows after the first step, and the fixed list on the smart key.
-- Played with a class that does not exist (duelist.lua).
local T = ...
local M = T.M
local check, target, nextText = T.check, T.target, T.nextText
local D = T.duel

local function key(ns)
  local names = {}
  for _, e in ipairs(ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).entries) do names[#names + 1] = e.key end
  return table.concat(names, " ")
end

-- 1. The same spell twice in a row is not the end of the plan
local ns = D.login("Archer", { "Dart", "Shoot" })
check("a spell cast twice, then the wand: all of it on the key", key(ns) == "Dart Dart Shoot", key(ns))
target(D.enemy()); D.look(ns, 1); D.pull(); local f = D.look(ns)
check("the ring shows what follows the two", f.name.text == "Dart" and nextText(f) == "Shoot in 3s", f.name.text .. " / " .. nextText(f))
D.leave()

-- a spell with no end of its own: a few times, and never more than one look ahead for the ring
table.insert(ns.C.profile.priority, 1, { spell = "Dart", why = "Always Dart." })
check("a spell you cast for ever: a few times, so the key goes on with it", key(ns) == "Dart Dart Dart Dart", key(ns))
target(D.enemy()); D.look(ns, 1); D.pull(); f = D.look(ns)
check("the ring shows it once", f.name.text == "Dart" and nextText(f) == "", nextText(f))
table.remove(ns.C.profile.priority, 1); D.leave()

-- 2. The next fight does not carry the last one
ns = D.login("Archer")
M.P.power, M.manaSecret = nil, nil
local before = key(ns)
check("the plan of a full fight", before:find("^Dart Burn Blast ") ~= nil, before)
target(D.enemy({ elite = true })); D.look(ns, 1); D.go("Dart"); D.pull(); D.look(ns, 1.5); D.go("Burn"); D.look(ns, 1.5)
D.go("Blast"); D.look(ns, 1.5); D.go("Dart"); D.look(ns, 0.5)
D.over(); D.look(ns, 0.5); target(nil); M.P.mana = 2000; D.look(ns, 0.5)
check("one second after a fight the next plan is the usual one", key(ns) == before, key(ns) .. "\n   not " .. before)
f = D.look(ns)
check("and the ring shows its start", ns.C.lastView.planning and f.name.text == "Dart" and nextText(f) == "Burn > Blast", f.name.text .. " / " .. nextText(f))
target(D.enemy()); f = D.look(ns, 0.5); D.pull(); f = D.look(ns, 0.1)
check("the ring in the fight still knows that Blast is on cooldown", f.name.text ~= "Blast" and nextText(f):find("Blast in ", 1, true) ~= nil, f.name.text .. " / " .. nextText(f))
D.leave()
M.P.mana, M.percentReadable = 300, true; D.look(ns, 30)
check("a long cooldown that is ready is in the plan", key(ns):find("^Dart Tonic") ~= nil or ns.C.lastView.next == nil and ns.Engine.plan(ns.C.profile, ns.C.lastState)[2].key == "Tonic", key(ns))
D.go("Tonic"); M.P.mana = 300; D.look(ns, 5)
check("one that is not, is not", ns.Engine.plan(ns.C.profile, ns.C.lastState)[2].key ~= "Tonic", ns.Engine.plan(ns.C.profile, ns.C.lastState)[2].key)
M.P.mana, M.percentReadable = 2000, nil

-- 3. A pull at rank 1 is asked for at rank 1, also further down the plan
ns = D.login("Blade")
M.P.spells[9013] = { name = "Jolt", cost = 5, rank = 1 }; table.insert(M.P.book, 9013); M.P.knownIds[9013] = true; M.fire("SPELLS_CHANGED"); M.advance(2)
ns.C.profile.opener[2].rank = 1; M.P.buffs = {}; M.fire("UNIT_AURA", "player"); M.P.unusable = { [9003] = true }; D.look(ns, 2)
local plan = ns.Engine.plan(ns.C.profile, ns.C.lastState)
check("Guard, then Jolt at rank 1, though the highest rank is not usable", plan[1].key == "Guard" and plan[2].key == "Jolt" and plan[2].rank == 1, plan[1].key .. " " .. plan[2].key)
ns.C.profile.opener[2].rank, M.P.unusable = nil, nil

-- 4. A buff cast with its own key: the smart key still holds it, the ring does not ask for it again
ns = D.login("Blade"); M.P.buffs = {}; M.fire("UNIT_AURA", "player")
M.P.bindings["CLICK ClassCoachSmartButton:LeftButton"] = "7"; SlashCmdList.CLASSCOACH("smart"); D.look(ns, 5); D.look(ns, 5); D.look(ns, 5)
target(D.enemy()); f = D.look(ns, 1)
check("the ring and the key start with Guard", f.name.text == "Guard" and ns.Smart.steps[1].key == "Guard" and ns.C.lastView.followsKey == true, f.name.text)
D.go("Guard"); M.P.buffs = { Guard = true }; M.fire("UNIT_AURA", "player"); f = D.look(ns, 1.6)
check("Guard is on: the ring goes on, though the key is still at Guard", f.name.text == "Jolt", f.name.text)
target(nil)

-- 5. One refresh asks the game each question once
ns = D.login("Archer"); target(D.enemy({ elite = true })); D.look(ns, 1); D.pull(); D.look(ns, 1)
local asked, most, usable = {}, 0, C_Spell.IsSpellUsable
C_Spell.IsSpellUsable = function(id) asked[id] = (asked[id] or 0) + 1; most = math.max(most, asked[id]); return usable(id) end
D.look(ns)
C_Spell.IsSpellUsable = usable
check("one refresh asks once whether a spell is usable", most == 1, most)

check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
