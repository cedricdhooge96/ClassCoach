-- The player's own buttons: a reset can always be undone, and filling never takes one.
local T = ...
local M = T.M
local check, load, tick, barRow = T.check, T.frozen, T.tick, T.barRow

local A   -- the buttons
local function wait(ns, seconds) for _ = 1, seconds * 2 do M.advance(0.5); tick(ns) end end
local function login(actions, more)
  local p = { class = "WARLOCK", className = "Warlock", level = 13, mana = 300, maxMana = 300,
    spells = { [686] = { name = "Shadow Bolt", cost = 25 }, [172] = { name = "Corruption", cost = 35 }, [980] = { name = "Bane of Agony", cost = 25 },
      [5782] = { name = "Fear", cost = 30 }, [687] = { name = "Demon Skin", cost = 50 }, [5019] = { name = "Shoot", cost = 0 } },
    book = { 686, 172, 980, 5782, 687, 5019 }, equipped = { [18] = 11287 }, actions = actions }
  M.player(p)
  for k, v in pairs(more or {}) do M.P[k] = v end
  M.frames, M.timers, M.macros, M.cursor = {}, {}, {}, nil
  A = M.P.actions
  ClassCoachDB, ClassCoachCharDB = nil, { welcomed = true }
end
local function start() local ns = load(); wait(ns, 3); return ns end
local said
local function coach(command) M.printed = {}; SlashCmdList.CLASSCOACH(command); said = table.concat(M.printed, " | ") end
local function own(name, body) CreateMacro(name, "INV_MISC_QUESTIONMARK", body or "/dance") end
local function macro(slot) return type(A[slot]) == "table" and A[slot].macro or nil end

-- 1. What cannot be put back now stays remembered
login({ [1] = { macro = "Mine" }, [2] = 99, [3] = 172 }); own("Mine")
M.P.spells[99] = { name = "Old Talent", cost = 1 }
local ns = start()
coach("bar reset"); wait(ns, 3)
M.P.spells[99] = nil; local mine = table.remove(M.macros, 1)
coach("bar undo")
check("a spell and a macro that are gone: counted as failed, not as put back", said:find("2 could not be put back now", 1, true) ~= nil and A[3] == 172, said)
check("...and still remembered, only those", ClassCoachCharDB.barBackup[1].slots[2].spell == 99 and ClassCoachCharDB.barBackup[1].slots[3] == nil)
M.P.spells[99] = { name = "Old Talent", cost = 1 }; table.insert(M.macros, mine)
coach("bar undo")
check("when you have them again, undo finishes", A[2] == 99 and macro(1) == "Mine" and ClassCoachCharDB.barBackup == nil, barRow(1))

-- 2. Two macros with one name
login({ [1] = { macro = " " }, [5] = { macro = " " }, [6] = { macro = "One" } }); own(" ", "/dance"); own(" ", "/wave"); own("One")
ns = start(); coach("bar reset")
check("of two macros with the same name the coach says undo cannot put them back", said:find("2 buttons held something undo cannot put back", 1, true) ~= nil, said)
coach("bar undo")
check("...and never puts the wrong one there; the other macro comes back", macro(1) ~= " " and macro(5) ~= " " and macro(6) == "One", barRow(1))

-- 3. The old command that overwrote can be undone too
login({ [1] = 5782, [2] = { macro = "Mine" } }); own("Mine")
ns = start(); coach("bar replace")
check("bar replace makes the coach's layout", macro(1) == "CC Pull", barRow(1))
coach("bar undo")
check("...and undo gives your buttons back", A[1] == 5782 and macro(2) == "Mine", barRow(1))

-- 4. A memory of version 0.25: from another level, so from another layout
login({ [51] = { macro = "CC Pull" }, [52] = { macro = "New one" }, [1] = 686, [2] = 687 }); own("Mount"); own("New one"); own("CC Pull")
ClassCoachCharDB = { welcomed = true, schema = 1, barBackup = { slots = { [51] = { macro = "Mount" }, [52] = false, [2] = { macro = "Mount" } } } }
ns = start()
coach("bar reset"); wait(ns, 3); coach("bar undo")
check("reset again in this version, then undo: your macro is back", macro(51) == "Mount" and macro(2) == "Mount", barRow(1) .. " / " .. barRow(49))
check("and so is one you placed after the old reset", macro(52) == "New one", barRow(49))

-- ...and the game may not know which talent set is on while the addon loads
login({ [1] = 686 }); own("Mount")
ClassCoachCharDB = { welcomed = true, schema = 1, barBackup = { slots = { [1] = { macro = "Mount" } } } }
local whichSet = C_SpecializationInfo.GetActiveSpecGroup
C_SpecializationInfo.GetActiveSpecGroup = function() end
ns = load(); C_SpecializationInfo.GetActiveSpecGroup = whichSet; M.P.talentSet = 2; wait(ns, 3)
coach("bar undo")
check("an undo in the second set finds the memory of 0.25", macro(1) == "Mount" and ClassCoachCharDB.barBackup == nil, said)

-- A second macro with the name of one of the coach's
login({ [1] = { macro = "Mine" } }); own("Mine"); own("CC Pull"); own("CC Pull")
ns = start(); coach("bar reset"); wait(ns, 3); coach("bar reset"); wait(ns, 3); coach("bar undo")
check("two resets, with two macros called CC Pull: your own button is still the one that comes back", macro(1) == "Mine", tostring(macro(1)))

-- 5. Two talent sets, in a game that gives each its own buttons
login({ [1] = 980, [2] = 172 }); ns = start()
coach("bar reset"); wait(ns, 3)
M.P.talentSet = 2; for k in pairs(A) do A[k] = nil end; A[1], A[8] = 5782, 687
M.fire("ACTIVE_TALENT_GROUP_CHANGED"); wait(ns, 3)
coach("bar undo")
check("in the other set undo changes nothing and says where to do it", barRow(1) == "5782 - - - - - - 687" and said:find("other talent set", 1, true) ~= nil, barRow(1) .. said)
coach("bar reset"); wait(ns, 3); coach("bar undo")
check("each set has its own undo", barRow(1) == "5782 - - - - - - 687", barRow(1))
M.P.talentSet = 1; for k in pairs(A) do A[k] = nil end
coach("bar undo")
check("and the first set still has its own", barRow(1) == "980 172", barRow(1))

-- 6. Filling takes no item of yours
local bandage = { id = 1251, count = 6, class = 0, sub = 7, name = "Linen Bandage", min = 1 }
login({}, { bag = { bandage } }); ns = start()
local at
for i, e in ipairs(ns.C.barPlan(ns.C.lastState).prep) do if e.item == 1251 then at = 48 + (e.index or i) end end
A[at] = { item = 5555 }; M.fire("ACTIONBAR_SLOT_CHANGED", at); wait(ns, 3)
coach("bar"); wait(ns, 3)
local function where(item) for slot, a in pairs(A) do if type(a) == "table" and a.item == item then return slot end end end
check("your used-up elixir stays, and the bandage goes to a free button", A[at].item == 5555 and where(1251) ~= nil and where(1251) ~= at, barRow(49))
local spot = where(1251)
M.P.bag = { { id = 3530, count = 6, class = 0, sub = 7, name = "Wool Bandage", min = 1 } }; M.fire("BAG_UPDATE_DELAYED"); wait(ns, 3)
coach("bar")
check("the coach's own bandage, used up, makes room for the next kind", A[spot].item == 3530 and where(1251) == nil, barRow(49))

-- 7. The automatic fill
login({ [7] = 5782 }); ns = start(); ClassCoachDB.autoBar = true
PickupAction(7); M.fire("SPELLS_CHANGED"); M.fire("BAG_UPDATE_DELAYED"); wait(ns, 4)
check("you are dragging a spell: it waits", M.cursor ~= nil and M.cursor.spell == 5782 and A[7] == nil and barRow(1) == "", barRow(1))
coach("bar"); local typed = said
coach("bar reset")
check("your own command says to put it down first", typed:find("on your mouse", 1, true) ~= nil and said == typed and M.cursor ~= nil, said)
PlaceAction(8); M.cursor = nil; wait(ns, 2)
check("put down: now it fills", A[8] == 5782 and barRow(1):find("980", 1, true) ~= nil, barRow(1))
login({ [5] = { macro = "CC Pull" }, [7] = 686, [8] = 172, [9] = 980, [10] = 5019, [61] = 5782, [49] = 687 }); own("CC Pull"); own("CC Wand"); A[11] = { macro = "CC Wand" }
ClassCoachDB = { autoBar = true, simplerSaid = true }
local before, real, late = barRow(1), GetActionInfo, false
GetActionInfo = function(slot) if late then return real(slot) end end
local unhooked = M.fire
M.fire = function(event, ...) if event == "PLAYER_ENTERING_WORLD" then late = true; local d = ClassCoachDB and M.addon; if d then d() end end return unhooked(event, ...) end
M.addon = function() M.advance(0.4); for _, f in ipairs(M.frames) do if f.scripts.OnUpdate and f.scripts.OnEvent then f.scripts.OnUpdate(f, 1) end end end
ns = start()
check("buttons the game did not tell while the addon loaded are not filled a second time", barRow(1) == before, barRow(1) .. " not " .. before)
M.fire, GetActionInfo, M.addon = unhooked, real, nil

-- 8. What the game drops on a button is what was asked for, or nothing
login({}); ns = start()
M.cursor = { item = 6948 }
check("a spell you do not have, while something else hangs on the mouse", ns.API.placeAction(5, { spell = 999999 }) == false and A[5] == nil, type(A[5]))

M.cursor = nil; M.P.spells[687687] = { name = "Shadow Bolt", cost = 30 }
local drop = PlaceAction
PlaceAction = function(slot) if M.cursor then M.cursor.spell = 687687 end drop(slot) end
check("the game puts your newest rank there instead: that is the same spell", ns.API.placeAction(5, { spell = 686 }) == true and A[5] == 687687, tostring(A[5]))
PlaceAction = drop; A[5], M.P.spells[687687] = nil, nil

-- 9. Something empties the bars again and again: the automatic fill gives up
ClassCoachDB.autoBar = true
local fills = 0
for _ = 1, 20 do
  for slot = 1, 72 do A[slot] = nil end
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(2.1); ns.C.barPending = true; T.tick(ns)
  if next(A) then fills = fills + 1 end
end
check("...after some tries, and it is findable", fills > 0 and fills <= 12 and ns.C.barPaused == true and table.concat(ClassCoachDB.log or {}, " "):find("filled too often", 1, true) ~= nil, fills)
ClassCoachDB.log, ClassCoachDB.autoBar = nil, false

-- 10. The game keeps 30 macros for a character
M.macros = {}
for i = 1, 29 do M.macros[i] = { name = "Mine " .. i, body = "x" } end
check("room for one more", ns.API.saveMacro("CC One", "/cast One") == "created" and #M.macros == 30)
check("then the list is full, and none of yours is touched", ns.API.saveMacro("CC Two", "/cast Two") == "full" and #M.macros == 30 and M.macros[1].name == "Mine 1", #M.macros)

check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
