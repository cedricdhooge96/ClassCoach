-- What every ClassCoach screen is made of: the colours, the text sizes, and the parts a screen is built from
-- (panel, plate, header, button, icon, level disc, key badge). A screen draws nothing of its own that is
-- here already: that is what makes them look like one addon.
-- The parts wear the game's own art (Style.art), so ClassCoach looks at home and downloads nothing for it.
-- A client without such a piece of art gets flat colours: plainer, never broken.
local _, ns = ...

local Style = {}
ns.Style = Style

local MEDIA = "Interface\\AddOns\\ClassCoach\\Media\\"
Style.MEDIA = MEDIA
-- The game's own round mask (the one behind unit portraits).
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

Style.COLORS = {
  ink = { 1, 1, 1 }, muted = { 0.84, 0.81, 0.75 }, dark = { 0.055, 0.039, 0.027 }, line = { 0.541, 0.416, 0.208 },
  accent = { 1, 0.82, 0 }, mana = { 0.310, 0.561, 0.902 }, warn = { 1, 0.69, 0.40 }, danger = { 1, 0.40, 0.34 }, ok = { 0.553, 0.863, 0.553 },
  xp = { 0.580, 0.408, 0.878 }, rested = { 0.310, 0.639, 0.780 },
  board = { 0.102, 0.078, 0.047 },   -- behind a group of rows; opaque, because a client blends thin white in its own way
  page = { 0.169, 0.102, 0.043 }, seal = { 0.549, 0.110, 0.075 },   -- the two inks on parchment
}

-- Text: always one of the game's own font objects, picked by size. ClassCoach had typefaces of its own up to 1.5, as
-- an option: set while the addon loads they drew nothing on some texts, and they were half of the download.
local GAME_FONTS = {   -- { from this design size up, the font, the same with an outline }
  { 17, "GameFontHighlightLarge", "GameFontHighlightLarge" },
  { 13.5, "GameFontHighlightMedium", "GameFontHighlightMedium" },
  { 11.5, "GameFontHighlight", "GameFontHighlightOutline" },
  { 0, "GameFontHighlightSmall", "GameFontHighlightSmallOutline" },
}
local function gameFont(size, flags)
  for _, row in ipairs(GAME_FONTS) do
    if size >= row[1] then
      local name = flags == "OUTLINE" and row[3] or row[2]
      if type(_G[name]) == "table" then return name end
      if type(_G[row[2]]) == "table" then return row[2] end
    end
  end
  return "GameFontHighlightSmall"
end

local known = setmetatable({}, { __mode = "k" })   -- every text made here, for Style.layoutCheck

-- A text that holds words and measures nothing. A text the game keeps secret
-- (seen in game: comparing it raised an error) is unknown, never "nothing".
local function plainText(fs)
  local ok, text = pcall(fs.GetText, fs)
  if not ok or (issecretvalue and issecretvalue(text)) or type(text) ~= "string" then return nil end
  return text
end
local function drawsNothing(fs)
  local text = fs.GetText and plainText(fs)
  if not text or text == "" then return false end
  local w = fs.GetStringWidth and fs:GetStringWidth()
  if issecretvalue and issecretvalue(w) then return false end
  return type(w) == "number" and w <= 0
end

-- A text. `flags` is "OUTLINE" for text that sits straight on the game world, with no plate behind it.
function Style.text(parent, size, color, flags)
  local fs = parent:CreateFontString(nil, "OVERLAY", gameFont(size, flags))
  known[fs] = true
  local c = color or Style.COLORS.ink
  fs:SetTextColor(c[1], c[2], c[3])
  fs:SetJustifyH("LEFT")
  -- the game sets wrapped lines so close that two lines read as one block; DialogueUI, the best looking text we know here, uses a third
  fs:SetSpacing(math.floor(size * 0.25))
  return fs
end

-- In the real game: which of ClassCoach's texts do not fit. No tool outside the
-- game can draw its fonts, so the game itself is asked: a text it cut short
-- (IsTruncated), one that holds words and measures nothing (not drawn), and two
-- texts of the same frame drawn over each other. Returns lines in words.
function Style.layoutCheck()
  local function call(fs, m)
    local f = fs[m]
    if type(f) ~= "function" then return nil end
    local ok, v = pcall(f, fs)
    if ok and not (issecretvalue and issecretvalue(v)) then return v end
  end
  local issues, byParent, seen = {}, {}, 0
  for fs in pairs(known) do
    seen = seen + 1
    if seen > 2000 then break end
    local text = call(fs, "GetText")
    if type(text) == "string" and text ~= "" and call(fs, "IsVisible") == true then
      local label = '"' .. text:gsub("%s+", " "):sub(1, 34) .. '"'
      if call(fs, "IsTruncated") == true then issues[#issues + 1] = label .. " is cut short" end
      if drawsNothing(fs) then issues[#issues + 1] = label .. " measures nothing: it is not drawn" end
      local l, r, t, b = call(fs, "GetLeft"), call(fs, "GetRight"), call(fs, "GetTop"), call(fs, "GetBottom")
      if type(l) == "number" and type(r) == "number" and type(t) == "number" and type(b) == "number" then
        local p = call(fs, "GetParent") or "none"
        byParent[p] = byParent[p] or {}
        local list = byParent[p]
        list[#list + 1] = { label = label, l = l, r = r, t = t, b = b }
      end
    end
  end
  for _, list in pairs(byParent) do
    for i = 1, math.min(#list, 200) do
      for j = i + 1, math.min(#list, 200) do
        local a, c = list[i], list[j]
        local wide = math.min(a.r, c.r) - math.max(a.l, c.l)
        local high = math.min(a.t, c.t) - math.max(a.b, c.b)
        if wide > 2 and high > 2 then issues[#issues + 1] = a.label .. " and " .. c.label .. " are drawn over each other" end
      end
    end
  end
  table.sort(issues)
  return issues
end

-- One text in words, for /coach check: which font it reports, how wide it measures, whether it is shown.
function Style.describe(fs)
  local ok, path, size = pcall(fs.GetFont, fs)
  local file = ok and type(path) == "string" and path:match("[^\\/]+$") or "no font"
  local text = fs.GetText and fs:GetText()
  local w = fs.GetStringWidth and fs:GetStringWidth()
  return ("%s %s, %d letters, width %s, %s"):format(file, type(size) == "number" and ("%.0f"):format(size) or "?",
    type(text) == "string" and #text or 0, type(w) == "number" and ("%.0f"):format(w) or "?", fs:IsShown() and "shown" or "hidden")
end

function Style.tint(tex, c, a)
  tex:SetVertexColor(c[1], c[2], c[3], a or 1)
end

-- One of ClassCoach's own shapes (ring, ring_bold, disc, pulse), filling `parent`.
function Style.shape(parent, name, layer, sub)
  local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
  t:SetTexture(MEDIA .. name)
  t:SetAllPoints(parent)
  return t
end

-- Cuts a square spell icon into a circle. If the game refuses the mask, the
-- icon stays square with its border cropped: plainer, never broken.
function Style.round(owner, icon)
  -- spell art has a bevelled border built in: cut it off first, or it shows on the circle's edge
  pcall(icon.SetTexCoord, icon, 0.07, 0.93, 0.07, 0.93)
  local ok = pcall(function()
    local mask = owner:CreateMaskTexture()
    mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
  end)
  return ok
end

-- Four straight lines around a frame: the game has no border of its own to give.
local EDGES = {
  { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
  { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false },
}
function Style.edges(f, layer, thickness, color)
  local lines = {}
  for i, e in ipairs(EDGES) do
    local line = f:CreateTexture(nil, layer)
    line:SetPoint(e[1])
    line:SetPoint(e[2])
    if e[3] then line:SetHeight(thickness) else line:SetWidth(thickness) end
    line:SetColorTexture(color[1], color[2], color[3], 1)
    lines[i] = line
  end
  return lines
end

-- "Where to stand: behind the enemy." is a heading and its words. A long part before the colon is a sentence, not a name.
function Style.split(line)
  local head, rest = line:match("^([^:.!?\n]+): (.+)$")
  if head and #head <= 44 then return head, (rest:gsub("^%l", string.upper)) end
  return nil, line
end

-- A paragraph as one line for each sentence. A question stays with its answer.
function Style.sentences(text)
  return (text:gsub("([%.!]) (%u)", "%1\n%2"))
end

-- Short points under each other, with room between them: what was one block of text. set(words, plain): a point for each line of
-- `words`, its name as a heading (Style.split) unless plain. It stands in Window.arrange's flow as { list, x, gap, list = true }.
function Style.list(parent, width, c)
  local C = Style.COLORS
  c = c or { dot = C.accent, head = C.ink, text = C.muted }
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(width, 1)
  f.rows, f.words = {}, ""
  function f.set(words, plain)
    f.words = words or ""
    local y, n = 0, 0
    for line in f.words:gmatch("[^\n]+") do
      n = n + 1
      local r = f.rows[n]
      if not r then
        r = { dot = f:CreateTexture(nil, "ARTWORK"), head = Style.text(f, 12, c.head), text = Style.text(f, 12, c.text) }
        r.dot:SetTexture(Style.MEDIA .. "disc")
        r.dot:SetSize(5, 5)
        Style.tint(r.dot, c.dot)
        for _, fs in ipairs({ r.head, r.text }) do
          fs:SetWidth(width - 14); fs:SetWordWrap(true)
          if c.flat then fs:SetShadowColor(0, 0, 0, 0) end
        end
        f.rows[n] = r
      end
      local head, text = nil, line
      if not plain then head, text = Style.split(line) end
      r.dot:SetPoint("TOPLEFT", 1, y - 5)
      r.head:SetText(head or "")
      r.text:SetText(text)
      r.head:SetPoint("TOPLEFT", 14, y)
      if head then y = y - (r.head:GetStringHeight() or 12) - 2 end
      r.text:SetPoint("TOPLEFT", 14, y)
      y = y - (r.text:GetStringHeight() or 12) - 8
      for _, piece in ipairs({ r.dot, r.head, r.text }) do piece:Show() end
    end
    for i = n + 1, #f.rows do for _, key in ipairs({ "dot", "head", "text" }) do f.rows[i][key]:Hide() end end
    f:SetHeight(math.max(1, -y - 8))
    return f
  end
  return f
end

-- The tooltip every icon shares. An icon sets what it has: title, spell (what
-- to cast), bind (its key), does (what a click does, on a clickable icon), hint (a paragraph a line; with `listed` a
-- list), leftClick and rightClick (what they do).
function Style.tooltip(self)
  if type(self.title) ~= "string" or not GameTooltip then return end
  local key = type(self.bind) == "string" and self.bind or nil
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(self.title, 1, 0.82, 0.2)
  if self.clickable then
    GameTooltip:AddLine("Click to " .. (type(self.does) == "string" and self.does or "cast it") .. (key and (" (or press " .. key .. ")") or "") .. ".", 1, 1, 1)
  elseif type(self.spell) == "string" then
    GameTooltip:AddLine("Cast " .. self.spell .. (key and (" (" .. key .. ")") or ""), 1, 1, 1)
  elseif key then
    GameTooltip:AddLine("Key " .. key, 1, 1, 1)
  end
  -- One idea, one paragraph: given as one text, the game sets the lines so close that a list reads as a single sentence.
  if type(self.hint) == "string" then
    local several = self.hint:find("\n", 1, true) ~= nil and not self.listed
    for line in self.hint:gmatch("[^\n]+") do
      if not self.listed then GameTooltip:AddLine(" ") end
      local head, words = nil, line
      if several then head, words = Style.split(line) end
      if head then GameTooltip:AddLine(head, 1, 0.82, 0.2) end
      GameTooltip:AddLine((self.listed and "\226\128\162 " or "") .. words, 0.9, 0.9, 0.9, true)
    end
  end
  local does = Style.COLORS.accent
  if type(self.leftClick) == "string" or type(self.rightClick) == "string" then GameTooltip:AddLine(" ") end
  if type(self.leftClick) == "string" then GameTooltip:AddLine("Click to " .. self.leftClick .. ".", does[1], does[2], does[3]) end
  if type(self.rightClick) == "string" then GameTooltip:AddLine("Right-click to " .. self.rightClick .. ".", does[1], does[2], does[3]) end
  GameTooltip:Show()
end
function Style.hideTooltip()
  if GameTooltip then GameTooltip:Hide() end
end

-- The small dark square that shows a key.
function Style.badge(parent, size)
  local b = CreateFrame("Frame", nil, parent)
  b:SetSize(size, size)
  b.size = size
  local c = Style.COLORS
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(c.dark[1], c.dark[2], c.dark[3], 1)
  Style.edges(b, "BORDER", 1, c.line)
  b.text = Style.text(b, math.floor(size * 0.62 + 0.5), c.accent)
  b.text:SetPoint("CENTER")
  b.text:SetJustifyH("CENTER")
  return b
end

-- Shows a key on a badge, or hides the badge when there is none. A long key
-- ("SF1") widens the badge instead of spilling out of it.
function Style.setBadge(b, key)
  if not key or key == "" then
    b.text:SetText("")
    b:Hide()
    return
  end
  b.text:SetText(key)
  local w = b.text.GetStringWidth and b.text:GetStringWidth()
  b:SetWidth(math.max(b.size, (type(w) == "number" and w or 0) + 8))
  b:Show()
end

-- One piece of the game's art on a texture; false when this client does not have it. margin: how much of its
-- edge keeps its size while the middle is stretched.
function Style.art(tex, name, margin)
  if not ns.API.hasArt(name) then return false end
  tex:SetAtlas(name)
  if margin then pcall(tex.SetTextureSliceMargins, tex, margin, margin, margin, margin) end
  return true
end

-- The game paints a background for every class and specialization, for its talent window. Forever's own names for two of
-- them have none: they wear the nearest.
local PAINTED = { combat = "outlaw", feraltank = "guardian" }
function Style.painting(tex)
  local p = ns.C.profile
  local spec = p and p.spec and p.spec:lower():gsub("%s", "") or ""
  return p ~= nil and Style.art(tex, ("talents-background-%s-%s"):format(p.class:lower(), PAINTED[spec] or spec))
end

-- The game's own red button, from its three pieces, because its template brings scripts and sounds of its own.
local ENDS = 114 / 128   -- how wide an end is for its height
function Style.button(parent, label, width)
  local C = Style.COLORS
  local b = CreateFrame("Button", nil, parent)
  local height = 26
  b:SetSize(width or 120, height)
  local parts = {}
  for i, name in ipairs({ "128-RedButton-Left%s", "_128-RedButton-Center%s", "128-RedButton-Right%s" }) do
    local t = b:CreateTexture(nil, "BACKGROUND")
    t:SetHeight(height)
    parts[i] = { t, name }
  end
  local left, middle, right = parts[1][1], parts[2][1], parts[3][1]
  left:SetPoint("LEFT"); left:SetWidth(height * ENDS)
  right:SetPoint("RIGHT"); right:SetWidth(height * ENDS)
  middle:SetPoint("LEFT", left, "RIGHT"); middle:SetPoint("RIGHT", right, "LEFT")
  b.label = Style.text(b, 12, C.accent)
  b.label:SetPoint("CENTER", 0, 1)
  b.label:SetJustifyH("CENTER")
  b.label:SetText(label)
  b.lit = b:CreateTexture(nil, "ARTWORK")
  b.lit:SetPoint("TOPLEFT", 4, -4); b.lit:SetPoint("BOTTOMRIGHT", -4, 4)
  b.lit:SetColorTexture(1, 0.6, 0.4, 0.16)
  b.lit:Hide()
  -- state: "" (at rest), "-Pressed" or "-Disabled"
  function b.look(state)
    for _, part in ipairs(parts) do
      if not Style.art(part[1], part[2]:format(state)) then part[1]:SetColorTexture(0.42, state == "-Disabled" and 0.40 or 0.05, state == "-Disabled" and 0.38 or 0.04, 1) end
    end
    b.label:SetPoint("CENTER", state == "-Pressed" and 1 or 0, state == "-Pressed" and -1 or 1)
  end
  -- off: it is there, but does nothing now
  function b.setOff(off)
    b.off = off == true
    b.look(b.off and "-Disabled" or "")
    local c = b.off and C.muted or C.accent
    b.label:SetTextColor(c[1], c[2], c[3])
    if b.off then b.lit:Hide() end
  end
  Style.on(b, "OnEnter", function(self) if not self.off then self.lit:Show() end end)
  Style.on(b, "OnLeave", function(self) self.lit:Hide() end)
  Style.on(b, "OnMouseDown", function(self) if not self.off then self.look("-Pressed") end end)
  Style.on(b, "OnMouseUp", function(self) if not self.off then self.look("") end end)
  b.look("")
  return b
end

-- A choice of less weight beside such a button ("Later"): words that light up.
function Style.link(parent, label, size, color)
  local c = color or Style.COLORS.muted
  local b = CreateFrame("Button", nil, parent)
  b.label = Style.text(b, size or 12, c)
  b.label:SetPoint("LEFT")
  function b.setLabel(text)
    b.label:SetText(text)
    local w = b.label:GetStringWidth()
    b:SetSize((type(w) == "number" and w or 40) + 8, 26)
  end
  b.setLabel(label)
  Style.on(b, "OnEnter", function() b.label:SetTextColor(1, 1, 1) end)
  Style.on(b, "OnLeave", function() b.label:SetTextColor(c[1], c[2], c[3]) end)
  return b
end

-- A square spell picture with a thin bronze edge.
function Style.icon(parent, size)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)
  f.edge = f:CreateTexture(nil, "BACKGROUND")
  f.edge:SetPoint("TOPLEFT", -1, 1); f.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  local c = Style.COLORS.line
  f.edge:SetColorTexture(c[1], c[2], c[3], 1)
  f.picture = f:CreateTexture(nil, "ARTWORK")
  f.picture:SetAllPoints()
  f.picture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  function f.set(texture) f.picture:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark") end
  return f
end

-- A level (or the number of a step) in a bronze circle; on: yours, now.
function Style.disc(parent, size)
  local C = Style.COLORS
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)
  local fill = Style.shape(f, "disc", "BACKGROUND")
  local rim = Style.shape(f, "ring", "BORDER")
  f.text = Style.text(f, size > 28 and 14 or 12, C.muted)
  f.text:SetPoint("CENTER")
  f.text:SetJustifyH("CENTER")
  function f.set(text, on)
    f.text:SetText(tostring(text))
    Style.tint(fill, on and { 0.353, 0.231, 0.078 } or { 0.114, 0.078, 0.043 })
    Style.tint(rim, on and { 0.788, 0.631, 0.306 } or C.line)
    local c = on and C.accent or C.muted
    f.text:SetTextColor(c[1], c[2], c[3])
  end
  return f
end

-- The head of a part of a list, as in the game's quest tracker.
Style.HEADER = 30
function Style.header(parent, width)
  local C = Style.COLORS
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(width, Style.HEADER)
  f.art = f:CreateTexture(nil, "BACKGROUND")
  f.art:SetAllPoints()
  if not Style.art(f.art, "ui-questtracker-primary-objective-header") then f.art:SetColorTexture(0.25, 0.15, 0.06, 0.8) end
  f.text = Style.text(f, 13.5, C.accent)
  f.text:SetPoint("LEFT", 12, 0)
  return f
end

-- A script handler that can never raise an error into the game: a problem goes to the
-- addon's own log instead. Every handler in UI/ is set with Style.on; a test reads the source.
function Style.guard(fn)
  return function(...)
    local ok, err = pcall(fn, ...)
    if not ok and ns.API and ns.API.log then ns.API.log("panel: %s", tostring(err)) end
  end
end
function Style.on(frame, script, fn) frame:SetScript(script, Style.guard(fn)) end

-- What stands behind a list or a window: near black with a bronze edge. Flat on purpose: the game's own panel art
-- (common-dropdown-bg) has a see-through margin, and words at the edge stood outside it.
function Style.panel(f)
  local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
  bg:SetAllPoints()
  f.panelBg = bg
  local c = Style.COLORS.dark
  bg:SetColorTexture(c[1], c[2], c[3], 1)
  Style.edges(f, "BORDER", 1, Style.COLORS.line)
end

-- What stands behind a card beside one of the game's windows, as around ClassCoach's own window: bronze, and a
-- black line around it that holds the card apart from a light world.
function Style.frame(f)
  local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
  bg:SetAllPoints()
  local c = Style.COLORS.dark
  bg:SetColorTexture(c[1], c[2], c[3], 1)
  for out, edge in pairs({ [3] = { 3, { 0.478, 0.353, 0.173 } }, [4] = { 1, { 0, 0, 0 } } }) do
    local around = CreateFrame("Frame", nil, f)
    around:SetPoint("TOPLEFT", -out, out)
    around:SetPoint("BOTTOMRIGHT", out, -out)
    Style.edges(around, "BORDER", edge[1], edge[2])
  end
end

-- What stands behind the one thing to read now: a worn board in a bronze frame. The art has a shadow around it, that falls outside.
function Style.plate(f)
  local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
  bg:SetPoint("TOPLEFT", -8, 6)
  bg:SetPoint("BOTTOMRIGHT", 8, -6)
  f.panelBg = bg
  if not Style.art(bg, "delves-scenario-frame", 26) then
    bg:SetAllPoints()
    bg:SetColorTexture(0.16, 0.10, 0.05, 1)
    Style.edges(f, "BORDER", 1, Style.COLORS.line)
  end
end

-- The game counts a frame's place in the frame's own size, so a panel ran away from its place when
-- the player made it bigger, up to under the settings window. Every saved place and every default is
-- in the units of the screen, and divided by the size only here.
function Style.scale(f)
  local scale = f:GetScale()
  return type(scale) == "number" and scale > 0 and scale or 1
end
function Style.put(f, pos)
  local scale = Style.scale(f)
  -- The client also keeps the place of a named frame you dragged: one place for each frame is enough, ours.
  pcall(f.SetDontSavePosition, f, true)
  f:ClearAllPoints()
  f:SetPoint(pos[1], UIParent, pos[2], pos[3] / scale, pos[4] / scale)
end

-- Pins a panel by the edge that faces the middle of the screen. A panel in
-- the lower half is held by its bottom edge and grows upward; one in the upper
-- half is held by its top and grows downward. Either way it grows away from
-- the screen edge, where your action bars are, instead of over them.
-- Returns the position to save, or nil when the frame has no place yet.
function Style.pin(f)
  local left, bottom, top = f:GetLeft(), f:GetBottom(), f:GetTop()
  local screen, scale = UIParent:GetHeight(), Style.scale(f)
  if type(left) ~= "number" or type(bottom) ~= "number" or type(top) ~= "number" or type(screen) ~= "number" then return nil end
  local lower = (bottom + top) / 2 * scale < screen / 2
  local pos = lower and { "BOTTOMLEFT", "BOTTOMLEFT", left * scale, bottom * scale } or { "TOPLEFT", "BOTTOMLEFT", left * scale, top * scale }
  Style.put(f, pos)
  return pos
end

-- A saved position from before panels were pinned (it let them grow both ways).
function Style.unpinned(pos)
  return pos ~= nil and not (pos[2] == "BOTTOMLEFT" and (pos[1] == "BOTTOMLEFT" or pos[1] == "TOPLEFT"))
end

-- Cheap to call every render: only touches the frame when a value changed.
function Style.apply(f, db, scale)
  local alpha = (db.opacity or 90) / 100
  if f.skinAlpha ~= alpha then
    f.skinAlpha = alpha
    f.panelBg:SetAlpha(alpha)
  end
  scale = scale or 1
  if f.skinScale ~= scale then
    f.skinScale = scale
    f:SetScale(scale)
  end
end
