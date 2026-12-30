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
ns.Journey.frame:Hide()   -- the journey list cuts long lines on purpose; its tooltip has them whole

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
W.listen(true); fits("the setup page waiting for a key"); W.listen(false)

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
