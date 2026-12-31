-- Two pages of the window that teach instead of set: "How you fight" (your own spells, in the order the coach
-- looks at them, each with why) and "Your road" (what comes at the next levels, and what it is good for).
-- Everything on them is the profile's own advice, so they can never say something else than the ring.
local _, ns = ...

local Learn = {}
ns.Learn = Learn

local S, C = ns.Style, ns.Style.COLORS
local ICON = 30

local function ink(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

-- One line: a picture, a name, why, and something at its right end or before it.
local function newLine(page, level)
  local l = CreateFrame("Frame", nil, page)
  l:SetWidth(ns.Window.WIDTH)
  local x = level and 42 or 0
  if level then
    l.disc = S.disc(l, 32)
    l.disc:SetPoint("TOPLEFT", 0, 0)
  else
    l.key = S.badge(l, 20)
    l.key:SetPoint("TOPRIGHT", -8, -5)
  end
  l.icon = S.icon(l, ICON)
  l.icon:SetPoint("TOPLEFT", x + 1, -1)
  l.name = S.text(l, 13.5, level and C.ink or C.page)
  l.name:SetPoint("TOPLEFT", x + ICON + 12, 0)
  l.why = S.text(l, 12, level and C.muted or C.page)
  l.why:SetPoint("TOPLEFT", l.name, "BOTTOMLEFT", 0, -3)
  for _, fs in ipairs({ l.name, l.why }) do fs:SetWidth(ns.Window.WIDTH - x - ICON - 12 - (level and 6 or 52)); fs:SetWordWrap(true) end
  if not level then
    -- dark ink on parchment: the shadow the game gives its fonts makes it look smeared
    for _, fs in ipairs({ l.name, l.why }) do fs:SetShadowColor(0, 0, 0, 0) end
  end
  return l
end

-- Fills the page's lines from its list; the rest is hidden. Returns them for page.flow.
local function fill(page, lines, list, level, flow)
  for i = 1, math.max(#list, #lines) do
    local l, item = lines[i] or newLine(page, level), list[i]
    lines[i] = l
    l:SetShown(item ~= nil)
    if item then
      l.icon.set(item.icon)
      l.name:SetText(item.label or item.text)
      l.why:SetText(item.why or item.hint or "")
      if level then l.disc.set(item.level) else S.setBadge(l.key, item.keybind) end
      l:SetHeight(math.max(ICON + 2, (l.name:GetStringHeight() or 14) + 3 + (l.why:GetStringHeight() or 12)))
      flow[#flow + 1] = { l, 0, 11, frame = true }
    end
  end
end

local function signature(...)
  local out = {}
  for _, list in ipairs({ ... }) do for _, item in ipairs(list) do out[#out + 1] = (item.label or item.text) .. (item.why or item.hint or "") .. (item.keybind or "") end end
  return table.concat(out, ";") .. tostring(ns.C.level)
end

local function withKeys(list)
  for _, item in ipairs(list) do item.keybind = ns.C.keys and ns.C.keys[item.label] or nil end
  return list
end

-- Asking the ring in a thousand moments takes a blink: only again when what you know, wear or have as talents changed, never in a fight.
local function lessons(page, profile, s)
  local known, talents = {}, {}
  for key in pairs(s.spells) do known[#known + 1] = key end
  table.sort(known)
  for name, t in pairs(s.talents and s.talents.byName or {}) do talents[#talents + 1] = name .. tostring(t.rank) end
  table.sort(talents)
  local about = table.concat({ profile.class, profile.spec, s.level, table.concat(known, ","), table.concat(talents, ","), tostring(s.mainHand), tostring(s.offHandType),
    tostring(s.twoHand), tostring(s.hasWand), tostring(s.hasPet), tostring(s.givenRole) }, ";")
  if page.known ~= about and not (s.inCombat and page.pulls) then
    page.known = about
    page.pulls, page.fights = ns.Engine.lessons(profile, s, profile.opener), ns.Engine.lessons(profile, s, profile.priority)
    page.heals = ns.Engine.heals(profile, s)
  end
  return withKeys(page.pulls), withKeys(page.fights), withKeys(page.heals)
end

local function updateFight(page)
  local profile, s = ns.C.profile, ns.C.lastState
  if not profile or not s then return end
  local pull, fight, heal = lessons(page, profile, s)
  local known, card = pcall(ns.Engine.groupCard, profile, s, ns.JourneyData.jobs)
  local job = known and table.concat(card.lines, "\n") or ""
  local sig = signature(pull, fight, heal) .. job
  if sig == page.signature then return end
  page.signature = sig
  page.pullHead:SetText(#pull > 0 and "To begin" or "")
  page.fightHead:SetText(#fight > 0 and (#heal > 0 and "In the fight, when nobody needs a heal" or "In the fight") or "")
  page.healHead:SetText(#heal > 0 and "When a friend is hurt: click that player, then" or "")
  page.jobHead:SetText(job ~= "" and "In a dungeon group: " .. card.name or "")
  page.job.set(job)
  page.flow = { { page.title, 0, 3 }, { page.about, 0, 14 }, { page.pullHead, 0, 8 } }
  fill(page, page.pull, pull, false, page.flow)
  page.flow[#page.flow + 1] = { page.healHead, 0, 8 }
  fill(page, page.heal, heal, false, page.flow)
  page.flow[#page.flow + 1] = { page.fightHead, 0, 8 }
  fill(page, page.fight, fight, false, page.flow)
  page.flow[#page.flow + 1] = { page.jobHead, 0, 8 }
  page.flow[#page.flow + 1] = { page.job, 0, 20, list = true }
  ns.Window.arrange(page)
end

function Learn.page(content)
  local Window = ns.Window
  local page = Window.newPage(content)
  page.pull, page.heal, page.fight = {}, {}, {}
  page.title = Window.para(page, 0, 0, "How you fight", 17, C.seal)
  page.about = Window.para(page, 0, 0, "Your spells, in the order the coach looks at them. The first one that fits the moment is on the ring.", 12, C.page, Window.WIDTH - 20)
  page.pullHead = Window.para(page, 0, 0, "", 14, C.seal)
  page.healHead = Window.para(page, 0, 0, "", 14, C.seal)
  page.fightHead = Window.para(page, 0, 0, "", 14, C.seal)
  page.jobHead = Window.para(page, 0, 0, "", 14, C.seal)
  page.job = S.list(page, Window.WIDTH - 20, { dot = C.seal, head = C.page, text = C.page, flat = true })
  for _, fs in ipairs({ page.title, page.about, page.pullHead, page.healHead, page.fightHead, page.jobHead }) do fs:SetShadowColor(0, 0, 0, 0) end
  page.update = updateFight
  return Window.live(page)
end

local function updateRoad(page)
  local profile, s = ns.C.profile, ns.C.lastState
  if not profile or not s then return end
  local list = ns.Engine.road(profile, s, ns.C.journeyOptions(), 12)
  local sig = signature(list)
  if sig == page.signature then return end
  page.signature = sig
  page.about:SetText(#list > 0 and "What comes at the next levels, and what it is good for." or "You have reached the end of it. The journey list says what is left to do at your level.")
  ink(page.about, C.muted)
  page.flow = { { page.title, 0, 3 }, { page.about, 0, 14 } }
  fill(page, page.lines, list, true, page.flow)
  ns.Window.arrange(page)
end

function Learn.road(content)
  local Window = ns.Window
  local page = Window.newPage(content)
  page.lines = {}
  page.title = Window.para(page, 0, 0, "Your road", 17, C.accent)
  page.about = Window.para(page, 0, 0, "", 12, C.muted)
  page.update = updateRoad
  return Window.live(page)
end
