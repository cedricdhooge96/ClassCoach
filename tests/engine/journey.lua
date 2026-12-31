-- The journey list: where to be at every level for both sides and every race, the order
-- of the lines, camping, professions by side, and the panel that shows it.
local T = ...
local M = T.M
local check, load, tick, errors = T.check, T.frozen, T.tick, T.errors

M.player({ class = "WARLOCK", className = "Warlock", level = 15, mana = 300, maxMana = 300,
  spells = { [686] = { name = "Shadow Bolt", cost = 25 } }, book = { 686 } })
local ns = load()
local E, data = ns.Engine, ns.JourneyData

-- One journey for a made-up class and moment. o: level, faction, class, race, and any field of s.journey.
local BARE = { spells = {}, checklist = {}, trainer = {}, milestones = {}, talents = {} }
local function journey(o)
  local options = { data = data, professionData = ns.ProfessionData, professionPicks = ns.ProfessionPicks, class = o.class or "MAGE",
    faction = o.faction or "Alliance", goal = "gear" }
  local s = E.newState({ level = o.level or 15, faction = options.faction, spells = {}, keys = {}, buffs = o.buffs or {}, usesMana = true,
    check = {}, journey = o })
  return E.journey(o.profile or BARE, s, options)
end
local function line(j, text)
  for i, l in ipairs(j.lines) do if l.text:find(text, 1, true) then return l, i <= j.shown end end
end
local function where(o) local l = journey(o).lines[1]; return l and l.kind == "where" and l or { text = "", hint = "" } end

-- 0. "Should I fight this?"
local function threat(inGroup) return E.threat({ level = 15, inGroup = inGroup, target = { exists = true, hostile = true, level = 15, elite = true } }, BARE) end
check("an elite is not for you alone", threat(false) ~= nil and threat(false).text == "Elite enemy")
check("with a group it is what you came for", threat(true) == nil, threat(true) and threat(true).text)

-- 1. Where to quest: one row for each level, on both sides
for _, faction in ipairs({ "Alliance", "Horde" }) do
  for level = 10, 59 do
    local fits = 0
    for _, row in ipairs(data.zones[faction]) do if level >= row[1] and level <= row[2] then fits = fits + 1 end end
    if fits ~= (level < 18 and 0 or 1) then   -- below 18 it goes by race
      check(faction .. " level " .. level .. ": one row says where to quest", false, fits) end
  end
  for level = 1, 60 do
    local w = where({ level = level, faction = faction })
    if not w.text:find(level == 60 and "^At 60: %S" or "^Quest in: %S") then check(faction .. " level " .. level .. " says where to be", false, w.text) end
    if (level >= 13) ~= (w.hint:find("With a group: ", 1, true) ~= nil) then check(faction .. " level " .. level .. ": a dungeon from 13 on", false, w.hint) end
  end
end
local function zone(level, faction, race) return (where({ level = level, faction = faction, race = race }).text:gsub("^Quest in: ", "")) end
for race, to in pairs({ Human = "Westfall", Dwarf = "Loch Modan", Gnome = "Loch Modan", NightElf = "Darkshore", Skyborne = "Westfall" }) do
  check(race .. " goes on in " .. to, zone(13, "Alliance", race) == to and zone(17, "Alliance", race) == to, zone(13, "Alliance", race))
end
for race, to in pairs({ Orc = "The Barrens", Troll = "The Barrens", Tauren = "The Barrens", Scourge = "Silverpine Forest", Skyborne = "The Barrens" }) do
  check(race .. " of the Horde goes on in " .. to, zone(13, "Horde", race) == to and zone(17, "Horde", race) == to, zone(13, "Horde", race))
end
check("a race the game does not name: the zone of its side", zone(10) == "Westfall" and zone(10, "Horde") == "The Barrens", zone(10))
check("the others leave their first zone at 10, a Skyborne at 13", zone(10, "Horde", "Orc") == "The Barrens" and zone(12, "Horde", "Skyborne") == "Zephras Isle"
  and where({ level = 12, race = "Skyborne" }).hint:find("Stay here until about level 13.", 1, true) ~= nil, zone(12, "Horde", "Skyborne"))
check("no zone with hardly any quests: 46 is not Searing Gorge, 49 not The Hinterlands, 32 not Arathi", zone(46) == "Tanaris or Feralas"
  and zone(49) == "Tanaris or Searing Gorge" and zone(32) == "Wetlands or Stranglethorn Vale" and zone(32, "Horde") == "Thousand Needles or Desolace", zone(46))
check("it says when to leave a zone, and not at 60", where({ level = 30 }).hint:find("Move on when most quests in your log are green or grey", 1, true) ~= nil
  and not where({ level = 60 }).hint:find("Move on", 1, true), where({ level = 30 }).hint)


-- What matters now, in sight under "Quest in", at every level of every class
local function why(level, class, o) o = o or {}; o.level, o.class = level, class; return where(o).why or "" end
for class in pairs(ns.ProfessionPicks.byClass) do
  for level = 1, 60 do
    local now = why(level, class)
    if now == "" or #now > 85 then check(class .. " " .. level .. ": two short lines on what matters now", false, #now .. ": " .. now) end
  end
end
check("before 40 a Warrior saves for riding; a Warlock and a Paladin get it from a quest", why(35, "WARRIOR"):find("Save your gold now", 1, true) ~= nil
  and why(35, "WARLOCK"):find("two zones", 1, true) ~= nil and why(35, "PALADIN"):find("two zones", 1, true) ~= nil, why(35, "WARLOCK"))
check("from 40 the mount first, until you can ride", why(43, "MAGE", { riding = false }):find("Your mount comes first", 1, true) ~= nil
  and why(43, "MAGE", { riding = true }):find("Riverglades", 1, true) ~= nil and why(43, "MAGE"):find("Riverglades", 1, true) ~= nil, why(43, "MAGE"))
-- 60: a list of its own
local function top(putAway, o)
  o = o or {}
  local s = E.newState({ level = 60, faction = "Horde", spells = {}, keys = {}, buffs = {}, check = {}, journey = o })
  return E.journey(o.profile or BARE, s, { data = data, professionData = ns.ProfessionData, professionPicks = ns.ProfessionPicks, class = "WARRIOR", faction = "Horde", goal = "gear", putAway = putAway })
end
local off, order = {}, {}
local poor = { twoSets = false, fastRiding = false }
for i = 1, #data.at60 do
  local l = top(off, poor).lines[1]
  order[i] = l.text
  check("at 60, " .. l.text .. ": in two short lines", l.kind == "where" and #l.why <= 85 and #top(off, poor).away == i - 1, #l.why)
  off[l.key] = true
end
check("at 60: each one you put away gives its place to the next", order[1] == "At 60: the quests of Mount Hyjal" and order[2] == "At 60: the Drakefire Amulet"
  and order[3] == "At 60: a second set of talents" and order[5] == "At 60: save for the fast mount" and order[6] == "At 60: the raid Barrow Deeps", table.concat(order, " | "))
check("...until nothing is left", top(off).lines[1].kind ~= "where" and #top(off).away == 4)
check("the mount and the talents: gone when you have them, or when the game does not say", #top({ ["at 60 hyjal"] = true, ["at 60 amulet"] = true }, { twoSets = true }).away == 2
  and top({ ["at 60 hyjal"] = true, ["at 60 amulet"] = true }, { twoSets = true }).lines[1].text == "At 60: dungeons, for better gear")
check("the amulet says where your side starts", top({ ["at 60 hyjal"] = true }).lines[1].hint:find("Goretooth", 1, true) ~= nil)
off["at 60 amulet"] = nil
check("the amulet is done when you carry it", top(off).lines[1].text == "At 60: the Drakefire Amulet"
  and top(off, { hasItem = function(name) return name == "Drakefire Amulet" end }).lines[1].kind ~= "where")
check("its tooltip: how to go on, the dungeons and what comes back every week", top({}).lines[1].hint:find("^Done, or not for you%?") ~= nil
  and top({}).lines[1].hint:find("Scholomance", 1, true) ~= nil and top({}).lines[1].hint:find("Every week", 1, true) ~= nil, top({}).lines[1].hint)
local function everything(j) local out = {}; for _, l in ipairs(j.lines) do out[#out + 1] = l.text .. " " .. (l.why or "") .. " " .. (l.hint or "") end return table.concat(out, "\n") end
local bare60 = { xp = { cur = 0, max = 100, rested = 0 }, professions = {}, hasItem = function() return true end, atVendor = true,
  supplies = { food = 0, drink = 0, best = {} } }
check("nothing at 60 speaks of XP or of leveling", not everything(top({}, bare60)):find("XP", 1, true) and not everything(top({}, bare60)):find("level[ie]", 1), everything(top({}, bare60)))
check("...and an enemy is not grey for it", E.threat({ level = 60, target = { exists = true, hostile = true, level = 20, grey = true } }, BARE) == nil
  and E.threat({ level = 59, target = { exists = true, hostile = true, level = 20, grey = true } }, BARE) ~= nil)
check("at 59 the food still counts", line(journey({ level = 59 }), "No food buff") ~= nil and line(journey({ level = 60 }), "No food buff") == nil)
local last = { spells = {}, checklist = {}, trainer = {}, milestones = { { level = 60, text = "The best water", hint = "x" } } }
local water = line(top({}, { profile = last }), "The best water")
check("a milestone of 60 that nobody can see done stays until you put it away", water ~= nil and line(top({ [water.key] = true }, { profile = last }), "The best water") == nil)
for race, zone in pairs({ Human = "Elwynn Forest", Dwarf = "Dun Morogh", Gnome = "Dun Morogh", NightElf = "Teldrassil", Orc = "Durotar", Troll = "Durotar",
  Tauren = "Mulgore", Scourge = "Tirisfal Glades", Skyborne = "Zephras Isle" }) do
  check(race .. " starts in " .. zone, where({ level = 4, race = race }).text == "Quest in: " .. zone, where({ level = 4, race = race }).text)
end
check("a race the game does not name: still a line", where({ level = 4 }).text == "Quest in: your starting zone")
check("no side known: no zone, and no error", journey({ level = 30, faction = "Neutral" }).lines[1].kind ~= "where")

-- 2. The dungeon named is the last one you are high enough for, not one you outgrew
local function dungeon(level, faction) return where({ level = level, faction = faction }).hint:match("With a group: (.-%))%.") or "" end
check("level 51 is not Uldaman any more", dungeon(51) == "Sunken Temple (Swamp of Sorrows)", dungeon(51))
check("level 60 is not the Sunken Temple", dungeon(60):find("Scholomance", 1, true) ~= nil and not dungeon(60):find("Sunken", 1, true), dungeon(60))
check("two that start together are both named", dungeon(41) == "Krol'dok Stronghold (Riverglades) or Uldaman (Badlands)", dungeon(41))
check("Ruins of Lordaeron is for the Horde: few guides send Alliance there", dungeon(16, "Horde") == "Ruins of Lordaeron (Tirisfal Glades)"
  and dungeon(16) == "Hall of Thanes (Ironforge)" and not where({ level = 16 }).hint:find("Lordaeron", 1, true), dungeon(16))
check("what else is in range comes after it", where({ level = 25, faction = "Horde" }).hint:find("Also in range: Shadowfang Keep", 1, true) ~= nil,
  where({ level = 25, faction = "Horde" }).hint)
check("...three at most", select(2, where({ level = 47 }).hint:match("Also in range: (.-)%.\n?"):gsub("%(", "")) <= 3, where({ level = 47 }).hint)

-- what has to be done before you can go in
check("City of Dalaran: the quest that opens it, by side", where({ level = 32 }).hint:find("City of Dalaran: first do An Alarming Request in Southshore.", 1, true) ~= nil
  and where({ level = 32, faction = "Horde" }).hint:find("City of Dalaran: first see Magus Wordeen Voidglare in Tarren Mill.", 1, true) ~= nil, where({ level = 32 }).hint)
check("Ruins of Lordaeron: its quests turn grey", where({ level = 16, faction = "Horde" }).hint:find("Ruins of Lordaeron: start its quests in Undercity and Silverpine Forest soon", 1, true) ~= nil)
check("Dire Maul from 56, the east side first", dungeon(56) == "Dire Maul, first the east side (Feralas)" and not where({ level = 55 }).hint:find("Dire Maul", 1, true), dungeon(56))
check("the Hearthstone, when there is something to walk back to: at 10 and 11", line(journey({ level = 10 }), "Set your Hearthstone").kind == "info"
  and line(journey({ level = 11 }), "Set your Hearthstone") ~= nil and line(journey({ level = 12 }), "Set your Hearthstone") == nil)

-- 3. Mount and Dual Specialization are two lines, and a class that gets its mount from a quest sees its own
local steed = { spells = {}, checklist = {}, trainer = {}, milestones = { { level = 40, text = "Felsteed quest" } } }
local at40 = journey({ level = 40, class = "WARLOCK", profile = steed })
check("a Warlock at 40: the class quest and Dual Specialization, no mount to save for", line(at40, "Felsteed quest") and line(at40, "Dual Specialization")
  and not line(at40, "first mount"))
at40 = journey({ level = 40, class = "WARRIOR" })
check("a Warrior at 40: a mount and Dual Specialization", line(at40, "Your first mount") and line(at40, "Dual Specialization"))
-- most can pay for the mount at 42 to 45: the two lines stay until they are done
local function at(level, o) o.level, o.class = level, "WARRIOR"; return journey(o) end
local poor = at(44, { riding = false, twoSets = false })
check("at 44 without a mount: both are still there, the mount first", line(poor, "Your first mount") and line(poor, "Dual Specialization").hint:find("Get your mount first.", 1, true) ~= nil)
local rider = at(41, { riding = true, twoSets = false })
check("you can ride: only the second set of talents is left", line(rider, "first mount") == nil and line(rider, "Dual Specialization") ~= nil and not line(rider, "Dual Specialization").hint:find("mount", 1, true))
check("both done: nothing to say", line(at(41, { riding = true, twoSets = true }), "Dual Specialization") == nil)
check("the game does not say: two levels, as a line that cannot be checked", line(at(41, {}), "Your first mount") and line(at(41, {}), "Dual Specialization")
  and line(at(42, {}), "Your first mount") == nil and line(at(42, {}), "Dual Specialization") == nil)
local spellKnown, sets = C_SpellBook.IsSpellKnown, GetNumSpecGroups
check("what the game answers: not yet, yes, and the other spell of that name", ns.API.riding() == false and ns.API.twoTalentSets() == false)
C_SpellBook.IsSpellKnown = function(id) return id == 33389 end
GetNumSpecGroups = function() return 2 end
check("...", ns.API.riding() == true and ns.API.twoTalentSets() == true)
C_SpellBook.IsSpellKnown, GetNumSpecGroups = function() end, function() end
check("...nothing: unknown, not \"no\"", ns.API.riding() == nil and ns.API.twoTalentSets() == nil)
C_SpellBook.IsSpellKnown, GetNumSpecGroups = spellKnown, sets
local function bag(faction) return line(journey({ level = 14, faction = faction }), "Cozy Sleeping Bag").hint end
check("the sleeping bag starts at the Burned-Out Remains for both sides", bag("Alliance"):find("Burned-Out Remains, a farm in Westfall (37, 50)", 1, true) ~= nil
  and bag("Horde"):find("Burned-Out Remains, south of Camp Taurajo in The Barrens (46, 74)", 1, true) ~= nil, bag("Alliance"))

local before = journey({ level = 35, class = "WARLOCK", profile = steed })
check("before 40 the class quest is not hidden behind the shared milestone", line(before, "At level 40: Felsteed quest") and line(before, "At level 40: Dual Specialization"))

-- 4. Few lines, the useful ones first, and nothing lost
local supplies = { food = 0, drink = 0, best = {} }
local busy = { level = 22, talentPoints = 1, durability = 10, freeSlots = 1, supplies = supplies, xp = { cur = 1, max = 100, rested = 0 },
  professions = { { name = "Tailoring", skill = 62, max = 75, primary = true }, { name = "Enchanting", skill = 74, max = 75, primary = true } } }
local j = journey(busy)
local kinds = {}
for i = 1, j.shown do kinds[i] = j.lines[i].kind end
check("five lines: where to be, three to do now, one coming up", table.concat(kinds, " ") == "where do do do info", table.concat(kinds, " "))
check("what is quick and helps most comes first", j.lines[2].text == "1 talent point to spend" and j.lines[3].text == "Gear at 10% durability", j.lines[2].text .. " | " .. j.lines[3].text)
check("the others wait behind them: 'Also learn' last, and none is dropped", #j.lines > 10 and j.lines[#j.lines].text:find("^Also learn") ~= nil and line(j, "Out of food") ~= nil, #j.lines)
local finished = {}
for name, guide in pairs(ns.ProfessionData) do finished[#finished + 1] = { name = name, skill = 300, max = 300, primary = not guide.secondary } end
j = journey({ level = 60, durability = 10, freeSlots = 0, supplies = { food = 0, drink = 0, best = { healingpotion = {}, manapotion = {}, bandage = {} } }, talentPoints = 2,
  professions = finished, buffs = { ["Camp Benefits"] = true } })
check("nothing coming up: the free row goes to one more thing to do", j.shown == 5 and j.lines[5].kind == "do", j.shown)
j = journey({ level = 15, xp = { cur = 1, max = 100, rested = 0 } })
check("no rested XP cannot be repaired on the spot", line(j, "No rested XP").kind == "info")
local function tent(name) return name == "Camp Tent" end
j = journey({ level = 15, xp = { cur = 1, max = 100, rested = 0 }, hasItem = tent })
check("...except with a Camp Tent in your bags", line(j, "No rested XP").kind == "do" and line(j, "No rested XP").hint:find("Camp Tent", 1, true) ~= nil)
local many = { spells = { A = { learn = 1 }, B = { learn = 1 }, C = { learn = 1 }, D = { learn = 1 } }, checklist = {}, trainer = {}, milestones = {}, talents = {} }
local s = E.newState({ level = 9, spells = {}, bookReady = true, journey = {} })
local trainLine = E.journey(many, s, {}).lines[1]
check("many spells to train: one short line, all of them in the tooltip", trainLine.text == "Not trained: A and 3 more"
  and trainLine.hint == "Your class trainer can teach you now: A, B, C and D.", trainLine.text .. " / " .. trainLine.hint)

-- 5. A healing potion: which one your First Aid makes
local function potion(skill)
  local l = line(journey({ level = 12, supplies = { food = 9, drink = 9, best = {} }, professions = skill and { { name = "First Aid", skill = skill, max = 300 } } or {} }), "No healing potion")
  return l and l.hint or ""
end
check("First Aid 1 makes the Minor one, 55 the Lesser, 110 the next", potion(1):find("make Minor Healing Potion", 1, true) and potion(54):find("make Minor Healing Potion", 1, true)
  and potion(55):find("make Lesser Healing Potion", 1, true) and potion(110):find("make Healing Potion", 1, true), potion(55))
check("without First Aid: learn it or buy", potion():find("Learn First Aid to make them, or buy", 1, true) ~= nil, potion())

-- 6. Camping: one line, when it helps
local function camp(class, professions, o)
  local list = {}
  for name, skill in pairs(professions) do list[#list + 1] = { name = name, skill = skill, max = 75 } end
  o = o or {}
  o.class, o.professions = class, list
  local l = line(journey(o), "Camp: ")
  return l and l.text .. " / " .. l.hint or ""
end
check("Cooking and First Aid at 20: camp for more health", camp("MAGE", { Cooking = 1, ["First Aid"] = 20 }):find("Camp: more health for an hour / Make a Basic Campfire Kit with Cooking and the First Aid Kit with First Aid", 1, true) ~= nil,
  camp("MAGE", { Cooking = 1, ["First Aid"] = 20 }))
check("the fire alone gives nothing", camp("MAGE", { Cooking = 60, ["First Aid"] = 19 }) == "" and camp("MAGE", { ["First Aid"] = 60 }) == "")
check("not what your own class buff gives", camp("PRIEST", { Cooking = 1, ["First Aid"] = 20 }) == "" and camp("MAGE", { Cooking = 1, Herbalism = 20 }) == ""
  and camp("WARLOCK", { Cooking = 1, Herbalism = 20 }):find("Incense Candle", 1, true) ~= nil)
check("not what does nothing for your class", camp("WARLOCK", { Cooking = 1, Mining = 20 }) == "" and camp("ROGUE", { Cooking = 1, Alchemy = 20 }) == ""
  and camp("ROGUE", { Cooking = 1, Mining = 20 }):find("Lodestone", 1, true) ~= nil)
check("the more useful of two", camp("WARLOCK", { Cooking = 1, ["First Aid"] = 40, Enchanting = 20 }):find("Enchanted Lute", 1, true) ~= nil)
local paladin = { Cooking = 1, Mining = 20, Alchemy = 20 }
check("a Paladin: another kind than the Blessing that is on", camp("PALADIN", paladin, { buffs = { ["Blessing of Might"] = true } }):find("Mana Well", 1, true) ~= nil
  and camp("PALADIN", paladin, { buffs = { ["Greater Blessing of Wisdom"] = true } }):find("Lodestone", 1, true) ~= nil)
check("a Paladin without a Blessing: that first", camp("PALADIN", paladin) == "")
check("somebody else's buff covers it too", camp("WARRIOR", { Cooking = 1, ["First Aid"] = 20 }, { buffs = { ["Power Word: Fortitude"] = true } }) == "")
check("not with the buff on, in a rest area, or with a tent to pitch", camp("MAGE", { Cooking = 1, ["First Aid"] = 20 }, { buffs = { ["Camp Benefits"] = true } }) == ""
  and camp("MAGE", { Cooking = 1, ["First Aid"] = 20 }, { xp = { cur = 1, max = 9, rested = 0, resting = true } }) == ""
  and camp("MAGE", { Cooking = 1, ["First Aid"] = 20 }, { xp = { cur = 1, max = 9, rested = 0 }, hasItem = tent }) == "")
for _, c in ipairs(ns.ProfessionPicks.camp) do
  check(c.item .. " belongs to a profession", ns.ProfessionData[c.profession] ~= nil and type(c.gives) == "string" and type(c.twin) == "string" and type(c.twinId) == "number")
end

-- 7. Professions: the trainer and the place of your own side
local function profession(name, skill, max, faction)
  return line(journey({ faction = faction, professions = { { name = name, skill = skill, max = max, primary = true } } }), name .. " " .. skill)
end
check("Expert Tailoring: Stormwind for one side, Undercity for the other", profession("Tailoring", 148, 150).hint:find("Georgio Bolero in Stormwind", 1, true) ~= nil
  and profession("Tailoring", 148, 150, "Horde").hint:find("Josef Gregorian in Undercity", 1, true) ~= nil, profession("Tailoring", 148, 150, "Horde").hint)
check("no Horde player is sent to Theramore for First Aid", profession("First Aid", 225, 225, "Horde").hint:find("Hammerfall", 1, true) ~= nil
  and profession("First Aid", 225, 225).hint:find("Theramore", 1, true) ~= nil)
check("where to mine, by side", profession("Mining", 70, 150).text:find("Wetlands", 1, true) ~= nil and profession("Mining", 70, 150, "Horde").text:find("The Barrens", 1, true) ~= nil)
for name, guide in pairs(ns.ProfessionData) do
  for _, faction in ipairs({ "Alliance", "Horde" }) do
    for _, tier in ipairs(guide.tiers) do
      local l = profession(name, tier.cap, tier.cap, faction)
      if not (l and l.kind == "do" and l.hint:find("You need skill %d+") and not l.hint:find("table:", 1, true)) then
        check(name .. " " .. tier.cap .. " " .. faction .. " says how to go on", false, l and l.hint)
      end
    end
    for skill = 1, 299 do
      local _, _, what = E.professionStep(guide, skill, faction)
      if type(what) ~= "string" then check(name .. " " .. skill .. " " .. faction .. " has a step", false, tostring(what)) end
    end
  end
end

-- a recipe that no trainer teaches: who sells it, for your own side
local function recipe(name, skill, faction) return profession(name, skill, 300, faction).hint:match("buy the recipe from (.-)%. From skill") or "" end
check("Runecloth Gloves: the recipe is in Winterspring", recipe("Tailoring", 245):find("Qia in Winterspring", 1, true) ~= nil, profession("Tailoring", 245, 300).hint)
check("by side", recipe("Engineering", 265) == "Gearcutter Cogspinner in Ironforge" and recipe("Engineering", 265, "Horde") == "Sovik in Orgrimmar"
  and recipe("Enchanting", 296, "Horde") == "Daniel Bartlett in Undercity", recipe("Engineering", 265))
check("what a trainer teaches: nothing about buying it", recipe("Tailoring", 230) == "")
check("/coach professions says it too", table.concat(E.professionReport({ { name = "Alchemy", skill = 200, max = 225, primary = true } }, "Mage",
  { class = "MAGE", faction = "Horde", professionData = ns.ProfessionData, professionPicks = ns.ProfessionPicks }), "\n"):find("Buy the recipe from Glyx Brewright in Booty Bay", 1, true) ~= nil)

local page = E.professionReport({}, "Mage", { class = "MAGE", professionData = ns.ProfessionData, professionPicks = ns.ProfessionPicks })
page = table.concat(page, "\n"):match("open ([%u%l ]+)%.") or ""
local there = false
for _, p in ipairs(ns.Window.PAGES) do there = there or p.name == page end
check("the page it sends you to for another goal exists", there, page)

-- The hint of the first thing to do is drawn under the list, about 40 letters a line: three or four lines, not nine
local function short(what, hint) if #hint > 150 then check(what .. " explains itself in a few lines", false, #hint .. ": " .. hint) end end
for _, m in ipairs(data.milestones) do
  for _, faction in ipairs({ "Alliance", "Horde" }) do short(m.text, E.text(m.hint, { faction = faction, journey = { home = "Zwanzig Buchstaben.." } })) end
end
for _, faction in ipairs({ "Alliance", "Horde" }) do
  for name, guide in pairs(ns.ProfessionData) do
    for _, tier in ipairs(guide.tiers) do short(name .. " " .. tier.cap, profession(name, tier.cap, tier.cap, faction).hint) end
  end
end
for _, goal in ipairs(ns.ProfessionPicks.goals) do
  short("learn professions, " .. goal[1], E.professionLines({}, 10, { professionPicks = ns.ProfessionPicks, class = "MAGE", goal = goal[1] })[1].hint)
end

-- 8. The panel
M.P.race, M.P.faction = "Orc", "Horde"
M.P.talentPoints, M.P.durability, M.P.freeSlots, M.P.xp, M.P.rested = 1, 12, 1, 430, 0
M.P.professions = { { name = "Tailoring", skill = 62, max = 75 }, { name = "Enchanting", skill = 40, max = 75 } }
M.P.bagFree = { [1] = { 12, 1 } }
check("free slots of a quiver are no room for loot", ns.API.freeBagSlots() == 1, ns.API.freeBagSlots())
M.P.bagFree = { [1] = { 12, 0 }, [2] = { 6 } }
check("...those of a plain bag are, and of a bag the game says nothing about", ns.API.freeBagSlots() == 19, ns.API.freeBagSlots())
M.P.bagFree = nil
M.fire("PLAYER_ENTERING_WORLD"); ns.C.faction = ns.API.faction(); ns.C.journey = nil; M.advance(3); tick(ns)
local f = ns.Journey.frame
local view = ns.C.lastJourney
local function count() return #T.listed(ns) end
check("on top: your level, where to be, and what matters now", f.disc.text.text == "15" and f.title.text == "The Barrens" and f.why.shown and f.why.text:find("Quests first", 1, true) ~= nil, f.title.text)
check("one thing to do now, on the card, with why", f.card.shown and f.card.title == view.lines[2].text and f.card.body.text == view.lines[2].hint, f.card.title)
check("two more lines and one of your road, then how many more", count() == 5 and f.heads.road.shown and f.more.label.text == ("Show %d more"):format(#view.lines + #view.goals - 5), count() .. " " .. f.more.label.text)
local hidden, listed = true, {}
for _, r in ipairs(T.listed(ns)) do listed[r.title] = true end
for _, l in ipairs(view.lines) do hidden = hidden and (listed[l.text] or f.more.hint:find(l.text, 1, true)) ~= nil end
check("...with the names of all of them on mouse-over", hidden and #view.lines > 5, f.more.hint)
local first = f.rows[1]
check("a line shows only its name", first.body.text == "" and first.sign.text == "+" and rawget(first, "hint") ~= nil, first.body.text)
first.scripts.OnClick(first, "LeftButton"); tick(ns)
check("a click opens it where it stands", first.body.shown and first.body.text ~= "" and first.sign.text == "-" and first.hint == nil, first.body.text)
first.scripts.OnClick(first, "LeftButton"); tick(ns)
check("...and closes it", not first.body.shown and first.sign.text == "+")
local was = f.card.title
f.card.later.scripts.OnClick(f.card.later); tick(ns)
check("Later: the next thing takes the card, and this one waits at the end", f.card.title ~= was and T.journey(ns):find(was, 1, true) ~= nil, f.card.title)
for _ = 1, 12 do if f.card.title ~= was then f.card.later.scripts.OnClick(f.card.later); tick(ns) end end
check("all of them put off: it starts over", f.card.title == was, f.card.title)
f.fold.scripts.OnClick(f.fold); tick(ns)
check("folded: one strip with your level, the next thing and how many", f.head.shown and not f.card.shown and not f.rows[1].shown and not f.more.shown and f.title.text == was and tonumber(f.count.text) ~= nil
  and rawget(f, "height") < 70, f.title.text .. " " .. f.count.text)
f.head.scripts.OnClick(f.head, "LeftButton"); tick(ns)
check("a click on it opens the list again", f.card.shown and f.rows[1].shown and ClassCoachCharDB.folded == nil)
f.more.scripts.OnClick(f.more, "LeftButton"); tick(ns)
view = ns.C.lastJourney
check("a click opens the whole list", count() == #view.lines + #view.goals and count() > 5 and f.more.label.text == "Show less", count() .. " " .. f.more.label.text)
UIParent.height = 300; ns.C.journey = nil; M.advance(3); tick(ns)
view = ns.C.lastJourney
check("...as far as the screen allows, and says how many are left", count() < #view.lines and f.more.label.text == ("Show less (%d more)"):format(#view.lines + #view.goals - count()), count() .. " " .. f.more.label.text)
UIParent.height = 768
f.more.scripts.OnClick(f.more, "LeftButton"); tick(ns)
check("...and closes it again", count() == 5 and f.more.label.text:find("^Show %d+ more") ~= nil, f.more.label.text)
-- the client's own Forever layout puts the chat's top edge 315 above the bottom of a 768 high screen
local top = 768 / 2 + f.point[5]
check("the longest list ends above the game's chat window", top - rawget(f, "height") - 24 > 315, top - rawget(f, "height"))
-- What the page "Your road" shows: only what is still to come, nearest first
local road, last = E.road(ns.Profiles.list[1], E.newState({ level = 20, spells = {}, keys = {}, check = {} }), { data = data, class = "MAGE" }, 6), 20
check("the road has its next stops, each with a picture", #road >= 4 and road[#road].icon ~= nil, #road)
for _, stop in ipairs(road) do check("...in order, none behind you", stop.level > 20 and stop.level >= last, stop.level); last = stop.level end
-- Right-click puts a line away
local function rowOf(text) return T.lineOf(ns, text) end
local function seen(text) for _, l in ipairs(ns.C.lastJourney.lines) do if l.text:find(text, 1, true) then return true end end return false end
local function rightClick(r) r.scripts.OnClick(r, "RightButton"); tick(ns) end
M.P.talentPoints, M.P.durability, M.P.freeSlots, M.P.level = 0, 90, 9, 14
M.fire("PLAYER_LEVEL_UP", 14); ns.C.journey = nil; M.advance(3); tick(ns)
local before14 = #ns.C.lastJourney.lines
f.more.scripts.OnClick(f.more, "LeftButton"); tick(ns)   -- all of it: every line below has to be in sight
check("the line is there", rowOf("Cozy Sleeping Bag") ~= nil)
local tooltip = {}
rawset(GameTooltip, "AddLine", function(_, text) tooltip[#tooltip + 1] = text end)
rowOf("Cozy").scripts.OnEnter(rowOf("Cozy"))
rawset(GameTooltip, "AddLine", nil)
check("the tooltip says so", tooltip[#tooltip] == "Right-click to put this away for this character.", table.concat(tooltip, "|"))
M.P.combat = true
rightClick(rowOf("Cozy"))
check("not in a fight", next(ClassCoachCharDB.putAway) == nil)
M.P.combat = false
rightClick(rowOf("Cozy"))
check("the line is gone at once, and only that one", not seen("Cozy") and #ns.C.lastJourney.lines == before14 - 1)
local cozy = rowOf("Cozy")
check("what you put away stands apart at the end, with the word Back", cozy ~= nil and cozy.back ~= nil and cozy.sign.text == "Back" and f.heads.aside.shown
  and f.heads.aside.text.text == "Put away" and f.more.rightClick == "bring back the line you put away", f.more.label.text)
cozy.scripts.OnClick(cozy, "LeftButton"); ns.C.journey = nil; M.advance(3); tick(ns)
check("one click brings it back", seen("Cozy") and not f.heads.aside.shown and rowOf("Cozy").back == nil)
rightClick(rowOf("Cozy")); ns.Journey.open = nil; ns.C.journey = nil; M.advance(3); tick(ns)
check("a closed list only counts it", rowOf("Cozy") == nil and f.more.label.text:find("1 put away", 1, true) ~= nil, f.more.label.text)
ns.Journey.open = true; ns.C.journey = nil; M.advance(3); tick(ns)
M.P.level = 15; M.fire("PLAYER_LEVEL_UP", 15); ns.C.journey = nil; M.advance(3); tick(ns)
check("it stays away at the next level", not seen("Cozy"))
rightClick(f.head)
check("where to quest can go too", #ns.C.lastJourney.away == 2 and not seen("Quest in"), f.more.label.text)
M.P.level = 18; M.fire("PLAYER_LEVEL_UP", 18); ns.C.journey = nil; M.advance(3); tick(ns)
check("...until you are ready for the next zone", rowOf("Quest in: The Barrens or Stonetalon") ~= nil)
rightClick(f.more)
check("right-click there brings back what you put away", seen("Cozy") and not f.more.label.text:find("put away", 1, true), f.more.label.text)
M.P.talentPoints, M.P.durability = 1, 10; ns.C.journey = nil; M.advance(3); tick(ns)
rightClick(rowOf("talent point")); rightClick(rowOf("Gear at 10%"))
check("what needs you every time cannot be put away, and does not offer it", rowOf("talent point") ~= nil and rowOf("Gear at 10%") ~= nil and rowOf("Gear at 10%").rightClick == nil)
-- What is put away stays away for as long as it is the same thing, in the real profiles
local function played(level, putAway, skill)
  local s = E.newState({ level = level, faction = "Horde", spells = {}, keys = {}, buffs = {}, check = {}, pet = {}, forms = {},
    journey = { riding = false, twoSets = false, professions = { { name = "Mining", skill = skill or 1, max = skill or 75, primary = true } } } })
  local profile = ns.Profiles.list[1]
  return E.journey(profile, s, { data = data, professionData = ns.ProfessionData, professionPicks = ns.ProfessionPicks, class = "MAGE", faction = "Horde", putAway = putAway })
end
local coming = { [(line(played(36, {}), "At level 40: Your first mount") or {}).key or "?"] = true }
check("what comes at 40, put away at 36, does not come back at 37", line(played(36, coming), "Your first mount") == nil and line(played(37, coming), "Your first mount") == nil)
check("...but at 40 it is there", line(played(40, coming), "Your first mount") ~= nil)
local rank = { [(line(played(30, {}, 75), "Mining 75 of 75") or {}).key or "?"] = true }
check("a rank you did not want to train: the next cap is news again", line(played(30, rank, 75), "Mining 75 of 75") == nil and line(played(30, rank, 150), "Mining 150 of 150") ~= nil)

-- nobody could try yet whether the game answers "yes" once you ride: the player has the last word
local rides = E.newState({ level = 43, faction = "Alliance", spells = {}, keys = {}, check = {}, journey = { riding = false } })
local mountKey = line(E.journey(BARE, rides, { data = data, class = "MAGE" }), "Your first mount").key
check("the mount line put away: the sentence on top stops too", E.journey(BARE, rides, { data = data, class = "MAGE", putAway = { [mountKey] = true } }).lines[1].why:find("Riverglades", 1, true) ~= nil)
local function keys(o) local out = {}; for _, l in ipairs(journey(o).lines) do if l.key then out[#out + 1] = l.key end end return out end
for level = 1, 60 do
  local had = {}
  for _, key in ipairs(keys({ level = level, class = "WARRIOR", riding = false, twoSets = false, professions = busy.professions, supplies = supplies, hasItem = function() return false end })) do
    if had[key] then check("level " .. level .. ": two lines never share a name", false, key) end
    had[key] = true
  end
end

ns.Journey.render({ title = "Level 15", shown = 1, lines = { { kind = "where", text = "Quest in: Durotar", hint = "x" } } })
check("nothing to do: it says so, under where to be", f.allSet.shown and f.allSet.text == "All set. Go quest." and f.title.text == "Durotar" and not f.more.shown
  and not f.card.shown and not f.heads.road.shown)
ns.Journey.render({ title = "Level 15", lines = {} })
check("no lines at all: no error", f.allSet.shown and not f.rows[1].shown and f.title.text == "Level 15")

check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))

-- What stands in the way, and the first steps
check("quest markers off: said early, with the way to them", line(journey({ level = 8, questMarkers = false }), "Quest markers are off") ~= nil
  and line(journey({ level = 8, questMarkers = false }), "Quest markers").hint:find("Options", 1, true) ~= nil)
check("...not when they are on, unknown, or later", not line(journey({ level = 8, questMarkers = true }), "Quest markers") and not line(journey({ level = 8 }), "Quest markers")
  and not line(journey({ level = 21, questMarkers = false }), "Quest markers"))
for race in pairs(data.startZones) do
  local l = line(journey({ level = 5, race = race, emptyBagSlots = 4 }), "bag slots are empty")
  check(race .. ": the free bag of the first zone", l and l.hint:find(data.bagQuests[race], 1, true) ~= nil and l.hint:find(data.startZones[race], 1, true) ~= nil, l and l.hint)
end
check("later: the auction house", line(journey({ level = 12, race = "Human", emptyBagSlots = 4 }), "bag slots are empty").hint:find("auction house", 1, true) ~= nil)
check("the first dungeon group, until you have been in one", line(journey({ level = 13 }), "Your first dungeon group") ~= nil and not line(journey({ level = 15 }), "Your first dungeon group")
  and not line(journey({ level = 13, dungeons = { damage = 1 } }), "Your first dungeon group"))
local function highFriend(level, place)
  local s = E.newState({ level = 20, spells = {}, keys = {}, buffs = {}, check = {}, journey = {}, inGroup = true, place = place or "party", group = { classes = {}, top = level } })
  return line(E.journey({ role = "damage", interrupts = {}, spells = {}, checklist = {}, trainer = {}, milestones = {}, talents = {} }, s, { data = data, class = "MAGE", faction = "Alliance", goal = "gear" }), "Enemies here can give no XP") ~= nil
end
check("a friend 13 levels above you in a dungeon: no XP", highFriend(33) and not highFriend(32) and not highFriend(33, "none") and not highFriend(nil))
check("Upper Blackrock Spire stands beside the others of its step", not where({ level = 58 }).hint:find("Upper Blackrock", 1, true)
  and where({ level = 59 }).hint:find("With a group: Scholomance[^.]*Shaper's Terrace[^.]*Stratholme[^.]*Upper Blackrock Spire") ~= nil, where({ level = 59 }).hint)
local function card(closeUp, stops) return table.concat(E.groupCard({ role = "damage", closeUp = closeUp, interrupts = stops or {} }, E.newState({ level = 20, spells = {} }), data.jobs).lines, " ") end
check("behind the enemy: only for who stands next to it", card(true):find("behind the enemy", 1, true) ~= nil and not card():find("behind the enemy", 1, true)
  and card(function() return true end):find("behind the enemy", 1, true) ~= nil and not card(function() return false end):find("behind the enemy", 1, true))
-- The review of 1.8.0
local went = { level = 12, dungeons = { damage = 2 } }
local function onRoad(o, words)
  local s = E.newState({ level = o.level, spells = {}, keys = {}, buffs = {}, check = {}, journey = o })
  for _, l in ipairs(E.road(BARE, s, { data = data, class = "MAGE" }, 20)) do if l.text:find(words, 1, true) then return true end end
  return false
end
check("been in a dungeon at 12: your first group is not announced", not line(journey(went), "first dungeon group") and not onRoad(went, "first dungeon group") and onRoad({ level = 12 }, "first dungeon group"))
check("...and no point to spend at 9 does not hide your first talent", onRoad({ level = 9, talentPoints = 0 }, "First talent point"))
check("one bag on you: the quest may be done", not line(journey({ level = 7, race = "Human", emptyBagSlots = 3 }), "bag slots are empty").hint:find("Book Return", 1, true))
local function weekAt60(hard) local s = E.newState({ level = 60, faction = "Horde", spells = {}, keys = {}, buffs = {}, check = {}, journey = {}, hardcore = hard }); return data.week(s) end
check("Hardcore has no battlegrounds: no word about PvP", weekAt60():find("Wizzik", 1, true) ~= nil and not weekAt60(true):find("Wizzik", 1, true) and weekAt60(true):find("Pix", 1, true) ~= nil)
for _, m in ipairs(data.milestones) do
  if m.level == 11 then check("each side reads its own cities", m.hint({ faction = "Horde" }):find("Undercity", 1, true) ~= nil and not m.hint({ faction = "Horde" }):find("Stormwind", 1, true)
    and m.hint({ faction = "Alliance" }):find("Ironforge", 1, true) ~= nil) end
end

-- New ranks of spells you have
local ranked = { spells = { X = { ids = { 1, 2, 3 }, rankLevels = { 6, 12 } } }, checklist = {}, trainer = {}, milestones = {} }
local function ranks(level, id, more, putAway, levels)
  ranked.spells.X.rankLevels = levels or { 6, 12 }
  ranked.spells.Y = more
  local s = E.newState({ level = level, spells = { X = { id = id, name = "X" } }, bookReady = true, journey = {} })
  local j = E.journey(ranked, s, { putAway = putAway })
  return line(j, "New ranks to train: X"), line(j, "Not trained")
end
check("a new rank at the trainer: news for two levels, then a thing to do", not ranks(5, 1) and ranks(6, 1).kind == "info" and ranks(7, 1).kind == "info" and ranks(8, 1).kind == "do")
check("...not the rank you have, one the trainer does not sell, or a spell nobody knows the rank of", not ranks(20, 3) and ranks(12, 2).kind == "info" and not ranks(20, 1, nil, nil, { 0, 0 }) and not ranks(20, 99))
local gone = { [ranks(8, 1).key] = true }
check("...put away: until the ranks of a later level", not ranks(8, 1, nil, gone) and not ranks(11, 1, nil, gone) and ranks(12, 1, nil, gone) ~= nil)
local newRank, notTrained = ranks(8, 1, { learn = 4 })
check("one line about the trainer, with both", not newRank and notTrained.hint:find("Y. Also new ranks: X.", 1, true) ~= nil, notTrained and notTrained.hint)

-- Gold for the two big buys
local function buy(gold, words) return line(at(41, { riding = false, twoSets = false, gold = gold }), words) end
check("not enough for the mount: it waits, and says what you have", buy(37, "first mount").kind == "info" and buy(37, "first mount").text == "Your first mount: you have 37 gold", buy(37, "first mount").text)
check("...enough, or the game does not say: a thing to do", buy(90, "first mount").kind == "do" and buy(90, "first mount").text == "Your first mount" and buy(nil, "first mount").kind == "do")
check("...and one name, so that it stays away when you put it away", buy(37, "first mount").key == buy(90, "first mount").key)
local function dual(gold, riding) return line(at(41, { riding = riding, twoSets = false, gold = gold }), "Dual").kind end
check("a second set of talents from 50 gold, but the mount comes first", dual(49, true) == "info" and dual(50, true) == "do" and dual(60, false) == "info" and dual(140, false) == "do")
M.P.money = 379999
check("the game counts in copper", ns.API.gold() == 37, ns.API.gold())
M.P.money = nil
check("...no answer: unknown", ns.API.gold() == nil)

-- A flight point you do not have yet
M.P.faction, M.P.map = "Horde", 1413
local function point(...) M.P.taxi = { ... }; return ns.API.newFlightPoint() end
local crossroads, theramore = { name = "Crossroads", faction = 1, isUndiscovered = true }, { name = "Theramore", faction = 2, isUndiscovered = true }
check("a flight point of your side, or of both", point(theramore, crossroads) == "Crossroads" and point({ name = "Ratchet", faction = 0, isUndiscovered = true }) == "Ratchet")
check("...not of the other side, and not one you have", point(theramore) == nil and point({ name = "Crossroads", faction = 1, isUndiscovered = false }) == nil)
point(crossroads); M.P.map = nil
check("...no map: unknown", ns.API.newFlightPoint() == nil)
M.P.map = 1413
ns.C.journey = nil
check("the list gets it, but not in a dungeon", ns.C.journeyData(M.now).flightPoint == "Crossroads")
local realPlace = ns.API.place
ns.API.place, ns.C.journey = function() return "party" end, nil
check("...", ns.C.journeyData(M.now).flightPoint == nil)
ns.API.place, ns.C.journey, M.P.taxi, M.P.map = realPlace, nil, nil, nil
check("...no map with flight points: nothing", ns.API.newFlightPoint() == nil)
local flight = line(journey({ level = 14, flightPoint = "Crossroads" }), "New flight point: Crossroads")
check("a line of its own for each place, from level 6", flight.kind == "info" and flight.key == "flight Crossroads" and not line(journey({ level = 5, flightPoint = "Crossroads" }), "flight point"))

-- Grey items at a vendor
local function shop(o) o.level, o.supplies = 20, o.supplies or { food = 9, drink = 0, best = {} }; return journey(o) end
local function index(j, words) for i, l in ipairs(j.lines) do if l.text:find(words, 1, true) then return i end end end
local full = shop({ atVendor = true, junk = 6, freeSlots = 0 })
check("grey items at a vendor: sell them, after the water, and no second line about full bags", index(full, "Buy water") < index(full, "Sell your grey items") and not index(full, "Bags full"))
check("...without junk, without that button or without a vendor: as before", index(shop({ atVendor = true, junk = 0, freeSlots = 0 }), "Bags full") and not index(shop({ atVendor = true, freeSlots = 0 }), "Sell your")
  and not index(shop({ junk = 6, freeSlots = 0 }), "Sell your"))
M.P.junk = 6
check("the game's button is off: unknown", ns.API.junk() == nil)
M.P.junkButton = true
check("...on: how many", ns.API.junk() == 6)
M.P.junk, M.P.junkButton = nil, nil

-- Where the Hearthstone brings you
check("the Hearthstone says where it brings you", line(journey({ level = 10, home = "Goldshire" }), "Set your Hearthstone").hint:find("^It brings you to Goldshire now%. Talk to the innkeeper") ~= nil
  and line(journey({ level = 10 }), "Set your Hearthstone").hint:find("^Talk to the innkeeper") ~= nil)
check("...no place: unknown", ns.API.home() == nil)
M.P.home = "Goldshire"
check("...", ns.API.home() == "Goldshire")
M.P.home = nil
check("still no errors", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
