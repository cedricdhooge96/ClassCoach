-- Every level 1-60: only suggest what the character has at that level.
local T = ...
local M = T.M
M.readable.mana = "rest"   -- this test sets your mana and looks at the advice that follows
local check, load, tick, cast, target, missing, journeyNow, journey, errors, nextText = T.check, T.load, T.tick, T.cast, T.target, T.missing, T.journeyNow, T.journey, T.errors, T.nextText

-- "CLASS/Spec", or "CLASS/Spec@file" for a profile the addon does not ship
local CLASS, SPEC, FILE = T.sweep:match("^(.-)/([^@]+)@?(.*)$")
local className = CLASS:sub(1, 1) .. CLASS:sub(2):lower()
ClassCoachDB, ClassCoachCharDB = nil, { specChoice = SPEC }
M.player({ class = CLASS, className = className, level = 1, spells = {}, book = {} })
local ns = load(nil, FILE ~= "" and FILE or nil)   -- instead of the shipped profiles: they have a WARRIOR/Arms too
local profile = ns.C.profile
local world = assert(loadfile("tests/world.lua"))(M).new(profile)
check("this profile is the one in use", profile.class == CLASS and profile.spec == SPEC, profile.class .. "/" .. profile.spec)

-- The engine survives a mistake in a function of the profile, and says nothing: here it is named.
local function watch(t, field, where)
  local real = t[field]
  if type(real) ~= "function" then return end
  t[field] = function(...)
    local ok, a, b = pcall(real, ...)
    if ok then return a, b end
    check(where .. "." .. field .. " works", false, a)
    error(a, 0)
  end
end
for _, list in ipairs({ "priority", "opener", "filler", "support", "checklist" }) do
  for i, entry in ipairs(profile[list]) do
    for _, field in ipairs({ "when", "why", "check", "hint", "fix", "label" }) do watch(entry, field, ("%s %d (%s)"):format(list, i, tostring(entry.spell or "-"))) end
  end
end
for _, choice in ipairs(profile.choices) do for _, field in ipairs({ "pick", "also", "friend", "note" }) do watch(choice, field, "choice " .. choice.id) end end
for key, spell in pairs(profile.spells) do for _, field in ipairs({ "cdTime", "debuff", "mark", "buff", "hot" }) do watch(spell, field, key) end end
for i, want in ipairs(profile.supplies or {}) do for _, field in ipairs({ "item", "items", "name", "when" }) do watch(want, field, "supplies " .. i) end end

local hasWand, hasPet = profile.spells["Shoot"] ~= nil, false
for _, spell in pairs(profile.spells) do if spell.summons then hasPet = true end end
-- before level 10 a melee spec may have nothing to pull with yet but its swings
local function walksIn(level) return level < 10 and tostring(profile.freeDamage):find("melee", 1, true) ~= nil end

-- Spells that are not in Data/Spells.lua, and when a character has them.
local ELSEWHERE = { ["Shoot"] = 1, ["Mana Gems"] = 28 }   -- 28: the first gem you can conjure
-- When a character who follows this build knows each spell: from the trainer at its level, by a talent at
-- the point of the build that takes it (point n comes at level n + 9). A talent the build leaves out: never.
local order   -- the talents of the build being played, point by point
local function levelsOf(build)
  order = build.points and ns.Engine.talentOrder(build.points) or build.link and ns.Engine.decodeBuild(build.link, CLASS, ns.TalentLinks) or {}
  local point, learn = {}, {}
  for i, t in ipairs(order) do
    local talent = ns.API.talentKey(t.name)
    point[talent] = point[talent] or i + 9
  end
  for key, spell in pairs(profile.spells) do
    local known = ns.SpellData[CLASS][key]
    if known and known.talent then
      learn[key] = point[ns.API.talentKey(key)]
    elseif not spell.racial then
      learn[key] = known and known.level or ELSEWHERE[key]
      check(key .. " has a level: in Data/Spells.lua, or in this file", learn[key] ~= nil)
    end
  end
  return learn
end
local learn

local idOf = {}
for key, spell in pairs(profile.spells) do idOf[key] = (spell.ids or {})[1] end
local function idFor(key) return idOf[key] end

local samples = {}
local ringNamed   -- what look() saw the ring name, for the bar coverage check
local function setup(level, opts)
  local spells, book = {}, {}
  for key, at in pairs(learn) do
    if level >= at then
      local spell = world:needs(key)
      spell.name, spell.cost = key, (key == "Shoot" or key == "Life Tap" or spell.rage or spell.energy) and 0 or 20
      spells[idOf[key]] = spell
      book[#book + 1] = idOf[key]
    end
  end
  M.player(world:player({ class = CLASS, className = className, level = level, mana = opts.mana, maxMana = 300, spells = spells, book = book,
    equipped = opts.wand and { [18] = 5240 } or {}, pet = opts.pet and {} or nil }))
  -- all that can be wrong with the gear at once
  M.P.equipped[10], M.P.itemClass = false, { [5240] = { 2, 19 } }
  M.P.itemData = { [5240] = { name = "Old Wand", level = 1, min = 1, quality = 1 } }
  M.P.durability = level % 2 == 0 and 10 or nil
  world:enter(function(key) return spells[idOf[key]] ~= nil end, idFor)
  world:bind(spells, idFor)
  M.P.buffs = { ["Well Fed"] = true }
  M.fire("PLAYER_LEVEL_UP", level); M.fire("SPELLS_CHANGED"); M.fire("PLAYER_EQUIPMENT_CHANGED"); M.advance(1)
  ns.Panel.msgUntil = nil
  return spells
end
local GEAR, gearSaid = { gear = true, weapon = true, bare = true }, false
-- "Heal" also stands in "Lesser Heal", which you may know: that is not a word about Heal.
local function names(all, key, spells)
  if not all:find(key, 1, true) then return false end
  for other in pairs(profile.spells) do
    if #other > #key and spells[idOf[other]] and other:find(key, 1, true) then all = all:gsub(other:gsub("%p", "%%%0"), "") end
  end
  return all:find(key, 1, true) ~= nil
end
local function look(level, opts, spells, where)
  local f = tick(ns)
  local tag = ("%s L%d %s wand=%s pet=%s mana=%d"):format(SPEC, level, where, tostring(opts.wand), tostring(opts.pet), opts.mana)
  local shown = { f.name.text, f.why.text, f.status.text, nextText(f), f.dots.text, journeyNow(ns), missing(ns) }
  for _, s in ipairs(f.missing) do if s.shown and rawget(s, "spell") then shown[#shown + 1] = rawget(s, "spell") end end
  for _, t in ipairs(shown) do if type(t) ~= "string" then error(tag .. ": a shown value is a " .. type(t)) end end
  local all = table.concat(shown, " | ")
  for key in pairs(profile.spells) do
    if not spells[idOf[key]] and names(all, key, spells) then check(tag .. ": mentions " .. key .. " before it is learned", false, all) end
  end
  if not opts.pet and hasPet then
    check(tag .. ": no demon talk without one", not (f.why.text:find("demon") or nextText(f):find("demon")), f.why.text)
  end
  if not opts.wand then
    check(tag .. ": no Shoot without a wand", f.name.text ~= "Shoot" and not nextText(f):find("Shoot"), f.name.text)
  end
  local gear = {}
  for _, line in ipairs(ns.C.lastJourney and ns.C.lastJourney.lines or {}) do
    if GEAR[line.what] or line.text:find("^Repair here") then gear[#gear + 1] = line.text end
  end
  check(tag .. ": one line about gear at most", #gear <= 1, table.concat(gear, " | "))
  gearSaid = gearSaid or #gear > 0
  if level == 60 then check(tag .. ": nothing speaks of XP or leveling at 60", not journey(ns):find("XP", 1, true) and not journey(ns):find("leveling", 1, true), journey(ns)) end
  check(tag .. ": no error", ns.C.lastError == nil, ns.C.lastError)
  if ringNamed then
    ringNamed[f.name.text] = true
    for _, u in ipairs(f.upcoming) do if u.shown and rawget(u, "title") then ringNamed[rawget(u, "title")] = true end end
    for _, m in ipairs(f.missing) do if m.shown and rawget(m, "spell") then ringNamed[rawget(m, "spell")] = true end end
  end
  return f
end

-- The bars at every level: what you know sits side by side from button 1, and
-- the fixed-buttons setting shows the same entries in the same order, each on its own button.
local function barLayout(level, spells)
  local s = ns.C.lastState
  local has = { macro = function() return true end, book = function() return nil end, item = function() return nil end }
  for form in pairs(profile.bars and profile.bars.forms or {}) do
    local bar = ns.Engine.bars(profile, setmetatable({ barForm = form }, { __index = s }), has).fight
    for _, e in ipairs(bar) do check(("%s L%d the bar of %s: only spells you know"):format(SPEC, level, form), not e.spell or spells[e.spell] ~= nil, e.label) end
  end
  local packed, fixed = ns.Engine.bars(profile, s, has), ns.Engine.bars(profile, s, has, true)
  for _, group in ipairs(ns.Engine.BAR_GROUPS) do
    local tag = ("%s L%d %s bar"):format(SPEC, level, group)
    local gapless, same, rising, known = #packed[group] <= 12, #packed[group] == #fixed[group], true, true
    for i, e in ipairs(packed[group]) do
      if e.index ~= i then gapless = false end
      local other = fixed[group][i]
      if not other or other.label ~= e.label then same = false end
      if other and (not other.index or other.index < i or (i > 1 and other.index <= (fixed[group][i - 1].index or 0))) then rising = false end
      if e.spell and not spells[e.spell] then known = false end
    end
    check(tag .. ": no gaps", gapless)
    check(tag .. ": fixed buttons hold the same entries in the same order", same and rising)
    check(tag .. ": only spells you know", known)
  end
end

-- The macros the player gets: no modifier clause (a key bound with Shift would
-- always cast it), and a CC Pull that is one fixed press, whatever the mana or group.
local pullBody
local function macroRules(level, opts, variant)
  local s = ns.C.lastState
  local tag = ("%s L%d wand=%s pet=%s mana=%d %s"):format(SPEC, level, tostring(opts.wand), tostring(opts.pet), opts.mana, variant)
  local pull
  check(tag .. ": five macros at most", #ns.Engine.macros(profile, s) <= 5, #ns.Engine.macros(profile, s))
  for _, m in ipairs(ns.Engine.macros(profile, s)) do   -- one that is too long for the game is not among them
    check(tag .. ": " .. m.name .. " says what it does and why it is a macro", m.about ~= "" and m.why ~= "")
    check(tag .. ": " .. m.name .. " has no modifier clause", not m.body:find("[mod", 1, true) and not m.body:find("[nomod", 1, true), m.body)
    if m.name == "CC Pull" then pull = m.body end
  end
  if pull then check(tag .. ": CC Pull is no cast sequence", not pull:find("/castsequence", 1, true), pull) end
  if variant == "solo" and opts.mana == 300 then SlashCmdList.CLASSCOACH("macros") end
  local key = ("%d %s %s"):format(level, tostring(opts.wand), tostring(opts.pet))
  if pullBody[key] == nil then pullBody[key] = pull or false
  else check(tag .. ": CC Pull is the same at full mana, low mana and in a group", pullBody[key] == (pull or false), tostring(pull) .. " / " .. tostring(pullBody[key])) end
end

-- What the ring names must be somewhere you can press it: on the bar plan, or cast by
-- a macro on it (by the same rule that lends that macro's key).
local RING_ALLOW = {
  Melee = "auto attack: no spell, the coach shows it as walking in and swinging",
  Ready = "the ring's idle word, not a spell",
}
-- noMacros: the automatic bar fill makes no macro, so every ring spell needs a plain entry too
local function ringOnBars(level, opts, noMacros)
  local s = ns.C.lastState
  local tag = ("%s L%d wand=%s pet=%s mana=%d%s"):format(SPEC, level, tostring(opts.wand), tostring(opts.pet), opts.mana, noMacros and " no macros" or "")
  local bodies = {}
  for _, m in ipairs(noMacros and {} or ns.Engine.macros(profile, s)) do bodies[m.name] = m.body end
  local byName = {}
  for _, sp in pairs(s.spells) do if type(sp) == "table" and sp.name then byName[sp.name] = sp.id end end
  local has = { macro = function(name) return bodies[name] ~= nil end, item = function() return nil end,
    book = function(name) return byName[name] end }
  local covered = {}
  local function cover(state)
    for _, list in pairs(ns.Engine.bars(profile, state, has)) do
      for _, e in ipairs(list) do
        if e.index then
          if e.spell then covered[e.label] = true end
          if e.macro then for name in pairs(ns.Engine.macroCasts(bodies[e.macro])) do covered[name] = true end end
        end
      end
    end
  end
  cover(s)
  for form in pairs(profile.bars and profile.bars.forms or {}) do cover(setmetatable({ barForm = form }, { __index = s })) end
  for form, keys in pairs(profile.forms) do   -- these sit on the game's own stance bar
    for _, key in ipairs(form ~= "stealth" and keys or {}) do if s.spells[key] then covered[s.spells[key].name] = true end end
  end
  -- and what it can name with a hurt friend targeted: on little mana that is the cheapest heal, not the best
  local hurt = setmetatable({ inCombat = true, inGroup = true }, { __index = s })
  for _, entry in ipairs(profile.support) do if not entry.when or entry.when(hurt) then ringNamed[entry.spell] = true end end
  for name in pairs(ringNamed) do
    if name ~= "" and not RING_ALLOW[name] and byName[name] then
      check(tag .. ": the ring names " .. name .. ", and it has a button on the coach's bars", covered[name] == true, name)
    end
  end
end

-- The page "How you fight" teaches: every spell on it is one the ring can ask for at this level, and has a button.
local function lessonsHold(level)
  -- with the talents this build has at this level, as the game tells them: lessons differ by them
  local byName = {}
  for i, t in ipairs(order) do
    if i + 9 > level then break end
    local key = ns.API.talentKey(t.name)
    byName[key] = { name = t.name, rank = (byName[key] and byName[key].rank or 0) + 1 }
  end
  local s = setmetatable({ talents = { byName = byName } }, { __index = ns.C.lastState })
  local has = { macro = function() return false end, item = function() return nil end, book = function() return nil end }
  local place = {}
  local function put(state) for _, list in pairs(ns.Engine.bars(profile, state, has)) do for _, e in ipairs(list) do if e.index and e.spell then place[e.label] = true end end end end
  put(s)
  put(setmetatable({ barForm = "none" }, { __index = s }))   -- the main bar without a form
  for form in pairs(profile.bars and profile.bars.forms or {}) do put(setmetatable({ barForm = form }, { __index = s })) end
  for form, keys in pairs(profile.forms) do for _, key in ipairs(form ~= "stealth" and keys or {}) do if s.spells[key] then place[s.spells[key].name] = true end end end
  if os.getenv("SWEEP_PRINT") == "yes" and level % 20 == 0 then
    for _, l in ipairs(ns.Engine.heals(profile, s)) do print_real(("LESSON %s/%s L%d On a friend | %s | %s"):format(CLASS, SPEC, level, l.label, l.why)) end
  end
  for name, list in pairs({ ["To begin"] = profile.opener, ["In the fight"] = profile.priority }) do
    local lessons = ns.Engine.lessons(profile, s, list)
    for _, l in ipairs(lessons) do check(("%s L%d, %s: %s has a button"):format(SPEC, level, name, l.key), place[l.label] == true) end
    -- nothing rare is forgotten: ten times as many moments find no more
    if level % 20 == 0 then
      local have, more = {}, ns.Engine.lessons(profile, s, list, 12000)
      for _, l in ipairs(lessons) do have[l.key] = true end
      for _, l in ipairs(more) do check(("%s L%d, %s: %s is not forgotten"):format(SPEC, level, name, l.key), have[l.key] == true) end
      if os.getenv("SWEEP_PRINT") == "yes" then for _, l in ipairs(lessons) do print_real(("LESSON %s/%s L%d %s | %s | %s"):format(CLASS, SPEC, level, name, l.label, l.why)) end end
    end
  end
end

-- The choices at this level: something you know, and an answer for every friend there is.
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local function choicesHold(level)
  local s = ns.C.lastState
  local card = table.concat(ns.Engine.groupCard(profile, s, ns.JourneyData.jobs).lines, " ")
  for key in pairs(profile.spells) do
    if card:find(key, 1, true) and not s:known(key) then check(("%s L%d: the card of your job names %s before it is learned"):format(SPEC, level, key), false, card) end
  end
  for _, family in ipairs(ns.Engine.choices(profile, s)) do
    local tag = ("%s L%d choice %s"):format(SPEC, level, family.id)
    check(tag .. ": picks a spell you know, and says why", (family.pick == nil or s:known(family.pick)) and type(family.why) == "string" and family.why ~= "", tostring(family.pick))
  end
  for _, choice in ipairs(profile.choices) do
    local of = {}
    for _, key in ipairs(choice.of) do of[key] = true end
    for _, class in ipairs(choice.friend and CLASSES or {}) do
      for _, role in ipairs({ "tank", "heal", "damage", false }) do
        local key, why = choice.friend(s, { class = class, role = role or nil, level = level, isPlayer = true, taken = {} })
        check(("%s L%d choice %s: for a %s (%s)"):format(SPEC, level, choice.id, class, tostring(role)), key == nil or of[key] and type(why) == "string", tostring(key))
      end
    end
  end
end

-- One level, in every mix of wand, demon and mana.
local taught = {}
local function play(level)
  for _, wand in ipairs(hasWand and { false, true } or { false }) do
    for _, pet in ipairs(hasPet and { false, true } or { false }) do
      for _, mana in ipairs({ 300, 120, 30 }) do
        local opts = { wand = wand and level >= 5, pet = pet, mana = mana }
        local spells = setup(level, opts)
        ringNamed = {}
        local f = look(level, opts, spells, "idle")
        if mana == 300 then barLayout(level, spells); choicesHold(level) end
        macroRules(level, opts, "solo")
        if mana == 300 then
          M.P.group = true; tick(ns)
          macroRules(level, opts, "in a group")
          M.P.group = nil; tick(ns)
        end
        check(("%s L%d: a pull plan is shown"):format(SPEC, level), ns.C.lastView.planning == true and f.name.text ~= "" and f.name.text ~= "Ready", f.name.text)
        target({ name = "Boar", level = level, hostile = true, guid = ("Creature-%d-%s-%s-%d"):format(level, tostring(wand), tostring(pet), mana) })
        f = look(level, opts, spells, "pull")
        if mana == 300 then
          check(("%s L%d: pulls with a spell, not melee"):format(SPEC, level), f.name.text ~= "Melee" or walksIn(level), f.name.text)
        end
        local line = { f.name.text }
        M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
        local reachedFiller = false
        for _ = 1, 5 do
          local id
          for key in pairs(profile.spells) do if key == f.name.text then id = idOf[key] end end
          if id then cast(id); world:pressed(f.name.text) end
          M.advance(1.5); world:wait(1.5, true)
          f = look(level, opts, spells, "fight")
          line[#line + 1] = f.name.text
          if f.name.text == "Melee" or f.name.text == "Shoot" then reachedFiller = true break end
          if not id then break end
        end
        M.P.target.dead = true   -- a kill, so the coach learns how long yours take
        M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
        target(nil)
        if mana == 300 and wand == hasWand and pet == hasPet and not taught[level] and level % 2 == 0 then taught[level] = true; lessonsHold(level) end
        ringOnBars(level, opts)
        ringOnBars(level, opts, true)
        ringNamed = nil
        if mana == 300 then samples[#samples + 1] = ("L%-2d wand=%-5s pet=%-5s  %s"):format(level, tostring(opts.wand), tostring(pet), table.concat(line, " > ")) end
      end
    end
  end
end

local builds, leveling = profile.builds[1] and profile.builds or { {} }, 1
for i, build in ipairs(builds) do
  learn, pullBody = levelsOf(build), {}
  -- every level of the build players follow while leveling; of the others only the end matters
  for level = i == leveling and 1 or 40, 60, i == leveling and 1 or 10 do play(level) end
end
check("the lines about gear were there to count", gearSaid)
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
if os.getenv("SWEEP_PRINT") == "yes" then
  local last = {}
  for _, l in ipairs(samples) do
    local variant, body = l:sub(5, 26), l:sub(27)
    if last[variant] ~= body then print_real(SPEC .. " " .. l) end
    last[variant] = body
  end
end
