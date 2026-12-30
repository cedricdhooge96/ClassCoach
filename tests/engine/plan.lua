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
M.P.mana, M.readable.mana = 300, true; D.look(ns, 30)
check("a long cooldown that is ready is in the plan", key(ns):find("^Dart Tonic") ~= nil or ns.C.lastView.next == nil and ns.Engine.plan(ns.C.profile, ns.C.lastState)[2].key == "Tonic", key(ns))
D.go("Tonic"); M.P.mana = 300; D.look(ns, 5)
check("one that is not, is not", ns.Engine.plan(ns.C.profile, ns.C.lastState)[2].key ~= "Tonic", ns.Engine.plan(ns.C.profile, ns.C.lastState)[2].key)
M.P.mana, M.readable.mana = 2000, nil

-- 3. A pull at rank 1 is asked for at rank 1, also further down the plan
ns = D.login("Blade")
M.P.spells[9013] = { name = "Jolt", cost = 5, rank = 1 }; table.insert(M.P.book, 9013); M.P.knownIds[9013] = true; M.fire("SPELLS_CHANGED"); M.advance(2)
ns.C.profile.opener[2].rank = 1; M.P.buffs = {}; M.fire("UNIT_AURA", "player"); M.P.unusable = { [9003] = true }; D.look(ns, 2)
local plan = ns.Engine.plan(ns.C.profile, ns.C.lastState)
check("Guard, then Jolt at rank 1, though the highest rank is not usable", plan[1].key == "Guard" and plan[2].key == "Jolt" and plan[2].rank == 1, plan[1].key .. " " .. plan[2].key)
-- ...with the key and the button that cast it at rank 1, never those of the dear one
M.P.buffs = { Guard = true }; M.fire("UNIT_AURA", "player"); M.P.unusable = nil
M.P.actions = { [5] = 9003 }; M.P.bindings.ACTIONBUTTON5, M.P.bindings.ACTIONBUTTON1 = "5", "1"; M.fire("ACTIONBAR_SLOT_CHANGED", 5); M.advance(3)
target(D.enemy()); f = D.look(ns, 1)
check("no button casts rank 1: no key, no light, and the ring says rank 1", f.name.text == "Jolt, rank 1" and f.key.text == "" and ns.BarGlow.slot == nil, f.name.text .. " " .. f.key.text)
check("...nothing is said to be missing", not f.status.text:find("action bars", 1, true), f.status.text)
CreateMacro("CC Pull", "INV_MISC_QUESTIONMARK", "#showtooltip\n/cast Jolt(Rank 1)")
M.P.actions[1] = { macro = "CC Pull" }; M.fire("ACTIONBAR_SLOT_CHANGED", 1); M.advance(3); f = D.look(ns, 1)
check("a macro that does: its key and its button", f.name.text == "Jolt, rank 1" and f.key.text == "1" and ns.BarGlow.slot == 1, f.key.text .. " " .. tostring(ns.BarGlow.slot))
D.pull(); f = D.look(ns, 1.6); D.go("Cut"); D.go("Gash"); f = D.look(ns, 2)
check("in the fight the dear one, with its own key", f.name.text == "Jolt" and f.key.text == "5" and ns.BarGlow.slot == 5, f.name.text .. " " .. f.key.text)
D.leave()
ns.C.profile.opener[2].rank, M.P.unusable = nil, nil

-- 4. A buff cast with its own key: the smart key still holds it, the ring does not ask for it again
ns = D.login("Blade"); M.P.buffs = {}; M.fire("UNIT_AURA", "player")
M.P.bindings["CLICK ClassCoachSmartButton:LeftButton"] = "7"; SlashCmdList.CLASSCOACH("smart"); D.look(ns, 5); D.look(ns, 5); D.look(ns, 5)
target(D.enemy()); f = D.look(ns, 1)
check("the ring and the key start with Guard", f.name.text == "Guard" and ns.Smart.steps[1].key == "Guard" and ns.C.lastView.followsKey == true, f.name.text)
D.go("Guard"); M.P.buffs = { Guard = true }; M.fire("UNIT_AURA", "player"); f = D.look(ns, 1.6)
check("Guard is on: the ring goes on, though the key is still at Guard", f.name.text == "Jolt", f.name.text)
target(nil)

-- 4b. The key stands further on (you pressed it before you picked this enemy): not from there
local steps, own, followed = ns.Smart.steps, ns.Engine.chain(ns.C.profile, ns.C.lastState, 3), 0
target(D.enemy()); D.look(ns, 1)
for at = 2, #steps do
  if select(2, ns.Engine.followKey(ns.C.profile, ns.C.lastState, own, steps, at, false, 3)) then
    followed = followed + 1
    check("an enemy you did not touch yet, the key at step " .. at .. ": the coach's own steps", not select(2, ns.Engine.followKey(ns.C.profile, ns.C.lastState, own, steps, at, true, 3)))
  end
end
check("(there is such a step)", followed > 0, #steps)
target(nil)

-- 4c. What does not fit in a macro is not written
local profile, real = ns.C.profile, ns.C.lastState
local function macros(length) return ns.Engine.macros(setmetatable({ macros = { { name = "CC Long", body = ("x"):rep(length) } } }, { __index = profile }), real) end
check("a macro of 255 letters is made, one of 256 is left out", macros(255)[1].name == "CC Long" and (macros(256)[1] or {}).name ~= "CC Long")
local long = {}
for name, sp in pairs(real.spells) do long[name] = setmetatable({ name = name .. (" of the Very Long Name"):rep(4) }, { __index = sp }) end
local puller = setmetatable({ smart = { pull = true, attack = true, combat = "Cut" } }, { __index = profile })
check("a smart key that walks the pull", ns.Engine.smartSteps(puller, real, {}).macrotext ~= nil)
local tooLong = ns.Engine.smartSteps(puller, setmetatable({ spells = long, buffs = {} }, { __index = real }), {})
check("...too long for the game: no key, not half a one", tooLong.macrotext == nil and #tooLong.entries == 0, tooLong.macrotext and #tooLong.macrotext)

-- 4d. Mana comes back five seconds after your last spell, not before
ns = D.login("Archer", { "Burn", "Blast", "Shoot" }); target(D.enemy({ elite = true })); D.look(ns, 1); D.pull(); D.go("Burn"); D.go("Blast"); D.look(ns, 5)
local empty = setmetatable({ manaPct = 0.5, manaMax = 2000, manaLevel = "low", manaRegen = 500 }, { __index = ns.C.lastState })
local after = ns.Engine.chain(ns.C.profile, empty, 3)
check("no mana, and Blast is back in three seconds: the plan does not count on it", after[1].key == "Shoot" and not (after[2] and after[2].key == "Blast" and after[2].inSeconds < 5),
  after[2] and after[2].key .. " in " .. tostring(after[2].inSeconds))
D.leave()

-- 4e. "Next" is what you will press soon, not what runs out in ten minutes
ns = D.login("Blade", { "Guard", "Banner" })
ns.C.profile.spells.Guard.buff = 600
local mine = ns.C.profile.priority
ns.C.profile.priority = { { spell = "Guard", when = function(s) return s:buffLeft("Guard") == 0 end, why = "Guard." } }
target(D.enemy()); D.look(ns, 1); D.pull(); D.go("Guard"); f = D.look(ns, 1.6)
check("a buff of ten minutes: nothing is said to be next", f.name.text == "Melee" and nextText(f) == "", nextText(f))
D.look(ns, 575); f = D.look(ns)
check("...until it is nearly gone", nextText(f):find("^Guard in 2") ~= nil, nextText(f))
ns.C.profile.priority = { { spell = "Banner", when = function(s) return not s:totemUp("earth") end, why = "Banner." } }
D.go("Banner"); D.look(ns, 100); f = D.look(ns)
check("a totem that ends soon is next", f.name.text == "Melee" and nextText(f):find("^Banner in [12]%d?s") ~= nil, nextText(f))
ns.C.profile.priority, ns.C.profile.spells.Guard.buff = mine, nil
D.leave()

-- 5. One refresh asks the game each question once
ns = D.login("Archer"); target(D.enemy({ elite = true })); D.look(ns, 1); D.pull(); D.look(ns, 1)
local asked, most, usable = {}, 0, C_Spell.IsSpellUsable
C_Spell.IsSpellUsable = function(id) asked[id] = (asked[id] or 0) + 1; most = math.max(most, asked[id]); return usable(id) end
D.look(ns)
C_Spell.IsSpellUsable = usable
check("one refresh asks once whether a spell is usable", most == 1, most)

check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
