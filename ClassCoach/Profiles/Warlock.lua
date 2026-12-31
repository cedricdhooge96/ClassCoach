-- Warlock for WoW Forever: Affliction, Demonology and Destruction, checked against the client data of
-- build 71619 and the guides as they stood on 27 December 2026. Forever split the old curses: a Bane
-- does the damage, a Curse does the rest, and an enemy can have one of each from you.
local _, ns = ...

local Kit = ns.Kit
local n, tough, wandOrMelee = Kit.count, Kit.tough, Kit.wandOrMelee
local took = Kit.took

-- Several enemies on the tank: the next one gets your spells too, also while the wand already fires.
local function spread(s)
  if s.inGroup and s:enemies() >= 3 and s.manaLevel ~= "low" and s:known("Bane of Agony") then
    return "This one has your spells: press Tab and put Bane of Agony on the next."
  end
end

local SPELLS = {
  ["Shadow Bolt"]    = { harm = true, travel = true, core = true },   -- core: without a wand it is the main spell
  -- worth: a good part of Immolate is its first hit, the best part of the slow ones comes last. No
  -- guide gives numbers; Maxroll only says how many seconds an enemy must live.
  ["Immolate"]       = { debuff = 15, worth = 0.25 },
  ["Corruption"]     = { debuff = 18, core = true },
  ["Bane of Agony"]  = { debuff = 24, slot = "bane", worth = 0.5, core = true },
  ["Bane of Doom"]   = { debuff = 60, slot = "bane" },
  ["Curse of the Elements"] = { harm = true, mark = 300, slot = "curse" },
  ["Curse of Weakness"]     = { harm = true, mark = 120, slot = "curse" },
  ["Curse of Recklessness"] = { harm = true, mark = 120, slot = "curse" },
  ["Curse of Tongues"]      = { harm = true, mark = 30, slot = "curse" },
  -- 15% is a fair share of the bar: the sources disagree on the real amount (one tap in game settles it)
  ["Life Tap"]       = { core = true, restores = 0.15 },
  ["Drain Life"]     = { harm = true, channel = 5, core = true },
  ["Drain Soul"]     = { harm = true, channel = 15 },
  ["Rain of Fire"]   = { harm = true, channel = 8, core = true },
  ["Hellfire"]       = { harm = true, channel = 15, core = true, channelWhy = "This burns you too, every second. Hurt? Move: that stops it." },
  ["Fear"]           = { harm = true, mark = 10 },
  ["Demon Skin"]     = { buff = 1800, one = "armor" },
  ["Demon Armor"]    = { buff = 1800, one = "armor" },
  ["Create Firestone"]  = { self = true },
  ["Create Spellstone"] = { self = true },
  ["Summon Imp"]        = { summons = "Imp" },
  ["Summon Voidwalker"] = { summons = "Voidwalker" },
  ["Summon Succubus"]   = { summons = "Succubus" },
  ["Summon Incubus"]    = { summons = "Incubus" },
  ["Summon Felhunter"]  = { summons = "Felhunter" },
  ["Demonic Sacrifice"] = { self = true, needsPet = true },
  ["Shoot"]          = { ids = { 5019 }, core = true, auto = true, channelWhy = spread },   -- no class spell, so not in Data/Spells.lua
}

local AMPLIFY = { buff = 30, offGcd = true }   -- the talent of Affliction and of Destruction

local DEMONS = { "Summon Imp", "Summon Voidwalker", "Summon Succubus", "Summon Incubus", "Summon Felhunter" }
local SOUL_SHARD = 6265

---------------------------------------------------------------------------
-- What the three specs ask about the moment
---------------------------------------------------------------------------

-- nil when the game does not say
local function shards(s) return s.itemCount and s.itemCount(SOUL_SHARD) end
-- Succubus and Incubus do the same: the player has the one whose quest he did.
local function sayaad(s)
  return s:known("Summon Succubus") and "Summon Succubus" or s:known("Summon Incubus") and "Summon Incubus" or nil
end
-- A skull for a level is the only sign that an enemy will live for a full minute.
local function boss(s) return s.inGroup and type(s.target.level) == "number" and s.target.level < 0 end
-- By your usual kill time, alone: the enemy's health is hidden.
local function dying(s, seconds)
  if s.inGroup or not s.killTime then return false end
  local left = s.killTime - s:timeOnTarget()
  return left > 0 and left <= seconds
end
-- Only these leave a Soul Shard ("non-trivial" in the client data). No source says where that ends;
-- five levels under yours still gives experience at every level, so it is on the safe side.
local function nearLevel(s)
  local level = s.target.level
  return type(level) == "number" and (level < 0 or level >= s.level - 5)
end
local function noBane(s)
  return not (s:debuffUp("Bane of Agony") or s:debuffUp("Bane of Doom") or s:debuffUp("Bane of Havoc"))
end

-- Fear sent it away: no big hit now, that brings it back (Warcraft Tavern).
local function scared(s) return s:debuffUp("Fear") end
local function unlessScared(why, ifScared)
  return function(s) return scared(s) and (ifScared or "Not on this one, it runs away: press Tab and fight the other one.") or why end
end
local OTHER = { label = "Other enemy", when = function(s) return scared(s) and s:enemies() >= 2 end, why = "Fear sent this one away. Press Tab and fight the other one." }
local DOT_AND_LEAVE = "It runs away: put this on it, then press Tab and fight the other one."

-- Mana enough for the next spell. The mana level rises late, so that it does not flicker: right after
-- a Life Tap it still says "low". With a group that gave idle seconds of wand between two taps.
local function fed(s) return s:manaAtLeast("medium") or s.inGroup and s:sinceCast("Life Tap") < 5 end
local function missing(key, more)
  return function(s) return s:debuffLeft(key) == 0 and fed(s) and (not more or more(s)) end
end

local function sinceSummon(s, all)
  local since = math.huge
  for _, key in ipairs(all and DEMONS or { "Summon Imp" }) do since = math.min(since, s:sinceCast(key)) end
  return since
end
-- Is a sacrificed demon's power on you? The buff of the Imp is called Burning Shadow (Warcraft Tavern);
-- the names of the others are in no source, so your own cast counts as well.
-- keeps: Demonic Pact, with which only the same demon ends it
local function sacrificed(s, keeps)
  if s:buff("Burning Shadow") or s:buff("Demonic Sacrifice") then return true end
  local since = s:sinceCast("Demonic Sacrifice")
  return since < 7200 and since < sinceSummon(s, not keeps)
end

---------------------------------------------------------------------------
-- Steps the specs share
---------------------------------------------------------------------------

local STEP = {
  -- Alone only from 40, as Warcraft Tavern says: the first ranks add 4 to 6% (client data), too little
  -- for one enemy. Icy Veins starts at 20, Maxroll names no level.
  elements = { spell = "Curse of the Elements", mana = "medium",
    when = function(s)
      return s:debuffLeft("Curse of the Elements") == 0 and (s.target.elite == true or boss(s)) and (s.inGroup or s.level >= 40)
    end,
    why = function(s) return (s.level < 40 and "In a group, on a tough enemy" or "A tough enemy") .. ": all magic hurts it more. This lasts five minutes." end },
  -- No mana rule: it is the cheapest damage a Warlock has at every level.
  agony = { spell = "Bane of Agony", when = noBane, why = unlessScared("Cheap damage that grows: the last seconds hurt most.", DOT_AND_LEAVE) },
  -- Amplify Curse does nothing for Bane of Doom: after that one in every list.
  amplify = { spell = "Amplify Curse", when = function(s) return tough(s) and noBane(s) end, why = "It makes your next Bane of Agony half again as strong." },
  -- Icy Veins and Warcraft Tavern: only when a full minute is left. That is never sure, except on a boss.
  doom = { spell = "Bane of Doom", when = function(s) return boss(s) and noBane(s) end, why = "A boss: one huge hit after a minute." },
  corruption = { spell = "Corruption", when = missing("Corruption"),
    why = unlessScared("It keeps hurting the enemy while you do something else.", DOT_AND_LEAVE) },
  -- After a tap the health has to come back first (your drain, food, a healer). Without the wait an
  -- empty bar would ask for one tap after another until the player is dead. No source gives a number.
  tap = { spell = "Life Tap",
    when = function(s)
      if s:sinceCast("Life Tap") < (not s.inGroup and 12 or s.level < 60 and 10 or 4) then return false end
      -- under 40% (Warcraft Tavern, level 60): with a healer near, sooner is better
      return s.manaLevel == "low" or s.inGroup and s.level == 60 and s.manaPct ~= nil and s.manaPct < 40
    end,
    why = "Mana low: trade health for mana, if your health is above half." },
  -- The lowest rank gives the shard for the least mana.
  shard = { spell = "Drain Soul", rank = 1,
    when = function(s) local have = shards(s) return have ~= nil and have < 2 and nearLevel(s) and dying(s, 5) end,
    why = "Nearly dead: keep this going until it dies and you get a Soul Shard." },
  drain = { spell = "Drain Life", minLevel = 30, when = function(s)
      -- `exists`: not in the plan for a next pull, which starts with a new round
      return fed(s) or s.target.exists and s:sinceCast("Life Tap") < 12
    end,
    why = "Damage that heals you: it brings back what Life Tap cost." },
  -- One channel at a time: whether you need the health is hidden.
  drainHurt = { spell = "Drain Life", mana = "medium",
    when = function(s) return not s.inGroup and s.tanking == true and s.inMelee == true and s:sinceCast("Drain Life") > 12 end,
    why = "It is hitting you: take the health back." },
  -- Which enemy hits whom is hidden, so the text leaves the choice to the player.
  fear = { spell = "Fear", enemies = 2,
    when = function(s) return not s.inGroup and s.target.kind ~= "Undead" and s:sinceCast("Fear") > s.fightTime end,
    why = "Two at once: press Tab and scare one away with this. Not on Undead." },
  -- Both from three enemies (Icy Veins, Warcraft Tavern; Maxroll says five for Affliction). They prefer Hellfire,
  -- and Rain of Fire where that is too dangerous. Your health is hidden in a fight, so Hellfire is only
  -- for who stands between them already: nobody is sent in.
  hellfire = { spell = "Hellfire", mana = "high", enemies = 3,
    when = function(s) return s.inGroup and s.inMelee == true and s.tanking == false and s.fightTime >= 5 end,
    why = "Three or more on the tank, and much health? Burn them all. It burns you too: move to stop it." },
  rain = { spell = "Rain of Fire", mana = "high", enemies = 3,
    when = function(s) return s.inGroup and s.tanking == false and s.fightTime >= 5 end,   -- the tank gets them first
    why = "Three or more on the tank: let it rain on all of them, from far away." },
}

---------------------------------------------------------------------------
-- The pull
---------------------------------------------------------------------------

-- Demon and spell at once: that is what CC Pull does. Bane of Agony starts softly (Warcraft Tavern), and
-- Immolate is cast "while your Demon moves in" (Icy Veins). Warcraft Tavern alone waits a second with it.
local function pullWith(key, alone)
  return function(s)
    local spell = s.spells[key].name
    if s.demon == "Imp" then return "Imp out: cast " .. spell .. " right away. The enemy will come to you." end
    if s.hasPet then return ("Send your %s in and cast %s at once: your pull key does both."):format(s.demon or "demon", spell) end
    return alone
  end
end

-- In a group the ring names the first spell to cast once the tank has the enemy, so there these lists
-- begin like the fight. The bolt that all three sites have on its way as the tank pulls a boss
-- (Shadow Bolt, Soul Fire for Destruction) is left out: the coach tells a group to wait.
local PULL = {
  curse = { spell = "Curse of the Elements", mana = "medium", when = function(s) return s.inGroup and STEP.elements.when(s) end, why = STEP.elements.why },
  -- Warcraft Tavern gives the reason: it is instant, it makes the enemy yours, and it starts so softly
  -- that the demon keeps the enemy. Maxroll opens with Corruption.
  agony = { spell = "Bane of Agony", why = pullWith("Bane of Agony", "Instant, and it marks the enemy as yours.") },
  corruption = { spell = "Corruption", why = pullWith("Corruption", "Pull from as far away as you can.") },
  bolt = { spell = "Shadow Bolt", why = function(s)
      local start = s.hasPet and "Send your demon in and cast from far away: your pull key does both" or "Pull from as far away as you can"
      return start .. (s:known("Immolate") and ". Then Immolate while it flies." or ".")
    end },
}

local function firstKnown(s, keys)
  for _, key in ipairs(keys) do if s:known(key) then return key end end
end

-- order: function(s) returning the pull spells, best first; the same ones as the opener of the spec
local function macros(order)
  local function pet(s) return s:have(DEMONS) and "/petattack [harm,nodead]" or nil end
  -- Amplify Curse takes no time (Warcraft Tavern), so one press can do both.
  local function amplified(s, key) return key == "Bane of Agony" and s:known("Amplify Curse") end
  local function pull(s, plain)
    local key = firstKnown(s, order(s))
    if not (key and pet(s)) then return nil end   -- without a demon it is the plain button
    local more = not plain and amplified(s, key)
    return "#showtooltip" .. (more and " " .. s.spells[key].name or "") .. "\n" .. pet(s) .. "\n" .. (more and "/cast " .. s.spells["Amplify Curse"].name .. "\n" or "") .. "/cast " .. s.spells[key].name
  end
  return {
    { name = "CC Pull", body = function(s) return pull(s) end,
      about = function(s)
        local key = firstKnown(s, order(s))
        return key and "Sends your demon in and casts " .. s.spells[key].name .. "."
          .. (amplified(s, key) and " Amplify Curse goes first when it is ready." or "")
      end,
      why = "Your demon does not stand idle.",
      was = function(s, now) return now == pull(s, true) end },
    Kit.wandMacro("Starts your wand, and your demon attacks too.", pet),
    { name = "CC Shard", about = "The cheapest Drain Soul. Finish an enemy with it.",
      why = "You get the Soul Shard for very little mana.",
      body = function(s)
        local soul = s.spells["Drain Soul"]
        return soul and ("#showtooltip %s\n/cast %s(Rank 1)"):format(soul.name, soul.name) or nil
      end },
  }
end

---------------------------------------------------------------------------
-- Which one now
---------------------------------------------------------------------------

local ARMOR = { id = "armor", name = "armor", of = { "Demon Skin", "Demon Armor" },
  pick = function(s)
    if s:known("Demon Armor") then return "Demon Armor", "You take less damage and heal faster, for 30 minutes." end
    return "Demon Skin", "You take less damage, for 30 minutes."
  end,
  rows = {
    { "Demon Armor", "Always, from level 20: the better one." },
    { "Demon Skin", "Until you learn Demon Armor." },
  },
  note = "Put it on again after you reset your talents: that takes it off." }

local CURSES = { id = "curse", name = "Curse", kind = "info",
  of = { "Curse of the Elements", "Curse of Weakness", "Curse of Recklessness", "Curse of Tongues" },
  pick = function(s)
    if s:known("Curse of the Elements") and (s.inGroup or s.level >= 40) then
      return "Curse of the Elements", "On tough enemies only: all magic hurts them more."
    end
    return false, "None on most enemies: save your mana."
  end,
  rows = {
    { "Curse of the Elements", "Tough enemies: in a group from level 20, alone from 40. All magic hurts them more." },
    { "Curse of Weakness", "An enemy that hits hard with its weapon." },
    { "Curse of Recklessness", "An enemy that runs away: it stays. It also ends your Fear, so never on one you want to scare." },
    { "Curse of Tongues", "An enemy that casts: its spells take longer." },
  },
  note = "One Curse from you on each enemy. A Bane can be there at the same time." }

-- doom: when Bane of Doom is right; more: a row between the two
local function banes(doom, more)
  local list = { id = "bane", name = "Bane", kind = "info", of = { "Bane of Agony", "Bane of Doom" },
    pick = function(s)
      if s.target and s.target.exists and boss(s) and s:known("Bane of Doom") and not s:known("Wrack") then
        return "Bane of Doom", "A boss lives long enough for its one huge hit."
      end
      return "Bane of Agony", "Cheap damage on every enemy that lives a while."
    end,
    rows = {
      { "Bane of Agony", "Every enemy that lives a while. Never again before it ends: the last seconds hurt most." },
      { "Bane of Doom", doom },
    },
    note = "One Bane from you on each enemy: a new one replaces it. A Curse can be there at the same time." }
  if more then
    table.insert(list.of, more[1])
    table.insert(list.rows, 2, more)
  end
  return list
end
local DOOM = "Bosses only, from level 60: one huge hit after a minute."

local MANY = { id = "many", name = "Several enemies", kind = "info", of = { "Rain of Fire", "Hellfire" },
  pick = function() return "Rain of Fire", "Only in a group, on three or more, once the tank has them." end,
  rows = {
    { "Rain of Fire", "In a group, from far away: safe for you." },
    { "Hellfire", "In a group, standing between them. It hits harder, but it burns you every second: move to stop it when you are hurt." },
  } }

-- Nobody knows how long a stone's power stays on the weapon, or whether making one costs a Soul Shard:
-- so it is explained, and a line of the journey list, but never "missing" before every pull.
local SHADOW_STONE = { id = "stone", name = "weapon stone", kind = "info", of = { "Create Firestone", "Create Spellstone" },
  pick = function(s)
    if s:known("Create Spellstone") then return "Create Spellstone", "Make it, then use it on your weapon. Your Shadow spells hit harder." end
    return "Create Firestone", "Make it, then use it on your weapon. It helps your Fire spells a little."
  end,
  rows = {
    { "Create Spellstone", "The one for you, from level 36: your Shadow spells hit harder." },
    { "Create Firestone", "Only until level 36: it helps your Fire spells a little." },
  } }
local FIRE_STONE = { id = "stone", name = "weapon stone", kind = "info", of = SHADOW_STONE.of,
  pick = function() return "Create Firestone", "Make it, then use it on your weapon. Your Fire spells hit harder." end,
  rows = {
    { "Create Firestone", "The one for you, from level 28: your Fire spells hit harder." },
    { "Create Spellstone", "Not for you: it helps Shadow spells." },
  } }

local function out(s, summon)
  return s.demon ~= nil and (SPELLS[summon].summons == s.demon or summon == sayaad(s) and (s.demon == "Succubus" or s.demon == "Incubus"))
end

-- o.group      the Imp in a group while leveling (Destruction)
-- o.sacrifice  function(s) returning the demon to give up for its power and what that gives, or nil
-- o.keeps      function(s): Demonic Pact, a second demon at your side
-- o.imp        when to call the Imp, for the page
-- Returns that demon, what its power gives, and whether you have it already.
local function giveUp(o, s)
  local demon, power = o.sacrifice(s)
  if not demon then return nil end
  local has = sacrificed(s, o.keeps and o.keeps(s))
  -- Every demon but the Imp costs a Soul Shard: without one he would end up with no demon at all.
  if not has and shards(s) == 0 and (o.keeps or demon ~= "Summon Imp" and not out(s, demon)) then return nil end
  return demon, power, has
end
-- For the two specs that fight without a demon after it. Alone, below 60, the Felhunter: so says Icy
-- Veins, the only site with these leveling builds.
local function withoutDemon(inGroup, power)
  return function(s)
    if not s:known("Demonic Sacrifice") then return nil end
    if not s.inGroup and s.level < 60 and s:known("Summon Felhunter") then return "Summon Felhunter", "3% of your health comes back every four seconds" end
    return inGroup(s), power
  end
end
local function pending(o, s)
  local demon, _, has = giveUp(o, s)
  return demon ~= nil and not has
end
local TWINS = { "Summon Succubus", "Summon Incubus" }
local FINE_ALONE = { "Summon Succubus", "Summon Incubus", "Summon Felhunter", "Summon Voidwalker" }
local FINE_IN_GROUP = { "Summon Imp", "Summon Succubus", "Summon Incubus", "Summon Felhunter", "Summon Voidwalker" }
local function eliteAlone(s) return not s.inGroup and s.target ~= nil and s.target.elite == true end

local function demons(o)
  return { id = "demon", name = "demon", kind = "pet",
    of = { "Summon Imp", "Summon Voidwalker", "Summon Succubus", "Summon Incubus", "Summon Felhunter", "Demonic Sacrifice" },
    pick = function(s)
      local give, power, has = giveUp(o, s)
      if give and not has then return give, "Call it, then use Demonic Sacrifice: " .. power .. " for two hours." end
      if has and not o.keeps then return false, "Nothing to do: its power is in you, and a new demon would end it." end
      local best = sayaad(s)
      if shards(s) == 0 and (s.hasPet == false or s.demon == "Imp") then
        local how = s:known("Drain Soul") and " Finish an enemy with Drain Soul to get one." or ""
        if not has then return "Summon Imp", "It costs no Soul Shard, and you have none." .. how end
        if best then return best, "It costs a Soul Shard, and you have none." .. how end
      end
      if s.inGroup and (o.group and s.level < 60 or not best) and not has then return "Summon Imp", "More health for your whole group, and it shoots from far away." end
      if s:known("Summon Voidwalker") and (not best or eliteAlone(s)) then
        return "Summon Voidwalker", eliteAlone(s) and "A tough enemy: let it take the hits for you." or "Alone it is the safest: it takes the hits for you."
      end
      if best then return best, "It hits hardest of all your demons." end
      return "Summon Imp", "Free extra damage, and it costs no Soul Shard."
    end,
    -- a demon the player chose for the enemy at hand is no mistake
    also = function(s)
      local give, _, has = giveUp(o, s)
      if give and not has then return give == sayaad(s) and TWINS or nil end
      if eliteAlone(s) then return nil end
      return s.inGroup and not has and FINE_IN_GROUP or FINE_ALONE
    end,
    rows = {
      { "Summon Imp", o.imp },
      { "Summon Voidwalker", "Alone from level 10 to 19, and later against tough or several enemies: it takes the hits." },
      { "Summon Succubus", "From level 20: the most damage." },
      { "Summon Incubus", "The same as the Succubus: one quest or the other." },
      { "Summon Felhunter", "Against enemies that cast: it can stop a spell and takes magic off you." },
      { "Demonic Sacrifice", o.about },
    } }
end

---------------------------------------------------------------------------
-- What the three specs have in common
---------------------------------------------------------------------------

local questGivers = Kit.side("Gakin in Stormwind", "Gan'rul in Orgrimmar or Carendin in Undercity")   -- not the class trainers

local function checklist(stone, o, more)
  local list = {
    { tip = true, check = function(s) return s.level < 10 and not s:known("Summon Imp") end,
      label = "No Imp yet", icon = "Interface\\Icons\\Spell_Shadow_SummonImp", hint = "A short quest in your starting area gives you your first helper, the Imp. Do it first." },
    { tip = true, check = function(s) return s.level >= 10 and s:known("Summon Imp") and not s:known("Summon Voidwalker") end,
      label = "No Voidwalker yet", icon = "Interface\\Icons\\Spell_Shadow_SummonVoidWalker", hint = function(s) return "It takes the hits for you. " .. questGivers(s) .. " has the quest." end },
    { check = function(s)
        local give, _, has = giveUp(o, s)
        return give ~= nil and not has and s.hasPet == true and out(s, give)
      end,
      needs = "Demonic Sacrifice", fix = "Demonic Sacrifice", label = "Demon's power not used",
      hint = function(s)
        local _, power = o.sacrifice(s)
        return "Use Demonic Sacrifice now: " .. power .. " for two hours."
          .. (o.keeps and " Then call another demon, never the same one." or " Then fight without one.")
      end },
    { tip = true, item = SOUL_SHARD, min = 2, needs = "Drain Soul", label = "Few Soul Shards", icon = "Interface\\Icons\\INV_Misc_Gem_Amethyst_02",
      hint = "Keep two or three: finish an enemy with Drain Soul until it dies. Most demons and your Healthstone cost one." },
    { tip = true, needs = { "Create Firestone", "Create Spellstone" }, check = function(s) return s.mainHandBuff == false end, label = "No weapon stone",
      fix = function(s) return s:known(stone) and stone or "Create Firestone" end,
      hint = "Make one, then use it on your weapon: your spells hit harder." },
    Kit.wandTip(),
  }
  for _, entry in ipairs(more or {}) do table.insert(list, 3, entry) end
  return list
end

local function restHint(s)
  if s:known("Life Tap") then return "Life Tap if your health is high, then eat to get the health back." end
  return "Drink before the next pull."
end

-- fill: function(s) returning the spell the spec casts between the others, or nil for the wand
local function advice(main, fill)
  return {
    low = function(s)
      return "Mana low: " .. (s:known("Life Tap") and "Life Tap if health is above half, then " or "") .. wandOrMelee(s) .. "."
    end,
    medium = function(s)
      local spells = s:have(main)
      local key = fill(s)
      return "Mana half: " .. (spells or "one more Shadow Bolt") .. ", then " .. (key and s.spells[key].name or wandOrMelee(s)) .. "."
    end,
  }
end

local function wandWhy(s) return spread(s) or "Your damage over time works on its own: wand meanwhile, it costs no mana." end

local function drains(s) return s.level >= 30 and s:known("Drain Life") and "Drain Life" or nil end

local TIP = {
  noDemon = function(f, s)
    if f.hadPet == false and f.duration > 6 and s:have(DEMONS) and not sacrificed(s) then
      return "You fought without your demon. Summon it first: it adds free damage and takes hits."
    end
  end,
  wand = function(f, s)
    if s.hasWand and n(f, "Shoot") + n(f, "Rain of Fire") + n(f, "Hellfire") == 0 and f.duration > 10 then
      return "Once your spells are on the enemy, shoot with your wand: it costs no mana."
    end
  end,
  tap = function(f, s)
    if not s:known("Life Tap") then return nil end
    if (f.endPct or 100) < 30 and n(f, "Life Tap") == 0 then
      return "Low on mana: Life Tap while your health is high, then eat."
    end
    -- the ring asks for one every 12 seconds; more is a habit that kills
    if not s.inGroup and n(f, "Life Tap") >= 3 and f.duration < 36 then
      return "Many Life Taps in one fight: tap once, then get the health back before the next."
    end
  end,
  -- Icy Veins, Warcraft Tavern
  earlyBane = function(f)
    local casts = n(f, "Bane of Agony") - ((f.missedBy or {})["Bane of Agony"] or 0)
    if f.targets == 1 and casts >= 2 and f.duration < 22 * (casts - 1) then
      return "Bane of Agony again too soon: its last seconds hurt most. Wait until it has run out."
    end
  end,
  twoEnemies = function(f, s)
    if f.most >= 2 and not s.inGroup and s:known("Fear") and n(f, "Fear") == 0 then
      return "Two at once: scare one away with Fear and kill the other first. Not on Undead."
    end
  end,
}

local MILESTONES = {
  Kit.wandMilestone(),
  { level = 10, text = "Voidwalker quest and a Healthstone", icon = "Interface\\Icons\\Spell_Shadow_SummonVoidWalker",
    hint = function(s) return questGivers(s) .. " has it. Also learn to make a Healthstone: a free heal." end,
    done = function(s) return s:known("Summon Voidwalker") end },
  { level = 20, text = "Succubus or Incubus quest", icon = "Interface\\Icons\\Spell_Shadow_SummonSuccubus",
    hint = function(s) return questGivers(s) .. " has it. Both do the same: pick one." end,
    done = function(s) return sayaad(s) ~= nil end },
  { level = 30, text = "Felhunter quest", icon = "Interface\\Icons\\Spell_Shadow_SummonFelHunter",
    hint = function(s) return questGivers(s) .. " sends you to Strahad Farsan in Ratchet. This demon can stop enemies that cast." end,
    done = function(s) return s:known("Summon Felhunter") end },
  { level = 60, text = "Epic mount quest", icon = "Interface\\Icons\\Ability_Mount_Dreadsteed",
    hint = "Mor'zul Bloodbringer in the Burning Steppes starts it. It costs hundreds of gold and needs a group in Dire Maul, and it gives the riding skill too." },
  { level = 40, text = "Felsteed quest", icon = "Interface\\Icons\\Spell_Nature_Swiftness",
    hint = Kit.side("Strahad Farsan in Ratchet gives you a free mount. No riding skill after it? See Ursula Deline in Stormwind.",
      "Strahad Farsan in Ratchet gives you a free mount. No riding skill after it? See Zevrost in Orgrimmar.") },
  { level = 50, text = "Sunken Temple class quest", hint = "Impsy in Felwood starts it: three strong rewards, and you get all of them." },
}
local function milestones(own) return Kit.join(own, MILESTONES) end

-- What every spec keeps on the prepare bar. The Felhunter has a place of its own: alone he is the demon to give up.
local function prep(stone)
  return {
    { "Demon Armor", "Demon Skin" }, { "Summon Voidwalker" }, { "Summon Imp" }, { "Summon Succubus", "Summon Incubus" },
    { "Demonic Sacrifice" }, { "Summon Felhunter" },
    { "book:Create Healthstone" }, { "book:Create Soulstone" }, { stone, "Create Firestone" },
  }
end
-- Three at most: without Action Bar 4 they stand behind the nine above, so the ability of your race, if it
-- has one for here, takes the place of the bandage. Demonology has ten: there the last one can lose its button.
local BAG = { { "item:hearth" }, { "racial:prep", "item:bandage" }, { "book:Ritual of Summoning" } }

local function sources(...)
  local list = {
    { site = "Warcraft Tavern", for_ = "leveling", read = "2026-12-27", updated = "2026-12-23", url = "https://www.warcrafttavern.com/forever/guides/warlock-leveling/" },
    { site = "Maxroll", for_ = "leveling", read = "2026-12-27", updated = "2026-12-08", url = "https://maxroll.gg/wow-forever/class-guides/warlock-leveling-guide" },
    { site = "Maxroll", for_ = "level 60", read = "2026-12-27", updated = "2026-12-22", url = "https://maxroll.gg/wow-forever/class-guides/warlock-endgame-guide" },
    { site = "Icy Veins", for_ = "class quests", read = "2026-12-27", updated = "2026-11-16", url = "https://www.icy-veins.com/wow-forever/warlock-class-quests" },
    { site = "foreverchanges.pro", for_ = "spells, levels and talents", read = "2026-12-27", updated = "2026-12-22", url = "https://foreverchanges.pro/spellbook/warlock" },
  }
  for i, src in ipairs({ ... }) do
    table.insert(list, i, { site = src[1], for_ = src[2], read = "2026-12-27", updated = src[3], url = src[4] })
  end
  return list
end

---------------------------------------------------------------------------
-- Affliction: damage over time, a demon in front, Life Tap and Drain Life instead of drinking
---------------------------------------------------------------------------

-- Fighting without a demon: Icy Veins from level 41, and the level 60 Wrack build of all three sites.
-- The talent says which way the player went.
local AFFLICTION_DEMON = {
  sacrifice = withoutDemon(function() return "Summon Imp" end, "your Shadow spells do 15% more"),
  imp = "Until level 10, in a group until level 20, and when you have no Soul Shard: it needs none.",
  about = "Only if your build has it: give up the Imp (alone, before level 60, the Felhunter), then fight without a demon.",
}

-- The line of this class in the card "Your job" of a dungeon group.
local function GROUP(s)
  return s.level >= 10 and "Give everybody a Healthstone."
    .. (s:known("Hellfire") and " Hellfire hurts you too: only when the healer agrees." or "") or nil
end

ns.RegisterProfile({
  class = "WARLOCK", spec = "Affliction", role = "damage", default = true,
  group = GROUP,
  freeDamage = "your demon and your wand",
  mana = { low = 25, medium = 55 }, restFix = "Life Tap", restHint = restHint,
  sources = sources({ "Icy Veins", "Affliction leveling", "2026-12-17", "https://www.icy-veins.com/wow-forever/affliction-warlock-leveling" },
    { "Icy Veins", "rotation", "2026-12-17", "https://www.icy-veins.com/wow-forever/affliction-warlock-ranged-dps-pve-rotation-cooldowns-abilities" },
    { "Icy Veins", "level 60 builds", "2026-11-16", "https://www.icy-veins.com/wow-forever/affliction-warlock-ranged-dps-pve-spec-builds-talents" },
    { "Warcraft Tavern", "level 60", "2026-12-23", "https://www.warcrafttavern.com/forever/guides/affliction-warlock/" }),
  spells = Kit.spells(SPELLS, {
    ["Siphon Life"]  = { debuff = 30, worth = 0.6 },
    ["Wrack"]        = { harm = true, channel = 6, core = true },
    ["Amplify Curse"] = AMPLIFY,
  }),

  opener = {
    -- all three sites, of raids; only on a skull, where the tank surely has it before the bolt lands
    { spell = "Shadow Bolt", minLevel = 60, precast = true, when = boss, why = "Start it when the tank runs in, not sooner: it lands just after his first hit." },
    PULL.curse, PULL.agony, PULL.corruption, PULL.bolt,
  },
  priority = {
    STEP.fear,
    STEP.hellfire, STEP.rain,
    STEP.elements,
    { spell = "Bane of Doom", when = function(s) return boss(s) and noBane(s) and not s:known("Wrack") end, why = STEP.doom.why },
    STEP.amplify,
    STEP.agony,
    STEP.corruption,
    { spell = "Siphon Life", when = missing("Siphon Life"),
      why = "It hurts the enemy and heals you, for 30 seconds." },
    -- Every enemy that lives long until Siphon Life takes its place, then only tough ones (Maxroll);
    -- no Wrack build casts it. It gives the least for its mana, so it is the first to go.
    { spell = "Immolate",
      when = function(s)
        if s:debuffUp("Immolate") or scared(s) or s:known("Wrack") or s:known("Siphon Life") and not tough(s) then return false end
        return s.manaLevel == "high" or s.level < 8 and s.manaLevel == "medium"
      end,
      why = function(s) return s.level < 10 and "Your main damage at this level: a hit, then it burns." or (s:known("Siphon Life") and "A strong enemy, or in a group: a big" or "A big") .. " first hit, then it burns." end },
    -- Whether this client lights up the button for it, nobody has written down: so also when the game says that it takes no time.
    -- Not right behind one, when the game may not have taken the free cast back yet.
    { spell = "Shadow Bolt", talent = "Nightfall", when = function(s)
        return s:lit("Shadow Bolt") == true or s:instant("Shadow Bolt") == true and s:sinceCast("Shadow Bolt") > 0.5
      end, why = "It is free of its cast time now: use it at once." },
    STEP.shard,
    STEP.tap,
    OTHER,
    -- It only speeds up what is already on the enemy (Blizzard, 10 November), and it does not heal.
    { spell = "Wrack",
      when = function(s)
        return s:debuffUp("Corruption") and s:debuffUp("Bane of Agony") and (s.inGroup and fed(s) or s:manaAtLeast("high"))
      end,
      why = function(s) return s.inGroup and "Your damage over time on this enemy works twice as fast." or "Mana to spare: your damage over time works twice as fast. Hurt? Then Drain Life." end },
    -- the level 60 build that keeps its demon fills with Shadow Bolt (Warcraft Tavern alone)
    { spell = "Shadow Bolt", when = function(s) return s.inGroup and (s:talent("Ruin") or 0) > 0 and fed(s) end, why = "Your main spell between the others." },
    STEP.drainHurt,
    STEP.drain,
  },
  filler = Kit.wandFiller("Shadow Bolt", wandWhy),

  choices = { demons(AFFLICTION_DEMON), ARMOR, banes(DOOM .. " Not when you fight with Wrack."), CURSES, SHADOW_STONE, MANY },
  checklist = checklist("Create Spellstone", AFFLICTION_DEMON),
  advice = advice({ "Bane of Agony", "Corruption" }, drains),
  tips = {
    TIP.noDemon,
    TIP.earlyBane,
    function(f, s)
      if n(f, "Wrack") > 0 and (n(f, "Corruption") == 0 or n(f, "Bane of Agony") == 0) then
        return "Wrack only speeds up damage that is already there: first Bane of Agony and Corruption."
      end
      if s.level >= 30 and s:known("Drain Life") and f.duration > 15 and n(f, "Drain Life") + n(f, "Wrack") + n(f, "Rain of Fire") + n(f, "Hellfire") == 0 then
        return "Use Drain Life between your other spells: it does damage and heals you."
      end
      return s.level < 30 and TIP.wand(f, s) or nil
    end,
    function(f, s)
      -- with Ruin or Nightfall the ring itself asks for it
      if s:known("Corruption") and s.hasWand and n(f, "Shadow Bolt") >= 3 and (f.endPct or 100) < 45 and (s:talent("Ruin") or 0) + (s:talent("Nightfall") or 0) == 0 then
        return ("%d Shadow Bolts cost %d mana. Damage over time and your wand do it for less."):format(n(f, "Shadow Bolt"), f.spentBy["Shadow Bolt"] or 0)
      end
    end,
    TIP.tap,
    TIP.twoEnemies,
  },

  macros = macros(function() return { "Bane of Agony", "Corruption", "Shadow Bolt" } end),
  bars = {
    -- Bane of Agony keeps its own button: CC Pull also sends your demon, and a second enemy would
    -- take it off the first.
    fight = {
      { "macro:CC Pull", "Shadow Bolt" }, { "macro:CC Wand", "Shoot" }, { "Bane of Agony" }, { "Corruption" },
      { "Drain Life" }, { "Life Tap" }, { "Immolate" }, { "Siphon Life" }, { "Wrack", "Bane of Doom" }, { "Shadow Bolt" },
      { "macro:CC Shard", "Drain Soul" }, { "racial:fight" },
    },
    react = {
      { "Fear" }, { "book:Death Coil" }, { "book:Howl of Terror" }, { "item:healthstone" }, { "item:healingpotion" }, { "Curse of the Elements" },
      { "book:Health Funnel" }, { "book:Banish" }, { "Hellfire", "Curse of Weakness" }, { "Amplify Curse", "Curse of Recklessness" }, { "Rain of Fire" }, { "racial:react" },
    },
    prep = prep("Create Spellstone"), bag = BAG,
  },
  supplies = {},   -- Soul Shards are made, not bought: they are in the checklist
  milestones = milestones({
    { level = 14, text = "Corruption without a cast time", hint = "Five points in Improved Corruption: from now on you can cast it while you run." },
    { level = 30, text = "Drain Life between your other spells", hint = "Train its new rank. It takes the place of your wand and heals what Life Tap costs." },
    { level = 47, text = "Your last big talent", hint = "Wrack makes your damage over time work faster. Put it on your bar yourself: the game no longer does.",
      done = function(s) return s:known("Wrack") end },
  }),
  builds = {
    -- Two of three sites level like this, and the demon stays to the end. A list: the site's link has no order.
    { name = "Warcraft Tavern: Affliction leveling (41/7/3)", points = {
      { 10, 14, "Improved Corruption" }, { 15, 17, "Suppression" }, { 18, 22, "Unholy Power (Demonology)" },
      { 23, 24, "Demonic Energies (Demonology)" }, { 25, 27, "Improved Drains" }, { 28, 28, "Amplify Curse" },
      { 29, 30, "Improved Bane of Agony" }, { 31, 32, "Suppression" }, { 33, 35, "Pandemic" },
      { 36, 36, "Improved Life Tap" }, { 37, 37, "Siphon Life" }, { 38, 40, "Soul Siphon" },
      { 41, 41, "Improved Life Tap" }, { 42, 46, "Shadow Mastery" }, { 47, 47, "Wrack" },
      { 48, 52, "Malevolence" }, { 53, 55, "Fel Concentration" }, { 56, 57, "Nightfall" }, { 58, 60, "Improved Shadow Bolt (Destruction)" },
    } },
    { name = "Icy Veins: Affliction leveling, no demon from 41 (40/11/0)",
      link = "https://www.icy-veins.com/wow-forever/warlock-talent-calculator#tc-111122222066999bbaaadjjjjjllnnnqaaeefffffge03355577~70755-d1899b7d" },
    -- Icy Veins, Warcraft Tavern and Maxroll: the same 51 points
    { name = "Level 60: Wrack, no demon (35/11/5)",
      link = "https://www.icy-veins.com/wow-forever/warlock-talent-calculator#tc-00111112222266999aaaaabbdfffffgjjjjjllnnnqBBBBBeee8~70755-d1899b7d" },
    { name = "Level 60: Shadow Bolt, with a demon (30/0/21)",
      link = "https://www.warcrafttavern.com/forever/tools/talent-calculator/warlock#?t=A1111122222008abbbcccccddhmmmmmC111112222255599999ddd" },
  },
})

---------------------------------------------------------------------------
-- Demonology: Searing Pain marks the enemy for the demon, which does much of the killing
---------------------------------------------------------------------------

-- Demonic Brand comes at 25 and makes Searing Pain worth its mana and its threat; before that it only
-- pulls the enemy off the demon (Warcraft Tavern).
local function brand(s) return s.hasPet ~= false and took(s, "Demonic Brand", 27) end
local function pact(s) return took(s, "Demonic Pact", 40) end
local DEMONOLOGY_DEMON = {
  keeps = pact,
  -- Not before Demonic Pact: until then a new demon ends the power (Icy Veins).
  sacrifice = function(s) if s:known("Demonic Sacrifice") and pact(s) then return "Summon Imp", "your Shadow spells do 15% more" end end,
  imp = "Until level 10, and in a group until level 20. From level 40 only to give it up.",
  about = "Not before level 40. Then give up the Imp and call another demon: you keep both. Never call the Imp again after it.",
}

ns.RegisterProfile({
  class = "WARLOCK", spec = "Demonology", role = "damage",
  group = GROUP,
  freeDamage = "your demon and your wand",
  mana = { low = 25, medium = 55 }, restFix = "Life Tap", restHint = restHint,
  sources = sources({ "Icy Veins", "Demonology leveling", "2026-12-17", "https://www.icy-veins.com/wow-forever/demonology-warlock-leveling" },
    { "Icy Veins", "rotation", "2026-11-04", "https://www.icy-veins.com/wow-forever/demonology-warlock-ranged-dps-pve-rotation-cooldowns-abilities" },
    { "Icy Veins", "level 60 builds", "2026-12-17", "https://www.icy-veins.com/wow-forever/demonology-warlock-ranged-dps-pve-spec-builds-talents" },
    { "Warcraft Tavern", "level 60", "2026-12-23", "https://www.warcrafttavern.com/forever/guides/demonology-warlock/" }),
  spells = Kit.spells(SPELLS, {
    ["Searing Pain"] = { harm = true, mark = 10, core = true },   -- the mark is Demonic Brand
    ["Corruption"]   = { debuff = 18, worth = 0.6, core = true },   -- two seconds to cast until level 51
    ["Soul Link"]    = { self = true, needsPet = true },
    ["Fel Domination"] = { self = true },
  }),

  opener = {
    STEP.doom, PULL.curse,
    { spell = "Searing Pain", when = brand, why = pullWith("Searing Pain", "It marks the enemy.") },
    PULL.agony, PULL.corruption, PULL.bolt,
  },
  priority = {
    STEP.fear,
    STEP.hellfire, STEP.rain,
    STEP.doom,   -- a boss at 60: the Bane and the Curse go before the mark (all three sites)
    STEP.elements,
    { spell = "Searing Pain", when = missing("Searing Pain", function(s) return brand(s) and not scared(s) end),
      why = "It marks the enemy: the next hits of your demon are harder, and it stays on your demon." },
    STEP.agony,
    STEP.corruption,
    -- Icy Veins and Maxroll keep it at 60 as well; Warcraft Tavern skips it there.
    { spell = "Immolate", mana = "high", when = function(s) return not s:debuffUp("Immolate") and not scared(s) and (tough(s) or s.level < 25) end,
      why = function(s) return (s.level >= 25 and "A strong enemy, or in a group: a big" or "A big") .. " first hit, then it burns." end },
    STEP.shard,
    STEP.tap,
    OTHER,
    { spell = "Shadow Bolt", minLevel = 60, when = function(s) return s.inGroup and fed(s) end, why = "Your main spell between the others." },
    -- Icy Veins and Maxroll: the wand is the filler and Drain Life only brings health back. Warcraft
    -- Tavern alone drains until the enemy is dead; here that is for a player without a wand.
    STEP.drainHurt,
    { spell = "Drain Life", when = function(s) return s.target.exists and s:sinceCast("Life Tap") < 12 end, why = "It brings back the health that Life Tap cost." },
    { spell = "Drain Life", minLevel = 30, when = function(s) return not s.hasWand and fed(s) end, why = STEP.drain.why },
  },
  filler = Kit.wandFiller("Shadow Bolt", wandWhy),

  choices = { demons(DEMONOLOGY_DEMON), ARMOR, banes(DOOM), CURSES, SHADOW_STONE, MANY },
  checklist = checklist("Create Spellstone", DEMONOLOGY_DEMON, {
    -- By your own casts: that the link shows as a buff on you is not confirmed, and it ends with the demon.
    { needs = "Soul Link", fix = "Soul Link", label = "No Soul Link",
      check = function(s) return s.hasPet == true and s:buff("Soul Link") ~= true and not pending(DEMONOLOGY_DEMON, s) and s:sinceCast("Soul Link") > sinceSummon(s, true) end,
      hint = "Cast it after every new demon: your demon takes 30% of the damage aimed at you." },
  }),
  advice = advice({ "Bane of Agony", "Corruption" }, function(s)
    return s.inGroup and s.level == 60 and "Shadow Bolt" or not s.hasWand and drains(s) or nil
  end),
  tips = {
    TIP.noDemon,
    function(f, s)
      if f.hadPet and s:known("Searing Pain") and took(s, "Demonic Brand", 27) and f.duration > 10 and n(f, "Searing Pain") == 0 then
        return "Start with Searing Pain: it makes the next hits of your demon harder."
      end
    end,
    function(f, s)
      if s:known("Searing Pain") and not took(s, "Demonic Brand", 27) and n(f, "Searing Pain") > 0 then
        return "Not Searing Pain yet: it pulls the enemy off your demon until you have the talent Demonic Brand."
      end
    end,
    TIP.earlyBane,
    function(f, s) return s.level < 60 and TIP.wand(f, s) or nil end,
    TIP.tap,
    TIP.twoEnemies,
  },

  macros = macros(function(s)
    return { took(s, "Demonic Brand", 27) and "Searing Pain" or "Bane of Agony", "Bane of Agony", "Corruption", "Shadow Bolt" }
  end),
  bars = {
    fight = {
      { "macro:CC Pull", "Shadow Bolt" }, { "macro:CC Wand", "Shoot" }, { "Searing Pain" }, { "Bane of Agony" }, { "Corruption" }, { "Drain Life" },
      { "Life Tap" }, { "Immolate" }, { "Shadow Bolt" }, { "macro:CC Shard", "Drain Soul" }, { "Bane of Doom" }, { "racial:fight" },
    },
    react = {
      { "Fear" }, { "book:Death Coil" }, { "book:Howl of Terror" }, { "item:healthstone" }, { "item:healingpotion" }, { "Curse of the Elements" },
      { "book:Health Funnel" }, { "Fel Domination" }, { "book:Banish" }, { "Hellfire", "Curse of Weakness" }, { "Rain of Fire" }, { "racial:react" },
    },
    prep = {
      { "Demon Armor", "Demon Skin" }, { "Summon Succubus", "Summon Incubus" }, { "Summon Voidwalker" }, { "Summon Imp" }, { "Summon Felhunter" },
      { "Soul Link" }, { "Demonic Sacrifice" }, { "book:Create Healthstone" }, { "book:Create Soulstone" }, { "Create Spellstone", "Create Firestone" },
    },
    bag = BAG,
  },
  supplies = {},
  milestones = milestones({
    { level = 25, text = "Mark the enemy for your demon", hint = "With the talent Demonic Brand, Searing Pain makes the next hits of your demon harder. Start every fight with it." },
    { level = 30, text = "Share the damage with your demon", hint = "The talent Soul Link: cast it after every new demon." },
    { level = 40, text = "Two demons' power at once", hint = "The talent Demonic Pact: call the Imp, use Demonic Sacrifice, then call your other demon." },
  }),
  builds = {
    -- Straight from level 10 (Icy Veins, Maxroll). Warcraft Tavern levels as Affliction and resets at 27.
    { name = "Icy Veins: Demonology leveling (20/31/0)",
      link = "https://www.icy-veins.com/wow-forever/warlock-talent-calculator#tc-kkkkkoonnnrrpppuuutqwxxxjyyyyyz111100222229996aaaaa~71427-116dcc74" },
    { name = "Warcraft Tavern: Demonology leveling (20/31/0)", points = {
      { 10, 14, "Unholy Power" }, { 15, 16, "Demonic Energies" }, { 17, 19, "Fel Vitality" }, { 20, 21, "Master Summoner" },
      { 22, 24, "Demonic Embrace" }, { 25, 27, "Demonic Brand" }, { 28, 28, "Demonic Sacrifice" }, { 29, 29, "Fel Domination" },
      { 30, 30, "Soul Link" }, { 31, 33, "Demonic Knowledge" }, { 34, 34, "Demonic Embrace" }, { 35, 39, "Master Demonologist" },
      { 40, 40, "Demonic Pact" }, { 41, 45, "Improved Corruption (Affliction)" }, { 46, 47, "Improved Life Tap (Affliction)" },
      { 48, 52, "Suppression (Affliction)" }, { 53, 55, "Improved Drains (Affliction)" }, { 56, 58, "Pandemic (Affliction)" },
      { 59, 60, "Malevolence (Affliction)" },
    } },
    -- The Fire build with the Imp is Warcraft Tavern's alone, and it is played differently: left out.
    { name = "Icy Veins: level 60, Shadow (2/31/18)",
      link = "https://www.icy-veins.com/wow-forever/warlock-talent-calculator#tc-12jjjkkkkkonnnqpppssuuuxxxwyyyyyzCCCCCBBBBBGGGGGJJJ~71427-116dcc74" },
    { name = "Warcraft Tavern: level 60, Shadow (2/31/18)",
      link = "https://www.warcrafttavern.com/forever/tools/talent-calculator/warlock#?t=A12B33333666778889aaccfffiiihmmmmmpC111112222299999ddd" },
  },
})

---------------------------------------------------------------------------
-- Destruction: hard fire spells, best with a tank in front; it empties its mana fastest
---------------------------------------------------------------------------

local DESTRUCTION_DEMON = {
  group = true,
  sacrifice = withoutDemon(sayaad, "your Fire spells do 15% more"),
  -- Warcraft Tavern, for dungeons while leveling. At 60 all three sites keep the Succubus or Incubus.
  imp = "Until level 10, and in a group until level 60: more health for everybody. It needs no Soul Shard.",
  about = "Only if your build has it: give up the Succubus or Incubus (alone, before level 60, the Felhunter), then fight without a demon.",
}
-- Shadow and Flame, full at 39: Conflagrate leaves Immolate on, and Shadowburn gives its shard back.
local function flame(s) return (s:talent("Shadow and Flame") or s.level >= 39 and 5 or 0) >= 5 end   -- unreadable talents: as in Kit.took

ns.RegisterProfile({
  class = "WARLOCK", spec = "Destruction", role = "damage",
  group = GROUP,
  freeDamage = "your demon and your wand",
  mana = { low = 25, medium = 55 }, restFix = "Life Tap", restHint = restHint,
  sources = sources({ "Icy Veins", "Destruction leveling", "2026-12-17", "https://www.icy-veins.com/wow-forever/destruction-warlock-leveling" },
    { "Icy Veins", "rotation", "2026-12-17", "https://www.icy-veins.com/wow-forever/destruction-warlock-ranged-dps-pve-rotation-cooldowns-abilities" },
    { "Icy Veins", "level 60 builds", "2026-12-17", "https://www.icy-veins.com/wow-forever/destruction-warlock-ranged-dps-pve-spec-builds-talents" },
    { "Warcraft Tavern", "level 60", "2026-12-23", "https://www.warcrafttavern.com/forever/guides/destruction-warlock/" }),
  spells = Kit.spells(SPELLS, {
    ["Immolate"]     = { debuff = 15, worth = 0.25, core = true },
    ["Incinerate"]   = { harm = true, travel = true, core = true },
    ["Conflagrate"]  = { harm = true, core = true },
    ["Shadowburn"]   = { harm = true },
    ["Bane of Havoc"] = { harm = true, mark = 300, slot = "bane" },
    ["Amplify Curse"] = AMPLIFY,
  }),

  opener = {
    STEP.doom, PULL.curse,
    -- Up to level 9 a Warlock has no spec: the cheap damage first.
    { spell = "Bane of Agony", maxLevel = 9, why = PULL.agony.why },
    { spell = "Corruption", maxLevel = 9, why = PULL.corruption.why },
    -- Icy Veins: two hits before it reaches you. Once Incinerate wants the fire first, Immolate opens.
    { spell = "Shadow Bolt", mana = "medium", when = function(s) return not s.inGroup and not s:known("Incinerate") end, why = PULL.bolt.why },
    { spell = "Immolate", mana = "medium", why = function(s)
        return s:known("Incinerate") and pullWith("Immolate", "It burns, and your next spells need that.")(s) or "In a group, once the tank has the enemy: a hit, then it burns."
      end },
    { spell = "Bane of Agony", why = "Little mana: this is the cheapest way to start." },
    PULL.bolt,
  },
  priority = {
    STEP.fear,
    STEP.hellfire, STEP.rain,
    STEP.doom,
    STEP.elements,
    { label = "Other enemy", when = function(s) return s:debuffUp("Bane of Havoc") and s:enemies() >= 2 end,
      why = "Press Tab and go back to the first one: this one shares in the damage by itself." },
    { spell = "Immolate", when = missing("Immolate", function(s) return not scared(s) end),
      why = function(s)
        return (s:known("Incinerate") or s:known("Conflagrate")) and "It must burn: your other fire spells need it." or "A hit, then it burns."
      end },
    -- One cast a fight: the coach cannot see on whom you want it. Alone the second enemy gets Fear, and
    -- shared damage would bring it back.
    { spell = "Bane of Havoc", enemies = 2, when = function(s) return s.inGroup and s:sinceCast("Bane of Havoc") > s.fightTime end,
      why = "Put it on the enemy you do NOT attack (Tab): it shares in the damage. Then go back." },
    STEP.amplify,
    STEP.agony,
    { spell = "Corruption", when = missing("Corruption", function(s) return tough(s) or s.level < 10 end),
      why = function(s) return s.level >= 10 and not scared(s) and "A strong enemy, or in a group: it keeps hurting it while you cast your other spells." or STEP.corruption.why(s) end },
    -- No mana rule for these two: Shadow Bolt stops in time to leave enough for the finish.
    { spell = "Conflagrate",
      when = function(s) local left = s:debuffLeft("Immolate") return left > 0 and (flame(s) or left <= 4) end,
      why = function(s) return flame(s) and "Instant damage, and the fire keeps burning: use it whenever it is ready." or "The fire is nearly out: turn the rest into one big hit." end },
    { spell = "Shadowburn",
      when = function(s) return (shards(s) or 0) > 0 and (flame(s) or nearLevel(s) and dying(s, 4)) end,
      why = function(s) return flame(s) and "Instant damage, and your fire spells hit harder after it." or "Nearly dead: finish it, and your Soul Shard comes back." end },
    STEP.shard,
    STEP.tap,
    OTHER,
    STEP.drainHurt,
    { spell = "Incinerate", when = fed, why = unlessScared("Your main spell: harder on an enemy that burns.") },
    { spell = "Shadow Bolt", mana = "medium", minLevel = 10, when = function(s) return not s:known("Incinerate") end, why = unlessScared("Your main spell while you have mana.") },
  },
  filler = Kit.wandFiller("Shadow Bolt", "Mana saved: let the wand and the fire finish it."),

  choices = {
    demons(DESTRUCTION_DEMON), ARMOR,
    banes(DOOM, { "Bane of Havoc", "Two or more enemies: on one you do not attack. It takes a part of what you do to the others." }),
    CURSES, FIRE_STONE, MANY,
  },
  checklist = checklist("Create Firestone", DESTRUCTION_DEMON),
  advice = advice({ "Immolate" }, function(s) return s:known("Incinerate") and "Incinerate" or s.level >= 10 and "Shadow Bolt" or nil end),
  tips = {
    TIP.noDemon,
    function(f, s)
      if flame(s) and s:known("Conflagrate") and f.duration > 20 and n(f, "Conflagrate") < 2 and n(f, "Rain of Fire") + n(f, "Hellfire") == 0 then
        return "Use Conflagrate every time it is ready: it no longer puts out your Immolate."
      end
    end,
    function(f, s)
      if n(f, "Immolate") == 0 and f.duration > 12 and s:known("Immolate") then return "Keep Immolate burning on the enemy: it carries your other fire spells." end
    end,
    TIP.tap,
    TIP.twoEnemies,
  },

  macros = macros(function(s)
    if s:known("Incinerate") then return { "Immolate" } end
    return s.level < 10 and { "Bane of Agony", "Corruption", "Shadow Bolt" } or { "Shadow Bolt" }
  end),
  bars = {
    fight = {
      { "macro:CC Pull", "Shadow Bolt" }, { "macro:CC Wand", "Shoot" }, { "Immolate" }, { "Conflagrate" }, { "Shadowburn" }, { "Incinerate", "Shadow Bolt" },
      { "Bane of Agony" }, { "Life Tap" }, { "Corruption" }, { "Bane of Havoc" }, { "macro:CC Shard", "Drain Soul" }, { "racial:fight" },
    },
    react = {
      { "Fear" }, { "book:Death Coil" }, { "book:Howl of Terror" }, { "item:healthstone" }, { "item:healingpotion" }, { "Drain Life" },
      { "Curse of the Elements" }, { "Amplify Curse", "book:Health Funnel" }, { "Hellfire" }, { "Rain of Fire" }, { "Bane of Doom", "book:Banish" }, { "racial:react" },
    },
    prep = prep("Create Firestone"), bag = BAG,
  },
  supplies = {},
  milestones = milestones({
    { level = 20, text = "A spell to finish enemies", hint = "The talent Shadowburn costs a Soul Shard. Use it as the last hit and the shard comes back." },
    { level = 25, text = "Turn the fire into a big hit", hint = "The talent Conflagrate uses up your Immolate: cast it when the fire is nearly out." },
    { level = 40, text = "A new main spell", hint = "The talent Incinerate takes the place of Shadow Bolt. Keep Immolate burning: it makes the new spell stronger." },
  }),
  builds = {
    { name = "Warcraft Tavern: Destruction leveling (17/3/31)", points = {
      { 10, 14, "Bane" }, { 15, 17, "Cataclysm" }, { 18, 19, "Aftermath" }, { 20, 20, "Shadowburn" }, { 21, 23, "Aftermath" },
      { 24, 24, "Ruin" }, { 25, 25, "Conflagrate" }, { 26, 27, "Ruin" }, { 28, 30, "Agonizing Flames" }, { 31, 31, "Bane of Havoc" },
      { 32, 34, "Fire and Brimstone" }, { 35, 39, "Shadow and Flame" }, { 40, 40, "Incinerate" }, { 41, 45, "Suppression (Affliction)" },
      { 46, 47, "Improved Life Tap (Affliction)" }, { 48, 52, "Improved Corruption (Affliction)" }, { 53, 55, "Improved Imp (Demonology)" },
      { 56, 56, "Amplify Curse (Affliction)" }, { 57, 59, "Pandemic (Affliction)" }, { 60, 60, "Malevolence (Affliction)" },
    } },
    { name = "Icy Veins: Destruction leveling, no demon from 56 (6/11/34)",
      link = "https://www.icy-veins.com/wow-forever/warlock-talent-calculator#tc-CCCCCFFFFFHAAGGKIIIJNNNMJOOOOOPJ1111jjjjjllnnnq00GG~70755-d1899b7d" },
    -- the same 51 points as Maxroll's
    { name = "Icy Veins: level 60, with a demon (18/0/33)",
      link = "https://www.icy-veins.com/wow-forever/warlock-talent-calculator#tc-001111122222999aaCCCCCFFFFFEEEGGGGGJJJHKMNNNOOOOOP8~71427-116dcc74" },
    { name = "Icy Veins: level 60, no demon (8/11/32)",
      link = "https://www.icy-veins.com/wow-forever/warlock-talent-calculator#tc-0011111jjjjjllnnnq2CCCCCEEEFFGGGGGHKJJJMNNNFOOOOOPF~71427-116dcc74" },
  },
})
