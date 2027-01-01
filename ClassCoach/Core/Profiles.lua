-- The list of class profiles and the rule for picking one.
--
-- A profile is a plain table that describes one class + spec: its spells,
-- what to check before a fight, what to press, and how to coach. The engine
-- knows nothing about any class; everything class-specific lives in
-- Profiles/<Class>.lua. See docs/EXTENDING.md for the full format.
local _, ns = ...

local Profiles = { list = {} }
ns.Profiles = Profiles

-- A broken profile is left out and noted (see /coach debug). It must never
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

-- Every field a profile may use (docs/EXTENDING.md says what each means). A misspelled name gave a
-- profile without advice, and nothing said so.
local FIELDS = {}
for what, names in pairs({
  profile = "class spec default role power freeDamage restHint restFix conjure mana spells priority opener filler support "
    .. "checklist choices advice tips macros bars supplies milestones builds sources group closeUp",
  spell = "name ids learn taughtBy cd cdTime debuff mark worth stacks slot buff one hot shortens form isForm stealth builds spends proc queued "
    .. "channel channelWhy cast heal taunt interrupt melee bleed offGcd needsPet needsOne harm travel auto core self totem lasts summons restores racial",
  entry = "spell label icon why rare when mana power points enemies stealth form minLevel maxLevel rank talent again always stay precast",
  choice = "id name of kind pick also rows friend note",
  check = "buff weapon item slot pet check needs minLevel min fix label hint icon tip",
  bars = "fight group react prep bag forms",
  build = "name link points",
  source = "site url read updated for_",
  macro = "name about why body was",
  supply = "item items name needs minLevel when low from hint icon",
  milestone = "level text hint icon done",
}) do
  FIELDS[what] = {}
  for name in names:gmatch("%S+") do FIELDS[what][name] = true end
end
local function known(p, what, t, where)
  if type(t) ~= "table" then return end
  for name in pairs(t) do
    if not FIELDS[what][name] then note(p, ("%s: there is no field \"%s\""):format(where, tostring(name))) end
  end
end
Profiles.fields = FIELDS   -- for the test that docs/EXTENDING.md names them all
local LISTS = { priority = "entry", opener = "entry", filler = "entry", support = "entry", checklist = "check", choices = "choice", builds = "build",
  sources = "source", macros = "macro", supplies = "supply", milestones = "milestone" }
local ONE_OF = { role = { damage = true, tank = true, heal = true }, power = { mana = true, rage = true, energy = true } }
local KINDS = { buff = true, weapon = true, offhand = true, form = true, pet = true, info = true }

-- What the spell table says goes in where the profile leaves it out. A cooldown needs its seconds:
-- during the global cooldown the game cannot say which spell is really busy, and the ring asked for
-- Penance after every wand shot. A spell only some races get gets no level: "Not trained: Teleport:
-- Orgrimmar" would send a Gnome to a trainer who refuses.
local GLOBAL = 1.5
local function complete(p, key, data, from)
  data.name = data.name or key
  if not data.ids then data.ids, data.rankLevels = from.ids, from.rankLevels end   -- the levels belong to these ids only
  data.taughtBy = data.taughtBy or from.taughtBy
  if not (data.learn or data.taughtBy or from.talent or from.races) then data.learn = from.level end
  if not data.cdTime and from.cooldown and from.cooldown > GLOBAL then data.cdTime = from.cooldown end
  if data.cdTime then data.cd = data.cd or true
  elseif data.cd then note(p, "spell " .. key .. " has cd but no cdTime, and Data/Spells.lua does not know its seconds") end
  if data.buff or data.isForm then data.self = true end   -- on you: never booked on an enemy, and no reason to pull
end

-- What the trainer sells at each level, the spells of this profile first: { [level] = "A, B and 3 more" }.
-- Not a spell only some races get: the profile does not know yours.
local NAMED = 5
local function trainerLines(p, all)
  local at, lines = {}, {}
  for name, data in pairs(all) do
    if data.level and data.level > 1 and not (data.talent or data.taughtBy or data.races) then
      at[data.level] = at[data.level] or {}
      table.insert(at[data.level], name)
    end
  end
  for level, names in pairs(at) do
    table.sort(names, function(a, b)
      if (p.spells[a] == nil) ~= (p.spells[b] == nil) then return p.spells[a] ~= nil end
      return a < b
    end)
    local more = #names - NAMED
    lines[level] = table.concat(names, ", ", 1, math.min(#names, NAMED)) .. (more > 0 and (" and %d more"):format(more) or "")
  end
  return lines
end

-- The spells that bring each form, the best first: Dire Bear Form (40) before Bear Form (10).
local function formSpells(p)
  local forms = {}
  for key, data in pairs(p.spells) do
    if data.isForm then
      forms[data.isForm] = forms[data.isForm] or {}
      table.insert(forms[data.isForm], key)
    end
  end
  for _, keys in pairs(forms) do
    table.sort(keys, function(a, b)
      local x, y = p.spells[a].learn or 0, p.spells[b].learn or 0
      if x ~= y then return x > y end
      return a < b
    end)
  end
  return forms
end

-- "No mana potion" only for a profile that has a button for one (or no bars of its own).
local function potionButton(p)
  if type(p.bars) ~= "table" then return true end
  for _, group in ipairs({ "fight", "react", "prep" }) do
    for _, candidates in ipairs(p.bars[group] or {}) do
      for _, c in ipairs(type(candidates) == "table" and candidates or { candidates }) do
        if c == "item:manapotion" then return true end
      end
    end
  end
  return false
end

-- What stops an enemy's cast, the soonest back first.
local function interruptSpells(p)
  local keys = {}
  for key, data in pairs(p.spells) do if data.interrupt then keys[#keys + 1] = key end end
  local function seconds(key) return type(p.spells[key].cdTime) == "number" and p.spells[key].cdTime or 0 end
  table.sort(keys, function(a, b)
    if seconds(a) ~= seconds(b) then return seconds(a) < seconds(b) end
    return a < b
  end)
  return keys
end

-- What can go to a friend: with one targeted, a cast of these says nothing about your own buffs. A buff
-- in `support` is on yourself all the same: a healer who had his friend targeted was asked for his Water
-- Shield without end.
local function giftSpells(p)
  local gives = {}
  for _, choice in ipairs(p.choices) do
    for _, key in ipairs(choice.friend and choice.of or {}) do gives[key] = true end
  end
  for _, entry in ipairs(p.support) do
    local spell = p.spells[entry.spell]
    if not (spell.buff or spell.one) then gives[entry.spell] = true end
  end
  return gives
end

-- Names that must exist: a form nobody can take, a choice between spells the profile lacks.
local function checkNames(p)
  local function form(where, wanted)
    for _, name in ipairs(type(wanted) == "table" and wanted or { wanted }) do
      if name ~= "none" and not p.forms[name] then note(p, ("%s: no spell brings the form \"%s\" (isForm)"):format(where, tostring(name))) end
    end
  end
  for key, data in pairs(p.spells) do form("spell " .. key, data.form) end
  for _, list in ipairs({ "priority", "opener", "filler", "support" }) do
    for i, entry in ipairs(p[list]) do form(("%s entry %d"):format(list, i), entry.form) end
  end
  for name in pairs(type(p.bars) == "table" and p.bars.forms or {}) do form("bars.forms", name) end
  for _, c in ipairs(p.choices) do
    local where = "choice " .. tostring(c.id)
    if type(c.id) ~= "string" or type(c.name) ~= "string" or type(c.pick) ~= "function" then note(p, where .. ": needs id, name and pick") end
    if c.kind ~= nil and not KINDS[c.kind] then note(p, ("%s: there is no kind \"%s\""):format(where, tostring(c.kind))) end
    c.of, c.rows = type(c.of) == "table" and c.of or {}, type(c.rows) == "table" and c.rows or {}
    for _, key in ipairs(c.of) do if not p.spells[key] then note(p, ("%s: unknown spell %s"):format(where, tostring(key))) end end
    if #c.of == 0 or #c.rows == 0 then note(p, where .. ": needs of and rows") end
    for _, row in ipairs(c.rows) do if not p.spells[row[1]] then note(p, ("%s: unknown spell %s"):format(where, tostring(row[1]))) end end
  end
  for _, b in ipairs(p.builds) do
    if (b.link == nil) == (b.points == nil) then note(p, ("build %s: either link or points"):format(tostring(b.name))) end
  end
end

-- Called from each Profiles/<Class>.lua file.
function ns.RegisterProfile(p)
  if type(p) ~= "table" then return fail(p, "must be a table") end
  if type(p.class) ~= "string" then return fail(p, "needs class (e.g. \"SHAMAN\", or \"ANY\")") end
  if type(p.spec) ~= "string" then return fail(p, "needs spec (e.g. \"Enhancement\")") end
  if type(p.spells) ~= "table" then p.spells = {} end
  known(p, "profile", p, "the profile")
  known(p, "bars", p.bars, "bars")
  for field, allowed in pairs(ONE_OF) do
    if p[field] ~= nil and not allowed[p[field]] then note(p, ("%s cannot be \"%s\""):format(field, tostring(p[field]))) end
  end
  local forever = ns.SpellData and ns.SpellData[p.class] or {}
  for key, data in pairs(p.spells) do
    if type(data) ~= "table" then return fail(p, "spell " .. tostring(key) .. " must be a table") end
    known(p, "spell", data, "spell " .. tostring(key))
    complete(p, key, data, forever[key] or {})
  end
  for listName, what in pairs(LISTS) do
    if p[listName] ~= nil and type(p[listName]) ~= "table" then return fail(p, listName .. " must be a list") end
    for i, entry in ipairs(p[listName] or {}) do
      if type(entry) ~= "table" then return fail(p, listName .. " entry " .. i .. " must be a table") end
      known(p, what, entry, ("%s entry %d"):format(listName, i))
      if what == "entry" then
        if listName ~= "filler" and not entry.spell and not (listName == "priority" and entry.label) then return fail(p, listName .. " entry " .. i .. " needs spell") end
        if entry.spell and not p.spells[entry.spell] then
          return fail(p, listName .. " entry " .. i .. " uses unknown spell " .. tostring(entry.spell))
        end
      end
    end
  end
  for _, listName in ipairs({ "priority", "opener", "filler", "support", "checklist", "choices", "builds", "sources", "tips", "advice" }) do
    p[listName] = p[listName] or {}
  end
  -- Your race's damage cooldown (Data/Racials.lua), for every profile: first on
  -- tough fights, with your other big cooldowns. Only the race that has it ever
  -- knows it. Only for the fight in front of you, never in a plan (target key
  -- "plan"): which enemy comes next is not known. A profile that lists the spell
  -- itself keeps its own rules; profiles sharing one spells table each get the entry.
  local fight = ns.Racials and ns.Racials.fight or {}
  if #fight > 0 then
    for i = #fight, 1, -1 do
      local name = fight[i]
      if not p.spells[name] then
        p.spells[name] = { name = name, self = true, cd = true, racial = true,
          cdTime = ns.RacialCooldowns and ns.RacialCooldowns[name] or 120 }
      end
      if p.spells[name].racial then
        table.insert(p.priority, 1, { spell = name,
          when = function(s)
            return s.target ~= nil and s.target.key ~= "plan" and (s.inGroup or s.target.elite == true)
          end,
          why = "A tough fight: " .. name .. " now, your race's ability. Use it with your other big cooldowns." })
      end
    end
  end
  p.role = p.role or "damage"
  p.power = p.power or "mana"
  p.forms, p.interrupts = formSpells(p), interruptSpells(p)
  p.trainer = trainerLines(p, forever)
  p.manaPotion = potionButton(p)
  p.gives = giftSpells(p)
  checkNames(p)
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

-- Forgets every other class. What a class file made for itself goes with its profiles.
function Profiles.keep(class)
  local own = Profiles.forClass(class)
  for _, p in ipairs(Profiles.forClass("ANY")) do own[#own + 1] = p end
  Profiles.list = own
end

local function generic()
  for _, p in ipairs(Profiles.list) do
    if p.class == "ANY" then return p end
  end
end

-- override: a spec name the player picked with /coach spec, or nil for automatic.
-- outside: function(profile) -> how many of your talent points lie outside its builds, and how many are
-- ahead of their order (Engine.pointsOutside); nil while the game does not show your talents. (Forever has one tree per class: points per tree say nothing.)
-- current: the spec in use. It stays on a tie, so a leveling build two specs share changes nothing, and it
-- stays for a talent or two out of order: else your bars and advice would change back and forth by the level.
local STAYS = 2.5   -- two talents; the half wins the tie
function Profiles.choose(class, override, outside, current)
  local mine = Profiles.forClass(class)
  if #mine == 0 then return generic(), "generic" end
  if override then
    for _, p in ipairs(mine) do
      if type(override) == "string" and p.spec:lower() == override:lower() then return p, "chosen" end
    end
  end
  local best, fewest, least
  for _, p in ipairs(mine) do
    local n, ahead = 0, 0
    if outside then n, ahead = outside(p) end
    if p.spec == current then ahead = ahead - STAYS end
    if not best or n < fewest or n == fewest and (ahead < least or ahead == least and p.default) then best, fewest, least = p, n, ahead end
  end
  return best, outside and "talents" or "default"
end
