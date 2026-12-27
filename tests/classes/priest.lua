-- Discipline Priest: shield, Shadow Word: Pain, Mind Blast, then the wand.
local T = ...
local M = T.M
M.readable.mana = "rest"   -- this test sets your mana and looks at the advice that follows
local check, load, tick, cast, target, missing, errors, nextText = T.check, T.load, T.tick, T.cast, T.target, T.missing, T.errors, T.nextText

M.player({
  class = "PRIEST", className = "Priest", level = 14, mana = 400, maxMana = 400,
  spells = {
    [585] = { name = "Smite", cost = 20 }, [591] = { name = "Smite", cost = 30 },
    [589] = { name = "Shadow Word: Pain", cost = 25 }, [17] = { name = "Power Word: Shield", cost = 45 },
    [8092] = { name = "Mind Blast", cost = 50 }, [1243] = { name = "Power Word: Fortitude", cost = 60 },
    [588] = { name = "Inner Fire", cost = 20 }, [5019] = { name = "Shoot", cost = 0 },
    [2050] = { name = "Lesser Heal", cost = 30 },
  },
  book = { 585, 591, 589, 17, 8092, 1243, 588, 5019, 2050 },
  equipped = { [18] = 5240 },
})
local ns = load()
check("priest profile chosen", ns.C.profile.spec == "Discipline", ns.C.profile.spec)
local f = tick(ns)
check("checklist: Fortitude", missing(ns):find("No Fortitude") ~= nil and f.missing[1].spell == "Power Word: Fortitude", missing(ns))
M.P.buffs = { ["Power Word: Fortitude"] = true, ["Inner Fire"] = true, ["Well Fed"] = true }
M.fire("UNIT_AURA", "player")
target({ name = "Kobold", level = 13, hostile = true, guid = "Creature-2" })
f = tick(ns)
check("shield before the pull", f.name.text == "Power Word: Shield", f.name.text)
-- after the shield (no fight yet) the plan follows the pull list, as the ring will: Mind Blast from range
check("priest chain", nextText(f) == "Mind Blast > Shadow Word: Pain", nextText(f))
cast(17); M.advance(1.5); f = tick(ns)
check("opener Mind Blast", f.name.text == "Mind Blast", f.name.text)
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
f = tick(ns)
check("then Shadow Word: Pain", f.name.text == "Shadow Word: Pain", f.name.text)
cast(589); M.advance(1.5); f = tick(ns)
check("then Mind Blast", f.name.text == "Mind Blast", f.name.text)
cast(8092); M.P.cooldowns[8092] = M.now + 8; M.advance(1.5); f = tick(ns)
check("then Smite (mana high)", f.name.text == "Smite", f.name.text .. " / " .. f.barText.text)
cast(591); cast(591); M.advance(1.5); f = tick(ns)
check("then wand", f.name.text == "Shoot", f.name.text)
M.P.mana = 60; M.advance(3); f = tick(ns)
check("low mana advice: wand", f.status.text:find("wand") ~= nil, f.status.text)
-- While the wand fires, the game reports Shoot as on cooldown. It must not flip to melee.
M.P.cooldowns[5019] = M.now + 60; M.P.repeating = 5019
f = tick(ns)
check("wanding: still the wand, not melee", f.name.text == "Shoot", f.name.text)
check("wanding: says to leave it running", f.why.text:find("Leave it running") ~= nil, f.why.text)
M.P.cooldowns[5019] = nil; M.P.repeating = nil
M.advance(10)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
local tips = table.concat(ns.C.lastReport.tips, " | ")
check("wand tip", tips:find("wand") ~= nil, tips)
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
check("no tick error", ns.C.lastError == nil, ns.C.lastError)
