-- Nothing ClassCoach draws lies over something else or is cut short: every page of the settings
-- window, "What to use", the ring in each state of the demo, the report, the copy window. The
-- game itself has the last word (/coach layout); this catches the mistake before it gets there.
local T = ...
local M = dofile("tests/geometry.lua")(T.M)
local check, tick, errors = T.check, T.tick, T.errors

M.player({ class = "PALADIN", className = "Paladin", level = 24, mana = 300, maxMana = 300,
  spells = { [635] = { name = "Holy Light", cost = 35 }, [21084] = { name = "Seal of Righteousness", cost = 20 }, [20271] = { name = "Judgement", cost = 20 },
    [19740] = { name = "Blessing of Might", cost = 20 }, [20217] = { name = "Blessing of Kings", cost = 20 }, [19742] = { name = "Blessing of Wisdom", cost = 20 } },
  book = { 635, 21084, 20271, 19740, 20217, 19742 }, actions = { [2] = 20271 }, bindings = { ACTIONBUTTON2 = "2" } })
M.P.bars = { false, false }
local ns = T.load()
tick(ns); M.advance(7); tick(ns)
local W = ns.Window

-- In a group the journey list stands beside the game's party frames, not on them (their place: 22 to 142 from the
-- left, from 147 under the top down, 63 a member; Blizzard_EditMode and PartyFrameTemplates of this client)
local list = ns.Journey.frame
local function onParty(high)
  M.screenHigh(high)
  local l, b, r, t = M.rect(list)
  return l < 142 and r > 22 and t > high - 147 - 4 * 63 and b < high - 147
end
check("alone the list stands at the left", (M.rect(list)) == 30, (M.rect(list)))
M.P.party = { { class = "PRIEST", role = "HEALER" } }; M.fire("GROUP_ROSTER_UPDATE")
for _, high in ipairs({ 768, 1080, 1200 }) do check("the journey list leaves the party frames free, " .. high .. " high", not onParty(high), (M.rect(list))) end
M.P.party = nil; M.fire("GROUP_ROSTER_UPDATE")
check("alone again: back at the left", (M.rect(list)) == 30 and onParty(1080))
M.screenHigh(768)
ClassCoachCharDB.journeyPos = { "TOPLEFT", "BOTTOMLEFT", 400, 700 }; ns.Journey.place()
M.P.party = { { class = "PRIEST" } }; M.fire("GROUP_ROSTER_UPDATE")
check("a list you dragged stays where you put it", (M.rect(list)) == 400, (M.rect(list)))
M.P.party = nil; M.fire("GROUP_ROSTER_UPDATE")

-- Another size: the ring keeps its middle, the list its corner
local function middle() local l, b, r, t = M.rect(ns.Panel.frame); return (l + r) / 2, (b + t) / 2 end
local function sizes(what, x, y)
  for _, size in ipairs({ 0.6, 1.6, 1 }) do
    ClassCoachDB.scale, ClassCoachDB.journeyScale = size, size
    ns.C.journey = nil; tick(ns)
    local mx, my = middle()
    check(what .. " at size " .. size .. ": it stays in its place", math.abs(mx - x) < 0.5 and math.abs(my - y) < 0.5, mx .. ", " .. my)
    local l, _, _, t = M.rect(list)
    check("the list at size " .. size .. " too", math.abs(l - 400) < 0.5 and math.abs(t - 700) < 0.5, l .. ", " .. t)
  end
end
local ring = ns.Panel.frame
sizes("the ring where it starts", 1365 / 2, 240)
ClassCoachDB.scale = 1.6; tick(ns)
ring:ClearAllPoints(); ring:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 600, 200)   -- as the game holds it after a drag
local atX, atY = middle()
ring.scripts.OnDragStop(ring)
sizes("the ring you dragged", atX, atY)
list:ClearAllPoints(); list:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 700); ClassCoachDB.journeyScale = 1.6; ns.C.journey = nil; tick(ns)
list:ClearAllPoints(); list:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 100, 450)
list.scripts.OnDragStop(list)
local _, _, _, top = M.rect(list)
check("a big list you drag stays where you let go", math.abs((M.rect(list)) - 160) < 0.5 and math.abs(top - 720) < 0.5, (M.rect(list)) .. ", " .. top)
ClassCoachDB.scale, ClassCoachDB.journeyScale, ClassCoachCharDB.focusPos, ClassCoachCharDB.journeyPos = 1, 1, nil, nil
ns.Panel.place(); ns.Journey.place(); ns.C.journey = nil; tick(ns)

-- The card of a level-up holds the longest name of a talent there is, with and without its button
for _, learn in ipairs({ false, true }) do
  ns.Talents.toast({ name = "Two-Handed Weapon Specialization", fromRank = 1, max = 5, known = true, due = true, node = 1 }, { learnNow = learn }, 20)
  local card = ns.Talents.toastFrame
  local what = learn and "with the button" or "without it"
  check("a long talent name is whole, " .. what, not card.name:IsTruncated() and card.learn.shown == learn)
  local _, floor, edge = M.rect(card)
  local _, detailBottom = M.rect(card.detail)
  local _, _, nameEdge = M.rect(card.name)
  check("...and all of it is on the card, " .. what, detailBottom >= floor + 4 and nameEdge <= (learn and (M.rect(card.learn)) or edge), detailBottom .. " / " .. floor)
  card:Hide()
end
-- "Quest in" with the longest name of a zone, and under it what matters now: neither lies over the other or the next line
for _, faction in ipairs({ "Alliance", "Horde" }) do
  for _, zone in ipairs(ns.JourneyData.zones[faction]) do
    for _, now in ipairs(ns.JourneyData.focus) do
      ns.Journey.render({ title = "Level 40", shown = 2, lines = { { kind = "where", text = "Quest in: " .. zone[3], why = now[3], hint = "x" }, { kind = "do", text = "Repair", hint = "x" } } })
      local _, nameBottom = M.rect(list.rows[1].label)
      local _, whyBottom, _, whyTop = M.rect(list.why)
      local _, _, _, headTop = M.rect(list.doHead)
      if whyTop > nameBottom or headTop > whyBottom or list.rows[1].label:IsTruncated() then
        check(zone[3] .. " / " .. now[3] .. ": each text has its own place", false, ("%s > %s, %s > %s"):format(whyTop, nameBottom, headTop, whyBottom))
      end
    end
  end
end
list:Hide()   -- the journey list cuts long lines on purpose; its tooltip has them whole

local function fits(what)
  local issues = ns.Style.layoutCheck()
  check(what .. ": every text fits", #issues == 0, table.concat(issues, " | "))
end
-- A text or a button of a page that sticks out of the page to the right would be cut off by the window.
local function inside(what, page)
  local _, _, edge = M.rect(page)
  local worst = 0
  for _, w in ipairs(M.widgets) do
    local up = w
    while up and up ~= page and up ~= UIParent do up = up:GetParent() end
    if up == page and w:IsVisible() then worst = math.max(worst, (select(3, M.rect(w)) or 0) - edge) end
  end
  check(what .. ": nothing sticks out of the window", worst <= 0.5, worst)
  for _, b in ipairs(M.widgets) do
    local label = b.kind == "Button" and b:IsVisible() and rawget(b, "edges") and b.label   -- only Style.button has edges
    if label and label:GetStringWidth() > b:GetWidth() - 10 then check(what .. ": the button is wide enough for " .. label.text, false, label:GetStringWidth()) end
  end
end

ns.C.profile.sources = {
  { site = "Icy Veins", url = "x", read = "2026-12-27", updated = "2026-12-20", for_ = "leveling and rotation" },
  { site = "Warcraft Tavern", url = "y", read = "2026-12-27", for_ = "blessings, auras and what to do in a group of five" } }
-- longer than any profile should write: the page must still hold it
local LONG = "From level 40, as a tank, or when you are unsure which one is best for you: 10% more of every stat, for you and for the others."
ns.C.profile.choices = {
  { id = "blessing", name = "Blessing", of = { "Blessing of Might", "Blessing of Kings", "Blessing of Wisdom", "Blessing of Protection" },
    pick = function() return "Blessing of Kings", "Alone as Retribution: more damage with every hit, and it costs you nothing in the fight itself." end,
    rows = { { "Blessing of Might", LONG }, { "Blessing of Kings", "Short." }, { "Blessing of Wisdom", "Short." }, { "Blessing of Protection", LONG } },
    note = "Blessing of Freedom and Blessing of Protection replace it: cast it again after the fight, before the next pull." },
  { id = "seal", name = "Seal", kind = "info", of = { "Seal of Righteousness" }, pick = function() return "Seal of Righteousness", "Good." end,
    rows = { { "Seal of Righteousness", "Good." } } } }
M.P.buffs = { ["Blessing of Might"] = true }
M.fire("UNIT_AURA", "player"); M.advance(1); tick(ns)
check("the page has its families", #ns.Engine.choices(ns.C.profile, ns.C.lastState) == 2)
for _, info in ipairs(W.PAGES) do
  local page = W.show(info.id)
  tick(ns)
  fits(info.name); inside(info.name, page)
  W.scrollBy(9999)
  local _, bottom = M.rect(page)
  local _, floor = M.rect(W.frame.scroll)
  check(info.name .. ": the whole page can be scrolled into view", bottom >= floor - 1, bottom - floor)
end
W.show("start")

-- the longest that page gets: points elsewhere, two perks that fade, and long challenges
M.P.legacy = { earned = 16, ranks = { [110301] = 5, [110298] = 5 } }
for _, level in ipairs({ 24, 60 }) do
  ns.C.level = level
  for _ = 1, 9 do
    ns.C.legacyStale = true
    local page = W.show("legacy")
    fits("Legacy points, level " .. level .. ", " .. ClassCoachCharDB.legacyGoal); inside("Legacy points", page)
    page.byKey.legacyGoal.step(1)
  end
end
ns.C.level, M.P.legacy = 24, nil

local share = W.show("share")
share.inBox:SetText("ClassCoach1 showMana=off readyAlpha=20 lantern=off threat=off smartDots=off spellbookGlow=off remindSupplies=off remindProfessions=off")
for _, b in ipairs(M.frames) do if rawget(b, "label") and b.label.text == "Use these settings" then b.scripts.OnClick(b) end end
check("a line of an older version: the settings that are gone are named, not all of them", share.result.text:find("smartDots and 3 more", 1, true) ~= nil, share.result.text)
fits("a shared line of an older version")

local _, windowBottom = M.rect(W.frame)
local _, _, _, ringTop = M.rect(ns.Panel.frame)
check("the window does not cover the ring", windowBottom > ringTop, windowBottom .. " / " .. ringTop)

SlashCmdList.CLASSCOACH("demo")
for i = 1, 7 do
  M.advance(3.6); tick(ns); fits("demo " .. i)
  local _, noteBottom = M.rect(ns.Panel.frame.note)
  for _, d in ipairs(ns.Panel.frame.dotIcons) do
    local _, _, _, top = M.rect(d)
    if d:IsVisible() then check("demo " .. i .. ": the plate stands over the debuff icons", noteBottom >= top, noteBottom .. " / " .. top) end
  end
end
SlashCmdList.CLASSCOACH("demo"); W.close()
ns.Panel.flash({ "Defias Pillager: 23s, 7 casts, 61% of your mana.", "Seal of Righteousness ran out twice while you were still fighting: cast it again before you judge.",
  "Next fight: cast Judgement as soon as the Seal is on.", "(2 more: /coach last)" })
tick(ns); fits("the fight report")
SlashCmdList.CLASSCOACH("debug"); fits("the report of a mistake")
check("no errors logged", errors() == 0, table.concat(ClassCoachDB.log or {}, " | "))
