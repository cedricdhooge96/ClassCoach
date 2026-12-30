-- What the fake game plays around a profile that fights with rage or energy, in forms, from stealth.
-- Used by the sweep and the recorder (tests/snapshot.lua). The game's own numbers are not in
-- Data/Spells.lua, so every strike costs the same here; the rest is what the profile says a spell needs.
local M = ...

local BAR = { battle = 1, defensive = 2, berserker = 3, cat = 1, bear = 3 }   -- each form's own main bar
local FIGHTS_WITH = { cat = 3, bear = 1 }
local KIND = { rage = 1, energy = 3 }
local COST = { [1] = 10, [3] = 40 }
local MANA = { DRUID = true, PALADIN = true, HUNTER = true, SHAMAN = true, PRIEST = true, MAGE = true, WARLOCK = true }

local World = {}
World.__index = World

function World.new(profile)
  local self = setmetatable({ profile = profile, forms = {} }, World)
  for form in pairs(profile.forms or {}) do if form ~= "stealth" then self.forms[#self.forms + 1] = form end end
  table.sort(self.forms)
  return self
end

-- More fields of M.player for this class.
function World:player(o)
  o.powerType = MANA[o.class] and 0 or KIND[self.profile.power] or 0
  o.manaToo = MANA[o.class]
  o.power = { [1] = 0, [3] = 100 }
  return o
end
-- The forms the character knows (`knows`: function(key)), on the game's stance bar.
function World:enter(knows, idOf)
  local list = {}
  self.at = {}
  for _, form in ipairs(self.forms) do
    for _, key in ipairs(self.profile.forms[form]) do
      if not self.at[form] and knows(key) then
        list[#list + 1] = { id = idOf(key), bar = BAR[form], power = FIGHTS_WITH[form] }
        self.at[form] = #list
      end
    end
  end
  M.forms(list)
  if self.profile.power == "rage" and self.at.battle then M.shape(self.at.battle) end   -- a Warrior is always in one
end
-- What a spell needs, for M.P.spells.
function World:needs(key)
  local meta = self.profile.spells[key] or {}
  local needs, forms = {}, type(meta.form) == "table" and meta.form or { meta.form }
  local kind = KIND[self.profile.power]
  for _, form in ipairs(forms) do kind = FIGHTS_WITH[form] or kind end
  if kind == 1 and (meta.melee or meta.mark or meta.debuff) or kind == 3 and (meta.builds or meta.spends or meta.melee) then
    needs[kind == 1 and "rage" or "energy"] = COST[kind]
  end
  needs.stealth, needs.points = meta.stealth, meta.spends
  return needs
end
-- The forms are numbered only once the character is there.
function World:bind(spells, idOf)
  for key, meta in pairs(self.profile.spells) do
    local spell = spells[idOf(key)]
    if spell and meta.form then
      spell.form = {}
      for _, form in ipairs(type(meta.form) == "table" and meta.form or { meta.form }) do
        if form == "none" then spell.form = nil break end
        spell.form[#spell.form + 1] = self.at[form]
      end
    end
  end
end
-- A spell went off.
function World:pressed(key)
  local meta, needs = self.profile.spells[key], self:needs(key)
  if not meta then return end
  local P = M.P
  local kind = needs.rage and 1 or needs.energy and 3
  if kind then P.power[kind] = math.max(0, (P.power[kind] or 0) - COST[kind]) end
  if P.target then P.target.points = meta.spends and 0 or math.min(5, (P.target.points or 0) + (type(meta.builds) == "function" and 1 or meta.builds or 0)) end
  if meta.isForm == "stealth" then M.stealth(true, 1)
  elseif meta.isForm and self.at[meta.isForm] then M.shape(self.at[meta.isForm])
  elseif P.stealthed and (meta.harm or meta.debuff or meta.builds) then M.stealth(false); if P.form then M.shape(P.form) end end
end
-- Seconds of a fight went by: energy comes back, your swings bring rage.
function World:wait(seconds, fighting)
  local power = M.P.power
  power[3] = math.min(100, (power[3] or 0) + 10 * seconds)
  power[1] = fighting and math.min(100, (power[1] or 0) + 6 * seconds) or 0
end

return World
