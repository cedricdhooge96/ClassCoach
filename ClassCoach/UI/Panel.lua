-- The coach: one ring in the middle of your view.
--   middle   what to press now, in a gold ring, with its key (a red ring: danger)
--   left     what you already cast on this enemy (damage over time shows its
--            seconds left); before a fight a short list in words: what to fix first
--   right    what comes next, each with its key
--   above    your damage over time on this enemy, icons with the time left;
--            after a fight, what it taught
--   under    your true mana as a bar, then a board: the spell's name, why, and any advice
-- The steps stand on one line, as on your road in the journey list, and get smaller the further
-- they are from now. Only words have a background, so it covers as little of the game as it can.
local _, ns = ...

local Panel = {}
ns.Panel = Panel

local RING, ICON = 84, 72            -- the current step: ring across, icon inside it
local MAX_SIDE = 4                   -- the most steps shown on either side of the current one
local MISSING_SLOTS = 6
local SIZES, FADE = { 34, 30, 26, 24 }, { 1, 0.85, 0.70, 0.55 }
local TEXT_WIDTH = 380
local NOTE_ABOVE = 52                -- the plate above the ring starts over the debuff icons and their seconds
local READY_ALPHA = 0.5              -- how far the coach steps back when there is nothing to do
local DEFAULT_ABOVE_BOTTOM = 276     -- how far the ring's middle starts above the bottom of the screen: at 240, Action Bar 2 and 3 lay over the last line under it
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local DOT, DOT_GAP, MAX_DOTS = 26, 6, 6  -- the debuff icons above the ring
local MANA_BY_LEVEL = { high = "mana", medium = "warn", low = "danger" }
local TODO_W, TODO_ROW, TODO_RIGHT = 216, 30, 56   -- the list "Before you pull": its width, a line of it, and how far its right edge is from the middle of the ring

-- Where the k-th step from the middle sits, and its size.
local function spot(k) return 78 + (k - 1) * 46, 0, SIZES[k], FADE[k] end
-- A long list grows upward: under the ring it would lie over the board with the spell's name.
local WORDS_TOP = 58
local function todoHeight(n) return n * TODO_ROW + 34 end
local function todoRise(n) return math.max(0, todoHeight(n) / 2 - WORDS_TOP) end
-- The middle of the i-th of n lines "Before you pull", from the middle of the ring.
local function todoAt(i, n) return -TODO_RIGHT - TODO_W + 20, todoRise(n) + (n - 1) * TODO_ROW / 2 - 9 - (i - 1) * TODO_ROW end

local function seconds(left)
  return ("%ds"):format(math.floor(left + 0.5))
end

-- How many steps to show before and after the current one: 0 to 4 each, 2 unless you changed it.
local function count(v)
  v = tonumber(v)
  if not v or v ~= v then return 2 end
  return math.max(0, math.min(MAX_SIDE, math.floor(v + 0.5)))
end
function Panel.steps(db)
  db = db or Panel.db or {}
  return count(db.stepsBefore), count(db.stepsAfter)
end

-- One step beside the ring: a round icon, its key under it (or the time it has left).
-- Hover it for its name; dragging it drags the coach. inList: a line of "Before you pull": square, with words beside it.
local function slot(f, inList)
  local S = ns.Style
  local s = CreateFrame("Frame", nil, f)
  s:SetSize(28, 28)
  local edge
  if inList then
    edge = s:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT", -2, 2)
    edge:SetPoint("BOTTOMRIGHT", 2, -2)
    edge:SetColorTexture(1, 1, 1, 1)
  else
    local rim = CreateFrame("Frame", nil, s)
    rim:SetPoint("TOPLEFT", -2, 2)
    rim:SetPoint("BOTTOMRIGHT", 2, -2)
    edge = S.shape(rim, "ring_bold", "OVERLAY")
    S.tint(edge, S.COLORS.line)
  end
  s.edge = edge
  local icon = s:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  if inList then icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) else S.round(s, icon) end
  s.icon = icon
  s.key = S.badge(s, 17)
  s.timer = S.text(s, 11, S.COLORS.ink, "OUTLINE")
  if inList then
    s.words = S.text(s, 11, S.COLORS.ink)
    s.words:SetPoint("LEFT", s, "RIGHT", 9, 0)
    s.words:SetWordWrap(true)
    s.words:SetMaxLines(2)
    s.words:SetSpacing(0)   -- two lines have to fit in the height of one row
    s.badgeText = S.text(s, 11, S.COLORS.ink, "OUTLINE")
    s.badgeText:SetPoint("CENTER")
    s.badgeText:SetJustifyH("CENTER")
    s.key:SetPoint("RIGHT", s, "LEFT", TODO_W - 11, 0)
  else
    s.key:SetPoint("TOP", s, "BOTTOM", 0, -5)
  end
  s.timer:SetJustifyH("CENTER")
  s:EnableMouse(true)
  S.on(s, "OnEnter", S.tooltip)
  S.on(s, "OnLeave", S.hideTooltip)
  s:RegisterForDrag("LeftButton")
  S.on(s, "OnDragStart", function() local d = f:GetScript("OnDragStart"); if d then d(f) end end)
  S.on(s, "OnDragStop", function() local d = f:GetScript("OnDragStop"); if d then d(f) end end)
  s:Hide()
  return s
end

-- One of your spells ticking on the enemy, drawn the way the game draws a
-- debuff: a square icon, a dark sweep for the time gone, the time left under it.
-- It takes no clicks.
local function dotIcon(f)
  local S = ns.Style
  local d = CreateFrame("Frame", nil, f)
  d:SetSize(DOT, DOT)
  local edge = d:CreateTexture(nil, "BACKGROUND")
  edge:SetAllPoints()
  edge:SetColorTexture(0, 0, 0, 0.9)
  d.edge = edge
  d.icon = d:CreateTexture(nil, "ARTWORK")
  d.icon:SetPoint("TOPLEFT", 1, -1)
  d.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  pcall(d.icon.SetTexCoord, d.icon, 0.07, 0.93, 0.07, 0.93)   -- crop the border spell art has built in
  local ok, sweep = pcall(CreateFrame, "Cooldown", nil, d)
  if ok and sweep then
    sweep:SetAllPoints(d.icon)
    for _, call in ipairs({ { "SetReverse", true }, { "SetDrawEdge", false }, { "SetHideCountdownNumbers", true },
      { "SetSwipeColor", 0, 0, 0, 0.6 } }) do
      if sweep[call[1]] then pcall(sweep[call[1]], sweep, unpack(call, 2)) end
    end
    d.sweep = sweep
  end
  d.timer = S.text(d, 10, S.COLORS.ink, "OUTLINE")
  d.timer:SetJustifyH("CENTER")
  d.timer:SetPoint("TOP", d, "BOTTOM", 0, -2)
  d:Hide()
  return d
end

-- Puts a step on the k-th place of the line; side is -1 for the left, 1 for the right.
local function seat(f, s, k, side)
  local dx, rise, size, fade = spot(k)
  s:SetSize(size, size)
  s:ClearAllPoints()
  s:SetPoint("CENTER", f, "CENTER", side * dx, rise)
  s.fade = fade
end

function Panel.place()
  local f = Panel.frame
  if not f then return end
  -- by default under your character, well above the action bars
  ns.Style.put(f, Panel.charDB.focusPos or { "CENTER", "BOTTOM", 0, DEFAULT_ABOVE_BOTTOM })
end

function Panel.create(charDB, db)
  if Panel.frame then return Panel.frame end
  local S = ns.Style
  local C = S.COLORS
  local f = CreateFrame("Frame", "ClassCoachPanel", UIParent)
  Panel.frame, Panel.charDB, Panel.db = f, charDB, db
  -- The frame itself is only the ring. Everything else is drawn around it and
  -- lets clicks through, so the coach never takes a click meant for the game.
  f:SetSize(RING, RING)
  f:SetFrameStrata("LOW")   -- below the action bars: if the two ever overlap, your buttons stay on top
  f:SetClampedToScreen(true)
  f:SetScale(db.scale or 1)
  charDB.pos = nil          -- where the old, wide panel stood: the ring starts from its own default place
  Panel.place()
  f:SetMovable(true)
  f:EnableMouse(not db.locked)
  f:RegisterForDrag("LeftButton")
  S.on(f, "OnDragStart", function(self) if not db.locked then self:StartMoving() end end)
  S.on(f, "OnDragStop", function(self)
    self:StopMovingOrSizing()
    -- its middle, not the corner the game holds it by: only the middle stays where it is at another size
    local x, y = self:GetCenter()
    local scale = S.scale(self)
    if type(x) == "number" and type(y) == "number" then charDB.focusPos = { "CENTER", "BOTTOMLEFT", x * scale, y * scale } end
    Panel.place()
  end)

  -- the line the steps stand on, and a dark pool behind the ring that lifts it off the world. Neither takes clicks.
  f.lines = {}
  for i, side in ipairs({ -1, 1 }) do
    local line = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    line:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
    line:SetHeight(2)
    line:SetPoint(side < 0 and "RIGHT" or "LEFT", f, "CENTER")
    f.lines[i] = line
  end
  local pool = CreateFrame("Frame", nil, f)
  pool:SetPoint("CENTER")
  pool:SetSize(RING * 1.6, RING * 1.6)
  f.shadow = S.shape(pool, "ring_shadow", "BACKGROUND", -7)
  S.tint(f.shadow, { 0, 0, 0 }, 0.55)

  -- The current step
  f.disc = S.shape(f, "disc", "BACKGROUND")
  S.tint(f.disc, C.dark, 0.92)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetPoint("CENTER")
  f.icon:SetSize(ICON, ICON)
  S.round(f, f.icon)
  local top = CreateFrame("Frame", nil, f)
  top:SetAllPoints(f)
  f.ring = S.shape(top, "ring_bevel", "ARTWORK")   -- light along the top, a dark line inside
  S.tint(f.ring, C.accent)
  f.keyBadge = S.badge(top, 22)
  f.keyBadge:SetPoint("TOPLEFT", f, "CENTER", 22, -22)
  f.key = f.keyBadge.text

  -- The cue: a ring of light that grows out of the gold ring when a new key is needed
  local pulse = CreateFrame("Frame", nil, f)
  pulse:SetPoint("CENTER")
  pulse:SetSize(RING, RING)
  f.pulseFrame = pulse
  f.pulse = S.shape(pulse, "pulse", "OVERLAY")
  S.tint(f.pulse, C.accent)
  f.pulse:SetAlpha(0)
  pcall(f.pulse.SetBlendMode, f.pulse, "ADD")

  -- Your true mana: the game draws the value into this bar; the addon never reads it in a fight
  local bar = CreateFrame("StatusBar", nil, f)
  bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  bar:SetMinMaxValues(0, 100)
  bar:SetSize(100, 5)
  bar:SetPoint("TOPLEFT", f, "CENTER", -50, -52)
  pcall(bar.SetStatusBarColor, bar, C.mana[1], C.mana[2], C.mana[3])
  local barBg = bar:CreateTexture(nil, "BACKGROUND")
  barBg:SetPoint("TOPLEFT", -1, 1)
  barBg:SetPoint("BOTTOMRIGHT", 1, -1)
  barBg:SetColorTexture(C.dark[1], C.dark[2], C.dark[3], 0.9)
  local barText = S.text(bar, 11, C.ink, "OUTLINE")
  barText:SetPoint("LEFT", bar, "RIGHT", 6, 0)
  f.bar, f.barText = bar, barText

  -- Steps on the arc. Slot 1 is nearest the ring on both sides.
  f.done, f.upcoming, f.missing = {}, {}, {}
  for i = 1, MAX_SIDE do
    f.done[i] = slot(f)
    seat(f, f.done[i], i, -1)
    f.upcoming[i] = slot(f)
    seat(f, f.upcoming[i], i, 1)
    f.upcoming[i].timer:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
  end
  -- Before a pull: what is missing, in words, each with the icon and the key of the spell that fixes it.
  local todo = CreateFrame("Frame", nil, f)
  todo:SetWidth(TODO_W)
  todo:SetPoint("RIGHT", f, "CENTER", -TODO_RIGHT, 0)
  S.panel(todo)
  todo.head = S.text(todo, 12, C.accent)
  todo.head:SetPoint("TOPLEFT", 10, -9)
  todo.head:SetText("Before you pull")
  todo:Hide()
  f.todo = todo
  for i = 1, MISSING_SLOTS do
    local s = slot(f, true)
    s:SetSize(22, 22)
    f.missing[i] = s
  end
  -- Where that list would be. Only the game knows whether your health is low, and it draws this or not (API.drawHurt):
  -- never read or set its alpha here, and let nothing else depend on it.
  local hurt = CreateFrame("Frame", nil, f)
  hurt:SetSize(150, 26)
  hurt:SetPoint("RIGHT", f, "CENTER", -TODO_RIGHT, 0)
  hurt:SetIgnoreParentAlpha(true)   -- the coach steps back when nothing is missing, and it does not know of this
  hurt:EnableMouse(false)
  S.panel(hurt)
  local food = hurt:CreateTexture(nil, "ARTWORK")
  food:SetSize(18, 18)
  food:SetPoint("LEFT", 6, 0)
  food:SetTexture("Interface\\Icons\\INV_Misc_Food_15")
  food:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  hurt.words = S.text(hurt, 11, C.warn)
  hurt.words:SetPoint("LEFT", food, "RIGHT", 7, 0)
  hurt.words:SetText("Low health: eat first")
  hurt:Hide()
  f.hurt = hurt
  -- Above the ring: your damage over time on this enemy
  f.dotIcons = {}
  for i = 1, MAX_DOTS do f.dotIcons[i] = dotIcon(f) end

  -- Under the ring: a dark plate, then the name, why, and whatever else needs saying
  local words = CreateFrame("Frame", nil, f)
  words:SetSize(TEXT_WIDTH, 10)
  words:SetPoint("TOP", f, "CENTER", 0, -62)
  f.words = words
  S.plate(words)
  local function line(plate, size, color)
    local fs = S.text(plate, size, color)
    fs:SetWidth(TEXT_WIDTH - 20)
    fs:SetJustifyH("CENTER")
    fs:SetWordWrap(true)
    return fs
  end
  f.name = line(words, 17, C.accent)
  f.why = line(words, 12, C.ink)
  f.status = line(words, 12, C.warn)
  f.dots = line(words, 11, C.muted)

  -- Above the ring, growing up: the fight report, a level-up, what the demo plays. Under the
  -- ring its last lines, the goal for the next fight among them, ended behind the action bars.
  local note = CreateFrame("Frame", nil, f)
  note:SetSize(TEXT_WIDTH, 10)
  note:SetPoint("BOTTOM", f, "TOP", 0, NOTE_ABOVE)
  f.note = note
  S.plate(note)
  f.lesson = line(note, 14, C.accent)
  f.msg = line(note, 12, C.ink)
  f.hint = line(note, 11, C.muted)
  f.demoEnd = S.button(note, "", 170)
  f.demoEnd:SetPoint("BOTTOM", note, "BOTTOM", 0, 8)
  S.on(f.demoEnd, "OnClick", function() if Panel.demo then Panel.demo.click() end end)

  if db.showCoach == false then f:Hide() end
  return f
end

local function fill(s, item, alpha)
  if not item then
    s.title, s.hint, s.spell, s.bind = nil, nil, nil, nil
    s:Hide()
    return false
  end
  s.icon:SetTexture(item.icon or QUESTION)
  s.icon:SetDesaturated(false)
  s:SetAlpha(alpha or 1)
  ns.Style.setBadge(s.key, item.keybind or nil)
  s.timer:SetText("")
  if not s.words then   -- the time stands where there is no key: under both, it ran into the number of your mana
    s.timer:ClearAllPoints()
    s.timer:SetPoint(item.keybind and "BOTTOM" or "TOP", s, item.keybind and "TOP" or "BOTTOM", 0, item.keybind and 4 or -4)
  end
  s:Show()
  return true
end

-- Places a text line at height y inside the plate and returns the height below it.
local function place(fs, y, value, gap)
  fs:ClearAllPoints()
  if not value or value == "" then
    fs:SetText("")
    fs:Hide()
    return y
  end
  fs:SetText(value)
  fs:SetPoint("TOP", fs:GetParent(), "TOP", 0, y)
  fs:Show()
  return y - (fs:GetStringHeight() or 12) - (gap or 4)
end

-- Lays a plate's texts out from its top ({ text, value, gap }, an empty one is hidden) and makes the
-- plate as wide as the widest and as tall as all of them, plus `more` at its foot. No text: no plate.
local function fillPlate(plate, db, texts, more)
  local y, widest = -11, 0
  for _, l in ipairs(texts) do
    y = place(l[1], y, l[2], l[3])
    local w = l[1]:IsShown() and l[1]:GetStringWidth() or 0
    if type(w) == "number" and w > widest then widest = w end
  end
  plate:SetShown(y < -11)
  if y == -11 then return end
  plate:SetSize(widest > 0 and math.max(150, math.min(TEXT_WIDTH, widest + 40)) or TEXT_WIDTH, -y + 7 + (more or 0))
  ns.Style.apply(plate, db, 1)
end

-- The line runs from the ring to the outermost step on that side.
local function stretch(line, n)
  line:SetShown(n > 0)
  if n > 0 then line:SetWidth((spot(math.min(n, MAX_SIDE)))) end
end

-- The cue runs for a moment, then stops costing anything.
local function animate(f)
  local left = (Panel.pulseUntil or 0) - GetTime()
  if left <= 0 then
    f.pulse:SetAlpha(0)
    f.keyBadge:SetAlpha(1)
    f:SetScript("OnUpdate", nil)
    return
  end
  local phase = (GetTime() % 0.8) / 0.8
  local size = RING * (0.95 + 0.45 * phase)
  f.pulseFrame:SetSize(size, size)
  f.pulse:SetAlpha(0.85 * (1 - phase * phase))
  f.keyBadge:SetAlpha(phase < 0.5 and 1 or 0.5)   -- the key blinks too
end

-- A new key is needed: pulse the ring and, if you want it, play a short sound.
function Panel.cue(warn)
  local f = Panel.frame
  if not f then return end
  Panel.pulseUntil = GetTime() + 1.6
  ns.Style.on(f, "OnUpdate", animate)
  Panel.cues = (Panel.cues or 0) + 1
  if Panel.db.cue ~= "pulse" then ns.API[warn and "warn" or "click"]() end
end

-- view = { chain = steps (1 = now), planning, inCombat, done = { {label, icon, left, missed} },
--          dots = { {label, left} }, otherDotted, usesMana, manaPct, manaExact, manaLevel, drawMana, drawHurt (nil: not now),
--          missing = { {text, hint, icon, keybind, spell, badge, kind, use, soft} }, restMacro, status, statusKind ("warn"|"ok"), chased (an enemy came for you) }
function Panel.render(view)
  local f = Panel.frame
  if not f then return end
  local S, db = ns.Style, Panel.db
  local C = S.COLORS
  -- the demo is there to be seen, and its end button is on the ring: also for who hid the coach
  local wanted = db.showCoach ~= false or Panel.demo ~= nil
  if Panel.visible ~= wanted then
    Panel.visible = wanted
    if wanted then f:Show() else f:Hide() end
  end
  if not wanted then return end
  if Panel.scale ~= (db.scale or 1) then
    Panel.scale = db.scale or 1
    f:SetScale(Panel.scale)
    Panel.place()
  end
  if Panel.locked ~= (db.locked == true) then
    Panel.locked = db.locked == true
    f:EnableMouse(not Panel.locked)
  end
  -- A frame that takes the mouse takes the right button too: turning the camera, or a click on the
  -- enemy behind it, was lost. The icons only need clicks to drag the coach by. Hovering stays.
  local grab = not view.inCombat and not Panel.locked and db.clickable ~= false
  if Panel.grab ~= grab then
    Panel.grab = grab
    for _, list in ipairs({ f.done, f.upcoming, f.missing }) do
      for _, s in ipairs(list) do
        if not pcall(s.SetMouseClickEnabled, s, grab) then s:EnableMouse(grab) end
      end
    end
  end
  local compact = db.compact == true
  local steps = view.chain or {}
  local now = steps[1]

  -- Middle: what to press now (or, with nothing targeted, how your next pull starts)
  if now then
    f.icon:SetTexture(now.icon or QUESTION)
    f.icon:SetDesaturated(false)   -- always in colour: grey reads as "you cannot cast this"
    S.setBadge(f.keyBadge, now.keybind or nil)
    f.ring:SetAlpha(view.planning and 0.45 or 1)
  else
    f.icon:SetTexture(QUESTION)
    f.icon:SetDesaturated(true)
    S.setBadge(f.keyBadge, nil)
    f.ring:SetAlpha(0.25)
  end

  -- Something to do before the pull? soft: good to know, no reason to wait.
  local prepare, danger = false, view.danger == true
  for _, item in ipairs(view.missing or {}) do
    prepare = prepare or not item.soft
    danger = danger or item.kind == "danger"
  end
  Panel.mood = view.inCombat and "fight" or prepare and "prepare" or "calm"
  if Panel.danger ~= danger then
    Panel.danger = danger
    S.tint(f.ring, danger and C.danger or C.accent)
  end

  -- The cue. Most of a fight is one steady key (wand, attack). When something
  -- else comes up, or a spell was resisted, the ring pulses once.
  local cueKey = now and view.inCombat and not now.filler and (now.key .. (now.retry and "!" or "")) or nil
  if cueKey and cueKey ~= Panel.lastCue and (Panel.wasSteady or now.retry) and db.cue ~= "off" then Panel.cue() end
  -- Only when it starts: a sound that repeats while you walk to the tank would be one more thing to flee. The pause counts from
  -- the last moment it was true: after a change of target the two seconds of Engine.chased begin again, and that is no new attack.
  if view.chased then
    if db.cue ~= "off" and GetTime() - (Panel.chasedAt or -60) > 5 then Panel.cue(true) end
    Panel.chasedAt = GetTime()
  end
  Panel.lastCue = cueKey
  Panel.wasSteady = view.inCombat and now ~= nil and now.filler == true

  -- Left: before a fight, what to fix first; in a fight, what you already cast here.
  local before, after = Panel.steps(db)
  local missing = (not view.inCombat) and view.missing or {}
  -- Quiet when ready: with nothing targeted, nothing to prepare and nothing to
  -- warn about, the coach steps back. Anything to do before the pull brings it
  -- straight back.
  local quiet = view.planning and not view.inCombat and #missing == 0 and view.statusKind ~= "warn"
    and not (Panel.msgUntil and GetTime() < Panel.msgUntil)
  local goal = quiet and READY_ALPHA or 1
  local alpha = Panel.alpha or 1
  if alpha ~= goal then
    alpha = alpha < goal and math.min(goal, alpha + 0.25) or math.max(goal, alpha - 0.08)
    Panel.alpha = alpha
    f:SetAlpha(alpha)
  end
  Panel.quiet = quiet
  local shownLeft, listed = 0, math.min(#missing, MISSING_SLOTS)
  f.todo:SetShown(listed > 0)
  if listed > 0 then
    f.todo:SetHeight(todoHeight(listed))
    f.todo:SetPoint("RIGHT", f, "CENTER", -TODO_RIGHT, todoRise(listed))
    S.apply(f.todo, db, 1)
  end
  for i = 1, MISSING_SLOTS do
    local s, item = f.missing[i], missing[i]
    if fill(s, item) then
      s:ClearAllPoints()
      s:SetPoint("CENTER", f, "CENTER", todoAt(i, listed))
      s.words:SetWidth(TODO_W - 42 - (item.keybind and s.key:GetWidth() + 14 or 6))
      s.words:SetText(item.text)
      s.title, s.hint, s.spell, s.bind = item.text, item.hint, item.spell, item.keybind
      s.badgeText:SetText(item.badge or "")
      -- red: don't fight this; amber: fix before pulling; grey: good to know
      S.tint(s.edge, item.kind == "danger" and C.danger or item.kind == "info" and C.muted or C.warn)
    end
  end
  local done = view.done or {}
  for i = 1, MAX_SIDE do
    local s = f.done[i]
    local d = (#missing == 0 and i <= before) and done[#done - i + 1] or nil   -- the latest nearest the ring
    if fill(s, d, (s.fade or 1) * 0.85) then
      shownLeft = shownLeft + 1
      s.title = d.label
      if d.missed then
        -- resisted: it did not land
        s.timer:SetText(d.missed == "immune" and "immune" or "miss")
        s.timer:SetTextColor(C.danger[1], C.danger[2], C.danger[3])
        s.hint = d.missed == "immune" and "This enemy is immune to it." or "It was resisted: it did not land."
      elseif d.left then
        local soon = d.left <= 3
        s.timer:SetText(seconds(math.max(0, d.left)))
        local c = soon and C.danger or C.ink
        s.timer:SetTextColor(c[1], c[2], c[3])
        s.hint = d.left > 0 and (seconds(d.left) .. " left on this enemy.") or "Ran out on this enemy."
      else
        s.timer:SetText("done")
        s.timer:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        s.hint = "You cast it on this enemy."
      end
    end
  end
  stretch(f.lines[1], shownLeft)
  local hurt = listed == 0 and shownLeft == 0 and view.drawHurt ~= nil and view.drawHurt(f.hurt, 0.5)   -- as the list: under half
  f.hurt:SetShown(hurt)
  if hurt then S.apply(f.hurt, db, 1) end

  -- Right: what comes next. A step that isn't due yet says when it will be.
  local shownRight = 0
  for i = 1, MAX_SIDE do
    local s = f.upcoming[i]
    local st = i <= after and steps[i + 1] or nil
    if fill(s, st, s.fade) then
      shownRight = shownRight + 1
      s.title, s.bind = st.label, st.keybind
      if st.inSeconds then
        s.timer:SetText("in " .. seconds(st.inSeconds))
        s.hint = "Due again in " .. seconds(st.inSeconds) .. "."
      else
        s.hint = st.why
      end
    end
  end
  stretch(f.lines[2], shownRight)

  -- What a click would cast, for the buttons that lie over these icons before a fight (UI/Click.lua).
  -- Only worked out between fights: in a fight those buttons are hidden and may not be touched.
  if not view.inCombat then
    local clicks = {}
    for i = 1, MISSING_SLOTS + 1 + MAX_SIDE do clicks[i] = { x = 0, y = 0, size = 1 } end
    for i = 1, MISSING_SLOTS do
      local item, c = missing[i], clicks[i]
      if item then
        local x, y = todoAt(i, listed)
        c.x, c.y, c.w, c.h = x + TODO_W / 2 - 20, y, TODO_W - 12, TODO_ROW - 2   -- the whole line, not only its icon
        c.title, c.hint, c.bind = item.text, item.hint, item.keybind
        if item.spell then
          c.kind, c.value = "spell", item.spell
        elseif item.use == "rest" and view.restMacro then
          c.kind, c.value, c.does = "macro", view.restMacro, "drink and eat"
        end
      end
    end
    if not view.planning then
      for i = 1, 1 + MAX_SIDE do
        local st, c = steps[i], clicks[MISSING_SLOTS + i]
        if st and not st.melee and st.label and (i == 1 or i - 1 <= after) then
          c.kind, c.value, c.title, c.hint, c.bind = "spell", st.label, st.label, st.why, st.keybind
          if i == 1 then
            c.size = RING
          else
            local dx, rise, size = spot(i - 1)
            c.x, c.y, c.size = dx, rise, size
          end
        end
      end
    end
    Panel.clicks = clicks
  end

  -- Mana: the game draws the true value. If it ever refuses, show our guess and say so.
  if view.usesMana then
    f.bar:Show()
    local tone = C[MANA_BY_LEVEL[view.manaLevel or "high"] or "mana"]
    pcall(f.bar.SetStatusBarColor, f.bar, tone[1], tone[2], tone[3])
    local drawn = not Panel.manaRefused and view.drawMana and view.drawMana(f.bar, f.barText)
    if not drawn then
      if view.drawMana then Panel.manaRefused = true end
      if view.manaPct then
        f.bar:SetMinMaxValues(0, 100)
        f.bar:SetValue(view.manaPct)
        f.barText:SetText((view.manaExact and "%d%%" or "about %d%%"):format(math.floor(view.manaPct + 0.5)))
      else
        f.bar:Hide()
      end
    end
  else
    f.bar:Hide()
  end

  -- Your damage over time on this enemy: icons above the ring, centred, in the order you cast them
  local dots = db.showDots ~= false and view.dots or {}
  local shownDots = math.min(#dots, MAX_DOTS)
  for i = 1, MAX_DOTS do
    local d, item = f.dotIcons[i], dots[i]
    if i > shownDots then
      d:Hide()
    else
      d:ClearAllPoints()
      d:SetPoint("BOTTOM", f, "TOP", (i - (shownDots + 1) / 2) * (DOT + DOT_GAP), 18)
      d.icon:SetTexture(item.icon or QUESTION)
      local soon = item.left <= 3
      d.timer:SetText(seconds(math.max(0, item.left)))
      local c = soon and C.danger or C.ink
      d.timer:SetTextColor(c[1], c[2], c[3])
      -- the sweep runs by itself: only (re)start it when the spell was cast again
      if d.sweep and item.duration and item.start and (d.start ~= item.start or d.duration ~= item.duration) then
        pcall(d.sweep.SetCooldown, d.sweep, item.start, item.duration)
        d.start, d.duration = item.start, item.duration
      end
      d.label = item.label
      d:Show()
    end
  end

  local others = db.showDots ~= false and view.otherDotted or 0
  local dotLine = others > 0 and (others == 1 and "1 other enemy still ticking" or others .. " other enemies still ticking") or nil

  -- Under the ring: the name, why, then advice. Timers the icons already show are not repeated.
  local explain = view.status
  if view.statusKind == "ok" or (compact and #missing > 0) then explain = nil end
  local tone = (view.statusKind == "warn" or prepare) and C.warn or C.ink
  f.status:SetTextColor(tone[1], tone[2], tone[3])
  fillPlate(f.words, db, {
    { f.name, now and now.label .. (now.rank == 1 and ", rank 1" or "") or (view.status and "" or "Ready"), 3 }, { f.why, not compact and now and now.why or nil },
    { f.status, explain }, { f.dots, dotLine },
  })

  -- Above it: the last message. The report of one fight goes when the next one starts, or it
  -- would lie over that fight's debuff icons.
  if view.inCombat and not Panel.fighting and not Panel.demo then Panel.msgUntil = nil end
  Panel.fighting = view.inCombat
  if Panel.msgUntil and GetTime() > Panel.msgUntil then Panel.msgUntil = nil end
  local demo = Panel.demo
  f.demoEnd:SetShown(demo ~= nil)
  if demo then f.demoEnd.label:SetText(demo.label) end
  -- and over a long list "Before you pull", whose corner reaches under it
  f.note:SetPoint("BOTTOM", f, "TOP", 0, math.max(NOTE_ABOVE, listed > 0 and todoRise(listed) + todoHeight(listed) / 2 - RING / 2 + 10 or 0))
  fillPlate(f.note, db, { { f.lesson, Panel.msgUntil and Panel.msgHead, 3 }, { f.msg, Panel.msgUntil and Panel.msgText },
    { f.hint, demo and not db.locked and "Drag the ring to move the coach" } }, demo and 32)
end

-- Shows a few lines above the ring for a while (fight report, level-up). head: the one to remember, in gold above them.
function Panel.flash(lines, seconds, head)
  if not Panel.frame then return end
  Panel.msgText, Panel.msgHead = table.concat(lines, "\n"), head
  Panel.msgUntil = GetTime() + (seconds or 15)
end

-- While the demo plays (which is when you place the coach) its plate also says how to move the
-- coach and has a button that ends it. demo = { label, click }, or nil when it is over.
function Panel.setDemo(demo)
  Panel.demo = demo
  if not demo then Panel.msgUntil = nil end   -- its last line would stay above the ring for seconds
end

function Panel.resetPosition()
  if not Panel.frame then return end
  Panel.charDB.focusPos = nil
  Panel.place()
end
