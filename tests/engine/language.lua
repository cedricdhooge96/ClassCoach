-- A client that is not English: what the game names in its own language must not become wrong advice.
local T = ...
local M, check, tick = T.M, T.check, T.tick

M.player({ class = "MAGE", className = "Magier", level = 20, mana = 400, maxMana = 400,
  spells = { [116] = { name = "Frostblitz", cost = 25 } }, book = { 116 } })
M.names[430], M.names[433], M.names[439], M.names[437] = "Trinken", "Essen", "Heiltrank", "Mana wiederherstellen"
local ns = T.load()
local API = ns.API

M.P.bag = { { id = 1, count = 5, class = 0, sub = 5, use = "Trinken", name = "Quellwasser" },
  { id = 2, count = 7, class = 0, sub = 5, use = "Essen", name = "Brot" }, { id = 3, count = 2, class = 0, sub = 1, use = "Heiltrank", name = "Geringer Heiltrank" }, { id = 4, count = 1, class = 0, sub = 1, use = "Mana wiederherstellen", name = "Manatrank" } }
local sup = API.supplies(20)
check("water is water and food is food", sup.drink == 5 and sup.food == 7, sup.drink .. " " .. sup.food)
check("the potions are found", sup.best.healingpotion ~= nil and sup.best.healingpotion.id == 3 and sup.best.manapotion ~= nil and sup.best.manapotion.id == 4)
M.P.bag = { { id = 2, count = 7, class = 0, sub = 5, use = "Satt", name = "Eintopf" } }
sup = API.supplies(20)
check("a use nobody knows counts as both: never a wrong \"Out of water\"", sup.drink == 7 and sup.food == 7 and sup.best.food == nil)
M.names[430] = nil; M.P.bag = { { id = 1, count = 5, class = 0, sub = 5, use = "Trinken", name = "Quellwasser" } }
check("the names not loaded yet: the same", API.supplies(20).drink == 5)
M.names[430] = "Trinken"

T.target({ name = "Skelett", level = 20, kind = "Untoter", kindId = 6 }); tick(ns)
check("the kind of an enemy by its number", ns.C.lastState.target.kind == "Undead", ns.C.lastState.target.kind)
T.target({ name = "Etwas", level = 20, kind = "Untoter" }); tick(ns)
check("without a number: the name the game gives", ns.C.lastState.target.kind == "Untoter", ns.C.lastState.target.kind)
