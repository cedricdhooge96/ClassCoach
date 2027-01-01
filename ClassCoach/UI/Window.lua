-- ClassCoach's own window (/coach, or the minimap's addon menu): what to learn, what to set up, and the settings.
--
-- The addon never opens the game's Settings window itself (that is one known
-- way to upset the action bars in combat), so this window is ClassCoach's own
-- plain frame: a sidebar of pages in three groups, under a painting of your class. The pages:
-- "How you fight" and "Your road" (UI/Learn.lua), "What to use" (UI/Choices.lua), "Legacy points" (UI/Legacy.lua),
-- a first-time setup, the settings (one row each, with its control on the right), and a page to report a mistake.
-- A wider window does not make anything bigger: the pages lay themselves out again (UI/Flow.lua).
-- Every control writes straight into the saved settings; the coach picks the
-- change up on its next refresh.
local _, ns = ...

local Window = {}
ns.Window = Window

-- It hangs from the top of the screen and ends above the ring, 312 units from the bottom
-- where the ring reaches to 282: size, look and place are judged on the ring itself.
local W, H, SIDE, HEAD, FROM_TOP = 660, 440, 156, 66, 8
local MARGIN = 24                      -- at both sides of the page
local CONTROL_W = 220                  -- the right-hand column of a row
local STACK = 420                      -- a row narrower than this has its control under the words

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

local S, C, Flow = ns.Style, ns.Style.COLORS, ns.Flow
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

-- One option: its name and what it does on the left, the control on the right. bare: no line under it, because more words follow.
local function option(page, o, bare)
  local f = CreateFrame("Frame", nil, page)
  f.name, f.tip = Flow.text(f, o.name, 13, C.ink), Flow.text(f, not bare and o.tip or "", 11, C.muted)
  f.name:SetPoint("TOPLEFT")
  f.tip:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -3)
  local control = CONTROLS[o.kind](f, o, page.changed)
  page.controls[#page.controls + 1] = control
  page.byKey[o.key] = control
  f.rule = f:CreateTexture(nil, "BORDER")
  f.rule:SetColorTexture(C.line[1], C.line[2], C.line[3], bare and 0 or 0.35)
  f.rule:SetPoint("BOTTOMLEFT", 0, 7); f.rule:SetPoint("BOTTOMRIGHT", 0, 7)
  f.rule:SetHeight(1)
  function f.fit(width)
    local under = o.kind ~= "check" and width < STACK
    local room = under and width or width - (o.kind == "check" and 36 or CONTROL_W) - 20
    local words = Flow.wrap(f.name, room) + 3 + Flow.wrap(f.tip, room)
    control:ClearAllPoints()
    if under then control:SetPoint("TOPLEFT", 0, -words - 5) else control:SetPoint("TOPRIGHT", 0, -1) end
    f:SetSize(width, (under and words + 5 + 22 or math.max(words, 22)) + 14)
  end
  return f
end

local function button(page, label, onClick, width)
  local b = S.button(page, label, width)
  S.on(b, "OnClick", onClick)
  return b
end

local TILE = 76
-- A tile with one icon and the chosen highlight on it, so a look can be judged before a fight.
local function preview(page, icon, style, caption)
  local tile = CreateFrame("Frame", nil, page)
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
  tile.caption:SetWordWrap(true)
  tile.caption:SetText(caption)
  tile.glow = ns.Glow.new()
  function tile.refresh()
    ns.Glow.show(tile.glow, tile.button, style(db()), db().glowColor)
    tile.glow:SetFrameStrata("DIALOG")
    local level = Window.frame and Window.frame:GetFrameLevel()
    tile.glow:SetFrameLevel((type(level) == "number" and level or 10) + 20)
  end
  function tile.fit(width)
    tile:SetSize(width, TILE)
    tile.caption:SetWidth(width - 120)
  end
  page.previews[#page.previews + 1] = tile
  return tile
end

---------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------

local function newPage(content)
  local page = CreateFrame("Frame", nil, content)
  page:SetPoint("TOPLEFT")
  page:SetSize(Flow.width, 10)
  function page.changed() Window.refreshPage(page) end
  page.controls, page.byKey, page.previews, page.extra = {}, {}, {}, {}
  page:Hide()
  return page
end

function Window.refreshPage(page)
  for _, c in ipairs(page.controls) do c.refresh() end
  if page.update then page:update() end
  if page.laid ~= Flow.width then Flow.arrange(page) end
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

-- The pictures of a bar: a bar is known by its pictures, not by its number.
local function strip(page)
  local f = CreateFrame("Frame", nil, page)
  f.icons = {}
  for b = 1, 12 do f.icons[b] = S.icon(f, 26) end
  function f.fit(width)
    local size = math.min(26, math.floor((width - 1) / 12) - 5)
    for b, icon in ipairs(f.icons) do
      icon:SetSize(size, size)
      icon:SetPoint("TOPLEFT", (b - 1) * (size + 5) + 1, -1)
    end
    f:SetSize(width, size + 2)
  end
  return f
end

-- Which spells go on which bar, and why.
local function whichBars(page, add)
  page.places = {}
  for i, group in ipairs(ns.Engine.BAR_GROUPS) do
    local place = ns.C.PLACES[group]
    local head = add(Flow.text(page, " ", 13, C.ink), 2, "start")
    add(Flow.text(page, place.why, 11, C.muted), 5)
    page.places[i] = { head = head, place = place, buttons = add(strip(page), group == "fight" and 7 or 11).icons }
    if group == "fight" then
      page.orderWhy = add(Flow.text(page, "", 11, C.muted), 5)
      page.orders = add(Flow.row(page, { "Attacks first", run("bar attacks"), 130 }, { "Heals first", run("bar heals"), 130 }), 11)
    end
  end
  local addon = ns.API.barAddon()
  add(Flow.text(page, addon and ("%s draws your bars: turn bars on or off there."):format(addon)
    or ("Is one switched off? Esc > %s > %s."):format(ns.API.word("options"), ns.API.word("bars")), 11, C.muted), 18, "wide")
end
local TROUBLE = { off = " (switched off)", hidden = " (hidden by %s)" }
local function markBars(page)
  local now = ns.C.orders() and (ns.C.orderNow() or "") or nil   -- nil: one order, no choice
  page.orderWhy:SetText(not now and "" or (now == "fight" and "Now: your attacks on the first keys. " or now == "group" and "Now: your heals on the first keys. " or "")
    .. (ns.C.profile.role == "heal" and "Alone you attack, in a dungeon group you heal. A click puts the same buttons in the other order."
      or "Heals first is only for when your group asks you to heal. As a cat or a bear, keep your attacks first."))
  page.orders.words = now and "shown" or ""
  for i, order in ipairs({ "fight", "group" }) do page.orders.items[i].setOff(now == order) end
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

-- The pieces of a page in page.flow (UI/Flow.lua): add(piece, gap under it, "start" or "wide", x).
local function filler(page)
  page.flow = {}
  return function(piece, gap, how, x)
    page.flow[#page.flow + 1] = { piece, x or 0, gap, start = how == "start", wide = how == "wide" }
    return piece
  end
end

local function sectionPage(content, info)
  local page = newPage(content)
  local add = filler(page)
  add(Flow.text(page, info.name, 17, C.accent), 3, "wide")
  add(Flow.text(page, info.about, 12, C.muted), 14, "wide")
  if info.id == "Coach" then
    add(Flow.row(page, button(page, "Play the demo", run("demo"), 150), button(page, "Put the panels back", run("reset"), 170)), 18, "wide")
  elseif info.id == "Action bars" then
    whichBars(page, add)
    local icon = ns.C.lastView and ns.C.lastView.chain and ns.C.lastView.chain[1] and ns.C.lastView.chain[1].icon
    add(preview(page, icon or "Interface\\Icons\\Spell_Shadow_ShadowBolt",
      function(d) return d.barGlow end, "This is how the button to press looks on your action bars. Change the look or the colour and watch it here."), 18, "start")
  elseif info.id == "Talents" then
    local state = ns.C.talentState
    local nextOne = state and state.plan and state.plan.readable and ns.Engine.talentSchedule(state.plan, ns.C.level or 1, 1)[1]
    add(preview(page, nextOne and nextOne.icon or "Interface\\Icons\\Spell_Shadow_UnholyStrength",
      ns.Glow.look, "This is how your next talent looks in the talent window. It follows the look you pick under Action bars."), 18, "start")
  end
  for _, section in ipairs(ns.Options.sections()) do
    if section.name == info.id then
      for _, o in ipairs(section.options) do add(option(page, o), 0, "start") end
    end
  end
  if info.id == "Action bars" then
    add(Flow.text(page, "Lay out your bars", 13, C.ink), 8, "start")
    page.shift = shiftButton(page)
    add(Flow.row(page, button(page, "Fill empty buttons", run("bar"), 150), button(page, "Reset to the coach's layout", run("bar reset"), 210),
      button(page, "Undo the reset", run("bar undo"), 150), page.shift), 8)
    add(S.list(page).set("Emergencies sit above your fight spells: the same key, with Shift.\nA key you use for something else is left alone.\nA macro on these keys that does something else with Shift: then skip this.", true), 18)
    add(Flow.text(page, "Your macros", 13, C.ink), 8, "start")
    page.macros = add(Flow.text(page, "", 11, C.muted), 10)
    add(Flow.row(page, button(page, "Make my macros", run("macros"), 150)), 12)
    function page.update()
      page.shift.refresh()
      markBars(page)
      local lines = ns.C.macroList()
      page.macros:SetText(#lines > 0 and table.concat(lines, "\n\n") or "None yet: you do not know the spells for them.")
      Flow.arrange(page)
    end
    return Window.live(page)
  elseif info.id == "Journey" then
    add(Flow.row(page, button(page, "Show the plan for my professions in chat", run("professions"), 290)), 12, "start")
  elseif info.id == "Talents" then
    add(S.list(page).set("The build card: drag it anywhere, it stays where you put it.\nAnother build: type /coach build and then a talent calculator link of Icy Veins or Warcraft Tavern."), 12, "start")
    add(Flow.row(page, button(page, "Put the build card back", function() db().talentCardPos = nil end, 190)), 12)
  end
  return page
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
Window.live, Window.newPage, Window.option = live, newPage, option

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
  local add = filler(page)
  page.steps = {}
  local function step(title, body, under)
    local n = #page.steps + 1
    local num = add(S.disc(page, 24), 0, "start")
    page.flow[#page.flow].beside, page.flow[#page.flow].lift = true, 3
    add(Flow.text(page, title, 13, C.ink), 4, nil, 34)
    page.steps[n] = { num = num, n = n, body = add(Flow.text(page, body, 11, C.muted), under or 5, nil, 34), line = add(Flow.text(page, "", 11, C.ok), 5, nil, 34) }
    return page.steps[n]
  end
  -- a step's own answer, green when it is done and amber when it needs you
  local function answer(s, done, text)
    s.line:SetText(text or "")
    color(s.line, done and C.ok or C.warn)
    s.num.set(s.n, not done)
  end

  add(Flow.text(page, "Start here", 17, C.accent), 3, "wide")
  add(Flow.text(page, "Three steps, once for each character. After that the coach looks after itself.", 12, C.muted), 14, "wide")
  local bars = step("Lay out your action bars",
    ("The fight on your main bar, emergencies on %s, buffs on %s. Fill uses empty buttons only. Undo puts back what a reset replaced."):format(ns.API.barInfo(2).name, ns.API.barInfo(3).name))
  page.shift = shiftButton(page)
  add(Flow.row(page, button(page, "Fill empty buttons", run("bar"), 144), button(page, "Reset to the coach's layout", run("bar reset"), 200),
    button(page, "Undo", run("bar undo"), 66), page.shift), 15, nil, 34)
  local build = step("Follow a talent build", "", 15)
  page.buildLine = build.body
  local spot = step("Place the coach", "Drag the ring, under this window, to where you like it, then lock it. The demo plays everything the coach can show.")
  local held = CreateFrame("Frame", nil, page)
  held:SetSize(150, 26)
  local lock = switch(held, ns.Options.find("locked"), page.changed)
  lock:SetPoint("LEFT")
  local lockText = S.text(held, 11, C.muted)
  lockText:SetPoint("LEFT", lock, "RIGHT", 8, 0)
  lockText:SetText("Locked in place")
  add(Flow.row(page, button(page, "Play the demo", run("demo"), 144), held), 15, nil, 34)
  page.controls[#page.controls + 1] = lock

  function page.update()
    local off = ns.C.barsMissing()
    local laid = ns.C.profile and ns.C.profile.bars and barsDone()
    local keys = laid and not ns.API.gamepad() and not ns.API.barHasKeys(2) and ("The emergencies on %s have no keys yet. Use the last button, or pick your own: Esc > %s > %s > %s."):format(ns.API.barInfo(2).name,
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
      if state.plan.readable then text = text .. " Open your talent window: the next talent is lit there." end
    end
    page.buildLine:SetText(text)
    answer(build, state ~= nil)
    answer(spot, db().locked == true or charDB().focusPos ~= nil)
    Flow.arrange(page)
  end
  return live(page)
end

local function reportPage(content)
  local page = newPage(content)
  local add = filler(page)
  add(Flow.text(page, "Report a mistake", 17, C.accent), 3, "wide")
  add(Flow.text(page, "Something wrong? The report holds what ClassCoach reads from the game and what went wrong. Its window says where to send it.", 12, C.muted), 14, "start")
  add(Flow.row(page, button(page, "Make a report", run("debug"), 150)), 18)
  add(option(page, { key = "trace", kind = "check", name = "Record a debug trace",
    tip = "Writes down what the coach sees and decides in your fights: your spells, their timers, your mana, its advice. It stays on this computer until you send it, and player names are never in it.",
    get = function() return ns.Trace.consent() == true end, set = ns.Trace.answer }), 0)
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

-- The corner you drag. The letters keep their size: who wants larger ones has the game's own UI scale, and up to 1.10 this corner
-- did only that, which showed nothing more.
local MIN_W, MIN_H = 560, 400        -- the narrowest page that holds its buttons, and the height of the list of pages
local function fit(size)
  local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
  screenW, screenH = type(screenW) == "number" and screenW or 1365, type(screenH) == "number" and screenH or 768
  return math.max(MIN_W, math.min(screenW - 20, size.width or W)), math.max(MIN_H, math.min(screenH - 2 * FROM_TOP, size.height or H))
end
local function applySize(f)
  local width, height = fit(type(db().window) == "table" and db().window or {})
  f:SetSize(width, height)
  f.painting:SetSize(width, width * 774 / 1612)
  Flow.width = width - SIDE - 2 * MARGIN
  f.content:SetWidth(Flow.width)
  local page = f.pages[Window.current]
  if page and page.laid ~= Flow.width then Flow.arrange(page) end
  Window.scrollBy(0)
end
local function hang(f)
  f:ClearAllPoints()
  f:SetPoint("TOP", 0, -FROM_TOP)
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
  b.title, b.hint = "Change the size of the window", "Drag to the side for wider pages and more beside each other, down to see more of the page."
  b.rightClick = "go back to the first size"
  S.on(b, "OnEnter", function(self) self.look:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight"); S.tooltip(self) end)
  S.on(b, "OnLeave", function(self) self.look:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); S.hideTooltip() end)
  local function follow()
    local x, y = ns.API.cursor()
    if not x then return end
    local width, height = fit({ width = x + b.right - b.left, height = b.top - y + b.below })
    db().window = { width = width, height = height }
    applySize(f)
  end
  S.on(b, "OnMouseDown", function(_, button)
    if button ~= "LeftButton" then return end
    local left, top, x, y = f:GetLeft(), f:GetTop(), ns.API.cursor()
    if type(left) ~= "number" or type(top) ~= "number" or not x then return end
    b.left, b.top = left, top
    b.right, b.below = left + f:GetWidth() - x, y - (top - f:GetHeight())   -- you hold the corner a little inside it: without this each click made the window smaller
    f:ClearAllPoints()   -- it hangs from its middle: the upper left corner has to stay where it is
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    S.on(b, "OnUpdate", follow)
  end)
  S.on(b, "OnMouseUp", function(_, button)
    b:SetScript("OnUpdate", nil)
    if button ~= "RightButton" then return end
    db().window = nil
    applySize(f)
    hang(f)
  end)
  S.on(b, "OnHide", function() b:SetScript("OnUpdate", nil) end)   -- Esc during a drag: the button comes up over nothing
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
  words:SetPoint("TOPLEFT"); words:SetPoint("TOPRIGHT", -60, 0)
  words:SetHeight(HEAD)
  f.title = S.text(words, 17, C.ink)
  f.title:SetPoint("BOTTOMLEFT", 16, 25)
  f.sub = S.text(words, 11, C.ink)
  f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
  f.close = closeButton(f)
  navigation(f)
  -- the page area scrolls with the mouse wheel; a thin bar shows where you are
  f.scroll = CreateFrame("ScrollFrame", nil, f)
  f.scroll:SetPoint("TOPLEFT", SIDE + MARGIN, -HEAD - 20)
  f.scroll:SetPoint("BOTTOMRIGHT", -MARGIN, 10)
  f.content = CreateFrame("Frame", nil, f.scroll)
  f.content:SetSize(Flow.width, 10)
  f.scroll:SetScrollChild(f.content)
  f.thumb = f:CreateTexture(nil, "OVERLAY")
  f.thumb:SetWidth(2)
  f.thumb:SetColorTexture(C.muted[1], C.muted[2], C.muted[3], 0.6)
  f.scroll:EnableMouseWheel(true)
  S.on(f.scroll, "OnMouseWheel", function(_, delta) Window.scrollBy(-delta * 48) end)
  f.pages = {}
  -- Alt+Z and a film hide the whole interface, and this runs too: then the page is still the one you were on
  S.on(f, "OnHide", function(self) if not self:IsShown() then Window.current = nil end end)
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
    local inView = t.down >= Window.offset and t.down + TILE <= Window.offset + visible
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
  applySize(f)   -- the screen can be smaller than the last time (UI scale, full screen to a window)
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
  Window.refreshPage(page)   -- measures it, so the page has to be shown and current by now
  f.paper:SetShown(info.paper == true)
  S.tint(f.grip.look, info.paper and C.page or C.ink)   -- its own grey drowns in the parchment
  f.painting:SetShown(S.painting(f.painting))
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
  if page then Window.refreshPage(page) end
end

-- A window opened during a fight gets its Esc key when the fight is over.
function Window.fightOver()
  if Window.isOpen() then keyboard(true) end
end
