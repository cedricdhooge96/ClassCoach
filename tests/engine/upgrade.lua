-- What a player of an older version finds after the update: his choices kept, or told once that they are gone.
local T = ...
local M = T.M
local check, load, tick = T.check, T.frozen, T.tick

local ns
local function login(db, char, bindings)
  M.player({ class = "WARLOCK", className = "Warlock", level = 30, mana = 900, maxMana = 900,
    spells = { [686] = { name = "Shadow Bolt", cost = 25 }, [172] = { name = "Corruption", cost = 35 } }, book = { 686, 172 }, bindings = bindings or {} })
  M.printed = {}
  ClassCoachDB, ClassCoachCharDB = db, char
  ns = load()
  for _ = 1, 16 do M.advance(0.5); tick(ns) end
  return table.concat(M.printed, " | ")
end

-- 1. The size of the journey list
login({ schema = 1, journeyScale = 0.6, scale = 1.6, showMana = false }, { schema = 1, journeyPos = { "TOPLEFT", "LEFT", 700, 300 } })
local list = ns.Journey.frame
local function near(a, b) return math.abs(a - b) < 0.01 end
check("the journey list keeps its own size and place", rawget(list, "scale") == 0.6 and rawget(ns.Panel.frame, "scale") == 1.6 and near(list.point[4], 700) and near(list.point[5], 300),
  tostring(rawget(list, "scale")))
login({ schema = 1, scale = 1.6 }, { schema = 1, focusPos = { "BOTTOMLEFT", "BOTTOMLEFT", 300, 200 } })
local ring = ns.Panel.frame.point
check("and the ring its place: the same middle, held by it", ring[1] == "CENTER" and ring[3] == "BOTTOMLEFT" and near(ring[4], 342) and near(ring[5], 242), ring[1] .. " " .. ring[4] .. " " .. ring[5])
login(ClassCoachDB, ClassCoachCharDB); ring = ns.Panel.frame.point
check("...also at the login after it", near(ring[4], 342) and near(ring[5], 242), ring[4])
login({ schema = 1 }, { schema = 1, focusPos = { 7, {}, "x" }, journeyPos = { "TOPLEFT" } })
check("a damaged place is dropped", ClassCoachCharDB.focusPos == nil and ClassCoachCharDB.journeyPos == nil)

-- 2. What is simpler now, said once
local said = login({ schema = 1, showMana = false, food = false }, { schema = 1 })
check("the update says that switches are gone", said:find("ClassCoach is simpler now", 1, true) ~= nil and said:find("/coach shows what you can still change", 1, true) ~= nil, said)
said = login(ClassCoachDB, ClassCoachCharDB)
check("only once", said == "", said)
said = login(nil, nil)
check("and not to a new player", not said:find("simpler", 1, true), said)

-- 3. A build kept by its number
said = login({ schema = 2 }, { schema = 1, build = 2 })
check("a number of the old list is not taken for one of the new", ClassCoachCharDB.build == "auto" and ns.C.talentState.how == "auto", tostring(ClassCoachCharDB.build))
check("and that is said", said:find("Your talent build is picked automatically again", 1, true) ~= nil, said)
login({ schema = 2 }, { schema = 1, build = "custom", buildLink = "x" })
check("a pasted link stays", ClassCoachCharDB.build == "custom" and ClassCoachCharDB.buildLink == "x")
SlashCmdList.CLASSCOACH("build 2")
local mine = ns.C.talentState.build
local builds = ns.C.buildsFor(ns.C.profile)
table.insert(builds, 1, table.remove(builds, 3))   -- the guide puts another build first
ns.C.refreshTalents()
check("the build you picked stays yours when the list changes", ns.C.talentState.build == mine and ns.C.talentState.how == "chosen" and builds[2] ~= mine, ns.C.talentState.build.name)
for i, b in ipairs(builds) do if b == mine then table.remove(builds, i) break end end
ns.C.refreshTalents()
check("when it is gone, the one that fits is picked", ns.C.talentState.how == "auto" and ns.C.talentState.build ~= mine)
check("a build without a link is known by its name", ns.Engine.pickBuild({ { name = "A", order = {} }, { name = "B", order = {} } }, nil, nil, "B").name == "B")

-- 4. The first login of the day: the game cannot name what is in your bags yet
local function bags(cold)
  M.P.level, M.P.coldItems = 13, cold
  M.P.bag = { { id = 858, count = 5, class = 0, sub = 1, name = "Lesser Healing Potion", min = 3 }, { id = 1179, count = 9, class = 0, sub = 5, use = "Drink", name = "Ice Cold Milk", min = 5 } }
end
local function journeyAfter(seconds) for _ = 1, seconds * 2 do M.advance(0.5); tick(ns) end return T.journey(ns) end
login({ schema = 2 }, { schema = 2, welcomed = true })
bags(true); M.fire("PLAYER_LEVEL_UP", 13); M.fire("BAG_UPDATE_DELAYED")
check("nothing is called missing while the bags cannot be read", not journeyAfter(6):find("No healing potion", 1, true), T.journey(ns))
M.P.coldItems = nil
journeyAfter(6)
local sup = ns.C.suppliesCache
check("a moment later they are read, without anything changing in them", sup.best.healingpotion ~= nil and sup.best.drink ~= nil and GetMacroIndexByName("CC Rest") == 0)
SlashCmdList.CLASSCOACH("macros"); check("so CC Rest can be made", GetMacroIndexByName("CC Rest") > 0)
local function rest() return GetMacroBody(GetMacroIndexByName("CC Rest")) end
bags(true); M.P.bag[2].id, M.P.bag[2].name = 1205, "Melon Juice"; M.fire("BAG_UPDATE_DELAYED"); journeyAfter(6)
check("another drink the game cannot name yet: CC Rest stays as it is", rest():find("item:1179", 1, true) ~= nil, rest())
M.P.coldItems = nil; journeyAfter(6)
check("...and follows by itself once it has a name", rest():find("item:1205", 1, true) ~= nil, rest())
bags(true); M.fire("BAG_UPDATE_DELAYED")
local reads, read = 0, ns.API.supplies
ns.API.supplies = function(...) reads = reads + 1; return read(...) end
local later = journeyAfter(120)
check("an item that never gets a name does not keep the addon reading", reads <= 16, reads)
check("...nor the list silent", later:find("No healing potion", 1, true) ~= nil, later)
M.fire("BAG_UPDATE_DELAYED"); later = journeyAfter(6)
check("other things in the bags: the reading starts again before anything is called missing", not later:find("No healing potion", 1, true), later)

-- 5. The smart key of before 1.1 held a key: the player gets it back
local SMART = "CLICK ClassCoachSmartButton:LeftButton"
local function does(key) return GetBindingAction(key) end
local function count(text, what) return select(2, text:gsub(what, "")) end
local saves, save = {}, SaveBindings
SaveBindings = function(set) saves[#saves + 1] = set end
said = login({ schema = 2, smartKey = true, smartKeyTook = { ["3"] = "ACTIONBUTTON3" } }, nil, { [SMART] = "3", ACTIONBUTTON1 = "1" })
check("the key does again what it did before, and that is kept", does("3") == "ACTIONBUTTON3" and does("1") == "ACTIONBUTTON1" and #saves == 1, does("3") .. " " .. #saves)
check("it is said once", count(said, "The smart key is gone") == 1 and said:find("What 3 did before works again.", 1, true) ~= nil, said)
check("the setting is gone too", ClassCoachDB.smartKey == nil and ClassCoachDB.log == nil, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
SetBinding("3", "JUMP")
said = login(ClassCoachDB, ClassCoachCharDB, { JUMP = "3" })
check("the next login changes nothing: what you gave the key since stays", does("3") == "JUMP" and #saves == 1 and said == "", said)
said = login({ schema = 2, smartKeyTook = { F8 = false, G = "TOGGLEBACKPACK" } }, nil, { [SMART] = "F8" })
check("a key that did nothing does nothing again, and the player hears why it stopped", does("F8") == ""
  and said:find("F8 did nothing before, so that key is free now.", 1, true) ~= nil, said)
said = login({ schema = 2 }, nil, { [SMART] = "F8", ["CLICK ClassCoachSmartButton:RightButton"] = "F9" })
check("two keys that nobody wrote down", said:find("F8 and F9 do nothing now: what they did", 1, true) ~= nil, said)
login({ schema = 2 }, nil, { [SMART] = "1" })
check("a number key of 0.25, which wrote nothing down: the game's own use of it", does("1") == "ACTIONBUTTON1", does("1"))
login({ schema = 2 }, nil, { ["CLICK ClassCoachSmartButton:RightButton"] = "2" })
check("...also a key of the first versions, on the button's other click", does("2") == "ACTIONBUTTON2", does("2"))
said = login({ schema = 2 }, nil, { [SMART] = "1", ACTIONBUTTON1 = "Q" })
check("button 1 has another key: 1 is free, and the player hears it", does("1") == "" and does("Q") == "ACTIONBUTTON1" and said:find("1 does nothing now", 1, true) ~= nil, said)
local list = GetBindingKey
GetBindingKey = function(action) if action ~= SMART then return list(action) end end
said = login({ schema = 2, smartKeyTook = { ["SHIFT-F"] = "ACTIONBUTTON4" } }, nil, { [SMART] = "SHIFT-F" })
check("a client that no longer lists the keys of a button that is gone", does("SHIFT-F") == "ACTIONBUTTON4", does("SHIFT-F"))
check("the key is named as a player says it", said:find("What Shift+F did", 1, true) ~= nil, said)
GetBindingKey = list

-- a character with keys of its own started with a copy of the account's
local set = GetCurrentBindingSet
GetCurrentBindingSet = function() return 2 end
saves = {}
login({ schema = 3, smartKeyTook = { G = "TOGGLEBACKPACK", H = "JUMP" } }, { schema = 3, smartKeyTook = { H = "TOGGLEWORLDMAP" } }, { [SMART] = "G" })
check("the account knows what the key did, the character's own bindings are saved", does("G") == "TOGGLEBACKPACK" and saves[1] == 2, does("G"))
login(ClassCoachDB, ClassCoachCharDB, { [SMART] = "H" })
check("what the character wrote down goes first", does("H") == "TOGGLEWORLDMAP", does("H"))
GetCurrentBindingSet = set
login({ schema = 3, smartKeyTook = { G = "TOGGLEBACKPACK" } }, { schema = 3, smartKeyTook = { G = "TOGGLEWORLDMAP" } }, { [SMART] = "G" })
check("back on the account's bindings: an old note of the character does not go over the account's", does("G") == "TOGGLEBACKPACK", does("G"))

-- 6. What was a setting of the journey list before 1.4
M.P.professions = {}
local function lists() M.P.professions = {}; ns.C.journey = nil; M.advance(1); tick(ns); return T.journey(ns) end
login({ schema = 3, remindSecondary = false }, { schema = 3, professionA = "Alchemy", professionB = "auto" })
local text = lists()
check("the professions you did not want suggested stay away", not text:find("Also learn", 1, true) and #ns.C.lastJourney.away == 1, text)
check("the profession you picked is still the one suggested", text:find("Learn Alchemy and Tailoring", 1, true) ~= nil, text)
check("...and /coach professions agrees", ns.Engine.professionReport({}, "Warlock", ns.C.journeyOptions())[2]:find("Alchemy and Tailoring. Your own choice", 1, true) ~= nil)
ns.Options.set(ClassCoachDB, ClassCoachCharDB, "professionGoal", "gold")
check("a new goal takes its place: there is no other way to change it now", lists():find("Learn Mining and Skinning", 1, true) ~= nil, lists())
login(ClassCoachDB, nil)
check("another character of the same player: the setting was for all of them", not lists():find("Also learn", 1, true), lists())
ns.Journey.frame.more.scripts.OnClick(ns.Journey.frame.more, "RightButton")
login(ClassCoachDB, ClassCoachCharDB)
check("brought back is brought back, also at the next login", lists():find("Also learn First Aid", 1, true) ~= nil, lists())
login({ schema = 3, remindSecondary = true }, { schema = 3 })
check("who never touched them sees what he saw", lists():find("Also learn First Aid", 1, true) ~= nil and lists():find("Learn Tailoring and Enchanting", 1, true) ~= nil, lists())
-- 1.2 and 1.3 kept what you put away in another place
login({ schema = 4, remindSecondary = false }, { schema = 4, quiet = { ["rank:Shadow Bolt"] = true, ["macro:CC Pull"] = true, selfcast = true, mouseover = true } })
local put, n = ClassCoachCharDB.putAway, 0
for _ in pairs(put) do n = n + 1 end
check("what 1.3 put away stays away, next to the old setting", put["rank Shadow Bolt"] and put["macro CC Pull"] and put["cast self"] and put["cast mouseover"] and put.free and n == 5 and ClassCoachCharDB.quiet == nil, n)
login({ schema = 4 }, { schema = 4, quiet = "x" })
check("a damaged list of 1.3 is dropped", next(ClassCoachCharDB.putAway) == nil and ClassCoachCharDB.quiet == nil)
for _, key in ipairs({ "professionA", "professionB", "remindSecondary" }) do check(key .. " is no setting any more", ns.Options.find(key) == nil) end

-- 7. What went in 1.6
local function cue(old, sound) login({ schema = 3, cue = old, cueSound = sound }, { schema = 3 }); return ClassCoachDB.cue end
check("the pulse and its sound are one setting: off stays off", cue(false, "click") == "off")
check("...a pulse without a sound", cue(true, "off") == "pulse")
check("...and with one, whichever it was", cue(true, "click") == "sound" and cue(true, "ready") == "sound" and cue(nil, nil) == "sound")
said = login({ schema = 3, ownFonts = true, autoMacros = false, journeyInCombat = false, cue = true, cueSound = "off" }, { schema = 3 })
for _, key in ipairs({ "ownFonts", "journeyInCombat", "cueSound" }) do
  check(key .. " leaves nothing behind", ClassCoachDB[key] == nil and ns.Options.find(key) == nil)
end
check("...and no trouble", said == "" and T.errors() == 0, said)
said = login(ClassCoachDB, ClassCoachCharDB)
check("the next login changes nothing", ClassCoachDB.cue == "pulse" and said == "", said)
-- "Keep my CC macros up to date" went: a text of the player's own is safe without it (tests/engine/macros.lua)
local function macroAfter(auto)
  login({ schema = 3, autoMacros = auto }, { schema = 3 })
  SlashCmdList.CLASSCOACH("macros")
  local at = GetMacroIndexByName("CC Pull"); EditMacro(at, "CC Pull", nil, "/cast My own")
  ns = load()   -- the next login: the game keeps the macros
  for _ = 1, 4 do M.advance(0.5); tick(ns) end
  M.fire("BAG_UPDATE_DELAYED")
  for _ = 1, 4 do M.advance(0.5); tick(ns) end
  return GetMacroBody(GetMacroIndexByName("CC Pull"))
end
check("macros he kept for himself are not written over", macroAfter(false) == "/cast My own", macroAfter(false))
check("...nor those of who never touched the switch", macroAfter(true) == "/cast My own", macroAfter(true))
check("...and the switch itself is gone", ns.Options.find("autoMacros") == nil)
macroAfter(true)
check("on was what everybody has now: nothing is kept of it", ClassCoachDB.autoMacros == nil)
check("22 settings are left", #ns.Options.keys() == 22, #ns.Options.keys())

-- never in a fight, and not again and again when the game refuses
local db = { schema = 3, smartKeyTook = { ["3"] = "ACTIONBUTTON3" } }
login(db, nil, {}); M.P.bindings[SMART] = "3"; saves, M.printed = {}, {}
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); M.fire("UPDATE_BINDINGS")
for _ = 1, 10 do M.advance(0.5); tick(ns) end
check("in a fight no key changes", does("3") == SMART and #saves == 0)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED")
for _ = 1, 10 do M.advance(0.5); tick(ns) end
check("after it, it does", does("3") == "ACTIONBUTTON3" and #saves == 1, does("3"))
local bind = SetBinding
SetBinding = function() return false end
said = login(db, nil, { [SMART] = "3" })
check("a key the game does not let go of: nothing is claimed, nothing is saved", not said:find("smart key", 1, true) and #saves == 1, said)
SetBinding, SaveBindings = bind, save
check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
