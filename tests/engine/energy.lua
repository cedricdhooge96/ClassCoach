-- Energy, combo points and stealth, with a small Rogue (tests/fixtures/rogue.lua).
local T = ...
local M, check, tick, target, hero, look = T.M, T.check, T.tick, T.target, T.hero, T.duel.look
local pull, leave, enemy = T.duel.pull, T.duel.leave, T.duel.enemy

local function strike(energy, more)
  local s = { energy = energy, range = 5 }
  for k, v in pairs(more or {}) do s[k] = v end
  return s
end
local ns, id = hero("ROGUE", "Combat", 40, {
  ["Stealth"] = {}, ["Cheap Shot"] = strike(60, { stealth = true }), ["Garrote"] = strike(50, { stealth = true }), ["Sinister Strike"] = strike(45),
  ["Slice and Dice"] = { energy = 25, points = true }, ["Rupture"] = strike(25, { points = true }), ["Eviscerate"] = strike(35, { points = true }),
  ["Riposte"] = strike(10), ["Kick"] = strike(25), ["Adrenaline Rush"] = {} },
  { powerType = 3, power = { [3] = 100 }, equipped = { [16] = 1 } })
M.P.unusable = { [id["Riposte"]] = true }
local function s() return ns.C.lastState end
local function ring() return tick(ns).name.text end
local function chain() local out = {} for _, st in ipairs(ns.C.lastView.chain) do out[#out + 1] = st.label .. (st.inSeconds and (" in %.0f"):format(st.inSeconds) or "") end return table.concat(out, " > ") end
-- The game's own count of the points on the target; the coach cannot read it.
local function go(name, builds)
  T.cast(id[name])
  M.P.target.points = builds and math.min(5, (M.P.target.points or 0) + builds) or 0
end

check("no mistakes in the small profile", #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, " | "))
target(enemy()); look(ns)
check("not hidden: Stealth first", ring() == "Stealth" and s().stealthed == false, ring())
check("...the plan knows that it hides you", chain():find("Stealth > Cheap Shot", 1, true) == 1, chain())
M.stealth(true, 1); look(ns)
check("hidden: the opener that needs it", ring() == "Cheap Shot" and s().stealthed == true, ring())
check("stealth is not a form", s().form == "none", tostring(s().form))
check("...two points and your buff follow", chain():find("Cheap Shot > Slice and Dice > Sinister Strike", 1, true) == 1, chain())
M.P.itemClass = { [1] = { 2, 15 } }; ns.C.rescanSoon(); M.advance(3); look(ns)
check("with a dagger the other one", s().mainHand == "dagger" and ring() == "Garrote", ring())
M.P.itemClass = nil; ns.C.rescanSoon(); M.advance(3); look(ns)

go("Cheap Shot", 2); M.stealth(false); pull(); M.P.power[3] = 40; look(ns)
check("points are counted from your casts: the game hides them", s().points == nil and s():comboPoints() == 2, s():comboPoints())
check("Slice and Dice", ring() == "Slice and Dice", ring())
go("Slice and Dice"); look(ns)
check("the points are spent, and decided how long it lasts", s():comboPoints() == 0 and math.abs(s():buffLeft("Slice and Dice") - 11.9) < 0.2, s():buffLeft("Slice and Dice"))
check("too little energy: wait", ring() == "Melee", ring())
M.P.power[3] = 100; look(ns)
for i = 1, 5 do
  check("point " .. i, ring() == "Sinister Strike" and s():comboPoints() == i - 1, ring() .. " " .. s():comboPoints())
  go("Sinister Strike", 1); look(ns, 1)
end
check("five points: finish it", ring() == "Eviscerate", ring())
T.cast(id["Eviscerate"]); M.fire("UNIT_COMBAT", "target", "DODGE"); M.advance(0.2); look(ns)
check("dodged: the points are still there", s():comboPoints() == 5, s():comboPoints())
go("Eviscerate"); look(ns, 0.5)
check("...and gone when it hits", s():comboPoints() == 0, s():comboPoints())

-- A client that shows them
M.readable.power, M.readable.points = true, true
M.P.power[3], M.P.target.points = 20, 0; look(ns)
check("readable energy is a number", s().power == 20 and s():powerAtLeast(20) and s():powerAtLeast(21) == false)
check("...and the plan knows when there is enough again", chain():find("Melee > Sinister Strike in [23]") ~= nil or chain():find("Melee > Slice and Dice"), chain())
M.P.target.points = 3; look(ns)
check("the game's count wins", s():comboPoints() == 3, s():comboPoints())
M.P.power[3] = 60; M.P.target.casts = "channel"; look(ns)
check("a channel is a cast to stop as well", ring() == "Kick", ring())
M.P.target.casts = nil
M.P.unusable = {}; look(ns)
check("a proc", ring() == "Riposte", ring())
M.P.unusable = { [id["Riposte"]] = true }
M.readable.power, M.readable.points = nil, nil

-- Points that a talent adds: the game hides them in a fight, so the coach has to count right
target(nil); leave(); M.advance(3); look(ns)
M.P.tree = { { name = "Initiative", max = 3, rank = 3 } }; M.fire("PLAYER_TALENT_UPDATE"); M.advance(3)
local before = ns.C.profile.spells["Cheap Shot"].builds
ns.C.profile.spells["Cheap Shot"].builds = function(st) return 2 + (st:talent("Initiative") == 3 and 1 or 0) end
target(enemy()); M.stealth(true, 1); M.P.power[3] = 100; look(ns)
check("the plan counts the point of a talent", ns.Engine.chain(setmetatable({ priority = { { spell = "Eviscerate", points = 3 } } }, { __index = ns.C.profile }), s(), 2)[2].key == "Eviscerate")
T.cast(id["Cheap Shot"]); M.stealth(false); pull(); look(ns)
check("...and so does the count of your casts", s():comboPoints() == 3, s():comboPoints())
M.fire("UNIT_COMBAT", "target", "DODGE"); M.advance(0.2); look(ns)
check("...taken back when it missed", s():comboPoints() == 0, s():comboPoints())
ns.C.profile.spells["Cheap Shot"].builds, M.P.tree = before, nil

-- The smart key's swings: one from hiding shows you to the enemy
local function key(smart)
  return ns.Engine.smartSteps(setmetatable({ smart = smart }, { __index = ns.C.profile }), s(), {}).macrotext or ""
end
check("the smart key does not swing from hiding", key({ attack = true }):find("/startattack [nostealth,@target,harm,nodead]", 1, true) ~= nil, key({ attack = true }))
check("...nor the one that only pulls", key({ attack = true, pull = true, combat = "Sinister Strike" }):find("/startattack [nostealth,@target,harm,nodead]", 1, true) ~= nil,
  key({ attack = true, pull = true, combat = "Sinister Strike" }))

-- Another enemy has no points on it
M.P.target.points = 0
target(enemy()); look(ns)
check("points stay on the enemy they are on", s():comboPoints() == 0, s():comboPoints())
leave()
check("no errors logged", T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
