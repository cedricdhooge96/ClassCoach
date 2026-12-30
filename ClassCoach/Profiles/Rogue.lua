-- Rogue: Combat (the default), Assassination and Subtlety, for the Forever client of 22 December 2026.
-- Numbers, levels and costs: foreverchanges.pro (client data). What to press: Icy Veins, Maxroll and
-- Warcraft Tavern; where they disagree the comment says who was followed and why.
-- Until level 30 (Hemorrhage) or 40 (Mutilate) the other two specs play Combat's round: Maxroll says so,
-- and before that talent they have nothing of their own to press.
local _, ns = ...

local Kit = ns.Kit
local n, tough = Kit.count, Kit.tough
local join, rank, name = Kit.join, Kit.rank, Kit.name

---------------------------------------------------------------------------
-- What the lists ask
---------------------------------------------------------------------------

-- Seconds until it dies, by how long your fights usually take: an enemy's health is always hidden. nil is
-- unknown. One that outlasted your usual fight by more than a moment is a tough one, so unknown again.
local function timeLeft(s)
  if tough(s) or not s.killTime then return nil end
  local left = s.killTime - s:timeOnTarget()
  return left > -3 and left or nil
end
local function lives(s, seconds) return (timeLeft(s) or math.huge) >= seconds end
-- Six seconds: your usual fight is timed until you leave it, a moment after the enemy died, and the
-- energy for one more Eviscerate has to come back too.
local function ending(s) return not lives(s, 6) end
-- Is one more combo point of use? Not at five, and not when the enemy dies before you can spend it:
-- a main attack is often cheaper than the finisher, and would take its energy each time.
local function building(s) return s:comboPoints() < (ending(s) and 3 or 5) end

-- A cooldown on yourself is wasted while no enemy is in front of you (a plan has none yet).
local function facing(s) return s.planned or s.target ~= nil and s.target.exists and s.target.hostile and not s.target.dead end
local function crowd(s) return s:enemies() >= 2 end
local function bigFight(s) return facing(s) and s.inMelee ~= false and (tough(s) or crowd(s)) end
local function dagger(s) return s.mainHand == "dagger" end

-- Mutilate needs a dagger in each hand; unknown counts as right.
local function noDagger(s) return s.mainHand ~= nil and not dagger(s) or s.offHandType ~= nil and s.offHandType ~= "dagger" end
local function mutilates(s) return s:known("Mutilate") and not noDagger(s) end

-- Icy Veins and Timesaver: these do not bleed. Skeletons and ghosts neither, but "Undead" is too wide:
-- for those the game's own "immune" answer has to do.
local BLOODLESS = { Elemental = true, Mechanical = true }
local function bleeds(s)
  return not (s.target and BLOODLESS[s.target.kind]) and not s:immune("Garrote") and not s:immune("Rupture")
end

-- Shank gives energy, and what goes over the maximum is lost. While the number is hidden: there is room
-- when the game says you cannot pay for much, or just after a strike that cost a lot.
local BIG_STRIKES = { "Sinister Strike", "Hemorrhage", "Mutilate", "Backstab", "Garrote", "Cheap Shot", "Ambush" }
local function roomForShank(s)
  local gives = (s.level >= 44 and 25 or 15) + 3 * rank(s, "Flash of Steel") - 5
  if s:powerAtLeast(101 + 5 * rank(s, "Vigor") - gives) == false then return true end
  if s.power then return false end
  for _, key in ipairs(BIG_STRIKES) do if s:sinceCast(key) < 3 then return true end end
  return false
end

local function garroteWhy(s)
  return (rank(s, "Dirty Deeds") > 0 and "From any side" or "From behind") .. ": it bleeds for a long time, and you have a combo point."
end

---------------------------------------------------------------------------
-- Spells
---------------------------------------------------------------------------

-- One key for all ranks of a poison, though each rank is a spell of its own in the client: which poison
-- is the question, and a row for each of the twenty would bury the answer.
-- Initiative adds a point to these three with a chance: only its last point makes that sure.
local function opens(points) return function(s) return points + (rank(s, "Initiative") >= 3 and 1 or 0) end end
local SPELLS = {
  ["Stealth"]    = { isForm = "stealth" },
  ["Cheap Shot"] = { stealth = true, melee = true, harm = true, builds = opens(2) },
  ["Garrote"]    = { stealth = true, melee = true, harm = true, builds = opens(1), debuff = function(s) return 18 + 9 * rank(s, "Blood Splatter") end },
  ["Ambush"]     = { stealth = true, melee = true, harm = true, builds = opens(1) },
  ["Sap"]        = { stealth = true, harm = true },
  ["Sinister Strike"] = { core = true, melee = true, harm = true, builds = 1 },
  ["Backstab"]   = { core = true, melee = true, harm = true, builds = 1 },
  ["Gouge"]      = { melee = true, harm = true, builds = 1 },
  ["Shank"]      = { melee = true, harm = true, cdTime = function(s) return 10 - 0.4 * rank(s, "Flash of Steel") end },
  ["Eviscerate"] = { core = true, melee = true, harm = true, spends = true },
  ["Slice and Dice"] = { spends = true, buff = function(s, points) return (6 + 3 * points) * (1 + 0.15 * rank(s, "Improved Slice and Dice")) end },
  ["Expose Armor"] = { melee = true, harm = true, spends = true, mark = 30 },
  ["Kidney Shot"] = { melee = true, harm = true, spends = true },
  ["Kick"]       = { melee = true, harm = true, interrupt = true },
  ["Feint"]      = { melee = true, harm = true },
  ["Evasion"]    = { buff = 15, offGcd = true, cdTime = function(s) return 300 * (1 - 0.3 * rank(s, "Endurance")) end },
  ["Sprint"]     = { buff = 15, cdTime = function(s) return 300 * (1 - 0.3 * rank(s, "Endurance")) end },
  ["Vanish"]     = { self = true, offGcd = true, cdTime = function(s) return 300 - 45 * rank(s, "Elusiveness") end },
  ["Blind"]      = { harm = true, cdTime = function(s) return 300 - 45 * rank(s, "Elusiveness") end },
  ["Riposte"]    = { melee = true, harm = true, proc = true, offGcd = true },
  ["Blade Flurry"] = { buff = 15 },
  ["Adrenaline Rush"] = { buff = 15 },
  ["Cold Blood"] = { self = true, offGcd = true },
  ["Poisons"]    = {},
  ["Instant Poison"]  = { ids = { 8681, 8687, 8691, 11341, 11342, 11343 } },
  ["Deadly Poison"]   = { ids = { 2835, 2837, 11357, 11358, 25347 } },
  ["Crippling Poison"] = { ids = { 3420, 3421 } },
  ["Mind-numbing Poison"] = { ids = { 5763, 8694, 11400 } },
  ["Wound Poison"]    = { ids = { 13220, 13228, 13229, 13230 } },
}

---------------------------------------------------------------------------
-- Lists
---------------------------------------------------------------------------

-- The best strike from hiding on this enemy, or nil when hiding is not worth it.
--   bleedFirst  function(s): this spec opens with Garrote also when it is alone
-- Alone the stun of Cheap Shot saves you four seconds of hits (Icy Veins, Warcraft Tavern, Timesaver). In a
-- group nobody hits you, and the bleed does more (Icy Veins, Maxroll). Before those two hiding only makes
-- you slow, so low levels walk up (Warcraft Tavern, Icy Veins); who is hidden anyway loses nothing by it.
local function firstStrike(s, bleedFirst)
  local alone, elite = not s.inGroup, s.target and s.target.elite == true
  local bleed = s:known("Garrote") and bleeds(s) and (not alone or elite or bleedFirst(s))
  if alone and not elite and not bleedFirst(s) and dagger(s) and s:known("Ambush") then return "Ambush" end
  if s:known("Cheap Shot") and (not bleed or alone and elite) then return "Cheap Shot" end
  if bleed or s.stealthed and s:known("Garrote") and bleeds(s) then return "Garrote" end
  if s.stealthed and dagger(s) and s:known("Backstab") then return "Backstab" end
end
-- The same for a fixed key, which cannot know the enemy or the group of the moment: alone, an enemy like any other.
local function usualStrike(s, bleedFirst)
  return firstStrike(setmetatable({ inGroup = false, target = false, killTime = false, stealthed = true }, { __index = s }), bleedFirst)
end

-- Before the fight and in it: in a group the tank has the enemy before you strike, and Vanish hides you again.
local function fromHiding(bleedFirst)
  local function when(key) return function(s) return s.stealthed == true and firstStrike(s, bleedFirst) == key end end
  return {
    { spell = "Garrote", when = when("Garrote"), why = garroteWhy },
    { spell = "Cheap Shot", when = when("Cheap Shot"), why = "It cannot move or hit for 4 seconds, and you have two combo points." },
    { spell = "Ambush", when = when("Ambush"), why = "From behind, with your dagger: your hardest hit." },
    { spell = "Backstab", when = when("Backstab"), why = "From behind, with your dagger: it hits hard." },
  }
end
local function sneak(bleedFirst)
  return { spell = "Stealth", when = function(s) return firstStrike(s, bleedFirst) ~= nil end,
    why = function(s)
      return s.inGroup and "Hide, and walk behind it while the tank pulls." or "Hide first, well before it sees you. Then walk up to it."
    end }
end

-- What keeps you alive goes before damage. Kick is offered by the engine; these stop a cast while Kick
-- is not ready, or not learned (Icy Veins, Warcraft Tavern). Gouge only works on an enemy that faces you
-- (foreverchanges): in a group that is seldom yours, so there it comes last.
local function mustStop(s) return s.targetCasting == true and s:ready("Kick") ~= true end
local function facesAway(s) return s.inGroup and s.tanking ~= true end
-- Without a tank there is nobody it should turn to. Many groups never choose roles, and then nobody knows: so not
-- at once, and not again soon when it did not help. It costs a fifth of what you have.
local function feintMayHelp(s)
  if not s.inGroup or s.tanking ~= true or s.groupTank == false then return false end
  return s:sinceCast("Feint") > 30 and (s.groupTank == true or s:timeOnTarget() > 4)
end
local SAFETY = {
  { spell = "Gouge", when = function(s) return mustStop(s) and not facesAway(s) end, why = "It is casting: this stops it." },
  { spell = "Kidney Shot", points = 1, when = mustStop, why = "It is casting: this stops it." },
  { spell = "Gouge", when = mustStop, why = "It is casting: stand in front of it, then this stops it." },
  { spell = "Feint", when = feintMayHelp, why = "It attacks you: after this it may turn to somebody else." },
  { spell = "Evasion",
    when = function(s)
      if s.tanking == false or not (crowd(s) or facing(s) and s.target and s.target.elite) then return false end
      if s.inGroup then return s.tanking == true and (not s:known("Feint") or s:sinceCast("Feint") < 30) end
      return s:sinceCast("Cheap Shot") > 4
    end,
    why = function(s) return s.inGroup and "It is still on you: dodge half of its hits." or "A dangerous fight: dodge half of the hits for 15 seconds." end },
}
local RIPOSTE = { spell = "Riposte", why = "You parried: hit back hard, and it drops its weapon." }
local SHANK = { spell = "Shank", when = roomForShank,
  why = function(s) return rank(s, "Venom") > 0 and "It gives you energy, and your poison hurts more for 6 seconds." or "It gives you more energy than it costs." end }

-- From two points (Maxroll and Warcraft Tavern want 3 to 5, but the first points buy the most seconds), and
-- not on an enemy that is half dead: there the points are for Eviscerate.
-- "Always on, with any number of points" is what Icy Veins and Timesaver say of level 60 and of Mutilate: there
-- you make points enough. Before, it would eat every one of them: 60 seconds by the ring held no Eviscerate at
-- all, the main finisher of every guide. So there the next one waits for an Eviscerate.
local function keepsSlice(s) return mutilates(s) or s.level >= 50 end
local function sliceDue(s)
  local left = s:buffLeft("Slice and Dice")
  return s:known("Slice and Dice") and left ~= nil and left < 2
    and (keepsSlice(s) or s:sinceCast("Slice and Dice") >= math.min(s:sinceCast("Eviscerate"), s.fightTime))
end
local SLICE = { spell = "Slice and Dice", why = "You swing faster, also on the next enemy.",
  when = function(s)
    local least = (mutilates(s) or keepsSlice(s) and tough(s)) and 1 or 2
    return not s:known("Hemorrhage") and facing(s) and s:comboPoints() >= least and sliceDue(s) and lives(s, 12)
  end }
-- A Warrior's Sunder Armor does the same and does not stack with it. A skull for a level is the only sign that an
-- enemy lives long enough (Icy Veins, Maxroll, Warcraft Tavern: on a boss).
local EXPOSE = { spell = "Expose Armor", points = 5, why = "A boss and no Warrior with you: your whole group hits it harder.",
  when = function(s)
    return s.target ~= nil and type(s.target.level) == "number" and s.target.level < 0 and s:groupHas("WARRIOR") == false and s.inGroup and s:debuffLeft("Expose Armor") < 3
  end }
local COLD_BLOOD_WHY = "Your next hit is sure to be a critical one: use it for the big one."
local EVISCERATE = { spell = "Eviscerate", points = 5, why = "Five combo points is the most: spend them on this big hit." }
-- The points die with the enemy (Maxroll, Warcraft Tavern: from three when it is nearly dead).
local LAST_HIT = { spell = "Eviscerate", points = 3, when = ending, why = "Your fights usually end about now: use the points before they are lost." }

-- Where you stand is unknown, so only where somebody else holds the enemy; and only with the talent that
-- makes it better than Sinister Strike (Timesaver, Method).
local function backstabs(s) return s.inGroup and s.tanking == false and dagger(s) and rank(s, "Puncturing Wounds") > 0 end
local BACKSTAB = { spell = "Backstab", when = function(s) return building(s) and backstabs(s) end, why = "Stand behind it: with a dagger this hits harder." }
local STRIKE_WHY = "Your main attack: each one adds a combo point."

local FILLER = { { label = "Melee", why = "Wait for energy: your swings still hit." } }
local WALK_UP = { spell = "Sinister Strike", why = "Walk up to it and start with this." }

---------------------------------------------------------------------------
-- What to use
---------------------------------------------------------------------------

local ITEMS = {   -- best rank first: the poison itself is an item, the spell only brews it
  ["Instant Poison"] = { 8928, 8927, 8926, 6950, 6949, 6947 },
  ["Deadly Poison"] = { 20844, 8985, 8984, 2893, 2892 },
}
local function carried(s, poison)
  for _, id in ipairs(ITEMS[poison]) do if s.itemCount and (s.itemCount(id) or 0) > 0 then return id end end
end
local function coat(s, poison, hand, why)
  if s.itemCount and not carried(s, poison) then return why .. " You carry none: brew some first." end
  return ("%s Use it from your bags, then click the weapon in your %s hand."):format(why, hand)
end

local POISONS = { "Instant Poison", "Deadly Poison", "Crippling Poison", "Mind-numbing Poison", "Wound Poison" }
local function utility(mainHand)
  local other = mainHand and "Better on the other hand. " or ""
  return { "Crippling Poison", other .. "Against enemies that run away: it slows them." },
    { "Mind-numbing Poison", other .. "Against enemies that cast spells: they cast slower." },
    { "Wound Poison", other .. "Against enemies that heal: they heal less." }
end
-- Icy Veins, Timesaver and Conquest Capped agree: Instant on both hands while you level, Deadly on the
-- off hand in dungeons and at 60. (Method alone says Deadly from the start: so it is never wrong.)
local function deadlyNow(s) return s:known("Deadly Poison") and (s.inGroup or s.level >= 60) end

local cripple, numb, wound = utility(false)
local cripple1, numb1, wound1 = utility(true)
local FINISHERS = { "Slice and Dice", "Eviscerate", "Expose Armor", "Kidney Shot" }
local function spendEarly(s, sliceWhy)
  if sliceDue(s) then return "Slice and Dice", sliceWhy end
  return "Eviscerate", "With five points: your big hit."
end

-- bleedFirst  as for firstStrike
-- spend       function(s): its finisher now, and why; `finishers`, `rows`: its own ones, first
local function choices(bleedFirst, spend, finishers, rows)
  return {
    { id = "mainpoison", name = "main-hand poison", kind = "weapon", of = POISONS,
      pick = function(s) return "Instant Poison", coat(s, "Instant Poison", "right", "Extra damage with your hits.") end,
      rows = { { "Instant Poison", "Always on this hand: extra damage at once." }, { "Deadly Poison", "Better on the other hand." }, cripple1, numb1, wound1 },
      note = "A poison lasts 30 minutes, or until its charges are used up." },
    { id = "offpoison", name = "off-hand poison", kind = "offhand", of = POISONS,
      pick = function(s)
        if deadlyNow(s) then return "Deadly Poison", coat(s, "Deadly Poison", "left", "Long fights: it builds up to five times.") end
        return "Instant Poison", coat(s, "Instant Poison", "left", "Extra damage with your hits.")
      end,
      -- a slowing poison is put on for a reason nobody can see: no nagging
      also = function(s)
        local fine = { "Crippling Poison", "Mind-numbing Poison", "Wound Poison" }
        if not deadlyNow(s) then fine[4] = "Deadly Poison" end
        return fine
      end,
      rows = { { "Instant Poison", "While you level alone: enemies die before the slow poison works." },
        { "Deadly Poison", "In a dungeon, and at level 60: it builds up in a long fight." }, cripple, numb, wound } },
    { id = "opener", name = "First strike", kind = "info", of = { "Cheap Shot", "Garrote", "Ambush", "Sap", "Backstab" },
      pick = function(s)
        local key = firstStrike(s, bleedFirst)
        if not key then
          key = usualStrike(s, bleedFirst)
          if not key then return false, "Not with this weapon, that takes a dagger: walk up, no need to hide." end
          return key, "Only when you are hidden already. Alone you can walk up, no need to hide."
        end
        if key == "Garrote" then return key, "It bleeds for a long time." end
        if key == "Cheap Shot" then return key, "It is stunned while you get your first hits in." end
        return key, "You carry a dagger: one very hard hit, from behind."
      end,
      rows = {
        { "Cheap Shot", "Alone, against anything dangerous: it is stunned for 4 seconds." },
        { "Garrote", function(s)
          return (bleedFirst(s) and "Your usual one: it bleeds for a long time." or "In a group, or on an enemy that lives long: it bleeds.") .. " Not on elementals or machines."
        end },
        { "Ambush", "With a dagger in your right hand, from behind: one very hard hit." },
        { "Backstab", "With a dagger, from behind, until you learn a better first strike." },
        { "Sap", "Two people together: put one to sleep, then fight the other. You stay hidden." },
      },
      note = "All of these work from Stealth. Sap only works on people who are not fighting yet." },
    { id = "finisher", name = "What to spend combo points on", kind = "info", of = join(finishers, FINISHERS), pick = spend,
      rows = join(rows, {
        { "Expose Armor", "On a boss, with five points, when no Warrior is with you: everybody hits it harder." },
        { "Kidney Shot", "When you are in trouble: it cannot move or hit for a few seconds." },
      }) },
  }
end

local CHECKLIST = {
  -- when the client does not list the recipes as spells, the choices above cannot speak
  { needs = "Poisons", check = function(s) return not s:known("Instant Poison") and (s.mainHandBuff == false or s.offHandBuff == false) end,
    label = "No poison", hint = "Put a poison on both weapons: use it from your bags, then click the weapon.", icon = "Interface\\Icons\\Ability_Poisons" },
  { tip = true, slot = 17, minLevel = 10, label = "Nothing in your left hand", icon = "Interface\\Icons\\Ability_DualWield",
    hint = "Your trainer teaches Dual Wield: a second weapon is a lot more damage. The slow one goes in your right hand." },
  { tip = true, needs = "Instant Poison", label = "Few poisons left", icon = "Interface\\Icons\\Ability_Poisons", hint = "Brew ten or so before you go out. Shady dealers in the cities sell what you need.",
    check = function(s)
      local count = 0
      for _, id in ipairs(ITEMS["Instant Poison"]) do count = count + (s.itemCount and s.itemCount(id) or 10) end
      return count < 2
    end },
}

---------------------------------------------------------------------------
-- After a fight
---------------------------------------------------------------------------

local function builders(f) return n(f, "Sinister Strike") + n(f, "Backstab") + n(f, "Hemorrhage") + n(f, "Ghostly Strike") + 2 * n(f, "Mutilate") end
local function finishers(f)
  return n(f, "Eviscerate") + n(f, "Slice and Dice") + n(f, "Rupture") + n(f, "Death Mark") + n(f, "Expose Armor") + n(f, "Kidney Shot")
end
-- Was it there when the fight began? Else the ring never asked for it, and a tip would blame the player.
local function unused(f, s, key) return s:known(key) and s:sinceCast(key) > (s:cooldown(key) or 0) + f.duration end
local TIP = {
  -- For each enemy: the points on one that dies are lost, and nobody can help that.
  points = function(f)
    if builders(f) >= 7 * f.targets and finishers(f) == 0 then return "An enemy holds five combo points at most: spend them with Eviscerate before you build more." end
  end,
  early = function(f)
    if builders(f) >= 6 and n(f, "Eviscerate") > builders(f) / 2 then return "Wait for more combo points before Eviscerate: it grows with each one." end
  end,
  slice = function(f, s)
    if s:known("Slice and Dice") and f.targets == 1 and f.duration >= 20 and n(f, "Slice and Dice") == 0 and s:buffLeft("Slice and Dice") == 0 then
      return "Slice and Dice was never on: two combo points make you swing faster for 12 seconds."
    end
  end,
  shank = function(f, s)
    if s:known("Shank") and f.duration >= 15 and n(f, "Shank") == 0 then return "Shank gives you more energy than it costs: use it when it is ready." end
  end,
  flurry = function(f, s)
    if f.most >= 2 and unused(f, s, "Blade Flurry") then return "Two enemies: Blade Flurry makes every hit land on both." end
  end,
  evasion = function(f, s)
    if f.most >= 2 and not s.inGroup and unused(f, s, "Evasion") and (s.healthPct or 100) < 40 then
      return "Two enemies on you is what Evasion is for: use it early, not at the last moment."
    end
  end,
}

---------------------------------------------------------------------------
-- Keys and buttons
---------------------------------------------------------------------------

local function poisonMacro(title, poison)
  return { name = title, about = "Takes the poison: then click the weapon it goes on.",
    body = function(s)
      local id = s:known(poison) and carried(s, poison)
      return id and ("#showtooltip %s\n/use item:%d"):format(name(s, poison), id) or nil
    end }
end
-- builder: function(s), this spec's strike in the open; bleedFirst: as for firstStrike
local function macros(builder, bleedFirst)
  return {
    { name = "CC Pull", about = "Starts the fight. From Stealth: your best first strike when you are alone. Else your main attack.",
      body = function(s)
        local key = usualStrike(s, bleedFirst)
        local first = key and "[stealth] " .. name(s, key) .. "; " or ""
        -- a swing on the way in would end Stealth before the strike
        return "#showtooltip\n/startattack [nostealth]\n/cast " .. first .. name(s, builder(s))
      end },
    { name = "CC Stealth", about = "Hides you. Pressing it twice does not show you again.",
      body = function(s) return s:known("Stealth") and "#showtooltip " .. name(s, "Stealth") .. "\n/cast [nostealth,nocombat] " .. name(s, "Stealth") or nil end },
    { name = "CC Crit", about = "Cold Blood and Eviscerate in one press.",
      body = function(s) return s:known("Cold Blood") and ("#showtooltip %s\n/cast %s\n/cast %s"):format(name(s, "Eviscerate"), name(s, "Cold Blood"), name(s, "Eviscerate")) or nil end },
    { name = "CC Blind", about = "Stops your swing first, which would wake the enemy.",
      body = function(s) return s:known("Blind") and ("#showtooltip %s\n/stopattack\n/cast %s"):format(name(s, "Blind"), name(s, "Blind")) or nil end },
    { name = "CC Tea", about = "Thistle Tea: a full bar of energy, every 5 minutes.",
      body = function(s) return s.itemCount and (s.itemCount(7676) or 0) > 0 and "#showtooltip\n/use item:7676" or nil end },
    poisonMacro("CC Poison", "Instant Poison"), poisonMacro("CC Deadly", "Deadly Poison"),
  }
end

local REACT = { { "Kick" }, { "Evasion" }, { "Gouge" }, { "Kidney Shot" }, { "Vanish" }, { "macro:CC Blind", "Blind" }, { "Sprint" }, { "Feint" },
  { "macro:CC Tea" }, { "item:healingpotion" }, { "item:bandage" }, { "racial:react" } }
local function bars(fight)
  return {
    fight = fight, react = REACT,
    prep = { { "macro:CC Poison", "Instant Poison" }, { "macro:CC Deadly", "Deadly Poison" }, { "book:Pick Lock" }, { "book:Detect Traps" }, { "book:Disarm Trap" },
      { "macro:CC Rest" }, { "item:hearth" }, { "racial:prep" } },
    forms = { stealth = { { "macro:CC Pull" }, { "Cheap Shot" }, { "Garrote" }, { "Ambush" }, { "Backstab" }, { "Sap" }, { "book:Pick Pocket" }, { "book:Distract" } } },
  }
end
local STEALTH, CRIT = { "macro:CC Stealth", "Stealth" }, { "macro:CC Crit", "Cold Blood" }

-- The key casts only the main attack. A list with finishers would stand still on each one until you have
-- the points; and a strike from hiding would block it for everybody who walks up.
local MAIN = { ["Sinister Strike"] = true, ["Hemorrhage"] = true, ["Mutilate"] = true }
local function smart(...)
  local out = { attack = true, skip = {} }
  for _, spells in ipairs({ ... }) do for key in pairs(spells) do out.skip[key] = not MAIN[key] or nil end end
  return out
end

---------------------------------------------------------------------------
-- The road to 60, and where this comes from
---------------------------------------------------------------------------

local SUPPLIES = {
  { item = 5140, name = "Flash Powder", needs = "Vanish", low = 5 },
  { item = 5530, name = "Blinding Powder", needs = "Blind", low = 3 },
}
local ICON = "Interface\\Icons\\"
local MILESTONES = {
  { level = 10, text = "Your class quest", hint = "Your trainer has it, unless you are Skyborne: it gives a good dagger. Learn Pick Pocket first.", icon = ICON .. "INV_Weapon_ShortBlade_05" },
  { level = 16, text = "Learn to pick locks", hint = "Your trainer teaches Pick Lock and has a quest to practise. Get to 80: the poison quest needs it.", icon = ICON .. "Spell_Nature_MoonKey" },
  { level = 20, text = "Your poisons", hint = "From Mathias Shaw in Stormwind or Shenthul in Orgrimmar. Needs Pick Pocket and lockpicking 80. It poisons you: the next quest cures that.", icon = ICON .. "Ability_Poisons",
    done = function(s) return s:known("Poisons") end },
  { level = 22, text = "Vanish", hint = "Your way out of a lost fight. Each one uses up a Flash Powder: buy five.", icon = ICON .. "Ability_Vanish" },
  { level = 24, text = "Shank", hint = "It gives you energy. It needs a weapon in your left hand.", icon = ICON .. "Ability_Rogue_Eviscerate" },
  { level = 26, text = "Cheap Shot", hint = "A new strike from Stealth: a dangerous enemy cannot move or hit you for 4 seconds.", icon = ICON .. "Ability_CheapShot" },
  { level = 30, text = "Choose your way", hint = "Combat is the easiest. Subtlety gets its main attack now, Assassination at 40. A trainer can reset your talents.", icon = ICON .. "Ability_Marksmanship" },
  { level = 40, text = "The big talents", hint = "Your build gets its strongest ability about now. With two daggers, Assassination is a good choice from here on.", icon = ICON .. "Spell_Shadow_ShadowWordDominate" },
  { level = 50, text = "A class quest for a good reward", hint = "A Simple Request, from the Rogue trainer in a big city. The last part is in the Sunken Temple: bring a group.", icon = ICON .. "INV_Misc_Note_01" },
}

local IV, READ = "https://www.icy-veins.com/wow-forever/", "2026-12-27"
local CALC = IV .. "rogue-talent-calculator#tc-"
local function sources(spec, leveling, rotation, talents, overview)
  return {
    { site = "Icy Veins", for_ = "what changed in December", read = READ, updated = overview, url = IV .. spec .. "-rogue-melee-dps-pve-guide" },
    { site = "Icy Veins", for_ = "leveling", read = READ, updated = leveling, url = IV .. spec .. "-rogue-leveling" },
    { site = "Icy Veins", for_ = "rotation at 60", read = READ, updated = rotation, url = IV .. spec .. "-rogue-melee-dps-pve-rotation-cooldowns-abilities" },
    { site = "Icy Veins", for_ = "talents at 60", read = READ, updated = talents, url = IV .. spec .. "-rogue-melee-dps-pve-spec-builds-talents" },
    { site = "Icy Veins", for_ = "class quests", read = READ, updated = "2026-11-18", url = IV .. "rogue-class-quests" },
    { site = "Maxroll", for_ = "leveling", read = READ, updated = "2026-12-08", url = "https://maxroll.gg/wow-forever/class-guides/rogue-leveling-guide" },
    { site = "Maxroll", for_ = "level 60", read = READ, updated = "2026-12-10", url = "https://maxroll.gg/wow-forever/class-guides/rogue-endgame-guide" },
    { site = "Warcraft Tavern", for_ = "leveling and talents", read = READ, url = "https://www.warcrafttavern.com/forever/guides/rogue-leveling/" },
    { site = "foreverchanges.pro", for_ = "spells, levels and costs", read = READ, updated = "2026-12-22", url = "https://foreverchanges.pro/spellbook/rogue" },
  }
end

---------------------------------------------------------------------------
-- Combat
---------------------------------------------------------------------------

local function never() return false end
local function sinister() return "Sinister Strike" end

ns.RegisterProfile({
  class = "ROGUE", spec = "Combat", default = true, role = "damage", power = "energy", freeDamage = "your melee swings",
  sources = sources("combat", "2026-11-30", "2026-12-09", "2026-12-09", "2026-12-18"),
  spells = Kit.spells(SPELLS),
  opener = join({ sneak(never) }, fromHiding(never), { WALK_UP }),
  priority = join(fromHiding(never), SAFETY, {
    RIPOSTE,
    { spell = "Blade Flurry", when = bigFight, why = function(s) return crowd(s) and "Every hit also lands on a second enemy." or "You swing faster for 15 seconds." end },
    -- not at the first press: with a full bar the extra energy is lost, and in a group the tank needs a moment
    { spell = "Adrenaline Rush", when = function(s) return bigFight(s) and s.fightTime > 3 and (not s.power or s.power < 60) end,
      why = "Your energy comes back twice as fast. Keep it for hard fights." },
    SLICE, SHANK, EXPOSE,
    { spell = "Cold Blood", points = 5, when = function(s) return facing(s) and tough(s) end, why = COLD_BLOOD_WHY },
    -- one source: Icy Veins, for its build with a dagger. Its Backstab may give a second point.
    { spell = "Eviscerate", points = 4, when = backstabs, why = "Four combo points: spend them, Backstab can give two at once." },
    EVISCERATE, LAST_HIT, BACKSTAB,
    -- not a cheaper one in between: the energy of Backstab would never come together
    { spell = "Sinister Strike", when = function(s) return building(s) and not backstabs(s) end, why = STRIKE_WHY },
  }),
  filler = FILLER,
  choices = choices(
    never,
    function(s) return spendEarly(s, "First, with two points: you swing faster.") end, {},
    { { "Slice and Dice", "First, with two points or more: you swing faster. Not on an enemy that is nearly dead." },
      { "Eviscerate", "With five points, after Slice and Dice: a big hit." } }),
  checklist = CHECKLIST,
  tips = { TIP.points, TIP.flurry, TIP.evasion, TIP.slice, TIP.shank, TIP.early },
  macros = macros(sinister, never),
  smart = smart(SPELLS),
  bars = bars({ { "macro:CC Pull", "Sinister Strike" }, { "Eviscerate" }, { "Slice and Dice" }, { "Shank" }, { "Riposte" }, { "Blade Flurry" }, { "Adrenaline Rush" },
    CRIT, { "Expose Armor" }, { "Backstab" }, STEALTH, { "racial:fight" } }),
  supplies = SUPPLIES, milestones = MILESTONES,
  -- Warcraft Tavern's order first, not Icy Veins': Maxroll and Timesaver take the same road, and it has
  -- Dual Wield Specialization, doubled in December, ten levels earlier.
  builds = {
    { name = "Warcraft Tavern: Combat leveling", link = "https://www.warcrafttavern.com/forever/tools/talent-calculator/rogue#?t=A11B11000555669688bdeeffhggiiiiimmpmmmbfA22277722aa444" },
    { name = "Icy Veins: Combat leveling", link = CALC .. "iihhhmmlllom66nrvvwwtuuuusssssxuwSS1122233322c8855a~70755-6b631983" },
    { name = "Icy Veins: Combat at 60, dungeons", link = CALC .. "222223335554488ahhhiilmmmpp66nnrvvwwwSStuuuuusxssss~70755-6b631983" },
    { name = "Icy Veins: Combat at 60, raids (Venom)", link = CALC .. "hhhiilmmmppnn66rvvwwwSStusssss222223335554488a9999g~71139-3690ff24" },
    { name = "Icy Veins: Combat at 60, with a dagger (Backstab)", link = CALC .. "iihhhkkkmmmnn66wwvvwrSStuuusssssx2222233355588AAAAA~70755-6b631983" },
  },
})

---------------------------------------------------------------------------
-- Assassination
---------------------------------------------------------------------------

-- Mutilate gives two or three points, so spending starts at three (Icy Veins, Maxroll, Timesaver;
-- Warcraft Tavern waits for five). Not while Cold Blood is ready in a tough fight: that wants a full one.
local function coldBloodSoon(s) return s:known("Cold Blood") and s:ready("Cold Blood") == true and tough(s) end
local function mutilateBleed(s) return mutilates(s) and lives(s, 18) end
local function enough(s) return mutilates(s) and s:comboPoints() >= (coldBloodSoon(s) and 4 or 3) end

ns.RegisterProfile({
  class = "ROGUE", spec = "Assassination", role = "damage", power = "energy", freeDamage = "your melee swings",
  sources = sources("assassination", "2026-11-30", "2026-12-08", "2026-12-09", "2026-12-18"),
  spells = Kit.spells(SPELLS, { ["Mutilate"] = { core = true, melee = true, harm = true, builds = 2 } }),
  opener = join({ sneak(mutilateBleed) }, fromHiding(mutilateBleed), { { spell = "Mutilate", why = "Walk up to it and start with both daggers." }, WALK_UP }),
  priority = join(fromHiding(mutilateBleed), SAFETY, {
    RIPOSTE,
    SLICE, SHANK,
    { spell = "Cold Blood", when = function(s) return facing(s) and tough(s) and s:comboPoints() >= (mutilates(s) and 4 or 5) end, why = COLD_BLOOD_WHY },
    { spell = "Eviscerate", when = enough, why = "Enough combo points: spend them on this big hit." },
    EVISCERATE, LAST_HIT,
    { spell = "Mutilate", when = building, why = "Both daggers at once, for two combo points. Poison makes it hit much harder." },
    BACKSTAB,
    -- With daggers it waits for the energy of Mutilate: a cheaper strike each time would never get there.
    -- Enough energy and still no Mutilate: the game does not say what you hold, and it is no dagger.
    { spell = "Sinister Strike", when = function(s) return building(s) and (not mutilates(s) or s:powerAtLeast(60) == true) end, why = STRIKE_WHY },
  }),
  filler = FILLER,
  choices = choices(
    mutilateBleed,
    function(s) return spendEarly(s, "First: faster swings mean more poison.") end, {},
    { { "Slice and Dice", "First: faster swings also mean more poison." },
      { "Eviscerate", "While you already swing faster: from three points with Mutilate, before that with five." } }),
  checklist = join(CHECKLIST, {
    { needs = "Mutilate", check = noDagger, label = "No dagger", icon = ICON .. "INV_Weapon_ShortBlade_05",
      hint = "Mutilate needs a dagger in each hand." },
  }),
  tips = { TIP.points,
    function(f, s) if mutilates(s) and n(f, "Sinister Strike") > n(f, "Mutilate") then return "Mutilate gives two combo points at once: wait for its energy instead of using Sinister Strike." end end,
    TIP.evasion, TIP.slice, TIP.shank,
    function(f, s)
      if f.elite and n(f, "Eviscerate") > 0 and unused(f, s, "Cold Blood") then return "Cold Blood was ready: press it just before a big Eviscerate." end
    end },
  macros = macros(function(s) return mutilates(s) and "Mutilate" or "Sinister Strike" end, mutilateBleed),
  smart = smart(SPELLS),
  bars = bars({ { "macro:CC Pull", "Mutilate", "Sinister Strike" }, { "Eviscerate" }, { "Slice and Dice" }, { "Shank" }, CRIT, { "Sinister Strike" }, { "Riposte" },
    { "Expose Armor" }, { "Backstab" }, STEALTH, { "racial:fight" } }),
  supplies = SUPPLIES, milestones = MILESTONES,
  builds = {
    { name = "Icy Veins: Assassination leveling (best from 40)", link = CALC .. "1122233322c8855a9999gRRRRfffR9dAAAAAhhhjjmmmkkk66nn~70755-6b631983" },
    -- decoded from the page: it has no link
    { name = "Maxroll: Assassination from 40", points = {
      { 10, 11, "Remorseless Attacks" }, { 12, 14, "Malice" }, { 15, 17, "Ruthlessness" }, { 18, 19, "Malice" }, { 20, 21, "Lethality" },
      { 22, 24, "Improved Slice and Dice" }, { 25, 25, "Cold Blood" }, { 26, 29, "Vile Poisons" }, { 30, 30, "Venom" }, { 31, 34, "Relentless Strikes" },
      { 35, 37, "Seal Fate" }, { 38, 38, "Relentless Strikes" }, { 39, 39, "Vile Poisons" }, { 40, 40, "Mutilate" }, { 41, 42, "Efficient Strikes" },
      { 43, 45, "Coup de Grace" }, { 46, 48, "Puncturing Wounds" }, { 49, 51, "Precision" }, { 52, 53, "Composure" }, { 54, 55, "Endurance" },
      { 56, 56, "Flawless Execution" }, { 57, 59, "Aggression" }, { 60, 60, "Opportunity" } } },
    { name = "Icy Veins: Assassination at 60", link = CALC .. "22222333555c488999abbRRRRRgfffdiihhhkkkmmm66nnrwwwA~70755-6b631983" },
  },
})

---------------------------------------------------------------------------
-- Subtlety
---------------------------------------------------------------------------

local SHADOWS = {
  ["Hemorrhage"] = { core = true, melee = true, harm = true, builds = 1, mark = 15 },
  -- Not `stealth`: Ghostly Strike lets it work without
  ["Garrote"]    = { melee = true, harm = true, builds = opens(1), debuff = SPELLS["Garrote"].debuff },
  -- Boot Knife: 20% a rank for two points, so sure at its fifth
  ["Shank"]      = { melee = true, harm = true, cdTime = SPELLS["Shank"].cdTime, builds = function(s) return rank(s, "Boot Knife") >= 5 and 2 or 0 end },
  ["Ghostly Strike"] = { melee = true, harm = true, builds = 1 },
  ["Premeditation"] = { builds = 2, offGcd = true },
  ["Rupture"]    = { melee = true, harm = true, spends = true, debuff = function(s, points) return 6 + 2 * points + 6 * rank(s, "Blood Splatter") end },
  ["Death Mark"] = { harm = true, spends = true, mark = 6 },
  ["Preparation"] = { self = true },
}
local function always() return true end
local function garroteLow(s) return s:known("Garrote") and bleeds(s) and s:debuffLeft("Garrote") < 3 and lives(s, 9) end
-- With more points there is no room for the ones Garrote gives, and its seven seconds run out.
local function opensGarrote(s) return garroteLow(s) and s:comboPoints() <= 2 end
-- Hemorrhage is cheaper: pressed each time you can pay for it, the energy of Ghostly Strike never comes together.
local function savesForGhostly(s)
  return opensGarrote(s) and s:known("Ghostly Strike") and s:ready("Ghostly Strike") ~= false and s:powerAtLeast(40) == false
end
local function ruptureLow(s) return s:known("Hemorrhage") and bleeds(s) and s:debuffLeft("Rupture") < 2 end
local DEATH_MARK_WHY = "It saves up part of your damage for 6 seconds, then deals that again. More points save more."
local RUPTURE_WHY = "It bleeds for a long time: armor does not help against that."

ns.RegisterProfile({
  class = "ROGUE", spec = "Subtlety", role = "damage", power = "energy", freeDamage = "your melee swings",
  sources = sources("subtlety", "2026-11-04", "2026-11-04", "2026-11-04", "2026-12-04"),
  spells = Kit.spells(SPELLS, SHADOWS),
  opener = join({ sneak(always) }, fromHiding(always), { { spell = "Hemorrhage", why = "Walk up to it and start with this." }, WALK_UP }),
  priority = join(fromHiding(always), SAFETY, {
    RIPOSTE,
    { spell = "Garrote", when = function(s) return s:sinceCast("Ghostly Strike") < 6.5 and s:comboPoints() <= 3 and garroteLow(s) end,
      why = "Ghostly Strike lets you use it without Stealth, for a few seconds." },
    { spell = "Shank", when = function(s) return roomForShank(s) and (rank(s, "Boot Knife") == 0 or s:comboPoints() <= 3) end,
      why = function(s) return rank(s, "Boot Knife") > 0 and "It gives you energy, and often two combo points." or SHANK.why(s) end },
    -- Hidden, the strike comes first: Stealth has its own bar, and this has no button there.
    { spell = "Premeditation", when = function(s) return not s.stealthed and facing(s) and tough(s) and s:comboPoints() <= 3 end, why = "Two combo points for nothing." },
    -- In a tough fight the bleed first: Death Mark counts it double (Icy Veins, Warcraft Tavern, Timesaver).
    -- Only once a talent makes it last: before, it is over so soon that it takes every point, and Death Mark is
    -- the main finisher (Maxroll, Icy Veins' leveling page). A normal enemy dies before the bleed pays.
    { spell = "Rupture", points = 4, when = function(s) return tough(s) and rank(s, "Blood Splatter") > 0 and ruptureLow(s) end, why = RUPTURE_WHY },
    { spell = "Death Mark", points = 4, when = function(s) return lives(s, 6) end, why = DEATH_MARK_WHY },
    { spell = "Rupture", points = 4, when = function(s) return ruptureLow(s) and lives(s, 10) end, why = RUPTURE_WHY },
    -- No Slice and Dice once you have Hemorrhage: Maxroll and the newest Icy Veins page (4 December) dropped it.
    SLICE,
    EVISCERATE, LAST_HIT,
    { spell = "Ghostly Strike",
      when = function(s) return opensGarrote(s) or not s.inGroup and crowd(s) and building(s) end,
      why = function(s) return opensGarrote(s) and "You dodge more, and Garrote works without Stealth for 7 seconds." or "You dodge more for 7 seconds." end },
    BACKSTAB,
    { spell = "Hemorrhage", when = function(s) return building(s) and not savesForGhostly(s) end, why = "Your main attack: cheap, from any side, and it adds a combo point." },
    { spell = "Sinister Strike", when = function(s) return building(s) and not s:known("Hemorrhage") end, why = STRIKE_WHY },
  }),
  filler = FILLER,
  choices = choices(
    always,
    function(s)
      if s:known("Death Mark") then return "Death Mark", DEATH_MARK_WHY end
      if s:known("Hemorrhage") then return "Rupture", "It bleeds, and your main attack makes that stronger." end
      return spendEarly(s, "First, with two points: you swing faster.")
    end, { "Rupture", "Death Mark" },
    { { "Death Mark", "With four or five points, every time it is ready." },
      { "Rupture", "With four or five points, on an enemy that lives long. Keep it on in a dungeon." },
      { "Eviscerate", "With five points when nothing else fits, or when the enemy is nearly dead." },
      { "Slice and Dice", "Until you learn Hemorrhage, with two points or more: you swing faster." } }),
  checklist = CHECKLIST,
  tips = { TIP.points,
    function(f, s) if s:known("Hemorrhage") and n(f, "Sinister Strike") >= 2 then return "Hemorrhage does the work of Sinister Strike for less energy, and hits harder." end end,
    function(f, s) if s:known("Death Mark") and f.targets == 1 and f.elite and f.duration >= 20 and n(f, "Death Mark") <= 1 and n(f, "Rupture") > n(f, "Death Mark") then return "Death Mark is ready again after 10 seconds: use it with four or five combo points." end end,
    TIP.evasion, TIP.shank,
    -- not at one: until the coach knows how long your fights take, the ring asks for it too
    function(f) if n(f, "Rupture") >= 2 and f.duration < 12 then return "It died before Rupture did its work: use Eviscerate on weak enemies." end end },
  macros = macros(function(s) return s:known("Hemorrhage") and "Hemorrhage" or "Sinister Strike" end, always),
  smart = smart(SPELLS, SHADOWS),
  bars = bars({ { "macro:CC Pull", "Hemorrhage", "Sinister Strike" }, { "Eviscerate" }, { "Death Mark", "Slice and Dice" }, { "Shank" }, { "Rupture" }, { "Ghostly Strike" },
    { "Garrote" }, { "Premeditation" }, { "Preparation" }, { "Backstab" }, STEALTH, { "racial:fight" } }),
  supplies = SUPPLIES, milestones = MILESTONES,
  builds = {
    { name = "Icy Veins: Subtlety leveling (best from 30)", link = CALC .. "AAAAAyyyLLJFFFKGKKzzNMBBBPPPPPQii2222233355chhhmmm5~70755-c04a9251" },
    -- The talents of Icy Veins' link in an order the game allows: its own takes two of them too early.
    { name = "Icy Veins: Subtlety at 60 (bleeds)", points = {
      { 10, 14, "Opportunity" }, { 15, 16, "Dirty Deeds" }, { 17, 19, "Camouflage" }, { 20, 22, "Initiative" }, { 23, 23, "Premeditation" }, { 24, 26, "Serrated Blades" },
      { 27, 27, "Ghostly Strike" }, { 28, 29, "Elusiveness" }, { 30, 30, "Hemorrhage" }, { 31, 31, "Preparation" }, { 32, 33, "Dirty Tricks" }, { 34, 34, "Quick Getaway" },
      { 35, 39, "Boot Knife" }, { 40, 40, "Death Mark" }, { 41, 43, "Coup de Grace" }, { 44, 45, "Efficient Strikes" }, { 46, 48, "Precision" }, { 49, 53, "Malice" },
      { 54, 56, "Ruthlessness" }, { 57, 59, "Improved Slice and Dice" }, { 60, 60, "Blood Splatter" } } },
  },
})
