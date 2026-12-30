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

check("no errors", T.errors() == 0 and ns.C.lastError == nil, (ClassCoachDB.log and table.concat(ClassCoachDB.log, " || ") or "") .. tostring(ns.C.lastError))
