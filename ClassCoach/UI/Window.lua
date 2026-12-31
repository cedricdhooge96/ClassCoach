-- ClassCoach's own window (/coach, or the minimap's addon menu): what to learn, what to set up, and the settings.
--
-- The addon never opens the game's Settings window itself (that is one known
-- way to upset the action bars in combat), so this window is ClassCoach's own
-- plain frame: a sidebar of pages in three groups, under a painting of your class. The pages:
-- "How you fight" and "Your road" (UI/Learn.lua), "What to use" (UI/Choices.lua), "Legacy points" (UI/Legacy.lua),
-- a first-time setup, the settings (one row each, with its control on the right), and a page to report a mistake.
-- Every control writes straight into the saved settings; the coach picks the
-- change up on its next refresh.
local _, ns = ...

local Window = {}
ns.Window = Window

-- It hangs from the top of the screen and ends above the ring, 312 units from the bottom
-- where the ring reaches to 282: size, look and place are judged on the ring itself.
local W, H, SIDE, HEAD, FROM_TOP = 660, 440, 156, 66, 8
local BODY_W = W - SIDE - 48          -- content column
local CONTROL_W = 220                  -- the right-hand column of a row
local function textWidth(kind) return BODY_W - (kind == "check" and 36 or CONTROL_W) - 20 end   -- beside a switch there is far more room

-- Sidebar pages. A section page lists the options under that header in UI/Options.lua.
Window.PAGES = {
  { id = "learn", name = "How you fight", group = "Learn", paper = true },
  { id = "use", name = "What to use" },
  { id = "road", name = "Your road" },
  { id = "start", name = "Start here", group = "Set up" },
  { id = "Action bars", name = "Action bars", section = true, about = "Each bar has one job, so a key always means the same kind of thing." },
  { id = "Talents", name = "Talents", section = true, about = "Your build, followed inside the game's talent window." },
  { id = "legacy", name = "Legacy points" },
  { id = "Coach", name = "Coach", group = "Settings", section = true, about = "The ring under your character: what to press now, what you already cast, what comes next." },
  { id = "Journey", name = "Journey list", section = true, about = "What to do between fights: your level, the next thing to do, and what comes." },
  { id = "report", name = "Report a mistake" },
}

local S, C = ns.Style, ns.Style.COLORS
local function db() return ClassCoachDB or {} end
local function charDB() return ClassCoachCharDB or {} end
local function run(cmd) return function() ns.C.run(cmd) end end

local function color(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

---------------------------------------------------------------------------
-- Controls. Each takes the option and a function to call after a change.
---------------------------------------------------------------------------

-- An option with its own get and set is not a saved setting (the debug trace's consent).
local function value(o)
  if o.get then return o.get() end
  local v = (o.perChar and charDB() or db())[o.key]
  if v == nil then return o.default end
  return v
end

local function write(o, v, changed)
  if o.set then return o.set(v) end
  if ns.Options.set(db(), charDB(), o.key, v) and changed then changed(o) end
end

-- A switch: a capsule with a knob. Gold and to the right when on.
local function switch(parent, o, changed)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(36, 18)
  b.track = b:CreateTexture(nil, "ARTWORK")
  b.track:SetAllPoints()
  b.track:SetTexture(S.MEDIA .. "pill")
  b.track:SetTexCoord(0, 1, 0.25, 0.75)
  b.knob = b:CreateTexture(nil, "OVERLAY")
  b.knob:SetTexture(S.MEDIA .. "disc")
  b.knob:SetSize(14, 14)
  function b.refresh()
    local on = value(o) == true
    S.tint(b.track, on and C.accent or { 0.23, 0.19, 0.15 })
    S.tint(b.knob, on and C.dark or C.muted)
    b.knob:ClearAllPoints()
    b.knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
    b.on = on
  end
  S.on(b, "OnClick", function() write(o, value(o) ~= true, changed); b.refresh() end)
  b.refresh()
  return b
end

-- A picker for a list: the value between two arrows; click the value or an arrow to step through.
local function picker(parent, o, changed)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(CONTROL_W, 22)
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints()
  f.bg:SetColorTexture(0, 0, 0, 1)
  S.edges(f, "BORDER", 1, C.line)
  local function arrow(text, point, step)
    local a = CreateFrame("Button", nil, f)
    a:SetSize(22, 22)
    a:SetPoint(point)
    a.label = S.text(a, 13, C.accent)
    a.label:SetPoint("CENTER")
    a.label:SetText(text)
    S.on(a, "OnEnter", function() color(a.label, C.ink) end)
    S.on(a, "OnLeave", function() color(a.label, C.accent) end)
    S.on(a, "OnClick", function() f.step(step) end)
    return a
  end
  f.prev, f.next = arrow("<", "LEFT", -1), arrow(">", "RIGHT", 1)
  f.text = S.text(f, 11, C.ink)
  f.text:SetPoint("CENTER")
  f.text:SetJustifyH("CENTER")
  f.text:SetWidth(CONTROL_W - 44)
  f.text:SetWordWrap(false)
  function f.step(by)
    local list, at = o.choices(), 1
    for i, c in ipairs(list) do if c[1] == value(o) then at = i end end
    local pick = list[(at - 1 + by) % #list + 1]
    if pick then write(o, pick[1], changed) end
    f.refresh()
  end
  function f.refresh()
    local label = tostring(value(o))
    for _, c in ipairs(o.choices()) do if c[1] == value(o) then label = c[2] end end
    f.text:SetText(label)
  end
  local hit = CreateFrame("Button", nil, f)
  hit:SetPoint("TOPLEFT", 22, 0)
  hit:SetPoint("BOTTOMRIGHT", -22, 0)
  S.on(hit, "OnClick", function() f.step(1) end)
  f.refresh()
  return f
end

-- A slider: a thin track that fills in gold, a round thumb, the value on the right.
local function slider(parent, o, changed)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(CONTROL_W, 22)
  local sl = CreateFrame("Slider", nil, f)
  sl:SetPoint("LEFT")
  sl:SetSize(CONTROL_W - 52, 16)
  sl:SetOrientation("HORIZONTAL")
  sl:SetMinMaxValues(o.min, o.max)
  sl:SetValueStep(o.step)
  pcall(sl.SetObeyStepOnDrag, sl, true)
  sl:SetThumbTexture(S.MEDIA .. "disc")
  local thumb = sl.GetThumbTexture and sl:GetThumbTexture()
  if thumb then thumb:SetSize(14, 14); S.tint(thumb, C.ink) end
  f.track = sl:CreateTexture(nil, "BACKGROUND")
  f.track:SetPoint("LEFT"); f.track:SetPoint("RIGHT")
  f.track:SetHeight(3)
  f.track:SetColorTexture(0.23, 0.19, 0.15, 1)
  f.fill = sl:CreateTexture(nil, "ARTWORK")
  f.fill:SetPoint("LEFT")
  f.fill:SetHeight(3)
  f.fill:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
  f.text = S.text(f, 12, C.ink)
  f.text:SetPoint("RIGHT")
  f.text:SetJustifyH("RIGHT")
  local function show(v)
    local share = (v - o.min) / (o.max - o.min)
    f.fill:SetWidth(math.max(1, share * (CONTROL_W - 52)))
    f.text:SetText(o.unit == "x" and ("%.2fx"):format(v) or ("%d%s"):format(v, o.unit or ""))
  end
  f.refreshing = false
  S.on(sl, "OnValueChanged", function(_, v)
    if f.refreshing or type(v) ~= "number" then return end
    v = math.floor((v - o.min) / o.step + 0.5) * o.step + o.min
    write(o, v, changed)
    show(v)
  end)
  function f.refresh()
    f.refreshing = true
    sl:SetValue(value(o))
    f.refreshing = false
    show(value(o))
  end
  f.slider = sl
  f.refresh()
  return f
end

local CONTROLS = { check = switch, slider = slider, choice = picker }

---------------------------------------------------------------------------
-- Layout helpers
---------------------------------------------------------------------------

-- Text that wraps in the text column. Returns the font string and its height.
local function para(parent, x, y, text, size, c, width)
  local fs = S.text(parent, size, c)
  fs:SetPoint("TOPLEFT", x, y)
  fs:SetWidth(width or BODY_W)
  fs:SetWordWrap(true)
  fs:SetText(text)
  local h = fs:GetStringHeight()
  return fs, (type(h) == "number" and h > 0) and h or size + 2
end

-- One option: its name and what it does on the left, the control on the right.
local function optionRow(page, o, y, changed)
  local width = textWidth(o.kind)
  local name, h1 = para(page, 0, y, o.name, 13, C.ink, width)
  local tip, h2 = para(page, 0, y - h1 - 3, o.tip or "", 11, C.muted, width)
  local control = CONTROLS[o.kind](page, o, changed)
  control:SetPoint("TOPRIGHT", page, "TOPLEFT", BODY_W, y - 1)
  page.controls[#page.controls + 1] = control
  page.byKey[o.key] = control
  local rule = page:CreateTexture(nil, "BORDER")
  rule:SetColorTexture(C.line[1], C.line[2], C.line[3], 0.35)
  rule:SetHeight(1)
  local height = math.max(h1 + 3 + h2, 22) + 14
  rule:SetPoint("TOPLEFT", 0, y - height + 7)
  rule:SetWidth(BODY_W)
  return y - height, name, tip
end

-- The name of a page on the page itself, and one line about it. Returns the height of both.
local function heading(page, title, about)
  local _, h = para(page, 0, 0, title, 17, C.accent)
  if not about then return h + 10 end
  local _, h2 = para(page, 0, -h - 3, about, 12, C.muted)
  return h + 3 + h2 + 14
end

local function button(page, label, x, y, onClick, width)
  local b = S.button(page, label, width)
  b:SetPoint("TOPLEFT", x, y)
  S.on(b, "OnClick", onClick)
  return b
end

-- A tile with one icon and the chosen highlight on it, so a look can be judged before a fight.
local function preview(page, y, icon, style, caption)
  local tile = CreateFrame("Frame", nil, page)
  tile:SetSize(BODY_W, 76)
  tile:SetPoint("TOPLEFT", 0, y)
  tile.bg = tile:CreateTexture(nil, "BACKGROUND")
  tile.bg:SetAllPoints()
  tile.bg:SetColorTexture(C.board[1], C.board[2], C.board[3], 1)
  tile.button = CreateFrame("Frame", nil, tile)
  tile.button:SetSize(40, 40)
  tile.button:SetPoint("LEFT", 26, 0)
  tile.icon = tile.button:CreateTexture(nil, "ARTWORK")
  tile.icon:SetAllPoints()
  tile.icon:SetTexture(icon)
  tile.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  tile.caption = S.text(tile, 11, C.muted)
  tile.caption:SetPoint("LEFT", tile.button, "RIGHT", 26, 0)
  tile.caption:SetWidth(BODY_W - 120)
  tile.caption:SetWordWrap(true)
  tile.caption:SetText(caption)
  tile.glow = ns.Glow.new()
  function tile.refresh()
    ns.Glow.show(tile.glow, tile.button, style(db()), db().glowColor)
    tile.glow:SetFrameStrata("DIALOG")
    local level = Window.frame and Window.frame:GetFrameLevel()
    tile.glow:SetFrameLevel((type(level) == "number" and level or 10) + 20)
  end
  tile.top = -y      -- where it sits in the page, to know when it is scrolled out of sight
  page.previews[#page.previews + 1] = tile
  return tile, y - 76 - 18
end

---------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------

local function newPage(content)
  local page = CreateFrame("Frame", nil, content)
  page:SetPoint("TOPLEFT")
  page:SetSize(BODY_W, 10)
  page.controls, page.byKey, page.previews, page.extra = {}, {}, {}, {}
  page:Hide()
  return page
end

local function refreshPage(page)
  for _, c in ipairs(page.controls) do c.refresh() end
  if page.update then page:update() end
  -- the previews follow the scroll position (Window.scrollBy shows only those in view)
  local f = Window.frame
  if f and f.pages[Window.current] == page then Window.scrollBy(0)
  else for _, p in ipairs(page.previews) do p.refresh() end end
end

-- Gives Shift+1 to 6 to the emergencies, and takes it back.
local function shiftButton(page)
  local b = S.button(page, "", 250)
  S.on(b, "OnClick", function() ns.C.run(ns.C.shifted() and "pages undo" or "pages"); b.refresh() end)
  function b.refresh() b.label:SetText(ns.C.shifted() and "Undo Shift+1 to 6" or ("Use Shift+1 to 6 for %s"):format(ns.API.barInfo(2).name)) end
  b.refresh()
  return b
end

-- Which spells go on which bar, and why.
local function whichBars(page, y)
  page.places = {}
  for i, group in ipairs(ns.Engine.BAR_GROUPS) do
    local place = ns.C.PLACES[group]
    local head, h = para(page, 0, y, " ", 13, C.ink)
    local _, h2 = para(page, 0, y - h - 2, place.why, 11, C.muted)
    page.places[i] = { head = head, place = place, buttons = {} }
    y = y - h - 2 - h2 - 5
    -- what stands on it now: a bar is known by its pictures, not by its number
    for b = 1, 12 do
      local icon = S.icon(page, 26)
      icon:SetPoint("TOPLEFT", (b - 1) * 31 + 1, y)
      page.places[i].buttons[b] = icon
    end
    y = y - 26 - 12
  end
  local addon = ns.API.barAddon()
  local _, h = para(page, 0, y, addon and ("%s draws your bars: turn bars on or off there."):format(addon)
    or ("Is one switched off? Esc > %s > %s."):format(ns.API.word("options"), ns.API.word("bars")), 11, C.muted)
  return y - h - 18
end
local TROUBLE = { off = " (switched off)", hidden = " (hidden by %s)" }
local function markBars(page)
  for _, row in ipairs(page.places) do
    local trouble = ns.API.barTrouble(row.place.bar)
    local name = ns.API.barInfo(row.place.bar).name:gsub("^%l", string.upper)
    row.head:SetText(name .. ": " .. row.place.holds .. (TROUBLE[trouble] or ""):format(ns.API.word("editMode")))
    color(row.head, trouble and row.place.bar < 4 and C.warn or C.ink)
    local info = ns.API.barInfo(row.place.bar)
    for b, icon in ipairs(row.buttons) do
      local picture = not trouble and ns.API.slotPicture(info.first + b - 1)
      icon.set(picture or "Interface\\Buttons\\WHITE8X8")
      icon.picture:SetVertexColor(picture and 1 or 0.09, picture and 1 or 0.07, picture and 1 or 0.05)
      icon:SetShown(b <= info.size)
    end
  end
end

local function sectionPage(content, info)
  local page = newPage(content)
  local changed = function() refreshPage(page) end
  local y = -heading(page, info.name, info.about)
  if info.id == "Coach" then
    button(page, "Play the demo", 0, y, run("demo"), 150)
    button(page, "Put the panels back", 162, y, run("reset"), 170)
    y = y - 24 - 18
  elseif info.id == "Action bars" then
    y = whichBars(page, y)
    local icon = ns.C.lastView and ns.C.lastView.chain and ns.C.lastView.chain[1] and ns.C.lastView.chain[1].icon
    _, y = preview(page, y, icon or "Interface\\Icons\\Spell_Shadow_ShadowBolt",
      function(d) return d.barGlow end, "This is how the button to press looks on your action bars. Change the look or the colour below and watch it here.")
  elseif info.id == "Talents" then
    local state = ns.C.talentState
    local nextOne = state and state.plan and state.plan.readable and ns.Engine.talentSchedule(state.plan, ns.C.level or 1, 1)[1]
    _, y = preview(page, y, nextOne and nextOne.icon or "Interface\\Icons\\Spell_Shadow_UnholyStrength",
      ns.Glow.look, "This is how your next talent looks in the talent window. It follows the look you pick under Action bars.")
  end
  for _, section in ipairs(ns.Options.sections()) do
    if section.name == info.id then
      for _, o in ipairs(section.options) do y = optionRow(page, o, y, changed) end
    end
  end
  if info.id == "Action bars" then
    y = y - 6
    local _, h2 = para(page, 0, y, "Lay out your bars", 13, C.ink)
    y = y - h2 - 8
    button(page, "Fill empty buttons", 0, y, run("bar"), 150)
    button(page, "Reset to the coach's layout", 162, y, run("bar reset"), 210)
    y = y - 32
    button(page, "Undo the reset", 0, y, run("bar undo"), 150)
    y = y - 32
    page.shift = shiftButton(page)
    page.shift:SetPoint("TOPLEFT", 0, y)
    local keys = S.list(page, BODY_W)
    keys:SetPoint("TOPLEFT", 0, y - 32)
    keys.set("Emergencies sit above your fight spells: the same key, with Shift.\nA key you use for something else is left alone.\nA macro on these keys that does something else with Shift: then skip this.", true)
    y = y - 32 - keys:GetHeight() - 18
    local _, h3 = para(page, 0, y, "Your macros", 13, C.ink)
    y = y - h3 - 8
    local list, top = para(page, 0, y, "", 11, C.muted), y
    page.macros = list
    local make = button(page, "Make my macros", 0, 0, run("macros"), 150)
    make:ClearAllPoints()
    make:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 0, -10)
    function page.update()
      page.shift.refresh()
      markBars(page)
      local lines = ns.C.macroList()
      list:SetText(#lines > 0 and table.concat(lines, "\n\n") or "None yet: you do not know the spells for them.")
      local h = list:GetStringHeight()
      page:SetHeight(-top + (type(h) == "number" and h or 14) + 10 + 24 + 12)
    end
  elseif info.id == "Journey" then
    button(page, "Show the plan for my professions in chat", 0, y - 6, run("professions"), 290)
    y = y - 38
  elseif info.id == "Talents" then
    y = y - 6
    local notes = S.list(page, BODY_W)
    notes:SetPoint("TOPLEFT", 0, y)
    notes.set("The build card: drag it anywhere, it stays where you put it.\nAnother build: type /coach build and then a talent calculator link of Icy Veins or Warcraft Tavern.")
    y = y - notes:GetHeight() - 12
    button(page, "Put the build card back", 0, y, function() db().talentCardPos = nil end, 190)
    y = y - 32
  end
  page:SetHeight(-y + 12)
  return page.update and Window.live(page) or page
end

-- A page whose texts change while it is open lists its pieces in page.flow, top to bottom, and
-- they are placed again after each change: { piece, x, gap under it, frame = true (not a text),
-- beside = true (the next one goes on the same line), list = true (Style.list and its like: `words` says whether it is empty) }. A text without words takes no room.
local function arrange(page)
  local y = 0
  for _, e in ipairs(page.flow) do
    local piece = e[1]
    local empty = e.list and piece.words == "" or not e.list and not e.frame and (piece:GetText() or "") == ""
    piece:SetShown(not empty)
    if not empty then
      piece:ClearAllPoints()
      piece:SetPoint("TOPLEFT", e[2], y + (e.lift or 0))
      local h = (e.frame or e.list) and piece:GetHeight() or not (e.frame or e.list) and piece:GetStringHeight()
      if not e.beside then y = y - (type(h) == "number" and h or 14) - e[3] end
    end
  end
  page:SetHeight(-y + 4)
end

-- What such a page says also changes by itself: a buff was cast, a bar was filled.
local function live(page)
  local waited = 0
  S.on(page, "OnUpdate", function(_, dt)
    waited = waited + dt
    if waited < 0.5 then return end
    waited = 0
    page:update()
    Window.scrollBy(0)   -- it may have become longer or shorter
  end)
  return page
end
-- The control of one setting, for such a page.
local function control(page, key)
  local o = ns.Options.find(key)
  local c = CONTROLS[o.kind](page, o, function() refreshPage(page) end)
  page.controls[#page.controls + 1] = c
  page.byKey[key] = c
  return c
end
Window.arrange, Window.live, Window.para, Window.newPage, Window.control, Window.WIDTH, Window.heading = arrange, live, para, newPage, control, BODY_W, heading

-- Are the coach's fight spells on your bars? (Where does not matter.) Unknown counts as done: no nagging.
local function barsDone()
  local c = ns.C
  if not c.lastState or not c.slots or not (c.profile and c.profile.bars) then return true end
  for _, e in ipairs(c.barPlan(c.lastState).fight or {}) do
    if e.index and not c.slots[e.item and "item:" .. e.item or e.macro and "macro:" .. e.macro or e.label] then return false end
  end
  return true
end

local function startPage(content)
  local page = newPage(content)
  page.flow, page.steps = {}, {}
  local function add(piece, x, gap, more)
    local e = more or {}
    e[1], e[2], e[3] = piece, x, gap
    page.flow[#page.flow + 1] = e
    return piece
  end
  local function step(title, body, under)
    local n = #page.steps + 1
    local num = S.disc(page, 24)
    add(num, 0, 0, { beside = true, frame = true, lift = 3 })
    add(para(page, 0, 0, title, 13, C.ink, BODY_W - 34), 34, 4)
    page.steps[n] = { num = num, n = n, body = add(para(page, 0, 0, body, 11, C.muted, BODY_W - 34), 34, under or 5),
      line = add(para(page, 0, 0, "", 11, C.ok, BODY_W - 34), 34, 5) }
    return page.steps[n]
  end
  -- a step's own answer, green when it is done and amber when it needs you
  local function answer(s, done, text)
    s.line:SetText(text or "")
    color(s.line, done and C.ok or C.warn)
    s.num.set(s.n, not done)
  end

  add(para(page, 0, 0, "Start here", 17, C.accent), 0, 3)
  add(para(page, 0, 0, "Three steps, once for each character. After that the coach looks after itself.", 12, C.muted), 0, 14)
  local bars = step("Lay out your action bars",
    ("The fight on your main bar, emergencies on %s, buffs on %s. Fill uses empty buttons only. Undo puts back what a reset replaced."):format(ns.API.barInfo(2).name, ns.API.barInfo(3).name))
  add(button(page, "Fill empty buttons", 0, 0, run("bar"), 144), 34, 0, { frame = true, beside = true })
  add(button(page, "Reset to the coach's layout", 0, 0, run("bar reset"), 200), 186, 0, { frame = true, beside = true })
  add(button(page, "Undo", 0, 0, run("bar undo"), 66), 390, 6, { frame = true })
  page.shift = add(shiftButton(page), 34, 15, { frame = true })
  local build = step("Follow a talent build", "", 15)
  page.buildLine = build.body
  local spot = step("Place the coach", "Drag the ring, under this window, to where you like it, then lock it. The demo plays everything the coach can show.")
  local lock = switch(page, ns.Options.find("locked"), function() refreshPage(page) end)
  add(lock, 200, 0, { frame = true, beside = true, lift = -3 })
  local lockText = S.text(page, 11, C.muted)
  lockText:SetPoint("LEFT", lock, "RIGHT", 8, 0)
  lockText:SetText("Locked in place")
  add(button(page, "Play the demo", 0, 0, run("demo"), 144), 34, 0, { frame = true })
  page.controls[#page.controls + 1] = lock

  function page.update()
    local off = ns.C.barsMissing()
    local laid = ns.C.profile and ns.C.profile.bars and barsDone()
    local keys = laid and not ns.API.barHasKeys(2) and ("The emergencies on %s have no keys yet. Use the last button, or pick your own: Esc > %s > %s > %s."):format(ns.API.barInfo(2).name,
      ns.API.word("options"), ns.API.word("keybindings"), ns.API.word("quickKeys"))
    page.shift.refresh()
    answer(bars, not off and laid ~= false and not keys, off or keys or laid and "Your fight spells are on your bars." or laid == false and "Not every fight spell is on your bars yet."
      or "There is no layout for this class yet.")
    local state = ns.C.talentState
    local text
    if not state then
      text = "There is no build for this class yet."
    else
      text = "You follow " .. tostring(state.build.name) .. "."
      if state.plan.readable and state.plan.next then text = text .. " Next: " .. ns.Engine.nextTalent(state.plan) .. "." end
      text = text .. " Open your talent window: the next talent is lit there."
    end
    page.buildLine:SetText(text)
    answer(build, state ~= nil)
    answer(spot, db().locked == true or charDB().focusPos ~= nil)
    arrange(page)
  end
  return live(page)
end

local function reportPage(content)
  local page = newPage(content)
  local y = -heading(page, "Report a mistake", "Something wrong? The report holds what ClassCoach reads from the game and what went wrong. Its window says where to send it.")
  button(page, "Make a report", 0, y, run("debug"), 150)
  y = y - 24 - 18
  y = optionRow(page, { key = "trace", kind = "check", name = "Record a debug trace",
    tip = "Writes down what the coach sees and decides in your fights: your spells, their timers, your mana, its advice. It stays on this computer until you send it, and player names are never in it.",
    get = function() return ns.Trace.consent() == true end, set = ns.Trace.answer }, y)
  page:SetHeight(-y + 12)
  return page
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function closeButton(f)
  local b = CreateFrame("Button", nil, f)
  b:SetSize(28, 28)
  b:SetPoint("TOPRIGHT", -8, -8)
  b.lines = {}
  for i, ends in ipairs({ { -6, 6, 6, -6 }, { -6, -6, 6, 6 } }) do
    local l = b:CreateLine(nil, "OVERLAY")
    l:SetThickness(2)
    l:SetColorTexture(1, 1, 1, 1)
    l:SetStartPoint("CENTER", ends[1], ends[2])
    l:SetEndPoint("CENTER", ends[3], ends[4])
    b.lines[i] = l
  end
  local function tint(c) for _, l in ipairs(b.lines) do l:SetColorTexture(c[1], c[2], c[3], 1) end end
  S.on(b, "OnEnter", function() tint(C.accent) end)
  S.on(b, "OnLeave", function() tint(C.ink) end)
  S.on(b, "OnClick", function() Window.close() end)
  return b
end

-- The corner you drag. Wider makes everything bigger, so that the lines keep a length that reads well and a player who sees
-- small letters badly gets larger ones; taller shows more of the page. (Rejected: lines as wide as the window. Every piece of
-- every page would need a second layout, and a line of 150 letters is hard to read.)
local MIN_SCALE, MAX_SCALE, MIN_H = 0.8, 2, H
local function fit(size)
  local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
  screenW, screenH = type(screenW) == "number" and screenW or 1365, type(screenH) == "number" and screenH or 768
  local scale = math.max(MIN_SCALE, math.min(MAX_SCALE, (screenW - 20) / W, (screenH - 2 * FROM_TOP) / MIN_H, size.scale or 1))
  return scale, math.max(MIN_H, math.min((screenH - 2 * FROM_TOP) / scale, size.height or H))
end
local function applySize(f)
  local scale, height = fit(type(db().window) == "table" and db().window or {})
  f:SetScale(scale)
  f:SetSize(W, height)
  Window.scrollBy(0)
end
local function hang(f)
  f:ClearAllPoints()
  f:SetPoint("TOP", 0, -FROM_TOP / S.scale(f))
end
local function grip(f)
  local b = CreateFrame("Button", nil, f)
  b:SetSize(18, 18)
  b:SetPoint("BOTTOMRIGHT", -2, 2)
  local level = f:GetFrameLevel()
  b:SetFrameLevel((type(level) == "number" and level or 10) + 20)   -- above the page that scrolls
  b.look = b:CreateTexture(nil, "OVERLAY")
  b.look:SetAllPoints()
  b.look:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  b.title, b.hint = "Make the window bigger", "Drag to the side for bigger letters, down to see more of the page."
  b.rightClick = "go back to the first size"
  S.on(b, "OnEnter", function(self) self.look:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight"); S.tooltip(self) end)
  S.on(b, "OnLeave", function(self) self.look:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); S.hideTooltip() end)
  local function follow()
    local x, y = ns.API.cursor()
    if not x then return end
    local wide = math.max(1, x - b.left) / W
    db().window = { scale = wide }
    local scale = fit(db().window)
    db().window = { scale = scale, height = math.max(MIN_H, (b.top - y) / scale) }
    applySize(f)
    f:ClearAllPoints()   -- the upper left corner stays: a place is counted in the window's own size, which just changed
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", b.left / S.scale(f), b.top / S.scale(f))
  end
  S.on(b, "OnMouseDown", function(_, button)
    if button ~= "LeftButton" then return end
    local left, top, scale = f:GetLeft(), f:GetTop(), S.scale(f)
    if type(left) ~= "number" or type(top) ~= "number" then return end
    b.left, b.top = left * scale, top * scale
    S.on(b, "OnUpdate", follow)
  end)
  S.on(b, "OnMouseUp", function(_, button)
    b:SetScript("OnUpdate", nil)
    if button ~= "RightButton" then return end
    db().window = nil
    applySize(f)
    hang(f)
  end)
  return b
end

local NAV_ROW, NAV_GROUP = 25, 22
local function navigation(f)
  f.nav, f.groups = {}, {}
  local y = -HEAD - 6
  for i, info in ipairs(Window.PAGES) do
    if info.group then
      local head = S.text(f, 11, C.muted)
      head:SetPoint("TOPLEFT", 16, y - 7)
      head:SetText(info.group)
      f.groups[#f.groups + 1] = head
      y = y - NAV_GROUP
    end
    local b = CreateFrame("Button", nil, f)
    b:SetSize(SIDE - 1, NAV_ROW)
    b:SetPoint("TOPLEFT", 0, y)
    y = y - NAV_ROW
    b.mark = b:CreateTexture(nil, "BACKGROUND")
    b.mark:SetAllPoints()
    if not S.art(b.mark, "Options_List_Active") then b.mark:SetColorTexture(0.23, 0.16, 0.06, 1) end
    b.hover = b:CreateTexture(nil, "BORDER")
    b.hover:SetAllPoints()
    if not S.art(b.hover, "Options_List_Hover") then b.hover:SetColorTexture(1, 1, 1, 0.05) end
    b.hover:Hide()
    b.label = S.text(b, 12, C.ink)
    b.label:SetPoint("LEFT", 16, 0)
    b.label:SetText(info.name)
    S.on(b, "OnEnter", function() b.hover:Show() end)
    S.on(b, "OnLeave", function() b.hover:Hide() end)
    S.on(b, "OnClick", function() Window.show(info.id) end)
    b.id = info.id
    f.nav[i] = b
  end
end

-- The game paints a background for every class and specialization, for its talent window. Forever's own names for two of
-- them have none: they wear the nearest.
local PAINTED = { combat = "outlaw", feraltank = "guardian" }
local function painting(tex)
  local p = ns.C.profile
  local spec = p and p.spec and p.spec:lower():gsub("%s", "") or ""
  return p ~= nil and S.art(tex, ("talents-background-%s-%s"):format(p.class:lower(), PAINTED[spec] or spec))
end

local function who()
  local p, c = ns.C.profile, ns.C
  if not p then return "ClassCoach", "" end
  local class = p.class == "ANY" and (c.class or "") or (p.class:sub(1, 1) .. p.class:sub(2):lower())
  return ("%s %s"):format(p.spec or "", class), ("ClassCoach, level %d"):format(c.level or 1)
end

local function create()
  local f = CreateFrame("Frame", "ClassCoachSettings", UIParent)
  f:SetSize(W, H)
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  S.on(f, "OnDragStart", function(self) self:StartMoving() end)
  S.on(f, "OnDragStop", function(self) self:StopMovingOrSizing() end)
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints()
  f.bg:SetColorTexture(C.dark[1], C.dark[2], C.dark[3], 1)
  local top = CreateFrame("Frame", nil, f)
  top:SetPoint("TOPLEFT")
  top:SetPoint("TOPRIGHT")
  top:SetHeight(HEAD)
  top:SetClipsChildren(true)
  f.painting = top:CreateTexture(nil, "BACKGROUND")
  f.painting:SetPoint("TOPLEFT", 0, 14)
  f.painting:SetSize(W, W * 774 / 1612)
  f.side = f:CreateTexture(nil, "BORDER")
  f.side:SetPoint("TOPLEFT", 0, -HEAD); f.side:SetPoint("BOTTOMLEFT"); f.side:SetWidth(SIDE)
  f.side:SetColorTexture(0, 0, 0, 0.45)
  f.paper = f:CreateTexture(nil, "BORDER")
  f.paper:SetPoint("TOPLEFT", SIDE, -HEAD)
  f.paper:SetPoint("BOTTOMRIGHT", -2, 2)
  if not S.art(f.paper, "QuestBG-Parchment", 40) then f.paper:SetColorTexture(0.86, 0.72, 0.48, 1) end
  -- two edges: bronze, and a black one around it that holds the window apart from a light world
  local frame = CreateFrame("Frame", nil, f)
  frame:SetPoint("TOPLEFT", -3, 3)
  frame:SetPoint("BOTTOMRIGHT", 3, -3)
  f.edges = S.edges(frame, "BORDER", 3, { 0.478, 0.353, 0.173 })
  local outer = CreateFrame("Frame", nil, f)
  outer:SetPoint("TOPLEFT", -4, 4)
  outer:SetPoint("BOTTOMRIGHT", 4, -4)
  S.edges(outer, "BORDER", 1, { 0, 0, 0 })
  local words = CreateFrame("Frame", nil, f)   -- over the painting
  words:SetPoint("TOPLEFT")
  words:SetSize(W - 60, HEAD)
  f.title = S.text(words, 17, C.ink)
  f.title:SetPoint("BOTTOMLEFT", 16, 25)
  f.sub = S.text(words, 11, C.ink)
  f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
  f.close = closeButton(f)
  navigation(f)
  -- the page area scrolls with the mouse wheel; a thin bar shows where you are
  f.scroll = CreateFrame("ScrollFrame", nil, f)
  f.scroll:SetPoint("TOPLEFT", SIDE + 24, -HEAD - 20)
  f.scroll:SetPoint("BOTTOMRIGHT", -24, 10)
  f.content = CreateFrame("Frame", nil, f.scroll)
  f.content:SetSize(BODY_W, 10)
  f.scroll:SetScrollChild(f.content)
  f.thumb = f:CreateTexture(nil, "OVERLAY")
  f.thumb:SetWidth(2)
  f.thumb:SetColorTexture(C.muted[1], C.muted[2], C.muted[3], 0.6)
  f.scroll:EnableMouseWheel(true)
  S.on(f.scroll, "OnMouseWheel", function(_, delta) Window.scrollBy(-delta * 48) end)
  f.pages = {}
  S.on(f, "OnHide", function() Window.current = nil end)
  -- Esc closes it, out of combat. In a fight the window leaves the keyboard alone.
  S.on(f, "OnKeyDown", function(self, key)
    if InCombatLockdown() then return end
    if key ~= "ESCAPE" then
      pcall(self.SetPropagateKeyboardInput, self, true)
      return
    end
    -- This key is for the window and not for the game: from the next frame on they all go through
    -- again, or a fight that starts now would find every key dead.
    pcall(self.SetPropagateKeyboardInput, self, false)
    C_Timer.After(0, function() if not InCombatLockdown() then pcall(self.SetPropagateKeyboardInput, self, true) end end)
    Window.close()
  end)
  f.grip = grip(f)
  f:Hide()
  Window.frame = f
  applySize(f)
  hang(f)
  return f
end

local function keyboard(on)
  local f = Window.frame
  if not f or InCombatLockdown() then return end
  pcall(f.EnableKeyboard, f, on)
  if on then pcall(f.SetPropagateKeyboardInput, f, true) end
end

function Window.scrollBy(dy)
  local f = Window.frame
  local page = f and f.pages[Window.current]
  if not page then return end
  f.content:SetHeight(page:GetHeight())   -- a page can grow while it is open
  local visible = f.scroll:GetHeight()
  visible = type(visible) == "number" and visible > 0 and visible or (H - HEAD - 30)
  local most = math.max(0, page:GetHeight() - visible)
  Window.offset = math.max(0, math.min(most, (Window.offset or 0) + dy))
  f.scroll:SetVerticalScroll(Window.offset)
  -- A preview's highlight is drawn above the window, not inside its scrolling part:
  -- show it only while its tile is fully in view.
  for _, t in ipairs(page.previews) do
    local inView = t.top >= Window.offset and t.top + 76 <= Window.offset + visible
    if inView then t.refresh() else ns.Glow.hide(t.glow) end
  end
  f.thumb:SetShown(most > 0)
  if most > 0 then
    local share = visible / page:GetHeight()
    local track = visible
    f.thumb:SetHeight(math.max(24, track * share))
    f.thumb:ClearAllPoints()
    f.thumb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -HEAD - 20 - (track - track * share) * (Window.offset / most))
  end
end

-- The page /coach opens on: where you were last, on this character. "Start here" only comes back
-- while your bars still wait for you.
local function home()
  local last = charDB().page
  if last and last ~= "start" then return last end
  return barsDone() and "learn" or "start"
end

-- Shows a page by its id in Window.PAGES.
function Window.show(id)
  local f = Window.frame or create()
  local info
  for _, p in ipairs(Window.PAGES) do if p.id == id then info = p end end
  info = info or Window.PAGES[1]
  for _, p in pairs(f.pages) do p:Hide() end
  local page = f.pages[info.id]
  if not page then
    if info.id == "start" then page = startPage(f.content)
    elseif info.id == "learn" then page = ns.Learn.page(f.content)
    elseif info.id == "road" then page = ns.Learn.road(f.content)
    elseif info.id == "use" then page = ns.Choices.page(f.content)
    elseif info.id == "legacy" then page = ns.Legacy.page(f.content)
    elseif info.id == "report" then page = reportPage(f.content)
    else page = sectionPage(f.content, info) end
    f.pages[info.id] = page
  end
  page:Show()
  for _, n in ipairs(f.nav) do
    local on = n.id == info.id
    n.mark:SetShown(on)
    color(n.label, on and C.accent or C.ink)
  end
  for _, p in pairs(f.pages) do
    for _, t in ipairs(p.previews) do if p ~= page then ns.Glow.hide(t.glow) end end
  end
  Window.current, Window.offset = info.id, 0
  charDB().page = info.id
  refreshPage(page)   -- measures it, so the page has to be shown and current by now
  f.paper:SetShown(info.paper == true)
  f.painting:SetShown(painting(f.painting))
  local title, sub = who()
  f.title:SetText(title)
  f.sub:SetText(sub)
  -- the game itself measures the page once it is drawn: anything that does not fit is noted (/coach debug)
  if C_Timer and ns.C and ns.C.noteLayout then C_Timer.After(0.5, function() pcall(ns.C.noteLayout, "settings, " .. info.name) end) end
  if not f:IsShown() then
    f:Show()
    keyboard(true)
  end
  return page
end

function Window.close()
  local f = Window.frame
  if not f then return end
  for _, p in pairs(f.pages) do for _, t in ipairs(p.previews) do ns.Glow.hide(t.glow) end end
  f:Hide()
  keyboard(false)
end

function Window.toggle(id)
  if Window.frame and Window.frame:IsShown() and (not id or id == Window.current) then Window.close() else Window.show(id or home()) end
end

function Window.isOpen() return Window.frame ~= nil and Window.frame:IsShown() end

-- Settings can change elsewhere (/coach set): the open page catches up.
function Window.refresh()
  local f = Window.frame
  local page = f and f:IsShown() and f.pages[Window.current]
  if page then refreshPage(page) end
end

-- A window opened during a fight gets its Esc key when the fight is over.
function Window.fightOver()
  if Window.isOpen() then keyboard(true) end
end
