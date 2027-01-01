-- How a page of the window (UI/Window.lua) fills the room it gets, as a web page does in a browser: letters keep their
-- size, a wider window gives longer lines first, and then a second and a third column.
--
-- A page lists its pieces in page.flow, top to bottom: { piece, x, gap under it, and
--   start = true    a new block begins here: a block is never cut, and may stand beside another one
--   wide = true     over all columns (the title); what follows begins under everything before it
--   beside = true   the next piece goes on the same line
--   lift = n        this much higher }
-- A piece is a text, a frame of a fixed size, or a frame with its own fit(width), which lays itself out and sets its height.
-- A text without words, or a piece whose `words` are "", takes no room.
local _, ns = ...

local Flow = {}
ns.Flow = Flow

-- Narrower than COLUMN a name and its "why" break into too many lines; wider than LINE the eye loses the next one.
local COLUMN, GAP, MOST, LINE = 340, 28, 3, 640

Flow.width = 456      -- what a page has now; the window sets it

function Flow.text(parent, text, size, color)
  local fs = ns.Style.text(parent, size, color)
  fs:SetWordWrap(true)
  fs:SetText(text)
  return fs
end

-- How high a text is at this width.
function Flow.wrap(fs, width)
  fs:SetWidth(width)
  local h = (fs:GetText() or "") ~= "" and fs:GetStringHeight() or 0
  return type(h) == "number" and h or 14
end

local function empty(piece)
  if piece.words then return piece.words == "" end
  return piece.GetStringHeight ~= nil and (piece:GetText() or "") == ""
end

local function blocksOf(flow)
  local blocks, block, fresh, beside = {}, nil, true, 0
  for _, e in ipairs(flow) do
    fresh = fresh or e.start == true
    local gone = empty(e[1])
    e[1]:SetShown(not gone)
    if not gone then
      local wide = e.wide == true
      if fresh or wide ~= block.wide then
        block, fresh = { wide = wide }, false
        blocks[#blocks + 1] = block
        if not wide then beside = beside + 1 end
      end
      block[#block + 1] = e
    end
  end
  return blocks, beside
end

local function place(block, x, y, width)
  for _, e in ipairs(block) do
    local piece, room = e[1], width - e[2]
    local h
    if piece.GetStringHeight then h = Flow.wrap(piece, room)
    else
      if piece.fit then piece.fit(room) end
      h = piece:GetHeight()
    end
    piece:ClearAllPoints()
    piece:SetPoint("TOPLEFT", x + e[2], -y + (e.lift or 0))
    if piece.fit then piece.down = y end
    if not e.beside then y = y + (type(h) == "number" and h or 14) + e[3] end
  end
  return y
end

function Flow.arrange(page)
  if not page.flow then return end   -- no profile yet: the page has nothing to say
  local width = Flow.width
  local blocks, beside = blocksOf(page.flow)
  local columns = math.max(1, math.min(MOST, beside, math.floor((width + GAP) / (COLUMN + GAP))))
  local each = math.min(LINE, math.floor((width - (columns - 1) * GAP) / columns))
  local floor = {}
  for i = 1, columns do floor[i] = 0 end
  for _, block in ipairs(blocks) do
    if block.wide then
      local y = place(block, 0, math.max(unpack(floor)), width)
      for i = 1, columns do floor[i] = y end
    else
      local at = 1
      for i = 2, columns do if floor[i] < floor[at] then at = i end end
      floor[at] = place(block, (at - 1) * (each + GAP), floor[at], each)
    end
  end
  page:SetSize(width, math.max(unpack(floor)) + 4)
  page.laid, page.columns = width, columns
end

-- Buttons beside each other; what does not fit goes on the next line. Each is a frame, or { its words, what a click does, its width }:
-- then it belongs to the row, and hides with it.
local HIGH = 26
function Flow.row(parent, ...)
  local f = CreateFrame("Frame", nil, parent)
  f.items = { ... }
  for i, item in ipairs(f.items) do
    if not item.SetPoint then
      f.items[i] = ns.Style.button(f, item[1], item[3])
      ns.Style.on(f.items[i], "OnClick", item[2])
    end
  end
  function f.fit(width)
    local x, y = 0, 0
    for _, item in ipairs(f.items) do
      local w = item:GetWidth()
      if x > 0 and x + w > width then x, y = 0, y + HIGH + 6 end
      item:ClearAllPoints()
      item:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
      x = x + w + 12
    end
    f:SetSize(width, y + HIGH)
  end
  return f
end
