-- Warrior profiles for WoW Forever: Protection (the default), Arms and Fury.
--
-- Rotations: Icy Veins (Abide), Warcraft Tavern, Maxroll and Method, read 30 December 2026. Numbers:
-- the client's data at foreverchanges.pro (22 December) and Blizzard's hotfix post. Each step below is
-- in at least two of them, or its comment says "one source". Where they disagree:
--   Protection as default  Icy Veins and Method (alone); Maxroll calls it the safest and the slowest. Outdoor
--                          enemies hit 20% harder since 1 December, after most of these pages were written.
--   Spearing Strike        on every enemy: Icy Veins of 17 December. The others are older than the hotfix of
--                          15 December, since when it gives 15 rage instead of costing 15.
--   Overpower before it    Warcraft Tavern, Maxroll, Method. Icy Veins has them the other way round, but the
--                          chance for Overpower is gone after 5 seconds and Spearing Strike loses nothing.
--   Whirlwind, Bloodthirst Icy Veins, and Maxroll at level 60: Whirlwind first, which their builds make stronger.
--                          Bloodthirst first: Warcraft Tavern, Method, and Maxroll while leveling.
--   Execute (Fury)         first: Maxroll, Method, Warcraft Tavern. Icy Veins: Whirlwind before it with rage for both.
--   Berserker Stance (36+) Icy Veins, one source. Maxroll levels in Battle Stance until Improved Tactical Mastery
--                          (level 50 in the build here). That build makes Whirlwind stronger at 36.
--
-- Hidden from the addon: your health and the enemy's, and in a fight the rage number. So Last Stand,
-- Shield Wall and Hamstring for a runner are told between fights and never asked for on the ring.
local _, ns = ...
local Kit = ns.Kit
local n, tough = Kit.count, Kit.tough

local BATTLE_DEFENSIVE, DEFENSIVE_BATTLE, BATTLE_BERSERKER = { "battle", "defensive" }, { "defensive", "battle" }, { "battle", "berserker" }

local function rank(s, talent) return s:talent(talent) or 0 end

local SPELLS = {
  ["Battle Stance"]    = { isForm = "battle" },
  ["Defensive Stance"] = { isForm = "defensive" },
  ["Berserker Stance"] = { isForm = "berserker" },
  ["Battle Shout"]     = { buff = 180 },
  ["Demoralizing Shout"] = { harm = true, mark = 45 },
  ["Bloodrage"]        = { self = true, offGcd = true },
  -- The last three ids are what Vanguard puts in the place of the ranks: without them a Charge with
  -- that talent is not seen, and the game says "not usable" of the old ones in Defensive Stance.
  ["Charge"]           = { form = "battle", harm = true, offGcd = true, ids = { 100, 6178, 11578, 1240287, 1240288, 1240289 } },
  -- 9 to 21 seconds by rank: the client's text says it, this is for when it cannot be read
  ["Rend"]             = { form = BATTLE_DEFENSIVE, melee = true, harm = true, debuff = 15, worth = 0.6, core = true },
  -- 10 to 30 seconds by rank
  ["Thunder Clap"]     = { form = BATTLE_DEFENSIVE, harm = true,
    mark = function(s) return 10 + 4 * math.max(0, math.floor((s.level - 8) / 10)) end },
  ["Sunder Armor"]     = { melee = true, harm = true, mark = 30, stacks = 5 },
  ["Heroic Strike"]    = { melee = true, harm = true, queued = true },
  ["Cleave"]           = { melee = true, harm = true, queued = true },
  ["Victory Rush"]     = { melee = true, harm = true, proc = true },
  ["Hamstring"]        = { form = BATTLE_BERSERKER, melee = true, harm = true },
  ["Execute"]          = { form = BATTLE_BERSERKER, melee = true, harm = true, proc = true },
  -- one cooldown for the two (the client's own table)
  ["Overpower"]        = { form = "battle", melee = true, harm = true, proc = true, cd = "answer" },
  ["Revenge"]          = { form = "defensive", melee = true, harm = true, proc = true, cd = "answer" },
  -- No `interrupt`: the engine would ask for it without a shield too. Each list has it with that condition.
  ["Shield Bash"]      = { form = BATTLE_DEFENSIVE, melee = true, harm = true, cd = "kick" },
  ["Shield Block"]     = { form = "defensive", self = true, offGcd = true },
  ["Shield Wall"]      = { form = "defensive", self = true },
  ["Taunt"]            = { form = "defensive", harm = true, offGcd = true },
  ["Disarm"]           = { form = "defensive", melee = true, harm = true },
  ["Mocking Blow"]     = { form = "battle", melee = true, harm = true },
  ["Retaliation"]      = { form = "battle", self = true },
  ["Challenging Shout"] = { harm = true },
  ["Intimidating Shout"] = { harm = true },
  ["Berserker Rage"]   = { form = "berserker", self = true },
  ["Recklessness"]     = { form = "berserker", self = true },
  ["Intercept"]        = { form = "berserker", harm = true, offGcd = true },
  ["Piercing Howl"]    = { harm = true },
  ["Reckless Swings"]  = { self = true },
}

---------------------------------------------------------------------------
-- What the lists ask
---------------------------------------------------------------------------

-- One flat list out of entries and lists of entries.
local function list(...)
  local out = {}
  for _, item in ipairs({ ... }) do
    if #item > 0 then for _, entry in ipairs(item) do out[#out + 1] = entry end else out[#out + 1] = item end
  end
  return out
end

-- No talent list yet: by the level at which the leveling build takes it.
local function took(s, talent, level)
  local points = s:talent(talent)
  if points then return points > 0 end
  return s.level >= level
end
local function shoutLeft(s) return s:buffLeft("Battle Shout") or math.huge end
local function due(key) return function(s) return s:debuffLeft(key) == 0 end end   -- a bleed cut short is lost
-- A shout or a clap marks everything around you, so not once more for each enemy you turn to.
-- Again in its last 5 seconds, but the 10 seconds of the first Thunder Clap not at half time.
local function nearby(key)
  return function(s)
    local ago, lasts = s:sinceCast(key), s:duration(key) or 0
    return ago > s.fightTime + 1 or ago > lasts - math.min(5, lasts / 5)
  end
end
local clapDue, demoDue = nearby("Thunder Clap"), nearby("Demoralizing Shout")
-- The moment after the last enemy died is still a fight. What you press then is wasted.
local function fighting(s) return s.target ~= nil and s.target.exists and not s.target.dead or s:enemies() > 0 end
local function shield(s) return s.offHand == "shield" end
local function noShield(s) return s.twoHand == true or s.offHand == "weapon" end
-- Later than halfway through your usual kill an armor debuff no longer pays (Maxroll: above 70% health).
local function early(s) return not s.killTime or s:timeOnTarget() < s.killTime * 0.5 end
-- A normal enemy gets two of them; with more enemies the rage is for Thunder Clap.
local function twice(s) return s:stacks("Sunder Armor") < 2 and s:enemies() < 2 and early(s) end
local function empty(s) return s:powerAtLeast(20) == false end
-- Both cost health nobody can see here, so: only early in a fight, and not when many hit you.
local function canBleed(s) return fighting(s) and s.fightTime < 12 and s:enemies() <= 2 end
-- Whirlwind needs the trainer and the stance quest: many a beginner has only one of the two at 36.
local function whirls(s) return s:known("Whirlwind") and s:known("Berserker Stance") end
-- Rage has to be saved for one of these: it is back within two seconds. A spell in the book without
-- its talent does not count (since 23 November Mortal Strike can stay there).
local function saving(s, mains)
  for _, key in ipairs(mains) do
    local yours = s:known(key) and (key ~= "Whirlwind" or whirls(s))
    if yours and s:talent(key) ~= 0 and (s:cooldownLeft(key) or 0) < 2 then return true end
  end
  return false
end

-- Heroic Strike and Cleave: rage to spare only. enough(s): how much that is.
-- Not in a plan: how much rage comes in is not known there.
local function spare(mains, enough)
  local function when(s)
    if s.planned then return false end
    local has = s:powerAtLeast(enough(s))
    if has ~= nil or s:usable("Heroic Strike") ~= true or saving(s, mains) then return has end
    -- The number is hidden. A tank in a group wants Sunder Armor first: only what is left right after one is to spare.
    if s.inGroup and s.role == "tank" and s:known("Sunder Armor") then return s:sinceCast("Sunder Armor") < 1.5 and s:powerAtLeast(s.level < 22 and 20 or 25) == true end
    return true
  end
  return {
    { spell = "Cleave", enemies = 2, when = when, why = "Rage to spare: your next swing hits two enemies." },
    { spell = "Heroic Strike", when = when, why = "Rage to spare: your next swing hits harder. That swing gives no rage." },
  }
end

local RUSH = { spell = "Victory Rush", why = "Lit up after a kill: free damage, and it heals you." }
local SHOUT = { spell = "Battle Shout", when = function(s) return shoutLeft(s) < 5 end, why = "Your shout is gone: more damage for 3 minutes." }
local BASH = { spell = "Shield Bash", when = function(s) return s.targetCasting == true and shield(s) end,
  why = "The enemy is casting: this stops it." }
local BLOODRAGE = { spell = "Bloodrage", when = function(s) return s:powerAtLeast(10) == false and canBleed(s) end,
  why = "Out of rage: a little health for 20 rage." }
local SWINGS = { spell = "Reckless Swings", when = function(s) return empty(s) and canBleed(s) and s.inMelee ~= false end,
  why = "Little rage: your next four hits give more. It costs health, so not when you are hurt." }
local FILLER = { { label = "Melee", why = "Keep swinging: every hit gives you rage." } }

-- "Bloodrage, then the shout": before a pull there is rarely rage left, and the shout costs 10.
local BEFORE = {
  { spell = "Battle Shout", when = function(s) return shoutLeft(s) < 20 end, why = "Shout before you go in: more damage for 3 minutes." },
  { spell = "Bloodrage",
    when = function(s)
      local wanted = shoutLeft(s) < 20 or s.inGroup and s.role == "tank"
      return wanted and s:powerAtLeast(10) == false and (s.healthPct or 100) >= 60
    end,
    why = function(s) return shoutLeft(s) < 20 and "No rage yet: this gives some, for Battle Shout." or "Rage for your first strikes. It costs a little health." end },
}
-- Charge needs 8 yards: next to the enemy already, you just begin.
local function far(s) return s.inMelee ~= true end
local CHARGE = { spell = "Charge", when = far, why = "You run at it, it is stunned for a moment, and you get rage." }
-- Somebody else has the enemy and you are not in the fight yet: it still works. Not worth a change of stance.
local JOIN = { spell = "Charge", when = function(s) return not s.inCombat and far(s) and s:usable("Charge") ~= false end, why = CHARGE.why }
local START = { spell = "Rend", when = function(s) return s.inMelee == true and due("Rend")(s) end, why = "You stand next to it: begin with the bleed." }

---------------------------------------------------------------------------
-- What the specs share for the page "What to use", the bars and the journey
---------------------------------------------------------------------------

-- `info`: a shout costs rage, which nobody has before a pull; the lists ask for it when it can be paid.
local SHOUTS = { id = "shout", name = "shout", kind = "info", of = { "Battle Shout", "Demoralizing Shout" },
  pick = function(s)
    if s:known("Demoralizing Shout") and shoutLeft(s) > 5 and shoutLeft(s) < math.huge and demoDue(s) then
      if s:enemies() >= 2 and (not s.inGroup or s.role == "tank") then return "Demoralizing Shout", "Several enemies: they all hit softer." end
    end
    return "Battle Shout", "More damage for you and your group, for 3 minutes."
  end,
  rows = {
    { "Battle Shout", "Always: more damage for you and your group. It lasts 3 minutes." },
    { "Demoralizing Shout", "Two or more enemies, or an elite: they hit softer for 45 seconds. In a group the tank does it." },
  },
  note = "Each shout costs 10 rage. No rage before a pull? Bloodrage first (from level 10)." }
local NEXT_SWING = { id = "swing", name = "next swing", kind = "info", of = { "Heroic Strike", "Cleave" },
  pick = function(s)
    if s:enemies() >= 2 then return "Cleave", "Two enemies next to you: it hits both." end
    return "Heroic Strike", "One enemy: a harder swing, with rage you do not need."
  end,
  rows = {
    { "Heroic Strike", "One enemy, and more rage than your other strikes need." },
    { "Cleave", "Two enemies or more next to you, and rage to spare." },
  },
  note = "They replace your next swing, and that swing gives no rage. So: only with rage to spare." }

local DEFENSE_ROW = "In trouble: you take 10% less damage. Disarm and Shield Wall only work in it."
local function stances(pick, battle, defensive, berserker, also)
  return { id = "stance", name = "stance", kind = "form", of = { "Battle Stance", "Defensive Stance", "Berserker Stance" }, pick = pick, also = also,
    rows = { { "Battle Stance", battle }, { "Defensive Stance", defensive }, { "Berserker Stance", berserker } },
    note = function(s)
      if s.level < 14 then return "A change of stance throws away all your rage. From level 14 you keep 10." end
      return ("A change of stance throws away your rage above %d. The talent Improved Tactical Mastery lets you keep more."):format(10 + 5 * rank(s, "Improved Tactical Mastery"))
    end }
end
local function inBattle(s, spells)
  local names = s:have(spells)
  return names and "You need it for " .. names .. "." or "Your first stance. You learn others later."
end

local PULL, STRIKE = { "macro:CC Pull", "Charge" }, { "macro:CC Strike", "Heroic Strike" }
-- Arms and Fury in Defensive Stance: put a shield on and survive.
local TURTLE = { PULL, { "Shield Block" }, { "Shield Wall" }, { "Revenge" }, { "Disarm" }, { "Taunt" }, { "Rend" }, STRIKE, { "Cleave" },
  { "Victory Rush" }, { "racial:fight" } }
local PREP = { { "Battle Shout" }, { "Bloodrage" }, { "Battle Stance" }, { "Defensive Stance" }, { "Berserker Stance" }, { "book:Throw" },
  { "item:bandage" }, { "macro:CC Rest" }, { "racial:prep" }, { "item:hearth" } }
local PREP_DAMAGE = list({ { "Recklessness" } }, PREP)

local function castAt(name, about, key)
  return { name = name, about = about, body = function(s)
    local spell = s.spells[key]
    return spell and ("#showtooltip %s\n/cast [@mouseover,harm,nodead][] %s"):format(spell.name, spell.name) or nil
  end }
end
-- [nocombat]: Charge only works before the fight, and there a second press must not take you out of your stance.
local function pullMacro(vanguard)
  return { name = "CC Pull", about = "Charges at the enemy and starts your swings. In a stance without Charge it changes that first.",
    body = function(s)
      if not s:known("Charge") then return nil end
      local from, to = "2/3", s.spells["Battle Stance"]
      if vanguard and vanguard(s) then from, to = "3", s.spells["Defensive Stance"] end
      local stance = to and ("/cast [nocombat,stance:%s] %s\n"):format(from, to.name) or ""
      return "#showtooltip " .. s.spells["Charge"].name .. "\n/startattack [harm,nodead]\n" .. stance .. "/cast " .. s.spells["Charge"].name
    end }
end
-- Method (one source): in Forever a strike you cannot pay for does not start your swings.
local STRIKE_MACRO = { name = "CC Strike", about = "Heroic Strike, and it starts your swings when you have no rage yet.",
  body = function(s)
    local name = s:known("Heroic Strike") and s.spells["Heroic Strike"].name
    return name and ("#showtooltip %s\n/cast %s\n/startattack"):format(name, name) or nil
  end }

local ICON = "Interface\\Icons\\"
local MILESTONES = {
  { level = 4, text = "Charge and Rend", hint = "At the trainer. Start every fight with Charge: it brings rage.", icon = ICON .. "Ability_Warrior_Charge" },
  { level = 10, text = "Quest: Defensive Stance", hint = "Ask your trainer first of all: it gives Defensive Stance, Taunt and Sunder Armor.", icon = ICON .. "Ability_Warrior_DefensiveStance",
    done = function(s) return s:known("Defensive Stance") end },
  { level = 20, text = "Victory Rush", hint = "After a kill, use it on the next enemy: free damage, and it heals you.", icon = ICON .. "Ability_Warrior_Devastate" },
  { level = 20, text = "Quest: your class armor", hint = "Yorus Barleybrew in Lakeshire, or Ruga Ragetotem in Camp Taurajo: a shield now, a chest piece later.", icon = ICON .. "INV_Shield_04" },
  { level = 28, text = "Shield Wall", hint = "A pull goes wrong: shield on, Defensive Stance, and use it early.", icon = ICON .. "Ability_Warrior_ShieldWall" },
  { level = 30, text = "Quest: Berserker Stance", hint = "Klannoc Macleod on Fray Island, off the coast of The Barrens.", icon = ICON .. "Ability_Racial_Avatar",
    done = function(s) return s:known("Berserker Stance") end },
  { level = 50, text = "Quest: a trinket and armor", hint = "Ask a Warrior trainer in a big city: he sends you to the Blasted Lands. The end is a dungeon: go with a group, around level 52.", icon = ICON .. "INV_Potion_01" },
}

-- For who hits hardest. A tank would have to leave his stance for it.
local RECKLESSNESS = { level = 50, text = "Recklessness", icon = ICON .. "Ability_CriticalStrike",
  hint = "Your strongest 15 seconds, once every 30 minutes, in Berserker Stance. You take 20% more damage: use it on a boss that a tank holds." }

local function source(site, for_, updated, url) return { site = site, for_ = for_, read = "2026-12-30", updated = updated, url = url } end
local IV, WT = "https://www.icy-veins.com/wow-forever/", "https://www.warcrafttavern.com/forever/guides/"
local METHOD = "https://www.method.gg/wow-forever/class-guides/"
local CALC = IV .. "warrior-talent-calculator#tc-"
local function sources(...)
  return list({ ... }, {
    source("Maxroll", "leveling", "2026-12-08", "https://maxroll.gg/wow-forever/class-guides/warrior-leveling-guide"),
    source("Maxroll", "level 60", "2026-12-30", "https://maxroll.gg/wow-forever/class-guides/warrior-endgame-guide"),
    source("Icy Veins", "class quests", "2026-11-16", IV .. "warrior-class-quests"),
    source("Blizzard", "hotfixes", "2026-12-18", "https://news.blizzard.com/en-us/article/24315281/wow-forever-hotfixes-december-18-2026"),
    source("foreverchanges.pro", "spells, levels and talents", "2026-12-22", "https://foreverchanges.pro/spellbook/warrior"),
  })
end

---------------------------------------------------------------------------
-- Tips several specs give
---------------------------------------------------------------------------

local function dumps(f) return n(f, "Heroic Strike") + n(f, "Cleave") end
local function changes(f) return n(f, "Battle Stance") + n(f, "Defensive Stance") + n(f, "Berserker Stance") end
-- trips: strikes of another stance that the ring itself asks for, there and back.
local function restless(home, trips)
  return function(f, s)
    local own = changes(f)
    for _, key in ipairs(trips) do own = own - 2 * n(f, key) end
    if own > 2 then return ("You changed stance %d times: each time you lose rage. Stay in %s."):format(changes(f), home(s)) end
  end
end
local function noCharge(f, s)
  if s:known("Charge") and f.targets == 1 and not s.inGroup and n(f, "Charge") == 0 and f.duration > 8 then
    return "Start with Charge from a few steps away: free rage, and the enemy is stunned."
  end
end
local function rendTwice(f, s)
  local landed = n(f, "Rend") - (f.missedBy["Rend"] or 0)
  if landed >= 2 and f.targets == 1 and f.duration < (landed - 1) * (s:duration("Rend") or 0) then
    return "Let Rend run out before you use it again: the rest of the bleed is lost."
  end
end

---------------------------------------------------------------------------
-- Protection
--   1-13   a two-handed weapon in Battle Stance (Icy Veins, one source)
--   14+    shield and Defensive Stance: Revenge; Shield Block from 16 to light it up
--   25+    Vanguard: Charge without leaving Defensive Stance
--   40+    Shield Slam right below Revenge
---------------------------------------------------------------------------

-- Without the talent list: the game saying that Charge works in Defensive Stance.
local function vanguard(s)
  local points = s:talent("Vanguard")
  if points then return points > 0 end
  return s.level >= 25 and s.form == "defensive" and s:usable("Charge") == true
end
-- One enemy that lives long. In a pack of elites the pack comes first.
local function boss(s) return s.target ~= nil and s.target.elite == true and s:enemies() < 2 end
local function sundered(s) return not s:known("Sunder Armor") or s:stacks("Sunder Armor") >= 5 and s:debuffLeft("Sunder Armor") >= 5 end
-- With a healer behind you the five Sunder Armors come first; alone you want the softer hits at once.
local function settled(s) return boss(s) and (not s.inGroup or sundered(s)) end
-- Icy Veins, 20 December (one source): on a boss the three debuffs go before Shield Slam.
local function bossReady(s) return not boss(s) or sundered(s) and not clapDue(s) and not demoDue(s) end
local SLAM = { "Shield Slam" }
local function blocks(s)
  return fighting(s) and not noShield(s) and s.tanking ~= false and s.inMelee ~= false and s.targetCasting ~= true and s:usable("Revenge") ~= true
end
local function sunderCount(s)
  local have = s:stacks("Sunder Armor")
  if have >= 5 then return "Keep all five on it: every hit does more." end
  return ("%d of 5: every hit does more, and it stays on you."):format(have + 1)
end

ns.RegisterProfile({
  class = "WARRIOR", spec = "Protection", role = "tank", default = true, power = "rage", freeDamage = "your melee swings",
  sources = sources(
    source("Icy Veins", "leveling and talents", "2026-12-20", IV .. "protection-warrior-leveling"),
    source("Icy Veins", "level 60", "2026-12-20", IV .. "protection-warrior-tank-pve-rotation-cooldowns-abilities"),
    source("Warcraft Tavern", "rotation", nil, WT .. "protection-warrior/"),
    source("Method", "rotation and macros", "2026-12-26", METHOD .. "protection-warrior/rotation-and-playstyle")),
  spells = Kit.spells(SPELLS, {
    -- The first stance of a list is where the ring sends you: here the home of this spec.
    ["Charge"]          = { form = DEFENSIVE_BATTLE, harm = true, offGcd = true, ids = SPELLS["Charge"].ids },   -- with Vanguard
    ["Rend"]            = { form = DEFENSIVE_BATTLE, melee = true, harm = true, debuff = 15, worth = 0.6, core = true },
    ["Thunder Clap"]    = { form = DEFENSIVE_BATTLE, harm = true, mark = SPELLS["Thunder Clap"].mark },
    ["Shield Bash"]     = { form = DEFENSIVE_BATTLE, melee = true, harm = true, cd = "kick" },
    ["Shield Slam"]     = { melee = true, harm = true },
    ["Concussion Blow"] = { melee = true, harm = true, offGcd = true },
    ["Last Stand"]      = { self = true, offGcd = true },
  }),

  opener = list(BEFORE, {
    { spell = "Battle Stance", form = { "defensive", "berserker" }, when = function(s) return far(s) and s:known("Charge") and s:ready("Charge") ~= false and not vanguard(s) end,
      why = function(s) return "Charge only works in it." .. (s:known("Revenge") and " Go back to Defensive Stance as you arrive." or "") end },
    { spell = "Charge", when = far, why = function(s)
        if s.inGroup then return "You are the tank: run in first. It is stunned for a moment and you get rage." end
        return CHARGE.why
      end },
    START,
  }),
  priority = list({
    JOIN,
    { spell = "Taunt", when = function(s) return s.inGroup and s.tanking == false end,
      why = "It hits somebody else: this brings it back for 3 seconds. Then hit it." },
    BASH,
    { spell = "Defensive Stance", when = function(s) return s:known("Revenge") and fighting(s) end,
      why = "You take less damage here, and enemies stay on you." },
    RUSH,
    { spell = "Shield Block", when = blocks, why = "You will most likely block the next two hits: less damage, and a block lights up Revenge." },
    { spell = "Thunder Clap", enemies = 2, why = "Several enemies: it hits up to four of them and slows their swings." },
    { spell = "Revenge", why = "It is lit up: your best strike, for almost no rage." },
    { spell = "Shield Slam", when = bossReady, why = "A hard hit with your shield, every 6 seconds." },
    { spell = "Overpower", form = "battle", why = "It dodged: this strike cannot be dodged or blocked. Quick, you have 5 seconds." },
    SHOUT,
    { spell = "Demoralizing Shout", enemies = 2, when = demoDue, why = "Several enemies: they all hit softer for 45 seconds." },
    { spell = "Sunder Armor", when = function(s) return boss(s) and not sundered(s) end, why = sunderCount },
    { spell = "Thunder Clap", when = function(s) return settled(s) and clapDue(s) end, why = "A strong enemy: slow its swings." },
    { spell = "Demoralizing Shout", when = function(s) return settled(s) and demoDue(s) end, why = "A strong enemy: it hits softer for 45 seconds." },
    { spell = "Rend",
      when = function(s)
        if s:debuffLeft("Rend") > 0 or s:enemies() >= 2 and s:known("Thunder Clap") then return false end
        return not s.inGroup or s.tanking == true and (not boss(s) or sundered(s))
      end,
      why = "It bleeds, and armor does not help against that." },
    { spell = "Sunder Armor", when = function(s) return not tough(s) and twice(s) and not saving(s, SLAM) end,
      why = "Your hits do more on it. Two are enough for a normal enemy." },
    -- After the spells: a change costs what rage you have. In a group Taunt keeps you in the other one.
    { spell = "Battle Stance", form = "defensive", when = function(s) return not s:known("Revenge") and not s.inGroup and fighting(s) end,
      why = "Better until level 14: you hit harder here." },
    SWINGS, BLOODRAGE,
  }, spare(SLAM, function(s) return s.level < 40 and 30 or 40 end), {
    -- each cast adds threat, also at five (Icy Veins, Method)
    { spell = "Sunder Armor", when = function(s) return s.inGroup and not saving(s, SLAM) end, why = "Nothing better ready: it keeps the enemy on you. Change targets in a pack." },
  }),
  filler = FILLER,

  choices = {
    stances(function(s)
        if not s:known("Revenge") then return "Battle Stance", inBattle(s, { "Charge", "Overpower" }) end
        if s.inCombat or vanguard(s) then return "Defensive Stance", "You take 10% less damage, and Revenge only works in it." end
        return "Battle Stance", "Only to start: Charge works in it. Then Defensive Stance."
      end,
      "To start a fight with Charge, until you have Vanguard (level 25). And for everything until level 14.",
      "From level 14 for every fight: less damage taken, Revenge, Shield Block and Taunt.",
      "Only for a moment: Intercept to reach a runner, Berserker Rage against fear. Then back.",
      function(s) return s.inGroup and "Defensive Stance" or nil end),
    SHOUTS, NEXT_SWING,
  },
  checklist = {
    { label = "No shield", icon = ICON .. "INV_Shield_04", check = function(s) return s:known("Revenge") and noShield(s) end,
      hint = "Put on a shield and a one-handed weapon: you block, and blocking lights up Revenge." },
  },

  tips = {
    function(f, s)
      if s:known("Shield Block") and f.duration > 12 and n(f, "Shield Block") == 0 and n(f, "Revenge") < 2 then
        return "Press Shield Block when something hits you: blocking is what lights up Revenge."
      end
    end,
    function(f, s)
      if s:known("Thunder Clap") and f.targets >= 3 and n(f, "Thunder Clap") == 0 then return "Several enemies: Thunder Clap first. It hits up to four and slows them." end
    end,
    function(f, s)
      if s:known("Revenge") and dumps(f) >= 3 and dumps(f) > n(f, "Revenge") then
        return "Heroic Strike takes the rage of your next swing. Revenge first, and only then the spare rage."
      end
    end,
    function(f, s)
      -- an elite gets the other effects first, and a short fight has little rage
      if s:known("Shield Slam") and not f.elite and n(f, "Shield Slam") < math.floor(f.duration / 18) then return "Shield Slam is back every 6 seconds: use it more often." end
    end,
    function(f, s)
      if not s.inGroup and not f.elite and f.targets == 1 and n(f, "Sunder Armor") >= 4 then return "One or two Sunder Armors are enough for a normal enemy. Keep the rage for the next one." end
    end,
    noCharge,
  },

  macros = {
    pullMacro(vanguard), STRIKE_MACRO,
    castAt("CC Kick", "Stops the cast of the enemy under your mouse, else of your target. Needs a shield.", "Shield Bash"),
    castAt("CC Taunt", "Brings the enemy under your mouse to you, else your target.", "Taunt"),
  },
  -- Revenge is always right when it can be pressed at all, so the one key cannot do harm with it.
  smart = { attack = true, pull = true, combat = "Revenge", skip = { ["Charge"] = true, ["Battle Shout"] = true } },
  bars = {
    react = { { "macro:CC Kick", "Shield Bash" }, { "macro:CC Taunt", "Taunt" }, { "Concussion Blow" }, { "Last Stand" }, { "Shield Wall" }, { "Challenging Shout" },
      { "Reckless Swings" }, { "Intimidating Shout" }, { "Disarm" }, { "Piercing Howl" }, { "item:healingpotion" }, { "racial:react" } },
    prep = PREP,
    forms = {
      battle = { PULL, { "Overpower" }, { "Rend" }, { "Thunder Clap" }, { "Sunder Armor" }, STRIKE, { "Cleave" }, { "Demoralizing Shout" }, { "Victory Rush" },
        { "Hamstring" }, { "Mocking Blow" }, { "racial:fight" } },
      defensive = { PULL, { "Revenge" }, { "Shield Slam" }, { "Shield Block" }, { "Thunder Clap" }, { "Sunder Armor" }, { "Rend" }, STRIKE, { "Cleave" },
        { "Demoralizing Shout" }, { "Victory Rush" }, { "racial:fight" } },
      berserker = { PULL, { "Intercept" }, { "Berserker Rage" }, { "Shield Slam" }, { "Sunder Armor" }, STRIKE, { "Cleave" }, { "Demoralizing Shout" },
        { "Victory Rush" }, { "Hamstring" }, { "racial:fight" } },
    },
  },
  milestones = list(MILESTONES, {
    { level = 14, text = "Shield and Revenge", hint = "Buy a shield and a one-handed weapon, and fight in Defensive Stance from now on.", icon = ICON .. "Ability_Warrior_Revenge" },
    { level = 16, text = "Shield Block", hint = "Use it whenever something hits you: every block lights up Revenge.", icon = ICON .. "Ability_Defend" },
    { level = 23, text = "Last Stand", hint = "Your talent for emergencies: more health for 20 seconds. Use it early.", icon = ICON .. "Spell_Holy_AshesToAshes" },
    { level = 25, text = "Vanguard", hint = "Charge from Defensive Stance now. If a Charge macro stops working after a talent change, type /reload.", icon = ICON .. "Ability_Warrior_Charge" },
    { level = 40, text = "A big talent", hint = "Your build brings a second hard hit now, right after Revenge. A better shield makes it stronger.", icon = ICON .. "INV_Shield_05" },
  }),
  builds = {
    { name = "Icy Veins: Protection leveling", link = CALC .. "zzzzzCCCDDFFDEHJIIIHNNNMHOOOOOP222iiiiikkkkkqqqqqQm~71427-116dcc74" },
    -- Icy Veins' own advice for who never tanks: rage and a sooner Shield Wall in the place of threat
    { name = "Icy Veins: Protection, only alone", points = {
      { 10, 14, "Shield Specialization" }, { 15, 17, "Improved Revenge" }, { 18, 19, "Improved Thunder Clap" }, { 20, 21, "Master of Defense" },
      { 22, 22, "Improved Thunder Clap" }, { 23, 23, "Last Stand" }, { 24, 24, "Improved Bloodrage" }, { 25, 25, "Vanguard" }, { 26, 28, "Improved Sunder Armor" },
      { 29, 29, "Improved Bloodrage" }, { 30, 32, "Focused Rage" }, { 33, 33, "Concussion Blow" }, { 34, 34, "Improved Shield Wall" }, { 35, 39, "Bastion" },
      { 40, 40, "Shield Slam" }, { 41, 43, "Improved Rend" }, { 44, 48, "Cruelty" }, { 49, 53, "Unbridled Wrath" }, { 54, 58, "Enrage" },
      { 59, 59, "Reckless Swings" }, { 60, 60, "Piercing Howl" } } },
    { name = "Icy Veins: Protection, level 60 raids", link = CALC .. "zzzzzCCCDDEFFHHHIIIJLLMNNNOOOOOPiiiiikkkkkqqqqqQ000~71427-116dcc74" },
    { name = "Icy Veins: Protection, level 60 dungeons", link = CALC .. "zzzzzCCCDDEFFHHHDJKKNNNMLOOOOOPiiiiijjjjjmqqqqQqL11~70938-6eef7e93" },
  },
})

---------------------------------------------------------------------------
-- Arms: a two-handed weapon in Battle Stance
--   12+  Overpower after a dodge; from 31 (Bloodthrill) also while your Rend is on it
--   25+  Spearing Strike gives rage; 30+ Sweeping Strikes for two enemies; 35+ Slam
--   40+  Mortal Strike: keep 30 rage for it
---------------------------------------------------------------------------

local MORTAL = { "Mortal Strike" }
-- Rage for a lesser strike while Mortal Strike is nearly back: only when both can be paid.
local function lesser(s) return not saving(s, MORTAL) or s:powerAtLeast(45) == true end
-- Alone, "a death sentence, even when fighting two" (Icy Veins); and the change of stance has to leave 25 rage.
local function whirl(s)
  return s.inGroup and s:known("Whirlwind") and s:ready("Whirlwind") ~= false and rank(s, "Improved Tactical Mastery") >= 3
    and s:powerAtLeast(25) == true and s:enemies() >= (s.level >= 60 and 3 or 4)
end
local function gives(s) return s:powerAtLeast(81) ~= true end   -- 15 rage more must still fit
-- Double damage on these. A shield bubble counts too, but the addon cannot see one.
local function big(s) return s.target ~= nil and (s.target.kind == "Giant" or s.target.kind == "Dragonkin") end

ns.RegisterProfile({
  class = "WARRIOR", spec = "Arms", power = "rage", freeDamage = "your melee swings",
  sources = sources(
    source("Icy Veins", "leveling and talents", "2026-12-17", IV .. "arms-warrior-leveling"),
    source("Icy Veins", "level 60", "2026-12-17", IV .. "arms-warrior-melee-dps-pve-rotation-cooldowns-abilities"),
    source("Warcraft Tavern", "rotation", nil, WT .. "arms-warrior/"),
    source("Method", "rotation and macros", "2026-12-26", METHOD .. "arms-warrior/rotation-and-playstyle")),
  spells = Kit.spells(SPELLS, {
    ["Mortal Strike"]    = { melee = true, harm = true, core = true },
    ["Spearing Strike"]  = { form = "battle", melee = true, harm = true, core = true },
    ["Sweeping Strikes"] = { form = "battle", self = true, offGcd = true },
    ["Slam"]             = { melee = true, harm = true, cdTime = function(s) return 15 - 2.5 * rank(s, "Improved Slam") end },
    ["Whirlwind"]        = { form = "berserker", harm = true },
    -- No `interrupt`: the engine sends you to the other stance without the rage for it, and the list sends you back.
    ["Pummel"]           = { form = "berserker", melee = true, harm = true, cd = "kick" },
  }),

  opener = list(BEFORE, { CHARGE, START }),
  priority = list({
    JOIN, BASH,
    { spell = "Pummel", when = function(s) return s.targetCasting == true and s:powerAtLeast(10) ~= false end, why = BASH.why },
    RUSH, SHOUT,
    { spell = "Sweeping Strikes", enemies = 2, power = 30, why = "Two enemies close together: your next five hits strike both." },
    { spell = "Spearing Strike", when = function(s) return big(s) and gives(s) end, why = "A giant or a dragon: this hits it twice as hard, and gives rage." },
    { spell = "Rend", when = due("Rend"),
      why = function(s) return took(s, "Bloodthrill", 31) and "It bleeds, and while it does your swings can light up Overpower." or "It bleeds, and armor does not help against that." end },
    { spell = "Overpower", why = "It is lit up: a strong hit for 5 rage. Quick, the chance is gone after 5 seconds." },
    { spell = "Spearing Strike", when = gives, why = "It gives you 15 rage. Use it every time it is back." },
    { spell = "Mortal Strike", why = "Your hardest hit, every 6 seconds." },
    { spell = "Whirlwind", when = whirl, why = "Many enemies: it hits up to four at once." },
    { spell = "Battle Stance", form = { "defensive", "berserker" }, when = function(s) return not shield(s) end,
      why = "Back to your own stance: most of your strikes only work here." },
    -- it takes all your rage, and a weak enemy falls to a swing or two; a humanoid runs for help
    { spell = "Execute", when = function(s) return tough(s) or s.target ~= nil and s.target.kind == "Humanoid" end, why = "Nearly dead: this finishes it, with all your rage." },
    { spell = "Demoralizing Shout", when = function(s) return not s.inGroup and (s:enemies() >= 2 or tough(s)) and demoDue(s) and lesser(s) end,
      why = "Everything near you hits softer for 45 seconds." },
    { spell = "Thunder Clap", enemies = 2, when = function(s) return not s.inGroup and lesser(s) end, why = "Several enemies: it hits up to four of them and slows their swings." },
    { spell = "Slam", when = function(s) return took(s, "Improved Slam", 35) and lesser(s) end, why = "Stand still for a second: a strong extra hit." },
    { spell = "Sunder Armor",
      when = function(s)
        if s.inGroup or not lesser(s) then return false end   -- there the tank does it
        if tough(s) then return not sundered(s) end
        return s.level < 40 and twice(s)
      end,
      why = function(s) return tough(s) and sunderCount(s) or "Your hits do more on it. Two are enough for a normal enemy." end },
    SWINGS, BLOODRAGE,
  }, spare(MORTAL, function(s) return s.level < 40 and 30 or s.level < 60 and 45 or 60 end)),
  filler = FILLER,

  choices = {
    stances(function(s) return "Battle Stance", inBattle(s, { "Charge", "Overpower", "Spearing Strike", "Sweeping Strikes" }) end,
      "Always, except for the moments below.", DEFENSE_ROW,
      "Only for a moment: Pummel to stop a cast, Whirlwind in a group with many enemies. Then back."),
    SHOUTS, NEXT_SWING,
  },
  checklist = {
    { tip = true, label = "A two-handed weapon", icon = ICON .. "INV_Axe_09", check = function(s) return s.mainHand ~= nil and s.twoHand == false end,
      hint = "Arms hits with one big, slow weapon. A better weapon is the best upgrade you can get." },
  },

  tips = {
    function(f, s)
      if s:known("Mortal Strike") and dumps(f) >= 3 and f.duration > 9 and n(f, "Mortal Strike") < f.duration / 9 then
        return "Heroic Strike took the rage for Mortal Strike. Keep 30 rage for when it is back."
      end
    end,
    function(f, s)
      if took(s, "Bloodthrill", 31) and s:known("Overpower") and f.duration > 10 and n(f, "Rend") == 0 then
        return "Put Rend on it first: while it bleeds, your swings can light up Overpower."
      end
    end,
    function(f, s)
      if s:known("Overpower") and f.duration > 20 and n(f, "Rend") > 0 and n(f, "Overpower") == 0 and took(s, "Bloodthrill", 31) then
        return "Watch for Overpower lighting up: the chance is gone after 5 seconds."
      end
    end,
    function(f, s)
      if s:known("Spearing Strike") and f.duration > 35 and n(f, "Spearing Strike") < 2 then return "Spearing Strike gives 15 rage: use it every time it is back." end
    end,
    function(f, s)
      if s:known("Sweeping Strikes") and f.targets >= 2 and n(f, "Sweeping Strikes") == 0 then return "Two enemies close together: Sweeping Strikes makes you hit both." end
    end,
    restless(function() return "Battle Stance" end, { "Pummel", "Whirlwind" }), rendTwice, noCharge,
  },

  macros = { pullMacro(), STRIKE_MACRO, castAt("CC Kick", "Stops the cast of the enemy under your mouse, else of your target. Needs Berserker Stance.", "Pummel") },
  -- Overpower is always right when it can be pressed; Mortal Strike would leave the key dead until level 40
  smart = { attack = true, pull = true, combat = "Overpower", skip = { ["Charge"] = true, ["Battle Shout"] = true } },
  bars = {
    react = { { "Hamstring" }, { "macro:CC Kick", "Pummel" }, { "Thunder Clap" }, { "Demoralizing Shout" }, { "Sunder Armor" }, { "Reckless Swings" }, { "Intimidating Shout" },
      { "Retaliation" }, { "Shield Bash" }, { "Piercing Howl" }, { "item:healingpotion" }, { "racial:react" } },
    prep = PREP_DAMAGE,
    forms = {
      battle = { PULL, { "Rend" }, { "Overpower" }, { "Mortal Strike" }, { "Spearing Strike" }, { "Sweeping Strikes" }, { "Slam" }, { "Execute" }, STRIKE, { "Cleave" },
        { "Victory Rush" }, { "racial:fight" } },
      defensive = TURTLE,
      berserker = { PULL, { "Whirlwind" }, { "Mortal Strike" }, { "Execute" }, { "Slam" }, STRIKE, { "Cleave" }, { "Victory Rush" }, { "Intercept" }, { "Berserker Rage" },
        { "racial:fight" } },
    },
  },
  milestones = list(MILESTONES, {
    { level = 12, text = "Overpower", hint = "It lights up when the enemy dodges. From level 16 it is your best button.", icon = ICON .. "Ability_MeleeDamage" },
    { level = 25, text = "Spearing Strike", hint = "A talent that gives 15 rage. Use it every time it is back.", icon = ICON .. "INV_Spear_06" },
    { level = 30, text = "Sweeping Strikes", hint = "Now fight two enemies at once: your hits strike both.", icon = ICON .. "Ability_Rogue_SliceDice" },
    { level = 30, text = "Quest: a big two-handed weapon", hint = "After the stance quest Klannoc Macleod sends you to Bath'rah in the Alterac Mountains. The last enemy is a level 40 elite: bring help.", icon = ICON .. "INV_Axe_09" },
    { level = 40, text = "A big talent", hint = "Your build brings your hardest hit now. You can use it every 6 seconds: keep 30 rage for it.", icon = ICON .. "Ability_Warrior_SavageBlow" },
    RECKLESSNESS,
  }),
  builds = {
    { name = "Icy Veins: Arms leveling", link = CALC .. "22211553344467789997cbbddeedddgiiiiijjjjjqqqqqQyyaa~71427-116dcc74" },
    { name = "Icy Veins: Arms, level 60", link = CALC .. "0002224445567778999aabbcdddddeegiiiiikkkkkqqqqqQrry~71427-116dcc74" },
  },
})

---------------------------------------------------------------------------
-- Fury: two weapons
--   1-35  Battle Stance: Rend, Overpower, Death Wish from 30. Later too, until you have Whirlwind and its stance
--   36+   Berserker Stance right after the Charge: Whirlwind, also on one enemy; Bloodthirst from 40
-- Good players step into Battle Stance for Overpower when they have under 25 rage. Not here: "if you're
-- not comfortable doing it you're better off staying in Berserker Stance" (Maxroll).
---------------------------------------------------------------------------

local MAINS = { "Whirlwind", "Bloodthirst" }
-- With Gore Drinker each of these gives three healing hits, and a second one within 8 seconds wastes the first.
local HEALING = { "Bloodrage", "Berserker Rage", "Reckless Swings", "Death Wish" }
local function noneRunning(s)
  if not took(s, "Gore Drinker", 32) then return true end
  for _, key in ipairs(HEALING) do if s:sinceCast(key) < 8 then return false end end
  return true
end
local function whirlSoon(s) return whirls(s) and (s:cooldownLeft("Whirlwind") or 0) < 1.5 end
local function spaced(entry)
  return { spell = entry.spell, why = entry.why, when = function(s) return noneRunning(s) and entry.when(s) end }
end

ns.RegisterProfile({
  class = "WARRIOR", spec = "Fury", power = "rage", freeDamage = "your melee swings",
  sources = sources(
    source("Icy Veins", "leveling and talents", "2026-11-16", IV .. "fury-warrior-leveling"),
    source("Icy Veins", "level 60", "2026-12-17", IV .. "fury-warrior-melee-dps-pve-rotation-cooldowns-abilities"),
    source("Warcraft Tavern", "rotation", nil, WT .. "fury-warrior/"),
    source("Method", "rotation and macros", "2026-12-26", METHOD .. "fury-warrior/rotation-and-playstyle")),
  spells = Kit.spells(SPELLS, {
    ["Whirlwind"]       = { form = "berserker", harm = true, core = true, cdTime = function(s) return 10 - rank(s, "Improved Whirlwind") end },
    ["Bloodthirst"]     = { melee = true, harm = true, core = true },
    ["Death Wish"]      = { self = true },
    ["Pummel"]          = { form = "berserker", melee = true, harm = true, interrupt = true, cd = "kick" },
    ["Spearing Strike"] = { form = "battle", melee = true, harm = true },
  }),

  opener = list(BEFORE, { CHARGE, START }),
  priority = list({
    JOIN, BASH,
    { spell = "Berserker Stance", when = function(s) return whirls(s) and not shield(s) and fighting(s) end,
      why = "Right after your Charge: Whirlwind only works here, and you hit harder." },
    RUSH, SHOUT,
    { spell = "Execute", why = "Nearly dead: this finishes it, with all your rage." },
    { spell = "Death Wish", when = function(s) return fighting(s) and (tough(s) or s:enemies() >= 2) and noneRunning(s) end, why = "A hard fight: 20% more damage for 30 seconds." },
    { spell = "Whirlwind",
      why = function(s)
        if s.inGroup then return "Your hardest hit. Wait until the tank has all of them: it hits everything near you." end
        return s:enemies() >= 2 and "It hits all of them, with both weapons." or "Your hardest hit, also on one enemy."
      end },
    { spell = "Bloodthirst", when = function(s) return not whirlSoon(s) or s:powerAtLeast(55) == true end, why = "Your second big hit, every 6 seconds." },
    { spell = "Overpower", form = "battle", when = function(s) return not whirls(s) end, why = "It dodged: a strong hit for 5 rage. Quick, the chance is gone after 5 seconds." },
    { spell = "Rend", form = "battle", when = function(s) return not whirls(s) and due("Rend")(s) end, why = "It bleeds, and armor does not help against that." },
    { spell = "Thunder Clap", form = "battle", enemies = 2, when = function(s) return not whirls(s) and not s.inGroup end, why = "Several enemies: it hits up to four of them and slows their swings." },
    { spell = "Demoralizing Shout", when = function(s) return not s.inGroup and (s:enemies() >= 2 or tough(s)) and demoDue(s) and not saving(s, MAINS) end,
      why = "Everything near you hits softer for 45 seconds." },
    { spell = "Berserker Rage", form = "berserker", when = function(s) return fighting(s) and took(s, "Gore Drinker", 32) and s:powerAtLeast(30) == false and noneRunning(s) end,
      why = function(s) return took(s, "Improved Berserker Rage", 41) and "It gives rage, and your next three hits heal you." or "Your next three hits heal you." end },
    { spell = "Sunder Armor",
      when = function(s)
        if s.inGroup or saving(s, MAINS) then return false end
        if tough(s) then return not sundered(s) end
        return not whirls(s) and twice(s)
      end,
      why = function(s) return tough(s) and sunderCount(s) or "Your hits do more on it. Two are enough for a normal enemy." end },
    spaced(SWINGS), spaced(BLOODRAGE),
  }, spare(MAINS, function(s) return not whirls(s) and 30 or s.level < 60 and 50 or 65 end)),
  filler = FILLER,

  choices = {
    stances(function(s)
        if whirls(s) and s.inCombat then return "Berserker Stance", "Whirlwind only works in it, and you land more critical hits." end
        return "Battle Stance", whirls(s) and "Only to start: Charge works in it. Then Berserker Stance." or inBattle(s, { "Charge", "Rend", "Overpower" })
      end,
      "For everything until you have Whirlwind (level 36). After that only to start a fight with Charge.", DEFENSE_ROW,
      "Once you have Whirlwind (level 36), for every fight, right after your Charge. You take 10% more damage.",
      -- there is no Charge in a group that is already fighting
      function(s) return s.inGroup and whirls(s) and "Berserker Stance" or nil end),
    SHOUTS, NEXT_SWING,
  },
  checklist = {
    { tip = true, minLevel = 20, label = "Two one-handed weapons", icon = ICON .. "Ability_DualWield", check = function(s) return s.twoHand == true end,
      hint = "Learn Dual Wield at your trainer (level 20). Then a slow weapon in your main hand and a fast one in the other." },
  },

  tips = {
    function(f, s)
      if whirls(s) and f.duration > 14 and n(f, "Whirlwind") < f.duration / 14 then
        return "Whirlwind is your hardest hit, also on one enemy. Use it every time it is back."
      end
    end,
    function(f, s)
      if whirls(s) and dumps(f) >= 2 and dumps(f) > n(f, "Whirlwind") + n(f, "Bloodthirst") then
        return "Heroic Strike took the rage for " .. (s:have({ "Whirlwind", "Bloodthirst" }) or "your big hits") .. ". Use it only with rage to spare."
      end
    end,
    function(f, s)
      if whirls(s) and not s.inGroup and n(f, "Rend") >= 1 then return "Now that you have Whirlwind your rage is worth more there than in Rend." end
    end,
    restless(function(s) return whirls(s) and "Berserker Stance after your Charge" or "Battle Stance" end, {}), rendTwice, noCharge,
  },

  macros = { pullMacro(), STRIKE_MACRO, castAt("CC Kick", "Stops the cast of the enemy under your mouse, else of your target. Needs Berserker Stance.", "Pummel") },
  smart = { attack = true, pull = true, combat = "Whirlwind", skip = { ["Charge"] = true, ["Battle Shout"] = true } },
  bars = {
    react = { { "Hamstring" }, { "macro:CC Kick", "Pummel" }, { "Sunder Armor" }, { "Thunder Clap" }, { "Demoralizing Shout" }, { "Piercing Howl" }, { "Intimidating Shout" },
      { "Retaliation" }, { "Shield Bash" }, { "item:healingpotion" }, { "racial:react" } },
    prep = PREP_DAMAGE,
    forms = {
      battle = { PULL, { "Rend" }, { "Overpower" }, { "Bloodthirst" }, { "Execute" }, STRIKE, { "Cleave" }, { "Death Wish" }, { "Reckless Swings" }, { "Victory Rush" },
        { "Spearing Strike" }, { "racial:fight" } },
      defensive = TURTLE,
      berserker = { PULL, { "Whirlwind" }, { "Bloodthirst" }, { "Execute" }, STRIKE, { "Cleave" }, { "Death Wish" }, { "Reckless Swings" }, { "Berserker Rage" },
        { "Victory Rush" }, { "Intercept" }, { "racial:fight" } },
    },
  },
  milestones = list(MILESTONES, {
    { level = 20, text = "Two weapons", hint = "Learn Dual Wield at your trainer: a slow weapon in your main hand, a fast one in the other.", icon = ICON .. "Ability_DualWield" },
    { level = 30, text = "Death Wish", hint = "20% more damage for 30 seconds. Use it on hard fights, do not save it for long.", icon = ICON .. "Spell_Shadow_DeathPact" },
    { level = 36, text = "Whirlwind", hint = "From now on: Charge, then Berserker Stance at once, and Whirlwind whenever it is back.", icon = ICON .. "Ability_Whirlwind" },
    { level = 40, text = "A big talent", hint = "Your build brings a second big hit now, for between two Whirlwinds.", icon = ICON .. "Spell_Nature_BloodLust" },
    RECKLESSNESS,
  }),
  builds = {
    { name = "Icy Veins: Fury leveling", link = CALC .. "iiiiikkkkklllnnoooootnwwQppvvvxss11111334446yyqqqqq~70959-a8fe1dab" },
    { name = "Icy Veins: Fury, level 60", link = CALC .. "2220055444677708aaiiiiikkkkkqqllloooooQrrtssppvvxvq~71427-116dcc74" },
  },
})
