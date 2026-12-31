-- "Which one now": families of which only one can be on, such as a Paladin's Blessings. Which one is
-- best at this moment, whether it is on, and what a friend of yours lacks. "No Blessing" alone left a
-- beginner with the question which, and any Blessing silenced it.
-- Part of the engine: the same rules as Core/Engine.lua. What a class says is in its `choices`.
local _, ns = ...
local Engine = ns.Engine
local text = Engine.text

local function nameOf(s, key)
  local sp, meta = s.spells[key], s.meta and s.meta[key]
  return sp and sp.name or meta and meta.name or key
end
function Engine.iconOf(s, key)
  local sp, meta = s.spells[key], s.meta and s.meta[key]
  return sp and sp.icon or meta and meta.ids and s.check.texture and s.check.texture(meta.ids[1]) or nil
end

-- The best one now, and why. One you have not learned yet is no advice: then the first row you know.
-- false: the profile says that none is right now. nil: you know none of them.
local function best(choice, s)
  local fine, key, why = pcall(choice.pick, s)
  if fine and key and s:known(key) then return key, why end
  for _, row in ipairs(choice.rows) do
    if s:known(row[1]) then
      if fine and key == false then return false, why end
      return row[1], text(row[2], s)
    end
  end
end

-- What is on you, for each way a family can be seen: the key of yours, or nil. Second answer: the
-- game does not say. Third: the ones somebody else gave you.
local function findKey(choice, s, matches)
  for _, key in ipairs(choice.of) do if s.meta[key] and matches(s.meta[key], key) then return key end end
end
local function onWeapon(on, imbue)
  return function(choice)
    if on == false then return nil, false end
    for _, key in ipairs(choice.of) do if key == imbue then return key, false end end
    return nil, true   -- something is on it, or nobody knows
  end
end
local SEEN = {
  buff = function(choice, s, pick)
    local mine, unknown, others = nil, false, {}
    for _, key in ipairs(choice.of) do
      local on = s:buff(key)
      if on == nil then unknown = true
      elseif on and s:taken(key) then others[key] = true
      elseif on and mine ~= pick then mine = key end
    end
    return mine, unknown and not mine, others
  end,
  weapon = function(choice, s) return onWeapon(s.mainHandBuff, s.mainHandImbue)(choice) end,
  offhand = function(choice, s) return onWeapon(s.offHandBuff, s.offHandImbue)(choice) end,
  form = function(choice, s)
    return findKey(choice, s, function(meta) return meta.isForm ~= nil and meta.isForm == s.form end), s.form == nil
  end,
  pet = function(choice, s)
    if s.hasPet == false then return nil, false end
    local key = findKey(choice, s, function(meta) return meta.summons ~= nil and meta.summons == s.demon end)
    return key, key == nil
  end,
  info = function() return nil, true end,   -- only explained
}

local function listOf(v, s)
  if type(v) == "function" then
    local fine, result = pcall(v, s)
    v = fine and result or nil
  end
  local set = {}
  for _, key in ipairs(type(v) == "table" and v or { v }) do set[key] = true end
  return set
end

-- Every family of the profile of which you know at least one, in its order:
--   { id, name, kind, now = the key that is on, pick = the key to use now (nil: none, and why), why,
--     ok = true / false / nil (the game does not say, or the family is only explained),
--     rows = { { key, name, icon, text, known, now, picked } }, note }
function Engine.choices(profile, s)
  local list = {}
  for _, choice in ipairs(profile.choices) do
    local kind = SEEN[choice.kind] and choice.kind or "buff"
    local pick, why = best(choice, s)
    if pick ~= nil then
      local now, unknown, others = SEEN[kind](choice, s, pick)
      if others and others[pick] then now = pick end
      local ok
      if not unknown then ok = not pick or now ~= nil and (now == pick or listOf(choice.also, s)[now] == true) end
      local note = text(choice.note, s)
      -- the page says why in the row of the one to use: without one it stands under the family
      if not pick then note = why and note and why .. " " .. note or why or note end
      local family = { id = choice.id, name = choice.name, kind = kind, now = now, pick = pick or nil, why = why, ok = ok, rows = {}, note = note }
      for i, row in ipairs(choice.rows) do
        local key = row[1]
        family.rows[i] = { key = key, name = nameOf(s, key), icon = Engine.iconOf(s, key), text = text(row[2], s), known = s:known(key),
          now = key == now, picked = key == pick }
      end
      list[#list + 1] = family
    end
  end
  return list
end

---------------------------------------------------------------------------
-- Friends
---------------------------------------------------------------------------

-- The one to give this player (s.friend, or one of s.party), and why; nil when he has one of
-- yours already, or there is nothing to give.
local function gift(choice, s, who)
  if type(choice.friend) ~= "function" or not who.has then return nil end
  local taken = {}
  for key, meta in pairs(s.meta) do
    if who.has[nameOf(s, key)] == "other" or who.has[meta.name] == "other" then taken[key] = true end
  end
  for _, key in ipairs(choice.of) do if who.has[nameOf(s, key)] == "you" then return nil end end
  local fine, key, why = pcall(choice.friend, s, { class = who.class, role = who.role, level = who.level, isPlayer = true, taken = taken })
  if fine and s:known(key) and not taken[key] then return key, why end
end

-- The step for the friend you target: the first family of which he has none from you.
function Engine.friendStep(profile, s)
  for _, choice in ipairs(profile.choices) do
    local key, why = gift(choice, s, s.friend)
    local step = key and Engine.pick({ { spell = key, why = why } }, s)
    if step then return step end
  end
end

---------------------------------------------------------------------------
-- Before a pull
---------------------------------------------------------------------------

local function item(s, key, label, hint)
  local name = nameOf(s, key)
  return { text = label, hint = hint, icon = Engine.iconOf(s, key), spell = name, keybind = s.keys and s.keys[name] or nil }
end

-- For Engine.checklist: what is missing, and what could be better. The second list is `soft`: good
-- to know, you can pull without it.
function Engine.choiceItems(profile, s)
  local missing, better = {}, {}
  for _, f in ipairs(Engine.choices(profile, s)) do
    if f.ok == false and not f.now then
      missing[#missing + 1] = item(s, f.pick, "No " .. f.name, f.why)
    elseif f.ok == false then
      local pick = nameOf(s, f.pick)
      local out = item(s, f.pick, "Better: " .. pick, ("%s is on. Now better: %s.%s"):format(nameOf(s, f.now), pick, f.why and " " .. f.why or ""))
      out.kind, out.soft = "info", true
      better[#better + 1] = out
    end
  end
  for _, choice in ipairs(profile.choices) do
    local without, key = 0, nil
    for _, who in ipairs(s.party or {}) do
      local gives = gift(choice, s, who)
      if gives then without, key = without + 1, key or gives end
    end
    if without > 0 then
      better[#better + 1] = { kind = "info", soft = true, group = true, icon = Engine.iconOf(s, key), text = ("Group: %d without %s"):format(without, choice.name),
        hint = without == 1 and ("1 in your group has no %s: target that player, the ring says which."):format(choice.name)
          or ("%d in your group have no %s: target them, the ring says which."):format(without, choice.name) }
    end
  end
  return missing, better
end
