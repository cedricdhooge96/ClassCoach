-- What every scenario uses: the fake game, check(), loading the addon, and reading the panels.
local ROOT = "."   -- tests/run.sh starts every process in the repository
local M = dofile(ROOT .. "/tests/mock.lua")

local count = { passed = 0, failed = 0 }
local function check(name, cond, detail)
  if cond then count.passed = count.passed + 1
  else count.failed = count.failed + 1; print_real("FAIL " .. name .. (detail and ("  -- " .. tostring(detail)) or "")) end
end

-- The files the .toc names, in its order, as paths from the repository.
local function tocFiles()
  local files = {}
  for line in io.lines(ROOT .. "/ClassCoach/ClassCoach.toc") do
    line = line:gsub("%s+$", "")
    if line:match("^[^#].*%.lua$") then files[#files + 1] = "ClassCoach/" .. line:gsub("\\", "/") end
  end
  return files
end

-- Loads the addon and logs in.
--   extra   one more profile file, loaded after the others
--   only    this class file instead of every class the addon ships
local SHARED = { Kit = true, Generic = true }
local function load(extra, only)
  local ns, files = {}, {}
  for _, path in ipairs(tocFiles()) do
    local class = path:match("/Profiles/(.+)%.lua$")
    if not (only and class and not SHARED[class]) then files[#files + 1] = path end
    if class == "Generic" then files[#files + 1] = only end
    if class then files.lastProfile = #files end
  end
  if extra then table.insert(files, files.lastProfile + 1, extra) end
  for _, path in ipairs(files) do assert(loadfile(ROOT .. "/" .. path))("ClassCoach", ns) end
  if not KEEP_LIMITS then ns.C.rescanGap, ns.C.macroGap = 0, 0 end   -- the rate limits have their own test
  M.fire("ADDON_LOADED", "ClassCoach")
  M.fire("PLAYER_ENTERING_WORLD")
  M.advance(1)
  return ns
end

-- The same with a Warlock that never changes, for every test of the engine: with the live
-- profile, a guide update failed the tests of the ring, the wand and the settings window.
-- It changes only when the profile format does.
local function frozen(extra) return load(extra, "tests/fixtures/warlock.lua") end

local function tick(ns)
  local driver = ns.C.driver
  driver.scripts.OnUpdate(driver, 1)
  return ns.Panel.frame
end
local function cast(id, cost)
  M.P.mana = M.P.mana - (cost or M.P.spells[id].cost or 0)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id)
end
-- Selecting an enemy fires the game's event, like a real click does.
local function target(t)
  M.P.target = t
  M.fire("PLAYER_TARGET_CHANGED")
end
-- What the coach panel shows as missing before a pull (the icons' titles).
local function missing(ns)
  local parts = {}
  for _, s in ipairs(ns.Panel.frame.missing) do if s.shown and rawget(s, "title") then parts[#parts + 1] = rawget(s, "title") end end
  return table.concat(parts, " | ")
end
-- The same without lines about later levels ("At level 25: ..."), which name things on purpose.
local function journeyNow(ns)
  local f, parts = ns.Journey.frame, {}
  if not f.shown then return "" end
  local function add(text) if text ~= "" and not text:find("^At level ") then parts[#parts + 1] = text end end
  for _, r in ipairs(f.rows) do if r.shown then add(r.label.text) end end
  if f.more.shown then for text in f.more.hint:gmatch("[^\n]+") do add(text) end end
  parts[#parts + 1] = f.hint.text
  return table.concat(parts, " | ")
end
-- Everything the journey panel is showing, as one string, with what is behind "+N more" and the tooltip of "where to be".
local function journey(ns)
  local f, parts = ns.Journey.frame, {}
  if not f.shown then return "(hidden)" end
  parts[#parts + 1] = f.barText.text
  for _, r in ipairs(f.rows) do if r.shown and r.label.text ~= "" then parts[#parts + 1] = r.label.text end end
  if f.rows[1].shown and f.rows[1].label.text:find("^Quest in: ") then parts[#parts + 1] = f.rows[1].hint end
  if f.more.shown then parts[#parts + 1] = f.more.hint end
  parts[#parts + 1] = f.hint.text
  return table.concat(parts, " | ")
end
local function errors() return ClassCoachDB.log and #ClassCoachDB.log or 0 end
-- The steps to the right of the ring, nearest first: "Corruption > Immolate in 8s".
local function nextText(f)
  local parts = {}
  for _, s in ipairs(f.upcoming) do
    if s.shown and rawget(s, "title") then parts[#parts + 1] = rawget(s, "title") .. (s.timer.text ~= "" and (" " .. s.timer.text) or "") end
  end
  return table.concat(parts, " > ")
end
-- The debuff icons above the ring: "Bane of Agony 20s, Corruption 8s".
local function dotIcons(f)
  local parts = {}
  for _, d in ipairs(f.dotIcons) do
    if d.shown then parts[#parts + 1] = rawget(d, "label") .. " " .. d.timer.text end
  end
  return table.concat(parts, ", ")
end
-- Every timer the coach shows for this enemy: on the icons left of the ring, above it, and in the line for the rest.
local function timers(f)
  local parts = {}
  for _, s in ipairs(f.done) do
    if s.shown and rawget(s, "title") then parts[#parts + 1] = rawget(s, "title") .. " " .. s.timer.text end
  end
  parts[#parts + 1] = dotIcons(f)
  parts[#parts + 1] = f.dots.text
  return table.concat(parts, " | ")
end
-- The key shown on a slot's badge ("" when it shows none).
local function keyOn(slot) return slot.key.shown and slot.key.text.text or "" end

-- What a bar holds from its first slot on, button by button: "CC Pull 8044 - item:1251" (trailing empty buttons left out).
local function barRow(first)
  local out = {}
  for i = 0, 11 do
    local a = M.P.actions[first + i]
    out[#out + 1] = a == nil and "-" or type(a) == "table" and (a.macro or (a.item and "item:" .. a.item) or "?") or tostring(a)
  end
  return (table.concat(out, " "):gsub("[ %-]+$", ""))
end

return { M = M, ROOT = ROOT, count = count, check = check, tocFiles = tocFiles, load = load, frozen = frozen, tick = tick, cast = cast, target = target,
  missing = missing, journeyNow = journeyNow, journey = journey, errors = errors, nextText = nextText, dotIcons = dotIcons, timers = timers,
  keyOn = keyOn, barRow = barRow }
