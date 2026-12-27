-- The coach's decisions in a fight: what to press next and what follows, live
-- mana advice, and the after-fight report. Core/Keys.lua (bars, smart key,
-- macros), Core/Prepare.lua (checklist, journey) and Core/Builds.lua (talents)
-- add their part to the same table.
--
-- The engine only reads a "state" table (see Engine.newState) and a profile.
-- It never calls the game itself, so it can be tested outside the game.
local _, ns = ...

local Engine = {}
ns.Engine = Engine

---------------------------------------------------------------------------
-- State: one picture of the moment, with helper methods for profiles
---------------------------------------------------------------------------

local State = {}
State.__index = State

-- fields: meta (the profile's spell table), killTime (average seconds per kill, or nil), demon,
-- level, now, inCombat, inGroup, usesMana, manaPct, manaExact,
-- manaLevel, healthPct (nil in combat), hasPet, target, hasWand, buffs (set or nil), mainHandBuff, keys,
-- spells (resolved by key), tracker, fightTime, check (ready/usable functions)
function Engine.newState(fields)
  return setmetatable(fields, State)
end

function State:known(key) return self.spells[key] ~= nil end

-- true / false / nil (unknown). Unknown is treated as "probably fine".
-- When the game cannot say (in a fight Forever hides cooldown times, and during
-- the global cooldown every spell reads "active"), a spell with `cdTime`
-- (seconds) in the profile is counted from your own last cast of it, or of any
-- spell sharing its `cd` group. Without this the coach showed a shock "ready"
-- right after you cast one, then took it back a moment later (the Enhancement
-- ring jumping around). A clear answer from the game always wins (a reset).
function State:ready(key)
  local sp = self.spells[key]
  if not sp then return false end
  local game = self.check.ready(sp.id)
  if game ~= nil then return game end
  local meta = self.meta and self.meta[key]
  if meta and meta.cdTime and self.tracker then
    local since = self.tracker:sinceCast(key, self.now)
    if type(meta.cd) == "string" then
      for other, m in pairs(self.meta) do
        if m.cd == meta.cd and other ~= key then since = math.min(since, self.tracker:sinceCast(other, self.now)) end
      end
    end
    return since >= meta.cdTime
  end
  return nil
end

function State:usable(key, rank)
  local sp = self.spells[key]
  if not sp then return false end
  local usable, short = self.check.usable(rank == 1 and sp.lowest or sp.id)
  if short == true then return false end
  return usable
end

-- Seconds left on your damage-over-time spell on the current enemy (0 = gone).
function State:debuffLeft(key)
  return self.tracker:debuffLeft(self.target and self.target.key, key, self.now)
end

function State:debuffUp(key)
  return self:debuffLeft(key) > 0
end

-- This enemy cannot be affected by that spell (the game said "immune").
function State:immune(key)
  return self.tracker:isImmune(self.target and self.target.key, key)
end

-- Your last cast on this enemy that was resisted, while it is still news.
function State:justMissed()
  local m = self.tracker.lastMiss
  if m and m.target == (self.target and self.target.key or "target") and self.now - m.at <= 8 then return m end
end

-- Seconds since you first hit the current enemy this fight.
function State:timeOnTarget()
  return self.tracker:timeOnTarget(self.target and self.target.key, self.now)
end

function State:duration(key)
  local sp, meta = self.spells[key], self.meta and self.meta[key]
  return (sp and sp.duration) or (meta and meta.debuff) or nil
end

-- Is a new damage-over-time spell still worth its mana on this enemy?
-- The enemy's health is hidden, so we go by how long your recent kills took
-- (killTime). Unknown, elite or in a group: always yes. An enemy that already
-- outlasted your usual kill is a tougher one: the guess is off, so yes again.
function State:worthDot(key)
  local lasts = self:duration(key)
  if not lasts or not self.killTime or not self.inCombat then return true end
  if self.inGroup or (self.target and self.target.elite) then return true end
  local left = self.killTime - self:timeOnTarget()
  local meta = self.meta and self.meta[key]
  return left < 0 or left >= lasts * (meta and meta.worth or 0.4)
end

function State:totemUp(element)
  return self.tracker:totemUp(element, self.now)
end

-- Enemies you have cast at in this fight (0 outside a fight). Counted from your
-- own casts: an enemy you only swing at is not counted.
function State:enemies()
  local fight = self.tracker and self.tracker.fight
  return fight and fight.targets or 0
end

function State:sinceCast(key)
  return self.tracker:sinceCast(key, self.now)
end

function State:castsOnTarget(key)
  return self.tracker:castsOnTarget(self.target and self.target.key, key)
end

-- Main-hand swings since your last cast of a spell, counted from the game's swing
-- event. nil when no swing was ever seen (no event: the profile falls back to time).
function State:swingsSince(key)
  if not (self.tracker and self.tracker.swingTimes and #self.tracker.swingTimes > 0) then return nil end
  return self.tracker:swingsSince(key, self.now)
end

-- The game saw this buff of yours (a profile spell key) fall off since you last
-- cast it. Forever hides your buffs in a fight, but may still report a buff being
-- removed (UNIT_AURA's removed aura ids). true / nil (not seen).
function State:buffDropped(key)
  local sp = self.spells[key]
  local name = sp and sp.name or key
  local at = self.dropped and self.dropped[name]
  if not at then return nil end
  return at > (self.tracker and self.tracker.lastCast[key] or -math.huge) or nil
end

-- Buff check by profile spell key or plain name. nil when buffs can't be read.
function State:buff(keyOrName)
  if not self.buffs then return nil end
  local sp = self.spells[keyOrName]
  local name = sp and sp.name or keyOrName
  return self.buffs[name] == true or self.buffs[keyOrName] == true
end

-- The names of the spells in `keys` you know, e.g. "Corruption and Immolate".
function State:have(keys)
  local names = {}
  for _, k in ipairs(keys) do
    local sp = self.spells[k]
    if sp then names[#names + 1] = sp.name end
  end
  if #names == 0 then return nil end
  if #names == 1 then return names[1] end
  return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

function State:manaAtLeast(level)
  if level == nil or level == "any" then return true end
  if not self.usesMana then return true end
  local order = { low = 1, medium = 2, high = 3 }
  return (order[self.manaLevel] or 3) >= (order[level] or 1)
end

---------------------------------------------------------------------------
-- What to press next
---------------------------------------------------------------------------

local ATTACK_ICON = "Interface\\Icons\\INV_Sword_04"

-- Profile texts may be a string or a function(s) returning one.
local function text(v, s)
  if type(v) == "function" then
    local fine, result = pcall(v, s)
    return fine and result or nil
  end
  return v
end
Engine.text = text

-- The spell behind an entry when it is known, ready, affordable and allowed.
local function allowed(entry, s)
  local sp = s.spells[entry.spell]
  if not sp then return nil end
  if entry.minLevel and s.level < entry.minLevel then return nil end
  if entry.maxLevel and s.level > entry.maxLevel then return nil end
  if not s:manaAtLeast(entry.mana) then return nil end
  if s:immune(entry.spell) then return nil end
  -- A spell that repeats by itself (your wand) reads as "on cooldown" while it
  -- is firing. That is it working, not a reason to stop suggesting it.
  local repeats = s.meta and s.meta[entry.spell] and s.meta[entry.spell].auto
  if not repeats and (s:ready(entry.spell) == false or s:usable(entry.spell, entry.rank) == false) then return nil end
  if entry.when then
    local fine, result = pcall(entry.when, s)
    if not (fine and result) then return nil end
  end
  local meta = s.meta and s.meta[entry.spell]
  if meta and meta.debuff and not entry.always and not s:worthDot(entry.spell) then
    s.skippedDot = true
    return nil
  end
  return sp
end

local function step(entry, sp, s)
  local out = { key = entry.spell, label = sp.name, icon = sp.icon, keybind = s.keys and s.keys[sp.name],
    why = text(entry.why, s), again = entry.again }
  -- `rank = 1`: cast at rank 1 (a pull only has to bring the enemy to you). Macros and the
  -- smart key write "Name(Rank 1)", which Forever's /cast and /castsequence accept (seen in game).
  if entry.rank == 1 and sp.lowest and sp.lowest ~= sp.id then
    out.rank, out.text, out.cost = 1, sp.name .. "(Rank 1)", sp.lowestCost
  end
  if s.check and s.check.repeating and s.meta and s.meta[entry.spell] and s.meta[entry.spell].auto
    and s.check.repeating(sp.id) == true then
    out.running = true
    out.why = "Firing. Leave it running until something else comes up."
  end
  return out
end

local function pick(list, s)
  for _, entry in ipairs(list) do
    local sp = allowed(entry, s)
    if sp then return step(entry, sp, s) end
  end
end

local function filler(profile, s)
  for _, f in ipairs(profile.filler or {}) do
    if f.spell then
      local sp = allowed(f, s)
      if sp then
        local out = step(f, sp, s)
        out.filler = true
        return out
      end
    else
      local fine, ok = true, true
      if f.when then fine, ok = pcall(f.when, s) end
      if fine and ok then
        return { key = "attack", label = f.label or "Melee", icon = f.icon or ATTACK_ICON, why = text(f.why, s),
          filler = true, melee = true }
      end
    end
  end
  return { key = "attack", label = "Melee", icon = ATTACK_ICON, why = "Auto attack costs no mana.", filler = true, melee = true }
end

local function opening(profile, s)
  local open = pick(profile.opener, s)
  if open then
    open.why = open.why or "Pull with this."
    return open
  end
  local f = filler(profile, s)
  if f.melee then f.why = s.inGroup and "Let the tank pull, then run in and attack." or "Walk in and attack." end
  return f
end

-- In combat: the priority list. Out of combat with an enemy targeted: the opener.
function Engine.next(profile, s)
  if s.inCombat then
    local step = pick(profile.priority, s) or filler(profile, s)
    -- The cast before this one was resisted and the coach wants it again: say so.
    local missed = s:justMissed()
    if missed and not missed.immune and step.key == missed.name then
      step.retry = true
      step.why = step.label .. " was resisted. Cast it again."
    end
    return step
  end
  if s.target and s.target.exists and s.target.hostile and not s.target.dead then
    return opening(profile, s)
  end
  return nil
end

---------------------------------------------------------------------------
-- The chain: what follows, assuming you press each step
---------------------------------------------------------------------------

local STEP = 1.5   -- seconds one press takes (the global cooldown)

local Sim = {}
function Sim:pressed(key, cost)
  local meta = self.profile.spells[key]
  -- The plan spends mana as it goes: a step it cannot afford any more drops out.
  if self.mana then
    local sp = self.spells[key]
    self.mana = math.max(0, self.mana - (cost or sp and sp.cost or 0)) + (meta and meta.restores or 0) * self.manaMax
    if self.mana > self.manaMax then self.mana = self.manaMax end
    self.manaPct = self.mana / self.manaMax * 100
    self.manaLevel = ns.Mana.level(self.manaPct, self.profile.mana or {}, self.manaLevel)
  end
  self.virtual[key] = (self.virtual[key] or 0) + 1
  self.virtualAt[key] = self.now
  if meta and meta.totem then self.virtualTotems[meta.totem] = true end
  if meta and meta.cd then self.virtualCd[meta.cd == true and key or meta.cd] = self.now end
  self:advance(STEP)
end
function Sim:advance(seconds)
  self.now = self.now + seconds
  self.fightTime = self.fightTime + seconds
end
-- Time passes with nothing cast (the wand, a melee swing): mana comes back
-- once five seconds have passed since the last spell, at the rate Core/Mana.lua
-- uses when the game gives none.
function Sim:wait(seconds)
  if self.mana and seconds > 5 then
    self.mana = math.min(self.manaMax, self.mana + (seconds - 5) * ns.Mana.FALLBACK_REGEN * self.manaMax)
    self.manaPct = self.mana / self.manaMax * 100
    self.manaLevel = ns.Mana.level(self.manaPct, self.profile.mana or {}, self.manaLevel)
  end
  self:advance(seconds)
end
function Sim:debuffLeft(key)
  local at, lasts = self.virtualAt[key], self:duration(key)
  if at and lasts then return math.max(0, at + lasts - self.now) end
  return State.debuffLeft(self, key)
end
function Sim:timeOnTarget()
  local real = self.base:timeOnTarget()
  return real + (self.now - self.base.now)
end
-- A buff on yourself pressed earlier in this plan is up from then on.
function Sim:buff(keyOrName)
  if (self.virtual[keyOrName] or 0) > 0 then return true end
  return State.buff(self, keyOrName)
end
function Sim:totemUp(element)
  if self.virtualTotems[element] then return true end
  return State.totemUp(self, element)
end
function Sim:sinceCast(key)
  if self.virtualAt[key] then return self.now - self.virtualAt[key] end
  return State.sinceCast(self, key)
end
function Sim:castsOnTarget(key)
  return self.base:castsOnTarget(key) + (self.virtual[key] or 0)
end
-- Swings go on while the plan plays: one every weapon swing.
function Sim:swingsSince(key)
  local base = self.base:swingsSince(key)
  if base == nil then return nil end
  local every = self.swingSpeed or 3.5
  if self.virtualAt[key] then return math.floor((self.now - self.virtualAt[key]) / every) end
  return base + math.floor((self.now - self.base.now) / every)
end
-- A spell pressed in this plan is up again.
function Sim:buffDropped(key)
  if self.virtualAt[key] then return nil end
  return self.base:buffDropped(key)
end
function Sim:usable(key, rank)
  local sp = self.spells[key]
  local cost = sp and (rank == 1 and sp.lowestCost or sp.cost) or 0
  if self.mana and sp and cost > self.mana then return false end
  return self.base:usable(key)
end
-- Seconds until a spell with `cdTime` is back, counted from your own casts (0 = ready, nil = unknown).
local function cooldownLeft(s, key, meta)
  if not (meta and meta.cdTime and s.tracker) then return nil end
  local since = s.tracker:sinceCast(key, s.now)
  if type(meta.cd) == "string" then
    for other, m in pairs(s.meta or {}) do
      if m.cd == meta.cd and other ~= key then since = math.min(since, s.tracker:sinceCast(other, s.now)) end
    end
  end
  return math.max(0, meta.cdTime - since)
end

function Sim:ready(key)
  local meta = self.profile.spells[key]
  local pressed = meta and meta.cd and self.virtualCd[meta.cd == true and key or meta.cd]
  if pressed then
    -- pressed in this plan: back after its cooldown, when the profile knows it
    if not (meta.cdTime and self.now - pressed >= meta.cdTime) then return false end
    return true
  end
  -- not pressed in this plan: a cooldown counted from your own casts runs out as the plan goes on
  -- (unless the game says it is ready now: a reset)
  local left = self.base:ready(key) ~= true and cooldownLeft(self.base, key, meta) or nil
  if left and left > 0 then
    if left > self.now - self.base.now then return false end
    if not self.base:known(key) then return false end
    return true
  end
  local now = self.base:ready(key)
  -- "Not ready" right now, for a spell with no cooldown of its own, can only be the
  -- global cooldown (every wand shot starts one): over by the time this step comes.
  if now == false and not (meta and meta.cd) and self.now - self.base.now >= STEP then return true end
  return now
end

-- One metatable for every simulation (a refresh builds a few): own methods first, then the real state.
local SIM_META = { __index = function(sim, k)
  local own = Sim[k]
  if own ~= nil then return own end
  return rawget(sim, "base")[k]
end }

local function simulate(profile, s)
  local sim = { base = s, profile = profile, virtual = {}, virtualAt = {}, virtualTotems = {}, virtualCd = {},
    now = s.now, inCombat = true, fightTime = s.inCombat and (s.fightTime or 0) or 0, manaLevel = s.manaLevel, manaPct = s.manaPct }
  if s.usesMana and s.manaPct and s.manaMax and s.manaMax > 0 then
    sim.manaMax = s.manaMax
    sim.mana = s.manaPct / 100 * s.manaMax
  end
  return setmetatable(sim, SIM_META)
end

-- When the filler is all that is left: the next moment something better
-- comes up again (a damage-over-time spell running out).
local function later(profile, s, sim)
  local times = {}
  for _, d in ipairs(s.tracker:dotsOn(s.target and s.target.key, sim.now)) do
    if not sim.virtualAt[d.name] then times[#times + 1] = sim.now + d.left end
  end
  for key, at in pairs(sim.virtualAt) do
    local lasts = sim:duration(key)
    if lasts and at + lasts > sim.now then times[#times + 1] = at + lasts end
  end
  -- the moments a spell with a known cooldown is back (a shock, Stormstrike)
  for key, meta in pairs(profile.spells) do
    local left = meta.cdTime and sim.base:known(key) and sim.base:ready(key) ~= true and cooldownLeft(sim.base, key, meta)
    if left and left > 0 then times[#times + 1] = s.now + left end
    local pressed = meta.cdTime and meta.cd and sim.virtualCd[meta.cd == true and key or meta.cd]
    if pressed and pressed + meta.cdTime > sim.now then times[#times + 1] = pressed + meta.cdTime end
  end
  -- the moment this enemy outlasts your usual kill: what was skipped as "nearly dead" comes back
  if s.killTime then
    local over = s.killTime - sim:timeOnTarget()
    if over > 0 then times[#times + 1] = sim.now + over end
  end
  table.sort(times)
  for _, t in ipairs(times) do
    sim:wait(t + 0.1 - sim.now)
    local found = pick(profile.priority, sim)
    if found then
      found.inSeconds = t - s.now
      return found
    end
  end
end

-- Up to `max` steps. Step 1 is what Engine.next shows; with nothing targeted
-- out of combat it is the plan for your next pull. A step with `inSeconds`
-- is not due yet: it comes up again in that many seconds.
-- With `fight` (seconds) the chain plays a whole fight that long: after the
-- filler, each spell that comes back as it runs out, then the filler again.
-- Only when the filler repeats by itself (a wand: one press, it keeps firing).
-- A filler spell you cast again and again cannot be one step of a fixed key.
-- `known` is Engine.next(profile, s) when the caller already has it (it is not worked out twice).
function Engine.chain(profile, s, max, fight, known)
  max = max or 3
  local steps = {}
  local first = known or Engine.next(profile, s) or opening(profile, s)
  local sim = simulate(profile, s)
  local current = first
  local opening = not s.inCombat
  while current and #steps < max do
    steps[#steps + 1] = current
    if current.filler then
      if #steps >= max or not (s.inCombat or fight) then break end
      local again = later(profile, s, sim)
      if not again then break end
      local meta = profile.spells[current.key]
      if not fight or not (meta and meta.auto) then
        if s.inCombat then steps[#steps + 1] = again end
        break
      end
      if sim.fightTime > fight then break end
      steps[#steps + 1] = again
      current = again   -- pressed below like any other step
    end
    sim:pressed(current.key, current.cost)
    -- Before the pull, a totem or a buff on yourself does not start the fight:
    -- the plan goes on with the pull list (the next totem, then the pull spell).
    local nextStep
    local meta = profile.spells[current.key]
    if opening and meta and (meta.totem or meta.self) then
      nextStep = pick(profile.opener or {}, sim)
    else
      opening = false
    end
    nextStep = nextStep or pick(profile.priority, sim) or filler(profile, sim)
    -- would repeat: nothing new to show. An entry with `again` (Arcane Blast, cast a few times
    -- in a row) may follow itself; its own `when` ends the run, and `max` bounds it.
    if nextStep.key == current.key and not nextStep.again then break end
    current = nextStep
  end
  return steps
end

---------------------------------------------------------------------------
-- Live advice line
---------------------------------------------------------------------------

local GENERIC_ADVICE = {
  low = "Mana low: stop the extra spells. Let your free attacks finish the enemy, then drink.",
  medium = "Mana half: use your main spells only.",
}

function Engine.advice(profile, s)
  if s.inCombat and s.barPage and s.barPage ~= 1 then
    return ("Your main bar is on page %d, so your buttons look gone. Press Shift+1 to get them back."):format(s.barPage)
  end
  local missed = s.inCombat and s:justMissed()
  if missed and missed.immune then
    local sp = s.spells[missed.name]
    return "This enemy is immune to " .. (sp and sp.name or missed.name) .. ": the coach will skip it here."
  end
  if s.inCombat and s.skippedDot and (not s.usesMana or s.manaLevel == "high") then
    return "This enemy is nearly dead: no new damage over time, just finish it."
  end
  if not s.usesMana or not s.inCombat then return nil end
  local a = profile.advice[s.manaLevel]
  if type(a) == "function" then
    local fine, text = pcall(a, s)
    a = fine and text or nil
  end
  if a == nil then a = GENERIC_ADVICE[s.manaLevel] end
  return a
end

---------------------------------------------------------------------------
-- After the fight
---------------------------------------------------------------------------

local function fmtTime(sec) return ("%ds"):format(math.floor(sec + 0.5)) end

-- Returns { headline = "...", casts = "...", tips = { ... }, goal = "...", note = "..." }.
-- The tips come most important first; `goal` is the first one about your play, the
-- one thing to practise in the next fight (a beginner learns one habit at a time);
-- `note` says many casts were resisted (the enemy's level). /coach last lists them all.
function Engine.report(profile, summary, s)
  local out = { tips = {} }
  local parts = { fmtTime(summary.duration) }
  local castTotal = 0
  for _, c in ipairs(summary.casts) do castTotal = castTotal + c.count end
  parts[#parts + 1] = castTotal .. (castTotal == 1 and " cast" or " casts")
  if summary.swings and summary.swings > 0 then parts[#parts + 1] = summary.swings .. " swings" end
  if (summary.missed or 0) > 0 then parts[#parts + 1] = summary.missed .. " resisted" end
  if s.usesMana and summary.spent and summary.spent > 0 then
    if summary.spentPct then
      parts[#parts + 1] = ("%d mana (%d%%)"):format(math.floor(summary.spent), math.floor(summary.spentPct))
    else
      parts[#parts + 1] = math.floor(summary.spent) .. " mana"
    end
  end
  local who = summary.target and (summary.target .. (summary.targetLevel and (" (" .. summary.targetLevel .. ")") or "")) or "Fight"
  out.headline = who .. ": " .. table.concat(parts, " · ")
  local castsText = {}
  local function label(key) local sp = s.spells and s.spells[key]; return sp and sp.name or key end
  for i, c in ipairs(summary.casts) do
    if i > 4 then break end
    castsText[#castsText + 1] = ("%s ×%d%s"):format(label(c.name), c.count, (c.mana > 0) and (" (" .. c.mana .. " mana)") or "")
  end
  out.casts = #castsText > 0 and table.concat(castsText, ", ") or nil

  local function add(text) if text and #out.tips < 3 then out.tips[#out.tips + 1] = text end end
  -- A lot resisted: that is the enemy's level, not your play.
  local missed = summary.missed or 0
  if missed >= 2 and castTotal > 0 and missed / castTotal >= 0.25 then
    local above = summary.targetLevel and summary.targetLevel > 0 and summary.targetLevel - s.level or 0
    out.note = ("%d of your %d casts were resisted. %s"):format(missed, castTotal, above >= 2
      and ("That enemy was %d levels above you: higher enemies resist far more. Pick ones nearer your level."):format(above)
      or "Bad luck this time; nothing you did wrong.")
    add(out.note)
  end
  for _, rule in ipairs(profile.tips) do
    local fine, text = pcall(rule, summary, s)
    if fine then add(text) end
  end
  -- Generic coaching every class gets.
  if s.usesMana then
    local top = summary.casts[1]
    if top and summary.spent > 0 and top.mana >= summary.spent * 0.5 and summary.endPct and summary.endPct < 40 then
      local meta = profile.spells[top.name]
      if not (meta and meta.core) then
        add(("Most of your mana went on %s. Use it less and let %s do the work."):format(label(top.name), profile.freeDamage or "your attacks"))
      end
    end
    if summary.endPct and summary.endPct < 30 then add("Drink before the next pull.") end
  end
  -- the goal: the first tip about your play (a resist note is about the enemy, not a habit)
  for _, tip in ipairs(out.tips) do
    if tip ~= out.note then out.goal = tip break end
  end
  return out
end
