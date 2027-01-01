-- Places and sizes for the fake game's frames, on the 1365 x 768 grid the design is drawn on.
-- The plain mock (mock.lua) answers "12 high" for every text and knows no place at all, so a
-- text laid over another one passed every test. With this, Style.layoutCheck has something to read.
--   dofile("tests/geometry.lua")(M)     before the addon loads; then M.rect(widget) and M.widgets
-- It is an estimate: letters are a little wider than in the game's own
-- font. Only the game itself can prove a layout (/coach debug).
local SCREEN_W, SCREEN_H = 1365, 768   -- another height: M.screenHigh(1080)
local PIXELS = { GameFontHighlightLarge = 16, GameFontHighlightMedium = 14, GameFontHighlight = 12, GameFontHighlightOutline = 12 }   -- the rest: 10
local WIDE = { { "[ijlI'|]", 0.25 }, { "[frt%(%)%.,:;!/ %-]", 0.34 }, { "[mwMW%%]", 0.88 }, { "[%u%d%+]", 0.67 } }   -- the rest: 0.57
local LINE = 1.2

local function letters(text, px)
  local w = 0
  for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    local share = 0.57
    for _, class in ipairs(WIDE) do if ch:find(class[1]) then share = class[2] break end end
    w = w + share * px
  end
  return w
end

return function(M)
  local place = setmetatable({}, { __mode = "k" })   -- widget -> { parent, points, text, scroll, offset }

  local function scaleOf(w)
    local s = 1
    while w and w ~= UIParent do s = s * (rawget(w, "scale") or 1); w = place[w] and place[w].parent end
    return s
  end
  local function font(w) return PIXELS[rawget(w, "template")] or 10 end
  -- The lines a text takes, and the widest of them.
  local function wrapped(w)
    local px, limit = font(w), rawget(w, "width")
    local lines, widest = 0, 0
    for paragraph in ((w.text or "") .. "\n"):gmatch("(.-)\n") do
      local x = 0
      lines = lines + 1
      for word in paragraph:gmatch("%S+%s*") do
        local bare = letters((word:gsub("%s+$", "")), px)
        if limit and rawget(w, "wrap") ~= false and x > 0 and x + bare > limit then lines, x = lines + 1, 0 end
        widest = math.max(widest, x + bare)
        x = x + letters(word, px)
      end
    end
    return (w.text or "") == "" and 0 or lines, widest, px
  end

  local rect
  local function size(w, axis)
    local set = rawget(w, axis)
    if set then return set end
    if not place[w].text then return 0 end
    local lines, widest, px = wrapped(w)
    if axis == "width" then return widest end
    return math.max(1, lines) * px * LINE
  end
  -- left, bottom, right, top on the screen; nil for a frame that was given no place
  function rect(w, depth)
    if w == UIParent then return 0, 0, SCREEN_W, SCREEN_H end
    local p = place[w]
    if not p or (depth or 0) > 60 then return nil end
    local s, at = scaleOf(w), {}
    if p.scroll then   -- the child of a scroll frame hangs from its top, moved up by what was scrolled
      local l, _, _, t = rect(p.scroll, (depth or 0) + 1)
      if not l then return nil end
      at.l, at.t = l, t + (place[p.scroll].offset or 0) * s
    end
    for _, a in ipairs(p.points) do
      local l, b, r, t = rect(a.to, (depth or 0) + 1)
      if not l then return nil end
      local x = (a.there:find("LEFT") and l or a.there:find("RIGHT") and r or (l + r) / 2) + a.x * s
      local y = (a.there:find("TOP") and t or a.there:find("BOTTOM") and b or (t + b) / 2) + a.y * s
      if a.here:find("LEFT") then at.l = x elseif a.here:find("RIGHT") then at.r = x else at.x = x end
      if a.here:find("TOP") then at.t = y elseif a.here:find("BOTTOM") then at.b = y else at.y = y end
    end
    if not (at.l or at.r or at.x) then return nil end
    local wide, high = size(w, "width") * s, size(w, "height") * s
    local l = at.l or (at.r and at.r - wide) or at.x - wide / 2
    local r = at.l and at.r or l + wide
    local b = at.b or (at.t and at.t - high) or (at.y or 0) - high / 2
    local t = at.b and at.t or b + high
    return l, b, r, t
  end

  local equip
  local function edge(i)
    return function(self)
      local v = select(i, rect(self))
      return v and v / scaleOf(self)
    end
  end
  local METHODS = {
    SetPoint = function(self, here, to, there, x, y)
      if type(to) ~= "table" and to ~= nil then to, there, x, y = nil, here, to, there end   -- SetPoint("LEFT", 8, 0)
      if type(there) == "number" then there, x, y = here, there, x end                       -- SetPoint("TOP", frame, 8, 0)
      rawset(self, "point", { here, to, there, x, y })
      local points = place[self].points
      for i = #points, 1, -1 do if points[i].here == here then table.remove(points, i) end end
      points[#points + 1] = { here = here, to = to or place[self].parent or UIParent, there = there or here, x = x or 0, y = y or 0 }
    end,
    ClearAllPoints = function(self) place[self].points = {} end,
    SetAllPoints = function(self, to)
      place[self].points = {}
      to = type(to) == "table" and to or place[self].parent
      self:SetPoint("TOPLEFT", to, "TOPLEFT", 0, 0); self:SetPoint("BOTTOMRIGHT", to, "BOTTOMRIGHT", 0, 0)
    end,
    SetWordWrap = function(self, on) rawset(self, "wrap", on) end,
    SetScrollChild = function(self, child) place[child].scroll = self end,
    SetVerticalScroll = function(self, offset) place[self].offset = offset end,
    GetParent = function(self) return place[self].parent end,
    IsVisible = function(self)
      while self and self ~= UIParent do
        if not self.shown then return false end
        self = place[self] and place[self].parent
      end
      return true
    end,
    GetCenter = function(self)
      local l, b, r, t = rect(self)
      if l then return (l + r) / 2 / scaleOf(self), (b + t) / 2 / scaleOf(self) end
    end,
    GetEffectiveScale = function(self) return scaleOf(self) end,
    GetLeft = edge(1), GetBottom = edge(2), GetRight = edge(3), GetTop = edge(4),
    GetWidth = function(self) local l, _, r = rect(self); return l and (r - l) / scaleOf(self) or size(self, "width") end,
    GetHeight = function(self) local l, b, _, t = rect(self); return l and (t - b) / scaleOf(self) or size(self, "height") end,
    GetStringWidth = function(self) return (select(2, wrapped(self))) end,
    GetStringHeight = function(self) return math.max(1, (wrapped(self))) * font(self) * LINE end,
    IsTruncated = function(self)
      local _, widest = wrapped(self)
      return rawget(self, "width") ~= nil and widest > rawget(self, "width") + 0.5
    end,
  }
  local TEXT_ONLY = { GetStringWidth = true, GetStringHeight = true, IsTruncated = true, SetWordWrap = true }
  function equip(w, parent, text)
    place[w] = { parent = parent, points = {}, text = text }
    M.widgets[#M.widgets + 1] = w
    -- a frame has no words, and the addon tells the two apart by that
    for name, fn in pairs(METHODS) do if text or not TEXT_ONLY[name] then rawset(w, name, fn) end end
    for _, maker in ipairs({ "CreateTexture", "CreateFontString", "CreateMaskTexture" }) do
      local plain = w[maker]
      rawset(w, maker, function(self, ...) return equip(plain(self, ...), self, maker == "CreateFontString") end)
    end
    return w
  end

  M.widgets = {}
  local plain = CreateFrame
  function CreateFrame(kind, name, parent, template) return equip(plain(kind, name, parent, template), parent or UIParent) end
  UIParent.GetWidth, UIParent.GetHeight = function() return SCREEN_W end, function() return SCREEN_H end
  M.rect = rect
  function M.screenHigh(high) SCREEN_H = high end
  return M
end
