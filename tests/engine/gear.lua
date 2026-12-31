-- Your gear on the journey list: one line at most, and only about what the game says for certain.
local T = ...
local M = T.M
local check, load, tick, errors = T.check, T.frozen, T.tick, T.errors

M.player({ class = "WARRIOR", className = "Warrior", level = 20, powerType = 1, power = { [1] = 0 }, equipped = { [1] = 101, [16] = 100 },
  spells = { [78] = { name = "Heroic Strike" } }, book = { 78 } })
M.P.itemClass = { [100] = { 2, 7 } }
local ns = load()
local E = ns.Engine

-- Every line about gear there is now: the texts, and the first one with its hint
local ABOUT = { "durability", "Repair here", "broken", "Broken", "made for level", "Nothing on" }
local function gear()
  ns.C.journey = nil; M.advance(1); tick(ns)
  local texts, first = {}, { text = "", hint = "" }
  for _, line in ipairs(ns.C.lastJourney.lines) do
    for _, word in ipairs(ABOUT) do
      if line.text:find(word, 1, true) then
        if #texts == 0 then first = line end
        texts[#texts + 1] = line.text
        break
      end
    end
  end
  return table.concat(texts, " | "), first
end

-- 1. Repairs
check("nothing wrong: nothing said", gear() == "", gear())
M.P.durability = 20
check("low: repair before it breaks", gear() == "Gear at 20% durability", gear())
M.P.vendorRepairs = true; M.fire("MERCHANT_SHOW")
check("at a vendor who repairs: that line, and not the warning too", gear() == "Repair here (gear at 20%)", gear())
M.P.vendorRepairs = false
check("a vendor who does not repair: the warning", gear() == "Gear at 20% durability", gear())
M.fire("MERCHANT_CLOSED")
M.P.broken = { [16] = true }; M.P.durability = 0
check("a broken weapon is called that", gear() == "Your weapon is broken" and select(2, gear()).hint:find("anvil", 1, true) ~= nil, gear())
M.P.broken = { [5] = true, [7] = true }
check("other pieces by name", gear() == "Broken: chest and legs", gear())
M.P.broken = { [1] = true, [5] = true, [7] = true, [8] = true }
check("many: a short line, all of them in the tooltip", gear() == "Broken: head and 3 more" and select(2, gear()).hint:find("head, chest, legs and feet", 1, true) ~= nil, gear())
M.P.vendorRepairs = true; M.fire("MERCHANT_SHOW")
check("broken, at a vendor who repairs: one line", gear() == "Repair here (gear at 0%)", gear())
M.fire("MERCHANT_CLOSED")
M.P.broken, M.P.durability, M.P.vendorRepairs = nil, nil, nil

-- 2. An old weapon. Items: { class, sub }, and what the client says of each once it has loaded it
local SWORD, AXE = { 2, 7 }, { 2, 0 }
local function item(id, kind, level, more)
  M.P.itemClass[id] = kind
  M.P.itemData = M.P.itemData or {}
  M.P.itemData[id] = { name = "Item " .. id, level = level, min = 1, quality = 2 }
  for k, v in pairs(more or {}) do M.P.itemData[id][k] = v end
end
local function at(level) M.P.level = level; M.fire("PLAYER_LEVEL_UP", level) end
local function bag(...) M.P.bag = { ... }; M.fire("BAG_UPDATE_DELAYED") end
local function hint() return select(2, gear()).hint end

check("the client has not loaded the weapon: nothing is said about it", gear() == "", gear())
for _, case in ipairs({ { 11, 5, false }, { 12, 13, true }, { 12, 14, false }, { 20, 19, true }, { 20, 20, false }, { 40, 34, true }, { 40, 35, false }, { 60, 49, true }, { 60, 50, false } }) do
  at(case[1]); item(100, SWORD, case[2])
  local expected = case[3] and ("Weapon made for level %d: you are %d"):format(case[2] - 5, case[1]) or ""
  check(("level %d, item level %d"):format(case[1], case[2]), gear() == expected, gear())
end
at(20); item(100, SWORD, 17)
check("where a new one comes from, with the dungeon of your level", hint():find("a weapon vendor in a city, the auction house, or the dungeon The Deadmines.", 1, true) ~= nil, hint())
check("...in a few lines", #hint() <= 150, #hint())
M.P.equipped[16] = 102; item(102, SWORD, 40, { min = 40 }); at(47)
check("what the item itself asks for counts too: a level 40 quest reward is not made for 35", gear() == "", gear())
at(54); check("...and it is old by its own number", gear() == "Weapon made for level 40: you are 54", gear())
M.P.equipped[16] = 100; at(20)
item(100, SWORD, 1); check("never below level 1", gear() == "Weapon made for level 1: you are 20", gear())
item(100, SWORD, 17, { quality = 7 }); check("an heirloom grows with you", gear() == "", gear())
item(100, { 2, 20 }, 1); check("a fishing pole is no weapon", gear() == "", gear())
item(100, SWORD, 17); M.P.coldItems = true
check("a cold start of the client: unknown, not old", gear() == "", gear())
M.P.coldItems = nil
M.P.durability = 20; check("low durability goes first, and alone", gear() == "Gear at 20% durability", gear())
M.P.durability = nil; M.P.broken = { [16] = true }; check("broken goes first, and alone", gear() == "Your weapon is broken", gear())
M.P.broken = nil

-- a better one in your bags
item(200, SWORD, 22, { name = "Fine Sword", min = 17 })
bag({ id = 200, count = 1 })
check("a better one in your bags is named", hint():find("You carry a better one: Fine Sword.", 1, true) ~= nil, hint())
check("...and the click that puts it on is not the one that sells it", hint():find("close any shop first", 1, true) ~= nil, hint())
item(201, SWORD, 27, { name = "Finer Sword", min = 20 }); item(202, SWORD, 40, { name = "Later Sword", min = 35 }); item(203, AXE, 40, { name = "Some Axe" })
item(204, { 2, 8 }, 40, { name = "Two-Hander" })
bag({ id = 200, count = 1 }, { id = 201, count = 1 }, { id = 202, count = 1 }, { id = 203, count = 1 }, { id = 204, count = 1 })
check("the best you can wear, of the same kind", hint():find("Finer Sword", 1, true) ~= nil, hint())
item(200, SWORD, 21); bag({ id = 200, count = 1 })
check("hardly better: not named", not hint():find("You carry", 1, true), hint())
item(200, SWORD, nil, { name = "Fine Sword" }); bag({ id = 200, count = 1 })
check("its level not loaded: not named", not hint():find("You carry", 1, true), hint())

-- Pawn and GearQuest, when the player has them
item(200, SWORD, 27, { name = "Fine Sword" }); bag({ id = 200, count = 1 })
local asked, ready
local function pawn(answer) PawnShouldItemLinkHaveUpgradeArrow = function(link, checkLevel) asked = link; assert(checkLevel == true); return answer end end
function PawnIsReady() return ready end
pawn(false); ready = false; hint()
check("Pawn that is not ready is not asked", asked == nil and hint():find("Fine Sword", 1, true) ~= nil)
ready = true
check("Pawn says it is no better: not named", not hint():find("Fine Sword", 1, true) and asked ~= nil, hint())
pawn(true); check("Pawn agrees", hint():find("Fine Sword", 1, true) ~= nil, hint())
pawn(nil); check("Pawn does not know: our own answer stays", hint():find("Fine Sword", 1, true) ~= nil, hint())
PawnShouldItemLinkHaveUpgradeArrow = function() error("Pawn broke") end
check("Pawn fails: our own answer stays", hint():find("Fine Sword", 1, true) ~= nil, hint())
PawnShouldItemLinkHaveUpgradeArrow, PawnIsReady = nil, nil
bag()
GearQuest = {}
check("GearQuest knows where", hint():find("/gq log", 1, true) ~= nil and #hint() <= 150, hint())
GearQuest = nil
check("...and is not named without it", not hint():find("/gq", 1, true), hint())

-- 3. Empty slots
item(100, SWORD, 25)
M.P.equipped[10], M.P.equipped[15] = false, false
check("empty slots", gear() == "Nothing on: hands and back", gear())
M.P.equipped[5], M.P.equipped[9] = false, false
check("many: a short line, all in the tooltip", gear() == "Nothing on: chest and 3 more" and hint():find("chest, wrists, hands and back", 1, true) ~= nil, gear() .. " / " .. hint())
at(11); check("not before level 12", gear() == "", gear()); at(20)
item(100, SWORD, 17); check("an old weapon goes first, and alone", gear() == "Weapon made for level 12: you are 20", gear())
local list = ns.C.lastJourney.lines
for _, l in ipairs(list) do if l.text:find("made for level", 1, true) then ClassCoachCharDB.putAway[l.key] = true end end
check("put away: the next thing shows", gear() == "Nothing on: chest and 3 more", gear())
item(102, SWORD, 16); M.P.equipped[16] = 102
check("...and another old weapon is news again", gear() == "Weapon made for level 11: you are 20", gear())
local really = GetInventoryItemID
GetInventoryItemID = function() return M.SECRET end
check("the game hides what you wear: unknown, not empty", gear() == "", gear())
GetInventoryItemID = function() return nil end
check("nothing loaded yet: unknown, not empty", gear() == "", gear())
GetInventoryItemID = really
ClassCoachCharDB.putAway = {}
M.P.equipped = { [16] = 100 }

-- 4. "Should I fight this?"
local function threat(diff, more)
  local t = { exists = true, hostile = true, level = 20 + diff }
  for k, v in pairs(more or {}) do t[k] = v end
  M.P.target = t; M.fire("PLAYER_TARGET_CHANGED"); ns.C.journey = nil; M.advance(1); tick(ns)
  local said = E.threat(ns.C.lastState, ns.C.profile)
  return said and said.hint or ""
end
at(20); item(100, SWORD, 25)
check("far above you: no source says that most attacks miss", threat(6) == "Red: it hits very hard and you miss more. Walk away.", threat(6))
local ALSO = "Your weapon is also old for your level."
item(100, SWORD, 17)
check("an old weapon is named next to the hard enemy", threat(6):find(ALSO, 1, true) ~= nil and threat(3):find(ALSO, 1, true) ~= nil and threat(0, { elite = true }):find(ALSO, 1, true) ~= nil, threat(3))
check("...not next to an easy one", threat(1) == "" and not threat(-12, { grey = true }):find("weapon", 1, true), threat(-12, { grey = true }))
threat(3); local before = ns.C.lastView.missing[1].hint
ClassCoachCharDB.putAway["weapon 100"] = true; threat(3)
check("...and not when you put the line about it away", before:find(ALSO, 1, true) ~= nil and not ns.C.lastView.missing[1].hint:find(ALSO, 1, true), ns.C.lastView.missing[1].hint)
ClassCoachCharDB.putAway = {}
M.P.broken = { [16] = true }
check("a broken one", threat(3):find("Some of your gear is also broken.", 1, true) ~= nil and not threat(3):find(ALSO, 1, true), threat(3))
M.P.broken = nil; item(100, SWORD, 25)
check("a good weapon: nothing added", not threat(3):find("Your weapon", 1, true), threat(3))
M.P.target = nil; M.fire("PLAYER_TARGET_CHANGED")

-- 5. Who shoots needs a better wand or bow, not a better staff
local function shooter(class, spec, level, id, name, kind, itemLevel)
  M.player({ class = class, className = class:sub(1, 1) .. class:sub(2):lower(), level = level, mana = 900, maxMana = 900, equipped = { [16] = 100, [18] = kind and 300 or nil },
    spells = { [id] = { name = name } }, book = { id } })
  M.P.itemClass = {}
  item(100, { 2, 10 }, 1)
  if kind then item(300, kind, itemLevel) end
  ClassCoachDB, ClassCoachCharDB = nil, { specChoice = spec }
  ns = T.load()
  M.advance(1); tick(ns)
end
local WAND = { 2, 19 }
shooter("PRIEST", "Discipline", 16, 5019, "Shoot", WAND, 10)
check("a wand", gear() == "Wand made for level 5: you are 16" and hint():find("Greater Magic Wand", 1, true) ~= nil, gear() .. " / " .. hint())
shooter("PRIEST", "Discipline", 20, 5019, "Shoot", WAND, 18)
check("not the wand he has already", gear() == "Wand made for level 13: you are 20" and hint():find("An enchanter makes", 1, true) ~= nil and not hint():find("Greater", 1, true), hint())
shooter("MAGE", "Frost", 26, 5019, "Shoot", WAND, 18)
check("24: the one from Blackfathom Deeps", hint():find("Gravestone Scepter", 1, true) ~= nil and #hint() <= 150, hint())
shooter("WARLOCK", "Affliction", 45, 5019, "Shoot", WAND, 30)
check("45: not one that is old by then", gear() == "Wand made for level 25: you are 45" and not hint():find("Gravestone", 1, true), hint())
shooter("PRIEST", "Discipline", 14, 5019, "Shoot", WAND, 18)
check("a good wand: no word about a better one", gear() == "" and not T.journey(ns):find("better wand", 1, true), T.journey(ns))
shooter("PRIEST", "Discipline", 14, 5019, "Shoot")
check("no wand: that line, and not one about the staff", gear() == "" and T.journey(ns):find("No wand", 1, true) ~= nil, gear())
shooter("HUNTER", "Beast Mastery", 30, 75, "Auto Shot", { 2, 2 }, 20)
check("a Hunter's bow", gear() == "Bow made for level 15: you are 30" and hint():find("weapon vendor", 1, true) ~= nil, gear())
M.P.broken = { [18] = true }
check("...broken: his weapon", gear() == "Your weapon is broken", gear())

check("no errors", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
