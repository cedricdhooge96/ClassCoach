-- Hunter profiles for WoW Forever, client build 71619 with the hotfixes up to 23 December 2026.
-- What each claim rests on is in `sources`; "one source" below marks what only one guide says.
-- Older guides are wrong on four points since the hotfixes of 10 November to 18 December: low ranks of
-- Arcane Shot save no mana, Volley has a cooldown of 30 seconds, Strider Kick shares one with Aimed Shot
-- and Multi-Shot, and Arcane Shot hits 30% less hard, so it comes last everywhere.
--
-- The addon cannot see your pet's health, so the ring never asks for Mend Pet.
local _, ns = ...

local Kit = ns.Kit
local n, tough = Kit.count, Kit.tough
local join = Kit.join

---------------------------------------------------------------------------
-- Questions about the moment
---------------------------------------------------------------------------

-- It was next to you moments ago.
local function justNear(s)
  for _, key in ipairs({ "Raptor Strike", "Mongoose Bite", "Disengage", "Wing Clip", "Intimidation" }) do
    if s:sinceCast(key) < 8 then return true end
  end
  return s:debuffUp("Wing Clip")
end
-- Between melee and 8 yards nothing hits. "Out of range" alone does not say too close or too far. It is too
-- close when the enemy was next to you, when it runs at you (you were in range to start the fight), or when
-- the hawk, which needs no distance, does reach.
local function between(s)
  return s.inMelee == false and s:inRange("Auto Shot") == false
    and (justNear(s) or s.inCombat and s.tanking == true or s:inRange("Summon Hawk") == true)
end
-- Stopping at 8 yards wastes the slow: the enemy is back before the first shot. Four seconds win about 14 yards.
local function leaving(s) return s:debuffUp("Wing Clip") and s:sinceCast("Wing Clip") < 4 and s.tanking ~= false end
-- In a group every shot keeps the enemy on you.
local function chased(s) return s.inGroup and s.tanking == true end
-- Unknown counts as room: the pull plan is made without an enemy.
local function room(s) return s.inMelee ~= true and not between(s) and not leaving(s) end
local function far(s) return room(s) and not chased(s) end
-- The enemy stands next to you and is not known to be busy with your pet or the tank.
local function onYou(s) return s.inMelee == true and s.tanking ~= false end
-- Not in a plan (it has no enemy): these long cooldowns would block the smart key.
local function big(s) return s.target ~= nil and s.target.exists == true and tough(s) and not chased(s) or false end
-- Your pet lost this one. Not in a plan, where every enemy counts as yours.
local function lost(s) return s.tanking == true and s.target ~= nil and s.target.exists == true end
local function lone(s) return (s:talent("Lone Wolf") or 0) > 0 end
-- Survival fights in melee from the talent on that makes it worth it; before, it shoots like the others.
local function fighter(s) return s:known("Strider Kick") end
local function shooter(s) return not fighter(s) end
-- One shot on the way in, or again when the enemy got away. The plan never knows where you stand.
local function runningIn(s, key) return s.inMelee == false or s.inMelee == nil and s:castsOnTarget(key) == 0 end

-- Are two of your hawks out, with more than 6 seconds left? Only the last cast of a spell is remembered,
-- so this rests on the round the guides play (hawk, hawk, Arcane Shot): the last hawk must have more than
-- 6 of its 18 seconds left, and when Arcane Shot came between the last two, the first of them is gone.
local function twoHawks(s)
  local hawk, arcane = s:sinceCast("Summon Hawk"), s:sinceCast("Arcane Shot")
  return s:stacks("Summon Hawk") >= 2 and hawk < 12 and not (arcane > hawk and arcane - hawk < 10)
end
-- Maxroll: Arcane Shot instead when the enemy dies within 12 seconds. The hawk needs its time.
local function hawkPays(s)
  return tough(s) or not s.killTime or s.killTime >= 12 or s:timeOnTarget() > s.killTime
end
local function hawkDue(s) return hawkPays(s) and not twoHawks(s) and not chased(s) end

---------------------------------------------------------------------------
-- Spells
---------------------------------------------------------------------------

local function trapTime(s) return 30 * (1 - 0.2 * (s:talent("Survivalist's Discipline") or 0)) end

local SPELLS = {
  ["Auto Shot"]       = { auto = true, harm = true, core = true },
  ["Raptor Strike"]   = { melee = true, harm = true, queued = true, offGcd = true, core = true },
  ["Serpent Sting"]   = { debuff = 15, slot = "sting", harm = true, core = true },
  ["Scorpid Sting"]   = { mark = 20, slot = "sting", harm = true },
  ["Viper Sting"]     = { mark = 8, slot = "sting", harm = true },
  ["Hunter's Mark"]   = { mark = 120 },
  ["Arcane Shot"]     = { core = true, cd = "arcane", harm = true, cdTime = function(s) return 6 - 0.3 * (s:talent("Improved Arcane Shot") or 0) end },
  -- `mark`, although the hawk is no effect on the enemy: it is the one way to count two of them
  ["Summon Hawk"]     = { cd = "arcane", mark = 18, stacks = 2, harm = true, core = true },
  ["Concussive Shot"] = { harm = true },
  ["Aimed Shot"]      = { cd = "aimed", harm = true, travel = true, core = true },
  ["Multi-Shot"]      = { cd = "aimed", harm = true },
  ["Strider Kick"]    = { cd = "aimed", harm = true, melee = true, core = true },
  ["Sniper Shot"]     = { harm = true, travel = true, core = true },
  ["Volley"]          = { harm = true, channel = 6 },
  ["Mongoose Bite"]   = { harm = true, melee = true, proc = true, core = true },
  ["Wing Clip"]       = { harm = true, melee = true, mark = 10 },
  ["Disengage"]       = { harm = true, melee = true },
  ["Rapid Fire"]      = { self = true, offGcd = true, cdTime = function(s) return 300 - 60 * (s:talent("Rapid Killing") or 0) end },
  ["Bestial Wrath"]   = { self = true, offGcd = true, needsPet = true },
  -- as an interrupt: one source (Icy Veins). The stun comes with your pet's next hit, so a short cast can still get through
  ["Intimidation"]    = { harm = true, needsPet = true, interrupt = true },
  ["Feign Death"]     = { self = true, offGcd = true },
  -- `harm`, although they lie at your feet: without an enemy there is no reason to lay one
  ["Immolation Trap"] = { cd = "trap", harm = true, cdTime = trapTime },
  ["Explosive Trap"]  = { cd = "trap", harm = true, cdTime = trapTime },
  ["Freezing Trap"]   = { cd = "trap", harm = true, cdTime = trapTime },
  ["Frost Trap"]      = { cd = "trap", harm = true, cdTime = trapTime },
  ["Aspect of the Monkey"]  = { self = true, one = "aspect" },
  ["Aspect of the Hawk"]    = { self = true, one = "aspect" },
  ["Aspect of the Beast"]   = { self = true, one = "aspect" },
  ["Aspect of the Cheetah"] = { self = true, one = "aspect" },
  ["Aspect of the Pack"]    = { self = true, one = "aspect" },
  ["Aspect of the Wild"]    = { self = true, one = "aspect" },
  ["Trueshot Aura"]   = { buff = 1800 },
  ["Mend Pet"]        = { self = true, needsPet = true, channel = 5 },
  ["Call Pet"]        = { self = true },
  ["Revive Pet"]      = { self = true },
  ["Feed Pet"]        = { self = true },
  ["Track Beasts"]    = { self = true, one = "tracking" },
  ["Track Humanoids"] = { self = true, one = "tracking" },
  ["Track Undead"]    = { self = true, one = "tracking" },
  ["Track Elementals"] = { self = true, one = "tracking" },
  ["Track Demons"]    = { self = true, one = "tracking" },
  ["Track Giants"]    = { self = true, one = "tracking" },
  ["Track Dragonkin"] = { self = true, one = "tracking" },
}

---------------------------------------------------------------------------
-- Steps that more than one spec takes
---------------------------------------------------------------------------

-- The same step, only while `cond` holds as well.
local function only(cond, entry)
  local out = {}
  for field, value in pairs(entry) do out[field] = value end
  out.when = function(s) return cond(s) and (not entry.when or entry.when(s)) end
  return out
end

local FEIGN = { spell = "Feign Death", when = chased,
  why = "It attacks you. Play dead: it goes back to the tank. Then stand up and go on." }
local RAPID_FIRE = { spell = "Rapid Fire", when = function(s) return big(s) and (fighter(s) and s.inMelee ~= false or shooter(s) and far(s)) end,
  why = "A tough fight: you attack 40% faster for 15 seconds." }
-- Alone, an enemy that joined the fight: nothing else sends your pet at it (Maxroll: "Send pet to additional targets").
local function newcomer(s) return not s.inGroup and s.hasPet == true and s.fightTime - s:timeOnTarget() > 5 end
-- The mark helps shots only; next to the enemy it is worth it with Expose Prey, which needs a marked enemy.
local function markPays(s) return shooter(s) or (s:talent("Expose Prey") or 0) > 0 and s.manaLevel ~= "low" end
local MARK = { spell = "Hunter's Mark", when = function(s) return not s:debuffUp("Hunter's Mark") and (newcomer(s) or big(s) and markPays(s)) end,
  why = function(s)
    if newcomer(s) then return "A new enemy: send your pet at this one too. CC Pull does both." end
    return fighter(s) and "Your hits on a marked enemy can light up Mongoose Bite." or "A tough enemy without your mark: all your shots at it hit harder."
  end }
-- The pet waited for the tank; this is the first step that can tell you to send it.
local function sendPet(s)
  return s.inGroup and s.hasPet and s:castsOnTarget("Serpent Sting") == 0 and " Send your pet in now: CC Shoot does that." or ""
end
-- Before Arcane Shot once per enemy: the mana is for the next one, and the smart key would hold nothing but Stings.
local STING = { spell = "Serpent Sting",
  when = function(s) return far(s) and not s:debuffUp("Serpent Sting") and (s:known("Arcane Shot") or s:castsOnTarget("Serpent Sting") == 0) end,
  why = function(s) return "Poison: it keeps hurting for 15 seconds, for little mana." .. sendPet(s) end }
local MULTI = { spell = "Multi-Shot", mana = "medium", enemies = 2, when = far, why = "More than one enemy: this hits up to three at once." }
-- alone, all of them would come to you
local VOLLEY = { spell = "Volley", mana = "medium", enemies = 3, when = function(s) return s.inGroup and far(s) end,
  why = "Three or more enemies: aim it at the middle of them and stand still for 6 seconds." }
local AIMED = { spell = "Aimed Shot", mana = "medium", when = function(s) return far(s) and s:enemies() < 2 end,
  why = "A very hard shot. Stand still for it." }
local HAWK = { spell = "Summon Hawk", mana = "medium", when = hawkDue,
  why = function(s) return s:stacks("Summon Hawk") == 0 and "A hawk fights for you for 18 seconds. Two can be out." or "One more hawk: keep two of them out." end }
-- From Aimed Shot on it is what you leave out first (Icy Veins: only when "capped on mana").
local ARCANE = { spell = "Arcane Shot", mana = "medium",
  when = function(s)
    if not far(s) or s:known("Aimed Shot") and s.manaLevel ~= "high" then return false end
    return not s:known("Summon Hawk") or not hawkPays(s) or twoHawks(s)
  end,
  why = function(s)
    if not s:known("Summon Hawk") then return "Instant damage, also while you walk." end
    return hawkPays(s) and "Two hawks are out, so shoot this one instead of a third." or "Your enemies die fast, too fast for a hawk: shoot this instead."
  end }
-- Without a pet to hold it, or when your pet lost it (Warcraft Tavern): it buys one or two more shots.
local CONCUSSIVE = { spell = "Concussive Shot",
  when = function(s)
    return room(s) and not s:debuffUp("Wing Clip") and s:castsOnTarget("Concussive Shot") == 0
      and (lost(s) or s.tanking ~= false and not s.inGroup and s.hasPet ~= true)
  end,
  why = function(s) return s.inGroup and "It runs at you: slow it, then run to the tank." or "It runs at you: this slows it, so you get more shots." end }

-- The enemy reached a Hunter who shoots. Disengage before Wing Clip: one source (Icy Veins, all three
-- leveling pages); the others go straight to Wing Clip.
local DISENGAGE = { spell = "Disengage",
  when = function(s) return onYou(s) and (chased(s) or (s.hasPet == true or s.inGroup) and s:castsOnTarget("Disengage") == 0) end,
  why = function(s) return s.inGroup and "Makes it turn back to the tank." or "Makes it turn back to your pet. Then walk back and shoot." end }
local REACHED = {
  { spell = "Raptor Strike", when = function(s) return onYou(s) and not chased(s) end, why = "It is next to you, too close to shoot. Hit back: this goes with your next swing." },
  { spell = "Explosive Trap", mana = "high", enemies = 3, when = function(s) return s.inGroup and s.inMelee == true and not chased(s) end,
    why = "You stand in the middle of them: burn them all." },
  { spell = "Intimidation", when = function(s) return onYou(s) and not s.inGroup end, why = "Your pet stuns it and makes it angry at the pet. Then walk back and shoot." },
  DISENGAGE,
  { spell = "Wing Clip", when = function(s) return onYou(s) and s:debuffLeft("Wing Clip") == 0 end,
    why = function(s) return chased(s) and "Slows it for 10 seconds: now run to the tank." or "Slows it for 10 seconds: run away from it, then shoot again." end },
}

local SHOOT = { spell = "Auto Shot", when = far, why = "Stand still: your weapon shoots by itself, for free." }
-- From an enemy that is after you only just after Wing Clip: at full speed it keeps up, and later
-- the ring would change its mind at every yard around the eighth.
local STEP_BACK = { label = "Step back", stay = true, icon = "Interface\\Icons\\Ability_Hunter_Pet_Goto",
  when = function(s)
    return leaving(s) or s.tanking == false and (between(s) or s.inMelee == true) or s.tanking == nil and between(s)
  end,
  why = function(s)
    return leaving(s) and "It is slow now: run away for 4 seconds, then turn and shoot." or "You are too close to shoot. Walk back a few steps, then shoot on."
  end }
-- One source (Icy Veins): "always run a loose target back to your tank".
local RUN = { label = "Run to the tank", stay = true, icon = "Interface\\Icons\\Ability_Hunter_Pet_Goto", when = function(s) return shooter(s) and chased(s) end,
  why = "It attacks you. Stop shooting and run to the tank, so that he can take it." }
local SWING = { label = "Melee", why = "Too close to shoot: hit it with your weapon." }
local SHOOTER_FILLER = { RUN, SHOOT, STEP_BACK, SWING }

local PULL_MARK = { spell = "Hunter's Mark", when = function(s) return not s:debuffUp("Hunter's Mark") end,
  why = function(s)
    return s.hasPet and not s.inGroup and "All shots at it hit harder. Send your pet in too: CC Pull does both." or "First your mark: all shots at it hit harder."
  end }
local PULL_STING = { spell = "Serpent Sting", why = function(s)
  return s.hasPet and "Let your pet hit it twice, then poison the enemy from far away." or "Start from as far away as you can: it hurts all the way to you."
end }
local PULL_SHOT = { spell = "Auto Shot",
  why = function(s) return fighter(s) and "One free shot, then run in." or "Start from as far away as you can and stand still: you shoot by yourself." end }

---------------------------------------------------------------------------
-- Before the fight
---------------------------------------------------------------------------

local TRACK = { Beast = "Track Beasts", Humanoid = "Track Humanoids", Undead = "Track Undead", Elemental = "Track Elementals", Demon = "Track Demons",
  Giant = "Track Giants", Dragonkin = "Track Dragonkin" }

local ASPECT_ROWS = {
  { "Aspect of the Hawk", "From level 10, whenever you fight with your bow or gun: your shots hit harder." },
  { "Aspect of the Beast", "From level 30, only as Survival, when you fight in melee: your swings hit harder." },
  { "Aspect of the Monkey", "Levels 4 to 9, before you have a pet. Later only when enemies keep hitting you: you dodge more." },
  { "Aspect of the Cheetah", "From level 20, only to travel: you run 30% faster, but a hit makes you slow. Change back before a fight." },
  { "Aspect of the Pack", "From level 40, to travel with your group: everybody runs faster, but whoever gets hit becomes slow." },
  { "Aspect of the Wild", "From level 46, against enemies that hurt with Nature magic: your group takes less of it." },
}
-- pickTrap: which trap serves this spec now
local function choices(pickTrap)
  return {
    { id = "aspect", name = "Aspect",
      of = { "Aspect of the Hawk", "Aspect of the Beast", "Aspect of the Monkey", "Aspect of the Cheetah", "Aspect of the Pack", "Aspect of the Wild" },
      pick = function(s)
        if fighter(s) and s:known("Aspect of the Beast") then return "Aspect of the Beast", "You fight in melee: your swings hit harder." end
        if s:known("Aspect of the Hawk") then return "Aspect of the Hawk", "Your shots hit harder." end
        return "Aspect of the Monkey", "No pet yet, so enemies hit you: you dodge more of it."
      end,
      -- on the road the fast ones are right; with an enemy in front of you they are not
      also = function(s) return not (s.target and s.target.exists and s.target.hostile) and { "Aspect of the Cheetah", "Aspect of the Pack" } or nil end,
      rows = ASPECT_ROWS, note = "One Aspect at a time. It stays on until you cast another one." },
    { id = "sting", name = "Sting", kind = "info", of = { "Serpent Sting", "Scorpid Sting", "Viper Sting" },
      pick = function() return "Serpent Sting", "The only one that does damage." end,
      rows = {
        { "Serpent Sting", "Almost always: damage over 15 seconds." },
        { "Scorpid Sting", "From level 22, only when a boss hits your tank hard: it misses a little more." },
        { "Viper Sting", "From level 36, against an enemy that lives from its mana: it drains it." },
      }, note = "One Sting from you on each enemy: a new one replaces it." },
    { id = "trap", name = "Trap", kind = "info", of = { "Immolation Trap", "Explosive Trap", "Freezing Trap", "Frost Trap" }, pick = pickTrap,
      rows = {
        { "Immolation Trap", "One enemy next to you: it burns for 15 seconds." },
        { "Explosive Trap", "From level 34, several enemies next to you: all of them burn." },
        { "Freezing Trap", "From level 20, one enemy too many: it freezes. Do not hit that one, or it wakes up." },
        { "Frost Trap", "From level 28, to get away: everything that walks over the ice is slow." },
      }, note = "All traps lie at your feet and share one cooldown of 30 seconds. You can also lay them in a fight." },
    { id = "tracking", name = "Tracking", kind = "info",
      of = { "Track Beasts", "Track Humanoids", "Track Undead", "Track Elementals", "Track Demons", "Track Giants", "Track Dragonkin" },
      pick = function(s)
        local kind = s.target and s.target.kind
        if kind and s:known(TRACK[kind]) then
          return TRACK[kind], (s:talent("Improved Tracking") or 0) > 0 and "Your target is one of these: you hit them harder while you track them." or "Your target is one of these: you see more of them on your map."
        end
        return "Track Beasts", "Shows the beasts around you on your map."
      end,
      rows = {
        { "Track Beasts", "Animals. Also good for finding a new pet." }, { "Track Humanoids", "From level 10: people, gnolls, murlocs." },
        { "Track Undead", "From level 18." }, { "Track Elementals", "From level 26." }, { "Track Demons", "From level 32." },
        { "Track Giants", "From level 40." }, { "Track Dragonkin", "From level 50." },
      }, note = "One at a time. With the talent Improved Tracking you hit what you track up to 5% harder." },
  }
end
local function rangedTrap(s)
  if s.inGroup and s:enemies() >= 3 and s:known("Explosive Trap") then return "Explosive Trap", "Many enemies: burn them where the tank stands." end
  if s:known("Freezing Trap") then return "Freezing Trap", "Keeps one enemy too many out of the fight." end
  return "Immolation Trap", "For an enemy that stands next to you."
end
local function meleeTrap(s)
  if s:enemies() >= 2 and s:known("Explosive Trap") then return "Explosive Trap", "More than one enemy: burn them all." end
  return "Immolation Trap", "Burns the enemy you fight, for 15 seconds."
end

-- From foreverchanges.pro and the client's tables: first what vendors sell, then what is crafted, dropped or a reward.
local ARROWS = { 2512, 2515, 3030, 11285, 3464, 9399, 10579, 12654, 18042, 19316, 274387 }
local BULLETS = { 2516, 2519, 3033, 11284, 3465, 4960, 8067, 8068, 8069, 10512, 10513, 13377, 15997, 19317, 274388 }
local function kinds(s) return s.ranged == "gun" and BULLETS or (s.ranged == "bow" or s.ranged == "crossbow") and ARROWS or nil end
local function ammunition(s)
  local ids = kinds(s)
  if not (ids and s.itemCount) then return nil end
  local count = 0
  for _, id in ipairs(ids) do
    local have = s.itemCount(id)
    if type(have) ~= "number" then return nil end
    count = count + have
  end
  return count
end
local function ammoWord(s) return s.ranged == "gun" and "bullets" or "arrows" end

-- 0 can also mean a kind this file does not know: then the checklist below asks you to look
local SUPPLIES = { { items = kinds, name = ammoWord, low = 400, from = "a general goods vendor", hint = "Better ones come at levels 10, 25 and 40.",
  when = function(s) return (ammunition(s) or 0) > 0 end, icon = "Interface\\Icons\\ability_hunter_focusedaim" } }

local CHECKLIST = {
  { slot = 18, label = "No bow or gun", hint = "You shoot with it all day: put one on. Weapon vendors sell them.", icon = "Interface\\Icons\\ability_hunter_focusedaim" },
  -- 0 can also mean a kind of ammunition this file does not know, so it is only said in the journey list
  { tip = true, icon = "Interface\\Icons\\ability_hunter_focusedaim",
    check = function(s) local count = ammunition(s) return count ~= nil and count < 200 and (count == 0 or not s.atVendor) end,
    label = function(s) return ammunition(s) == 0 and ("Check your %s"):format(ammoWord(s)) or ("Only %d %s left"):format(ammunition(s), ammoWord(s)) end,
    hint = function(s)
      return (ammunition(s) == 0 and "I see none I know. " or "") .. ("Without %s you cannot shoot. General goods vendors sell them; better ones come at levels 10, 25 and 40."):format(ammoWord(s))
    end },
  { tip = true, minLevel = 10, check = function(s) return not s:known("Call Pet") end, label = "No pet yet", icon = "Interface\\Icons\\Ability_Hunter_Pet_Assist",
    hint = "Do the quest Taming the Beast from your class trainer first. A pet makes everything easier." },
  { needs = "Call Pet", check = function(s) return s.pet.out == false and not lone(s) end, label = "No pet at your side", fix = "Call Pet",
    hint = "Call it: it takes the hits while you shoot. Does it not come? Then it is dead: bring it back to life first." },
  { needs = "Revive Pet", check = function(s) return s.pet.dead == true and not lone(s) end, label = "Your pet is dead", fix = "Revive Pet",
    hint = "Bring it back before you pull. It costs a lot of mana, so rest after it." },
  { needs = "Feed Pet", check = function(s) return s.pet.out == true and s.pet.happy == 1 end, label = "Your pet is unhappy", fix = "Feed Pet",
    hint = "Feed it something it eats, close to its level. A happy pet fights better." },
  { tip = true, needs = "Feed Pet", check = function(s) return s.pet.out == true and s.pet.happy == 2 end, label = "Your pet could be happier", fix = "Feed Pet",
    hint = "Feed it something it eats, close to its level. A happy pet fights better." },
  { check = function(s) return lone(s) and s.hasPet == true end, label = "Lone Wolf wants no pet",
    hint = "That talent only works while no pet is out. Send your pet away, or fight without the talent." },
  { buff = "Trueshot Aura", label = "No Trueshot Aura", hint = "Cast it: you and your group shoot harder for 30 minutes." },
}

---------------------------------------------------------------------------
-- Words
---------------------------------------------------------------------------

local function rest(s)
  if not s.hasPet then return "Drink before the next pull." end
  return ("Let your pet and your %s do the next one, or drink first."):format(fighter(s) and "swings" or "free shots")
end
local function helpers(s) return s.hasPet and "your weapon and your pet" or "your weapon" end
local function low(s)
  return ("Mana low: %slet %s finish it. That costs nothing."):format(s:known("Serpent Sting") and "only Serpent Sting, then " or "", helpers(s))
end
-- The spells the ring still asks for at half mana.
local function medium(s)
  local many = s:enemies() >= 2
  local keys = { "Serpent Sting", many and s:known("Multi-Shot") and "Multi-Shot" or s:known("Aimed Shot") and "Aimed Shot" or "Arcane Shot" }
  if hawkPays(s) then table.insert(keys, 2, "Summon Hawk") end
  if s.inGroup and s:enemies() >= 3 then keys[#keys + 1] = "Volley" elseif tough(s) then keys[#keys + 1] = "Sniper Shot" end
  local main = s:have(keys)
  return main and ("Mana half: %s, and let %s do the rest."):format(main, helpers(s)) or "Mana half: let your weapon do the rest."
end

local TIP = {
  pet = function(f, s)
    if s:known("Call Pet") and f.hadPet == false and f.duration > 6 and not lone(s) then return "You fought without your pet. Call it first: it takes the hits for you." end
  end,
  reached = function(f, s)
    if f.hadPet and not s.inGroup and f.most < 2 and (f.swings or 0) >= 3 then
      return "The enemy reached you. Let your pet hit it twice before your first shot, then it stays with your pet."
    end
  end,
  sting = function(f, s)
    if s:known("Serpent Sting") and f.duration >= 20 and n(f, "Serpent Sting") == 0 then return "A long fight without Serpent Sting: it does a lot for little mana." end
  end,
  multi = function(f, s)
    if s:known("Aimed Shot") and f.most < 2 and n(f, "Multi-Shot") >= 2 then return "Multi-Shot is for two or more enemies. On one, Aimed Shot hits harder; they share a cooldown." end
  end,
  -- from half mana on the ring never asked for it
  arcane = function(f, s)
    if s:known("Aimed Shot") and (f.startPct or 100) < 50 and n(f, "Arcane Shot") >= 2 then
      return "Leave Arcane Shot out while your mana is under half: Aimed Shot does more with it."
    end
  end,
  distract = function(f)
    if f.hadPet and n(f, "Distracting Shot") > 0 then return "Distracting Shot pulls the enemy to you. Leave it with your pet." end
  end,
  cooldowns = function(f, s)
    local big_ = s:have({ "Bestial Wrath", "Rapid Fire" })
    if big_ and f.elite and f.duration >= 20 and n(f, "Bestial Wrath") + n(f, "Rapid Fire") == 0 then return ("A tough fight without %s: that is what it is for."):format(big_) end
  end,
}

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------

local FREE_SHOTS = "Starts your free shots. A second press does not stop them."
local function shoot(s)
  if not s:known("Auto Shot") then return nil end
  local shot = s.spells["Auto Shot"].name
  return "#showtooltip " .. shot .. "\n" .. (s:known("Call Pet") and "/petattack [combat,harm,nodead]\n" or "") .. "/cast !" .. shot
end
local MACROS = {
  -- The mark starts no fight and the pet needs a head start, so one key for both (Icy Veins, Maxroll).
  -- In a group the pet stays until the fight: the tank pulls.
  { name = "CC Pull",
    about = function(s)
      if not s:known("Hunter's Mark") then return FREE_SHOTS end
      return "Marks your target" .. (s:known("Call Pet") and " and sends your pet at it (in a group only once the fight is on)." or ".")
    end,
    body = function(s)
      if not s:known("Hunter's Mark") then return shoot(s) end
      local mark = s.spells["Hunter's Mark"].name
      return "#showtooltip " .. mark .. "\n" .. (s:known("Call Pet") and "/petattack [nogroup,harm,nodead][combat,harm,nodead]\n" or "") .. "/cast [harm,nodead] " .. mark
    end },
  { name = "CC Shoot", about = function(s) return FREE_SHOTS .. (s:known("Call Pet") and " In a fight it also sends your pet." or "") end, body = shoot },
  { name = "CC Pet Back", about = "Calls your pet back to you. It then waits until you send it again.",
    body = function(s) return s:known("Call Pet") and "/petstopattack\n/petpassive\n/petfollow" or nil end },
  { name = "CC Pet", about = "One key for your pet: revives it, calls it, or heals it.",
    body = function(s)
      if not (s:known("Call Pet") and s:known("Revive Pet") and s:known("Mend Pet")) then return nil end
      return ("#showtooltip\n/cast [@pet,dead] %s; [nopet] %s; %s"):format(s.spells["Revive Pet"].name, s.spells["Call Pet"].name, s.spells["Mend Pet"].name)
    end },
}

-- The smart key walks a list and waits on each spell. Off it: what is only right at some moments.
local OWN_KEY = { "Rapid Fire", "Bestial Wrath", "Volley", "Multi-Shot", "Concussive Shot", "Raptor Strike", "Wing Clip", "Disengage", "Intimidation",
  "Feign Death", "Explosive Trap", "Immolation Trap" }
local function skip()
  local out = {}
  for _, key in ipairs(OWN_KEY) do out[key] = true end
  return out
end

local SHOOTER_SMART = { pet = true, attack = "Auto Shot", skip = skip() }

local function react(...)
  return join({ { "macro:CC Pet Back" }, { "macro:CC Pet", "Mend Pet" }, { "Wing Clip" }, { "Concussive Shot" }, { "Disengage" }, { "Feign Death" },
    { "Freezing Trap" } }, { ... }, { { "item:healingpotion" }, { "racial:react" } })
end
local function prep(...)
  return join({ { "Aspect of the Hawk", "Aspect of the Monkey" } }, { ... }, { { "Aspect of the Cheetah" }, { "Call Pet" }, { "Revive Pet" }, { "Feed Pet" },
    { "Track Beasts" }, { "Track Humanoids" }, { "racial:prep" }, { "macro:CC Rest" }, { "item:hearth" } })
end

local function milestones(own)
  return join({
    { level = 3, text = "A better bow or gun", hint = "Your weapon does most of your damage. Look at the weapon vendor now, and at every quest reward." },
    { level = 10, text = "Your first pet", hint = "Do Taming the Beast at your class trainer. Then tame a cat: it hits hard. A bear is better against two enemies.",
      done = function(s) return s:known("Call Pet") end },
    { level = 12, text = "Heal your pet", hint = "Watch its health bar in a fight. When it gets low, press CC Pet and stand still for 5 seconds: that heals it." },
    { level = 13, text = "Your first dungeon", hint = "Right-click Growl on your pet's bar to switch it off in a group, or your pet takes enemies from the tank." },
    { level = 20, text = "Aspect of the Cheetah", hint = "Run 30% faster between fights. Change back before you fight: a hit makes you slow." },
  }, own, {
    { level = 30, text = "Feign Death", hint = "Your way out of any fight: you play dead and enemies leave you. Put it on an easy key." },
    { level = 50, text = "The Hunter's Charm", hint = "A class quest from the Hunter trainer in a capital city. It ends in the Sunken Temple dungeon." },
  })
end

local function sources(leveling, levelingDate, rotation, rotationDate, tavern)
  local iv, read = "https://www.icy-veins.com/wow-forever/", "2026-12-30"
  return {
    { site = "Icy Veins", for_ = "leveling", read = read, updated = levelingDate, url = iv .. leveling },
    { site = "Icy Veins", for_ = "level 60", read = read, updated = rotationDate, url = iv .. rotation },
    { site = "Maxroll", for_ = "leveling", read = read, updated = "2026-12-08", url = "https://maxroll.gg/wow-forever/class-guides/hunter-leveling-guide" },
    { site = "Maxroll", for_ = "level 60", read = read, updated = "2026-12-30", url = "https://maxroll.gg/wow-forever/class-guides/hunter-endgame-guide" },
    { site = "Warcraft Tavern", for_ = "rotation and talents", read = read, url = "https://www.warcrafttavern.com/forever/guides/" .. tavern },
    { site = "Warcraft Tavern", for_ = "leveling", read = read, url = "https://www.warcrafttavern.com/forever/guides/hunter-leveling" },
    { site = "Icy Veins", for_ = "class quests", read = read, updated = "2026-11-18", url = iv .. "hunter-class-quests" },
    { site = "foreverchanges.pro", for_ = "spells, numbers and patches", read = read, updated = "2026-12-23", url = "https://foreverchanges.pro/spellbook/hunter" },
  }
end
local IV = "https://www.icy-veins.com/wow-forever/hunter-talent-calculator#tc-"
local WT = "https://www.warcrafttavern.com/forever/tools/talent-calculator/hunter#?t="

---------------------------------------------------------------------------
-- Beast Mastery: the pet holds the enemy, you shoot
---------------------------------------------------------------------------
ns.RegisterProfile({
  class = "HUNTER", spec = "Beast Mastery", default = true, role = "damage",
  freeDamage = function(s) return "your free shots" .. (s.hasPet and " and your pet" or "") end,
  mana = { low = 25, medium = 50 },   -- our own lines: no guide gives any for leveling
  restHint = rest,
  sources = sources("beast-mastery-hunter-leveling", "2026-11-16", "beast-mastery-hunter-ranged-dps-pve-rotation-cooldowns-abilities", "2026-11-04", "beast-mastery-hunter"),
  spells = Kit.spells(SPELLS),

  opener = { PULL_MARK, PULL_STING, PULL_SHOT },
  -- Serpent Sting before the hawk: Icy Veins and Warcraft Tavern; Maxroll has them the other way round.
  priority = join(FEIGN, REACHED,
    { spell = "Bestial Wrath", when = function(s) return big(s) or not s.inGroup and s:enemies() >= 2 end, why = "A hard fight: your pet hits 50% harder for 18 seconds." },
    RAPID_FIRE, MARK, STING, CONCUSSIVE, MULTI, VOLLEY, HAWK, AIMED, ARCANE),
  filler = SHOOTER_FILLER,

  choices = choices(rangedTrap),
  checklist = CHECKLIST, supplies = SUPPLIES,
  advice = { low = low, medium = medium },
  tips = {
    TIP.pet, TIP.reached, TIP.sting,
    function(f, s)
      if s:known("Summon Hawk") and f.duration >= 20 and n(f, "Summon Hawk") == 0 then return "A long fight without a hawk: keep two of them out." end
    end,
    TIP.cooldowns, TIP.multi, TIP.arcane, TIP.distract,
  },

  macros = MACROS,
  smart = SHOOTER_SMART,
  bars = {
    fight = { { "macro:CC Pull", "Hunter's Mark" }, { "macro:CC Shoot", "Auto Shot" }, { "Serpent Sting" }, { "Summon Hawk" }, { "Aimed Shot" }, { "Arcane Shot" },
      { "Multi-Shot" }, { "Raptor Strike" }, { "Bestial Wrath" }, { "Rapid Fire" }, { "racial:fight" }, { "Volley" } },
    react = react({ "Frost Trap" }, { "Intimidation" }, { "Explosive Trap" }),
    prep = prep({ "Trueshot Aura" }),
  },
  milestones = milestones({
    { level = 25, text = "Summon Hawk", hint = "If your build takes it: a hawk that fights for you for 18 seconds. Keep two out." },
    { level = 40, text = "Bestial Wrath", hint = "Every 2 minutes your pet goes wild. Use it on every tough enemy." },
  }),
  builds = {
    { name = "Icy Veins: Beast Mastery leveling (32/14/5)", link = IV .. "000002255144677a7779dd9999ceeefeiiiiilllllmmwwwwwjj~70755-c04a9251" },
    { name = "Warcraft Tavern: Beast Mastery leveling, no hawk (31/20/0)", link = WT .. "A1111144222889aaeeeeehjjaammmmmpB222226666655555eeeee" },
    { name = "Icy Veins: Beast Mastery level 60 (31/20/0)", link = IV .. "0000022551677777a99999cddeeeeefiiiiillllljjjmmqqqqq~70755-d1899b7d" },
  },
})

---------------------------------------------------------------------------
-- Marksmanship: the hardest shots, with a pet while leveling
---------------------------------------------------------------------------

-- Rapid Killing: your kill makes the next shot hit harder. With your sting on the enemy it also counts when the
-- pet lands the last hit.
local function rapidKilling(s) return (s:talent("Rapid Killing") or 0) > 0 end
-- The three lists for level 60 differ. This follows Maxroll (Aimed Shot, sting, Sniper Shot), the newest;
-- Icy Veins and Warcraft Tavern put Sniper Shot first, which comes to nearly the same round.
local function endgame(s) return s.level >= 60 and tough(s) end
local STING_LAST = { spell = "Serpent Sting", always = true, when = function(s) return rapidKilling(s) and STING.when(s) end,
  why = function(s) return "Poison it: then its death makes your next shot hit harder, whoever kills it." .. sendPet(s) end }
local function leveling(entry) return only(function(s) return not endgame(s) end, entry) end

ns.RegisterProfile({
  class = "HUNTER", spec = "Marksmanship", role = "damage",
  freeDamage = "your free shots",
  mana = { low = 25, medium = 50 },
  restHint = rest,
  sources = sources("marksmanship-hunter-leveling", "2026-11-16", "marksmanship-hunter-ranged-dps-pve-rotation-cooldowns-abilities", "2026-11-04", "marksmanship-hunter"),
  spells = Kit.spells(SPELLS),

  opener = {
    PULL_MARK,
    { spell = "Sniper Shot", mana = "medium", when = function(s) return tough(s) or s.manaLevel == "high" end,
      why = "Your biggest hit takes 4 seconds: start with it, from as far away as you can." },
    { spell = "Aimed Shot", mana = "medium", when = function(s) return s:buff("Rapid Killing") == true end, why = "You just made a kill: this shot hits harder now." },
    PULL_STING, PULL_SHOT,
  },
  priority = join(FEIGN, REACHED, RAPID_FIRE, MARK, leveling(STING_LAST), leveling(STING),
    CONCUSSIVE, MULTI, VOLLEY, leveling(HAWK), AIMED, STING_LAST, STING,   -- the hawk as Marksmanship: one source (Icy Veins, leveling)
    { spell = "Sniper Shot", mana = "medium", when = function(s) return far(s) and big(s) and s.tanking ~= true end,
      why = "A tough enemy that is busy with somebody else: 4 seconds for your biggest hit." },
    HAWK, ARCANE),
  filler = SHOOTER_FILLER,

  choices = choices(rangedTrap),
  checklist = CHECKLIST, supplies = SUPPLIES,
  advice = { low = low, medium = medium },
  tips = {
    TIP.pet, TIP.reached, TIP.sting,
    function(f, s)
      if s:known("Sniper Shot") and not f.elite and not s.inGroup and f.targets < 2 and n(f, "Sniper Shot") >= 2 and (f.swings or 0) >= 2 then
        return "Sniper Shot takes 4 seconds. Alone, use it once: as the first shot, from as far away as you can."
      end
    end,
    TIP.cooldowns, TIP.multi, TIP.arcane, TIP.distract,
  },

  macros = MACROS,
  smart = SHOOTER_SMART,
  bars = {
    fight = { { "macro:CC Pull", "Hunter's Mark" }, { "macro:CC Shoot", "Auto Shot" }, { "Serpent Sting" }, { "Aimed Shot" }, { "Sniper Shot" }, { "Arcane Shot" },
      { "Multi-Shot" }, { "Raptor Strike" }, { "Rapid Fire" }, { "racial:fight" }, { "Summon Hawk" }, { "Volley" } },
    react = react({ "Frost Trap" }, { "Explosive Trap" }, { "item:manapotion" }),   -- Maxroll and Warcraft Tavern: hungry for mana, like Survival
    prep = prep({ "Trueshot Aura" }),
  },
  milestones = milestones({
    { level = 21, text = "Rapid Killing", hint = "After a kill your next shot hits 20% harder. Poison every enemy: then it also counts when your pet lands the last hit." },
    { level = 25, text = "Trueshot Aura", hint = "Cast it before you go out: you and your group shoot harder for 30 minutes." },
    { level = 40, text = "Your biggest shot", hint = "Your build's last big talent. It takes 4 seconds, so start the fight with it from far away." },
    { level = 60, text = "With or without a pet", hint = "In dungeons the talent Lone Wolf is easier: 15% more damage without a pet. Alone, keep your pet." },
  }),
  builds = {
    { name = "Icy Veins: Marksmanship leveling (32/19)", link = IV .. "iiiiilllllmmjjjpqqqqrrqssuuuuuv0000022551446s77a777~70755-c04a9251" },
    -- a list, not its link: Maxroll's planner cannot be read
    { name = "Maxroll: Marksmanship level 60, with a pet (9/37/5)", points = {
      { 10, 14, "Lethal Attacks" }, { 15, 19, "Careful Aim" }, { 20, 21, "Rapid Killing" }, { 22, 25, "Improved Arcane Shot" }, { 26, 26, "Trueshot Aura" },
      { 27, 31, "Mortal Shots" }, { 32, 34, "Barrage" }, { 35, 39, "Ranged Weapon Specialization" }, { 40, 40, "Sniper Shot" }, { 41, 42, "Rapid Recuperation" },
      { 43, 45, "Improved Stings" }, { 46, 50, "Deadly Aspects" }, { 51, 55, "Improved Tracking" }, { 56, 57, "Focused Fire" },
      { 58, 59, "Improved Revive Pet" }, { 60, 60, "Improved Arcane Shot" } } },
    { name = "Icy Veins: Marksmanship level 60, without a pet (5/41/5)", link = IV .. "iiiiillllljjjmmqqqqqprrsssuuuuuvwwwww00000kkkkgggko~70755-d1899b7d" },
  },
})

---------------------------------------------------------------------------
-- Survival: shoots until Strider Kick (30 in the build), then fights in melee
-- Stepping in and out for every shot does more damage when it is done perfectly. The coach teaches the
-- way that stays in melee, which Maxroll and Warcraft Tavern list next to it: a beginner can play it.
---------------------------------------------------------------------------

local MELEE = {
  { spell = "Serpent Sting", when = function(s) return runningIn(s, "Serpent Sting") and not s:debuffUp("Serpent Sting") end,
    why = "Poison it while you run in: you cannot cast this next to it." },
  { spell = "Multi-Shot", mana = "high", enemies = 2, when = function(s) return runningIn(s, "Multi-Shot") end, why = "More than one enemy: hit three of them on your way in." },
  { spell = "Arcane Shot", mana = "high", when = function(s) return runningIn(s, "Arcane Shot") and not s:known("Summon Hawk") end, why = "One shot while you run in." },
  { spell = "Raptor Strike", why = "Goes with your next swing and costs no time: press it whenever it is ready." },
  { spell = "Explosive Trap", mana = "medium", enemies = 2, when = function(s) return s.inMelee ~= false end, why = "More than one enemy: this burns all of them around you." },
  -- It burns for 15 seconds: not for an enemy that is nearly dead (Maxroll: "Use on CD if mob not low"). Past the
  -- usual time a kill is only late; well past it the enemy is a tough one.
  { spell = "Immolation Trap", mana = "medium",
    when = function(s)
      if s.inMelee == false or s:enemies() >= 2 and s:known("Explosive Trap") then return false end
      if tough(s) then return true end
      local time = s:timeOnTarget()
      return s.manaLevel == "high" and (not s.killTime or s.killTime - time >= 6 or time > s.killTime * 1.4)
    end, why = "At your feet, and the enemy burns for 15 seconds." },
  { spell = "Mongoose Bite", why = "It lit up: use it now, it is gone in a few seconds." },
  HAWK,
  { spell = "Strider Kick", why = "A full hit with your weapon, every 8 seconds." },
}
for i, entry in ipairs(MELEE) do MELEE[i] = only(fighter, entry) end
local RANGED = join(REACHED, STING, CONCUSSIVE, MULTI, VOLLEY, AIMED, ARCANE)
for i, entry in ipairs(RANGED) do RANGED[i] = only(shooter, entry) end

ns.RegisterProfile({
  class = "HUNTER", spec = "Survival", role = "damage",
  freeDamage = function(s) return s.hasPet and "your free shots, your swings and your pet" or "your free shots and your swings" end,
  mana = { low = 25, medium = 50 },
  restHint = rest,
  sources = sources("survival-hunter-leveling", "2026-11-20", "survival-hunter-melee-dps-pve-rotation-cooldowns-abilities", "2026-11-30", "survival-hunter"),
  spells = Kit.spells(SPELLS),

  opener = {
    PULL_MARK,
    { spell = "Aimed Shot", mana = "medium", minLevel = 60, when = function(s) return fighter(s) and tough(s) end, why = "One big shot first, then run in." },
    PULL_STING, PULL_SHOT,
  },
  priority = join(FEIGN, only(chased, DISENGAGE), RAPID_FIRE, MARK, only(function(s) return fighter(s) and s.inGroup and s:enemies() >= 3 and s.inMelee == false end, VOLLEY), MELEE, RANGED),
  filler = {
    { label = "Melee", when = fighter, why = "Stay next to it: your swings cost nothing." },
    unpack(SHOOTER_FILLER),
  },

  choices = choices(meleeTrap),
  checklist = CHECKLIST, supplies = SUPPLIES,
  advice = {
    low = function(s)
      return fighter(s) and "Mana low: Raptor Strike, Strider Kick and your swings. Leave the traps out." or low(s)
    end,
    medium = function(s)
      if not fighter(s) then return medium(s) end
      return ("Mana half: %s. Traps only for a tough enemy, or for more than one."):format(s:have({ "Serpent Sting", "Raptor Strike", "Strider Kick", "Summon Hawk" }))
    end,
  },
  tips = {
    TIP.pet,
    function(f, s)
      if fighter(s) then
        if f.duration > 8 and (f.swings or 0) == 0 then return "You stayed far away. From now on your talents are for melee: run in after your first shots." end
      else return TIP.reached(f, s) end
    end,
    TIP.sting,
    function(f, s)
      if fighter(s) and f.duration >= 20 and n(f, "Immolation Trap") + n(f, "Explosive Trap") + n(f, "Freezing Trap") + n(f, "Frost Trap") == 0 then
        return "A long fight without a trap: lay a fire trap at your feet every time it is ready."
      end
    end,
    function(f, s)
      if fighter(s) and f.most < 2 and n(f, "Aimed Shot") + n(f, "Multi-Shot") >= 3 then
        return "Aimed Shot and Multi-Shot keep you waiting for Strider Kick: only shoot them on your way in."
      end
    end,
  },

  macros = MACROS,
  -- In melee not a list for the whole fight: it would stand still on Serpent Sting, which cannot be cast in melee.
  smart = function(s)
    return shooter(s) and SHOOTER_SMART or { pet = true, attack = true, pull = true, combat = "Raptor Strike", skip = skip() }
  end,
  bars = {
    fight = { { "macro:CC Pull", "Hunter's Mark" }, { "Serpent Sting" }, { "Raptor Strike" }, { "Mongoose Bite" }, { "Strider Kick" }, { "Immolation Trap" }, { "Explosive Trap" },
      { "Summon Hawk", "Arcane Shot" }, { "Aimed Shot" }, { "Multi-Shot" }, { "Rapid Fire" }, { "racial:fight" } },
    react = react({ "macro:CC Shoot", "Auto Shot" }, { "Volley" }, { "item:manapotion" }),
    prep = prep({ "Aspect of the Beast" }, { "Trueshot Aura", "Frost Trap" }),
  },
  milestones = milestones({
    { level = 30, text = "Strider Kick: into melee", hint = "Now shoot once or twice while you run in, and fight next to the enemy with Aspect of the Beast on. Carry a good melee weapon." },
    { level = 34, text = "Explosive Trap", hint = "Two or more enemies next to you: drop it at your feet, also in the middle of a fight." },
  }),
  builds = {
    { name = "Icy Veins: Survival leveling (7/10/34)", link = IV .. "wwwwwzzAAADDDCCGGGGGLIIJJ0000022iiiiilllllMMMMMNFFK~70755-d1899b7d" },
    { name = "Icy Veins: Survival level 60, melee with a pet (18/8/25)", link = IV .. "iiiiiwwwwwzzAAADDDCCGGGGGJJKKLlll000002211177777a99~70755-d1899b7d" },
  },
})
