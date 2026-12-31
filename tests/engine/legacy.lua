-- Legacy points: every order can really be bought, the right one is picked, the page and the journey
-- list name the next perk, and nothing is claimed that the game does not say.
local T = ...
local M, check, tick, errors = T.M, T.check, T.tick, T.errors
local WELL_RESTED, THRILL, TALENTED, MEDICINE, HARVEST = 110301, 110296, 110298, 110303, 110291

M.player({ class = "WARLOCK", className = "Warlock", level = 30, mana = 300, maxMana = 300,
  spells = { [686] = { name = "Shadow Bolt", cost = 25 } }, book = { 686 } })
ClassCoachDB, ClassCoachCharDB = nil, { welcomed = true }
local ns = T.frozen()
local E, API, data = ns.Engine, ns.API, ns.LegacyData

local function has(earned, ranks, more)
  M.P.legacy = { earned = earned, ranks = ranks or {} }
  for k, v in pairs(more or {}) do M.P.legacy[k] = v end
end
local function plan(level, class, choice, professions)
  return E.legacy(data, { level = level, class = class or "MAGE", professions = professions }, API.legacy(data), choice or "auto")
end
local function next_(...) return E.nextLegacy(plan(...)) end

-- 1. The data against the client's own rules
local seen, count = {}, 0
for id, perk in pairs(data.perks) do
  local rule = M.LEGACY[perk.node]
  local needs = perk.needs and data.perks[perk.needs]
  count = count + 1
  check(id .. ": tree, ranks and unlock rules are the client's", rule and rule[1] == data.trees[perk.tree] and rule[2] == perk.max and rule[3] == perk.gate
    and rule[4] == (needs and needs.node) and not seen[perk.node])
  seen[perk.node] = true
end
check("all 21 perks", count == 21, count)
for id, order in pairs(data.orders) do
  local total = 0
  for _, entry in ipairs(order) do total = total + entry[2] end
  check(id .. " is 16 points", total == 16, total)
end

-- 2. Each goal bought point by point, as the game allows it, at the levels where the list changes
for _, class in ipairs({ "MAGE", "WARRIOR" }) do
  for _, level in ipairs({ 5, 30, 50, 60 }) do
    for _, goal in ipairs(data.goals) do
      for _, earned in ipairs({ 1, 9, 10, 16, 20 }) do
        has(earned)
        local bought, stuck = 0, nil
        while bought < 30 do
          local p = plan(level, class, goal.id)
          if not p.next or (p.free or 0) == 0 then break end
          if p.waiting then stuck = E.nextLegacy(p) break end
          local node = data.perks[p.next.id].node
          M.P.legacy.ranks[node] = (M.P.legacy.ranks[node] or 0) + 1
          bought = bought + 1
        end
        if stuck or bought ~= math.min(earned, 16) then
          check(("%s, level %d, %s with %d points: every step can be bought"):format(class, level, goal.id, earned), false, stuck or bought)
        end
      end
    end
  end
end

-- 3. Which list
has(4)
check("few points: Thrill of Adventure first", next_(30) == "Thrill of Adventure, rank 1 of 5", next_(30))
has(9)
check("nine points are still few", next_(30) == "Thrill of Adventure, rank 1 of 5", next_(30))
has(10)
check("ten points below 50: Well Rested, for Talented", next_(30) == "Well Rested, rank 1 of 5" and next_(49) == "Well Rested, rank 1 of 5", next_(30))
check("...not from level 50", next_(50) == "Thrill of Adventure, rank 1 of 5" and plan(50).rows[2].id == "medicine", next_(50))
has(10, { [THRILL] = 5 })
check("five points in Thrill already: keep them, go on with Well Rested", next_(30) == "Well Rested, rank 1 of 5" and #plan(30).outside == 0, next_(30))
has(12, { [WELL_RESTED] = 5, [TALENTED] = 2 })
check("halfway to Talented: go on", next_(30) == "Talented, rank 3 of 5", next_(30))
has(5, { [THRILL] = 2 })
check("the next rank of a perk you have", next_(20) == "Thrill of Adventure, rank 3 of 5", next_(20))

-- Well Rested without the points for Talented: not from level 40 on
for _, level in ipairs({ 40, 45, 49 }) do
  has(6, { [THRILL] = 5 })
  check("level " .. level .. ", six points: a perk that lasts", next_(level) == "Field Medicine, rank 1 of 2", next_(level))
  check("...also on a PvP realm", next_(level, "MAGE", "rivals") == "High Alert, rank 1 of 2", next_(level, "MAGE", "rivals"))
end
check("...below 40 there is time for both", next_(39) == "Well Rested, rank 1 of 5", next_(39))
has(6, { [WELL_RESTED] = 2 })
check("...started already: the list stays", plan(45).rows[2].id == "rested")
-- The finished list stays right until 60
has(16, { [WELL_RESTED] = 5, [TALENTED] = 5, [THRILL] = 5, [MEDICINE] = 1 })
for _, level in ipairs({ 50, 55, 59 }) do
  local done = plan(level)
  check("level " .. level .. ": a finished list stays finished", done.next == nil and #done.outside == 0 and done.short == 0)
end
check("...at 60 it is over", plan(60, "MAGE", "level").rows[1].id == "thrill" and #plan(60, "MAGE", "level").faded == 2)
-- Working Overtime with nothing left to train
local OVERTIME = 110290
local top = { { name = "Tailoring", skill = 300, primary = true }, { name = "Cooking", skill = 300 } }
local function holds(q, id) for _, row in ipairs(q.rows) do if row.id == id then return true end end return false end
has(16)
for _, goal in ipairs({ "trainee", "crafter" }) do
  check(goal .. ", everything at 300: no Working Overtime", not holds(plan(60, "PRIEST", goal, top), "overtime"))
  check(goal .. ", one profession lower, or none known: it stays", holds(plan(60, "PRIEST", goal, { top[1], { name = "Cooking", skill = 299 } }), "overtime") and holds(plan(60, "PRIEST", goal, {}), "overtime"))
  local at = 0
  while at < 16 do
    local q = plan(60, "PRIEST", goal, top)
    if not q.next or q.waiting then break end
    local node = data.perks[q.next.id].node
    M.P.legacy.ranks[node] = (M.P.legacy.ranks[node] or 0) + 1
    at = at + 1
  end
  check(goal .. " at 300: every step can be bought", at == 16, at)
  has(16, { [OVERTIME] = 5 })
  check(goal .. ": points already in it are not called wrong", #plan(60, "PRIEST", goal, top).outside == 0)
  has(16)
end

-- 4. The goal picked by itself, and by you
has(16)
local two = { { name = "Mining", skill = 300, primary = true }, { name = "Herbalism", skill = 300, primary = true } }
check("leveling below 60, whatever your professions", plan(59, "MAGE", "auto", two).goal == "level" and plan(59).reason:find("still leveling", 1, true) ~= nil)
check("60: dungeons and raids", plan(60).goal == "group" and plan(60, "MAGE", "auto", { two[1] }).goal == "group")
check("60 with two gathering professions: gathering", plan(60, "MAGE", "auto", two).goal == "gatherer")
check("your own choice stands", plan(60, "MAGE", "battle").goal == "battle" and plan(60, "MAGE", "battle").reason == nil)
check("a choice that does not exist is no choice", plan(60, "MAGE", "nonsense").goal == "group")
local function names(p, id) for _, row in ipairs(p.rows) do if row.id == id then return row end end end
check("Reagent Economy only for who buys reagents", names(plan(60, "PRIEST"), "reagents") and not names(plan(60, "WARRIOR"), "reagents") and not names(plan(60, "WARLOCK"), "reagents"))
check("the reason fits the class", names(plan(30, "WARRIOR"), "thrill").why:find("eat less", 1, true) ~= nil and names(plan(30, "MAGE"), "thrill").why:find("drink less", 1, true) ~= nil)

-- 5. Points elsewhere, and points that fade
has(16, { [HARVEST] = 5 })
local p = plan(30)
check("points outside the list are named, and what no longer fits", #p.outside == 1 and p.outside[1].name == "Bountiful Harvest" and p.outside[1].ranks == 5 and p.short == 5, p.short)
check("...11 left is still enough for the pair", p.next.id == "rested")
has(16, { [WELL_RESTED] = 5, [TALENTED] = 5 })
check("at 60 two perks do nothing", table.concat(plan(60).faded, " ") == "Well Rested Talented" and #plan(59).faded == 0)

-- 6. What the game does not say is not claimed
M.P.legacy = nil
p = plan(30)
check("no Legacy points: a list, no next, no 'you have'", p.earned == 0 and p.readable == false and p.next == nil and p.rows[1].have == nil and #p.rows == 4)
has(10)
local real = C_Traits.GetNodeInfo
C_Traits.GetNodeInfo = function(config, node) local info = real(config, node); if node == TALENTED then info.activeRank = M.SECRET end return info end
p = plan(30)
check("one hidden rank: no next, not a wrong one", p.readable == false and p.next == nil)
C_Traits.GetNodeInfo = function() error("no") end
check("an error in the game: the same", plan(30).readable == false)
C_Traits.GetNodeInfo = real
for _, applied in ipairs({ false, true }) do
  local way = applied and " (activeRank without clicks)" or " (activeRank with clicks)"
  has(9, {}, { clicked = { [THRILL] = 5 }, activeIsApplied = applied })
  p = plan(30)
  check("clicked and not applied counts once, as spent" .. way, p.spent == 5 and p.free == 4 and p.clicked == true and p.next.id == "rested", tostring(p.spent) .. " " .. tostring(p.free))
  has(9, {}, { clicked = { [WELL_RESTED] = 1 }, activeIsApplied = applied })
  p = plan(30)
  check("...and a click does not make the points for another list" .. way, p.spent + p.free == 9 and p.rows[1].id == "thrill", p.spent + p.free)
end
has(9, { [THRILL] = 5 })
check("nothing clicked: no word about Apply", plan(30).clicked == nil)
local config = C_Traits.GetConfigIDByTreeID
for _, gone in ipairs({ 1187, 1188, 1189 }) do
  has(3)
  C_Traits.GetConfigIDByTreeID = function(tree) if tree ~= gone then return config(tree) end end
  p = plan(30)
  check("one tree missing (" .. gone .. "): the points are still read, whichever tree answers", p.free == 3 and p.spent == 0 and p.cap == 16, tostring(p.free))
end
C_Traits.GetConfigIDByTreeID = config
has(20, { [THRILL] = 5 })
p = plan(30)
check("more points than one character may spend", p.earned == 20 and p.cap == 16 and p.free == 11, p.free)

-- 7. The easiest challenges left
local function easy(level, class, professions, done, most)
  has(3, {}, { done = done or {} })
  return E.legacyChallenges(data, { level = level, class = class, professions = professions }, API.legacy(data), most or 3)
end
local crafts = { { name = "Tailoring", skill = 98, primary = true }, { name = "Mining", skill = 140, primary = true } }
local list = easy(15, "MAGE", crafts)
check("a craft you have, then your level; gathering gives nothing", list[1] == "Raise Tailoring to 150: you have 98." and list[2] == "Reach level 25: with this character." and #list == 3
  and not table.concat(list, " "):find("Mining", 1, true), table.concat(list, " | "))
check("a skill step far above you waits", not table.concat(easy(15, "MAGE", crafts, nil, 20), " "):find("to 225", 1, true))
crafts[1].skill = 160
check("done ones are gone, for the whole account", table.concat(easy(30, "MAGE", crafts, { [61994] = true, [62028] = true }), " "):find("^Raise Tailoring to 225: you have 160") ~= nil)
check("Alchemy done by somebody else is not Tailoring", easy(30, "MAGE", crafts, { [62013] = true })[1]:find("Tailoring to 225", 1, true) ~= nil)
check("too low for it: later", easy(8, "MAGE", {}, nil, 20)[1] == "Reach level 25: with this character.")
local function lists(who) who.level, who.class, who.professions = 60, "MAGE", {}; has(3, {}, { done = {} }); return table.concat(E.legacyChallenges(data, who, API.legacy(data), 30), "\n") end
check("each side reads its own dungeon", lists({ faction = "Horde" }):find("Ragefire Chasm,", 1, true) ~= nil and not lists({ faction = "Horde" }):find("Hall of Thanes", 1, true)
  and lists({ faction = "Alliance" }):find("Hall of Thanes,", 1, true) ~= nil and lists({}):find("Hall of Thanes or Ragefire Chasm", 1, true) ~= nil)
check("Hardcore: no word about PvP", lists({}):find("PvP", 1, true) ~= nil and not lists({ hardcore = true }):find("PvP", 1, true))
local function weekly(level, done) local n = 0; for _, l in ipairs(easy(level, "MAGE", {}, done, 20)) do if l:find("Wizzik", 1, true) then n = n + 1 end end return n end
check("the weekly PvP quests: one line for the three points, until all are done", weekly(60) == 1 and weekly(60, { [63340] = true }) == 1
  and weekly(60, { [63340] = true, [63341] = true, [63342] = true }) == 0)
local ask = GetAchievementInfo
GetAchievementInfo = function() return M.SECRET, M.SECRET, M.SECRET, M.SECRET end
check("a client that does not say which are done: no list", #easy(30, "MAGE", crafts) == 0)
GetAchievementInfo = ask

-- 8. The journey list: one line, only with a point to spend
local function journey() ns.C.journey, ns.C.legacyStale = nil, true; M.advance(1); tick(ns); return ns.C.lastJourney end
local function line() for _, l in ipairs(journey().lines) do if l.text:find("Legacy", 1, true) then return l end end end
has(2)
local l = line()
check("points to spend: the perk by name, why, and where", l and l.text == "2 Legacy points: Thrill of Adventure" and l.kind == "do" and l.hint:find("Each kill gives back", 1, true) ~= nil
  and l.hint:find("/coach legacy", 1, true) ~= nil, l and l.text)
for id, perk in pairs(data.perks) do
  for class in pairs(data.classes) do
    local hint = (perk.forClass and perk.forClass[class] or perk.does) .. " Press Y to take it. More: /coach legacy."
    if #hint > 150 then check(id .. " " .. class .. " explains itself in a few lines", false, #hint) end
  end
end
has(1)
check("one point", line().text == "Legacy point: Thrill of Adventure")
has(2, { [THRILL] = 2 })
check("nothing to spend: no line", line() == nil)
has(2, {}, { clicked = { [THRILL] = 2 } })
check("clicked, not applied: no line", line() == nil)
M.P.legacy = nil
check("no Legacy points: no line", line() == nil)
has(16, { [THRILL] = 5, [WELL_RESTED] = 5, [TALENTED] = 5, [MEDICINE] = 1 })
check("all spent: no line", line() == nil)
-- the events that tell of a change
has(2, { [THRILL] = 2 }); journey()
M.P.legacy.earned = 3; tick(ns)
check("between events the last reading stands", ns.C.legacy.earned == 2)
M.fire("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", 2503, 3, 2); tick(ns)
check("another faction is not ours", ns.C.legacy.earned == 2)
M.fire("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", 2802, 3, 2); M.advance(1); tick(ns)
check("a point earned: seen at once", ns.C.legacy.earned == 3)
M.P.legacy.ranks[THRILL] = 3
M.fire("TRAIT_CONFIG_UPDATED", 501188); M.advance(1); tick(ns)
check("a point applied: seen at once", ns.C.legacy.free == 0)
M.P.legacy.earned = 5; M.P.combat = true; ns.C.legacyStale = true
check("nothing is read in a fight", ns.C.legacyNow(M.now).earned == 3)
M.P.combat = false

-- 9. The page
has(4, { [THRILL] = 2 }); journey()
SlashCmdList.CLASSCOACH("legacy")
local page = ns.Window.frame.pages.legacy
local function look() M.advance(1); ns.C.legacyStale = true; page.scripts.OnUpdate(page, 0.6) end
check("/coach legacy opens it", page and page.shown and ns.Window.current == "legacy")
check("your points", page.numbers.words == "4 2 2" and page.points.text == "" and page.warning.words:find("One character can spend 16", 1, true) ~= nil, page.numbers.words)
check("the next perk, and why", page.nextHead.text == "Take now: Thrill of Adventure, rank 3 of 5" and page.nextWhy.text:find("Life Tap", 1, true) ~= nil, page.nextHead.text)
local r1, r2 = page.rows[1], page.rows[2]
check("the order, with what you have", r1.pill.shown and r1.now.text == "now" and r1.name.text == "Thrill of Adventure, rank 3 of 5" and r2.name.text == "Well Rested"
  and r2.later.text == "0 of 5" and not r2.pill.shown and page.rows[4].name.text == "Field Medicine" and page.rows[4].later.text == "0 of 1", r2.later.text)
check("the goal it picked, and why", page.reason.text:find("Picked for you: you are still leveling. So this is the list for leveling.", 1, true) == 1, page.reason.text)
check("a warning before you click", page.warning.words:find("Choose with care", 1, true) ~= nil and page.warning.words:find("about 10 gold", 1, true) ~= nil)
check("the easiest points", page.earnHead.text == "The easiest points for you now" and page.earn.words:find("dungeons for Novice", 1, true) ~= nil, page.earn.words)
M.P.legacy.ranks[THRILL] = 4; look()
check("a point spent while you read: it follows", page.nextHead.text == "With your next point: Thrill of Adventure, rank 5 of 5" and r1.now.text == "next", page.nextHead.text)
page.byKey.legacyGoal.step(1)
check("another goal: the picker writes it, the page follows", ClassCoachCharDB.legacyGoal == "level" and not page.reason.text:find("Picked for you", 1, true), page.reason.text)
for _ = 1, 3 do page.byKey.legacyGoal.step(1) end
check("...and another list", ClassCoachCharDB.legacyGoal == "crafter" and page.rows[1].name.text == "Working Overtime, rank 1 of 5" and page.warning.words:find("You also have: Thrill", 1, true) == nil, page.rows[1].name.text)
M.P.legacy.clicked = { [WELL_RESTED] = 1 }; look()
check("clicked, not applied: the page says to press Apply", page.points.text:find("press Apply", 1, true) ~= nil, page.points.text)
ns.Options.set(ClassCoachDB, ClassCoachCharDB, "legacyGoal", "group"); M.P.level = 60; ns.C.level = 60
has(16, { [WELL_RESTED] = 5, [TALENTED] = 5 }); look()
check("a Warlock buys no reagents: his own list", page.rows[4].name.text == "Reinforce" and page.rows[5].name.text == "Diplomat", page.rows[5].name.text)
ns.C.class = "PRIEST"; look()
check("Reinforce in two parts: the second says which ranks", page.rows[4].later.text == "0 of 3" and page.rows[5].name.text == "Reagent Economy" and page.rows[6].name.text == "Reinforce, ranks 4 to 5",
  page.rows[6].name.text)
ns.C.class = "WARLOCK"; look()
check("at 60: what to do about Talented", page.warning.words:find("Well Rested and Talented do nothing at level 60", 1, true) == 1, page.warning.words)
M.P.legacy.ranks[MEDICINE], M.P.legacy.ranks[THRILL] = 1, 5; look()
check("all 16 spent elsewhere: no row says it is next", page.nextHead.text == "All your points are spent" and not page.rows[1].pill.shown and page.rows[1].later.text == "0 of 2",
  page.nextHead.text)
ClassCoachCharDB.legacyGoal = "auto"; ns.C.level = 30; M.P.level = 30
M.P.legacy = nil; look()
check("no points yet: how to get the first, and no word about what you have", page.points.text:find("You have no Legacy points yet", 1, true) == 1 and page.nextHead.text == "With your first point: Thrill of Adventure"
  and page.rows[1].later.text == "5 points" and not page.rows[1].pill.shown, page.points.text)
C_MajorFactions.GetCurrentRenownLevel, real = function() return M.SECRET end, C_MajorFactions.GetCurrentRenownLevel
look()
check("the game says nothing at all: no claim, no error", page.points.text == "The game does not say what this character has spent." and page.rows[2].later.text == "5 points", page.points.text)
C_MajorFactions.GetCurrentRenownLevel = real
has(8, { [THRILL] = 5 }); M.P.combat = true; look()
check("opened in a fight: the last reading", page.points.text == "The game does not say what this character has spent.")
M.P.combat = false; look()
check("...and the new one after it", page.nextHead.text == "Take now: Well Rested, rank 1 of 5", page.nextHead.text)
ns.Window.close()

-- 10. It never spends one
local bought = 0
local buy = C_Traits.PurchaseRank
C_Traits.PurchaseRank = function(...) bought = bought + 1; return buy(...) end
has(16); journey(); SlashCmdList.CLASSCOACH("legacy"); look(); SlashCmdList.CLASSCOACH("check"); ns.Window.close()
check("the coach only advises", bought == 0 and next(M.P.legacy.ranks) == nil)
C_Traits.PurchaseRank = buy

-- 11. Talented moves the talent points of a level-up
check("a level-up brings a talent point from 10 on", not E.bringsTalent(9) and E.bringsTalent(10) and E.bringsTalent(60))
check("...with Talented from 5 on, and none in the last five", E.bringsTalent(5, 5) and not E.bringsTalent(4, 5) and E.bringsTalent(55, 5) and not E.bringsTalent(56, 5))
local function up(level, early) return table.concat(E.levelUp(ns.C.profile, level, "Suppression", early), " ") end
check("...and the level-up note follows", up(56, 5):find("Talent point", 1, true) == nil and up(7, 3):find("Talent point: Suppression", 1, true) ~= nil and up(7):find("Talent point", 1, true) == nil)

check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
