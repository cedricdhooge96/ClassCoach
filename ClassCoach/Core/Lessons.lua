-- The same engine: what the page "How you fight" teaches (UI/Learn.lua). Nothing here calls the game.
--
-- Up to 1.8 the page showed every entry of a profile whose spell you know. But a profile also holds what you do before
-- you learn something better, and what another weapon or form would do: a Frost Mage of 25 read that Fireball starts a
-- fight, and a cat of 60 that Wrath is its main attack. Those conditions are functions, so nobody can read from outside
-- when they are true. So the ring's own choice (Engine.pick) is asked in many moments, and only what gets a turn is taught.
local _, ns = ...

local Engine = ns.Engine

local MOMENTS = 4000   -- the rarest spell of all profiles needs fewer; tests/engine/sweep.lua compares with more

-- Numbers of our own, the same every time: with the game's the page could change while you read it.
local function dice(seed)
  return function(n)
    seed = (seed * 16807) % 2147483647
    return seed % n + 1
  end
end

local LEVELS, KINDS = { "low", "medium", "high" }, { "Beast", "Undead", "Demon", "Humanoid", "Giant", "Dragonkin" }

-- One moment that can happen to this character: what he knows, wears and has as talents is real, the rest is drawn.
local function moment(profile, real, fighting, roll, star)
  local answers = {}
  local function either() return roll(2) == 1 end
  -- How much asks for a press at once: little, some or much. With one chance for every moment the end of a long list hardly ever got
  -- its turn, because something above it was always ready.
  local much = roll(3) * 2 - 1
  -- `star`: the spell this moment is made for is ready, lit and not on the enemy yet. By chance alone the rarest of a long list was missed.
  local function asks(key) return key ~= nil and key == star or roll(6) <= much end
  local function draw(name, one)
    return function(_, key)
      local id = name .. tostring(key)
      if answers[id] == nil then answers[id] = one(key) end
      return answers[id]
    end
  end
  local function left(key) return asks(key) and 0 or roll(40) end
  local inGroup, boss = either(), roll(5) == 1   -- more bosses than you meet: what you press on one only is as true a lesson
  local elite = boss or roll(4) == 1
  local pull = { exists = true, hostile = true, dead = false, key = "moment", level = boss and -1 or real.level + roll(5) - 3, elite = elite,
    kind = KINDS[roll(#KINDS)], fighting = fighting }
  local form = roll(#real.lessonForms + 1)
  local s = {
    inCombat = fighting, inGroup = inGroup, group = inGroup and { classes = {}, whole = true } or nil, groupTank = inGroup, place = inGroup and "party" or "none",
    target = pull, tanking = either(), onYouFor = roll(5), inMelee = either(), fighting = fighting and roll(5) or 0, targetCasting = false,
    fightTime = fighting and (either() and roll(8) or roll(60)) or 0, killTime = roll(4) > 1 and roll(40) or nil,
    manaLevel = LEVELS[roll(3)], manaPct = roll(100), power = roll(100), maxPower = 100, healthPct = roll(100), planned = false,
    -- "none", not nil: nil would be answered by the form you wear now, and the spell that brings it would never be taught. Who fights with
    -- rage always stands in a stance.
    form = real.lessonForms[form] or profile.power ~= "rage" and "none" or nil, stealthed = real.lessonForms[form] == "stealth" or not real.lessonForms[form] and real.canHide and either() or false,
    lastFight = either() and { duration = 20, startPct = 90, endPct = roll(100) } or nil, atVendor = false, itemCount = function() return 1 end,
    enemies = draw("enemies", function() return either() and 1 or roll(5) end), comboPoints = draw("points", function() return roll(3) == 1 and 5 or roll(6) - 1 end),
    timeOnTarget = draw("on", function() return roll(30) end), stacks = draw("stacks", function() return roll(6) - 1 end),
    buffLeft = draw("buff", left), debuffLeft = draw("debuff", left), hotLeft = draw("hot", left), totemUp = draw("totem", either), taken = draw("taken", either),
    lit = draw("lit", asks), instant = draw("instant", asks), queued = draw("queued", function() return false end), powerAtLeast = draw("power", either), inRange = draw("range", either),
    groupHas = draw("class", either), immune = function() return false end, justMissed = function() end,
    sinceCast = draw("since", function(key)
      if key ~= star and much == 1 then return roll(12) end   -- a calm moment: you just did the rest
      return either() and math.huge or roll(60)
    end), castsOnTarget = draw("casts", function() return roll(6) - 1 end),
    swingsSince = draw("swings", function() return roll(6) - 1 end), cooldownLeft = draw("wait", left),
    -- only what the game itself can refuse gives way to the next spell: a cooldown, too little rage, an enemy that did not dodge
    ready = draw("ready", function(key) local m = profile.spells[key] or {}; return not (m.cd or m.cdTime) or asks(key) end),
    usable = draw("usable", function(key)
      local sp, m = real.spells[key], profile.spells[key] or {}
      if not fighting and profile.power == "energy" and not m.proc then return true end   -- it is full before a fight; rage is not
      return not (m.proc or m.stealth or sp and sp.power) or asks(key)
    end),
    check = setmetatable({ usable = function() return true, false end, repeating = function() return false end }, { __index = real.check }),
  }
  function s:debuffUp(key) return self:debuffLeft(key) > 0 end
  function s:buff(key) return self:buffLeft(key) > 0 end
  return setmetatable(s, { __index = real })
end

-- When a form or stance is the right one: the profile's own words (the rows of its choice).
local function formWhy(profile, key)
  for _, choice in ipairs(profile.choices or {}) do
    for _, row in ipairs(choice.rows or {}) do if row[1] == key then return row[2] end end
  end
  return "Change first: the next one needs it."
end

-- Your spells in the order the coach looks at them, each once, with its everyday why: { { key, label, icon, why, turns } }. list: a profile's
-- opener or priority. moments: only for the tests.
function Engine.lessons(profile, s, list, moments)
  list = list or {}
  local real = setmetatable({ lessonForms = {}, canHide = false }, { __index = s })
  -- The page is read while riding and right after the login too, when the pet is away: it fights beside its Hunter all the same.
  if s:known("Call Pet") and (s:talent("Lone Wolf") or 0) == 0 then real.hasPet, real.pet = true, { out = true } end
  for name, keys in pairs(s.forms or {}) do
    if name == "none" then real.lessonForms[#real.lessonForms + 1] = name end
    for _, key in ipairs(keys) do
      if s:known(key) then
        real.lessonForms[#real.lessonForms + 1] = name
        if name == "stealth" then real.canHide = true end
        break
      end
    end
  end
  table.sort(real.lessonForms)   -- pairs has no order, and the page must not change by itself
  local roll, turns, forms = dice(7919), {}, {}
  moments = #list > 0 and (moments or MOMENTS) or 0
  local stars = list
  for i = 1, moments do
    if i == math.floor(moments / 2) then   -- the second half is for the spells that had no turn yet
      local waiting = {}
      for _, entry in ipairs(list) do if not turns[entry] and entry.spell and s:known(entry.spell) then waiting[#waiting + 1] = entry end end
      if #waiting == 0 then break end
      stars = waiting
    end
    local last
    local got = Engine.pick(list, moment(profile, real, list ~= profile.opener, roll, stars[i % #stars + 1].spell), function(entry) last = entry return true end)
    if got and last.spell then
      turns[last] = (turns[last] or 0) + 1
      if got.key ~= last.spell then forms[last] = got.key end
    end
  end
  -- One entry speaks for each spell, and gives it its place: the one that gets a turn most is the everyday use, the others are exceptions
  -- ("it is stuck in the ice"). One marked `rare` only speaks when no other does.
  local best = {}
  for at, entry in ipairs(list) do
    local gone = entry.talent and (s:talent(entry.talent) or 0) == 0   -- its proc cannot happen to you; unknown counts as no: better a line less than a wrong one
    if turns[entry] and not gone then
      local before = best[entry.spell]
      -- A `why` that only knows an answer in a fight is left out.
      local fine, why = pcall(Engine.text, entry.why, real)
      if fine and type(why) == "string" and why ~= "" and (not before or before.rare and not entry.rare
        or (before.rare == entry.rare) and turns[entry] > before.turns) then
        best[entry.spell] = { key = entry.spell, why = why, turns = turns[entry], rare = entry.rare, form = forms[entry], at = at }
      end
    end
  end
  local out = {}
  for _, l in pairs(best) do out[#out + 1] = l end
  table.sort(out, function(a, b) return a.at < b.at end)
  for i = #out, 1, -1 do
    -- The form it needs goes before the first spell that needs it: the ring asks for it as a step of its own.
    local form, first = out[i].form, out[i].form ~= nil and not best[out[i].form]
    for before = 1, i - 1 do if out[before].form == form then first = false end end
    if first then table.insert(out, i, { key = form, why = formWhy(profile, form), turns = 0 }) end
  end
  for _, l in ipairs(out) do l.label, l.icon = s.spells[l.key].name, s.spells[l.key].icon end
  return out
end

-- What a healer casts on a friend, each spell once. Not from drawn moments: those have an enemy as target.
function Engine.heals(profile, s)
  local out, seen = {}, {}
  for _, entry in ipairs(profile.role == "heal" and profile.support or {}) do
    local sp, meta = entry.spell and s.spells[entry.spell], profile.spells[entry.spell] or {}
    -- a totem or a shield of your own is in the list for the ring, but heals nobody
    if sp and not (meta.totem or meta.one == "shield") and not entry.rare and not seen[entry.spell] and s.level >= (entry.minLevel or 1) and s.level <= (entry.maxLevel or 60) then
      local why = Engine.text(entry.why, s)
      if type(why) == "string" and why ~= "" then
        seen[entry.spell] = true
        out[#out + 1] = { key = entry.spell, label = sp.name, icon = sp.icon, why = why }
      end
    end
  end
  return out
end
