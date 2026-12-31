-- The journey panel: everything outside the fight. Your level, XP and rested
-- XP, where to be, then two short lists: what to do now and what is coming (food
-- buff, trainer, talent points, repairs, bags, milestones). The engine picks the few
-- lines shown; a click on "+N more" opens the others. In combat it is not redrawn: it stays as
-- it was before the pull.
local _, ns = ...

local Journey = {}
ns.Journey = Journey

local WIDTH, ROWS, ICON_SIZE, PAD = 244, 5, 20, 10
local MOST = 16        -- opened with a click on "+N more"
local ROW_STEP = ICON_SIZE + 8
local OPEN_SHARE = 0.6 -- of the screen's height, at most: opened, the list may cover the chat, but not everything
local INDENT = ICON_SIZE + 9   -- a text under a row starts where the row's own text does
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

-- A right-click: `change` puts lines away or brings them back. Not in a fight: the list stands still then.
local function redraw(change)
  if ns.API.inCombat() then return end
  change(Journey.charDB.putAway)
  ns.Style.hideTooltip()   -- another line comes under the mouse
  ns.C.journey = nil
  ns.C.refreshNow()
end

-- One to-do: an icon like a spell button, its text, and the full advice on mouse-over.
local function row(parent)
  local S = ns.Style
  local r = CreateFrame("Button", nil, parent)
  r:SetSize(WIDTH - 2 * PAD, ICON_SIZE)
  local icon = r:CreateTexture(nil, "ARTWORK")
  icon:SetSize(ICON_SIZE, ICON_SIZE)
  icon:SetPoint("TOPLEFT", 0, 0)
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.icon = icon
  local label = S.text(r, 12, S.COLORS.ink)
  label:SetPoint("LEFT", icon, "RIGHT", 9, 0)
  label:SetWidth(WIDTH - 2 * PAD - ICON_SIZE - 9)
  -- two lines of this size fit the space between two rows: a long zone name is not cut
  label:SetWordWrap(true)
  label:SetMaxLines(2)
  r.label = label
  -- the row to do now carries a gold stripe on its left; any row lights up under the mouse
  local stripe = r:CreateTexture(nil, "ARTWORK")
  stripe:SetColorTexture(S.COLORS.accent[1], S.COLORS.accent[2], S.COLORS.accent[3], 1)
  stripe:SetPoint("TOPRIGHT", r, "TOPLEFT", -4, 0)
  stripe:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", -4, 0)
  stripe:SetWidth(2)
  stripe:Hide()
  r.stripe = stripe
  local lit = r:CreateTexture(nil, "BACKGROUND")
  lit:SetColorTexture(1, 1, 1, 0.06)
  lit:SetPoint("TOPLEFT", -4, 3)
  lit:SetPoint("BOTTOMRIGHT", 4, -3)
  lit:Hide()
  r.lit = lit
  r:EnableMouse(true)
  r:SetScript("OnEnter", S.guard(function(self) self.lit:Show(); S.tooltip(self) end))
  r:SetScript("OnLeave", S.guard(function(self) self.lit:Hide(); S.hideTooltip(self) end))
  r:RegisterForClicks("RightButtonUp")
  r:SetScript("OnClick", S.guard(function(self)
    local key = self.key
    if key then redraw(function(putAway) putAway[key] = true end) end
  end))
  -- dragging a row drags the panel
  r:RegisterForDrag("LeftButton")
  r:SetScript("OnDragStart", S.guard(function() local s = parent:GetScript("OnDragStart"); if s then s(parent) end end))
  r:SetScript("OnDragStop", S.guard(function() local s = parent:GetScript("OnDragStop"); if s then s(parent) end end))
  return r
end

function Journey.create(charDB, db)
  if Journey.frame then return Journey.frame end
  local S = ns.Style
  local C = S.COLORS
  local f = CreateFrame("Frame", "ClassCoachJourney", UIParent)
  Journey.frame, Journey.charDB, Journey.db = f, charDB, db
  f:SetSize(WIDTH, 60)
  f:SetFrameStrata("LOW")   -- below the action bars, like the coach
  f:SetClampedToScreen(true)
  S.skin(f)
  S.apply(f, db, db.journeyScale)
  Journey.place()
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", S.guard(function(self) if not db.locked then self:StartMoving() end end))
  f:SetScript("OnDragStop", S.guard(function(self)
    self:StopMovingOrSizing()
    charDB.journeyPos = S.pin(self) or charDB.journeyPos
  end))

  -- "Level 11" on the left, "79% · rested 4%" on the right, a thin XP bar under both
  f.title = S.text(f, 18, C.ink)
  f.title:SetPoint("TOPLEFT", PAD, -8)
  local bar = CreateFrame("StatusBar", nil, f)
  bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  bar:SetMinMaxValues(0, 100)
  bar:SetSize(WIDTH - 2 * PAD, 5)
  bar:SetPoint("TOPLEFT", PAD, -34)
  pcall(bar.SetStatusBarColor, bar, C.xp[1], C.xp[2], C.xp[3])
  local bg = bar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(C.dark[1], C.dark[2], C.dark[3], 0.9)
  -- rested XP: a lighter band from where you are, as far as the rest bonus reaches (as the game's own XP bar shows it)
  local rested = bar:CreateTexture(nil, "BORDER")
  rested:SetColorTexture(C.rested[1], C.rested[2], C.rested[3], 0.55)
  rested:SetPoint("TOP")
  rested:SetPoint("BOTTOM")
  rested:Hide()
  f.restedBand = rested
  local barText = S.text(f, 11, C.muted)
  barText:SetPoint("TOPRIGHT", -PAD, -14)
  barText:SetJustifyH("RIGHT")
  f.bar, f.barText = bar, barText

  -- Where to be, then two short lists: what to do now, and what is coming
  f.doHead = S.text(f, 11, C.accent)
  f.doHead:SetText("Do now")
  f.laterHead = S.text(f, 11, C.muted)
  f.laterHead:SetText("Coming up")
  f.rows = {}
  for i = 1, MOST do f.rows[i] = row(f) end
  f.more = row(f)
  f.more:SetHeight(14)
  f.more.icon:Hide()
  f.more.label:SetPoint("LEFT", 0, 0)
  f.more.label:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
  f.more:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  f.more:SetScript("OnClick", S.guard(function(self, button)
    if button ~= "RightButton" then
      if self.leftClick then redraw(function() Journey.open = not Journey.open end) end
      return
    end
    local keys = self.away or {}
    if #keys > 0 then redraw(function(putAway) for _, key in ipairs(keys) do putAway[key] = nil end end) end
  end))
  f.allSet = S.text(f, 12, C.ok)
  f.hint = S.text(f, 11, C.muted)
  f.why = S.text(f, 11, C.muted)
  for _, long in ipairs({ f.hint, f.why }) do
    long:SetWidth(WIDTH - 2 * PAD - INDENT)
    long:SetWordWrap(true)
  end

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
  -- high enough that a full list ends above the game's default chat window (its top edge is at 315 of 768)
  ns.Style.put(f, pos or { "TOPLEFT", "LEFT", Journey.grouped and GROUPED or ALONE, 252 })
end

-- In a group the list would lie over your group's health, and take the clicks on them. Not beside
-- them all the time: there it is under the settings window, which a player alone opens far more
-- often. A list you dragged stays where you put it.
function Journey.makeRoom()
  if Journey.frame and Journey.charDB.journeyPos == nil and ns.API.inGroup() ~= Journey.grouped then Journey.place() end
end

-- view = { title, inCombat, xp = { pct, restedPct, resting }, shown = n, lines = { { kind, text, hint, icon, why, key } }, away = { key } }
-- lines as Engine.journey orders them: "where", then "do", then the rest; those after `shown` go behind "+N more",
-- and there the keys in `away` are brought back.
function Journey.render(view)
  local f = Journey.frame
  if not f then return end
  local db = Journey.db
  -- In combat the game hides most of what this panel reads, so it is not redrawn.
  -- It stays up showing what it showed before the pull.
  -- (After a reload in the middle of a fight there is nothing to show until the fight ends.)
  if view.inCombat and db.journey ~= false and Journey.drawn then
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

  local C = ns.Style.COLORS
  f.title:SetText(view.title or "Journey")
  local y = -30
  if view.xp then
    f.bar:Show()
    -- the bar slides to its new value where the client can (Forever's documentation lists it), else it jumps
    local smooth = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
    if not (smooth and pcall(f.bar.SetValue, f.bar, view.xp.pct, smooth)) then f.bar:SetValue(view.xp.pct) end
    local rested = view.xp.restedPct or 0
    local from = math.max(0, math.min(100, view.xp.pct))
    local reach = math.min(100 - from, math.max(0, rested))
    if reach > 0.5 then
      local width = WIDTH - 2 * PAD
      f.restedBand:SetPoint("LEFT", f.bar, "LEFT", width * from / 100, 0)
      f.restedBand:SetWidth(width * reach / 100)
      f.restedBand:Show()
    else
      f.restedBand:Hide()
    end
    f.barText:SetText(rested > 0
      and ("%d%% · rested %d%%"):format(math.floor(view.xp.pct), math.floor(rested + 0.5))
      or ("%d%% · not rested"):format(math.floor(view.xp.pct)))
    y = -34 - 5 - 10
  else
    f.bar:Hide()
    f.barText:SetText("")
  end

  local lines = view.lines or {}
  local few = math.min(ROWS, view.shown or #lines, #lines)
  local open = Journey.open and #lines > few
  local fits = math.floor(UIParent:GetHeight() * OPEN_SHARE / ns.Style.scale(f) / ROW_STEP)
  local shown = open and math.max(few, math.min(MOST, #lines, fits)) or few
  if open then   -- the engine puts the few to show first, whatever their kind; the whole list reads per kind
    local sorted = {}
    for _, kind in ipairs({ "where", "do", "info" }) do for _, l in ipairs(lines) do if l.kind == kind then sorted[#sorted + 1] = l end end end
    lines = sorted
  end
  local firstHint, busy
  local heads = { ["do"] = f.doHead, info = f.laterHead }
  for _, head in pairs(heads) do head:ClearAllPoints(); head:Hide() end
  f.why:ClearAllPoints()
  f.why:Hide()
  for i, r in ipairs(f.rows) do
    local item = i <= shown and lines[i] or nil
    r:ClearAllPoints()
    if item then
      local now, coming = item.kind == "do", item.kind == "info"
      local head = heads[item.kind]
      if head and not head:IsShown() then
        head:SetPoint("TOPLEFT", PAD, y)
        head:Show()
        y = y - 11 - 8
      end
      busy = busy or now or coming
      local c = coming and C.muted or C.ink
      r.icon:SetTexture(item.icon or QUESTION)
      -- what comes later is quieter, not grey: grey reads as "you cannot do this"
      r.icon:SetDesaturated(false)
      r.icon:SetAlpha(coming and 0.6 or 1)
      r.stripe:SetShown(now and firstHint == nil)
      r.label:SetTextColor(c[1], c[2], c[3])
      r.label:SetText(item.text)
      r.title, r.hint, r.key = item.text, item.hint, item.key
      r.rightClick = item.key and "put this away for this character"
      r:SetPoint("TOPLEFT", PAD, y)
      r:Show()
      y = y - ROW_STEP
      if now and firstHint == nil then
        firstHint = item.hint or false
        if firstHint then
          f.hint:ClearAllPoints()
          f.hint:SetText(firstHint)
          f.hint:SetPoint("TOPLEFT", PAD + INDENT, y + 4)
          y = y - (f.hint:GetStringHeight() or 12) - 4
        end
      end
      if item.why then
        f.why:SetText(item.why)
        f.why:SetPoint("TOPLEFT", PAD + INDENT, y + 3)
        f.why:Show()
        y = y - (f.why:GetStringHeight() or 12) - 5
      end
    else
      r.label:SetText("")
      r.title, r.hint, r.key = nil, nil, nil
      r:Hide()
    end
  end
  f.more:ClearAllPoints()
  local away = view.away or {}
  f.more.listed = true
  f.more.leftClick = #lines > few and (open and "show less" or "show them all") or nil
  if #lines > few or #away > 0 then
    local rest, says = {}, {}
    for i = shown + 1, #lines do rest[#rest + 1] = lines[i].text end
    if #rest > 0 then says[1] = ("+%d more"):format(#rest) end
    if open then says[#says + 1] = "Show less" end
    if #away > 0 then says[#says + 1] = #away .. " put away" end
    f.more.label:SetText(table.concat(says, " · "))
    f.more.title = #rest > 0 and "Also on your list" or open and "Your whole list" or "Put away by you"
    f.more.hint = table.concat(rest, "\n")
    f.more.away = away
    f.more.rightClick = #away > 0 and (#away == 1 and "bring back the line you put away" or ("bring back the %d lines you put away"):format(#away))
    f.more:SetPoint("TOPLEFT", PAD, y)
    f.more:Show()
    y = y - 14 - 4
  else
    f.more:Hide()
  end
  f.allSet:ClearAllPoints()
  if not busy then
    f.allSet:SetText("All set. Go quest.")
    f.allSet:SetPoint("TOPLEFT", PAD, y)
    f.allSet:Show()
    y = y - 16
  else
    f.allSet:SetText("")
    f.allSet:Hide()
  end
  if not firstHint then f.hint:SetText("") end
  f.hint:SetShown(firstHint and true or false)
  f:SetHeight(-y + 8)
  Journey.drawn = true
end

function Journey.reset()
  Journey.charDB.journeyPos = nil
  Journey.place()
end
