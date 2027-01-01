-- Which bar holds what, and can the player see it: a bar that is off, hidden or short, its keys, every stance,
-- Action Bar 4, and the addons that draw the bars themselves.
local T = ...
local M = T.M
local check, load, tick, barRow = T.check, T.load, T.tick, T.barRow

local A, ns, said
local function wait(seconds) M.advance(seconds or 3); tick(ns) end
local function coach(command) M.printed = {}; SlashCmdList.CLASSCOACH(command); said = table.concat(M.printed, " | "); wait() end
local function has(text) return said:find(text, 1, true) ~= nil end
-- A character with these spells, by the first id of each in Data/Spells.lua.
local DATA = {}
assert(loadfile(T.ROOT .. "/ClassCoach/Data/Spells.lua"))("ClassCoach", DATA)
local id
local function login(class, level, names, more)
  local spells, book = {}, {}
  id = {}
  for _, name in ipairs(names) do
    id[name] = DATA.SpellData[class][name].ids[1]
    spells[id[name]], book[#book + 1] = { name = name, cost = 10 }, id[name]
  end
  local player = { class = class, className = class:sub(1, 1) .. class:sub(2):lower(), level = level, spells = spells, book = book }
  for k, v in pairs(more or {}) do player[k] = v end
  M.player(player)
  M.macros, M.cursor = {}, nil
  A = M.P.actions
  ClassCoachDB, ClassCoachCharDB = nil, { welcomed = true }
  ns = load(); wait(); M.P.bars = nil
end
local function edit(bar, key, value) M.gameFrames[bar].fields[key] = value end
local MAGE = { "Frostbolt", "Fireball", "Fire Blast", "Frost Nova", "Blink", "Counterspell", "Polymorph", "Evocation", "Mana Shield", "Frost Armor", "Arcane Intellect",
  "Conjure Water", "Conjure Food", "Remove Lesser Curse", "Slow Fall", "Cone of Cold", "Blizzard", "Arcane Explosion", "Flamestrike", "Teleport: Stormwind" }

-- 1. A bar that cannot be seen: which one, what it is for, and where to click
login("MAGE", 30, MAGE)
M.P.bars = { false, false }; coach("bar")
check("two bars off: one line, with what each is for", has("Turn on Action Bar 2 (emergencies) and Action Bar 3 (buffs): Esc > Options > Action Bars. Then do this again."), said)
check("...and nothing is put where nobody sees it", barRow(61) == "" and barRow(49) == "", barRow(61) .. barRow(49))
M.P.bars = nil; edit("MultiBarBottomLeft", "visibility", "Hidden"); coach("bar")
check("on, but hidden by Edit Mode: other words", has("Action Bar 2 (emergencies): on, but hidden. Esc > Edit Mode, click the bar, Bar Visible: Always Visible."), said)
check("...left alone too, and the other bar is filled", barRow(61) == "" and barRow(49) ~= "", barRow(61))
edit("MultiBarBottomLeft", "visibility", "InCombat")
check("a bar that only shows in a fight is one you can see", ns.C.barsMissing() == nil, ns.C.barsMissing())
edit("MultiBarBottomLeft", "visibility", false)   -- before Edit Mode has read its layout
GetActionBarToggles = function() end
check("a client that does not say: nothing is claimed", ns.C.barsMissing() == nil, ns.C.barsMissing())
GetActionBarToggles = function() return false, true end
GAMEMENU_OPTIONS, ACTIONBARS_LABEL, OPTION_SHOW_ACTION_BAR = "Optionen", "Aktionsleisten", "Aktionsleiste %d"
check("in the words of the player's own client", ns.C.barsMissing() == "Turn on Aktionsleiste 2 (emergencies): Esc > Optionen > Aktionsleisten.", ns.C.barsMissing())
GAMEMENU_OPTIONS, ACTIONBARS_LABEL, OPTION_SHOW_ACTION_BAR = nil, nil, nil

-- 2. A bar of six buttons
local BAG = { { id = 1251, count = 6, class = 0, sub = 7, name = "Linen Bandage", min = 1 }, { id = 6948, count = 1, class = 15, sub = 0, name = "Hearthstone", min = 1 } }
login("MAGE", 30, MAGE)
M.P.bag = BAG; M.fire("BAG_UPDATE_DELAYED"); wait(); wait()
GetActionBarToggles = function() return true, true end
edit("MultiBarBottomRight", "numButtonsShowable", 6); coach("bar")
check("six buttons: only those are filled", A[54] ~= nil and A[55] == nil, barRow(49))
A[58] = 99; coach("bar reset")
check("a reset does not touch a button you cannot see", A[58] == 99 and A[54] ~= nil and A[55] == nil, barRow(49))
check("...the rest is named, with where to get more buttons", has("Action Bar 3 shows 6 buttons. For more: Esc > Edit Mode, click the bar, # of Icons."), said)
edit("MultiBarBottomRight", "numButtonsShowable", 12); coach("bar undo")

-- 3. The main bar's page is never set by the coach: the game then runs the code that made the main bar vanish in fights
local set = 0
local real = C_ActionBar.SetActionBarPage
C_ActionBar.SetActionBarPage = function(n) set = set + 1; return real(n) end
coach("pages")
check("page 1 already: the game's bar is not asked to change", set == 0, set)
M.P.page = 2; coach("pages")
check("on page 2: it asks for a click on the arrow", set == 0 and has("Press the small arrow beside it until it says 1"), said)
M.P.page = 1

-- 4. Shift+1 to 6 for the emergencies
local function does(key) return GetBindingAction(key) end
local function press(b) b.scripts.OnClick(b) end
login("MAGE", 30, MAGE, { bindings = { ACTIONPAGE1 = "SHIFT-1", ACTIONPAGE2 = "SHIFT-2", TOGGLEBAG1 = "SHIFT-3", ACTIONPAGE4 = "SHIFT-4", MULTIACTIONBAR1BUTTON5 = "F" } })
GetActionBarToggles = function() return true, true end
SetBinding("SHIFT-5", "ACTIONPAGE5")
local saved, realSave = 0, SaveBindings
SaveBindings = function() saved = saved + 1 end
check("nothing changes by itself", does("SHIFT-1") == "ACTIONPAGE1" and saved == 0)
M.P.combat = true; SlashCmdList.CLASSCOACH("pages"); M.P.combat = false
check("...nor in a fight", does("SHIFT-1") == "ACTIONPAGE1" and saved == 0)
M.P.bars = nil; GetActionBarToggles = function() return false, true end; coach("pages")
check("Action Bar 2 is off: that comes first", does("SHIFT-1") == "ACTIONPAGE1" and has("Turn on Action Bar 2 (emergencies)"), said)
GetActionBarToggles = function() return true, true end
local page = ns.Window.show("Action bars")
check("the button says what it does", page.shift.label.text == "Use Shift+1 to 6 for Action Bar 2", page.shift.label.text)
M.printed = {}; press(page.shift); said = table.concat(M.printed, " | ")
check("a page key, and one that did nothing, go to the emergencies", does("SHIFT-1") == "MULTIACTIONBAR1BUTTON1" and does("SHIFT-2") == "MULTIACTIONBAR1BUTTON2"
  and does("SHIFT-4") == "MULTIACTIONBAR1BUTTON4" and does("SHIFT-6") == "MULTIACTIONBAR1BUTTON6", does("SHIFT-1"))
check("a key with another job is left alone, and named", does("SHIFT-3") == "TOGGLEBAG1" and has("something else: Shift+3."), said)
check("a button that has a key keeps it", does("F") == "MULTIACTIONBAR1BUTTON5" and does("SHIFT-5") == "ACTIONPAGE5", does("SHIFT-5"))
check("saved once", saved == 1, saved)
SetBinding("SHIFT-4", "JUMP")
check("the same button takes it back", page.shift.label.text == "Undo Shift+1 to 6", page.shift.label.text)
press(page.shift)
check("undo: each key does what it did", does("SHIFT-1") == "ACTIONPAGE1" and does("SHIFT-2") == "ACTIONPAGE2" and does("SHIFT-6") == "", does("SHIFT-1") .. " " .. does("SHIFT-6"))
check("...but one you gave another job since keeps it", does("SHIFT-4") == "JUMP", does("SHIFT-4"))
check("...and it can be done again", page.shift.label.text == "Use Shift+1 to 6 for Action Bar 2" and ClassCoachDB.shiftTook == nil, page.shift.label.text)
coach("pages undo")
check("nothing to undo: said", has("were not changed by the coach"), said)
coach("pages"); M.P.bindings = {}   -- all keys back to the game's own, in its menu
page.shift.refresh()
check("keys that were reset in the game: offered again, not an undo of nothing", page.shift.label.text == "Use Shift+1 to 6 for Action Bar 2", page.shift.label.text)
-- the setup page asks for keys once the spells are there
M.P.bindings = {}; coach("bar"); wait()
local start = ns.Window.show("start")
check("the setup says that the emergencies have no keys", start.steps[1].line.text:find("The emergencies on Action Bar 2 have no keys yet.", 1, true) ~= nil
  and start.steps[1].line.text:find("Esc > Options > Keybindings > Quick Keybind Mode", 1, true) ~= nil, start.steps[1].line.text)
press(start.shift); start:update()
check("...and is content when they have", start.steps[1].line.text == "Your fight spells are on your bars.", start.steps[1].line.text)
coach("pages")
check("nothing left to give: said why", has("Nothing changed. The buttons of Action Bar 2 have keys already."), said)
M.P.bindings = {}; for i = 1, 6 do SetBinding("SHIFT-" .. i, "MACRO " .. i) end
coach("pages")
check("all six are yours: none is taken, and it does not say that the bar has keys", does("SHIFT-1") == "MACRO 1" and has("Nothing changed. Left alone"), said)
M.P.bindings = {}; ClassCoachDB.shiftTook = nil
-- your own set of bindings: noted with the character
SlashCmdList.CLASSCOACH("pages undo")
GetCurrentBindingSet = function() return 2 end
coach("pages")
check("bindings of this character only: noted there", ClassCoachCharDB.shiftTook ~= nil and ClassCoachDB.shiftTook == nil)
coach("pages undo")
GetCurrentBindingSet, SaveBindings = function() return 1 end, realSave
ns.Window.close()

-- 5. Every stance in one go
local WARRIOR = { "Battle Stance", "Defensive Stance", "Charge", "Rend", "Overpower", "Thunder Clap", "Sunder Armor", "Heroic Strike", "Cleave", "Revenge", "Shield Block",
  "Shield Bash", "Taunt", "Hamstring", "Mocking Blow", "Demoralizing Shout", "Battle Shout", "Bloodrage" }
local function warrior()
  login("WARRIOR", 29, WARRIOR, { mana = 0, maxMana = 0 })
  M.forms({ { id = id["Battle Stance"], bar = 1 }, { id = id["Defensive Stance"], bar = 2 } }); M.shape(1)
  M.gameFrames.StanceButton1.shown, M.gameFrames.StanceButton2.shown = true, true
  A[85], A[86], A[100] = id["Rend"], 77001, id["Taunt"]   -- your own, on the bar of Defensive Stance and on one you have not learned
  M.P.spells[77001] = { name = "Something of yours", cost = 0 }; M.P.knownIds[77001] = true
  M.fire("SPELLS_CHANGED"); wait(); wait()
end
local function holds(first, name)
  for slot = first, first + 11 do if A[slot] == id[name] then return slot end end
end
warrior()
coach("bar")
check("from Battle Stance the bar of Defensive Stance is filled too", holds(73, "Overpower") ~= nil and holds(85, "Revenge") ~= nil and holds(85, "Shield Block") ~= nil and holds(85, "Overpower") == nil,
  barRow(73) .. " / " .. barRow(85))
check("...your own buttons there stay", A[85] == id["Rend"] and A[86] == 77001, barRow(85))
check("...a stance you have not learned gets nothing", barRow(97) == "- - - " .. id["Taunt"], barRow(97))
check("...slots 1 to 12, which a Warrior never sees, neither", barRow(1) == "", barRow(1))
check("...and nothing asks you to change stance", not has("change to") and has("your main bar in Defensive Stance"), said)
local first, second, third = barRow(73), barRow(85), barRow(61)
M.shape(2); wait(); coach("bar")
check("from the other stance: nothing left to do", barRow(73) == first and barRow(85) == second and barRow(61) == third and has("already have everything"), said)
coach("bar reset")
check("a reset sorts both", A[73] ~= nil and A[86] == id["Revenge"] and holds(85, "Rend") ~= nil and holds(85, "Rend") ~= 85, barRow(85))
coach("bar undo")
check("undo gives each stance its own buttons back", barRow(73) == first and barRow(85) == second, barRow(73) .. " / " .. barRow(85))
-- a client that only takes a button you see
warrior()
local realPlace = PlaceAction
PlaceAction = function(slot) if slot < 85 or slot > 96 then realPlace(slot) end end
coach("bar")
check("the game refuses a bar that is not on screen: said, and those spells do not fill another bar", holds(73, "Overpower") ~= nil and barRow(85) == id["Rend"] .. " 77001"
  and has("only while you see that bar: ") and holds(61, "Revenge") == nil and holds(49, "Revenge") == nil, said)
check("...with what to do about it", has("Change to that stance or form and do this again."), said)
coach("bar reset")
check("...after a reset too", has("Revenge (your main bar in Defensive Stance)") and has("Change to that stance or form and do this again."), said)
coach("bar undo")
PlaceAction = function(slot) if slot < 73 or slot > 84 then realPlace(slot) end end
ClassCoachDB.autoBar = true; M.shape(2); wait()
check("...and the automatic fill does it when you get there", holds(85, "Revenge") ~= nil, barRow(85))
ClassCoachDB.autoBar = false
PlaceAction = realPlace
M.gameFrames.StanceButton1.shown, M.gameFrames.StanceButton2.shown = false, false

-- 6. A spell on no bar: is it missing, or does another addon have its key?
login("MAGE", 30, { "Frostbolt" }, { mana = 1000, maxMana = 1000 })
local enemy = 0
local function nagged(castIt)   -- a fight against somebody new; the line under the ring when it starts
  enemy = enemy + 1
  T.target({ name = "Boar", level = 30, hostile = true, guid = "Creature-" .. enemy }); wait(1)
  M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); M.advance(1)
  local text = tick(ns).status.text
  if castIt then T.cast(id["Frostbolt"]) end
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); T.target(nil); M.P.mana = 1000; wait(6)
  return text:find("Frostbolt is not on your action bars", 1, true) ~= nil, text
end
check("on no bar: the coach says so", nagged())
T.cast(id["Frostbolt"]); M.P.mana = 1000; wait(8)
check("...also when you cast it before the fight: that may be a click on the ring", nagged(true))
local still, text = nagged()
check("cast in a fight: you have a key for it elsewhere, and it is quiet", not still, text)
A[1] = id["Frostbolt"]; M.fire("ACTIONBAR_SLOT_CHANGED", 1); wait()
ns.C.keyElsewhere = {}; nagged(true); A[1] = nil; M.fire("ACTIONBAR_SLOT_CHANGED", 1); wait()
check("cast from your bar, and then it fell off: said", nagged())

-- 7. Action Bar 4, only for who has it on
login("MAGE", 30, MAGE)
GetActionBarToggles = function() return true, true, false end
local function has1(first, spell) for slot = first, first + 11 do if A[slot] == id[spell] then return true end end return false end
local function item(first) local n = 0; for slot = first, first + 11 do if type(A[slot]) == "table" and A[slot].item then n = n + 1 end end return n end
M.P.bag = BAG; M.fire("BAG_UPDATE_DELAYED"); wait(); wait(); coach("bar")
check("off: travel and supplies stand behind the buffs, and nobody is asked to turn it on", has1(49, "Conjure Water") and item(49) == 2 and barRow(25) == "" and not has("Action Bar 4"), barRow(49) .. said)
GetActionBarToggles = function() return true, true, true end
wait(); coach("bar")
check("on: what already has a button stays there", has1(49, "Conjure Water") and barRow(25) == "", barRow(25))
A[25], A[28] = 77002, { macro = "Mine" }; M.P.spells[77002] = { name = "My own", cost = 0 }; CreateMacro("Mine", "x", "/dance")
local behind = barRow(49)
coach("bar reset")
check("a reset gives them a bar of their own", not has1(49, "Conjure Water") and has1(49, "Frost Armor") and has1(25, "Conjure Water") and has1(25, "Slow Fall") and item(25) == 2 and item(49) == 0,
  barRow(49) .. " / " .. barRow(25))
check("...around what you had there", A[25] == 77002 and type(A[28]) == "table" and A[28].macro == "Mine", barRow(25))
local once = barRow(25)
coach("bar reset")
check("a second reset leaves it so", barRow(25) == once, barRow(25))
coach("bar undo")
check("undo: as it was", barRow(49) == behind and barRow(25) == "77002 - - Mine", barRow(49) .. " / " .. barRow(25))
coach("bar reset"); GetActionBarToggles = function() return true, true, false end
SetBinding("F9", "MULTIACTIONBAR3BUTTON3"); coach("bar")
check("Action Bar 4 switched off again: what stood there gets a button you can see", has1(49, "Slow Fall") and item(49) == 2, barRow(49) .. " / " .. barRow(25))
check("...but not a spell that still has a key there", A[27] == id["Conjure Water"] and not has1(49, "Conjure Water"), barRow(49) .. " / " .. barRow(25))
SetBinding("F9"); coach("bar undo")
GetActionBarToggles = function() end
check("a client that does not say whether it is on: as when it is off", #ns.C.barPlan(ns.C.lastState).bag == 0)
GetActionBarToggles = function() return true, true, true end
edit("MultiBarRight", "visibility", "Hidden")
check("hidden by Edit Mode: the same", #ns.C.barPlan(ns.C.lastState).bag == 0)
edit("MultiBarRight", "visibility", "Always")

-- Action Bar 4 full of your own buttons, as on Cedric's screen: the Hearthstone was on no bar after a reset
login("MAGE", 30, MAGE)
M.P.bag = BAG; M.fire("BAG_UPDATE_DELAYED"); wait(); wait()
local function fillFourth() for slot = 25, 36 do M.P.spells[77000 + slot] = { name = "Mine " .. slot, cost = 0 }; A[slot] = 77000 + slot end end
local function hearthAt() for slot = 1, 180 do if type(A[slot]) == "table" and A[slot].item == 6948 then return slot end end end
GetActionBarToggles = function() return true, true, true, false end
fillFourth(); coach("bar reset")
check("no room for travel, no Action Bar 5: beside the buffs", hearthAt() ~= nil and hearthAt() >= 49 and hearthAt() <= 60 and not has("Could not be placed"), said)
check("...your own stay", A[25] == 77025 and A[36] == 77036)
coach("bar reset")
check("...a second reset leaves it there", hearthAt() ~= nil and hearthAt() >= 49 and hearthAt() <= 60, hearthAt())
coach("bar undo")
check("...undo takes it away again", hearthAt() == nil, hearthAt())
GetActionBarToggles = function() return true, true, true, true end
A[38] = 77026; coach("bar reset")
check("Action Bar 5 is on: it goes there, around what is yours", hearthAt() == 37 and A[38] == 77026 and not has1(49, "Conjure Water"), barRow(37))
A[37] = nil; M.fire("ACTIONBAR_SLOT_CHANGED", 37); ns.C.journey = nil; wait(); wait()
ns.C.lastJourney = ns.C.lastJourney or {}
local told = false
for _, l in ipairs(ns.C.lastJourney.lines) do told = told or l.text == "Your Hearthstone is on no bar" end
check("it fell off: the journey list says so", told)
coach("bar")
check("...and /coach bar puts it back, not on the fight bar", hearthAt() == 37, hearthAt())
GetActionBarToggles = function() return true, true, true end

-- 8. The settings page says which spells go on which bar, and why
page = ns.Window.show("Action bars")
local function heads() local out = {} for i, row in ipairs(page.places) do out[i] = row.head.text end return table.concat(out, " | ") end
check("each bar and its job", heads() == "Your main bar: the fight | Action Bar 2: emergencies | Action Bar 3: buffs | Action Bar 4: travel and supplies", heads())
GetActionBarToggles = function() return false, true, false end
edit("MultiBarBottomRight", "visibility", "Hidden"); page:update()
check("...and whether you can see it", heads() == "Your main bar: the fight | Action Bar 2: emergencies (switched off) | Action Bar 3: buffs (hidden by Edit Mode) | Action Bar 4: travel and supplies (switched off)", heads())
edit("MultiBarBottomRight", "visibility", "Always")
ns.Window.close()

-- 9. An addon that draws the bars and hides the game's
login("MAGE", 30, MAGE, { bindings = { MULTIACTIONBAR1BUTTON1 = "R" } })
GetActionBarToggles = function() return false, false, false end
M.P.addons = { Bartender4 = true }
for _, name in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight" }) do M.gameFrames[name].shown = false end
for i = 1, 180 do M.gameFrame("BT4Button" .. i, "UIParent", { shown = i <= 24 or i >= 61 and i <= 72, attributes = { type = "action", action = i } }) end
M.gameFrames.BT4Button3.attributes.type = "macro"   -- the slot beside it is an old one then
coach("bar"); wait()
check("nothing is called switched off, and the bars are filled", not has("Turn on Action Bar") and not has("Options") and barRow(61) ~= "" and barRow(49) ~= "" and ns.C.barsMissing() == nil, said)
check("...one line asks whether you see them", has("Bartender4 draws your bars."), said)
check("its button for a slot gets the light", ns.API.barButton(61) == BT4Button61 and ns.API.barButton(1) == BT4Button1, tostring(ns.API.barButton(61)))
check("...not one that is hidden, or does something else", ns.API.barButton(49) == nil and ns.API.barButton(3) == nil)
M.gameFrames.BT4Button1.attributes.action, M.gameFrames.BT4Button2.attributes.action = 73, 1   -- its main bar shows another page
check("a button is looked at again before it is lit", ns.API.barButton(1) == nil)
M.advance(1.1)
check("...and the right one is found", ns.API.barButton(1) == BT4Button2 and ns.API.barButton(73) == BT4Button1)
T.target({ name = "Boar", level = 30, hostile = true, guid = "Creature-900" }); wait(1)
local lit = ns.BarGlow.button
check("on the ring's step", lit ~= nil and lit == ns.API.barButton(ns.BarGlow.slot), tostring(ns.BarGlow.slot))
T.target(nil)
coach("pages")
check("Shift+1 to 6 work there too: the names of the bindings are the game's", does("SHIFT-2") == "MULTIACTIONBAR1BUTTON2", does("SHIFT-2"))
page = ns.Window.show("Action bars"); page:update()
check("the settings page claims nothing either", not heads():find("switched off", 1, true), heads())
ns.Window.close()
ns.C.barsSeen = true; wait(2)
check("the game's bars are gone on purpose: no alarm", ns.C.barsGone == nil and (ns.C.barsLost or 0) == 0)
M.P.addons = { ElvUI = true }; M.advance(2)
for i = 1, 180 do M.gameFrames["BT4Button" .. i].shown = false end
for bar = 1, 15 do for i = 1, 12 do M.gameFrame(("ElvUI_Bar%dButton%d"):format(bar, i), "UIParent", { attributes = { type = "action", action = (bar - 1) * 12 + i } }) end end
check("ElvUI has other names", ns.API.barButton(62) == ElvUI_Bar6Button2)
M.gameFrames.MainActionBar.shown = true   -- its action bars are an option of its own, and off here
coach("bar")
check("ElvUI, but the game draws the bars: a bar that is off is called so", ns.C.barsMissing() ~= nil and has("Turn on Action Bar 2") and not has("ElvUI"), said)
M.P.addons = nil
for _, name in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight" }) do M.gameFrames[name].shown = true end

-- The game's interface for a controller hides these bars, without a /reload
login("MAGE", 30, MAGE, { bindings = { ACTIONBUTTON1 = "1" } })
coach("bar")
local function keyed() local n = 0; for _, key in pairs(ns.C.keys) do if key then n = n + 1 end end return n end
wait(2)
local spells = 0
for _ in pairs(ns.C.slots) do spells = spells + 1 end
local withKeys = keyed()
M.P.gamepad = true; M.gameFrames.MainActionBar.shown = false; M.P.bars = { false, false }
M.fire("INPUT_DEVICE_INTERFACE_TRANSITION", 1, 0); wait(); wait(2)
local slotsNow = 0
for _ in pairs(ns.C.slots) do slotsNow = slotsNow + 1 end
check("a controller: no alarm about the bars", ns.C.barsSeen == true and ns.C.barsGone == nil and (ns.C.barsLost or 0) == 0, ns.C.barsLost)
check("...no key of a hidden bar, and the buttons are still known", withKeys > 0 and keyed() == 0 and spells > 0 and slotsNow == spells, withKeys .. " " .. keyed())
check("...and nobody is asked to turn a bar on", ns.C.barsMissing() == nil)
coach("bar")
check("...a fill you ask for still works and names the bar that is off", has("Turn on Action Bar 2") and not has("hit a problem"), said)
coach("bar reset")
check("...and a reset says how to undo it", has("/coach bar undo") and not has("hit a problem"), said)
M.P.gamepad = nil; M.gameFrames.MainActionBar.shown = true; M.P.bars = nil
M.fire("INPUT_DEVICE_INTERFACE_TRANSITION", 0, 1); wait()
check("back to the keyboard: the keys are there again", keyed() == withKeys, keyed())

check("no errors", T.errors() == 0 and ns.C.lastError == nil, (ClassCoachDB.log and table.concat(ClassCoachDB.log, " || ") or "") .. tostring(ns.C.lastError))
