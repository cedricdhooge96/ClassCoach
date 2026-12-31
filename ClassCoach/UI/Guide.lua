-- What ClassCoach lays over and beside a window of the game where you spend points. The talent window
-- (UI/Talents.lua) and the Legacy window (UI/LegacyWindow.lua) both use it; they only say what to take:
--   the glow (your chosen look) and "Next" on the one to take now,
--   a small round 2, 3, 4, 5 on the ones after it,
--   a card beside the window: the plan, how far you are, the next points.
--
-- Nothing here changes the game's window. The marks are ClassCoach's own frames, they are not children of
-- the game's buttons and they let every click through.
local _, ns = ...

local Guide = {}
ns.Guide = Guide

local S, C = ns.Style, ns.Style.COLORS

Guide.ROWS = 5                            -- lines on the card, and as many marks: the next one and four after it
local LAYER, LAYER_LEVEL = "DIALOG", 20   -- where the marks are drawn (see create)
local CARD_W, ROW_H, PAD = 240, 34, 14    -- wide enough for "Improved Shadow Word: Pain", and still beside the window on a wide screen
local TEXT_W = CARD_W - 2 * PAD
local MOST = 400                          -- buttons looked at in one window

function Guide.visible(frame)
  local ok, shown = pcall(frame.IsVisible, frame)
  return ok and shown == true
end
local visible = Guide.visible

-- A number a frame of the game gives about itself (its edge, its scale), or nil.
function Guide.read(f, method)
  local fn = f[method]
  if type(fn) ~= "function" then return nil end
  local ok, v = pcall(fn, f)
  return ok and type(v) == "number" and v == v and v or nil
end
local read = Guide.read

-- A round number badge for the ones after the next, and the "Next" tag.
local function newMark(holder)
  local m = CreateFrame("Frame", nil, holder)
  m:EnableMouse(false)
  m.disc = m:CreateTexture(nil, "OVERLAY")
  m.disc:SetTexture(S.MEDIA .. "disc")
  m.disc:SetSize(18, 18)
  S.tint(m.disc, C.dark, 0.92)
  m.edge = m:CreateTexture(nil, "OVERLAY", nil, 1)
  m.edge:SetTexture(S.MEDIA .. "ring_bold")
  m.edge:SetAllPoints(m.disc)
  S.tint(m.edge, C.accent)
  m.tag = S.text(m, 10, C.accent)
  m.tag:SetJustifyH("CENTER")
  m:Hide()
  return m
end

-- role "next": the tag sits on a small plate above the button. Otherwise a numbered disc at its top right.
local function dress(m, role, text)
  m.disc:ClearAllPoints()
  if role == "next" then
    m.disc:SetSize(34, 16)
    m.disc:SetPoint("BOTTOM", m, "TOP", 0, 3)
    m.disc:SetTexture(nil)
    m.disc:SetColorTexture(C.dark[1], C.dark[2], C.dark[3], 0.92)
    m.edge:Hide()
  else
    m.disc:SetSize(18, 18)
    m.disc:SetPoint("CENTER", m, "TOPRIGHT", -2, -2)
    m.disc:SetTexture(S.MEDIA .. "disc")
    S.tint(m.disc, C.dark, 0.92)
    m.edge:Show()
  end
  m.tag:ClearAllPoints()
  m.tag:SetPoint("CENTER", m.disc, "CENTER", 0, 0)
  m.tag:SetText(text)
  m.role, m.text = role, text
end

local function newRow(card, i)
  local r = CreateFrame("Frame", nil, card)
  r:SetSize(TEXT_W, ROW_H)
  r:SetPoint("TOPLEFT", card.rowsTop, "BOTTOMLEFT", 0, -(i - 1) * ROW_H)
  r:EnableMouse(false)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(20, 20)
  r.icon:SetPoint("TOPLEFT", 0, -2)
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.name = S.text(r, 12, C.ink)
  r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, 1)
  r.name:SetWidth(TEXT_W - 26)
  r.name:SetWordWrap(false)
  r.detail = S.text(r, 10, C.muted)
  r.detail:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
  r.detail:SetWidth(TEXT_W - 26)
  r.detail:SetWordWrap(false)
  return r
end

-- Its head is that of ClassCoach's own window: the painting of your class, cut off by the strip, with the words over it.
local function newCard(holder, name)
  local card = CreateFrame("Frame", name, holder)
  card:SetSize(CARD_W, 120)
  S.frame(card)
  card.head = CreateFrame("Frame", nil, card)
  card.head:SetPoint("TOPLEFT")
  card.head:SetPoint("TOPRIGHT")
  card.head:SetHeight(50)
  card.head:SetClipsChildren(true)
  card.painting = card.head:CreateTexture(nil, "BACKGROUND")
  card.painting:SetPoint("TOPLEFT", 0, 14)
  card.painting:SetSize(CARD_W, CARD_W * 774 / 1612)
  card.title = S.text(card.head, 14, C.ink)
  card.title:SetPoint("TOPLEFT", PAD, -11)
  card.title:SetWidth(TEXT_W)
  card.title:SetWordWrap(true)
  card.kicker = S.text(card.head, 10, C.ink)
  card.kicker:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
  card.kicker:SetWidth(TEXT_W)
  card.kicker:SetWordWrap(true)
  card.bar = CreateFrame("StatusBar", nil, card)
  card.bar:SetSize(TEXT_W, 4)
  card.bar:SetPoint("TOPLEFT", card.head, "BOTTOMLEFT", PAD, -12)
  card.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  card.bar:SetStatusBarColor(C.accent[1], C.accent[2], C.accent[3])
  card.bar.track = card.bar:CreateTexture(nil, "BACKGROUND")
  card.bar.track:SetAllPoints()
  card.bar.track:SetColorTexture(0.165, 0.114, 0.063, 1)
  card.progress = S.text(card, 10, C.muted)
  card.progress:SetPoint("TOPLEFT", card.bar, "BOTTOMLEFT", 0, -5)
  card.rowsTop = CreateFrame("Frame", nil, card)
  card.rowsTop:SetSize(1, 1)
  card.rowsTop:SetPoint("TOPLEFT", card.progress, "BOTTOMLEFT", 0, -8)
  card.rows = {}
  for i = 1, Guide.ROWS do card.rows[i] = newRow(card, i) end
  card.line = S.text(card, 11, C.warn)
  card.line:SetWidth(TEXT_W)
  card.line:SetWordWrap(true)
  return card
end

-- The height a text takes, measured (it may wrap).
local function tall(fs, fallback)
  local h = fs:GetStringHeight()
  return type(h) == "number" and h > 0 and h or fallback
end

-- says: title, about, taken and total (the bar), progress, rows = { { icon, name, detail, due, unknown } },
-- line (under the rows), warn (that line is a warning), foot (a button of the card, or nil).
-- Laid out from what its texts measure.
local function fill(card, says)
  card.painting:SetShown(S.painting(card.painting))
  card.title:SetText(says.title)
  card.kicker:SetText(says.about)
  local head = 11 + tall(card.title, 16) + 4 + tall(card.kicker, 12) + 10
  card.head:SetHeight(head)
  card.bar:SetMinMaxValues(0, math.max(1, says.total))
  card.bar:SetValue(says.taken)
  card.progress:SetText(says.progress)
  local count = 0
  for i, r in ipairs(card.rows) do
    local e = says.rows[i]
    if e then
      count = i
      r.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      r.icon:SetDesaturated(e.unknown == true)
      r.name:SetText(e.name)
      r.detail:SetText(e.detail)
      local c = e.due and C.accent or C.muted
      r.detail:SetTextColor(c[1], c[2], c[3])
    end
    r:SetShown(e ~= nil)
  end
  local y = head + 12 + 4 + 5 + tall(card.progress, 12) + 8 + count * ROW_H
  card.line:ClearAllPoints()
  card.line:SetPoint("TOPLEFT", card.rowsTop, "BOTTOMLEFT", 0, -(count * ROW_H) - 2)
  card.line:SetText(says.line or "")
  local c = says.warn and C.warn or C.muted
  card.line:SetTextColor(c[1], c[2], c[3])
  card.line:SetShown(says.line ~= nil)
  local lineH = says.line and tall(card.line, 14) + 8 or 0
  y = y + lineH
  if says.foot then
    says.foot:ClearAllPoints()
    says.foot:SetPoint("TOPLEFT", card.rowsTop, "BOTTOMLEFT", 0, -(count * ROW_H) - 2 - lineH)
    says.foot:SetWidth(TEXT_W)
    y = y + 24 + 6
  end
  card:SetHeight(y + 12)
end

-- A guide for one window of the game. what =
--   name    for the names of its frames: "Talent" makes ClassCoachTalentCard, ClassCoachTalentMarks and ClassCoachTalentGlow
--   label   what /coach check calls the window
--   window  function: the game's frame that holds the buttons (it has EnumerateAllTalentButtons), or nil
--   beside  function: the frame the card stands next to and how much to stay away from it; without it `window`, 10
--   corner  where in that frame the card goes when there is no room beside it: { point, x, y }
--   saved   the setting that remembers where you dragged the card
--   made    function(holder): adds what only this window needs, once
function Guide.new(what)
  local g = { shown = false, window = what.window }

  local function drop()
    local card = g.holder.card
    card.dragging = nil
    card:StopMovingOrSizing()
    local left, top = card:GetLeft(), card:GetTop()
    if g.db and type(left) == "number" and type(top) == "number" then g.db[what.saved] = { left, top } end
  end

  function g.hide()
    local holder = g.holder
    if holder then
      if holder.card.dragging then drop() end   -- the window closed while you held the card: the game may never say that you let go
      ns.Glow.hide(holder.glow)
      if holder:IsShown() then holder:Hide() end
    end
    g.shown = false
  end

  -- Is the game's window open right now, on the page with the buttons?
  function g.open()
    local t = g.window()
    return t ~= nil and visible(t)
  end

  local function nodeOf(button)
    local ok, node = pcall(button.GetNodeID, button)
    return ok and type(node) == "number" and node or nil
  end

  -- The coach's refresh takes the card and the marks away when the window closes. It comes late when the coach
  -- slowed itself down, and never while it fails: the card then stood on the screen without its window. So they
  -- look for themselves, each frame. The game also uses its buttons again for another tree: a mark on a button that
  -- shows something else goes at once.
  local function watch(holder)
    if not g.open() then g.hide() return end
    local moved = false
    for _, m in ipairs(holder.marks) do
      if m.node and not (visible(m.button) and nodeOf(m.button) == m.node) then
        if m.role == "next" then ns.Glow.hide(holder.glow) end
        m.node, m.button = nil, nil
        m:Hide()
        moved = true
      end
    end
    if moved then ns.C.refreshNow() end
  end

  local function create()
    local holder = CreateFrame("Frame", "ClassCoach" .. what.name .. "Marks", UIParent)
    holder:EnableMouse(false)
    holder:SetAllPoints(UIParent)   -- a frame with no place on screen may not draw what it holds
    -- Above the whole window, not level by level inside its layer: in game,
    -- marks a few levels above the talent buttons (in the same layer) still did not
    -- show (0.15.4: button 1589, marks 1611, all "visible"). The game's dialogs (level
    -- 100 and up in this layer) still come above the marks.
    holder:SetFrameStrata(LAYER)
    holder:SetFrameLevel(LAYER_LEVEL)
    holder.marks = {}
    for i = 1, Guide.ROWS do holder.marks[i] = newMark(holder) end
    holder.glow = ns.Glow.new("ClassCoach" .. what.name .. "Glow")
    local card = newCard(holder, "ClassCoach" .. what.name .. "Card")
    holder.card = card
    -- The card catches clicks on itself only.
    card:EnableMouse(true)
    card:SetMovable(true)
    card:SetClampedToScreen(true)
    card:RegisterForDrag("LeftButton")
    S.on(card, "OnDragStart", function(self) self.dragging = true; self:StartMoving() end)
    S.on(card, "OnDragStop", drop)
    S.on(holder, "OnUpdate", watch)
    if what.made then what.made(holder) end
    holder:Hide()
    g.holder = holder
    return holder
  end

  -- Which node each of the window's buttons shows. First call of a refresh; returns the frame for the marks.
  function g.start(db)
    local holder = g.holder or create()
    g.db = db
    local t = g.window()
    local buttons, seen, top = {}, 0, read(t, "GetFrameLevel") or 0
    for button in t:EnumerateAllTalentButtons() do
      seen = seen + 1
      if seen > MOST then break end
      local node = nodeOf(button)
      -- the game may keep more than one button for a talent: the one on screen wins
      if node and (not buttons[node] or visible(button)) then
        buttons[node] = button
        top = math.max(top, read(button, "GetFrameLevel") or 0)
      end
    end
    g.seen, g.top, g.buttons = seen, top, buttons
    if holder:GetFrameStrata() ~= LAYER then holder:SetFrameStrata(LAYER) end
    if holder:GetFrameLevel() ~= LAYER_LEVEL then holder:SetFrameLevel(LAYER_LEVEL) end
    return holder
  end

  -- wanted = { { node, role = "next" or "later", text } }; lit: there is a point to spend on the next one now.
  -- What is not on screen gets no mark.
  function g.mark(wanted, lit)
    local holder, used, glowOn = g.holder, 0, nil
    for _, w in ipairs(wanted) do
      local button = g.buttons[w.node]
      if button and used < #holder.marks and visible(button) then
        used = used + 1
        local m = holder.marks[used]
        m:ClearAllPoints()
        m:SetAllPoints(button)
        dress(m, w.role, w.text)
        m.node, m.button = w.node, button
        m:Show()
        if w.role == "next" then glowOn = button end
      end
    end
    for i = used + 1, #holder.marks do
      local m = holder.marks[i]
      m.node, m.button = nil, nil
      m:Hide()
    end
    ns.Glow.show(holder.glow, lit and glowOn or nil, ns.Glow.look(g.db), g.db.glowColor, LAYER_LEVEL - 10, LAYER)
  end

  -- Where you dragged it; else beside the window, on the side with room; else inside its corner.
  local function place(card)
    if card.dragging then return end   -- it follows your mouse: putting it back now would pull it out of your hand
    card:ClearAllPoints()
    local pos = g.db[what.saved]
    if type(pos) == "table" and type(pos[1]) == "number" and type(pos[2]) == "number" then
      card:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos[1], pos[2])
      card.where = "yours"
      return
    end
    local t, gap = g.window(), 10
    if what.beside then t, gap = what.beside() end
    local right, left = read(t, "GetRight"), read(t, "GetLeft")
    local scale = read(t, "GetEffectiveScale") or 1
    local screen = read(UIParent, "GetWidth") or 1365
    local uiScale = read(UIParent, "GetEffectiveScale") or 1
    if right and right * scale + (CARD_W + gap + 2) * uiScale <= screen * uiScale then
      card:SetPoint("TOPLEFT", t, "TOPRIGHT", gap, -40)
      card.where = "right"
    elseif left and left * scale >= (CARD_W + 12) * uiScale then
      card:SetPoint("TOPRIGHT", t, "TOPLEFT", -10, -40)
      card.where = "left"
    else
      local corner = what.corner or { "BOTTOMLEFT", 18, 44 }
      card:SetPoint(corner[1], t, corner[1], corner[2], corner[3])
      card.where = "inside"
    end
  end

  -- The card (see fill), and everything on screen. Last call of a refresh.
  function g.show(says)
    place(g.holder.card)
    fill(g.holder.card, says)
    if not g.shown then g.holder:Show() end
    g.shown = true
  end

  -- For /coach check: what the marks found the last time the window was open. next = { name, node, known }
  function g.describe()
    if not g.seen then return what.label .. ": not opened yet this session" end
    local holder = g.holder
    local function about(f)
      if not f then return "-" end
      local function v(m) local ok, x = pcall(f[m], f); return ok and tostring(x) or "?" end
      return ("%s/%s lvl %s %sx%s vis %s"):format(v("IsShown"), v("GetFrameStrata"), v("GetFrameLevel"), v("GetWidth"), v("GetHeight"), v("IsVisible"))
    end
    local step = g.nextStep or {}
    local count = 0
    for _ in pairs(g.buttons) do count = count + 1 end
    return ("%s: %d buttons (%d talents), top level %d; next %s node %s known %s; its button %s; holder %s; mark %s; glow %s (%s); veils %s"):format(
      what.label, g.seen, count, g.top, tostring(step.name or "-"), tostring(step.node or "-"), tostring(step.known),
      about(step.node and g.buttons[step.node]), about(holder), about(holder.marks[1]), about(holder.glow), tostring(holder.glow.style or "-"), tostring(g.veiled))
  end

  return g
end
