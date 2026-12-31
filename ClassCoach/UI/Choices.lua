-- "What to use": the page of the settings window (and /coach use) that explains every family
-- of which only one can be on, such as a Paladin's Blessings: which one now, why, and when the
-- others are better. The checklist only names a missing one; a player asked which, and why.
-- What to say comes from Engine.choices and the profile's `choices`; nothing here knows a class.
local _, ns = ...

local Choices = { width = ns.Window.WIDTH }
ns.Choices = Choices

local S, C = ns.Style, ns.Style.COLORS
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local ICON, TEXT_X, RIGHT_W, PAD = 28, 54, 78, 9   -- a row: the round icon, its words, the column with "now"
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }

local function ink(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

-- One spell of a family. The one for now wears the coach's gold ring and a "now" tag.
-- The page "Legacy points" (UI/Legacy.lua) is made of the same rows.
local function newRow(box)
  local r = CreateFrame("Frame", nil, box)
  r.wash = r:CreateTexture(nil, "BACKGROUND")
  r.wash:SetAllPoints()
  r.wash:SetColorTexture(0.2, 0.14, 0.05, 1)
  r.bar = r:CreateTexture(nil, "BORDER")
  r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT"); r.bar:SetWidth(2)
  r.bar:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
  r.rule = r:CreateTexture(nil, "BORDER")
  r.rule:SetPoint("TOPLEFT", 12, 0); r.rule:SetPoint("TOPRIGHT", -12, 0); r.rule:SetHeight(1)
  r.rule:SetColorTexture(C.line[1], C.line[2], C.line[3], 0.7)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ICON, ICON)
  r.icon:SetPoint("TOPLEFT", 14, -PAD)
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.ring = r:CreateTexture(nil, "BORDER")
  r.ring:SetPoint("TOPLEFT", r.icon, "TOPLEFT", -2, 2)
  r.ring:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 2, -2)
  r.ring:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
  local width = Choices.width - TEXT_X - RIGHT_W - 12
  r.name = S.text(r, 13, C.ink)
  r.name:SetPoint("TOPLEFT", TEXT_X, -PAD)
  r.name:SetWidth(width)
  r.text = S.text(r, 11, C.muted)
  r.text:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
  r.text:SetWidth(width)
  r.text:SetWordWrap(true)
  r.pill = r:CreateTexture(nil, "ARTWORK")
  r.pill:SetTexture(S.MEDIA .. "pill")
  r.pill:SetTexCoord(0, 1, 0.25, 0.75)   -- the capsule fills the middle half of its file
  r.pill:SetSize(38, 18)
  r.pill:SetPoint("TOPRIGHT", -12, -PAD)
  S.tint(r.pill, C.accent)
  r.now = S.text(r, 11, C.dark)
  r.now:SetPoint("CENTER", r.pill, "CENTER", 0, 0)
  r.now:SetShadowColor(0, 0, 0, 0)   -- the game's fonts have a black shadow: on dark letters it is a smudge
  r.later = S.text(r, 11, C.muted)
  r.later:SetPoint("TOPRIGHT", -12, -PAD - 1)
  return r
end

-- "at level 40" for a spell you do not have yet.
local function whenLearned(key, s)
  local data = ns.SpellData and ns.SpellData[ns.C.class] and ns.SpellData[ns.C.class][key]
  if data and data.level and data.level > s.level then return "at level " .. data.level end
  return "not learned"
end

-- Fills a row and returns its height. look = { name, text, icon, picked = the tag of the gold one ("now"),
-- right = the words in that place on another one, off = not yours yet }
local function fillRow(r, look, first)
  local picked = look.picked ~= nil
  r.wash:SetShown(picked); r.bar:SetShown(picked); r.ring:SetShown(picked); r.pill:SetShown(picked)
  r.rule:SetShown(not first)
  r.icon:SetTexture(look.icon or QUESTION)
  r.icon:SetDesaturated(look.off == true)
  r.icon:SetAlpha(look.off and 0.5 or 1)
  ink(r.name, picked and C.accent or look.off and C.muted or C.ink)
  ink(r.text, picked and C.ink or C.muted)
  r.name:SetText(look.name)
  r.text:SetText(look.text or "")
  r.now:SetText(look.picked or "")
  r.later:SetText(look.right or "")
  local height = PAD + math.max(ICON, r.name:GetStringHeight() + 3 + r.text:GetStringHeight()) + PAD
  r:SetHeight(height)
  return height
end

-- Fills a box with rows, one under the other. rows: the frames it has; looks: what they say.
local function fillBox(box, rows, looks)
  local y = 0
  for i, look in ipairs(looks) do
    local r = rows[i] or newRow(box)
    rows[i] = r
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -y)
    r:SetPoint("TOPRIGHT", 0, -y)
    r:Show()
    y = y + fillRow(r, look, i == 1)
  end
  for i = #looks + 1, #rows do rows[i]:Hide() end
  box:SetHeight(y)
  box:Show()
end

local function newBox(page)
  local box = CreateFrame("Frame", nil, page)
  box:SetWidth(Choices.width)
  box.bg = box:CreateTexture(nil, "BACKGROUND")
  box.bg:SetAllPoints()
  box.bg:SetColorTexture(C.board[1], C.board[2], C.board[3], 1)
  return box
end
Choices.newBox, Choices.fillBox = newBox, fillBox

-- Said at the right of a family's name: is the right one on you?
local function status(family)
  if family.ok == nil or family.kind == "info" then return "", C.muted end
  local on
  for _, row in ipairs(family.rows) do if row.key == family.now then on = row.name or row.key end end
  if family.ok then return on and on .. " is on" or family.pick and "It is on" or "None now", C.ok end
  return on and on .. " is on" or "None is on", C.warn
end

local function newFamily(page)
  local f = { rows = {} }
  f.head = S.text(page, 13, C.ink)
  f.status = S.text(page, 11, C.muted)
  f.status:SetPoint("RIGHT", f.head, "LEFT", Choices.width, 0)   -- level with the name, at the page's right edge
  f.box = newBox(page)
  f.note = S.list(page, Choices.width)
  return f
end

local function fillFamily(f, family, s)
  f.head:SetText((family.name:gsub("^%l", string.upper)))   -- the profile writes it as in "No weapon buff"
  local text, tone = status(family)
  f.status:SetText(text)
  ink(f.status, tone)
  local looks = {}
  for i, row in ipairs(family.rows) do
    looks[i] = { name = row.name or row.key, text = row.picked and family.why or row.text, icon = row.icon, picked = row.picked and "now" or nil,
      right = not row.known and whenLearned(row.key, s) or nil, off = not row.known }
  end
  fillBox(f.box, f.rows, looks)
  f.note.set(S.sentences(family.note or ""), true)
end

local function hideFamily(f)
  for _, fs in ipairs({ f.head, f.status }) do fs:SetText("") end
  f.note.set("")
  f.box:Hide()
end

local function day(iso)
  local y, m, d = tostring(iso):match("^(%d+)-(%d+)-(%d+)$")
  return y and ("%d %s %s"):format(tonumber(d), MONTHS[tonumber(m)] or "?", y) or tostring(iso)
end

-- Where the advice comes from: one line that names the sites. What each was read for, and when, is in its tooltip: it matters to
-- who doubts the advice, and it was half a page of dates for everybody else.
local function newSources(page)
  local f = CreateFrame("Frame", nil, page)
  f:SetWidth(Choices.width)
  f:EnableMouse(true)
  f.text = S.text(f, 11, C.muted)
  f.text:SetPoint("TOPLEFT")
  f.text:SetWidth(Choices.width)
  f.text:SetWordWrap(true)
  f.words = ""
  S.on(f, "OnEnter", function(self) ink(f.text, C.ink); S.tooltip(self) end)
  S.on(f, "OnLeave", function() ink(f.text, C.muted); S.hideTooltip() end)
  function f.set(list)
    local names, seen, newest, lines = {}, {}, "", {}
    for _, src in ipairs(list or {}) do
      if not seen[src.site] then seen[src.site] = true; names[#names + 1] = src.site end
      if tostring(src.read) > newest then newest = tostring(src.read) end
      lines[#lines + 1] = ("%s%s: %sread %s"):format(src.site, src.for_ and ", " .. src.for_ or "",
        src.updated and ("updated %s, "):format(day(src.updated)) or "", day(src.read))
    end
    local last = table.remove(names)
    f.words = last and ("Sources: %s. Last read on %s."):format(#names > 0 and table.concat(names, ", ") .. " and " .. last or last, day(newest)) or ""
    f.text:SetText(f.words)
    f.title, f.hint, f.listed = "Where this comes from", table.concat(lines, "\n"), true
    f:SetHeight(math.max(1, f.text:GetStringHeight() or 11))
  end
  return f
end
Choices.newSources = newSources

-- What the page would show, as one string: it is only laid out again when that changes.
local function signature(profile, list, s)
  local out = { profile.class, profile.spec, tostring(s and s.level) }
  for _, f in ipairs(list) do
    out[#out + 1] = table.concat({ f.id, tostring(f.now), tostring(f.pick), tostring(f.ok), tostring(f.why) }, "|")
    for _, row in ipairs(f.rows) do out[#out + 1] = row.known and "1" or "0" end
  end
  return table.concat(out, ";")
end

local function update(page)
  local profile, s = ns.C.profile, ns.C.lastState
  if not profile then return end
  -- a profile's own function decides here: a mistake in it leaves the page empty, not half drawn
  local fine, list = pcall(ns.Engine.choices, profile, s)
  if not s or not fine or type(list) ~= "table" then list = {} end
  local sig = signature(profile, list, s)
  if sig == page.signature then return end
  page.signature = sig
  page.about:SetText(#list > 0 and "Only one of each can be on at a time. Gold is the one for now."
    or "There is nothing to choose between yet. When you learn a second armor, blessing or stance, this page says which one to use.")
  page.flow = { { page.title, 0, 3 }, { page.about, 0, 18 } }
  for i = 1, math.max(#list, #page.families) do
    local f = page.families[i] or newFamily(page)
    page.families[i] = f
    if list[i] then
      fillFamily(f, list[i], s)
      local flow = page.flow
      flow[#flow + 1] = { f.head, 0, 7 }
      flow[#flow + 1] = { f.box, 0, list[i].note and 7 or 22, frame = true }
      flow[#flow + 1] = { f.note, 0, 22, list = true }
    else
      hideFamily(f)
    end
  end
  page.sources.set(profile.sources)
  page.flow[#page.flow + 1] = { page.sources, 0, 0, list = true }
  ns.Window.arrange(page)
end

function Choices.page(content)
  local Window = ns.Window
  local page = Window.newPage(content)
  page.families = {}
  page.title = Window.para(page, 0, 0, "What to use", 17, C.accent)
  page.about = Window.para(page, 0, 0, "", 12, C.muted)
  page.sources = newSources(page)
  page.update = update
  return Window.live(page)
end
