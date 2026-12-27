-- A class without a profile: the coach still gives mana, buffs and the fight report.
local T = ...
local M = T.M
local check, load, tick, cast, target, errors = T.check, T.load, T.tick, T.cast, T.target, T.errors

-- a class Forever does not have: every real one gets its profile some day
M.player({ class = "TINKER", className = "Tinker", level = 8, powerType = 1, mana = 0, maxMana = 0,
  spells = { [78] = { name = "Heroic Strike", cost = 0 } }, book = { 78 } })
Settings = nil   -- a client without the Settings system: the addon must still run
local ns = load()
check("runs without a settings screen", ns.C.optionsReady == false and ClassCoachDB.showCoach == true)
SlashCmdList.CLASSCOACH("")
check("generic profile", ns.C.profile.class == "ANY", ns.C.profile.class)
local f = tick(ns)
check("no mana bar for rage users", ns.C.usesMana == false)
target({ name = "Wolf", level = 7, hostile = true, guid = "Creature-3" })
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
M.advance(5); f = tick(ns); cast(78); M.advance(5)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
check("report for any class", ns.C.lastReport ~= nil)
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
check("no tick error", ns.C.lastError == nil, ns.C.lastError)
