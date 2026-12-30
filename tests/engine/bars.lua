-- The game's action bars: reset to the coach's layout and undo, potions, and
-- the promise that the addon never changes a frame of the game
local T = ...
local M, ROOT = T.M, T.ROOT
local check, load, tick, cast, target, journey, errors, barRow = T.check, T.frozen, T.tick, T.cast, T.target, T.journey, T.errors, T.barRow

local function warlock()
  M.player({ class = "WARLOCK", className = "Warlock", level = 13, mana = 300, maxMana = 300,
    spells = {
      [686] = { name = "Shadow Bolt", cost = 25 }, [348] = { name = "Immolate", cost = 25 },
      [172] = { name = "Corruption", cost = 35, text = "Corrupts the target, causing 40 Shadow damage over 12 sec." },
      [980] = { name = "Bane of Agony", cost = 25 }, [1454] = { name = "Life Tap", cost = 0 }, [5782] = { name = "Fear", cost = 30 },
      [687] = { name = "Demon Skin", cost = 50 }, [688] = { name = "Summon Imp", cost = 60 }, [5019] = { name = "Shoot", cost = 0 },
    },
    book = { 686, 348, 172, 980, 1454, 5782, 687, 688, 5019 }, equipped = { [18] = 11287 },
    pet = { family = "Imp" },
    -- a player's own mix: a spell on the wrong button, a duplicate, a macro of their own, a mount, leftovers on bar 2 and 3
    actions = { [1] = 980, [3] = 172, [5] = 172, [9] = { macro = "MyOwn" }, [12] = { mount = 4 }, [61] = 687, [66] = 348, [50] = 5782, [25] = 686 },
    bindings = { ACTIONBUTTON1 = "1", ACTIONBUTTON7 = "7", ACTIONBUTTON8 = "8" },
  })
  M.P.buffs = { ["Demon Skin"] = true, ["Well Fed"] = true }
  M.P.professions = { { name = "Tailoring", skill = 50, max = 75 }, { name = "Enchanting", skill = 4, max = 75 }, { name = "First Aid", skill = 20, max = 75 } }
end
warlock()
CreateMacro("MyOwn", "INV_MISC_QUESTIONMARK", "/dance")
-- the fake client only knows spells, macros and items on a button: teach it "something else", like a mount
local realInfo = GetActionInfo
GetActionInfo = function(slot)
  local a = M.P.actions[slot]
  if type(a) == "table" and a.mount then return "summonmount", a.mount end
  return realInfo(slot)
end
local ns = load()
local f = tick(ns)
M.advance(3); tick(ns)
local A = M.P.actions
local function on(slot) local a = A[slot]; return type(a) == "table" and (a.macro or (a.item and ("item:" .. a.item)) or "other") or a end

-- 1. The promise itself: the fake client's bars cannot be changed without the tests knowing
local ok = pcall(function() ActionButton1:Hide() end)
check("the test client refuses any change to a bar of the game and writes it down", not ok and #M.violations == 1 and M.violations[1]:find("ActionButton1:Hide") ~= nil,
  tostring(M.violations[1]))
pcall(function() MainActionBar.alpha = 0 end); pcall(function() UIParent:SetScale(2) end); pcall(function() MultiBarBottomLeft:SetPoint("CENTER") end)
pcall(function() RegisterStateDriver(MainActionBar, "visibility", "hide") end)
check("also a written field, UIParent, and a state driver on a frame of the game", #M.violations == 5, #M.violations)
M.violations = {}

-- The same promise, read from the source: none of the calls that are known to upset the game's bars
-- (hooking the game's functions, opening its settings or panels, reaching for its bar frames or its layout manager)
local HAZARDS = { "hooksecurefunc", "OpenToCategory", "ShowUIPanel", "HideUIPanel", "EditModeManagerFrame", "ActionBarController", "SetOverrideBinding",
  "UIParent:Hide", "UIParent:SetScale", "UIParent:SetAlpha", "MainMenuBar[:%.]", "MainActionBar[:%.]", "MultiBar%w*[:%.]", "StatusTrackingBarManager", "PetActionBar",
  "SetFrameStrata%(\"TOOLTIP\"%)", "SetFrameStrata%(\"FULLSCREEN" }
local toc, hazards = io.open(ROOT .. "/ClassCoach/ClassCoach.toc"):read("*a"), {}
for line in toc:gmatch("[^\r\n]+") do
  if line:match("%.lua%s*$") then
    local file = line:gsub("\\", "/"):gsub("%s+$", "")
    local src = io.open(ROOT .. "/ClassCoach/" .. file):read("*a"):gsub("%-%-[^\n]*", "")   -- comments may name them
    for _, pattern in ipairs(HAZARDS) do
      if src:find(pattern) then hazards[#hazards + 1] = file .. ": " .. pattern end
    end
  end
end
check("the source holds none of the calls known to upset the game's bars", #hazards == 0, table.concat(hazards, "; "))

-- 2. Reset: the three bars become exactly the coach's layout
SlashCmdList.CLASSCOACH("bar preview")
check("preview changes nothing", A[1] == 980 and A[5] == 172 and on(9) == "MyOwn")
SlashCmdList.CLASSCOACH("bar reset")
check("fight bar: the spells you have, side by side from button 1, with no gap for Drain Life or Drain Soul", barRow(1) == "CC Pull CC Wand 686 980 1454 172 348", barRow(1))
check("fight bar: what the layout does not use is gone (the duplicate, the macro of your own, the mount)", A[8] == nil and A[9] == nil and A[12] == nil and A[10] == nil,
  tostring(A[9]) .. "/" .. tostring(A[12]))
check("react bar: Fear on its button, the leftovers gone", A[61] == 5782 and A[66] == nil, tostring(A[61]) .. "/" .. tostring(A[66]))
check("prepare bar: armor and demon on their buttons, the misplaced Fear gone", A[49] == 687 and A[50] ~= 5782, tostring(A[49]) .. "/" .. tostring(A[50]))
check("a bar the layout does not use is not touched", A[25] == 686)
local plan = ns.C.barPlan(ns.C.lastState)
local exact = true
for group, first in pairs({ fight = 1, react = 61, prep = 49 }) do
  local want = {}
  for _, e in ipairs(plan[group]) do if e.index then want[e.index] = e end end
  for i = 1, 12 do
    local e, a = want[i], A[first + i - 1]
    local same = (e == nil and a == nil) or (e ~= nil and (a == e.spell or (type(a) == "table" and (a.macro == e.macro and a.macro ~= nil or a.item == e.item and a.item ~= nil))))
    if not same then exact = false end
  end
end
check("button for button, the three bars are the plan and nothing else", exact)
local backup = ClassCoachCharDB.barBackup[1]
check("what was there is remembered for undo", backup and backup.slots[1].spell == 980 and backup.slots[9].macro == "MyOwn" and backup.slots[12].other == "summonmount"
  and backup.slots[2] == false and backup.slots[25] == nil)
SlashCmdList.CLASSCOACH("bar reset")
check("a second reset changes nothing and keeps the layout", barRow(1) == "CC Pull CC Wand 686 980 1454 172 348" and A[61] == 5782, barRow(1))

-- 3. Undo
SlashCmdList.CLASSCOACH("bar undo")
check("undo after two resets puts spells and macros back where they were and empties what was empty", A[1] == 980 and A[3] == 172 and A[5] == 172 and on(9) == "MyOwn"
  and A[2] == nil and A[4] == nil and A[61] == 687 and A[66] == 348 and A[50] == 5782, tostring(A[1]) .. "/" .. tostring(on(9)) .. "/" .. tostring(A[2]))
check("the mount could not be put back, and the addon says so honestly", A[12] == nil and ClassCoachCharDB.barBackup == nil)
SlashCmdList.CLASSCOACH("bar undo")
check("nothing to undo twice", A[1] == 980)

-- Between two resets you learn a spell, the coach fills it in, and you drag something yourself
local function mine() return table.concat({ tostring(A[1]), tostring(A[3]), tostring(A[5]), tostring(on(9)), tostring(A[61]), tostring(A[66]), tostring(A[50]), tostring(A[8]) }, " ") end
local own = mine()
SlashCmdList.CLASSCOACH("bar reset")
M.P.spells[689], M.P.knownIds[689] = { name = "Drain Life", cost = 40 }, true; table.insert(M.P.book, 689)
M.P.spells[707], M.P.knownIds[707] = { name = "Immolate", cost = 45 }, true; table.insert(M.P.book, 707)
for slot, a in pairs(A) do if a == 348 and slot <= 12 then A[slot] = 707 end end   -- the game itself puts a new rank on the button
M.fire("SPELLS_CHANGED"); M.advance(3); tick(ns); SlashCmdList.CLASSCOACH("bar"); M.advance(3); tick(ns)
check("the coach filled in the new spell", barRow(1):find("689", 1, true) ~= nil, barRow(1))
A[11] = 5782
SlashCmdList.CLASSCOACH("bar reset")
check("sorted again", A[11] == nil, barRow(1))
SlashCmdList.CLASSCOACH("bar undo")
check("undo gives your own buttons back, not the coach's first layout", mine() == own, mine() .. " not " .. own)
check("and what you dragged there in between", A[11] == 5782, tostring(A[11]))
A[11] = nil
-- a memory from an older version does not say what the coach put where
SlashCmdList.CLASSCOACH("bar reset"); ClassCoachCharDB.barBackup[1].placed = nil
SlashCmdList.CLASSCOACH("bar reset"); SlashCmdList.CLASSCOACH("bar undo")
check("also with a memory of an older version", mine() == own, mine() .. " not " .. own)
for _, id in ipairs({ 689, 707 }) do M.P.spells[id], M.P.knownIds[id] = nil, nil; table.remove(M.P.book) end
M.fire("SPELLS_CHANGED"); M.advance(3); tick(ns)

-- 4. Not in a fight, and never by accident
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
local before = on(1)
SlashCmdList.CLASSCOACH("bar reset"); SlashCmdList.CLASSCOACH("bar undo")
check("in a fight the bars are left alone", on(1) == before and ClassCoachCharDB.barBackup == nil and errors() == 0)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); tick(ns)
ClassCoachCharDB.barBackup = "junk"; SlashCmdList.CLASSCOACH("bar undo")
ClassCoachCharDB.barBackup = { { slots = { [999] = { spell = 1 }, junk = true, [3] = "x" } } }; SlashCmdList.CLASSCOACH("bar undo")
check("a damaged memory of the old bars does no harm", errors() == 0 and A[3] == 172)
M.P.bars = { false, true }
A[61] = 348
SlashCmdList.CLASSCOACH("bar reset")
check("a bar that is switched off is left alone, not emptied blindly", A[61] == 348 and on(1) == "CC Pull")
M.P.bars = nil

-- 5. Potions: found in your bags, on the react bar, and asked for when you have none
M.P.bag = { { id = 2589, count = 12, class = 7, sub = 5, name = "Linen Cloth", min = 1 } }
M.fire("BAG_UPDATE_DELAYED"); M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns); M.advance(3); tick(ns)
check("level 13 with no potion: the journey list says so", journey(ns):find("No healing potion", 1, true) ~= nil, journey(ns))
check("no bandages with First Aid learned: said too", journey(ns):find("No bandages", 1, true) ~= nil)
check("a Warlock has Life Tap: no mana potion line", not journey(ns):find("No mana potion", 1, true))
M.P.bag = {
  { id = 118, count = 3, class = 0, sub = 1, name = "Minor Healing Potion", min = 1 },
  { id = 858, count = 2, class = 0, sub = 1, name = "Lesser Healing Potion", min = 3 },
  { id = 929, count = 1, class = 0, sub = 1, name = "Healing Potion", min = 12 },
  { id = 1710, count = 1, class = 0, sub = 1, name = "Greater Healing Potion", min = 21 },
  { id = 990001, count = 4, class = 0, sub = 1, name = "Minor Discolored Healing Potion", min = 1 },
  { id = 2455, count = 5, class = 0, sub = 1, name = "Minor Mana Potion", min = 5 },
  { id = 1251, count = 6, class = 0, sub = 7, name = "Linen Bandage", min = 1 },
}
M.fire("BAG_UPDATE_DELAYED"); M.advance(3); tick(ns); M.advance(3); tick(ns)
local sup = ns.API.supplies(13)
check("the strongest healing potion you can use at your level", sup.best.healingpotion.id == 929 and sup.best.manapotion.id == 2455 and sup.kindOf[118] == "healingpotion",
  tostring(sup.best.healingpotion and sup.best.healingpotion.name))
check("Alchemy's Discolored potions heal at a price: not counted", sup.kindOf[990001] == nil)
check("with a potion and bandages the lines are gone", not journey(ns):find("No healing potion", 1, true) and not journey(ns):find("No bandages", 1, true), journey(ns))
SlashCmdList.CLASSCOACH("bar reset")
check("the healing potion gets its own button on the react bar, right after Fear", barRow(61) == "5782 item:929", barRow(61))
M.P.bag[3] = { id = 4306, count = 9, class = 7, sub = 5, name = "Silk Cloth", min = 1 }   -- drank it
M.P.items = M.P.items or {}; M.P.items[929] = 0
M.fire("BAG_UPDATE_DELAYED"); M.advance(3); tick(ns); M.advance(3); tick(ns)
SlashCmdList.CLASSCOACH("bar")
check("used up: the button moves to the next best one you carry", barRow(61) == "5782 item:858", barRow(61))

-- 5b. Bars that follow what you know: no gaps, and nothing you press moves by itself
SlashCmdList.CLASSCOACH("bar reset")
local fightBefore = barRow(1)
M.P.spells[689] = { name = "Drain Life", cost = 55 }; M.P.book[#M.P.book + 1] = 689; M.P.knownIds[689] = true
M.fire("SPELLS_CHANGED"); M.advance(3); tick(ns); M.advance(3); tick(ns)
check("learning a spell changes no bar by itself", barRow(1) == fightBefore and fightBefore == "CC Pull CC Wand 686 980 1454 172 348", barRow(1))
M.printed = {}
SlashCmdList.CLASSCOACH("bar")
check("/coach bar: the new spell takes the first free button, and nothing you already press moves", barRow(1) == fightBefore .. " 689", barRow(1))
check("...and you are told how to sort the bars", table.concat(M.printed, " | "):find("/coach bar reset sorts all three bars", 1, true) ~= nil, table.concat(M.printed, " | "))
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
SlashCmdList.CLASSCOACH("bar reset")
check("/coach bar reset: Drain Life goes to its place in the order and the rest closes up", barRow(1) == "CC Pull CC Wand 686 980 1454 689 172 348", barRow(1))
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
-- a hole you made yourself is filled first: here Bane of Agony, which has a key lent by CC Pull
A[4] = nil
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
SlashCmdList.CLASSCOACH("bar")
check("a button you emptied is filled again before anything goes to the end", barRow(1) == "CC Pull CC Wand 686 980 1454 689 172 348", barRow(1))
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
-- the other way, for who wants a key to mean the same spell for good
ClassCoachDB.barFixed = true
SlashCmdList.CLASSCOACH("bar reset")
check("fixed buttons: every spell on the button of its place in the list, with a gap for Drain Soul", barRow(1) == "CC Pull CC Wand 686 980 1454 689 - 172 348", barRow(1))
check("fixed buttons: the react and prepare bars keep their gaps too", A[61] == 5782 and A[62] == nil and on(66) == "item:858" and A[49] == 687 and A[50] == nil and A[51] == 688 and on(59) == "item:1251",
  barRow(61) .. " / " .. barRow(49))
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
M.P.spells[1120] = { name = "Drain Soul", cost = 55 }; M.P.book[#M.P.book + 1] = 1120; M.P.knownIds[1120] = true
M.fire("SPELLS_CHANGED"); M.advance(3); tick(ns); M.advance(3); tick(ns)
SlashCmdList.CLASSCOACH("bar")
check("fixed buttons: a new spell fills its own gap", barRow(1) == "CC Pull CC Wand 686 980 1454 689 1120 172 348", barRow(1))
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
-- back to the default from a layout with gaps ("replace" is an old name of reset)
ClassCoachDB.barFixed = false
SlashCmdList.CLASSCOACH("bar replace")
check("/coach bar replace from a layout with gaps: closed up, nothing twice", barRow(61) == "5782 item:858" and barRow(49):find("^687 688 ") ~= nil and not barRow(49):find("-", 1, true),
  barRow(61) .. " / " .. barRow(49))
local plan2, tidy = ns.C.barPlan(ns.C.lastState), true
for _, entries in pairs(plan2) do
  for i, e in ipairs(entries) do if e.index ~= i then tidy = false end end
end
check("the plan itself numbers the buttons 1, 2, 3... on every bar", tidy)
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
M.P.bagSizes = { 6, 0, 0, 6 }
ns.C.journey = nil; M.advance(3); tick(ns)
check("an empty bag slot is pointed out", journey(ns):find("2 bag slots are empty", 1, true) ~= nil, journey(ns))
M.P.bagSizes = nil
M.printed = {}; SlashCmdList.CLASSCOACH("tips")
check("/coach tips: every habit, each one line", #ns.JourneyData.tips > 0 and #M.printed == 1 + #ns.JourneyData.tips, #M.printed)

-- 6. The watcher: when the game's bars leave the screen, the addon notices and says what it saw
M.advance(2); tick(ns)
check("bars on screen: nothing to report", (ns.C.barsLost or 0) == 0 and ns.C.barsSeen == true)
target({ name = "Gnoll", level = 9, hostile = true, guid = "Creature-80" }); M.advance(1); tick(ns)
cast(980); M.advance(0.4); M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
M.fire("ADDON_ACTION_BLOCKED", "SomeOtherAddon", "MainActionBar:ClearAllPoints()")
M.gameFrames.MainActionBar.points = 0; M.gameFrames.MainActionBar.shown = false
local said = {}
local realPrint = print
print = function(text) said[#said + 1] = tostring(text) end
M.advance(1.5); tick(ns); M.advance(1.5); tick(ns); M.advance(1.5); tick(ns)
print = realPrint
local all = table.concat(said, "\n")
check("the main bar vanishing in a fight is noticed once", ns.C.barsLost == 1 and ns.C.barsGone ~= nil, tostring(ns.C.barsLost))
check("it names the frame, what the game blamed, and how to get the bars back", all:find("MainActionBar is hidden", 1, true) ~= nil
  and all:find("SomeOtherAddon -> MainActionBar:ClearAllPoints()", 1, true) ~= nil and all:find("/reload", 1, true) ~= nil
  and select(2, all:gsub("left the screen", "")) == 1, all)
check("noticing it changed nothing on the game's frames", #M.violations == 0, table.concat(M.violations, " | "))
said = {}
print = function(text) said[#said + 1] = tostring(text) end
SlashCmdList.CLASSCOACH("bars")
print = realPrint
all = table.concat(said, "\n")
check("/coach bars: each bar, the fight, and what the game blocked", all:find("main bar: NOT on screen: MainActionBar is hidden", 1, true) ~= nil
  and all:find("Action Bar 2: on screen", 1, true) ~= nil and all:find("in combat true", 1, true) ~= nil and all:find("SomeOtherAddon", 1, true) ~= nil, all)
M.gameFrames.MainActionBar.shown = true; M.gameFrames.MainActionBar.points = 1
M.advance(1.5); tick(ns)
check("back on screen: the watcher is ready for a next time", ns.C.barsGone == nil and ns.C.barsLost == 1)
M.gameFrames.MainActionBar.shown = true; M.gameFrames.MainActionBar.points = 0   -- shown, but its anchor was lost
M.gameFrames.ActionButton1.shown = false
M.advance(1.5); tick(ns)
check("a button hidden on its own is told apart from a bar that lost its place", ns.C.barsLost == 2 and ns.C.barsGone.bars[1].why == "ActionButton1 is hidden", ns.C.barsGone and ns.C.barsGone.bars[1].why)
M.gameFrames.ActionButton1.shown = true; M.gameFrames.MainActionBar.points = 1; M.advance(1.5); tick(ns)
M.P.specialBar = "HasVehicleActionBar"
M.gameFrames.MainActionBar.shown = false; M.advance(1.5); tick(ns)
check("a vehicle bar in their place is the game's doing: no alarm", ns.C.barsLost == 2)
M.P.specialBar = nil
M.gameFrames.MainActionBar.shown = true; M.advance(1.5); tick(ns)
UIParent.shown = false; M.gameFrames.MainActionBar.shown = false; M.advance(1.5); tick(ns)
check("hiding the whole interface yourself (Alt+Z): no alarm", ns.C.barsLost == 2)
UIParent.shown = true; M.gameFrames.MainActionBar.shown = true
ClassCoachDB.log = nil   -- the incidents above were written to the log on purpose
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); target(nil); M.advance(1); tick(ns)

-- 7. A whole fight, a level up, the talent window, the demo and every command: still hands off
for _, command in ipairs({ "check", "macros", "bar", "smart", "pages", "demo", "demo", "fonts", "fonts", "reset", "professions", "bars" }) do SlashCmdList.CLASSCOACH(command) end
ClassCoachDB.barGlow = "sparkles"
target({ name = "Gnoll", level = 9, hostile = true, guid = "Creature-81" }); M.advance(1); tick(ns)
cast(980); M.advance(0.4); M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
for i = 1, 60 do
  M.advance(0.5); tick(ns)
  if i == 5 then cast(172) elseif i == 9 then cast(348) elseif i == 20 then M.P.page = 2 elseif i == 30 then M.P.page = 1 end
  if ns.BarGlow.holder and ns.BarGlow.holder.scripts.OnUpdate then ns.BarGlow.holder.scripts.OnUpdate(ns.BarGlow.holder, 0.1) end
end
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); target(nil)
M.P.level = 14; M.fire("PLAYER_LEVEL_UP", 14); M.advance(2); tick(ns)
M.talentWindow(true); M.advance(1); tick(ns); M.talentWindow(false); M.advance(1); tick(ns)

-- Racials: each race gets its own on the right bar; other races keep the profile's next candidate
local function barsFor(racials)
  local has = { macro = function() return true end, item = function() return nil end,
    book = function(name) return racials[name] or (name == "Hellfire" and 1949) or (name == "Ritual of Summoning" and 698) or nil end }
  local out = {}
  for _, fixed in ipairs({ false, true }) do
    local b = ns.Engine.bars(ns.C.profile, ns.C.lastState, has, fixed)
    local labels = {}
    for _, group in ipairs(ns.Engine.BAR_GROUPS) do
      for _, e in ipairs(b[group]) do labels[#labels + 1] = group .. ":" .. e.label .. "@" .. tostring(e.index) end
    end
    out[fixed and "fixed" or "packed"] = " " .. table.concat(labels, " ") .. " "
  end
  return out
end
local dwarf = barsFor({ ["Stoneform"] = 20594, ["Find Treasure"] = 2481 })
check("dwarf: Stoneform on the react bar beside Hellfire, Find Treasure on the prep bar", dwarf.packed:find(" react:Stoneform@", 1, true) ~= nil
  and dwarf.packed:find(" prep:Find Treasure@", 1, true) ~= nil and dwarf.packed:find(" react:Hellfire@", 1, true) ~= nil, dwarf.packed)
local troll = barsFor({ ["Berserking"] = 20554, ["Rapid Regeneration"] = 1260270 })
check("troll: Berserking on the fight bar, Rapid Regeneration on prep", troll.packed:find(" fight:Berserking@", 1, true) ~= nil
  and troll.packed:find(" prep:Rapid Regeneration@", 1, true) ~= nil, troll.packed)
local plain = barsFor({})
check("a race without that racial keeps the profile's own button", plain.packed:find(" react:Hellfire@", 1, true) ~= nil
  and plain.packed:find(" prep:Ritual of Summoning@", 1, true) ~= nil, plain.packed)
-- A racial no longer shares an entry with a spell, so it hides nothing and moves nothing.
check("fixed buttons: the racial has its own slot, and Hellfire keeps its slot with or without it",
  dwarf.fixed:match(" react:Stoneform@(%d+) ") ~= nil
  and dwarf.fixed:match(" react:Stoneform@(%d+) ") ~= dwarf.fixed:match(" react:Hellfire@(%d+) ")
  and dwarf.fixed:match(" react:Hellfire@(%d+) ") == plain.fixed:match(" react:Hellfire@(%d+) "), dwarf.fixed .. " / " .. plain.fixed)
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
check("no tick error", ns.C.lastError == nil, ns.C.lastError)

-- 8. A macro lends its key only to the spells a plain press casts: not a
-- modifier clause, not a /castsequence step, never by part of a name
CreateMacro("CC Lend", "INV_MISC_QUESTIONMARK",
  "#showtooltip Life Tap\n/cast [mod:shift,@player] Shadow Bolt; [@player] Fear\n/castsequence reset=target Corruption, Immolate")
ns.C.keys, ns.C.slots = { ["macro:CC Lend"] = "S1" }, { ["macro:CC Lend"] = 40 }
ns.C.lendMacroKeys()
local K = ns.C.keys
check("lent to the plain /cast clause and the tooltip spell", K["Fear"] == "S1" and K["Life Tap"] == "S1" and ns.C.slots["Fear"] == 40,
  tostring(K["Fear"]) .. "/" .. tostring(K["Life Tap"]))
check("not lent to a Shift clause nor to the steps of a cast sequence", K["Shadow Bolt"] == nil and K["Corruption"] == nil and K["Immolate"] == nil,
  tostring(K["Shadow Bolt"]) .. "/" .. tostring(K["Corruption"]))
-- the player's own case: a CC Heal key must not show up on the Healing Wave step of the ring
local realSpells = ns.C.spells
ns.C.spells = setmetatable({ ["Healing Wave"] = { name = "Healing Wave" }, ["Lesser Healing Wave"] = { name = "Lesser Healing Wave" } },
  { __index = realSpells })
CreateMacro("CC Heal", "INV_MISC_QUESTIONMARK", "#showtooltip\n/cast [@player] Lesser Healing Wave")
ns.C.keys, ns.C.slots = { ["macro:CC Heal"] = "S1" }, { ["macro:CC Heal"] = 41 }
ns.C.lendMacroKeys()
check("CC Heal lends its key to Lesser Healing Wave, never to Healing Wave", ns.C.keys["Lesser Healing Wave"] == "S1"
  and ns.C.keys["Healing Wave"] == nil and ns.C.slots["Healing Wave"] == nil, tostring(ns.C.keys["Healing Wave"]))
ns.C.spells = realSpells
local heal = ns.Engine.macroCasts("/cast [mod:shift,@player] Healing Wave; [@player] Lesser Healing Wave")
check("a whole name only: Healing Wave is not inside Lesser Healing Wave", heal["Lesser Healing Wave"] and not heal["Healing Wave"])
-- 8b. Two macros cast the same spell: the plainest lends its key, whatever the order of a table
local lend = { ["CC A"] = "#showtooltip Burn\n/cast [@mouseover,harm,nodead][harm,nodead] Burn", ["CC C"] = "#showtooltip\n/startattack\n/cast Burn",
  ["CC B"] = "#showtooltip Burn\n/startattack [harm,nodead]\n/cast [harm,nodead] Burn", ["CC D"] = "#showtooltip Burn\n/cast Burn", ["CC E"] = "#showtooltip Burn\n/cast Burn(Rank 1)" }
for name, body in pairs(lend) do CreateMacro(name, "INV_MISC_QUESTIONMARK", body) end
ns.C.spells = { Burn = { name = "Burn", id = 2, lowest = 1 } }
local function lent(order)
  ns.C.keys, ns.C.slots = {}, {}
  for i, name in ipairs(order) do ns.C.keys["macro:" .. name], ns.C.slots["macro:" .. name] = "K" .. i, i end
  ns.C.lendMacroKeys()
  return tostring(ns.C.keys.Burn) .. " " .. tostring(ns.C.slots.Burn)
end
check("a macro for the enemy under your mouse comes after a plain one", lent({ "CC A", "CC B" }) == "K2 2" and lent({ "CC B", "CC A" }) == "K1 1", lent({ "CC A", "CC B" }))
check("one that names the spell before one that does more", lent({ "CC C", "CC B" }) == "K2 2", lent({ "CC C", "CC B" }))
check("then the first button", lent({ "CC D", "CC B" }) == "K1 1" and lent({ "CC B", "CC D" }) == "K1 1", lent({ "CC D", "CC B" }))
check("rank 1 is another spell: last", lent({ "CC E", "CC A" }) == "K2 2", lent({ "CC E", "CC A" }))
check("...and has a key of its own", ns.C.keys["Burn(Rank 1)"] == "K1" and ns.C.slots["Burn(Rank 1)"] == 1, tostring(ns.C.keys["Burn(Rank 1)"]))
lent({ "CC B" })
check("no macro casts rank 1: no key for it", ns.C.keys["Burn(Rank 1)"] == nil)
ns.C.spells = realSpells

local ranked = ns.Engine.macroCasts("#showtooltip\n/cast Lightning Bolt(Rank 1)\n/cast [nomod] !Shoot")
check("a rank and a ! are not part of the name; [nomod] is a plain press", ranked["Lightning Bolt"] and ranked["Shoot"])
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)

-- 9. A retired macro (keepOnly) is never made, but a copy you still have is rewritten
local retired = { name = "CC Retired", keepOnly = true, body = function(s) return s:known("Shadow Bolt") and ("/cast " .. s.spells["Shadow Bolt"].name) or nil end }
table.insert(ns.C.profile.macros, retired)
M.printed = {}
SlashCmdList.CLASSCOACH("macros")
check("keepOnly: not created by /coach macros, and not listed", GetMacroIndexByName("CC Retired") == 0
  and not table.concat(M.printed, " | "):find("CC Retired", 1, true), table.concat(M.printed, " | "))
ns.C.syncMacros(true)
check("keepOnly: not created by the automatic update either", GetMacroIndexByName("CC Retired") == 0)
CreateMacro("CC Retired", "INV_MISC_QUESTIONMARK", "/cast [mod:shift] Fear; Shadow Bolt")
ns.C.macrosAt = nil
ns.C.syncMacros(true)
check("keepOnly: the copy you have becomes the plain spell", M.macros[GetMacroIndexByName("CC Retired")].body == "/cast Shadow Bolt",
  M.macros[GetMacroIndexByName("CC Retired")].body)
table.remove(ns.C.profile.macros)

-- 10. A full bar: the spell goes to a free button of another coach bar, never over something you use
SlashCmdList.CLASSCOACH("bar reset")
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
for i = 1, 12 do A[i] = { macro = "MyOwn" } end
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
local reactBefore = barRow(61)
M.printed = {}
SlashCmdList.CLASSCOACH("bar")
local said = table.concat(M.printed, " | ")
local pullAt
for i = 61, 72 do if type(A[i]) == "table" and A[i].macro == "CC Pull" then pullAt = i end end
check("the main bar full: CC Pull goes to a free button of Action Bar 2", pullAt ~= nil and barRow(61):sub(1, #reactBefore) == reactBefore, barRow(61))
check("...and you are told where it went", said:find("moved to a free button on Action Bar 2: CC Pull", 1, true) ~= nil, said)
local mine = true
for i = 1, 12 do if not (type(A[i]) == "table" and A[i].macro == "MyOwn") then mine = false end end
check("...and nothing of yours was moved or overwritten", mine, barRow(1))
-- the automatic fill: silent in chat, but what it left out is in the log
SlashCmdList.CLASSCOACH("bar reset")
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
for i = 1, 12 do A[i] = { macro = "MyOwn" } end
M.P.bars = { false, false }
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(61); tick(ns)
ClassCoachDB.log = nil; M.printed = {}
ns.C.barPaused = nil
ns.C.setupBar(nil, true)
local logged = table.concat(ClassCoachDB.log or {}, " || ")
check("automatic fill: nothing in chat", #M.printed == 0, table.concat(M.printed, " | "))
check("automatic fill: no room and switched-off bars go to the log", logged:find("no room for CC Pull", 1, true) ~= nil
  and logged:find("switched off, so left out", 1, true) ~= nil, logged)
M.P.bars = nil; ClassCoachDB.log = nil
-- the main bar and Action Bar 2 both full: the fight entries go on to Action Bar 3
SlashCmdList.CLASSCOACH("bar reset")
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
for i = 1, 12 do A[i] = { macro = "MyOwn" } end
for i = 61, 72 do A[i] = { macro = "MyOwn" } end
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
local held = {}
for i = 1, 120 do if A[i] ~= nil then held[i] = A[i] end end
local violationsBefore = #M.violations
M.printed = {}
SlashCmdList.CLASSCOACH("bar")
said = table.concat(M.printed, " | ")
local onThird
for i = 49, 60 do if type(A[i]) == "table" and A[i].macro == "CC Pull" then onThird = i end end
check("main bar and Action Bar 2 full: CC Pull goes to a free button of Action Bar 3", onThird ~= nil
  and said:find("moved to a free button on Action Bar 3: CC Pull", 1, true) ~= nil, barRow(49) .. " / " .. said)
local kept = true
for i, v in pairs(held) do if A[i] ~= v then kept = false end end
check("...and every button that held something holds the same thing", kept)
check("...and no frame of the game was changed", #M.violations == violationsBefore, table.concat(M.violations, " | "))

-- 11. A bar has 12 buttons: an entry past the twelfth gets none of its own
local long = { fight = {} }
for i = 1, 14 do long.fight[i], M.P.spells[900000 + i] = "book:Spell " .. i, { name = "Spell " .. i, cost = 0 } end
local hasAll = { macro = function() return false end, item = function() return nil end, book = function(name) return 900000 + tonumber(name:match("%d+")) end }
for _, fixedMode in ipairs({ false, true }) do
  local b = ns.Engine.bars({ bars = long, spells = {} }, ns.C.lastState, hasAll, fixedMode)
  check("an entry past button 12 has no button of its own (" .. (fixedMode and "fixed" or "packed") .. ")",
    #b.fight == 14 and b.fight[12].index == 12 and b.fight[13].index == nil and b.fight[14].index == nil)
end
-- ...and every bar command copes with it
local realPlan = ns.C.barPlan
ns.C.barPlan = function(s) return ns.Engine.bars({ bars = long, spells = {} }, s, hasAll, ClassCoachDB.barFixed) end
for _, fixedMode in ipairs({ false, true }) do
  ClassCoachDB.barFixed = fixedMode
  for i = 1, 12 do A[i] = nil end
  A[3] = 686
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  M.printed = {}
  for _, command in ipairs({ "bar preview", "bar", "bar reset" }) do SlashCmdList.CLASSCOACH("bar undo"); SlashCmdList.CLASSCOACH(command) end
  local said14 = table.concat(M.printed, " | ")
  check("14 entries on one bar: preview, fill and reset run without an error (" .. (fixedMode and "fixed" or "packed") .. ")",
    errors() == 0 and ns.C.lastError == nil and A[12] == 900012 and A[13] ~= 900013, (ClassCoachDB.log and table.concat(ClassCoachDB.log, " || ") or "") .. said14)
end
-- fixed buttons: an entry past the twelfth fills a gap
local hasGap = { macro = function() return false end, item = function() return nil end,
  book = function(name) local n = tonumber(name:match("%d+")); return n ~= 5 and 900000 + n or nil end }
ns.C.barPlan = function(s) return ns.Engine.bars({ bars = long, spells = {} }, s, hasGap, ClassCoachDB.barFixed) end
ClassCoachDB.barFixed = true
for i = 1, 72 do if i <= 12 or (tonumber(A[i]) or 0) > 900000 then A[i] = nil end end
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
M.printed = {}
SlashCmdList.CLASSCOACH("bar")
check("fixed buttons: an entry without a button of its own takes the free button 5", A[5] == 900013,
  tostring(A[5]) .. " | " .. table.concat(M.printed, " | "))
ns.C.barPlan, ClassCoachDB.barFixed = realPlan, false
-- an item that spilled to another bar is upgraded where it is, not copied again
SlashCmdList.CLASSCOACH("bar reset")
for i = 49, 60 do A[i] = { macro = "MyOwn" } end
for i = 61, 72 do A[i] = { macro = "MyOwn" } end
for i = 1, 12 do A[i] = nil end
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
local bandage = 1251
local s = ns.C.lastState
s.journey = s.journey or {}
local realSupplies = s.journey.supplies
s.journey.supplies = { kindOf = { [1251] = "bandage", [2581] = "bandage", [3530] = "bandage" }, best = {} }
ns.C.barPlan = function() return { fight = {}, react = {}, prep = { { index = 10, label = "Bandage " .. bandage, item = bandage, kindOfItem = "bandage" } } } end
for _, id in ipairs({ 1251, 2581, 3530 }) do
  bandage = id
  ns.C.keys = {}
  ns.C.barPaused = nil
  ns.C.setupBar(nil, true)
  M.advance(30)
end
local copies = {}
for slot = 1, 72 do if type(A[slot]) == "table" and A[slot].item then copies[#copies + 1] = slot .. ":" .. A[slot].item end end
check("a spilled bandage is upgraded on its button: one button, the best bandage", #copies == 1 and copies[1]:find(":3530$") ~= nil, table.concat(copies, ", "))
s.journey.supplies, ns.C.barPlan = realSupplies, realPlan
SlashCmdList.CLASSCOACH("bar reset")
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
check("no errors after the lending, retired macro and spill-over checks", errors() == 0 and ns.C.lastError == nil,
  (ClassCoachDB.log and table.concat(ClassCoachDB.log, " || ") or "") .. tostring(ns.C.lastError))
