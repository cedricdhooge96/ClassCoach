-- The debug trace: an opt-in record of what the coach saw and decided, kept on
-- this computer. It works the way QuestieTrace does (Questie's recorder):
--   * it is off until you switch it on (settings window, "Share and report", which says
--     what it records). It used to ask at the first login, before the player had seen
--     what the addon does, on top of the setup page
--   * every play session is recorded into the addon's own saved file, which the
--     game writes to disk at /reload, logout and quit
--     (WTF\Account\<account>\SavedVariables\ClassCoach.lua)
--   * nothing leaves your computer unless you export it (/coach trace export)
--     or share that file yourself
--   * player names, realm names and player ids are never recorded
-- The idea is QuestieTrace's; none of its code is used here.
-- The window to copy from also shows the report of /coach debug.
local _, ns = ...

local Trace = {}
ns.Trace = Trace

local MAX_SESSIONS = 10      -- the oldest session goes first
local MAX_EVENTS = 3000      -- per session; the oldest lines go first
local MAX_LINE = 300

local function store()
  if type(ClassCoachTrace) ~= "table" then ClassCoachTrace = {} end
  if type(ClassCoachTrace.settings) ~= "table" then ClassCoachTrace.settings = {} end
  return ClassCoachTrace
end

-- The sessions of all your characters sit in the account's file (one place to look;
-- each session says which character it is).
local function charStore()
  local t = store()
  if type(t.sessions) ~= "table" then t.sessions = {} end
  return t
end

local function say(text) if ns.say then ns.say(text) end end
local function now() return GetTime and GetTime() or 0 end

-- true, false (you said no) or nil (you never switched it on)
function Trace.consent() return store().settings.consent end
function Trace.recording() return Trace.session ~= nil end

---------------------------------------------------------------------------
-- Privacy: no player names, realm names or player ids, ever
---------------------------------------------------------------------------

local function escape(s) return (s:gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%1")) end

-- Names that must never be stored: yours (other players are kept out at the source).
local function ownNames()
  local out = {}
  local ok, name, realm = pcall(UnitName, "player")
  if ok and type(name) == "string" and name ~= "" and not (issecretvalue and issecretvalue(name)) then out[#out + 1] = name end
  if ok and type(realm) == "string" and realm ~= "" and not (issecretvalue and issecretvalue(realm)) then out[#out + 1] = realm end
  return out
end

function Trace.anonymous(text)
  text = tostring(text):gsub("Player%-[%w%-]+", "player")
  Trace.names = Trace.names or ownNames()
  for _, n in ipairs(Trace.names) do text = text:gsub(escape(n), "<you>") end
  return text
end
function Trace.clean(text)
  text = Trace.anonymous(text)
  if #text > MAX_LINE then text = text:sub(1, MAX_LINE) .. "..." end
  return text
end

-- How a unit is written down: an NPC by name and level, a player never by name.
-- In a fight the game may hide names: then the name read when you picked it.
local known = {}
function Trace.unit(unit)
  local okE, exists = pcall(UnitExists, unit)
  if not okE or exists ~= true then return "nothing" end
  local okP, isPlayer = pcall(UnitIsPlayer, unit)
  if okP and isPlayer == true then known[unit] = "a player" return "a player" end
  local okN, name = pcall(UnitName, unit)
  local okL, level = pcall(UnitLevel, unit)
  name = okN and type(name) == "string" and not (issecretvalue and issecretvalue(name)) and name or nil
  level = okL and type(level) == "number" and not (issecretvalue and issecretvalue(level)) and level or nil
  if not name then return known[unit] or ("? (%s)"):format(tostring(level or "?")) end
  known[unit] = ("%s (%s)"):format(name, tostring(level or "?"))
  return known[unit]
end

---------------------------------------------------------------------------
-- Recording
---------------------------------------------------------------------------

function Trace.start(info)
  if Trace.session or Trace.consent() ~= true then return end
  Trace.names = ownNames()
  local sessions = charStore().sessions
  local s = { started = date and date("%Y-%m-%d %H:%M:%S") or "?", t0 = now(), events = {}, dropped = 0 }
  for k, v in pairs(info or {}) do s[k] = v end
  sessions[#sessions + 1] = s   -- linked in now, so a /reload saves it as it is
  while #sessions > MAX_SESSIONS do table.remove(sessions, 1) end
  Trace.session = s
  Trace.add("session", "started: ClassCoach %s, %s", tostring(s.version), tostring(s.who))
end

function Trace.stop()
  if Trace.session then Trace.add("session", "stopped") end
  Trace.session = nil
end

-- One line: kind is a short word ("cast", "ring", "fight", ...).
function Trace.add(kind, fmt, ...)
  local s = Trace.session
  if not s then return end
  local ok, text = pcall(string.format, fmt, ...)
  text = Trace.clean(ok and text or fmt)
  local events = s.events
  events[#events + 1] = ("%7.1f %-7s %s"):format(now() - s.t0, kind, text)
  if #events > MAX_EVENTS then
    table.remove(events, 1)
    s.dropped = (s.dropped or 0) + 1
  end
end

-- Only when something changed since the last line of this kind (the coach decides 10 times a second).
local lastOf = {}
function Trace.change(kind, fmt, ...)
  if not Trace.session then return end
  local ok, text = pcall(string.format, fmt, ...)
  text = ok and text or fmt
  if lastOf[kind] == text then return end
  lastOf[kind] = text
  Trace.add(kind, "%s", text)
end

function Trace.clear()
  charStore().sessions = {}
  local running = Trace.session
  Trace.session = nil
  if running then
    local info = {}
    for k, v in pairs(running) do if k ~= "events" and k ~= "dropped" and k ~= "started" and k ~= "t0" then info[k] = v end end
    Trace.start(info)
  end
end

---------------------------------------------------------------------------
-- Text for export and /coach trace
---------------------------------------------------------------------------

function Trace.text(all)
  local sessions = charStore().sessions
  local lines = {}
  local from = all and 1 or math.max(1, #sessions)
  for i = from, #sessions do
    local s = sessions[i]
    lines[#lines + 1] = ("== ClassCoach trace, session %d of %d, %s, %s %s, %d lines%s =="):format(i, #sessions, tostring(s.started),
      tostring(s.version), tostring(s.who), #(s.events or {}), (s.dropped or 0) > 0 and (", " .. s.dropped .. " oldest dropped") or "")
    for _, e in ipairs(s.events or {}) do lines[#lines + 1] = e end
  end
  return table.concat(lines, "\n")
end

function Trace.status()
  local sessions = charStore().sessions
  local lines = 0
  for _, s in ipairs(sessions) do lines = lines + #(s.events or {}) end
  local c = Trace.consent()
  return ("trace: %s; %d sessions, %d lines kept on this computer"):format(
    c == true and (Trace.session and "recording" or "allowed, not recording") or "off",
    #sessions, lines)
end

---------------------------------------------------------------------------
-- Yes or no, and at login
---------------------------------------------------------------------------

function Trace.answer(yes)
  store().settings.consent = yes == true
  if yes then
    say("Thank you! ClassCoach now records a debug trace on this computer. /coach trace export shows it.")
    Trace.start(Trace.info)
  else
    Trace.stop()
    say("The debug trace is off. What was recorded stays on this computer until you type /coach trace clear.")
  end
end

-- At login: record when you said yes before, and say nothing. A line at every login, for ever,
-- also after "no", was the thing players would remember of it.
function Trace.onLogin(info)
  Trace.info = info
  Trace.start(info)
end

---------------------------------------------------------------------------
-- The window to copy from
---------------------------------------------------------------------------

local W, H, PAD = 560, 400, 16

-- A dark field with text to copy. It gives the text back when something is typed into it.
local function field(f, parent, multi)
  local S = ns.Style
  local plate = f:CreateTexture(nil, "BORDER")
  plate:SetColorTexture(1, 1, 1, 0.06)
  local e = CreateFrame("EditBox", nil, parent)
  e:SetMultiLine(multi)
  e:SetAutoFocus(false)
  e:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
  S.on(e, "OnEscapePressed", function(self) self:ClearFocus(); f:Hide() end)
  S.on(e, "OnEditFocusGained", function(self) self:HighlightText() end)
  S.on(e, "OnTextChanged", function(self, typed) if typed then self:SetText(self.full or ""); self:HighlightText() end end)
  e.plate = plate
  return e
end

local function makeWindow()
  local S, C = ns.Style, ns.Style.COLORS
  local f = CreateFrame("Frame", "ClassCoachExport", UIParent)
  f:SetSize(W, H)
  f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
  f:SetFrameStrata("DIALOG")
  f:SetFrameLevel(50)
  f:EnableMouse(true)
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints()
  f.bg:SetColorTexture(C.dark[1], C.dark[2], C.dark[3], 0.97)
  f.edges = S.edges(f, "BORDER", 1, C.accent)
  f.title = S.text(f, "bold", 14, C.ink)
  f.title:SetPoint("TOPLEFT", PAD, -14)
  f.help = S.text(f, "body", 11, C.muted)
  f.help:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
  f.help:SetWidth(W - 2 * PAD)
  f.help:SetWordWrap(true)
  f.address = field(f, f, false)
  f.address:SetPoint("TOPLEFT", f.help, "BOTTOMLEFT", 6, -8)
  f.address:SetSize(W - 2 * PAD - 12, 20)
  f.address.plate:SetPoint("TOPLEFT", f.address, -6, 0)
  f.address.plate:SetPoint("BOTTOMRIGHT", f.address, 6, 0)
  -- the long text scrolls inside its own frame; laid straight on the window it ran out of it
  f.scroll = CreateFrame("ScrollFrame", nil, f)
  f.box = field(f, f.scroll, true)
  f.box:SetWidth(W - 2 * PAD - 12)
  f.scroll:SetScrollChild(f.box)
  f.box.plate:SetPoint("TOPLEFT", f.scroll, -6, 6)
  f.box.plate:SetPoint("BOTTOMRIGHT", f.scroll, 6, -6)
  f.scroll:EnableMouseWheel(true)
  S.on(f.scroll, "OnMouseWheel", function(self, delta)
    local most = self:GetVerticalScrollRange()
    self:SetVerticalScroll(math.max(0, math.min(type(most) == "number" and most or 0, self:GetVerticalScroll() - delta * 48)))
  end)
  f.close = S.button(f, "Close", 120)
  f.close:SetPoint("BOTTOMRIGHT", -PAD, 14)
  S.on(f.close, "OnClick", function() f:Hide() end)
  f.save = S.button(f, "Save to disk", 140)
  f.save:SetPoint("RIGHT", f.close, "LEFT", -10, 0)
  S.on(f.save, "OnClick", function()
    if InCombatLockdown() then say("After the fight: saving reloads your interface.") return end
    C_UI.Reload()
  end)
  f:Hide()
  return f
end

-- what = { title, help, text, address = where to paste it (its own line to copy), save = true for "Save to disk" }
function Trace.window(what)
  local S = ns.Style
  local f = Trace.exportFrame or makeWindow()
  Trace.exportFrame = f
  S.set(f.title, what.title)
  S.set(f.help, what.help)
  f.address:SetShown(what.address ~= nil)
  f.address.plate:SetShown(what.address ~= nil)
  f.address.full = what.address
  f.address:SetText(what.address or "")
  f.save:SetShown(what.save == true)
  f.scroll:ClearAllPoints()
  f.scroll:SetPoint("TOPLEFT", f.help, "BOTTOMLEFT", 6, what.address and -42 or -14)
  f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD - 6, 54)
  f.scroll:SetVerticalScroll(0)
  f.box.full = what.text
  f.box:SetText(what.text)
  f:Show()
  -- a text field with the focus takes every key: never in a fight
  if not InCombatLockdown() then f.box:SetFocus(); f.box:HighlightText() end
  return f
end

function Trace.export(all)
  return Trace.window({ title = "ClassCoach trace", save = true, text = Trace.text(all),
    help = "Press Ctrl+C to copy it, and paste it where you want it. Or press Save to disk: the game then writes it into ClassCoach's saved file (this reloads your interface)." })
end

-- /coach trace [status | consent | export [all] | clear]
function Trace.command(arg)
  local what, rest = (arg or ""):match("^(%S*)%s*(.-)$")
  what = (what or ""):lower()
  if what == "consent" then
    ns.Window.show("share")
    ns.Window.scrollBy(9999)   -- its switch is at the foot of the page
  elseif what == "export" then
    Trace.export(rest == "all")
  elseif what == "clear" then
    Trace.clear()
    say("Trace cleared.")
  else
    say(Trace.status())
    print("  /coach trace export - show it, to copy; Save to disk writes it into ClassCoach's saved file")
    print("  /coach trace export all - every kept session;  /coach trace clear - forget them")
    print("  /coach trace consent - switch it on or off")
  end
end
