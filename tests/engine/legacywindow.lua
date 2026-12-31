-- The game's own Legacy window: the next perk is lit there, the ones after it are numbered, and a card beside it
-- lists them. Also that this card and the one of the talent window never stay behind without their window.
local T = ...
local M, check, tick, errors = T.M, T.check, T.tick, T.errors
local WELL_RESTED, THRILL, TALENTED, MEDICINE = 110301, 110296, 110298, 110303
local PROFESSIONS, ADVENTURE = 1187, 1188

M.player({ class = "WARLOCK", className = "Warlock", level = 30, mana = 300, maxMana = 300,
  spells = { [686] = { name = "Shadow Bolt", cost = 25 } }, book = { 686 } })
M.P.tree = { { name = "Suppression", max = 5, rank = 0 }, { name = "Improved Corruption", max = 5, rank = 0 } }
M.P.talentPoints = 1
ClassCoachDB, ClassCoachCharDB = nil, { welcomed = true }
local ns = T.frozen()
local L, E = ns.LegacyWindow, ns.Engine

local function has(earned, ranks, more)
  M.P.legacy = { earned = earned, ranks = ranks or {} }
  for k, v in pairs(more or {}) do M.P.legacy[k] = v end
end
local function look() M.advance(1.1); tick(ns) end
-- The marks on screen: "Next@110296 2@110303".
local function marks()
  local out = {}
  for _, m in ipairs(L.shown and L.holder.marks or {}) do if m.shown then out[#out + 1] = m.tag.text .. "@" .. rawget(m, "node") end end
  return table.concat(out, " ")
end
local function rows()
  local out = {}
  for _, r in ipairs(L.holder.card.rows) do if r.shown then out[#out + 1] = r.name.text .. " / " .. r.detail.text end end
  return table.concat(out, " | ")
end
local function line() local l = L.holder.card.line; return l.shown and l.text or "" end

-- 1. When there is a card
has(4, { [THRILL] = 2 })
look()
check("the window was never opened: nothing", not L.shown and L.holder == nil and L.describe() == "Legacy window: not opened yet this session", L.describe())
M.legacyWindow(false, ADVENTURE); look()
check("loaded and closed: nothing", not L.shown)
M.legacyWindow(true, ADVENTURE); look()
local card, glow = L.holder.card, L.holder.glow
check("open: the next perk is marked, and the later ones by the number of their line", marks() == "Next@" .. THRILL .. " 2@" .. WELL_RESTED .. " 3@" .. TALENTED .. " 4@" .. MEDICINE, marks())
check("a point to spend: the next perk glows", glow.shown and glow.target:GetNodeID() == THRILL)
check("the marks stand in the layer above the window and take no clicks", L.holder:GetFrameStrata() == "DIALOG" and L.holder:GetFrameLevel() == 20
  and glow:GetFrameStrata() == "DIALOG" and rawget(L.holder.marks[1], "mouse") == false and rawget(L.holder, "mouse") == false)
check("the card: the list, the points, the perks with their ranks", card.title.text == "Leveling" and card.progress.text == "2 of 16 points spent, 2 to spend now"
  and rows() == "Thrill of Adventure / Ranks 3 to 5: 2 now | Well Rested / Ranks 1 to 5 | Talented / Ranks 1 to 5 | Field Medicine / Rank 1 of 2", card.progress.text .. " // " .. rows())
check("nothing to warn about: no line", line() == "", line())
check("it never offers to spend a point", rawget(card, "learn") == nil)

-- 2. What the points do to it
has(3, { [THRILL] = 2 }, { clicked = { [THRILL] = 1 } }); look()
check("a perk you clicked counts, and the card says that it still waits", rows():find("Ranks 4 to 5: with your next point", 1, true) ~= nil and line():find("press Apply Changes", 1, true) ~= nil, rows() .. " // " .. line())
check("no point left: the Next tag, no glow", not glow.shown and marks():find("Next@" .. THRILL, 1, true) == 1, marks())
has(5, { [THRILL] = 4 }); look()
check("one rank left of a perk", rows():find("Thrill of Adventure / Rank 5 of 5: now", 1, true) == 1, rows())
has(16, { [THRILL] = 5, [WELL_RESTED] = 5, [TALENTED] = 5, [MEDICINE] = 1 }); look()
check("everything taken: no marks, and it says so", marks() == "" and not glow.shown and rows() == "" and line() == "All your points are spent.", marks() .. line())
has(4, { [110290] = 2 }); look()
check("points in another perk: one quiet warning", line():find("2 of your points are not on this list", 1, true) == 1, line())
M.P.legacy = nil; look()
check("the game does not say what you have: nothing is marked, and it says so", marks() == "" and rows() == "" and line():find("did not give your perks", 1, true) ~= nil, line())
ClassCoachCharDB.legacyGoal = "crafter"; has(1); look()
check("the goal you picked is the title", card.title.text == "Mostly crafting" and card.kicker.text == "Your Legacy points", card.title.text)
check("its perks are in a tree that is not on screen: no mark there, but where to look", not marks():find("Next", 1, true) and not glow.shown
  and line():find("Next is in the Professions tree", 1, true) == 1, marks() .. " // " .. line())
ClassCoachCharDB.legacyGoal = "auto"
for _, goal in ipairs(ns.LegacyData.goals) do
  for _, level in ipairs({ 10, 60 }) do
    for spent = 0, 16 do
      has(spent, {})
      local plan = E.legacy(ns.LegacyData, { level = level, class = "MAGE" }, ns.API.legacy(ns.LegacyData), goal.id)
      local sum = 0
      for _, r in ipairs(E.legacySchedule(plan, 99)) do sum = sum + r.toRank - r.fromRank + 1 end
      if sum ~= 16 then check(goal.id .. ": the lines hold the points this character may spend", false, sum) end
    end
  end
end

-- 3. Another tree, another tab: the marks go at once, also before the coach looks again
has(4, { [THRILL] = 2 }); look()
local function frame() L.holder.scripts.OnUpdate(L.holder, 0.02) end
frame()
check("nothing changed: the marks stay", marks():find("Next@" .. THRILL, 1, true) == 1 and glow.shown, marks())
M.legacyWindow(true, PROFESSIONS); frame()
check("another tree on the same buttons: no mark stays on the wrong perk", marks() == "" and not glow.shown and L.shown, marks())
look()
check("...and the card says where the next one is", line():find("Next is in the Adventure tree", 1, true) == 1, line())
M.legacyWindow(true, ADVENTURE); look()
M.legacyWindow(true, ADVENTURE, "challenges"); frame()
check("the tab with the challenges: the card goes at once", not L.shown and not L.holder.shown and not glow.shown)
M.legacyWindow(true, ADVENTURE); look()
check("back on the tree: the card too", L.shown and L.holder.shown and glow.shown)

-- 4. Its place
local where = M.legacyWindow(true, ADVENTURE); look()
check("beside the window and its tabs", card.where == "right" and card.point[2] == LegacySystemFrame and card.point[4] == 65, tostring(card.point[4]))
where.right = 1100; look()
check("no room at either side: in the corner without perks", card.where == "inside" and card.point[1] == "BOTTOMRIGHT", card.where)
where.right = 955
card.scripts.OnDragStart(card)
local before = card.point
look()
check("while you drag it the coach does not pull it back", card.point == before)
card.left, card.top = 50, 500
card.scripts.OnDragStop(card); look()
check("dragged: it stays there, and the build card has a place of its own", card.where == "yours" and ClassCoachDB.legacyCardPos[1] == 50 and ClassCoachDB.talentCardPos == nil, card.where)
M.legacyWindow(false, ADVENTURE); frame()
check("a dragged card goes with its window too", not L.shown and not L.holder.shown)
M.legacyWindow(true, ADVENTURE); look()
card.scripts.OnDragStart(card); card.left = 70
M.legacyWindow(false, ADVENTURE); frame()
check("closed while you hold the card: it goes, and keeps the place", not L.holder.shown and ClassCoachDB.legacyCardPos[1] == 70 and not rawget(card, "dragging"))
ClassCoachDB.talentCardPos = { 1, 2 }
SlashCmdList.CLASSCOACH("reset")
check("Put the panels back: both cards too", ClassCoachDB.legacyCardPos == nil and ClassCoachDB.talentCardPos == nil)
ClassCoachDB.legacyCardPos = { "x", 0 / 0 }; ns.Options.sanitize(ClassCoachDB, ClassCoachCharDB)
check("a damaged place is forgotten", ClassCoachDB.legacyCardPos == nil)
M.legacyWindow(true, ADVENTURE); look()
ClassCoachDB.talentMarks = false; look()
check("one setting for both windows", not L.shown and not L.holder.shown)
ClassCoachDB.talentMarks = true; look()

-- 5. The head: the painting of your class, or flat without the game's art
check("the card wears the painting of the class", card.painting.shown)
M.legacyWindow(false, ADVENTURE); look()

-- 6. The build card of the talent window went away only with the coach's refresh: not while that failed or was slow
local win = M.talentWindow(true); look()
local Talents = ns.Talents
check("the talent window is open: its card", Talents.shown and Talents.holder.shown and Talents.holder.card.painting.shown)
local real = E.next
E.next = function() error("a refresh that fails") end
win.open = false
look()
check("the refresh fails: so far nothing took the card away", Talents.holder.shown)
Talents.holder.scripts.OnUpdate(Talents.holder, 0.02)
check("...the card sees for itself that its window is gone", not Talents.shown and not Talents.holder.shown and not Talents.holder.glow.shown)
E.next = real
ClassCoachDB.log = nil
win.open = true; look()
check("open again: the card is back", Talents.shown and Talents.holder.shown)
PlayerSpellsFrame = nil
Talents.holder.scripts.OnUpdate(Talents.holder, 0.02)
check("no window at all: no card and no error", not Talents.holder.shown and errors() == 0)

-- 7. A client that lost its art
M.noArt = true
ClassCoachDB, ClassCoachCharDB = nil, { welcomed = true }
ns = T.frozen(); L, Talents = ns.LegacyWindow, ns.Talents
M.legacyWindow(true, ADVENTURE); M.talentWindow(true); look()
check("without the game's art: both cards, on a flat colour", L.holder.shown and Talents.holder.shown and not L.holder.card.painting.shown and not Talents.holder.card.painting.shown)
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " | "))
