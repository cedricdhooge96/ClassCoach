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
check("nothing reaches: walk", f.name.text == "Cut" and f.why.text == CLOSER("Cut"), f.name.text .. ": " .. f.why.text)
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
e = at(25); target(e); D.look(ns, 1); D.go("Dart"); D.pull(); e.yards = 40; f = D.look(ns, 1.6)
check("the spell stays, closer", f.name.text == "Burn" and f.why.text == CLOSER("Burn"), f.name.text .. ": " .. f.why.text)
e.yards, e.inMelee = nil, nil; f = D.look(ns)
check("the game cannot say: unknown, not too far", f.name.text == "Burn" and f.why.text == "Burn: damage over time.", f.why.text)
D.leave(); f = D.look(ns)
check("the plan without an enemy says nothing about it", ns.C.lastView.planning and f.why.text == "Pull with Dart.", f.why.text)

-- 3. The smart key cannot skip a step
ns = D.login("Blade")
M.P.bindings["CLICK ClassCoachSmartButton:LeftButton"] = "7"; SlashCmdList.CLASSCOACH("smart"); D.look(ns, 5); D.look(ns, 5); D.look(ns, 5)
e = at(3); target(e); D.look(ns, 1); D.pull(); M.press(ns.Smart.button); D.go("Jolt"); f = D.look(ns, 1.6)
check("the key is at Cut, and so is the ring", f.name.text == "Cut" and ns.C.lastView.followsKey == true, f.name.text)
e.yards, e.inMelee = 18, false; f = D.look(ns)
check("Cut does not reach: the ring says so with the key's step", f.name.text == "Cut" and f.why.text == CLOSER("Cut"), f.name.text .. ": " .. f.why.text)
D.look(ns, 5); f = D.look(ns, 1.6)
check("Jolt is back and reaches: it has its own key", f.name.text == "Jolt" and ns.C.lastView.followsKey == false, f.name.text)
D.leave()

-- 4. In a group the tank comes first
M.P.group = true; target(at(30)); f = D.look(ns, 1)
check("first wait for the tank, then walk", f.why.text:find("let the tank hit it first", 1, true) ~= nil, f.why.text)
M.P.group = nil; target(nil)
check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
