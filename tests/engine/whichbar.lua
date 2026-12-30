-- Which bar holds what, and can the player see it: a bar that is off, hidden or short, in the game's own words.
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
login("MAGE", 30, MAGE, { bag = BAG })
M.P.bag = BAG; M.fire("BAG_UPDATE_DELAYED"); wait(); wait()
GetActionBarToggles = function() return true, true end
edit("MultiBarBottomRight", "numButtonsShowable", 6); coach("bar")
check("six buttons: only those are filled", A[54] ~= nil and A[55] == nil, barRow(49))
A[58] = 99; coach("bar reset")
check("a reset does not touch a button you cannot see", A[58] == 99 and A[54] ~= nil and A[55] == nil, barRow(49))
check("...the rest is named, with where to get more buttons", has("Action Bar 3 shows 6 buttons. For more: Esc > Edit Mode, click the bar, # of Icons."), said)
edit("MultiBarBottomRight", "numButtonsShowable", 12); coach("bar undo")

-- 3. The main bar's page is only set when it is another one
local set = 0
local real = C_ActionBar.SetActionBarPage
C_ActionBar.SetActionBarPage = function(n) set = set + 1; return real(n) end
coach("pages")
check("page 1 already: the game's bar is not asked to change", set == 0, set)
M.P.page = 2; coach("pages")
check("on page 2: back to 1", set == 1 and M.P.page == 1, set)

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
-- the setup page asks for keys once the spells are there
M.P.bindings = {}; coach("bar"); wait()
local start = ns.Window.show("start")
check("the setup says that the emergencies have no keys", start.steps[1].line.text:find("The emergencies on Action Bar 2 have no keys yet.", 1, true) ~= nil
  and start.steps[1].line.text:find("Esc > Options > Keybindings > Quick Keybind Mode", 1, true) ~= nil, start.steps[1].line.text)
press(start.shift); start:update()
check("...and is content when they have", start.steps[1].line.text == "Your fight spells are on your bars.", start.steps[1].line.text)
-- your own set of bindings: noted with the character
SlashCmdList.CLASSCOACH("pages undo")
GetCurrentBindingSet = function() return 2 end
coach("pages")
check("bindings of this character only: noted there", ClassCoachCharDB.shiftTook ~= nil and ClassCoachDB.shiftTook == nil)
coach("pages undo")
GetCurrentBindingSet, SaveBindings = function() return 1 end, realSave
ns.Window.close()

check("no errors", T.errors() == 0 and ns.C.lastError == nil, (ClassCoachDB.log and table.concat(ClassCoachDB.log, " || ") or "") .. tostring(ns.C.lastError))
