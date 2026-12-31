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

-- What the coach looks for by an English name, found by its number
M.names[19705], M.names[1243969] = "Satt", "Satt: Erfahrung"
local function listed(buffs, words)
  local s = ns.Engine.newState({ level = 20, spells = {}, keys = {}, buffs = buffs, check = {}, journey = { professions = API.professions() } })
  for _, l in ipairs(ns.Engine.journey({ spells = {}, checklist = {}, trainer = {}, milestones = {} }, s, ns.C.journeyOptions()).lines) do if l.text:find(words, 1, true) then return l end end
end
check("the food buff, by either of its two names", not listed({ Satt = true }, "No food buff") and not listed({ ["Satt: Erfahrung"] = true }, "No food buff") and listed({}, "No food buff") ~= nil)
M.names[19705] = nil
check("...a name that is not loaded yet: silence", not listed({}, "No food buff"))
M.names[19705] = "Satt"

M.P.professions = { { name = "Schneiderei", skill = 62, max = 75, line = 197 }, { name = "Verzauberkunst", skill = 20, max = 75, line = 333 },
  { name = "Erste Hilfe", skill = 20, max = 75, line = 129 }, { name = "Kochkunst", skill = 5, max = 75, line = 185 } }
local known = {}
for i, p in ipairs(API.professions()) do known[i] = p.name end
check("professions by their number", table.concat(known, " ") == "Tailoring Enchanting First Aid Cooking", table.concat(known, " "))
check("...so nobody is told to learn what they have, and there is a next step", listed({}, "Also learn").text == "Also learn Fishing" and listed({}, "Tailoring 62") ~= nil)
M.names[1126], M.names[1243], M.names[14752] = "Mal der Wildnis", "Machtwort: Seelenstärke", "Göttlicher Willen"
check("the camp: not the copy of a buff that is on, whatever its language", listed({}, "Camp: more armor") ~= nil and listed({ ["Mal der Wildnis"] = true }, "Camp: more health") ~= nil
  and not listed({ ["Mal der Wildnis"] = true, ["Machtwort: Seelenstärke"] = true, ["Göttlicher Willen"] = true }, "Camp: "))
M.P.professions = { { name = "Schmuck", skill = 10, max = 75, line = 755 } }
check("a number nobody knows: the name the game gives", API.professions()[1].name == "Schmuck")
M.P.professions = nil

M.P.pet = { family = "Leerwandler", familyId = 16 }
check("a Warlock's demon by its number", API.petFamily() == "Voidwalker", API.petFamily())
M.P.pet = { family = "Katze", familyId = 2 }
check("...any other pet: the name the game gives", API.petFamily() == "Katze", API.petFamily())
M.P.pet = nil
M.P.bag = { { id = 5512, count = 1, class = 0, sub = 0, name = "Schwacher Gesundheitsstein" } }
check("a Healthstone by its number", API.supplies(20).best.healthstone ~= nil and API.supplies(20).best.healthstone.id == 5512)

M.P.spells[172] = { name = "Verderbnis", text = "Verdirbt das Ziel und verursacht 12 Sek. lang 40 Schattenschaden." }
check("a rank that lasts shorter is known without an English text", API.dotDuration(172) == 12 and API.dotDuration(772) == 9 and API.dotDuration(11574) == 21, API.dotDuration(172))
check("...and where the profile's number is right it stays", API.dotDuration(6223) == nil)
M.P.spells[172].text = "Corrupts the target, causing 40 Shadow damage over 14 sec."
check("...and a text the coach can read comes first: a talent changes it", API.dotDuration(172) == 14)

for _, m in ipairs(ns.JourneyData.milestones) do
  if m.text == "First talent point" then
    local function hint(readable) return m.hint({ talentState = { plan = { readable = readable } } }) end
    check("no promise of a light where the talents cannot be read", not hint(false):find("glows", 1, true) and hint(true):find("glows", 1, true) ~= nil)
  end
end
