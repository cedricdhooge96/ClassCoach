-- Paladin profiles for WoW Forever. Spell ids are each rank's, lowest first; a
-- spell whose Forever ids are unclear (Holy Light, Flash of Light, Holy Shock)
-- is found by its English name instead.
--
-- Source: Icy Veins' Forever Retribution Paladin guide by Meyra, read in full on
-- 30 November 2026 (introduction of 27 Nov, leveling of 15 Nov, talents of
-- 4 Nov, rotation of 14 Nov, class quests of 27 Nov):
--   https://www.icy-veins.com/wow-forever/retribution-paladin-melee-dps-pve-guide
-- Every rank id, trainer level, cost and cooldown below was checked in Icy
-- Veins' Forever database (db.icy-veins.com/wow-forever) the same day, and again
-- against foreverchanges.pro's Forever spellbook (tools/forever_spells.py). The
-- order matches MythicSim's Forever Retribution list (github.com/sage3648/
-- mythicsim-forever-engine-go, ui/retribution_paladin/apls/basic_ret.apl.json). In
-- Forever a Seal lasts 30 seconds and Judgement does NOT use it up.
--
-- What the coach CANNOT see: Forever hides your buffs in a fight, so your
-- active Seal, the Echo stacks of Unsealed Wrath and the enemy's health are
-- invisible to the addon. The Seal is counted from your own casts (the last one
-- you cast, for 30 seconds), and dropped early when the game reports it removed.
-- The Echo stacks are counted from Forever's swing timer (three swings, then
-- switch), or from your weapon speed when no swing was seen. Hammer of Wrath
-- shows only when the game says it is usable (the enemy is below 20% health).
local _, ns = ...

local function n(f, key) return f.castCount[key] or 0 end

local PALADIN_SPELLS = {
  -- the Seals: a buff on you (30 s). Only one at a time; the last one you cast is the one that is up.
  ["Seal of Righteousness"] = { self = true, core = true, ids = { 20154, 20287, 20288, 20289, 20290, 20291, 20292, 20293 } },
  ["Seal of Command"]       = { self = true, core = true, ids = { 20375, 20915, 20918, 20919, 20920 } },          -- talent, 22 in the build
  ["Seal of the Crusader"]  = { self = true, ids = { 21082, 20162, 20305, 20306, 20307, 20308 }, learn = 6 },
  ["Seal of Wisdom"]        = { self = true, ids = { 20166, 20356, 20357 }, learn = 38 },
  -- off the global cooldown; Improved Judgement (15 and 16 in the build) takes 2 s off. The game's own reading wins out of a fight.
  ["Judgement"]       = { ids = { 20271 }, cd = true, cdTime = 10, harm = true, learn = 4 },
  ["Holy Strike"]     = { ids = { 679, 678, 1866, 680, 2495, 5569, 10332, 10333 }, cd = true, cdTime = 10, harm = true, core = true, learn = 6 },
  ["Consecration"]    = { ids = { 26573, 20116, 20922, 20923, 20924 }, cd = true, cdTime = 8, harm = true, learn = 20 },
  ["Exorcism"]        = { ids = { 879, 5614, 5615, 10312, 10313, 10314 }, cd = true, cdTime = 15, harm = true, learn = 20 },
  ["Hammer of Wrath"] = { ids = { 24275, 24274, 24239 }, cd = true, cdTime = 6, harm = true, learn = 44 },
  ["Holy Wrath"]      = { ids = { 2812, 10318 }, cd = true, cdTime = 60, harm = true, learn = 50 },
  ["Holy Shock"]      = { ids = { 1311606, 20473, 20929, 20930 }, cd = true, cdTime = 10, harm = true },             -- talent (the Shockadin build)
  ["Hammer of Justice"] = { ids = { 853, 5588, 5589, 10308 }, cd = true, cdTime = 60, harm = true, learn = 8 },
  ["Repentance"]      = { ids = { 20066 }, cd = true, cdTime = 60, harm = true },                                   -- talent, 33 in the build
  -- saving yourself
  ["Divine Protection"] = { self = true, ids = { 498, 5573 }, cd = true, cdTime = 300, learn = 6 },
  ["Divine Shield"]     = { self = true, ids = { 642, 1020 }, cd = true, cdTime = 300, learn = 34 },
  ["Lay on Hands"]      = { self = true, ids = { 633, 2800, 10310 }, cd = true, cdTime = 1200, learn = 10 },
  ["Blessing of Protection"] = { self = true, ids = { 1022, 5599, 10278 }, cd = true, cdTime = 300, learn = 10 },
  ["Blessing of Freedom"]    = { self = true, ids = { 1044 }, cd = true, cdTime = 20, learn = 18 },
  ["Holy Light"]        = { self = true },
  ["Flash of Light"]    = { self = true },
  -- before a pull
  ["Blessing of Might"]  = { self = true, ids = { 19740, 19834, 19835, 19836, 19837, 19838, 25291 }, learn = 4 },
  ["Blessing of Wisdom"] = { self = true, ids = { 19742, 19850, 19852, 19853, 19854, 25290 }, learn = 14 },
  ["Blessing of Kings"]  = { self = true, ids = { 20217 }, learn = 20 },
  ["Devotion Aura"]      = { self = true, ids = { 465, 10290, 643, 10291, 1032, 10292, 10293 } },
  ["Retribution Aura"]   = { self = true, ids = { 7294, 10298, 10299, 10300, 10301 }, learn = 16 },
}

local SEALS = { "Seal of Righteousness", "Seal of Command", "Seal of the Crusader", "Seal of Wisdom" }
local CRUSADER = "Seal of the Crusader"

-- What Forever's trainer teaches at each level (Icy Veins' database; talents and quest rewards in brackets).
local TRAINER = {
  [4] = "Judgement, Blessing of Might",
  [6] = "Seal of the Crusader, Holy Strike, Divine Protection",
  [8] = "Hammer of Justice, Purify",
  [10] = "Lay on Hands, Blessing of Protection, Righteous Fury, Seal of Fury",
  [14] = "Blessing of Wisdom",
  [16] = "Retribution Aura",
  [18] = "Blessing of Freedom",
  [20] = "Consecration, Exorcism, Flash of Light, Blessing of Kings",
  [22] = "Seal of Justice, Concentration Aura",
  [24] = "Turn Undead",
  [30] = "Seal of Light, Divine Intervention",
  [34] = "Divine Shield",
  [38] = "Seal of Wisdom",
  [42] = "Cleanse",
  [44] = "Hammer of Wrath",
  [46] = "Blessing of Sacrifice",
  [50] = "Holy Wrath",
  [52] = "Greater Blessing of Might",
  [54] = "Greater Blessing of Wisdom",
  [60] = "Greater Blessing of Kings",
}

-- A fight worth the extra mana: an elite, or a group.
local function tough(s) return s.inGroup or (s.target and s.target.elite) end

-- Exorcism and Holy Wrath only work on these. nil: the game won't say.
local function undeadOrDemon(s)
  local kind = s.target and s.target.kind
  if kind == nil then return nil end
  return kind == "Undead" or kind == "Demon"
end

-- A talent you took: true / false, nil when the game won't list your talents.
local function talented(s, name)
  local have = s.talent and s.talent.have
  if not (have and have.byName and (have.spent or 0) > 0) then return nil end
  return (have.byName[name] or 0) > 0
end

-- The Seal that is up and for how long it has been: the last one you cast in
-- the past 30 seconds. Out of a fight, with buffs readable, what the game says.
local function sealNow(s)
  local best, age = nil, 30
  for _, key in ipairs(SEALS) do
    local t = s:sinceCast(key)
    if t < age then best, age = key, t end
  end
  -- the game reported it gone (a fight's aura update): no Seal, whatever the clock says
  if best and s:buffDropped(best) then return nil end
  if best then return best, age end
  if s.buffs then
    for _, key in ipairs(SEALS) do
      if s:known(key) and s:buff(key) then return key, nil end
    end
  end
  return nil
end

-- Weapon speed: slower than 3.0 is a slow weapon (the guide's line).
local function speed(s) return s.swingSpeed or 3.5 end
local function slowWeapon(s) return speed(s) >= 3.0 end

-- Unsealed Wrath (level 40 in the build): switch Seals to set off the stored ones.
local function twisting(s)
  if not (s:known("Seal of Command") and s:known("Seal of Righteousness")) then return false end
  local took = talented(s, "Unsealed Wrath")
  if took == nil then took = s.level >= 40 and not s:known("Holy Shock") end
  return took and s:manaAtLeast("medium")
end

-- Your damage Seal outside Unsealed Wrath: Seal of Command with a slow weapon
-- (it goes off about 7 times a minute, so slow hard hits suit it), Seal of
-- Righteousness with a fast one or the Shockadin build (it adds to every hit).
local function mainSeal(s)
  if s:known("Seal of Command") and slowWeapon(s) and not s:known("Holy Shock") then return "Seal of Command" end
  return "Seal of Righteousness"
end

-- The Crusader mark on this enemy: the first Judgement on it, with Seal of the
-- Crusader up (Holy Strike refreshes it from level 25: Sacred Arbiter).
local function marked(s) return s:castsOnTarget("Judgement") > 0 end
local function wantMark(s)
  return s:known(CRUSADER) and s:known("Judgement") and not marked(s) and s:manaAtLeast("medium")
end

-- The Seal you should have up now.
local function wantedSeal(s)
  local cur, age = sealNow(s)
  if s.manaLevel == "low" and s:known("Seal of Wisdom") then return "Seal of Wisdom" end
  if twisting(s) then
    -- slow weapon: three swings with Command, then one with Righteousness; a fast weapon the other way round
    local three, one = "Seal of Command", "Seal of Righteousness"
    if not slowWeapon(s) then three, one = one, three end
    -- swings since the Seal went on: counted from the game's swing timer, else from the clock
    local function swings(key)
      local n = s:swingsSince(key)
      if n ~= nil then return n end
      return age and math.floor(age / speed(s)) or 0
    end
    if cur == three then return swings(three) >= 3 and one or three end
    if cur == one then return swings(one) >= 1 and three or one end
    return three
  end
  return mainSeal(s)
end

-- Cast this Seal now: it is the one you want, and it is not up or runs out within 3 seconds.
local function sealDue(s, key)
  if wantedSeal(s) ~= key then return false end
  local cur, age = sealNow(s)
  if cur == CRUSADER and wantMark(s) and s:ready("Judgement") ~= false then return false end
  return cur ~= key or (age ~= nil and age >= 27)
end

local function sealWhy(key)
  return function(s)
    local cur = sealNow(s)
    if key == "Seal of Wisdom" then return "Mana low: Seal of Wisdom. Your hits give mana back; no Consecration for now." end
    if twisting(s) and cur and cur ~= CRUSADER and cur ~= key then
      return ("Switch to %s: your next hit sets off the Echoes of the last Seal."):format(key)
    end
    if cur == key then return key .. " runs out: cast it again." end
    if cur == CRUSADER then return "The enemy is marked: switch to " .. key .. " for your damage." end
    if key == "Seal of Command" then return "Seal of Command: your slow weapon hits hard with it. It lasts 30 seconds." end
    return "Seal of Righteousness: Holy damage on every hit. It lasts 30 seconds."
  end
end

---------------------------------------------------------------------------
-- Retribution: Seals and Judgement, Holy Strike, Consecration
--   1-5    Seal of Righteousness, then hit it; Judgement from 4
--   6+     Seal of the Crusader and Judgement to mark each enemy, then your
--          damage Seal; Judgement and Holy Strike on cooldown
--   20+    Consecration with mana to spare or several enemies; Exorcism
--          on Undead and Demons
--   22+    Seal of Command (talent) with a slow weapon
--   40+    Unsealed Wrath: switch Seals after three swings (Echoes)
--   44+    Hammer of Wrath below 20% health
--   50+    Holy Wrath against several Undead or Demons
---------------------------------------------------------------------------
ns.RegisterProfile({
  class = "PALADIN", spec = "Retribution", tab = 3, default = true,
  freeDamage = "your melee swings",
  mana = { low = 25, medium = 50 },
  restHint = function(s)
    if s.healthPct and s.healthPct < 70 and s:known("Holy Light") then
      return "Drink before the next pull. Health low too? Holy Light on yourself first, then drink."
    end
    return "Drink before the next pull."
  end,
  spells = PALADIN_SPELLS,

  priority = {
    -- 44+: the game says it is usable only when the enemy is below 20% health
    { spell = "Hammer of Wrath",
      when = function(s) return s:usable("Hammer of Wrath") == true end,
      why = "The enemy is below 20% health: Hammer of Wrath finishes it, even if it runs." },
    -- mark the enemy first: more Holy damage from everything you do
    { spell = CRUSADER,
      when = function(s)
        return wantMark(s) and sealNow(s) ~= CRUSADER and s:ready("Judgement") ~= false
          and (tough(s) or s.level < 40 or s:castsOnTarget("Holy Strike") == 0)
      end,
      why = "Seal of the Crusader, then Judgement: it marks the enemy to take more Holy damage." },
    { spell = "Judgement",
      when = function(s) return sealNow(s) == CRUSADER and not marked(s) end,
      why = "Judgement now: the Crusader mark goes on the enemy. Then switch to your damage Seal." },
    { spell = "Seal of Wisdom", when = function(s) return sealDue(s, "Seal of Wisdom") end, why = sealWhy("Seal of Wisdom") },
    { spell = "Seal of Command", when = function(s) return sealDue(s, "Seal of Command") end, why = sealWhy("Seal of Command") },
    { spell = "Seal of Righteousness", when = function(s) return sealDue(s, "Seal of Righteousness") end, why = sealWhy("Seal of Righteousness") },
    -- several Undead or Demons: start it right after a swing (its 2 s cast stops your swings)
    { spell = "Holy Wrath", mana = "medium",
      when = function(s) return undeadOrDemon(s) == true and s:enemies() >= 2 end,
      why = "Several Undead or Demons: Holy Wrath hits them all and stuns them. Start it right after a swing." },
    -- several enemies or a tough fight: Consecration first (the level 60 rotation: "on cooldown")
    { spell = "Consecration", mana = "medium", when = function(s) return s:enemies() >= 2 or tough(s) end,
      why = function(s)
        if s:enemies() >= 2 then return "Several enemies: Consecration under you hits them all for 8 seconds. Stay in it." end
        return "A tough fight: Consecration on cooldown, it hits for 8 seconds."
      end },
    { spell = "Judgement", when = function(s) return sealNow(s) ~= nil end,
      why = function(s)
        local cur = sealNow(s)
        return "Judgement on cooldown: it is off the global cooldown, so press it along with anything else."
          .. (cur == "Seal of Command" and " With Seal of Command it hits twice as hard on a stunned enemy." or "")
      end },
    { spell = "Holy Strike", why = function(s)
        return "Holy Strike on cooldown: cheap extra damage."
          .. (s.level >= 25 and " It also keeps the Crusader mark on the enemy." or "")
      end },
    { spell = "Holy Shock", mana = "medium", why = "Holy Shock on cooldown: your Shockadin damage." },
    -- one enemy: only with mana to spare (it costs more than Judgement and Holy Strike together).
    -- 70% or more, as MythicSim's Forever Retribution list (basic_ret.apl.json) does.
    { spell = "Consecration", mana = "high", when = function(s) return s.manaPct == nil or s.manaPct >= 70 end,
      why = "Mana to spare: Consecration for 8 seconds of extra damage. Skip it if the enemy is nearly dead." },
    { spell = "Exorcism", mana = "medium", when = function(s) return undeadOrDemon(s) == true end,
      why = "An Undead or Demon: Exorcism on cooldown. It hits hard." },
  },
  filler = {
    { label = "Melee", why = function(s)
        local cur = sealNow(s)
        if not cur and s:known("Seal of Righteousness") then return "Keep hitting. Put a Seal back on when you have the mana." end
        return "Keep hitting: your Seal does its damage on your swings."
      end },
  },

  opener = {
    -- Undead and Demons: pull from 30 yards
    { spell = "Exorcism", when = function(s) return undeadOrDemon(s) == true end,
      why = "An Undead or Demon: pull it with Exorcism from 30 yards." },
    { spell = CRUSADER,
      when = function(s) return wantMark(s) and sealNow(s) == nil end,
      why = "Seal of the Crusader before you run in. Judgement as soon as you reach the enemy." },
    { spell = "Seal of Command", when = function(s) return not s:known(CRUSADER) and sealNow(s) == nil and mainSeal(s) == "Seal of Command" end,
      why = "Seal of Command before you run in." },
    { spell = "Seal of Righteousness", when = function(s) return not s:known(CRUSADER) and sealNow(s) == nil and mainSeal(s) == "Seal of Righteousness" end,
      why = "Seal of Righteousness before you run in." },
    -- a Seal is already up: run in and open with Judgement (10 yards)
    { spell = "Judgement", when = function(s) return sealNow(s) ~= nil end,
      why = function(s)
        local mark = sealNow(s) == CRUSADER and " It marks the enemy." or ""
        if s.inMelee then return "In reach: Judgement now." .. mark end
        return "Your Seal is up: run in and open with Judgement as soon as you are in range." .. mark
      end },
  },

  checklist = {
    { buff = { "Blessing of Kings", "Blessing of Might", "Blessing of Wisdom" }, label = "No Blessing",
      fix = function(s) return s:known("Blessing of Kings") and "Blessing of Kings" or "Blessing of Might" end,
      hint = function(s)
        if s:known("Blessing of Kings") then return "Cast Blessing of Kings on yourself: 10% more of every stat." end
        return "Cast Blessing of Might on yourself: more damage. Again after Freedom or Protection."
      end },
    { buff = { "Devotion Aura", "Retribution Aura", "Concentration Aura", "Sanctity Aura" }, label = "No Aura",
      fix = "Devotion Aura",
      hint = function(s)
        return "Turn on Devotion Aura: less damage taken."
          .. (s:known("Retribution Aura") and " In a group with many enemies, Retribution Aura." or "")
      end },
    -- the guide: spare mana after a fight is free health
    { tip = true, label = "Health low", fix = "Holy Light",
      check = function(s)
        return s:known("Holy Light") and s.healthPct ~= nil and s.healthPct < 60 and s.manaPct ~= nil and s.manaPct > 60
      end,
      hint = "Cast Holy Light on yourself: spare mana becomes health, and you skip the food." },
  },

  advice = {
    low = function(s)
      return "Mana low:" .. (s:known("Consecration") and " no Consecration." or "")
        .. (s:known("Seal of Wisdom") and " Seal of Wisdom gives mana back on your hits." or "")
        .. " Hit it and let your Seal work."
    end,
    medium = function(s)
      if not s:known("Consecration") then return "Mana half: keep your Seal up and hit it." end
      return "Mana half: Judgement and Holy Strike, Consecration only on several enemies."
    end,
  },

  tips = {
    function(f, s)
      if s:known("Holy Strike") and n(f, "Holy Strike") == 0 and f.duration > 12 then
        return "Holy Strike wasn't used. Press it every time it is ready (every 10 seconds): it is cheap damage."
      end
    end,
    function(f, s)
      if s:known("Judgement") and n(f, "Judgement") == 0 and f.duration > 10 then
        return "Judgement wasn't used. It is off the global cooldown: press it every time it is ready."
      end
    end,
    function(f, s)
      if n(f, "Consecration") >= 2 and f.targets == 1 and not f.elite and (f.endPct or 100) < 40 then
        return ("Consecration ×%d cost %d mana on one enemy. It costs more than Judgement and Holy Strike together: keep it for groups of enemies.")
          :format(n(f, "Consecration"), f.spentBy["Consecration"] or 0)
      end
    end,
    function(f, s)
      local seals = n(f, "Seal of Righteousness") + n(f, "Seal of Command")
      if seals >= 3 and f.duration < 25 and not twisting(s) then
        return "You cast your Seal again too early. It lasts 30 seconds: cast it again only when it is about to run out."
      end
    end,
    function(f, s)
      if s:known("Seal of Wisdom") and (f.endPct or 100) < 15 and n(f, "Seal of Wisdom") == 0 then
        return "Out of mana after the fight: in long fights, switch to Seal of Wisdom for a while. Your hits give mana back."
      end
    end,
  },

  macros = {
    -- Retired: a Paladin has no single spell that always pulls. Judgement needs a Seal up and
    -- has a cooldown (a sequence waits on it), Exorcism only works on Undead and Demons, and
    -- the Seal to cast first changes with the counted Seal, so a key built from the plan did a
    -- different thing from fight to fight. The copy on a bar is rewritten, never created anew.
    { name = "CC Pull", keepOnly = true,
      about = "Only starts your auto attack on your target. Cast your Seal and Judgement with their own buttons.",
      body = function() return "/startattack [harm,nodead]" end },
    -- the guide's macro: Judgement is off the global cooldown, so both go off at once and the enemy stays asleep
    { name = "CC Repent", about = "Repentance and Judgement together: more Judgement damage, the enemy stays incapacitated.",
      body = function(s)
        if not (s:known("Repentance") and s:known("Judgement")) then return nil end
        return ("#showtooltip %s\n/cast %s\n/cast %s"):format(s.spells["Repentance"].name, s.spells["Repentance"].name, s.spells["Judgement"].name)
      end },
  },

  trainer = TRAINER,

  -- The smart key is one fixed /castsequence: a spell that fails stops it. Hammer of Wrath
  -- (below 20% only), Exorcism and Holy Wrath (Undead and Demons only) keep their own keys.
  -- Every press also starts your auto attack: your Seal works through your swings.
  smart = { attack = true, skip = { ["Hammer of Wrath"] = true, ["Exorcism"] = true, ["Holy Wrath"] = true } },

  manaPotion = false,   -- no button for one on the react bar: Seal of Wisdom and Judgement give mana back
  bars = {
    fight = {
      { "Seal of Command" },
      { "Seal of Righteousness" },
      { "Seal of the Crusader" },
      { "Judgement" },
      { "Holy Strike" },
      { "Consecration" },
      { "Exorcism" },
      { "Hammer of Wrath" },
      { "Holy Shock" },
      { "Holy Wrath" },
      { "Seal of Wisdom" },
      { "racial:fight" },   -- your race's damage cooldown (Data/Racials.lua)
    },
    react = {
      { "Hammer of Justice" },
      { "macro:CC Repent", "Repentance" },
      { "Divine Shield", "Divine Protection" },
      { "Lay on Hands" },
      { "Blessing of Protection" },
      { "Blessing of Freedom" },
      { "Holy Light" },
      { "Flash of Light" },
      { "item:healingpotion" },
      -- no mana potion: twelve buttons, and a Paladin low on mana has Seal of Wisdom and Judgement for it
      { "book:Cleanse", "book:Purify" },
      { "racial:react" },
      { "book:Turn Undead" },
    },
    prep = {
      { "Blessing of Kings", "Blessing of Might" },
      { "Blessing of Might" },
      { "Blessing of Wisdom" },
      { "Devotion Aura" },
      { "Retribution Aura" },
      { "book:Concentration Aura" },
      { "book:Redemption" },
      { "book:Summon Warhorse" },
      -- no prep racial: those are rest and travel extras (Find Treasure, Walk on Air), pressed far less than
      -- a spell of your own, and as a first candidate one would hide Sense Undead
      { "book:Sense Undead" },
      { "macro:CC Rest" },
      { "item:bandage" },
      { "item:hearth" },
    },
  },

  -- From the guide's leveling milestones and class quest page. Levels of talents
  -- follow the build's link (Pursuit of Justice 20, Seal of Command 22,
  -- Repentance 33, Unsealed Wrath 40); the guide's own table says 22 for
  -- Pursuit of Justice and 30 for Repentance.
  milestones = {
    { level = 10, text = "Lay on Hands and Blessing of Protection", icon = "Interface\\Icons\\Spell_Holy_LayOnHands",
      hint = "Your emergency buttons: Lay on Hands heals you to full (for all your mana), Blessing of Protection stops physical damage." },
    { level = 12, text = "Redemption class quest",
      hint = function(s)
        local name = s.faction == "Horde" and "A Lesson in Divinity (Tirisfal Glades)" or "The Tome of Divinity"
        return name .. " teaches Redemption: do it before dungeons, groups count on you to bring the dead back."
      end },
    { level = 20, text = "Consecration, Exorcism and Blessing of Kings", icon = "Interface\\Icons\\Spell_Holy_InnerFire",
      hint = "Blessing of Kings replaces Might. Consecration for groups of enemies; Exorcism on Undead and Demons, also to pull from 30 yards." },
    { level = 20, text = "Your class weapon quest",
      hint = function(s)
        if s.faction == "Horde" then return "Old Fire-Eye (from Danitha at Bandarion Keep) rewards Wolfsbane. A long chain across both continents." end
        return "The Test of Righteousness (Jordan Stilwell, outside Ironforge) rewards Verigan's Fist. A long chain across both continents."
      end },
    { level = 22, text = "Seal of Command", icon = "Interface\\Icons\\Ability_Warrior_InnerRage",
      hint = "Your build's Seal: use it with a slow two-handed weapon. A fast weapon or much Spell Power: Seal of Righteousness." },
    { level = 34, text = "Divine Shield", icon = "Interface\\Icons\\Spell_Holy_DivineIntervention",
      hint = "Immune to all damage for 10 seconds (every 5 minutes): heal up or run." },
    { level = 40, text = "Summon Warhorse quest", icon = "Interface\\Icons\\Spell_Nature_Swiftness",
      hint = function(s)
        if s.faction == "Horde" then return "Starts in Undercity; Danitha Morr at Bandarion Keep teaches Summon Warhorse and riding." end
        return "The Tome of Nobility, Duthorian Rall in Stormwind Cathedral: Summon Warhorse and riding."
      end },
    { level = 40, text = "Unsealed Wrath",
      hint = "Switch Seals: with a slow weapon, three swings with Command, then one with Righteousness. The coach shows when." },
    { level = 44, text = "Hammer of Wrath", icon = "Interface\\Icons\\Ability_Thunderclap",
      hint = "Finishes enemies below 20% health, even ones that run away." },
    { level = 50, text = "Holy Wrath and the Sunken Temple quest",
      hint = "Holy Wrath against several Undead or Demons. The class quest starts in Stormwind Cathedral (Alliance) and ends in Sunken Temple." },
    { level = 60, text = "Epic mount quest chain",
      hint = "Starts with Lord Grayson Shadowbreaker (Stormwind Cathedral) or his Horde counterpart. Expensive: save gold for it." },
  },

  -- Builds you can follow (/coach build). The first is the default; with points
  -- already spent, the one that fits them best is followed.
  talentsName = "Icy Veins: Retribution leveling (18/0/33)",
  builds = {
    -- the leveling page's calculator link (its level slider shows the same first point). Its text calls
    -- Benediction and Sanctified Judgement the default and Deflection, Improved Judgement and Conviction the
    -- option against more damage taken; the link takes the option. Followed as the link says.
    { name = "Icy Veins: Retribution leveling (18/0/33)", first = true,
      link = "https://www.icy-veins.com/wow-forever/paladin-talent-calculator#tc-xxxxxzzBBBFFEDDHIIIDJJJKCLLLLLNOOOOO77444AA4488ccCC~70755-d1899b7d" },
    -- the level 60 builds: Unsealed Wrath (physical, slow weapon) and Shockadin (Holy Shock, Spell Power)
    { name = "Icy Veins: Unsealed Wrath (12/8/31)",
      link = "https://www.icy-veins.com/wow-forever/paladin-talent-calculator#tc-yyyyyzzBBBDDDEFFIIIH5JJJKLLLLLN11111jjjOOOOO44444AA~70755-d1899b7d" },
    { name = "Icy Veins: Shockadin (21/0/30)",
      link = "https://www.icy-veins.com/wow-forever/paladin-talent-calculator#tc-yyyyyzzBBBDDDEFFIIIH5JJJKLLLLLOOOOO44444AA877bcc86d~70755-d1899b7d" },
  },
  -- The leveling build as level ranges, for the level-up line when the game won't list your talents.
  talents = {
    { 10, 14, "Deflection" }, { 15, 16, "Improved Judgement" }, { 17, 19, "Conviction" },
    { 20, 21, "Pursuit of Justice" }, { 22, 22, "Seal of Command" }, { 23, 24, "Sanctified Judgement" },
    { 25, 25, "Sacred Arbiter" }, { 26, 28, "Two-Handed Weapon Specialization" }, { 29, 29, "Sanctified Judgement" },
    { 30, 32, "Vengeance" }, { 33, 33, "Repentance" }, { 34, 34, "Vindication" }, { 35, 39, "Champion of the Light" },
    { 40, 40, "Unsealed Wrath" }, { 41, 45, "Divine Strength (Holy)" }, { 46, 47, "Reverence (Holy)" },
    { 48, 50, "Improved Seals (Holy)" }, { 51, 52, "Holy Conduit (Holy)" }, { 53, 54, "Improved Seals (Holy)" },
    { 55, 56, "Purifying Power (Holy)" }, { 57, 58, "Divine Precision (Holy)" }, { 59, 60, "Vindication" },
  },
})
