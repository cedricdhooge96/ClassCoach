-- The list of class profiles and the rule for picking one.
--
-- A profile is a plain table that describes one class + spec: its spells,
-- what to check before a fight, what to press, and how to coach. The engine
-- knows nothing about any class; everything class-specific lives in
-- Profiles/<Class>.lua. See docs/EXTENDING.md for the full format.
local _, ns = ...

local Profiles = { list = {} }
ns.Profiles = Profiles

-- A broken profile is left out and noted (see /coach errors). It must never
-- stop the addon, or the game, from loading.
Profiles.problems = {}
local function note(p, msg)
  local who = tostring(type(p) == "table" and p.class) .. " " .. tostring(type(p) == "table" and p.spec)
  Profiles.problems[#Profiles.problems + 1] = "profile " .. who .. ": " .. msg
end
local function fail(p, msg)
  note(p, msg)
  return nil
end

-- A cooldown needs its seconds: during the global cooldown the game cannot say which spell is
-- really busy, and the ring asked for Penance after every wand shot. They come from the client's
-- data; the profile's own seconds win (a talent that shortens it).
local GLOBAL = 1.5
local function cooldown(p, key, data, known)
  local seconds = known and known.cooldown
  if not data.cdTime and seconds and seconds > GLOBAL then data.cdTime = seconds end
  if data.cdTime then data.cd = data.cd or true
  elseif data.cd then note(p, "spell " .. key .. " has cd but no cdTime, and Data/Spells.lua does not know its seconds") end
end

-- Called from each Profiles/<Class>.lua file.
function ns.RegisterProfile(p)
  if type(p) ~= "table" then return fail(p, "must be a table") end
  if type(p.class) ~= "string" then return fail(p, "needs class (e.g. \"SHAMAN\", or \"ANY\")") end
  if type(p.spec) ~= "string" then return fail(p, "needs spec (e.g. \"Enhancement\")") end
  if type(p.spells) ~= "table" then p.spells = {} end
  if p.smart ~= nil and type(p.smart) ~= "table" then return fail(p, "smart must be a table") end
  local forever = ns.SpellData and ns.SpellData[p.class] or {}
  for key, data in pairs(p.spells) do
    if type(data) ~= "table" then return fail(p, "spell " .. tostring(key) .. " must be a table") end
    data.name = data.name or key
    data.ids = data.ids or (forever[key] and forever[key].ids)   -- a profile's own ids win: a spell the table lacks
    cooldown(p, key, data, forever[key])
  end
  for _, listName in ipairs({ "priority", "opener", "filler" }) do
    if p[listName] ~= nil and type(p[listName]) ~= "table" then return fail(p, listName .. " must be a list") end
    for i, entry in ipairs(p[listName] or {}) do
      if type(entry) ~= "table" then return fail(p, listName .. " entry " .. i .. " must be a table") end
      if listName == "priority" and not entry.spell then return fail(p, "priority entry " .. i .. " needs spell") end
      if entry.spell and not p.spells[entry.spell] then
        return fail(p, listName .. " entry " .. i .. " uses unknown spell " .. tostring(entry.spell))
      end
    end
  end
  p.priority = p.priority or {}
  -- Your race's damage cooldown (Data/Racials.lua), for every profile: first on
  -- tough fights, with your other big cooldowns. Only the race that has it ever
  -- knows it. Only for the fight in front of you, never in a plan (target key
  -- "plan"): so never in the CC Pull macro or the smart key, where a fixed
  -- /castsequence would stop on its cooldown. A profile that lists the spell
  -- itself keeps its own rules; profiles sharing one spells table each get the entry.
  local fight = ns.Racials and ns.Racials.fight or {}
  if #fight > 0 then
    p.smart = p.smart or {}
    p.smart.skip = p.smart.skip or {}
    for i = #fight, 1, -1 do
      local name = fight[i]
      if not p.spells[name] then
        p.spells[name] = { name = name, self = true, cd = true, racial = true,
          cdTime = ns.RacialCooldowns and ns.RacialCooldowns[name] or 120 }
      end
      if p.spells[name].racial then
        p.smart.skip[name] = true
        table.insert(p.priority, 1, { spell = name,
          when = function(s)
            return s.target ~= nil and s.target.key ~= "plan" and (s.inGroup or s.target.elite == true)
          end,
          why = "A tough fight: " .. name .. " now, your race's ability. Use it with your other big cooldowns." })
      end
    end
  end
  p.opener = p.opener or {}
  p.checklist = p.checklist or {}
  p.tips = p.tips or {}
  p.advice = p.advice or {}
  p.trainer = p.trainer or {}
  p.talents = p.talents or {}
  p.mana = p.mana or {}
  p.mana.low = p.mana.low or 25
  p.mana.medium = p.mana.medium or 55
  Profiles.list[#Profiles.list + 1] = p
  return p
end

function Profiles.forClass(class)
  local out = {}
  for _, p in ipairs(Profiles.list) do
    if p.class == class then out[#out + 1] = p end
  end
  return out
end

local function generic()
  for _, p in ipairs(Profiles.list) do
    if p.class == "ANY" then return p end
  end
end

-- override: a spec name the player picked with /coach spec, or nil for automatic.
-- outside: function(profile) -> how many of your talent points lie outside its builds; nil while
-- the game does not show your talents. (Forever has one tree per class: points per tree say nothing.)
-- current: the spec in use. It stays on a tie, so a leveling build two specs share changes nothing.
function Profiles.choose(class, override, outside, current)
  local mine = Profiles.forClass(class)
  if #mine == 0 then return generic(), "generic" end
  if override then
    for _, p in ipairs(mine) do
      if type(override) == "string" and p.spec:lower() == override:lower() then return p, "chosen" end
    end
  end
  local best, fewest
  for _, p in ipairs(mine) do
    local n = outside and outside(p) or 0
    local wins = p.spec == current or p.default and best and best.spec ~= current
    if not best or n < fewest or n == fewest and wins then best, fewest = p, n end
  end
  return best, outside and "talents" or "default"
end
