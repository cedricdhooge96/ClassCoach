-- How far away the enemy is, and what the ring does with it. Played with a class that does not
-- exist (duelist.lua): his strikes reach 5 yards, Jolt 20, the Archer's spells 30.
local T = ...
local M = T.M
local check, target = T.check, T.target
local D = T.duel

local function at(yards, more)
  local e = D.enemy(more)
  e.yards, e.inMelee = yards, yards <= 5
  return e
end
local CLOSER = function(spell) return "Step closer: " .. spell .. " does not reach." end

-- 1. A fighter
local ns = D.login("Blade")
local e = at(30); target(e); local f = D.look(ns, 1)
check("the pull does not reach yet", f.name.text == "Jolt" and f.why.text == CLOSER("Jolt"), f.name.text .. ": " .. f.why.text)
e.yards = 18; f = D.look(ns, 1)
check("now it does", f.name.text == "Jolt" and f.why.text == "Pull with Jolt.", f.why.text)
D.pull(); D.go("Banner"); f = D.look(ns, 1.6)
check("a strike does not reach, a spell does: the spell", f.name.text == "Jolt" and f.why.text == "Jolt: reaches far.", f.name.text .. ": " .. f.why.text)
D.go("Jolt"); f = D.look(ns, 1.6)
local COMING = "It is coming to you: wait."
check("you just pulled it from there: it comes by itself", f.name.text == "Cut" and f.why.text == COMING, f.name.text .. ": " .. f.why.text)
M.P.group = true; f = D.look(ns)
check("...in a group it goes to the tank", f.why.text == CLOSER("Cut"), f.why.text)
M.P.group, M.P.pet = nil, {}; f = D.look(ns)
check("...with a pet to the pet", f.why.text == CLOSER("Cut"), f.why.text)
M.P.pet, e.threat = nil, 1; f = D.look(ns)
check("...and not when it hits somebody else", f.why.text == CLOSER("Cut"), f.why.text)
e.threat = nil; f = D.look(ns, 2.5)
check("nothing reaches after four seconds: walk", f.name.text == "Cut" and f.why.text == CLOSER("Cut"), f.name.text .. ": " .. f.why.text)
e.yards, e.inMelee = 4, false; f = D.look(ns)
check("the game says the strike reaches: that goes before the reach of your swing", f.why.text == "Cut every time it is ready.", f.why.text)
e.yards, e.inMelee = 3, true; f = D.look(ns)
check("in reach: strike", f.name.text == "Cut" and f.why.text == "Cut every time it is ready.", f.why.text)
D.go("Cut"); D.look(ns, 1.6); D.go("Gash"); D.look(ns, 1.6); D.go("Jolt"); f = D.look(ns, 1.6)
check("only the swings left, in reach", f.name.text == "Melee" and f.why.text == "Your swings cost nothing.", f.name.text .. ": " .. f.why.text)
e.yards, e.inMelee = 12, false; f = D.look(ns)
check("it runs away: walk to it", f.name.text == "Melee" and f.why.text == "Walk to the enemy.", f.why.text)
D.leave()

-- 2. A caster: too far is not a reason to run in and hit it
ns = D.login("Archer")
e = at(25); target(e); D.look(ns, 1); D.go("Dart"); D.pull(); e.yards = 40; f = D.look(ns, 5)
check("the spell stays, closer", f.name.text == "Burn" and f.why.text == CLOSER("Burn"), f.name.text .. ": " .. f.why.text)
e.yards, e.inMelee = nil, nil; f = D.look(ns)
check("the game cannot say: unknown, not too far", f.name.text == "Burn" and f.why.text == "Burn: damage over time.", f.why.text)
D.leave(); f = D.look(ns)
check("the plan without an enemy says nothing about it", ns.C.lastView.planning and f.why.text == "Pull with Dart.", f.why.text)

-- 2a. A word between the spells: something to do before the next one
table.insert(ns.C.profile.priority, 2, { label = "Other enemy", when = function(s) return s.target.elite end, why = "Press Tab." })
e = at(40, { elite = true }); target(e); D.look(ns, 1); D.pull(); f = D.look(ns, 5)
check("a word in `priority`, with its own text also from far away", f.name.text == "Other enemy" and f.why.text == "Press Tab.", f.name.text .. ": " .. f.why.text)
check("...it ends the plan", #ns.C.lastView.chain == 1, #ns.C.lastView.chain)
D.leave(); ns.C.profile.priority[2].when = function() return true end; f = D.look(ns)
check("...and is in no plan, nor on the smart key", T.nextText(f):find("Burn", 1, true) ~= nil and #ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).entries > 2, T.nextText(f))
table.remove(ns.C.profile.priority, 2)

-- 2b. A bow does not shoot at what stands next to you: "closer" would be the wrong way
M.P.spells[D.ID.Burn].minRange, M.P.spells[D.ID.Burn].range = 8, 35; M.fire("SPELLS_CHANGED"); M.advance(3)
e = at(3); target(e); D.look(ns, 1); D.pull(); D.look(ns, 5); f = D.look(ns)
check("in reach of its claws: back", f.name.text == "Burn" and f.why.text == "Step back: Burn needs 8 yards.", f.name.text .. ": " .. f.why.text)
e.yards, e.inMelee = 6, false; f = D.look(ns)
check("a little further nobody knows which way: the distance", f.why.text == "Check your distance: Burn works from 8 to 35 yards.", f.why.text)
D.leave(); M.P.spells[D.ID.Burn].minRange = nil

-- 2c. A word on the ring that is no strike keeps its own line
ns = D.login("Blade", { "Guard" })
local word = ns.C.profile.filler[1]
word.label = "Other enemy"; e = at(18); target(e); D.look(ns, 1); D.pull(); D.look(ns, 5); f = D.look(ns)
check("a word is a strike", f.name.text == "Other enemy" and f.why.text == "Walk to the enemy.", f.why.text)
word.stay = true; f = D.look(ns)
check("...unless the profile says stay", f.why.text == "Your swings cost nothing.", f.why.text)
D.leave(); target(at(18)); f = D.look(ns, 1)
check("...also before the pull", f.name.text == "Other enemy" and f.why.text == "Your swings cost nothing.", f.why.text)
word.label, word.stay = "Melee", nil; target(nil)

-- 3. The smart key cannot skip a step
ns = D.login("Blade")
M.P.bindings["CLICK ClassCoachSmartButton:LeftButton"] = "7"; SlashCmdList.CLASSCOACH("smart"); D.look(ns, 5); D.look(ns, 5); D.look(ns, 5)
e = at(3); target(e); D.look(ns, 1); D.pull(); M.press(ns.Smart.button); D.go("Jolt"); f = D.look(ns, 1.6)
check("the key is at Cut, and so is the ring", f.name.text == "Cut" and ns.C.lastView.followsKey == true, f.name.text)
e.yards, e.inMelee = 18, false; f = D.look(ns, 3)
check("Cut does not reach: the ring says so with the key's step", f.name.text == "Cut" and f.why.text == CLOSER("Cut"), f.name.text .. ": " .. f.why.text)
D.look(ns, 2); f = D.look(ns, 1.6)
check("Jolt is back and reaches: it has its own key", f.name.text == "Jolt" and ns.C.lastView.followsKey == false, f.name.text)
D.leave()

-- 4. In a group the tank comes first
M.P.group = true; target(at(30)); f = D.look(ns, 1)
check("first wait for the tank, then walk", f.why.text:find("let the tank hit it first", 1, true) ~= nil, f.why.text)
M.P.group = nil; target(nil)
check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
