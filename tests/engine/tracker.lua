-- What the coach remembers of your own casts (Core/Tracker.lua) and the count of your mana, asked
-- directly: rules that are only seen in a long or an odd fight. Their effect on the ring is in
-- `fight`, `effects`, `results` and `ledger`.
local T = ...
local M, check = T.M, T.check
M.player({ class = "TINKER", className = "Tinker", level = 1 })
local ns = T.load()
local Tracker, Mana = ns.Tracker, ns.Mana
local BURN, HEAL = { debuff = 10, stacks = 5 }, { hot = 12 }

-- 1. A wand reports every shot, and each one says that the enemy is still there
local t = Tracker.new(); t:startFight(0)
for at = 1, 30 do t:cast(at, "Shoot", 0, {}, "a") end
check("half a minute of wand on one enemy, then you pick another: the first still counts", t:enemies(31, "b") == 1, t:enemies(31, "b"))

-- 2. An effect that ran out is no part of the next stack
t = Tracker.new()
t:cast(0, "Sunder", 0, BURN, "a"); t:cast(5, "Sunder", 0, BURN, "a")
check("two in time: a stack of two", select(2, t:debuffLeft("a", "Sunder", 6)) == 2)
t:cast(40, "Sunder", 0, BURN, "a")
check("one long after it: a stack of one", select(2, t:debuffLeft("a", "Sunder", 41)) == 1, (select(2, t:debuffLeft("a", "Sunder", 41))))

-- 3. An evening of casts outside a fight (a healer in a town) does not fill the memory
t = Tracker.new()
for i = 1, 300 do t:cast(i * 20, "Renew", 0, HEAL, "x", { friend = "friend" .. i }) end
local kept = 0
for _ in pairs(t.dots) do kept = kept + 1 end
check("timers that ran out are cleared away", kept < 45, kept)

-- 4. The end of a fight: an immunity goes with the enemy, a heal on a friend goes on
t = Tracker.new(); t:startFight(0)
t:cast(1, "Fire", 0, BURN, "a"); t:castMissed(1.1, true, "a")
t:cast(2, "Renew", 0, HEAL, "a", { friend = "f" }); t:cast(3, "Frost", 0, BURN, "a")
check("in the fight all three are known", t:isImmune("a", "Fire") and t:debuffLeft("f", "Renew", 4) == 10 and t:debuffLeft("a", "Frost", 4) == 9)
t:endFight(4)
check("after it: the heal runs, your damage does not", t:debuffLeft("f", "Renew", 5) == 9 and t:debuffLeft("a", "Frost", 5) == 0)
check("...and the same enemy, back at full health, is tried again", not t:isImmune("a", "Fire"))

-- 5. The nameplate of an enemy appears right after a resist: it is still the same enemy
t = Tracker.new(); t:startFight(0)
t:cast(1, "Fire", 0, BURN, "t:1"); t:castMissed(1.1, false, "t:1"); t:rename("t:1", "np:1")
check("the resist moves along with it", t.lastMiss.target == "np:1", t.lastMiss.target)

t = Tracker.new(); t:startFight(0)
t:cast(1, "Fire", 0, BURN, "t:1"); t:castMissed(1.1, true, "t:1", nil, true); t:rename("t:1", "np:1")
t:cast(3, "Fire", 0, BURN, "np:1"); t:castMissed(3.1, true, "np:1", nil, true)
check("so does the first 'immune' of the two it takes with a pet", t:isImmune("np:1", "Fire"))

t:endFight(4); t:startFight(5); t:cast(6, "Fire", 0, BURN, "np:1"); t:castMissed(6.1, true, "np:1", nil, true)
check("...and the next fight starts counting anew", not t:isImmune("np:1", "Fire"))

-- 5b. A bolt that flies is answered late. With a pet that late answer can be the pet's.
local BOLT = { debuff = 10, travel = true }
t = Tracker.new(); t:startFight(0); t:cast(1, "Bolt", 0, BOLT, "a")
check("with a pet a late resist is not taken for yours", t:castMissed(2, false, "a", nil, true) == nil and t:debuffLeft("a", "Bolt", 2) == 9)
check("alone it is", t:castMissed(2, false, "a") ~= nil and t:debuffLeft("a", "Bolt", 2) == 0)

-- 6. The computer slept, or the game loaded for an hour: that is no hour of rest
local L = Mana.ledger()
L.max = 1e5; Mana.set(L, 0, 0); Mana.tick(L, 3600, { idle = 1 })
check("a gap in the count is worth a quarter of an hour at most", L.mana == 900, L.mana)
