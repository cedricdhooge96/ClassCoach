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

-- A file of the addon, raising where the game raises on a hidden value (tests/strict.lua). Read and compiled
-- once, because a scenario logs in up to a hundred times; each call of the chunk still starts from nothing.
-- COMPILED: a folder where tests/run.sh keeps the result of T.compile for all of its processes.
local strict, chunks, COMPILED = dofile(ROOT .. "/tests/strict.lua"), {}, os.getenv("COMPILED")
local function compiledName(path) return COMPILED .. "/" .. path:gsub("/", "-") end
local function addonFile(path)
  chunks[path] = chunks[path] or COMPILED and loadfile(compiledName(path))
  if not chunks[path] then
    local file = assert(io.open(ROOT .. "/" .. path))
    chunks[path] = assert(loadstring(strict(file:read("*a"), path), "@" .. path))
    file:close()
  end
  return chunks[path]
end
local function compile()
  for _, path in ipairs(tocFiles()) do
    local chunk = string.dump(addonFile(path))
    local file = assert(io.open(compiledName(path), "wb"))
    file:write(chunk)
    file:close()
  end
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
  -- A login starts a new client. Without this every earlier copy of the addon answers each event too:
  -- they wrote into the same saved settings, and a scenario's time grew with the square of its logins.
  M.frames, M.timers, M.tickers, M.drivers = {}, {}, nil, {}
  for _, path in ipairs(files) do addonFile(path)("ClassCoach", ns) end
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
-- The lines the journey list shows, from the top: where to be, the card, then the rows. Each has title, hint and key; hint: what
-- the tooltip or the card says; rows that show it themselves have it as `body`.
local function listed(ns)
  local f, out = ns.Journey.frame, {}
  if not f.shown then return out end
  if rawget(f.head, "title") then out[#out + 1] = f.head end
  if f.card.shown then out[#out + 1] = f.card end
  for _, r in ipairs(f.rows) do if r.shown then out[#out + 1] = r end end
  return out
end
local function lineOf(ns, text)
  for _, r in ipairs(listed(ns)) do if r.title:find(text, 1, true) then return r end end
end
-- What it says, without lines about later levels ("At level 25: ..."), which name things on purpose.
local function journeyNow(ns)
  local f, parts = ns.Journey.frame, {}
  if not f.shown then return "" end
  local function add(text) if text ~= "" and not text:find("^At level ") then parts[#parts + 1] = text end end
  for _, r in ipairs(listed(ns)) do add(r.title) end
  if f.more.shown then for text in f.more.hint:gmatch("[^\n]+") do add(text) end end
  if f.card.shown then parts[#parts + 1] = f.card.body.text end
  return table.concat(parts, " | ")
end
-- Everything the journey list is showing, as one string, with what is behind "Show N more" and the tooltip of "where to be".
local function journey(ns)
  local f, parts = ns.Journey.frame, {}
  if not f.shown then return "(hidden)" end
  parts[#parts + 1] = f.barText.text
  for _, r in ipairs(listed(ns)) do parts[#parts + 1] = r.title end
  if rawget(f.head, "hint") then parts[#parts + 1] = f.head.hint end
  if f.more.shown then parts[#parts + 1] = f.more.hint end
  if f.card.shown then parts[#parts + 1] = f.card.body.text end
  return table.concat(parts, " | ")
end
-- What the board above the ring says: its gold line and the lines under it.
local function note(f)
  if not f.msg.shown and not f.lesson.shown then return "" end
  return f.lesson.text .. (f.lesson.text ~= "" and f.msg.text ~= "" and ". " or "") .. f.msg.text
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

-- Playing the class that does not exist (tests/fixtures/duelist.lua): for the engine's own rules.
local duel = { ID = { Cut = 9001, Gash = 9002, Jolt = 9003, Guard = 9004, Banner = 9005, Dart = 9006, Burn = 9007, Volley = 9008, Blast = 9009,
  Tonic = 9010, Mend = 9011, Shoot = 5019 } }
local COOLDOWN = { Cut = 8, Jolt = 6, Volley = 20, Blast = 8, Tonic = 120, Mend = 10 }
local FREE = { Shoot = true, Tonic = true }
local RANGE = { Cut = 5, Gash = 5, Jolt = 20, Dart = 30, Burn = 30, Volley = 30, Blast = 30, Shoot = 30 }
-- knows: the spells in your book (default all; the wand only for the Archer)
function duel.login(spec, knows)
  local names = knows or {}
  if not knows then for name in pairs(duel.ID) do if name ~= "Shoot" or spec == "Archer" then names[#names + 1] = name end end end
  local spells, book = {}, {}
  for i, name in ipairs(names) do
    spells[duel.ID[name]], book[i] = { name = name, cost = FREE[name] and 0 or 30, range = RANGE[name] }, duel.ID[name]
  end
  M.player({ class = "DUELIST", className = "Duelist", level = 20, mana = 2000, maxMana = 2000, spells = spells, book = book,
    equipped = spec == "Archer" and { [18] = 1 } or {} })
  M.P.buffs = { Guard = true }
  ClassCoachDB, ClassCoachCharDB = nil, { specChoice = spec }
  local ns = frozen("tests/fixtures/duelist.lua")
  M.advance(1); tick(ns)
  return ns
end
local enemies = 0
function duel.enemy(more)
  enemies = enemies + 1
  local t = { name = "Boar", level = 20, hostile = true, guid = "Creature-" .. enemies }
  for k, v in pairs(more or {}) do t[k] = v end
  return t
end
function duel.pull() M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED") end
function duel.over() M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED") end
function duel.leave() duel.over(); M.advance(1); target(nil); M.advance(6) end
-- a spell goes off, and the game starts its cooldown
function duel.go(name)
  local id = duel.ID[name]
  cast(id)
  M.P.cooldowns[id], M.P.cast = COOLDOWN[name] and M.now + COOLDOWN[name] or nil, nil
end
-- a spell with a cast time: starts now, goes off when it is done
function duel.start(name, seconds)
  M.P.cast = { id = duel.ID[name], from = M.now, ends = M.now + seconds }
  M.fire("UNIT_SPELLCAST_START", "player", "g", duel.ID[name])
end
function duel.channel(name, seconds) duel.go(name); M.P.channel = { id = duel.ID[name], from = M.now, ends = M.now + seconds } end
function duel.look(ns, seconds) M.advance(seconds or 0.1); return tick(ns) end

-- A character of a real class for a small profile in tests/fixtures (its class in small letters).
--   spells  { [name] = what M.player says of a spell }, each known by its first id in Data/Spells.lua
--   more    more fields for M.player
-- Returns the addon's table and id, a table of the ids by name.
local DATA = {}
assert(loadfile(ROOT .. "/ClassCoach/Data/Spells.lua"))("ClassCoach", DATA)
local function hero(class, spec, level, spells, more)
  local id, byId, book = {}, {}, {}
  for name, spell in pairs(spells) do
    id[name] = DATA.SpellData[class][name].ids[1]
    spell.name = name
    byId[id[name]], book[#book + 1] = spell, id[name]
  end
  table.sort(book)
  local player = { class = class, className = class:sub(1, 1) .. class:sub(2):lower(), level = level, spells = byId, book = book }
  for k, v in pairs(more or {}) do player[k] = v end
  M.player(player)
  ClassCoachDB, ClassCoachCharDB = nil, { specChoice = spec }
  return frozen("tests/fixtures/" .. class:lower() .. ".lua"), id
end

return { M = M, ROOT = ROOT, strict = strict, compile = compile, duel = duel, hero = hero, count = count, check = check, tocFiles = tocFiles, load = load, frozen = frozen, tick = tick, cast = cast, target = target,
  missing = missing, journeyNow = journeyNow, journey = journey, listed = listed, lineOf = lineOf, note = note, errors = errors, nextText = nextText, dotIcons = dotIcons, timers = timers,
  keyOn = keyOn, barRow = barRow }
