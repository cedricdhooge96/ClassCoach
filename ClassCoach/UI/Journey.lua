-- The journey list: everything outside the fight. Your level and where to be on top, then the one thing to do now
-- as a card with a button, a few more lines, and your road: what comes at the next levels. A click opens a line where
-- it stands, the last line opens the whole list, and the minus folds it away to one strip.
-- The engine puts the lines in order (Engine.journey); what is shown of them is decided here.
-- In combat it is not redrawn: it stays as it was before the pull.
local _, ns = ...

local Journey = {}
ns.Journey = Journey

local WIDTH, PAD = 264, 12
local DISC, CARD_ICON, ICON = 34, 38, 22
local FEW_ROWS, FEW_STOPS = 2, 1   -- under the card, while the list is not opened
local MOST = 20                    -- lines it can draw
local OPEN_SHARE = 0.72            -- of the screen's height, at most: opened, the list may cover the chat, but not everything

local function inCombat() return ns.API.inCombat() end

-- A click that changes the list. Not in a fight: the list stands still then. Nor by letting go of a drag: nobody
-- could check yet whether this client still sends the click of a button that was dragged.
local function redraw(change)
  if inCombat() or Journey.dragging or GetTime() < (Journey.dragged or 0) + 0.2 then return end
  change()
  ns.Style.hideTooltip()   -- another line comes under the mouse
  ns.C.journey = nil
  ns.C.refreshNow()
end
local function putAway(key, away)
  Journey.charDB.putAway[key] = away or nil
end

local function dragsTheList(f, list)
  local S = ns.Style
  f:RegisterForDrag("LeftButton")
  S.on(f, "OnDragStart", function() local s = list:GetScript("OnDragStart"); if s then s(list) end end)
  S.on(f, "OnDragStop", function() local s = list:GetScript("OnDragStop"); if s then s(list) end end)
end

-- One line: a picture (and the level it comes at), its words, and under them the advice once you open it.
local function row(list)
  local S = ns.Style
  local C = S.COLORS
  local r = CreateFrame("Button", nil, list)
  r:SetWidth(WIDTH - 2)
  r.lit = r:CreateTexture(nil, "BACKGROUND")
  r.lit:SetAllPoints()
  r.lit:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.08)
  r.lit:Hide()
  r.disc = S.disc(r, 28)
  r.disc:SetPoint("TOPLEFT", PAD - 3, -2)
  r.icon = S.icon(r, ICON)
  r.label = S.text(r, 12, C.ink)
  r.label:SetWordWrap(true)
  r.label:SetMaxLines(2)
  r.body = S.text(r, 11, C.muted)
  r.body:SetWordWrap(true)
  r.body:SetPoint("TOPLEFT", r.label, "BOTTOMLEFT", 0, -3)
  r.sign = S.text(r, 13.5, C.accent)
  r.sign:SetPoint("TOPRIGHT", -PAD, -4)
  S.on(r, "OnEnter", function(self) self.lit:Show(); S.tooltip(self) end)
  S.on(r, "OnLeave", function(self) self.lit:Hide(); S.hideTooltip() end)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  S.on(r, "OnClick", function(self, button)
    if self.back then
      if button ~= "RightButton" then redraw(function() putAway(self.back, nil) end) end
    elseif button == "RightButton" then
      if self.key then redraw(function() putAway(self.key, true) end) end
    elseif self.opens then
      redraw(function() Journey.opened = Journey.opened ~= self.opens and self.opens or nil end)
    end
  end)
  dragsTheList(r, list)
  return r
end

-- "Quest in: Duskwood" is made for a list of anything; beside your level, or under "After that", the place says enough.
local function short(text)
  return (text:gsub("^Quest in: ", ""):gsub("^At 60: ", ""):gsub("^%l", string.upper))
end

-- Fills a line and returns its height. level: it stands on your road. aside: you put it away, and a click brings it back.
local function fillRow(r, item, level, aside)
  local open = Journey.opened == item.text
  local left = PAD + (level and 34 or 0)
  r.disc:SetShown(level ~= nil)
  if level then r.disc.set(level) end
  r.icon:ClearAllPoints()
  r.icon:SetPoint("TOPLEFT", left, level and -5 or -3)
  r.icon.set(item.icon)
  local x = left + ICON + 9
  r.label:ClearAllPoints()
  r.label:SetPoint("TOPLEFT", x, level and -9 or -7)
  r.label:SetWidth(WIDTH - x - PAD - (aside and 40 or 16))
  r.label:SetText(level and item.short or short(item.text))
  local ink = aside and ns.Style.COLORS.muted or ns.Style.COLORS.ink
  r.label:SetTextColor(ink[1], ink[2], ink[3])
  r.icon.picture:SetDesaturated(aside == true)
  local advice = open and item.hint or ""
  r.body:SetWidth(WIDTH - x - PAD)
  r.body:SetText(advice)
  r.body:SetShown(advice ~= "")
  r.sign:SetText(not item.hint and "" or open and "-" or "+")
  r.title, r.key, r.opens = item.text, item.key, item.hint and item.text or nil
  r.hint = not open and item.hint or nil   -- opened, it stands there already
  r.leftClick = item.hint and (open and "close it" or "read it here") or nil
  r.rightClick = item.key and "put this away for this character"
  r.back = aside and item.key or nil
  if aside then
    r.sign:SetText("Back")
    r.opens, r.hint, r.leftClick, r.rightClick = nil, item.hint, "put it back on your list", nil
  end
  local height = math.max(level and 32 or 28, (r.label:GetStringHeight() or 12) + 14)
  if advice ~= "" then height = height + (r.body:GetStringHeight() or 12) + 5 end
  r:SetHeight(height)
  return height
end

local function makeCard(list)
  local S = ns.Style
  local C = S.COLORS
  local c = CreateFrame("Button", nil, list)
  c:SetWidth(WIDTH - 12)
  S.plate(c)
  c.icon = S.icon(c, CARD_ICON)
  c.icon:SetPoint("TOPLEFT", 14, -14)
  local x = 14 + CARD_ICON + 11
  c.title_ = S.text(c, 14, C.accent)
  c.title_:SetPoint("TOPLEFT", x, -13)
  c.label = c.title_
  c.body = S.text(c, 12, C.ink)
  c.body:SetPoint("TOPLEFT", c.label, "BOTTOMLEFT", 0, -4)
  for _, fs in ipairs({ c.label, c.body }) do fs:SetWidth(WIDTH - 12 - x - 14); fs:SetWordWrap(true) end
  c.act = S.button(c, "", 120)
  S.on(c.act, "OnClick", function(self) if self.run and not inCombat() then ns.C.run(self.run) end end)
  c.later = S.link(c, "Later")
  S.on(c.later, "OnClick", function() redraw(function() Journey.later[c.about] = true end) end)
  c:RegisterForClicks("RightButtonUp")
  S.on(c, "OnClick", function(self) if self.key then redraw(function() putAway(self.key, true) end) end end)
  S.on(c, "OnEnter", function(self) if self.key then S.tooltip(self) end end)
  S.on(c, "OnLeave", S.hideTooltip)
  dragsTheList(c, list)
  return c
end

local function fillCard(c, item, others)
  c.about, c.key, c.title, c.rightClick = item.text, item.key, item.text, "put this away for this character"
  c.icon.set(item.icon)
  c.label:SetText(item.text)
  c.body:SetText(item.hint or "")
  local y = -13 - math.max(CARD_ICON, (c.label:GetStringHeight() or 14) + 4 + (c.body:GetStringHeight() or 12)) - 8
  -- a spell can only be cast by the game's own kind of button: that one lies over this one (UI/Click.lua)
  local casts = item.spell and Journey.db.clickable ~= false and item.spell or nil
  c.act.run, c.act.casts = item.run, casts
  local does = casts or item.run and item.does or nil
  c.act:SetShown(does ~= nil)
  c.act:ClearAllPoints()
  c.act:SetPoint("TOPLEFT", 12, y)
  if does then
    c.act.label:SetText(does)
    c.act:SetWidth(math.max(90, (c.act.label:GetStringWidth() or 60) + 34))
  end
  c.later:SetShown(others)
  c.later:ClearAllPoints()
  c.later:SetPoint("TOPLEFT", does and 12 + c.act:GetWidth() + 12 or 16, y)
  if does or others then y = y - 26 - 2 end
  c:SetHeight(-y + 8)
  return -y + 8
end

function Journey.create(charDB, db)
  if Journey.frame then return Journey.frame end
  local S = ns.Style
  local C = S.COLORS
  local f = CreateFrame("Frame", "ClassCoachJourney", UIParent)
  Journey.frame, Journey.charDB, Journey.db = f, charDB, db
  Journey.later = {}
  f:SetSize(WIDTH, 60)
  f:SetFrameStrata("LOW")   -- below the action bars, like the coach
  f:SetClampedToScreen(true)
  S.panel(f)
  S.apply(f, db, db.journeyScale)
  Journey.place()
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  S.on(f, "OnDragStart", function(self) if not db.locked then Journey.dragging = true; self:StartMoving() end end)
  S.on(f, "OnDragStop", function(self)
    self:StopMovingOrSizing()
    Journey.dragging, Journey.dragged = nil, GetTime()
    charDB.journeyPos = S.pin(self) or charDB.journeyPos
  end)

  -- where to be: the level, the place, how far you are in this level
  f.head = CreateFrame("Button", nil, f)
  f.head:SetPoint("TOPLEFT")
  f.head:SetWidth(WIDTH - 30)
  f.disc = S.disc(f.head, DISC)
  f.disc:SetPoint("TOPLEFT", PAD, -10)
  f.title = S.text(f.head, 13.5, C.ink)
  f.title:SetPoint("TOPLEFT", PAD + DISC + 10, -10)
  f.title:SetWidth(WIDTH - PAD - DISC - 10 - 34)
  f.title:SetWordWrap(true)
  f.barText = S.text(f.head, 11, C.muted)
  f.barText:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
  S.on(f.head, "OnEnter", S.tooltip)
  S.on(f.head, "OnLeave", S.hideTooltip)
  f.head:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  S.on(f.head, "OnClick", function(self, button)
    if button == "RightButton" then
      if self.key then redraw(function() putAway(self.key, true) end) end
    elseif charDB.folded then redraw(function() charDB.folded = nil end) end
  end)
  dragsTheList(f.head, f)
  f.stripIcon = S.icon(f.head, ICON)
  f.stripIcon:SetPoint("TOPLEFT", PAD + DISC + 10, -16)
  f.count = S.text(f, 13.5, C.accent)
  f.count:SetPoint("TOPRIGHT", -PAD, -20)
  f.fold = S.link(f, "-", 17, C.accent)
  f.fold:SetPoint("TOPRIGHT", -4, -12)
  f.fold.title, f.fold.hint = "Fold the list away", "One strip stays: your level and the next thing to do. Click it to open the list again."
  S.on(f.fold, "OnClick", function() redraw(function() charDB.folded = true end) end)

  local bar = CreateFrame("StatusBar", nil, f)
  bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  bar:SetMinMaxValues(0, 100)
  bar:SetSize(WIDTH - 2 * PAD, 4)
  pcall(bar.SetStatusBarColor, bar, C.xp[1], C.xp[2], C.xp[3])
  local bg = bar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.165, 0.114, 0.063, 1)
  -- rested XP: a lighter band from where you are, as far as the rest bonus reaches (as the game's own XP bar shows it)
  local rested = bar:CreateTexture(nil, "BORDER")
  rested:SetColorTexture(C.rested[1], C.rested[2], C.rested[3], 0.55)
  rested:SetPoint("TOP")
  rested:SetPoint("BOTTOM")
  rested:Hide()
  f.bar, f.restedBand = bar, rested
  f.why = S.text(f, 11, C.muted)
  f.why:SetWidth(WIDTH - 2 * PAD)
  f.why:SetWordWrap(true)

  f.card = makeCard(f)
  f.heads = {}
  for _, name in ipairs({ "goals", "road", "know", "aside" }) do f.heads[name] = S.header(f, WIDTH - 6) end
  f.heads.goals.text:SetText("After that")
  f.heads.road.text:SetText("Your road")
  f.heads.know.text:SetText("Good to know")
  f.heads.aside.text:SetText("Put away")
  f.rows = {}
  for i = 1, MOST do f.rows[i] = row(f) end
  f.allSet = S.text(f, 13.5, C.ok)
  f.allSet:SetText("All set. Go quest.")

  f.more = S.link(f, "", 12, C.accent)
  f.more.label:ClearAllPoints()
  f.more.label:SetPoint("LEFT", PAD, 0)
  f.more:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  S.on(f.more, "OnClick", function(self, button)
    if button == "RightButton" then
      local keys = self.away or {}
      if #keys > 0 then redraw(function() for _, key in ipairs(keys) do putAway(key, nil) end end) end
    elseif self.leftClick then
      redraw(function() Journey.open = not Journey.open end)
    end
  end)
  S.on(f.more, "OnEnter", function(self) self.label:SetTextColor(1, 1, 1); S.tooltip(self) end)
  S.on(f.more, "OnLeave", function(self) self.label:SetTextColor(C.accent[1], C.accent[2], C.accent[3]); S.hideTooltip() end)
  dragsTheList(f.more, f)

  if db.journey == false then f:Hide() end
  return f
end

-- Its own spot on screen: it never follows the coach panel. Drag it anywhere.
local ALONE, GROUPED = 30, 160   -- how far from the left; the game's party frames stand at 22 to 142
function Journey.place()
  local f = Journey.frame
  if not f then return end
  local pos = Journey.charDB.journeyPos
  Journey.repin = ns.Style.unpinned(pos)
  Journey.grouped = ns.API.inGroup()
  -- high enough that a list that is not opened ends above the game's default chat window (its top edge is at 315 of 768)
  ns.Style.put(f, pos or { "TOPLEFT", "LEFT", Journey.grouped and GROUPED or ALONE, 330 })
end

-- In a group the list would lie over your group's health, and take the clicks on them. Not beside
-- them all the time: there it is under the settings window, which a player alone opens far more
-- often. A list you dragged stays where you put it.
function Journey.makeRoom()
  if Journey.frame and Journey.charDB.journeyPos == nil and ns.API.inGroup() ~= Journey.grouped then Journey.place() end
end

local function drawXP(f, xp)
  f.bar:SetShown(xp ~= nil)
  if not xp then return end
  -- the bar slides to its new value where the client can (Forever's documentation lists it), else it jumps
  local smooth = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
  if not (smooth and pcall(f.bar.SetValue, f.bar, xp.pct, smooth)) then f.bar:SetValue(xp.pct) end
  local from = math.max(0, math.min(100, xp.pct))
  local reach = math.min(100 - from, math.max(0, xp.restedPct or 0))
  f.restedBand:SetShown(reach > 0.5)
  if reach > 0.5 then
    local width = WIDTH - 2 * PAD
    f.restedBand:SetPoint("LEFT", f.bar, "LEFT", width * from / 100, 0)
    f.restedBand:SetWidth(width * reach / 100)
  end
end

local function headline(where, view)
  return where and short(where.text) or view.title or ""
end

-- What you put off with "Later" comes after the rest, until all of it was put off once.
local function laterLast(list)
  local first, last = {}, {}
  for _, item in ipairs(list) do
    local to = Journey.later[item.text] and last or first
    to[#to + 1] = item
  end
  if #first == 0 then Journey.later = {} return last end
  for _, item in ipairs(last) do first[#first + 1] = item end
  return first
end

-- view = { title, level, inCombat, xp = { pct, restedPct, resting }, lines = { { kind, text, hint, icon, why, key, level, short, spell, run, does } },
--          goals = the same, away = { key }, aside = the lines of those keys }: see Engine.journey.
function Journey.render(view)
  local f = Journey.frame
  if not f then return end
  local db = Journey.db
  -- In combat the game hides most of what this panel reads, so it is not redrawn.
  -- It stays up showing what it showed before the pull.
  -- (After a reload in the middle of a fight there is nothing to show until the fight ends.)
  if view.inCombat and db.journey ~= false and Journey.drawn then
    f:SetFrameStrata("LOW")   -- opened it lay over the chat and your own health: not in a fight
    if Journey.visible ~= true then f:Show(); Journey.visible = true end
    return
  end
  local wanted = db.journey ~= false and not view.inCombat
  if not wanted then
    if Journey.visible ~= false then f:Hide(); Journey.visible = false end
    return
  end
  if Journey.visible ~= true then f:Show(); Journey.visible = true end
  local scale = f.skinScale
  ns.Style.apply(f, Journey.db, Journey.db.journeyScale)
  if f.skinScale ~= scale then Journey.place() end
  if Journey.repin then
    local pinned = ns.Style.pin(f)
    if pinned then Journey.charDB.journeyPos = pinned; Journey.repin = false end
  end

  local where, todo, road, know = nil, {}, {}, {}
  for _, item in ipairs(view.lines or {}) do
    if item.kind == "where" then where = where or item
    elseif item.kind == "do" then todo[#todo + 1] = item
    elseif item.level then road[#road + 1] = item
    else know[#know + 1] = item end
  end
  todo = laterLast(todo)
  local goals = view.goals or {}
  local aside = view.aside or {}
  local folded = Journey.charDB.folded == true
  local now = todo[1]

  -- the head, which is all there is of a folded list
  local xp = view.xp
  f.disc.set(view.level or (view.title or ""):match("%d+") or "", true)
  f.head.title, f.head.hint, f.head.key = where and where.text or nil, where and where.hint or nil, where and where.key or nil
  f.head.leftClick = folded and "open the list" or nil
  f.head.rightClick = not folded and where and where.key and "put this away for this character" or nil
  f.stripIcon:SetShown(folded)
  f.fold:SetShown(not folded)
  f.count:SetText(folded and #todo > 0 and tostring(#todo) or "")
  f.title:ClearAllPoints()
  if folded then
    f.stripIcon.set(now and now.icon or where and where.icon)
    f.title:SetPoint("LEFT", f.stripIcon, "RIGHT", 9, 0)
    f.title:SetWidth(WIDTH - PAD - DISC - 10 - ICON - 9 - 34)
    f.title:SetText(now and now.text or headline(where, view))
    f.barText:SetText("")
  else
    f.title:SetPoint("TOPLEFT", PAD + DISC + 10, -10)
    f.title:SetWidth(WIDTH - PAD - DISC - 10 - 34)
    f.title:SetText(headline(where, view))
    local rested = xp and xp.restedPct or 0
    f.barText:SetText(not xp and "" or rested > 0 and ("%d%% of this level, rested %d%%"):format(math.floor(xp.pct), math.floor(rested + 0.5))
      or ("%d%% of this level, not rested"):format(math.floor(xp.pct)))
  end
  local headHeight = math.max(DISC, (f.title:GetStringHeight() or 14) + (f.barText:GetText() ~= "" and 3 + (f.barText:GetStringHeight() or 11) or 0)) + 20
  f.head:SetHeight(headHeight)
  local y = -headHeight + 2

  drawXP(f, not folded and xp or nil)
  if not folded and xp then
    f.bar:ClearAllPoints()
    f.bar:SetPoint("TOPLEFT", PAD, y)
    y = y - 4 - 8
  end
  local why = not folded and where and where.why or ""
  f.why:SetText(why)
  f.why:SetShown(why ~= "")
  if why ~= "" then
    f.why:ClearAllPoints()
    f.why:SetPoint("TOPLEFT", PAD, y)
    y = y - (f.why:GetStringHeight() or 11) - 10
  end

  f.card:SetShown(not folded and now ~= nil)
  if not folded and now then
    f.card:ClearAllPoints()
    f.card:SetPoint("TOPLEFT", 6, y)
    y = y - fillCard(f.card, now, #todo > 1) - 8
  end

  local all = #todo + #road + #know + #goals
  local open = Journey.open == true and not folded
  f:SetFrameStrata(open and "HIGH" or "LOW")
  if open then f.panelBg:SetAlpha(1); f.skinAlpha = nil end   -- over the chat its lines would show through; Style.apply sets your own choice again
  local floor = -(UIParent:GetHeight() * OPEN_SHARE / ns.Style.scale(f))
  local used, drawn, rest = 0, now and 1 or 0, {}
  -- a part of the list: its head, and as many of its lines as `few`, or as the screen holds when it is open
  local function part(list, head, few, from)
    local shown = 0
    for i = from or 1, #list do
      local r = f.rows[used + 1]
      if not folded and r and (open and y > floor or not open and shown < few) then
        if head and shown == 0 then
          head:ClearAllPoints()
          head:SetPoint("TOPLEFT", 3, y)
          y = y - ns.Style.HEADER - 2
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 1, y)
        y = y - fillRow(r, list[i], list == road and list[i].level or nil, list == aside)
        r:Show()
        used, shown, drawn = used + 1, shown + 1, drawn + 1
      elseif list ~= aside then   -- those are counted apart
        rest[#rest + 1] = list[i].text
      end
    end
    if head then head:SetShown(shown > 0) end
    if shown > 0 then y = y - 4 end
    return shown
  end
  part(todo, nil, FEW_ROWS, 2)
  part(goals, f.heads.goals, FEW_ROWS)
  part(road, f.heads.road, FEW_STOPS)
  part(know, f.heads.know, 0)
  local back = part(aside, f.heads.aside, 0)
  for i = used + 1, MOST do
    local r = f.rows[i]
    r:Hide()
    r.title, r.hint, r.key, r.opens, r.back = nil, nil, nil, nil, nil
  end

  local nothing = not folded and not now
  f.allSet:SetShown(nothing)
  if nothing then
    f.allSet:ClearAllPoints()
    f.allSet:SetPoint("TOPLEFT", PAD, y - 2)
    y = y - 24
  end

  local away = view.away or {}
  local canOpen = all > drawn or #aside > 0 or open
  local says = {}
  if #rest > 0 then says[1] = ("Show %d more"):format(#rest) end
  if open and used > 0 then says = { #rest > 0 and ("Show less (%d more)"):format(#rest) or "Show less" } end
  if #away > back then says[#says + 1] = (#away - back) .. " put away" end
  f.more:SetShown(not folded and #says > 0)
  if not folded and #says > 0 then
    f.more.setLabel(table.concat(says, ", "))
    f.more:SetWidth(WIDTH - 2)
    f.more.title = #rest > 0 and "Also on your list" or open and "Your whole list" or "Put away by you"
    f.more.listed, f.more.hint = true, table.concat(rest, "\n")
    f.more.leftClick = canOpen and (open and "show less" or "show them all") or nil
    f.more.away = away
    f.more.rightClick = #away > 0 and (#away == 1 and "bring back the line you put away" or ("bring back the %d lines you put away"):format(#away)) or nil
    f.more:ClearAllPoints()
    f.more:SetPoint("TOPLEFT", 1, y)
    y = y - 26
  end
  f:SetHeight(folded and headHeight or -y + 6)
  Journey.drawn = true
end

-- The spell the card offers, for the button that lies over it between fights (UI/Click.lua).
function Journey.click()
  local f = Journey.frame
  local act = f and f:IsShown() and f.card:IsShown() and f.card.act
  if not act or not act:IsShown() or not act.casts then return nil end
  return { kind = "spell", value = act.casts, title = f.card.about, over = act, layer = f:GetFrameStrata() }
end

function Journey.reset()
  Journey.charDB.journeyPos = nil
  Journey.place()
end
