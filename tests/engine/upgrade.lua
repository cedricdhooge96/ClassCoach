-- What a player of version 0.25 finds after the update: his choices kept, or told once that they are gone.
local T = ...
local M = T.M
local check, load, tick = T.check, T.frozen, T.tick

local ns
local function login(db, char)
  M.player({ class = "WARLOCK", className = "Warlock", level = 30, mana = 900, maxMana = 900,
    spells = { [686] = { name = "Shadow Bolt", cost = 25 }, [172] = { name = "Corruption", cost = 35 } }, book = { 686, 172 } })
  M.frames, M.timers, M.printed = {}, {}, {}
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
check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
