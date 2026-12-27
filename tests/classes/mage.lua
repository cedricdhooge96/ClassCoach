-- Arcane Mage (Icy Veins' Forever guide): the leveling round of Arcane Blast,
-- Missiles, Frost Nova and Fire Blast; mana back; conjuring; the level 60 rotation.
local T = ...
local M = T.M
local check, load, tick, cast, target, missing, journey, errors, nextText = T.check, T.load, T.tick, T.cast, T.target, T.missing, T.journey, T.errors, T.nextText

local MAGE = {
  [133] = { name = "Fireball", cost = 30 }, [8407] = { name = "Frostbolt", cost = 80 }, [8412] = { name = "Fire Blast", cost = 115 },
  [8417] = { name = "Arcane Missiles", cost = 140 }, [865] = { name = "Frost Nova", cost = 55 },
  [400574] = { name = "Arcane Blast", cost = 60 }, [1326079] = { name = "Arcane Wrath", cost = 140 },
  [12051] = { name = "Evocation", cost = 0 }, [7301] = { name = "Frost Armor", cost = 60 },
  [1461] = { name = "Arcane Intellect", cost = 100 }, [5504] = { name = "Conjure Water", cost = 60 },
  [587] = { name = "Conjure Food", cost = 60 }, [5019] = { name = "Shoot", cost = 0 },
}
local function book(extra)
  local spells, list = {}, {}
  for id, sp in pairs(MAGE) do spells[id] = sp; list[#list + 1] = id end
  for id, sp in pairs(extra or {}) do spells[id] = sp; list[#list + 1] = id end
  return spells, list
end
local spells, list = book()
M.player({ class = "MAGE", className = "Mage", level = 27, mana = 1000, maxMana = 1000, spells = spells, book = list,
  equipped = { [18] = 5240 }, talents = { 18, 0, 0 } })
local ns = load()
check("mage profile chosen", ns.C.profile.spec == "Arcane", ns.C.profile.spec)
check("Arcane Blast found by name", ns.C.spells["Arcane Blast"] and ns.C.spells["Arcane Blast"].id == 400574)

-- the guide's talent links: one point per level, talent spells where the milestones say
local lv = ns.Engine.decodeBuild(ns.C.profile.builds[1].link, "MAGE", ns.TalentLinks)
local at = function(level) return lv and lv[level - 9] and lv[level - 9].name end
check("leveling link: Missile Barrage 15, Arcane Blast 20, Arcane Wrath 27", at(15) == "Missile Barrage" and at(20) == "Arcane Blast" and at(27) == "Arcane Wrath",
  tostring(at(15)) .. " " .. tostring(at(20)) .. " " .. tostring(at(27)))
check("leveling link: Arcane Power 42, Pyroblast 57, Heating Up 58", at(42) == "Arcane Power" and at(57) == "Pyroblast" and at(58) == "Heating Up",
  tostring(at(42)) .. " " .. tostring(at(57)) .. " " .. tostring(at(58)))
check("the leveling build is followed first", ns.C.buildsFor(ns.C.profile)[1].name:find("leveling", 1, true) ~= nil)

local f = tick(ns)
check("checklist: armor and Arcane Intellect", missing(ns):find("No armor") ~= nil and missing(ns):find("No Arcane Intellect") ~= nil, missing(ns))
check("the armor icon is Frost Armor at 27", f.missing[1].spell == "Frost Armor", tostring(f.missing[1].spell))
M.P.buffs = { ["Frost Armor"] = true, ["Arcane Intellect"] = true, ["Well Fed"] = true }
M.fire("UNIT_AURA", "player")

-- out of water and food: conjure, not buy
M.P.bag = { { id = 2589, count = 12, class = 7, sub = 5, name = "Linen Cloth", min = 1 } }
M.advance(3); tick(ns)
local function rowHint(label)
  for _, r in ipairs(ns.Journey.frame.rows) do
    if r.shown and r.label.text == label then return rawget(r, "hint") or "" end
  end
end
check("out of water: cast Conjure Water, not buy", (rowHint("Out of water") or ""):find("^Cast Conjure Water") ~= nil, tostring(rowHint("Out of water")))
check("out of food: cast Conjure Food", (rowHint("Out of food") or ""):find("^Cast Conjure Food") ~= nil, tostring(rowHint("Out of food")))
M.P.bag = nil

-- the pull: Frostbolt to slow, then the round
target({ name = "Raptor", level = 26, hostile = true, guid = "Creature-27" })
f = tick(ns)
check("pull with Frostbolt", f.name.text == "Frostbolt", f.name.text)
check("plan: Arcane Wrath, then the Blasts", nextText(f):find("^Arcane Wrath > Arcane Blast") ~= nil, nextText(f))
cast(8407); M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(1.5); f = tick(ns)
check("Arcane Wrath first in the fight", f.name.text == "Arcane Wrath", f.name.text)
cast(1326079); M.P.cooldowns[1326079] = M.now + 60; M.advance(1.5); f = tick(ns)
check("then Arcane Blast 1 of 3", f.name.text == "Arcane Blast" and f.why.text:find("1 of 3", 1, true) ~= nil, f.name.text .. " / " .. f.why.text)
check("the chain shows the round", nextText(f):find("^Arcane Blast > Arcane Blast") ~= nil, nextText(f))
check("the smart key leaves Frost Nova to its own key", not ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).sequence:find("Frost Nova", 1, true))
cast(400574); M.advance(1.5); f = tick(ns)
check("Arcane Blast 2 of 3", f.name.text == "Arcane Blast" and f.why.text:find("2 of 3", 1, true) ~= nil, f.why.text)
cast(400574); M.advance(1.5); cast(400574); M.advance(1.5); f = tick(ns)
check("after three: Arcane Missiles", f.name.text == "Arcane Missiles", f.name.text)
cast(8417); M.advance(5); f = tick(ns)
check("then Frost Nova", f.name.text == "Frost Nova", f.name.text)
cast(865); M.P.cooldowns[865] = M.now + 25; M.advance(1.5); f = tick(ns)
check("then Fire Blast while the stacks drop", f.name.text == "Fire Blast", f.name.text)
cast(8412); M.P.cooldowns[8412] = M.now + 8; M.advance(1.5); f = tick(ns)
check("then the wand, not a fourth Blast", f.name.text == "Shoot", f.name.text)
M.advance(15); f = tick(ns)
check("stacks gone: a new round of Arcane Blast", f.name.text == "Arcane Blast" and f.why.text:find("1 of 3", 1, true) ~= nil, f.name.text .. " / " .. f.why.text)
-- Missiles early (Missile Barrage lit it up): the round ends there
cast(400574); M.advance(1.5); cast(8417); M.advance(3); f = tick(ns)
check("Missiles cast early: no Blast until the stacks drop", f.name.text ~= "Arcane Blast", f.name.text)
-- a new enemy while the stacks are up: no new round yet
target({ name = "Raptor", level = 26, hostile = true, guid = "Creature-28" })
f = tick(ns)
check("new enemy, stacks still up: no Arcane Blast yet", f.name.text ~= "Arcane Blast", f.name.text)
-- low mana: Evocation
M.P.mana = 120; M.advance(1); f = tick(ns)
check("low mana: Evocation", f.name.text == "Evocation", f.name.text)
M.P.mana = 1000
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
target(nil)

-- level 60, an elite: Arcane Power, then the Arcane Fire rotation
spells, list = book({ [12042] = { name = "Arcane Power", cost = 0 }, [18809] = { name = "Pyroblast", cost = 440 },
  [10054] = { name = "Conjure Mana Ruby", cost = 1470 }, [1318827] = { name = "Mana Gems", cost = 0 },
  [22783] = { name = "Mage Armor", cost = 300 } })
M.player({ class = "MAGE", className = "Mage", level = 60, mana = 5000, maxMana = 5000, spells = spells, book = list,
  equipped = { [18] = 5240 }, talents = { 31, 17, 3 } })
M.P.buffs = { ["Mage Armor"] = true, ["Arcane Intellect"] = true, ["Well Fed"] = true }
M.fire("PLAYER_LEVEL_UP", 60); M.fire("SPELLS_CHANGED"); M.advance(3)
f = tick(ns)
check("no gem in the bag: conjure one (journey tip)", journey(ns):find("No mana gem", 1, true) ~= nil, journey(ns))
target({ name = "Lord", level = 60, hostile = true, elite = true, guid = "Creature-60" })
f = tick(ns)
check("60: pull with Pyroblast", f.name.text == "Pyroblast", f.name.text)
cast(18809); M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(1.5); f = tick(ns)
check("elite: Arcane Power first", f.name.text == "Arcane Power", f.name.text)
cast(12042); M.P.cooldowns[12042] = M.now + 180; M.advance(1.5); f = tick(ns)
check("then Arcane Wrath", f.name.text == "Arcane Wrath", f.name.text)
cast(1326079); M.P.cooldowns[1326079] = M.now + 60; M.advance(1.5); f = tick(ns)
check("then Fire Blast for Heating Up", f.name.text == "Fire Blast" and f.why.text:find("Heating Up", 1, true) ~= nil, f.name.text .. " / " .. f.why.text)
cast(8412); M.P.cooldowns[8412] = M.now + 8; M.advance(1.5); f = tick(ns)
check("then Arcane Blast: keep 4 stacks", f.name.text == "Arcane Blast" and f.why.text:find("4 stacks", 1, true) ~= nil, f.name.text .. " / " .. f.why.text)
for _ = 1, 4 do cast(400574); M.advance(1.5) end
f = tick(ns)
check("still Arcane Blast after four (no Missiles without the glow)", f.name.text == "Arcane Blast", f.name.text)
M.P.cooldowns[8412] = nil; cast(8412); M.P.cooldowns[8412] = M.now + 8; M.advance(1.5); f = tick(ns)
check("two Fire Blasts: Pyroblast", f.name.text == "Pyroblast", f.name.text)
M.P.mana = 100; M.advance(1); f = tick(ns)
check("low mana, no gem in the bags: Evocation, not the gem", f.name.text == "Evocation", f.name.text)
M.P.items[8008] = 1; M.advance(1); f = tick(ns)
check("low mana with a Mana Ruby: the gem first", f.name.text == "Mana Gems", f.name.text)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
check("no tick error", ns.C.lastError == nil, ns.C.lastError)
