-- The coach's decisions in a fight: what to press next and what follows, live
-- mana advice, and the after-fight report. Core/Choices.lua (which Blessing now),
-- Core/Keys.lua (bars, macros), Core/Prepare.lua (checklist, journey)
-- and Core/Builds.lua (talents) add their part to the same table.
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

-- What a profile may read is in docs/EXTENDING.md. Besides that: meta (the profile's spell table), forms
-- (its spells per form), killTime (average seconds per kill, or nil), manaExact, manaRegen (a second, or nil),
-- manaPad (how far past a line the mana level has to be before it rises again), powerKind ("rage", "energy"),
-- points (combo points as the game shows them, or nil), fighting (enemies on screen in a fight with you),
-- buffs (API.buffs, or nil), buffsAt (when they were read), buffsNow (just now, not before the fight), friend
-- (the player of your side you target, see Core/Choices.lua), keys, spells (resolved by key), tracker, check
-- (ready, usable, lockedOut, inRange, repeating, queued, lit: functions of a spell id)
function Engine.newState(fields)
  return setmetatable(fields, State)
end

function State:known(key) return self.spells[key] ~= nil end

-- A number of the profile may also be a function of the state.
local function number(v, ...)
  if type(v) == "function" then
    local fine, result = pcall(v, ...)
    v = fine and result or nil
  end
  return type(v) == "number" and v or nil
end

-- The whole cooldown of a spell in seconds, or nil.
function State:cooldown(key)
  local meta = self.meta and self.meta[key]
  return meta and number(meta.cdTime, self)
end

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
  local left = self:cooldownLeft(key)
  return left and left == 0
end

-- Seconds until a spell with `cdTime` is back, by your own casts (0 = ready, nil = unknown).
-- In a shared group the cast one brings its own length.
function State:cooldownLeft(key)
  local own = self:cooldown(key)
  if not (own and self.tracker) then return nil end
  local left, shared = own - self.tracker:sinceCast(key, self.now), self.meta[key].cd
  for other, m in pairs(type(shared) == "string" and self.meta or {}) do
    if m.cd == shared then left = math.max(left, (self:cooldown(other) or own) - self.tracker:sinceCast(other, self.now)) end
  end
  return math.max(0, left)
end

function State:usable(key, rank)
  local sp = self.spells[key]
  if not sp then return false end
  local usable, short = self.check.usable(rank == 1 and sp.lowest or sp.id)
  if short == true then return false end
  return usable
end

-- Taken from you by an enemy (a silence, a stopped cast) while you can still hit with something else: then that is the
-- answer. With all of those gone (a stun) there is nothing better to show, and a Mage whose Blink still works is not
-- sent into melee. Only for now: nobody knows how long it lasts, so no plan asks.
function State:locked(key)
  local ask, sp = self.check.lockedOut, self.spells[key]
  if not ask or self.planned or not sp or ask(sp.id) ~= true then return false end
  for other, its in pairs(self.spells) do
    local meta = self.meta and self.meta[other] or {}
    if (meta.harm or meta.debuff or meta.melee or meta.auto) and ask(its.id) == false then return true end
  end
  return false
end

-- Does this spell reach your target? true / false / nil when unknown. Only for the enemy in front
-- of you, never for a later step of the plan: by then you may stand somewhere else.
function State:inRange(key)
  local sp, meta = self.spells[key], self.meta and self.meta[key]
  local reaches
  if sp then reaches = self.check.inRange(sp.id) end
  if reaches == nil and meta and meta.melee then return self.inMelee end
  return reaches
end

-- Seconds left on your damage over time or mark on the current enemy (0 = gone).
function State:debuffLeft(key)
  return (self.tracker:debuffLeft(self.target and self.target.key, key, self.now))
end

-- Seconds left on your heal over time: on the friend you target, else on yourself.
function State:hotLeft(key)
  return (self.tracker:debuffLeft(self.friend and self.friend.key or "self", key, self.now))
end

-- How often you stacked an effect that is still there (on the enemy, or a buff on you), by your own casts.
function State:stacks(key)
  local meta = self.meta and self.meta[key] or {}
  if meta.buff or meta.one then
    local own = self.tracker.buffs[key]
    return own and self:buff(key) and own.stacks or 0
  end
  local _, stacks = self.tracker:debuffLeft(self.target and self.target.key, key, self.now)
  return stacks
end

function State:debuffUp(key)
  return self:debuffLeft(key) > 0
end

-- This enemy cannot be affected by that spell (the game said "immune").
-- A bleed does nothing to what has no blood (Icy Veins and Timesaver, for the Rogue's). Skeletons and ghosts neither, but
-- "Undead" is too wide: for those the game's own answer has to do.
local BLOODLESS = { Elemental = true, Mechanical = true }
function State:immune(key)
  local meta = self.meta and self.meta[key]
  if meta and meta.bleed and self.target and BLOODLESS[self.target.kind] then return true end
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

-- How long the effect of a spell lasts if you cast it now, or nil. What the client's text says goes
-- before a plain number of the profile (a rank or a talent may change it), not before its function.
function State:duration(key)
  local sp, meta = self.spells[key], self.meta and self.meta[key] or {}
  local lasts = meta.debuff or meta.mark or meta.buff or meta.hot
  if type(lasts) == "function" then return number(lasts, self, self:comboPoints()) end
  return sp and sp.duration or number(lasts)
end

-- How many combo points this spell brings now; nil for one that brings none.
function State:builds(key)
  local meta = self.meta and self.meta[key]
  return meta and number(meta.builds, self)
end

-- Another timer on the same friend that a cast of this spell brings nearer: whose, and by how many seconds.
function State:shortens(key)
  local what = self.meta and self.meta[key] and self.meta[key].shortens
  if what then return what.spell, number(what.by, self) or 0 end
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

-- Living enemies in this fight: those you cast at, or those on screen in a fight with you when that is more.
function State:enemies()
  return math.max(self.tracker:enemies(self.now, self.target and self.target.key), self.fighting or 0)
end

-- Combo points on your target: what the game shows, else counted from your own casts.
function State:comboPoints()
  return self.points or self.tracker.points[self.target and self.target.key or "target"] or 0
end

-- Do you have so much rage or energy? true / false / nil. The game hides the number in a fight, but
-- it says of each spell whether you can pay for it.
function State:powerAtLeast(n)
  if self.power then return self.power >= n end
  local range = rawget(self, "powerRange")
  if not range then
    range = { atLeast = -math.huge, below = math.huge }
    for _, sp in pairs(self.spells) do
      if sp.power and sp.powerKind == self.powerKind then
        local usable, short = self.check.usable(sp.id)
        if usable == true then range.atLeast = math.max(range.atLeast, sp.power)
        elseif short == true then range.below = math.min(range.below, sp.power) end
      end
    end
    self.powerRange = range
  end
  if range.atLeast >= n then return true end
  if range.below <= n then return false end
end

-- Does the game light up this spell's button (a proc)? true / false / nil
function State:lit(key) return self.spells[key] and self.check.lit(self.spells[key].id) end

-- Did a spell that takes time to cast lose it for now? The second sign of a proc, for one whose button the game does not light.
function State:instant(key)
  local sp = self.spells[key]
  if sp and sp.cast and self.check.instant then return self.check.instant(sp.id) end
end

-- Is this attack already waiting for your next swing? true / false / nil
function State:queued(key) return self.spells[key] and self.check.queued(self.spells[key].id) end

function State:sinceCast(key)
  return self.tracker:sinceCast(key, self.now)
end

function State:castsOnTarget(key)
  return self.tracker:castsOnTarget(self.target and self.target.key, key, self.now)
end

-- Main-hand swings since your last cast of a spell, counted from the game's swing
-- event. nil when no swing was ever seen (no event: the profile falls back to time).
function State:swingsSince(key)
  if not (self.tracker and self.tracker.swingTimes and #self.tracker.swingTimes > 0) then return nil end
  return self.tracker:swingsSince(key, self.now)
end

-- Seconds left on a buff of yours, by profile spell key or plain name: 0 = not up, math.huge =
-- no end, nil = unknown. In a fight the game hides your buffs: then it goes by the end time read
-- just before it, and by your own casts since. A buff dispelled or used up in the fight is not noticed.
function State:buffLeft(keyOrName)
  local sp, meta = self.spells[keyOrName], self.meta and self.meta[keyOrName] or {}
  local read = self.buffs and (self.buffs[sp and sp.name or keyOrName] or self.buffs[keyOrName])
  if not (self.buffs and self.buffsNow) then
    local own, last = self.tracker.buffs[keyOrName], meta.one and self.tracker.one[meta.one]
    local readAt = (self.buffsAt or -math.huge) - 0.5   -- a buff cast this shortly before may not have been there yet
    if last and last.name ~= keyOrName and last.at > readAt then return 0 end
    if own and own.at > readAt then return math.max(0, own.ends - self.now) end
  end
  if read then return math.max(0, read.ends - self.now) end
  if self.buffs and (self.buffsNow or meta.buff or meta.one) then return 0 end
  return nil
end

-- Is it up? true / false / nil when unknown.
function State:buff(keyOrName)
  local left = self:buffLeft(keyOrName)
  if left == nil then return nil end
  return left > 0
end

-- Points you have in a talent: 0 to its last rank, or nil when unknown (also for a name your
-- talent window does not have).
function State:talent(name)
  local t = self.talents and self.talents.byName[ns.API.talentKey(name)]
  return t and t.rank
end

-- Somebody else gave you this buff. true / false / nil when unknown.
function State:taken(key)
  if not self.buffs then return nil end
  local sp = self.spells[key]
  local b = self.buffs[sp and sp.name or self.meta and self.meta[key] and self.meta[key].name or key]
  if not b then return false end
  if b.mine ~= nil then return not b.mine end
end

-- Is somebody else of this class ("WARRIOR") in your group? true / false / nil when not everybody could be read.
function State:groupHas(class)
  if not self.inGroup then return false end
  local group = self.group
  if not group then return nil end
  if group.classes[class] then return true end
  if group.whole then return false end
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

-- Is this one of the wanted forms (a name or a list)? An unknown form is as good as right.
local function inForm(wanted, form)
  if wanted == nil or not form or wanted == form then return true end
  for _, name in ipairs(type(wanted) == "table" and wanted or {}) do if name == form then return true end end
  return false
end

-- The spell that brings you into one of these forms: the first you know and can cast now. Second
-- answer: none is needed, since casting out of a form is allowed and the game leaves it for you.
local function wayTo(wanted, s)
  for _, name in ipairs(type(wanted) == "table" and wanted or { wanted }) do
    if name == "none" then return nil, true end
    for _, key in ipairs(s.forms and s.forms[name] or {}) do
      if s:known(key) and s:ready(key) ~= false and s:usable(key) ~= false then return key end
    end
  end
end

-- What an entry asks for besides its spell.
local function fits(entry, s)
  if entry.minLevel and s.level < entry.minLevel or entry.maxLevel and s.level > entry.maxLevel then return false end
  if not s:manaAtLeast(entry.mana) or not inForm(entry.form, s.form) then return false end
  if entry.stealth ~= nil and s.stealthed ~= nil and entry.stealth ~= s.stealthed then return false end
  if entry.points and s:comboPoints() < entry.points then return false end
  if entry.enemies and s:enemies() < entry.enemies then return false end
  if entry.power then
    local enough = s:powerAtLeast(entry.power)
    if enough == nil then enough = entry.spell ~= nil and s:usable(entry.spell) == true end
    if not enough then return false end
  end
  if entry.when then
    local fine, result = pcall(entry.when, s)
    return fine and result and true or false
  end
  return true
end

-- The spell behind an entry when it is known, ready, affordable and allowed. Second answer: the key
-- of the spell that brings the form it needs, when you are in another one.
local function allowed(entry, s)
  local key = entry.spell
  local sp, meta = s.spells[key], s.meta and s.meta[key] or {}
  if not sp or s:immune(key) then return nil end
  if meta.isForm and (meta.isForm == s.form or meta.isForm == "stealth" and s.stealthed) then return nil end   -- a second press leaves it
  if meta.stealth and s.stealthed == false then return nil end
  if meta.queued and s:queued(key) then return nil end
  if meta.needsPet and s.pet and (s.pet.out == false or s.pet.dead) then return nil end
  -- a proc cannot be planned, and the game says when it is there (`base`: the moment now, for a simulation)
  if meta.proc and (s.planned or (s.base or s):usable(key) ~= true) then return nil end
  local change, leaves
  if not inForm(meta.form, s.form) then
    change, leaves = wayTo(meta.form, s)
    if not (change or leaves) then return nil end
    -- A stance for a strike you surely cannot pay for there: a second lost, and you stand in the wrong one.
    if change and sp.power and sp.powerKind == s.powerKind and s:powerAtLeast(sp.power) == false then return nil end
  end
  -- A spell that repeats by itself (your wand) reads as "on cooldown" while it
  -- is firing. That is it working, not a reason to stop suggesting it.
  if not meta.auto and s:ready(key) == false then return nil end
  if s:locked(key) then return nil end
  -- "Not usable" in the wrong form is only that. Mana is another matter: that is short in every form.
  if leaves then
    local _, short = s.check.usable(sp.id)
    if short == true then return nil end
  elseif not (meta.auto or change) and s:usable(key, entry.rank) == false then return nil end
  if not fits(entry, s) then return nil end
  if meta.debuff and not entry.always and not s:worthDot(key) then
    s.skippedDot = true
    return nil
  end
  return sp, change
end

-- An entry that is no spell but something to do: "Melee", "Step back", "Other enemy".
local function word(entry, s)
  return { key = "attack", label = entry.label or "Melee", icon = entry.icon or ATTACK_ICON, why = text(entry.why, s),
    filler = true, melee = true, stay = entry.stay }
end

local function step(entry, sp, s, change)
  if change then
    local form, why = s.spells[change], text(entry.why, s)
    return { key = change, label = form.name, icon = form.icon, keybind = s.keys and s.keys[form.name],
      why = "Then " .. sp.name .. (why and ": " .. why or ".") }
  end
  local out = { key = entry.spell, label = sp.name, icon = sp.icon, keybind = s.keys and s.keys[sp.name],
    why = text(entry.why, s), again = entry.again, stay = entry.stay, precast = entry.precast }
  -- `rank = 1`: cast at rank 1 (a pull only has to bring the enemy to you). A macro
  -- writes "Name(Rank 1)", which Forever's /cast accepts (seen in game).
  if entry.rank == 1 and sp.lowest and sp.lowest ~= sp.id then
    out.rank, out.text, out.cost = 1, sp.name .. "(Rank 1)", sp.lowestCost
    out.keybind = s.keys and s.keys[out.text]   -- the spell's own key casts the dearest rank
  end
  if s.check and s.check.repeating and s.meta and s.meta[entry.spell] and s.meta[entry.spell].auto
    and s.check.repeating(sp.id) == true then
    out.running = true
    out.why = text(s.meta[entry.spell].channelWhy, s) or "Firing. Leave it running until something else comes up."
  end
  return out
end

-- only: function(entry), to look at part of the list
local function pick(list, s, only)
  for _, entry in ipairs(list) do
    local sp, change
    if not only or only(entry) then
      if entry.spell then sp, change = allowed(entry, s)
      -- What follows depends on what the player does with it, so it ends the plan and is never in the middle of one.
      elseif not s.planned and fits(entry, s) then
        local out = word(entry, s)
        out.stop, out.stay = true, true
        return out
      end
    end
    if sp then return step(entry, sp, s, change) end
  end
end

Engine.pick = pick

-- A living enemy is targeted. One that belongs to somebody else is none before a fight: mana spent on it
-- brings you nothing. In a fight it may be hitting you.
local function foe(s)
  local t = s.target
  return t ~= nil and t.exists and t.hostile and not t.dead and (s.inCombat or not t.tapped)
end

-- On yourself (a buff, a heal, a totem, a demon, mana back): it needs no enemy.
local function onYou(profile, key)
  local m = profile.spells[key]
  return m ~= nil and (m.self or m.totem or m.summons or m.restores or m.hot) and true or false
end
-- Starts no fight: also a mark that an enemy does not mind (Hunter's Mark).
function Engine.quiet(profile, key)
  local m = profile.spells[key]
  return onYou(profile, key) or m ~= nil and m.mark ~= nil and not m.harm
end

-- Are you the one who starts the fight? Alone always; in a group only as the tank.
function Engine.pullsHere(profile, s) return not s.inGroup or profile.role == "tank" end
local function healsHere(profile, s) return s.inGroup and profile.role == "heal" end
-- What you do in this group: the role the game gave you, else what your profile is for.
function Engine.job(profile, s) return s.givenRole or profile.role end
-- The enemy goes after you and there is a tank who should have it. Only then: of two friends without a
-- tank one always gets hit, and there is nobody to walk to. Two seconds, or the line flickers.
function Engine.chased(profile, s)
  if not s.inGroup or s.tanking ~= true or (s.onYouFor or 0) < 2 or Engine.job(profile, s) == "tank" then return false end
  return s.groupTank == true or s.groupTank == nil and s.place == "party"
end

local function filler(profile, s)
  for _, f in ipairs(profile.filler or {}) do
    if f.spell then
      local sp, change = allowed(f, s)
      if sp then
        local out = step(f, sp, s, change)
        out.filler = true
        return out
      end
    elseif fits(f, s) then
      return word(f, s)
    end
  end
  return word({ why = "Auto attack costs no mana." }, s)
end

-- wait: in a group, until the tank has the enemy. A rule of the engine, so that no profile can forget it. Only
-- an entry with `precast` says itself when to start.
local function opening(profile, s)
  local open = pick(profile.opener, s)
  if open then
    open.why = open.why or "Pull with this."
    if not Engine.pullsHere(profile, s) and not Engine.quiet(profile, open.key) and not open.precast then
      open.wait = true
      open.why = "In a group: let the tank hit it first. Then " .. open.label .. "."
    end
    return open
  end
  local f = filler(profile, s)
  if f.melee and not f.stay and not healsHere(profile, s) then
    f.why = Engine.pullsHere(profile, s) and "Walk in and attack." or "Let the tank pull, then run in and attack."
  end
  return f
end

-- A dead player of your side. "Not an enemy" is not enough: a killed enemy may be called that too,
-- and then no kill would ever be noticed.
function Engine.fallenFriend(t) return t.dead == true and t.player == true and t.friend == true end

-- In a fight without a living enemy targeted: a step on yourself, else a word about the target.
-- `stop` ends the plan here: what follows depends on the enemy you pick.
local function nobody(profile, s)
  local dead = s.target and s.target.exists and s.target.dead and not Engine.fallenFriend(s.target)
  local others = s:enemies() > 0
  -- The fight goes on for a moment after the last enemy died. "Press Tab" would then make a
  -- beginner pull the next one, and spend a totem or a long cooldown on nothing. Mana back is never for nothing.
  local over = not others and s.tracker:sinceDeath(s.now) < 2
  local done = not others and (dead or over) and not healsHere(profile, s)
  local own = pick(profile.priority, s, function(entry)
    return onYou(profile, entry.spell) and (not done or profile.spells[entry.spell].restores ~= nil)
  end) or healsHere(profile, s) and filler(profile, s)
  if own then own.stop = true return own end
  local why = "Press Tab to target the enemy that hits you."
  if over then why = "Wait a moment: the fight is ending."
  elseif dead then why = others and "Press Tab for the next enemy." or "Still being hit? Press Tab to target the enemy." end
  return { key = "target", label = (dead or over) and "It is dead" or "Pick an enemy", icon = ATTACK_ICON, why = why,
    filler = true, melee = true, stop = true }
end

-- You pulled it from afar a moment ago, and nobody else has it: a beginner who walks to it meets it in
-- the middle of the next pack.
local function comes(s)
  if s.inGroup or s.hasPet or s.tanking == false then return nil end
  if s.tracker:justPulled(s.target and s.target.key, s.now) then return "It is coming to you: wait." end
end
-- A bow does not shoot at what stands close. The game only says "out of range", not on which side.
local function tooNear(s, step)
  local sp = s.spells[step.key]
  if not (sp and sp.minRange) then return nil end
  if s.inMelee then return ("Step back: %s needs %d yards."):format(step.label, sp.minRange) end
  return ("Check your distance: %s works from %d to %d yards."):format(step.label, sp.minRange, sp.maxRange)
end
local function closer(step) return "Step closer: " .. step.label .. " does not reach." end

-- Too far away. The step stays: a caster who is told to do something else ends up hitting with his
-- staff. Only a strike gives way to a spell that does reach, for somebody who has both.
-- at: the state the step was chosen in.
local function reach(profile, s, list, step, at)
  if step.running or step.wait or step.stay or onYou(profile, step.key) then return step end
  if step.melee then
    if s.inMelee == false and not healsHere(profile, s) then step.tooFar, step.why = true, comes(s) or "Walk to the enemy." end
    return step
  end
  if s:inRange(step.key) ~= false then return step end
  if profile.spells[step.key].melee then
    local other = pick(list, at, function(entry) return s:inRange(entry.spell) == true end)
    if other then return other end
  end
  step.tooFar, step.why = true, tooNear(s, step) or comes(s) or closer(step)
  return step
end

-- Your enemy casts: what stops that goes before everything else. A change of form costs a second
-- the cast may not last, so a spell that needs none goes first.
local function interrupt(profile, s, at)
  if s.targetCasting ~= true then return nil end
  local function find(change)
    for _, key in ipairs(profile.interrupts) do
      local own = profile.spells[key].interrupt
      local sp, way = allowed({ spell = key, when = type(own) == "function" and own or nil }, at)
      if sp and (way ~= nil) == change and s:inRange(key) ~= false then
        local out = step({ spell = key, why = "The enemy is casting: this stops it." }, sp, at, way)
        out.interrupt = true
        return out
      end
    end
  end
  return find(false) or find(true)
end

local simulate   -- below: the moment after what you are casting now

-- The spell you are casting goes to an enemy you no longer have targeted. A heal or a buff goes to
-- whom you meant all the same: for those this is never asked.
local function elsewhere(s, meta)
  local c, t = s.casting, s.target
  return (meta.harm or meta.debuff or meta.mark) and c.target ~= nil and t ~= nil and t.key ~= nil and c.target ~= t.key or false
end

-- The fight has begun for this enemy, though the game does not say so yet: your pull is on its
-- way, or the tank has it.
local function begun(profile, s)
  local c, t = s.casting, s.target
  local meta = c and profile.spells[c.key]
  return s.tracker:pulled(t.key, s.now) or (meta and (meta.harm or meta.debuff) and not elsewhere(s, meta)) or (s.inGroup and t.fighting == true)
end

-- In combat: the priority list. Out of combat with an enemy targeted: the opener. A friend
-- targeted: what you can do for him.
function Engine.next(profile, s)
  local enemy, c = foe(s), s.casting
  if not (s.inCombat or enemy or s.friend) then return nil end
  if c and c.channel then
    local meta = profile.spells[c.key]
    return { key = c.key, label = c.name, icon = c.icon, running = true, channel = true,
      why = text(meta and meta.channelWhy, s) or "Channelling: let it finish. Another spell now cuts it off." }
  end
  local at = c and simulate(profile, s) or s
  if s.friend then
    local step = Engine.friendStep(profile, at) or pick(profile.support, at)
    if step then
      step.stop, step.friend = true, true
      if s:inRange(step.key) == false then step.tooFar, step.why = true, closer(step) end
      return step
    end
    if not s.inCombat then return nil end
  end
  if not enemy then return nobody(profile, s) end
  if s.inCombat or begun(profile, s) then
    local step = interrupt(profile, s, at)
    if step then return step end
    step = pick(profile.priority, at) or filler(profile, at)
    s.skippedDot = at.skippedDot
    -- The cast before this one was resisted and the coach wants it again: say so.
    local missed = s:justMissed()
    if missed and not missed.immune and step.key == missed.name then
      step.retry = true
      step.why = ("%s %s. Cast it again."):format(step.label, missed.how)
    end
    return reach(profile, s, profile.priority, step, at)
  end
  return reach(profile, s, profile.opener, opening(profile, at), at)
end

---------------------------------------------------------------------------
-- The chain: what follows, assuming you press each step
---------------------------------------------------------------------------

local STEP, FAST_STEP = 1.5, 1   -- seconds one press takes at least (the global cooldown); of a spell paid with energy
local ENERGY = 10                -- energy that comes back a second. Rage comes from hits: nobody can plan it
local SWING = 3.5                -- seconds between swings while the weapon's speed is unknown

local Sim = {}
-- left: seconds until it goes off, for the cast you are in the middle of; away: that one goes to
-- another enemy, so here it only takes time and mana
function Sim:pressed(key, cost, left, away)
  local meta = self.profile.spells[key]
  -- The plan spends mana as it goes: a step it cannot afford any more drops out.
  if self.mana then
    local sp = self.spells[key]
    self.mana = math.max(0, self.mana - (cost or sp and sp.cost or 0)) + (meta and meta.restores or 0) * self.manaMax
    if self.mana > self.manaMax then self.mana = self.manaMax end
    self:newMana()
  end
  local sp = self.spells[key] or {}
  meta = meta or {}
  local goesOff = left or meta.cast or sp.cast or 0
  local at = self.now + goesOff
  if not away then
    self.virtual[key] = (self.virtual[key] or 0) + 1
    self.virtualAt[key] = at
  end
  if meta.totem then self.virtualTotems[meta.totem] = true end   -- "all" too
  if meta.cd then self.virtualCd[meta.cd == true and key or meta.cd] = at + (self:cooldown(key) or math.huge) end
  if not away then self:affect(key, meta, at) end
  local step = (meta.offGcd or meta.queued) and 0 or sp.powerKind == "energy" and FAST_STEP or STEP
  self:advance(left or math.max(step, goesOff, meta.channel or 0))
end
-- What a cast at that moment changes: the timers it starts and ends, your form, points and power.
function Sim:affect(key, meta, at)
  local lasts = self:duration(key)   -- before the points it depends on are gone
  if lasts then self.virtualEnds[key] = at + lasts end
  for other, m in pairs((meta.slot or meta.one) and self.profile.spells or {}) do
    if other ~= key and (meta.slot and m.slot == meta.slot or meta.one and m.one == meta.one) then self.virtualEnds[other] = 0 end
  end
  local other, seconds = self:shortens(key)
  if other then self.virtualEnds[other] = self.now + math.max(0, self:hotLeft(other) - seconds) end
  if meta.builds then self.points = math.min(5, self.points + (self:builds(key) or 1)) elseif meta.spends then self.points = 0 end
  local sp = self.spells[key]
  if self.power and sp and sp.power then self.power = math.max(0, self.power - sp.power) end
  if meta.isForm == "stealth" then self.stealthed = true
  elseif meta.isForm then self.form, self.power = meta.isForm, false
  elseif not inForm(meta.form, self.form) then self.form = "none" end
  if not Engine.quiet(self.profile, key) or meta.builds or meta.spends then self.stealthed = false end
end
-- The same width of line as the ring uses, or the plan promises a spell the ring does not give yet.
function Sim:newMana()
  self.manaPct = self.mana / self.manaMax * 100
  self.manaLevel = ns.Mana.level(self.manaPct, self.profile.mana or {}, self.manaLevel, self.manaPad)
end
function Sim:advance(seconds)
  self.now = self.now + seconds
  self.fightTime = self.fightTime + seconds
  if self.power then self.power = math.min(self.maxPower or 100, self.power + ENERGY * seconds) end
end
-- Time passes with nothing cast (the wand, a melee swing): mana comes back
-- once five seconds have passed since the last spell, at the rate the count uses.
function Sim:wait(seconds)
  if self.mana and seconds > 5 then
    self.mana = math.min(self.manaMax, self.mana + (seconds - 5) * (self.manaRegen or ns.Mana.FALLBACK_REGEN * self.manaMax))
    self:newMana()
  end
  self:advance(seconds)
end
function Sim:debuffLeft(key)
  local ends = self.virtualEnds[key]
  return ends and math.max(0, ends - self.now) or State.debuffLeft(self, key)
end
function Sim:hotLeft(key)
  local ends = self.virtualEnds[key]
  return ends and math.max(0, ends - self.now) or State.hotLeft(self, key)
end
function Sim:stacks(key)
  local ends, meta = self.virtualEnds[key], self.profile.spells[key]
  if not ends then return State.stacks(self, key) end
  return ends > self.now and math.min(meta.stacks or 1, self.base:stacks(key) + (self.virtual[key] or 0)) or 0
end
function Sim:timeOnTarget()
  local real = self.base:timeOnTarget()
  return real + (self.now - self.base.now)
end
-- A buff on yourself pressed earlier in this plan is up from then on, for as long as it lasted before the fight.
function Sim:buffLeft(keyOrName)
  local at, ends = self.virtualAt[keyOrName], self.virtualEnds[keyOrName]
  if ends then return math.max(0, ends - self.now) end
  if not at then return State.buffLeft(self, keyOrName) end
  local sp = self.spells[keyOrName]
  local b = self.buffs and self.buffs[sp and sp.name or keyOrName]
  return b and b.lasts and math.max(0, at + b.lasts - self.now) or math.huge
end
function Sim:totemUp(element)
  if self.virtualTotems[element] or self.virtualTotems.all then return true end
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
  local every = self.swingSpeed or SWING
  if self.virtualAt[key] then return math.floor((self.now - self.virtualAt[key]) / every) end
  return base + math.floor((self.now - self.base.now) / every)
end
-- Rage that comes in is unknown, so in a plan it is always enough.
function Sim:powerAtLeast(n) return not self.power or self.power >= n end
function Sim:queued(key)
  local at, every = self.virtualAt[key], self.swingSpeed or SWING
  if at then return self.now - at < every end
  return self.base:queued(key) == true and self.now - self.base.now < every
end
function Sim:lit(key)
  if self.virtualAt[key] then return false end
  return self.base:lit(key)
end
function Sim:instant(key)
  if self.virtualAt[key] then return false end
  return self.base:instant(key)
end
function Sim:usable(key, rank)
  local sp, meta = self.spells[key], self.profile.spells[key]
  if not sp then return false end
  if self.mana and (rank == 1 and sp.lowestCost or sp.cost or 0) > self.mana then return false end
  if sp.power and not self:powerAtLeast(sp.power) then return false end
  -- "No" now can be the rage, the form or the stealth of this moment: the plan keeps count of those itself.
  if sp.power or meta and (meta.form or meta.stealth) then return nil end
  -- ...and the same for a Seal that the plan puts on first
  for other, m in pairs(meta and meta.needsOne and self.profile.spells or {}) do
    if m.one == meta.needsOne and self.virtual[other] then return nil end
  end
  return self.base:usable(key, rank)
end
function Sim:ready(key)
  local meta = self.profile.spells[key]
  local back = meta and meta.cd and self.virtualCd[meta.cd == true and key or meta.cd]
  if back then return self.now >= back end   -- pressed in this plan
  -- not pressed in this plan: a cooldown counted from your own casts runs out as the plan goes on
  -- (unless the game says it is ready now: a reset)
  local left = self.base:ready(key) ~= true and self.base:cooldownLeft(key) or nil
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
  return sim.base[k]
end }

function simulate(profile, s)
  local c = s.casting
  local casts = c and profile.spells[c.key] or {}
  local sim = { base = s, profile = profile, virtual = {}, virtualAt = {}, virtualEnds = {}, virtualTotems = {}, virtualCd = {},
    now = s.now, inCombat = s.inCombat or casts.harm or casts.debuff ~= nil, fightTime = s.inCombat and (s.fightTime or 0) or 0, manaLevel = s.manaLevel, manaPct = s.manaPct,
    points = s:comboPoints(), power = s.powerKind == "energy" and s.power or false, targetCasting = false }
  if s.usesMana and s.manaPct and s.manaMax and s.manaMax > 0 then
    sim.manaMax = s.manaMax
    sim.mana = s.manaPct / 100 * s.manaMax
  end
  setmetatable(sim, SIM_META)
  -- a channel was counted when it began; a cast counts when it goes off
  if c and c.channel then
    -- the count only has what this channel gave so far: the rest comes too
    if sim.mana and casts.restores and casts.channel then
      sim.mana = math.min(s.manaMax, sim.mana + casts.restores * s.manaMax * math.min(1, (c.left or 0) / casts.channel))
      sim:newMana()
    end
    sim:advance(c.left or 0)
  elseif c then sim:pressed(c.key, nil, c.left or 0, elsewhere(s, casts)) end
  return sim
end

-- When the filler is all that is left: the next moment something better
-- comes up again (a damage-over-time spell running out).
local function later(profile, s, sim)
  local times = {}
  for _, d in ipairs(s.tracker:dotsOn(s.target and s.target.key, sim.now)) do
    if not sim.virtualAt[d.name] then times[#times + 1] = sim.now + d.left end
  end
  for _, ends in pairs(sim.virtualEnds) do
    if ends > sim.now then times[#times + 1] = ends end
  end
  for _, back in pairs(sim.virtualCd) do
    if back > sim.now and back < math.huge then times[#times + 1] = back end
  end
  for key, meta in pairs(profile.spells) do
    local sp = sim.spells[key]
    -- the moments a spell with a known cooldown is back (a shock, Stormstrike)
    local left = meta.cdTime and sp and sim.base:ready(key) ~= true and sim.base:cooldownLeft(key)
    if left and left > 0 then times[#times + 1] = s.now + left end
    -- a buff of before this plan runs out
    left = meta.buff and sp and not sim.virtualEnds[key] and sim:buffLeft(key)
    if left and left > 0 and left < math.huge then times[#times + 1] = sim.now + left end
    -- a totem of before this plan ends
    local totem = meta.totem and not (sim.virtualTotems[meta.totem] or sim.virtualTotems.all) and s.tracker.totems[meta.totem]
    if totem and totem.expires > sim.now then times[#times + 1] = totem.expires end
    -- there is energy enough again
    local short = sim.power and sp and sp.power and sp.power - sim.power or 0
    if short > 0 then times[#times + 1] = sim.now + short / ENERGY end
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

-- How often the plan casts the same spell in a row before it looks no further. A spell with no
-- end of its own (Drain Life) would go on for ever, and the ring only has room for what is new.
local IN_A_ROW = 2

-- Up to `max` steps. Step 1 is what Engine.next shows; with nothing targeted
-- out of combat it is the plan for your next pull. A step with `inSeconds`
-- is not due yet: it comes up again in that many seconds. A spell you cast twice in a row is
-- one step. A step more than SOON away is left out: "Searing Totem in 591s" is nothing to get ready for.
-- `known` is Engine.next(profile, s) when the caller already has it (it is not worked out twice).
local SOON = 30
function Engine.chain(profile, s, max, known)
  max = max or 3
  local steps = {}
  local first = known or Engine.next(profile, s) or opening(profile, s)
  local sim = simulate(profile, s)
  sim.planned, sim.inCombat = true, true   -- a plan plays the fight, also the one for your next pull
  local current = first
  local opening = not s.inCombat and not (foe(s) and begun(profile, s))
  while current and #steps < max do
    steps[#steps + 1] = current
    if current.stop then break end
    if current.filler then
      local again = #steps < max and s.inCombat and later(profile, s, sim)
      if again and again.inSeconds <= SOON then steps[#steps + 1] = again end
      break
    end
    if not current.channel then sim:pressed(current.key, current.cost) end
    -- Before the pull, a totem or a buff on yourself does not start the fight:
    -- the plan goes on with the pull list (the next totem, then the pull spell).
    local nextStep
    local meta = profile.spells[current.key]
    if opening and meta and Engine.quiet(profile, current.key) then
      nextStep = pick(profile.opener, sim)
    else
      opening = false
    end
    nextStep = nextStep or pick(profile.priority, sim) or filler(profile, sim)
    -- An entry with `again` (Arcane Blast, a few times in a row) is shown each time.
    local times = 1
    while nextStep.key == current.key and not nextStep.again do
      if times >= IN_A_ROW then return steps end
      times = times + 1
      sim:pressed(nextStep.key, nextStep.cost)
      nextStep = pick(profile.priority, sim) or filler(profile, sim)
    end
    if times > 1 then nextStep.inSeconds = sim.now - s.now end
    current = nextStep
  end
  return steps
end

-- The moment before your next pull: nothing cast yet, every short cooldown back, no enemy. Your
-- totems, buffs and long cooldowns are what they are. The last fight must not shape this plan: a
-- moment later all of that is ready again. The price: a short wait that really carries over (15 seconds
-- between two Power Word: Shields) is not in it. The ring, once an enemy is targeted, goes by the real times.
local LONG_COOLDOWN = 30
local function nextFight(s)
  local function long(key)
    local seconds = s:cooldown(key)
    return not seconds or seconds > LONG_COOLDOWN
  end
  local lastCast = {}
  for key, at in pairs(s.tracker.lastCast) do
    local meta = s.meta and s.meta[key]
    if s:cooldown(key) and long(key) or meta and meta.totem then lastCast[key] = at end   -- a totem still stands there
  end
  return setmetatable({
    -- false, not nil: these hide the real ones
    tracker = setmetatable({ fight = false, lastMiss = false, lastCast = lastCast, pre = {}, dots = {}, immune = {}, points = {} }, { __index = s.tracker }),
    casting = false, inCombat = false, fightTime = 0, target = { exists = false, key = "plan" }, friend = false, planned = true,
    points = 0, fighting = 0, targetCasting = false, tanking = not s.inGroup or s.role == "tank",
    power = s.powerKind == "energy" and (s.maxPower or 100) or false,
    manaLevel = s.manaPct and s.manaLevel or "high", manaPct = s.manaPct or 100, manaPad = ns.Mana.FIGHT_PAD,
    ready = function(_, key)
      if s.spells[key] and not long(key) then return true end
      return s:ready(key)
    end,
  }, { __index = s })
end

-- The plan for your next pull: the same steps the ring would walk through, ending with the
-- filler, on the mana you have now (full when that is unknown): on low mana it reaches the
-- wand or Life Tap sooner.
function Engine.plan(profile, s, max) return Engine.chain(profile, nextFight(s), max or 8) end

---------------------------------------------------------------------------
-- Live advice line
---------------------------------------------------------------------------

local GENERIC_ADVICE = {
  low = "Mana low: stop the extra spells. Let your free attacks finish the enemy, then drink.",
  medium = "Mana half: use your main spells only.",
}

function Engine.advice(profile, s)
  if s.inCombat and s.barPage and s.barPage ~= 1 then
    return ("Your main bar is on page %d, so your buttons look gone. Press the small arrow beside it until it says 1."):format(s.barPage)
  end
  if s.inCombat and Engine.chased(profile, s) then
    return Engine.job(profile, s) == "heal" and "It attacks you: walk to the tank." or "It attacks you: stop for a moment and walk to the tank."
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

local function battleground(s) return s.place == "pvp" or s.place == "arena" end   -- another way back, and no pull to blame

-- You are dead: what to do now. Unknown whether you released your spirit already: the first line fits both.
function Engine.wayBack(s)
  if s.hardcore == true then
    return "In Hardcore, death is final here. You can move this character to another kind of realm, and there it can live again: look on the character screen."
  end
  if battleground(s) then return "You are dead." end
  if s.ghost then
    return "Walk to your body: it is on the map. The Spirit Healer costs 25% of the durability of all your gear"
      .. (s.level > 10 and ", and leaves you weak for some minutes." or ".")
  end
  if s.selfRes then return ("You can come back to life right here: click \"%s\" in the game's window."):format(s.selfRes) end
  for _, class in ipairs({ "PRIEST", "PALADIN", "SHAMAN", "DRUID" }) do
    if s:groupHas(class) then return "Wait a moment: somebody may bring you back. Is everybody dead? Then release your spirit and walk to your body." end
  end
  return "Release your spirit, then walk to your body."
end

-- Why you died, as one thing to do differently. nil: nothing the coach can know, as in a group, where
-- others choose what is pulled.
local COUNT = { [2] = "Two", [3] = "Three", [4] = "Four", [5] = "Five" }
local function whyDied(fight, s)
  if not fight.died or fight.player or battleground(s) then return nil end
  if s.inGroup then return fight.chased and "It attacked you, not the tank. When it turns to you, stop at once and walk to the tank." or nil end
  if fight.most >= 2 then
    return (fight.unsure and "Probably several" or COUNT[fight.most] or "Many") .. " enemies at once. Pull one from far away and let it come to you."
  end
  if fight.elite then return "An elite: bring a friend." end
  local level = fight.targetLevel
  if level and (level < 0 or level - s.level >= 3) then
    return (level < 0 and "It was far above your level." or ("It was %d levels above you."):format(level - s.level)) .. " Pick one of your own level."
  end
  if s.usesMana and fight.startPct and fight.startPct < 60 then
    return ("You started with %d%% of your mana. Drink first."):format(math.floor(fight.startPct))
  end
  return "Leave sooner next time: walk away while you still have a third of your health."
end

local function fmtTime(sec) return ("%ds"):format(math.floor(sec + 0.5)) end

-- Returns { headline = "...", casts = "...", tips = { ... }, goal = "...", note = "...", cause = "why you died" }.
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
  out.cause = whyDied(summary, s)
  add(out.cause)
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
    if profile.power == "mana" and top and summary.spent > 0 and top.mana >= summary.spent * 0.5 and summary.endPct and summary.endPct < 40 then
      local meta = profile.spells[top.name]
      if not (meta and meta.core) then
        local free = profile.freeDamage == nil and "your attacks" or text(profile.freeDamage, s)
        -- a wand is bought some levels in: until then the ring itself tells him to keep casting
        if free and not (s.hasWand == false and free:find("wand", 1, true)) then
          add(("Most of your mana went on %s. Use it less and let %s do the work."):format(label(top.name), free))
        end
      end
    end
    if summary.endPct and summary.endPct < 30 then add(text(profile.restHint, s) or "Drink before the next pull.") end
  end
  -- the goal: the first tip about your play (a resist note is about the enemy, not a habit)
  for _, tip in ipairs(out.tips) do
    if tip ~= out.note then out.goal = tip break end
  end
  return out
end
