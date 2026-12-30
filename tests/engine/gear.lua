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

-- 2. "Should I fight this?"
local function threat(diff, more)
  local t = { exists = true, hostile = true, level = 20 + diff }
  for k, v in pairs(more or {}) do t[k] = v end
  M.P.target = t; M.fire("PLAYER_TARGET_CHANGED"); ns.C.journey = nil; M.advance(1); tick(ns)
  local said = E.threat(ns.C.lastState, ns.C.profile)
  return said and said.hint or ""
end
check("far above you: no source says that most attacks miss", threat(6) == "Red: it hits very hard and you miss more. Walk away.", threat(6))
M.P.target = nil; M.fire("PLAYER_TARGET_CHANGED")

check("no errors", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
