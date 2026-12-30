-- The smart key and the keyboard: it borrows a key and gives it back, and it is never a dead key.
local T = ...
local M = T.M
local check, load, tick = T.check, T.frozen, T.tick
local SMART = "CLICK ClassCoachSmartButton:LeftButton"

local function login(db, char, more)
  local p = { class = "WARLOCK", className = "Warlock", level = 13, mana = 300, maxMana = 300,
    spells = { [686] = { name = "Shadow Bolt", cost = 25 }, [172] = { name = "Corruption", cost = 35 }, [980] = { name = "Bane of Agony", cost = 25 },
      [5019] = { name = "Shoot", cost = 0 } },
    book = { 686, 172, 980, 5019 }, equipped = { [18] = 11287 }, actions = { [1] = 686, [2] = 172, [3] = 980 },
    bindings = { ACTIONBUTTON1 = "1", ACTIONBUTTON2 = "2", ACTIONBUTTON3 = "3", MOVEFORWARD = "W" } }
  for k, v in pairs(more or {}) do p[k] = v end
  M.player(p)
  M.frames, M.timers, _G.ClassCoachSmartButton = {}, {}, nil
  ClassCoachDB, ClassCoachCharDB = db, char or { welcomed = true }
  return load()
end
local function wait(ns, seconds) for _ = 1, seconds * 2 do M.advance(0.5); tick(ns) end end
local function does(key) return GetBindingAction(key) end
local function loaded(ns) return ns.Smart.button ~= nil and ns.Smart.button:GetAttribute("cc-text") ~= nil end

-- 1. Trying keys
local ns = login(); wait(ns, 3)
for _, key in ipairs({ "1", "2", "3" }) do SlashCmdList.CLASSCOACH("smart " .. key) end
check("1, 2 and then 3: only 3 is the smart key, the others press their buttons again",
  does("1") == "ACTIONBUTTON1" and does("2") == "ACTIONBUTTON2" and does("3") == SMART and ns.Smart.key() == "3", does("1") .. " " .. does("2") .. " " .. does("3"))
SlashCmdList.CLASSCOACH("smart 3")
check("the same key again: what it did before is still remembered", ClassCoachDB.smartKeyTook["3"] == "ACTIONBUTTON3")
M.printed = {}
SlashCmdList.CLASSCOACH("smart w")
check("the key you walk with is not taken, and it is said why", does("W") == "MOVEFORWARD" and does("3") == SMART
  and table.concat(M.printed, " "):find("cannot do without", 1, true) ~= nil, table.concat(M.printed, " "))
SlashCmdList.CLASSCOACH("smart F8"); SlashCmdList.CLASSCOACH("smart 3")
check("a key that did nothing does nothing again", does("F8") == "")
SetBinding("3", "JUMP"); SetBinding("4", SMART); SlashCmdList.CLASSCOACH("smart 5")
check("a key you gave something else to yourself stays yours", does("3") == "JUMP")
SlashCmdList.CLASSCOACH("smart 3"); check("which the smart key now does not take either", does("3") == "JUMP")
SetBinding("3", "ACTIONBUTTON3"); SlashCmdList.CLASSCOACH("smart 3"); wait(ns, 3)

-- 2. Switched off in a fight: given back when the fight is over
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
ClassCoachDB.smartKey = false; wait(ns, 3)
check("in a fight nothing can change", does("3") == SMART and ns.C.lastError == nil, ns.C.lastError)
M.printed = {}
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); wait(ns, 4)
check("switched off: the key is its button's again, and the smart button holds nothing", does("3") == "ACTIONBUTTON3" and not loaded(ns), does("3"))
check("and it is said once", select(2, table.concat(M.printed, " "):gsub("The smart key is off", "")) == 1, table.concat(M.printed, " "))
SlashCmdList.CLASSCOACH("smart 2"); wait(ns, 1)
check("picking a key switches it on again", ClassCoachDB.smartKey == true and does("2") == SMART and loaded(ns))

-- 3. A login finds the binding of before with the setting off
ns = login({ smartKey = false, smartKeyTook = { ["1"] = "ACTIONBUTTON1" } }, nil, { bindings = { [SMART] = "1" } }); wait(ns, 4)
check("at login too: no key is left on a button that is not there", does("1") == "ACTIONBUTTON1", does("1"))
-- ...a key taken by version 0.25, which did not write down what it took
M.printed = {}
ns = login({ smartKey = false }, nil, { bindings = { [SMART] = "1" } }); wait(ns, 4)
check("a number key of 0.25 is its button's again: the game's own use of it", does("1") == "ACTIONBUTTON1", does("1"))
M.printed = {}
ns = login({ smartKey = false }, nil, { bindings = { [SMART] = "F" } }); wait(ns, 8)
local told = table.concat(M.printed, " ")
check("another key is free, and the player hears that it does nothing", does("F") == "" and told:find("F does nothing now", 1, true) ~= nil and not told:find("works again", 1, true), told)
check("...once", select(2, told:gsub("The smart key is off", "")) == 1, told)
ns = login(nil, nil, { bindings = { [SMART] = "1", ACTIONBUTTON1 = "Q" } }); wait(ns, 3)
M.printed = {}; SlashCmdList.CLASSCOACH("smart 2"); told = table.concat(M.printed, " ")
check("button 1 has another key: 1 is not given to it, and that is said", does("1") == "" and does("Q") == "ACTIONBUTTON1" and told:find("1 does nothing now", 1, true) ~= nil, told)
local setKey = SetBinding
SetBinding = function() return false end
ns = login({ smartKey = false }, nil, { bindings = { [SMART] = "1" } }); M.printed = {}; wait(ns, 8)
check("a key the game does not let go of: no line at every look", not table.concat(M.printed, " "):find("smart key is off", 1, true), table.concat(M.printed, " "))
SetBinding = setKey
local set = GetCurrentBindingSet
GetCurrentBindingSet = function() return 2 end
ns = login(); wait(ns, 3); SlashCmdList.CLASSCOACH("smart 1")
check("keys of this character only are remembered with the character", ClassCoachCharDB.smartKeyTook["1"] == "ACTIONBUTTON1" and ClassCoachDB.smartKeyTook == nil)
ns = login({ smartKeyTook = { ["G"] = "TOGGLEBACKPACK" } }, nil, { bindings = { [SMART] = "G" } }); wait(ns, 3); SlashCmdList.CLASSCOACH("smart 1")
check("taken for the whole account, then the character got keys of its own: still remembered", does("G") == "TOGGLEBACKPACK", does("G"))
GetCurrentBindingSet = set

-- 4. A bound key always holds the plan
ns = login({ autoMacros = false }, nil, { bindings = { [SMART] = "1" } }); wait(ns, 5)
check("macros kept as they are: the smart key is loaded at login all the same", loaded(ns))
ns = login(); wait(ns, 5)
check("no smart key: no button is made", ns.Smart.button == nil)
SetBinding("1", SMART); M.fire("UPDATE_BINDINGS"); wait(ns, 5)
check("bound in the game's own menu: it is loaded without a login", loaded(ns))

-- 5. The plan changes while you pull: the key keeps its place until the fight is over
local D = T.duel
M.readable.mana = "rest"
ns = D.login("Archer"); M.P.bindings[SMART] = "7"; SlashCmdList.CLASSCOACH("smart"); wait(ns, 6)
local text = ns.Smart.button:GetAttribute("cc-text")
T.target(D.enemy()); D.look(ns, 1); D.start("Dart", 9); M.P.mana = 300; wait(ns, 8)
check("a long cast on its way, and less mana: the key does not start over", ns.Smart.button:GetAttribute("cc-text") == text)
M.advance(1); D.go("Dart"); M.P.mana = 300; wait(ns, 8)
check("...nor with an enemy you already cast at", ns.Smart.button:GetAttribute("cc-text") == text)
M.fire("SPELLS_CHANGED"); M.advance(3); wait(ns, 3)
check("...nor when your spells are read again", ns.Smart.button:GetAttribute("cc-text") == text)
T.target(nil); wait(ns, 6)
check("nobody targeted: now it follows", ns.Smart.button:GetAttribute("cc-text") ~= text)
M.readable.mana = nil

check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
