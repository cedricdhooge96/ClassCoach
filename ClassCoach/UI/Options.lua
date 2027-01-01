-- Every setting and its default. The settings window (UI/Window.lua) draws this list, and
-- the coach reads the saved values on its next refresh, so a change shows at once.
--
-- A setting earns its place when two players would really choose differently. Those that
-- had one good answer are gone (ClassCoach.lua, UPGRADES): what they switched is always on.
local _, ns = ...

local Options = {}
ns.Options = Options

-- Each entry: a section header, or one setting.
--   key      where it is stored (ClassCoachDB, or ClassCoachCharDB with perChar)
--   kind     "check", "slider" (min, max, step, unit) or "choice" (choices = function)
local function legacyChoices()
  local list = { { "auto", "Pick one for me" } }
  for _, goal in ipairs(ns.LegacyData.goals) do list[#list + 1] = { goal.id, goal.name } end
  return list
end

local function layout()
  return {
    { header = "Coach" },
    { key = "showCoach", kind = "check", name = "Show the coach", default = true,
      tip = "The ring: what to press now, what you already cast on its left, what comes next on its right." },
    { key = "scale", kind = "slider", name = "Size", default = 1, min = 0.6, max = 1.6, step = 0.05, unit = "x",
      tip = "Of the coach. If the big icon looks soft, make it a little smaller." },
    { key = "compact", kind = "check", name = "Compact: no explanation", default = false,
      tip = "Hides the line that says why. For when you know your spells." },
    { key = "stepsBefore", kind = "slider", name = "Steps shown before the current one", default = 2, min = 0, max = 4, step = 1,
      tip = "Your last casts on this enemy, on the left, with the seconds they still last. 0 hides them." },
    { key = "stepsAfter", kind = "slider", name = "Steps shown after the current one", default = 2, min = 0, max = 4, step = 1,
      tip = "What comes next, on the right, each with its key." },
    { key = "showDots", kind = "check", name = "Show your damage over time on the enemy", default = true,
      tip = "Above the ring: your spells ticking on this enemy, with the time left. In a dungeon, keep enemy nameplates on: only they tell two enemies apart." },
    { key = "cue", kind = "choice", fixed = true, name = "When a new key is needed", default = "sound",
      tip = "Most of a fight is one steady key. The ring can tell you when something else comes up, or a spell was resisted.",
      choices = function() return { { "off", "Nothing" }, { "pulse", "The ring pulses" }, { "sound", "It pulses and clicks" } } end },
    { key = "clickable", kind = "check", name = "Click an icon to cast it (before a fight)", default = true,
      tip = "Click an amber icon to cast what fixes it, or the ring to start the pull. In a fight the game does not allow this. Off: the icons let your mouse through." },
    { key = "drinkAt", kind = "slider", name = "Suggest drinking below", default = 60, min = 20, max = 90, step = 5, unit = "%",
      tip = "With less mana than this before a fight, the coach tells you to drink first." },
    { key = "specChoice", perChar = true, kind = "choice", name = "Profile for this character", default = "auto",
      tip = "Auto follows your talents. Pick one to force it.",
      choices = function()
        local list = { { "auto", "Auto (follow my talents)" } }
        for _, p in ipairs(ns.Profiles.forClass(ns.C.class or "ANY")) do list[#list + 1] = { p.spec, p.spec } end
        return list
      end },
    { key = "opacity", kind = "slider", name = "Background behind text", default = 90, min = 0, max = 100, step = 5, unit = "%",
      tip = "How dark the boards behind the coach's text and the journey list are." },
    { key = "locked", kind = "check", name = "Lock the panels in place", default = false,
      tip = "Unlocked, drag the coach by its ring and the journey list anywhere on it." },

    { header = "Action bars" },
    { key = "barGlow", kind = "choice", fixed = true, name = "Light up the button to press", default = "glow",
      tip = "On the game's own action bars. The next talent and a spell to drag from your spellbook get the same look.",
      choices = function() return ns.Glow.STYLES end },
    { key = "glowColor", kind = "choice", fixed = true, name = "Colour of the light", default = "gold",
      tip = "The colour of every ClassCoach highlight.",
      choices = function() return ns.Glow.COLORS end },
    { key = "autoBar", kind = "check", name = "Put newly learned spells on my bars", default = false,
      tip = "When you train a spell, it goes to a free button. Nothing is overwritten or moved." },
    { key = "barFixed", kind = "check", name = "Fixed buttons: leave a gap for spells I have not learned", default = false,
      tip = "Off: your spells sit side by side, and a reset moves them up when you learn one. On: every spell keeps its own button for good, so a key never changes." },

    { header = "Talents" },
    { key = "talentMarks", kind = "check", name = "Guide me in the talent and Legacy windows", default = true,
      tip = "The next talent or perk is lit, the ones after it are numbered, and a card beside the window lists what comes. Talents outside your build are dimmed." },
    { key = "learnNow", kind = "check", name = "Learn now button", default = false,
      tip = "Adds a button to the talent card and to the level-up note that learns the next talent when you click it." },

    { header = "Journey" },
    { key = "journey", kind = "check", name = "Show the journey list", default = true,
      tip = "XP, rested XP and a short to-do list." },
    -- Not one size with the coach: a list in a corner is made small to fit there.
    { key = "journeyScale", kind = "slider", name = "Size", default = 1, min = 0.6, max = 1.6, step = 0.05, unit = "x",
      tip = "Of the journey list." },
    { key = "professionGoal", kind = "choice", fixed = true, name = "What I want from my professions", default = "gear",
      tip = "Decides which two professions the coach suggests for your class, while you have a profession slot free. A suggestion you do not want: right-click it in the journey list.",
      choices = function() return ns.ProfessionPicks.goals end },

    { header = "Legacy points" },   -- drawn by its own page, UI/Legacy.lua
    { key = "legacyGoal", perChar = true, kind = "choice", fixed = true, name = "What I want from them", default = "auto",
      tip = "Decides the order of the perks. Your points stay where they are.",
      choices = legacyChoices },
  }
end

-- Saved settings can be damaged (a crash while saving, an edit by hand, an
-- older version). Anything of the wrong kind or out of range goes back to its
-- default, so the panels never have to cope with it.
function Options.sanitize(db, charDB)
  for _, o in ipairs(layout()) do
    if o.key then
      local store = o.perChar and charDB or db
      local v = store[o.key]
      if type(v) ~= type(o.default) then
        store[o.key] = o.default
      elseif o.kind == "slider" then
        if v ~= v or v < o.min or v > o.max then store[o.key] = o.default end   -- v ~= v: not a number
      elseif o.kind == "choice" and o.fixed then
        -- a list that never changes: a value that is not on it is damage
        local known = false
        for _, choice in ipairs(o.choices()) do if choice[1] == v then known = true end end
        if not known then store[o.key] = o.default end
      end
    end
  end
  local function position(pos)
    if type(pos) ~= "table" then return nil end
    if type(pos[1]) ~= "string" or type(pos[2]) ~= "string" or type(pos[3]) ~= "number" or type(pos[4]) ~= "number" then return nil end
    if pos[3] ~= pos[3] or pos[4] ~= pos[4] or math.abs(pos[3]) > 20000 or math.abs(pos[4]) > 20000 then return nil end
    return pos
  end
  charDB.focusPos, charDB.journeyPos = position(charDB.focusPos), position(charDB.journeyPos)
  for _, key in ipairs({ "talentCardPos", "legacyCardPos" }) do
    local card = db[key]
    if type(card) ~= "table" or type(card[1]) ~= "number" or type(card[2]) ~= "number" or card[1] ~= card[1] or card[2] ~= card[2]
      or math.abs(card[1]) > 20000 or math.abs(card[2]) > 20000 then
      db[key] = nil
    end
  end
  local kill = charDB.kill
  if type(kill) ~= "table" or type(kill.avg) ~= "number" or type(kill.n) ~= "number" or kill.avg ~= kill.avg or kill.avg <= 0 or kill.avg > 600 then
    charDB.kill = nil
  end
  if type(charDB.putAway) ~= "table" then charDB.putAway = {} end
  local size = db.window
  local function length(v) return v == nil or type(v) == "number" and v == v end
  if size ~= nil and not (type(size) == "table" and length(size.width) and length(size.height)) then db.window = nil end
  if type(charDB.barOrder) ~= "table" then charDB.barOrder = nil end
  if type(charDB.dungeons) ~= "table" then charDB.dungeons = {} end
  for key, n in pairs(charDB.dungeons) do if type(n) ~= "number" then charDB.dungeons[key] = nil end end
  if type(charDB.demon) ~= "string" then charDB.demon = nil end
  if type(db.log) ~= "table" then db.log = nil end
end

function Options.defaults()
  local d = {}
  for _, o in ipairs(layout()) do
    if o.key and not o.perChar then d[o.key] = o.default end
  end
  return d
end

-- The game's own options page (Esc > Options > AddOns) holds one button. The settings used to
-- be built there a second time: twice the work for a page without previews or setup, and
-- eight more functions of the game that a patch can break. Returns true when the game took it.
function Options.register(open)
  if Options.category then return true end
  if not Settings or not Settings.RegisterVerticalLayoutCategory then return false end
  return (pcall(function()
    local category, page = Settings.RegisterVerticalLayoutCategory("ClassCoach")
    page:AddInitializer(CreateSettingsButtonInitializer("ClassCoach's settings", "Open", open,
      "ClassCoach has its own window. /coach opens it too.", true))
    Settings.RegisterAddOnCategory(category)
    Options.category = category
  end))
end

-- The options grouped by section, in order: { { name, options = { ... } } }.
function Options.sections()
  local out, current = {}, nil
  for _, o in ipairs(layout()) do
    if o.header then
      current = { name = o.header, options = {} }
      out[#out + 1] = current
    elseif current then
      current.options[#current.options + 1] = o
    end
  end
  return out
end

-- A value checked against its option: the right kind, in range, on the list.
-- Returns the value to store, or nil when it does not fit.
function Options.valid(o, v)
  if type(v) ~= type(o.default) then return nil end
  if o.kind == "slider" then
    if v ~= v or v < o.min or v > o.max then return nil end
    return math.floor((v - o.min) / o.step + 0.5) * o.step + o.min
  elseif o.kind == "choice" then
    for _, c in ipairs(o.choices()) do if c[1] == v then return v end end
    return nil
  end
  return v
end

-- A value typed as text (/coach set), as the option stores it; nil when it
-- does not say one: "yse" is a typing mistake, not "off".
local WORDS = { on = true, yes = true, ["true"] = true, ["1"] = true, off = false, no = false, ["false"] = false, ["0"] = false }
function Options.read(o, raw)
  raw = tostring(raw):lower()
  if o.kind == "check" then return WORDS[raw] end
  if o.kind == "slider" then return tonumber(raw) end
  for _, c in ipairs(o.choices()) do if c[1]:lower() == raw or c[2]:lower() == raw then return c[1] end end
end

-- Writes one setting. Returns true when it was taken.
function Options.set(db, charDB, key, v)
  local o = Options.find(key)
  local value = o and Options.valid(o, v)
  if value == nil then return false end
  local store = o.perChar and charDB or db
  store[o.key] = value
  -- the two professions you once chose yourself would go over every goal, and have no setting any more
  if key == "professionGoal" then charDB.professionA, charDB.professionB = nil, nil end
  if ns.C then ns.C.journey = nil end   -- the journey list is only drawn again when its data is read again
  return true
end

-- For /coach set: look an option up by its key (case-insensitive).
function Options.find(key)
  key = tostring(key):lower()
  for _, o in ipairs(layout()) do
    if o.key and o.key:lower() == key then return o end
  end
end

function Options.keys()
  local list = {}
  for _, o in ipairs(layout()) do if o.key then list[#list + 1] = o.key end end
  return list
end
