-- docs/ProfileTemplate.lua, the file a class author copies, loads and works.
local T = ...
local M = T.M
local check, load, tick, target, errors = T.check, T.load, T.tick, T.target, T.errors

M.player({ class = "MAGE", className = "Mage", level = 12, mana = 400, maxMana = 400,
  spells = { [116] = { name = "Frostbolt", cost = 25 }, [205] = { name = "Frostbolt", cost = 35 },
    [2136] = { name = "Fire Blast", cost = 40 }, [168] = { name = "Frost Armor", cost = 60 }, [5019] = { name = "Shoot", cost = 0 } },
  book = { 116, 205, 2136, 168, 5019 }, equipped = { [18] = 1 } })
ClassCoachDB, ClassCoachCharDB = nil, { specChoice = "My Spec" }
local ns = load("docs/ProfileTemplate.lua")
check("template profile loads and can be picked", ns.C.profile.spec == "My Spec", ns.C.profile.spec)
check("no field of it is unknown", #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, " | "))
check("its build can be followed", #ns.C.buildsFor(ns.C.profile) == 1 and #ns.C.buildsFor(ns.C.profile)[1].order == 51)
tick(ns)
check("before the pull: the armor to wear", T.missing(ns):find("No Armor", 1, true) ~= nil and ns.C.lastView.missing[1].spell == "Frost Armor", T.missing(ns))
target({ name = "Murloc", level = 11, hostile = true, guid = "Creature-4" })
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
local f = tick(ns)
check("template priority works", f.name.text == "Frostbolt", f.name.text)
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
