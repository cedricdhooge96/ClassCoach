-- Remembers what you did: casts, swings, damage-over-time spells on each
-- enemy, totems, and a running record of the current fight.
-- The game hides most of this from addons in combat, so we count it ourselves
-- from your own casts. Pure Lua with no game calls, so it can be tested.
local _, ns = ...

local Tracker = {}
Tracker.__index = Tracker
ns.Tracker = Tracker

local PRECAST_WINDOW = 3   -- a cast this soon before combat belongs to the fight
-- How long after a cast its "resisted" can still arrive. Live play (see the
-- sigil addon) showed an ability's result comes the instant it is cast; a
-- spell that flies to the enemy reports when it lands.
local RESULT_WINDOW, FLIGHT_WINDOW = 0.35, 1.6

function Tracker.new()
  return setmetatable({ lastCast = {}, dots = {}, totems = {}, pre = {}, recentCasts = {}, immune = {}, suspect = {}, fight = nil, last = nil,
    swingTimes = {}, buffs = {}, one = {}, points = {} }, Tracker)
end

-- The target key of a cast that is not on an enemy (a buff, a heal, a totem, a demon).
Tracker.SELF = "self"

-- A wand (and a hunter's Auto Shot) reports every shot as a new cast. Shots
-- that follow each other are ONE cast: the first shot goes into the history,
-- the next ones only move its time on, until you cast something else.
local REPEATS = { Shoot = true, ["Auto Shot"] = true }
Tracker.REPEATS = REPEATS

local function record(f, c)
  f.casts[c.name] = (f.casts[c.name] or 0) + 1
  -- Spells that give mana back (Life Tap): a rough share of your maximum.
  if c.meta.restores and f.manaMax then f.restored = (f.restored or 0) + c.meta.restores * f.manaMax end
  if c.cost and c.cost > 0 then
    f.spent = f.spent + c.cost
    f.spentBy[c.name] = (f.spentBy[c.name] or 0) + c.cost
  end
  -- a buff, a heal or a totem ("self") is not an enemy: it never counts as one
  if c.target == Tracker.SELF then return end
  local e = f.enemies[c.target]
  if not e then
    e = { casts = {} }
    f.enemies[c.target] = e
    f.targets = f.targets + 1
  end
  -- How long you have been on an enemy counts from your first real spell on it:
  -- a few wand shots first must not make the coach think it is nearly dead.
  if not e.since and not REPEATS[c.name] then e.since = c.at end
  e.casts[c.name] = (e.casts[c.name] or 0) + 1
  e.last = c.at
end

-- info: target, player (it is one), targetLevel, elite, manaStart, manaMax, hasPet, demon
function Tracker:startFight(now, info)
  info = info or {}
  local f = {
    start = now, target = info.target, player = info.player, targetLevel = info.targetLevel, elite = info.elite,
    manaStart = info.manaStart, manaMax = info.manaMax, hadPet = info.hasPet, demon = info.demon,
    casts = {}, spent = 0, spentBy = {}, swings = 0,
    enemies = {},   -- key -> { casts = { [spell] = n }, since = your first real spell, last = your last cast, dead = when seen dead }
    targets = 0,    -- how many you cast at, also the ones that died since
  }
  self.fight = f
  -- The spell you pulled with landed just before combat started: count it.
  for _, c in ipairs(self.pre) do
    if now - c.at <= PRECAST_WINDOW then
      f.precast = true
      if f.manaStart and c.cost then f.manaStart = f.manaStart + c.cost end
      record(f, c)
    end
  end
  self.pre = {}
end

local MOST_POINTS = 5

-- The timer of an effect that a cast leaves on somebody:
--   { target, name, expires, duration, stacks, slot, kind = "mark", "hot" or nil (damage over time) }
-- Returns the timers it ended: of a group with one `slot` per enemy only the last one stays.
function Tracker:start(now, name, meta, on, lasts, before)
  self.dots[on .. "|" .. name] = { target = on, name = name, expires = now + lasts, duration = lasts, slot = meta.slot,
    kind = meta.hot and "hot" or not meta.debuff and "mark" or nil, stacks = math.min(meta.stacks or 1, (before and before.stacks or 0) + 1) }
  local ended = {}
  for key, d in pairs(meta.slot and self.dots or {}) do
    if d.slot == meta.slot and d.target == on and d.name ~= name then ended[key] = d end
  end
  for key in pairs(ended) do self.dots[key] = nil end
  return ended
end

-- meta: the profile's data for this spell. o, all optional:
--   lasts   how long its effect lasts (State:duration)
--   friend  the key of the friend it went to, for a heal over time
--   given   it went to a friend: it is not on you
--   enemy   the key of the enemy in front of you, whose combo points it builds or spends
--   builds  how many combo points it brings (State:builds); 1 when nobody knows
--   shortens, seconds   the timer on the same friend that it brings nearer (State:shortens)
--   totems  { [element] = seconds }, for a cast that plants one of each
function Tracker:cast(now, name, cost, meta, targetKey, o)
  self.lastCast[name] = now
  meta, o = meta or {}, o or {}
  targetKey = targetKey or "target"
  local list = self.recentCasts
  local last = list[#list]
  if REPEATS[name] and last and last.name == name and last.target == targetKey then
    last.at, last.shots = now, (last.shots or 1) + 1
    local e = self.fight and self.fight.enemies[targetKey]
    if e then e.last = now end
    return
  end
  local timed = meta.debuff or meta.mark or meta.hot
  local lasts = o.lasts or type(timed) == "number" and timed or nil
  local on = meta.hot and (o.friend or Tracker.SELF) or targetKey
  local dotKey = on .. "|" .. name
  local before, ended = self.dots[dotKey], nil   -- kept so a resisted cast can be undone
  if before and now >= before.expires then before = nil end
  if timed and lasts then
    ended = self:start(now, name, meta, on, lasts, before)
    -- outside a fight nothing clears old timers: drop the ones that ran out
    self.dotCount = (self.dotCount or 0) + 1
    if self.dotCount > 40 then
      self.dotCount = 0
      for key, d in pairs(self.dots) do if now >= d.expires then self.dots[key] = nil end end
      if not self.fight then self.immune, self.suspect = {}, {} end
    end
  end
  local waits = o.shortens and self.dots[(o.friend or Tracker.SELF) .. "|" .. o.shortens]
  if waits then waits.expires = waits.expires - (o.seconds or 0) end
  if (meta.buff or meta.one) and not o.given then
    local was = self.buffs[name]
    self.buffs[name] = { at = now, ends = now + (meta.buff and o.lasts or math.huge),
      stacks = math.min(meta.stacks or 1, (was and was.ends > now and was.stacks or 0) + 1) }
    if meta.one then self.one[meta.one] = { name = name, at = now } end
  end
  local enemy = o.enemy or targetKey
  local points = self.points
  if meta.builds and o.builds ~= 0 then self.points = { [enemy] = math.min(MOST_POINTS, (points[enemy] or 0) + (o.builds or 1)) }   -- on one enemy at a time
  elseif meta.spends then self.points = {} end
  if meta.totem == "all" then
    for element, seconds in pairs(o.totems or {}) do self.totems[element] = { name = name, expires = now + seconds } end
  elseif meta.totem then self.totems[meta.totem] = { name = name, expires = now + (meta.lasts or 60) } end
  local c = { name = name, cost = cost, meta = meta, target = targetKey, at = now, dotKey = timed and lasts and dotKey or nil, before = before,
    ended = ended, points = points }
  list[#list + 1] = c
  if #list > 12 then table.remove(list, 1) end
  if self.fight then
    record(self.fight, c)
  else
    self.pre[#self.pre + 1] = c
    while self.pre[1] and now - self.pre[1].at > PRECAST_WINDOW do table.remove(self.pre, 1) end
  end
end

-- The game said "something was resisted on your target" just now. It does
-- not say what, so we take your most recent harmful cast that could still be
-- waiting for its result, and undo it: its damage over time is not running,
-- and it does not count as cast on that enemy. `immune` also remembers that
-- this enemy cannot be affected by it. targetKey: the enemy the game reported
-- it on (your target): a cast on another enemy is never undone. strike: "was dodged" and the like,
-- which only happens to a melee strike. That is no resist: the fight report draws conclusions
-- about the enemy's level from those. unsure: it can have been your pet's spell. Then only a cast of
-- this very moment counts, and an enemy is only immune when a second cast says so too: one Imp
-- shooting at a fire elemental took Corruption out of the whole fight. Returns the cast, or nil.
function Tracker:castMissed(now, immune, targetKey, strike, unsure)
  for i = #self.recentCasts, 1, -1 do
    local c = self.recentCasts[i]
    local window = c.meta.travel and not unsure and FLIGHT_WINDOW or RESULT_WINDOW
    if now - c.at > FLIGHT_WINDOW then break end
    local could = c.meta.debuff or c.meta.harm
    if strike then could = c.meta.melee end
    if not c.missed and could and now >= c.at and now - c.at <= window
      and (targetKey == nil or c.target == targetKey) then
      local how = strike or "was resisted"
      if immune and unsure then
        local id = c.target .. "|" .. c.name
        if not self.suspect[id] then self.suspect[id], immune, how = true, false, "did nothing" end
      end
      c.missed = immune and "immune" or "resist"
      if c.dotKey then self.dots[c.dotKey] = c.before end
      for key, d in pairs(c.ended or {}) do self.dots[key] = d end
      if c.meta.builds or c.meta.spends then self.points = c.points end
      if immune then self.immune[c.target .. "|" .. c.name] = true end
      local f = self.fight
      if f then
        local e = f.enemies[c.target]
        if e and (e.casts[c.name] or 0) > 0 then e.casts[c.name] = e.casts[c.name] - 1 end
        if not strike then
          f.missed = (f.missed or 0) + 1
          f.missedBy = f.missedBy or {}
          f.missedBy[c.name] = (f.missedBy[c.name] or 0) + 1
        end
      end
      self.lastMiss = { name = c.name, target = c.target, at = now, immune = immune == true, how = how }
      return c
    end
  end
end

function Tracker:isImmune(targetKey, name)
  return self.immune[(targetKey or "target") .. "|" .. name] == true
end

-- The same enemy under a better key (its nameplate appeared): what you did to it moves along.
function Tracker:rename(from, to)
  for _, list in ipairs({ self.dots, self.immune, self.suspect }) do
    local moved = {}
    for key, v in pairs(list) do if key:sub(1, #from + 1) == from .. "|" then moved[key] = v end end
    for key, v in pairs(moved) do list[key], list[to .. key:sub(#from + 1)] = nil, v end
  end
  for _, d in pairs(self.dots) do if d.target == from then d.target = to end end
  for _, list in ipairs({ self.recentCasts, self.pre }) do
    for _, c in ipairs(list) do
      if c.target == from then c.target, c.dotKey = to, c.dotKey and to .. "|" .. c.name end
    end
  end
  if self.lastMiss and self.lastMiss.target == from then self.lastMiss.target = to end
  self.points[to], self.points[from] = self.points[from], nil
  local enemies = self.fight and self.fight.enemies or {}
  enemies[to], enemies[from] = enemies[from], nil
end

-- Your target is seen dead: nothing ticks on it any more and it no longer counts.
function Tracker:enemyDied(key, now)
  for dotKey, d in pairs(self.dots) do if d.target == key then self.dots[dotKey] = nil end end
  self.points[key] = nil
  local f = self.fight
  if not f then return end
  if f.targets == 0 and not f.enemies[key] then f.enemies[key] = { casts = {} } end   -- one you only swung at
  local e = f.enemies[key]   -- nil: some corpse you clicked
  if e and not e.dead then e.dead, f.lastDeath = now, now end
end

-- Living enemies you cast at in this fight. One that died to your damage over time while you
-- were on another is never seen dead: after a while without a spell on it, it stops counting.
local LOST = 15
function Tracker:enemies(now, currentKey)
  local ticking = {}
  for _, d in pairs(self.dots) do if not d.kind and now < d.expires then ticking[d.target] = true end end
  local n = 0
  for key, e in pairs(self.fight and self.fight.enemies or {}) do
    if not e.dead and (key == currentKey or now - e.last <= LOST or ticking[key]) then n = n + 1 end
  end
  return n
end

-- How many enemies the fight has now (State:enemies). Somebody who burns five of them with one of them
-- targeted cast at one: the report has to know the five.
function Tracker:crowd(count)
  local f = self.fight
  if f and count > (f.most or 0) then f.most = count end
end

-- An enemy went after you while a tank should have it (Engine.chased).
function Tracker:chased(now) if self.fight then self.fight.chasedAt = now end end

-- A main-hand melee swing (the game's PLAYER_SWING, which Forever does not hide).
-- `now` is optional: without a time the swing only counts for the fight report.
local SWINGS_KEPT = 16
function Tracker:swing(now)
  if self.fight then self.fight.swings = self.fight.swings + 1 end
  if type(now) ~= "number" then return end
  local list = self.swingTimes
  list[#list + 1] = now
  if #list > SWINGS_KEPT then table.remove(list, 1) end
end

-- Your swings since your last cast of `name` (all kept swings when never cast).
function Tracker:swingsSince(name, now)
  local from = self.lastCast[name] or -math.huge
  local n = 0
  for i = #self.swingTimes, 1, -1 do
    local at = self.swingTimes[i]
    if at <= from then break end
    if at <= now then n = n + 1 end
  end
  return n
end

function Tracker:fightTime(now)
  return self.fight and (now - self.fight.start) or 0
end

-- Seconds since you first hit this enemy in the current fight.
function Tracker:timeOnTarget(targetKey, now)
  local f = self.fight
  if not f then return 0 end
  local e = f.enemies[targetKey or "target"]
  return e and e.since and (now - e.since) or 0
end

-- Seconds left on your timed effect on somebody (0 when gone), and how often you stacked it.
function Tracker:debuffLeft(targetKey, name, now)
  local d = self.dots[(targetKey or "target") .. "|" .. name]
  if not d or now >= d.expires then return 0, 0 end
  return d.expires - now, d.stacks
end

-- Your running effects on somebody, soonest to expire first.
function Tracker:dotsOn(targetKey, now)
  targetKey = targetKey or "target"
  local list = {}
  for _, d in pairs(self.dots) do
    if d.target == targetKey and now < d.expires then
      list[#list + 1] = { name = d.name, left = d.expires - now, duration = d.duration }
    end
  end
  table.sort(list, function(a, b) return a.left < b.left end)
  return list
end

-- How many other enemies still carry one of your damage-over-time spells.
function Tracker:otherDotted(targetKey, now)
  targetKey = targetKey or "target"
  local seen, count = {}, 0
  for _, d in pairs(self.dots) do
    if d.target ~= targetKey and not d.kind and now < d.expires and not seen[d.target] then
      seen[d.target] = true
      count = count + 1
    end
  end
  return count
end

-- Your last few casts on this enemy, oldest first.
function Tracker:recent(targetKey, count, now, maxAge)
  targetKey = targetKey or "target"
  local out = {}
  for i = #self.recentCasts, 1, -1 do
    local c = self.recentCasts[i]
    if c.target == targetKey and (not maxAge or now - c.at <= maxAge) then
      table.insert(out, 1, c)
      if #out >= count then break end
    end
  end
  return out
end

function Tracker:totemUp(element, now)
  local t = self.totems[element]
  return t ~= nil and now < t.expires
end

-- The game says that something happened to the totem of this element, not what. You planted one
-- just now, or it is gone. A spell the profile does not name may be a totem as well.
function Tracker:totemChanged(element, now)
  for i = #self.recentCasts, 1, -1 do
    local c = self.recentCasts[i]
    if now - c.at > 1 then break end
    if c.meta.totem == element or c.meta.totem == "all" or next(c.meta) == nil then return end
  end
  self.totems[element] = nil
end

-- Totem state read from the game out of combat beats our own timer. left: its seconds, when the game says
-- them. lasts: the longest a totem of this element can stand. A guess of 30 seconds was here, and half a
-- minute into a fight the coach asked a healer for all four again.
function Tracker:setTotem(element, up, now, left, lasts)
  if up == false then self.totems[element] = nil
  elseif up == true and left and left > 0 then
    self.totems[element] = { name = "?", expires = now + left }
  elseif up == true and not self:totemUp(element, now) then
    self.totems[element] = { name = "?", expires = now + (lasts or 60) }
  end
end

-- Your pull is on its way to this enemy: cast, but the fight has not started yet. For three
-- seconds: a pull that never lands makes no fight, and is asked for again.
function Tracker:pulled(targetKey, now)
  for _, c in ipairs(self.pre) do
    if c.target == targetKey and (c.meta.harm or c.meta.debuff) and not c.missed and now - c.at <= PRECAST_WINDOW then return true end
  end
  return false
end

-- Your first cast at this enemy was a pull from afar, a moment ago.
local RUNS_TO_YOU = 4
function Tracker:justPulled(targetKey, now)
  for _, c in ipairs(self.recentCasts) do
    if c.target == targetKey and (c.meta.harm or c.meta.debuff) then return not c.meta.melee and now - c.at <= RUNS_TO_YOU end
  end
  return false
end

-- Seconds since an enemy of this fight was seen dead.
function Tracker:sinceDeath(now)
  local at = self.fight and self.fight.lastDeath
  return at and now - at or math.huge
end

function Tracker:sinceCast(name, now)
  local at = self.lastCast[name]
  if not at then return math.huge end
  return now - at
end

function Tracker:castsOnTarget(targetKey, name, now)
  if not self.fight then   -- the pull that is still on its way counts
    local n = 0
    for _, c in ipairs(self.pre) do if c.target == targetKey and c.name == name and now and now - c.at <= PRECAST_WINDOW then n = n + 1 end end
    return n
  end
  local e = self.fight.enemies[targetKey or "target"]
  return e and e.casts[name] or 0
end

-- Ends the fight and returns its summary.
function Tracker:endFight(now, manaEnd, manaMax)
  local f = self.fight
  self.fight = nil
  if not f then return nil end
  local list = {}
  for name, n in pairs(f.casts) do
    list[#list + 1] = { name = name, count = n, mana = f.spentBy[name] or 0 }
  end
  table.sort(list, function(a, b)
    if a.mana ~= b.mana then return a.mana > b.mana end
    return a.name < b.name
  end)
  local max = manaMax or f.manaMax
  local summary = {
    duration = now - f.start, target = f.target, player = f.player, targetLevel = f.targetLevel, elite = f.elite,
    casts = list, castCount = f.casts, spent = f.spent, spentBy = f.spentBy, swings = f.swings,
    manaStart = f.manaStart, manaEnd = manaEnd, manaMax = max, hadPet = f.hadPet, demon = f.demon,
    targets = math.max(1, f.targets), most = math.max(1, f.most or 0), precast = f.precast == true,
    missed = f.missed or 0, missedBy = f.missedBy or {}, killed = f.lastDeath ~= nil,
    chased = f.chasedAt ~= nil and now - f.chasedAt <= 3,   -- still so when it ended
  }
  if max and max > 0 then
    if f.manaStart then summary.startPct = f.manaStart / max * 100 end
    if manaEnd then summary.endPct = manaEnd / max * 100 end
    summary.spentPct = f.spent / max * 100
  end
  self.last = summary
  -- Combat is over: every enemy you were fighting is dead or has reset. A heal on a friend goes on.
  for key, d in pairs(self.dots) do if d.kind ~= "hot" then self.dots[key] = nil end end
  self.points = {}
  self.recentCasts = {}
  self.immune, self.suspect = {}, {}
  self.lastMiss = nil
  return summary
end
