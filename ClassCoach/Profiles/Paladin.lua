-- Paladin: Retribution (default), Protection and Holy, for the Forever patch of 23 December 2026.
--
-- Numbers and levels come from the client's own data (foreverchanges.pro) and Blizzard's hotfixes;
-- what to press from the guides under `sources`, each step from at least two of them unless a comment
-- says otherwise. MythicSim's lists are the Rust ones (sage3648/mythicsim-forever-engine): its Go
-- repository stopped on 2 November.
--
-- Two facts that differ from the original game carry every list below: Judgement does NOT use up the
-- Seal, and it takes no time (no global cooldown).
local _, ns = ...

local Kit = ns.Kit
local n, tough = Kit.count, Kit.tough
local join, rank, name = Kit.join, Kit.rank, Kit.name

local function shorter(seconds, talent, each) return function(s) return seconds - each * rank(s, talent) end end

---------------------------------------------------------------------------
-- Spells
---------------------------------------------------------------------------

local NEVER = 99   -- no "Not trained" line: Greater Blessings use up a bought item and are for raids. Here only to recognise one on you.

local SPELLS = {
  ["Seal of Righteousness"] = { buff = 30, one = "seal", core = true },
  ["Seal of Wisdom"]        = { buff = 30, one = "seal" },
  ["Seal of Justice"]       = { buff = 30, one = "seal" },
  ["Judgement"]       = { harm = true, needsOne = "seal", offGcd = true, core = true, cdTime = shorter(10, "Improved Judgement", 1) },
  ["Holy Strike"]     = { melee = true, harm = true, core = true, cdTime = function(s) return rank(s, "Shieldsworn") > 0 and 6 or 10 end },
  -- damage over time, so that it is left out on an enemy that will not live to take it. `core`: with several
  -- enemies it should take most of your mana, and the report cannot tell how many there were
  ["Consecration"]    = { harm = true, debuff = 8, core = true },
  ["Exorcism"]        = { core = true, harm = true, cdTime = shorter(15, "Purifying Power", 2.5) },
  ["Hammer of Justice"] = { harm = true, cdTime = shorter(60, "Improved Hammer of Justice", 5) },
  ["Divine Protection"] = { self = true, cdTime = shorter(300, "Sacred Duty", 30) },
  ["Divine Shield"]     = { self = true, cdTime = shorter(300, "Sacred Duty", 30) },
  ["Lay on Hands"]      = { self = true },
  ["Holy Light"]        = { self = true },
  ["Flash of Light"]    = { self = true },
  ["Blessing of Might"]  = { buff = 3600, one = "blessing" },
  ["Blessing of Wisdom"] = { buff = 3600, one = "blessing" },
  ["Blessing of Kings"]  = { buff = 3600, one = "blessing" },
  ["Greater Blessing of Might"]  = { buff = 3600, one = "blessing", learn = NEVER },
  ["Greater Blessing of Wisdom"] = { buff = 3600, one = "blessing", learn = NEVER },
  ["Greater Blessing of Kings"]  = { buff = 3600, one = "blessing", learn = NEVER },
  ["Blessing of Freedom"]    = { buff = 10, one = "blessing" },
  ["Blessing of Protection"] = { buff = 10, one = "blessing", cdTime = shorter(300, "Guardian's Favor", 60) },
  ["Devotion Aura"]      = { self = true, one = "aura" },
  ["Retribution Aura"]   = { self = true, one = "aura" },
  ["Concentration Aura"] = { self = true, one = "aura" },
  ["Shadow Resistance Aura"] = { self = true, one = "aura" },
  ["Frost Resistance Aura"]  = { self = true, one = "aura" },
  ["Fire Resistance Aura"]   = { self = true, one = "aura" },
}

---------------------------------------------------------------------------
-- What several lists ask
---------------------------------------------------------------------------

local RIGHTEOUSNESS, COMMAND, CRUSADER = "Seal of Righteousness", "Seal of Command", "Seal of the Crusader"
local FURY, WISDOM, LIGHT = "Seal of Fury", "Seal of Wisdom", "Seal of Light"
local SEALS = { RIGHTEOUSNESS, COMMAND, CRUSADER, FURY, WISDOM, LIGHT, "Seal of Justice" }

-- The Seal on you and its seconds left; nil when there is none, or nobody knows.
local function seal(s)
  for _, key in ipairs(SEALS) do
    local left = s:known(key) and s:buffLeft(key) or 0
    if left > 0 then return key, left end
  end
end

local function undeadOrDemon(s)
  local kind = s.target and s.target.kind
  return kind == "Undead" or kind == "Demon"
end

-- Under 3.0 is a fast weapon (Icy Veins, Maxroll and MythicSim draw the line there).
local function speed(s) return s.swingSpeed or s.twoHand == false and 2.5 or 3.5 end
local function slowWeapon(s) return speed(s) >= 3 end

local function hasShield(s) return s.offHand == "shield" end

-- The entries that keep a Seal up. `wanted(s)` says which one; `holds(s)`: not now, the one that is up
-- still has a job. 3 seconds: renewing it earlier throws mana away (Icy Veins).
local RENEW, RUN_IN = 3, 8
local function sealEntries(wanted, whys, left, holds)
  local out = {}
  for _, key in ipairs(SEALS) do
    if whys[key] then
      out[#out + 1] = { spell = key, why = whys[key], when = function(s)
        if wanted(s) ~= key or holds and holds(s) then return false end
        local now, seconds = seal(s)
        return now ~= key or seconds <= left
      end }
    end
  end
  return out
end

local function sealUp(s) return seal(s) ~= nil end

-- The Seal while mana is short, nil when it is not. A new Seal takes about 7% of your mana, so the one
-- that is on runs out first; then Seal of Wisdom, but not on a normal enemy: that one is dead before
-- the Seal has paid for itself.
local function thriftySeal(s)
  local now, left = seal(s)
  local low = not s:manaAtLeast("medium")
  if now and now ~= CRUSADER and left > RENEW and (low or now == WISDOM and not s:manaAtLeast("high")) then return now end
  return low and tough(s) and s:known(WISDOM) and WISDOM or nil
end

local JUDGEMENT = { spell = "Judgement", when = sealUp, why = function(s)
    -- one source (Maxroll): apart from each other the two keep stopping your mana from coming back
    if s:ready("Holy Strike") then return "Press it together with Holy Strike: it takes no time, and your mana comes back sooner." end
    return "It takes no time and your Seal stays on: press it whenever it is ready."
  end }
local HOLY_STRIKE = { spell = "Holy Strike", why = "Extra damage for very little mana, every time it is ready." }
local EXORCISM = { spell = "Exorcism", mana = "medium", when = undeadOrDemon, why = "Only for undead and demons, and it hits them hard." }
local EXORCISM_PULL = { spell = "Exorcism", mana = "medium", when = undeadOrDemon, why = "Undead or demon: hit it from far away, before it reaches you." }
-- You stand in it, so it is no use before the enemy is at your feet.
local function close(s) return s.inMelee ~= false end
local CONSECRATION_MANY = { spell = "Consecration", mana = "medium", enemies = 2, always = true, when = close,
  why = "Several enemies: holy ground under you burns them all. Stay on it." }
-- One enemy: only when it lives long. On every normal one it would mean a drink after each fight (Icy Veins
-- and Maxroll: spare your mana while leveling). The guides say "as mana permits"; MythicSim has 70% for
-- Unsealed Wrath, and 20% with Holy Shock and for a tank. 50% is our careful middle for those two.
local CONSECRATION_ONE = { spell = "Consecration", when = function(s)
    local lasts = tough(s) or s.killTime and s:timeOnTarget() > s.killTime
    return close(s) and lasts and s.manaPct ~= nil and s.manaPct >= ((s.role == "tank" or s:known("Holy Shock")) and 50 or 70)
  end, why = "A long fight and mana to spare: extra damage for 8 seconds." }

local JUDGEMENT_PULL = { spell = "Judgement", when = sealUp, why = "Your Seal is on: run in, and press this when you are close." }

---------------------------------------------------------------------------
-- Which one now: Blessings, Auras, Seals
---------------------------------------------------------------------------

local MIGHT, KINGS, WIS = "Blessing of Might", "Blessing of Kings", "Blessing of Wisdom"
local BLESSINGS = { MIGHT, KINGS, WIS, "Greater " .. MIGHT, "Greater " .. KINGS, "Greater " .. WIS }
local KINGS_FROM = 40   -- alone or for a fighter: 10% of the small stats before that is little

-- The first of `wishes` ({ key, why }) that you know and nobody else gave already.
local function firstOf(s, wishes, taken)
  for _, wish in ipairs(wishes) do
    if s:known(wish[1]) and not taken(wish[1]) and not taken("Greater " .. wish[1]) then return wish[1], wish[2] end
  end
end

local GIVES = {
  [MIGHT] = "More damage with every hit.",
  [KINGS] = "All your stats 10% higher: more health, mana and damage.",
  [WIS] = "Some mana back every 5 seconds, also in a fight.",
}
local function wish(key, why) return { key, why or GIVES[key] } end

local function isTank(who) return who.role == "tank" or not who.role and who.class == "WARRIOR" end
local function isHealer(who) return who.role == "heal" or not who.role and who.class == "PRIEST" end
local SPELL_CASTER = { MAGE = true, WARLOCK = true, PRIEST = true }

local function forFriend(s, who)
  local wishes
  if isTank(who) then wishes = { wish(KINGS, "For the one who takes the hits: all stats 10% higher, so more health."), wish(MIGHT) }
  elseif isHealer(who) or SPELL_CASTER[who.class] then
    wishes = { wish(WIS, isHealer(who) and "A healer needs mana: some back every 5 seconds." or "Lives on mana: some back every 5 seconds."), wish(KINGS) }
  -- never Might: it only helps hits with a weapon in the hand, and a Hunter shoots
  elseif who.class == "HUNTER" then wishes = { wish(KINGS), wish(WIS) }
  elseif who.class == "ROGUE" or who.class == "WARRIOR" then
    wishes = { wish(MIGHT), wish(KINGS) }
    if (who.level or s.level) >= KINGS_FROM then wishes = { wishes[2], wishes[1] } end
  elseif who.class then wishes = { wish(KINGS), wish(MIGHT), wish(WIS) }
  else wishes = { wish(KINGS) } end
  return firstOf(s, wishes, function(key) return who.taken[key] == true end)
end

-- Your last fight ended nearly without mana. Only the last one is remembered.
local function endedAt(s) return s.lastFight and s.lastFight.endPct end
local function ranDry(s) return (endedAt(s) or 100) < 20 end

-- wishes(s): the Blessings for you, the best first. fine(s): the ones that are as good.
local function blessing(wishes, fine, rows)
  local function best(s) return firstOf(s, wishes(s), function(key) return s:taken(key) == true end) end
  return { id = "blessing", name = "Blessing", of = BLESSINGS, pick = best, rows = rows, friend = forFriend,
    also = function(s)
      local out = {}
      for _, key in ipairs(join({ best(s) }, fine(s))) do out[#out + 1] = key; out[#out + 1] = "Greater " .. key end
      return out
    end,
    note = "One Blessing from you on each player, for an hour. Blessing of Freedom, Protection and Sacrifice replace it: cast yours again after. "
      .. "At a camp, Lodestone gives the same as Might, Fish Bowl as Kings, Mana Well as Wisdom, and the same twice adds nothing." }
end

local DEVOTION, THORNS, CONCENTRATION = "Devotion Aura", "Retribution Aura", "Concentration Aura"
local RESISTANCE = { "Shadow Resistance Aura", "Frost Resistance Aura", "Fire Resistance Aura" }
local ALL_AURAS = join({ DEVOTION, THORNS, CONCENTRATION }, RESISTANCE)
local HURTS_BACK = "Every enemy that hits you hurts itself."

local function aura(wishes, fine, first)
  return { id = "aura", name = "Aura", of = ALL_AURAS,
    pick = function(s) return firstOf(s, wishes(s), function(key) return s:taken(key) == true end) end,
    -- nobody turns on a Resistance Aura by accident: he knows what he is about to fight
    also = function(s) return join(RESISTANCE, fine(s)) end,
    rows = join(first, {
      { RESISTANCE[1], "For a fight with much Shadow damage." }, { RESISTANCE[2], "For a fight with much Frost damage." },
      { RESISTANCE[3], "For a fight with much Fire damage." } }),
    note = "An Aura is free and stays on until you change it. It helps your whole group. Two Paladins: turn on different ones." }
end

local function fighterAura(s)
  if not s.inGroup and s.target and s.target.elite then return { { DEVOTION, "A hard enemy: you take less damage from its hits." }, { THORNS, HURTS_BACK } } end
  return { { THORNS, HURTS_BACK }, { DEVOTION, "You take less damage from hits." }, { CONCENTRATION, "Being hit delays your heals less." } }
end
local FIGHTER_AURA = aura(fighterAura, function() return { DEVOTION, THORNS } end, {
  { DEVOTION, "Up to level 15, when you die a lot, or alone against an elite: you take less damage." },
  { THORNS, "From level 16, most of the time: enemies hurt themselves when they hit you." },
  { CONCENTRATION, "When you have to heal while enemies hit you." } })

-- The fight decides which Seal: the family only explains itself.
local function sealFamily(wanted, whys, rows)
  return { id = "seal", name = "Seal", kind = "info", of = (function() local of = {} for i, row in ipairs(rows) do of[i] = row[1] end return of end)(),
    pick = function(s)
      local key = wanted(s)
      local why = whys[key]
      return key, type(why) == "function" and why(s) or why
    end,
    rows = rows, note = "One Seal at a time, for 30 seconds. Judgement does not use it up. In a fight the ring says when to cast which." }
end
local JUSTICE_ROW = { "Seal of Justice", "When enemies run away: use Judgement with it, and they cannot flee for 10 seconds." }

---------------------------------------------------------------------------
-- Shared by the three specs
---------------------------------------------------------------------------

local function source(site, for_, url, updated) return { site = site, for_ = for_, url = url, read = "2026-12-27", updated = updated } end
local IV = "https://www.icy-veins.com/wow-forever/"
local SOURCES = {
  source("Blizzard", "hotfixes", "https://news.blizzard.com/en-us/article/24315281/wow-forever-hotfixes-december-18-2026", "2026-12-18"),
  source("foreverchanges.pro", "spells, levels and talents", "https://foreverchanges.pro/spellbook/paladin", "2026-12-22"),
  source("Warcraft Tavern", "leveling", "https://www.warcrafttavern.com/forever/guides/paladin-leveling/"),
  source("Icy Veins", "class quests", IV .. "paladin-class-quests", "2026-11-27"),
  source("Maxroll", "leveling", "https://maxroll.gg/wow-forever/class-guides/paladin-leveling-guide", "2026-12-08"),
}

local function restHint(s)
  if s.healthPct and s.healthPct < 70 and s:known("Holy Light") then return "Health low too? Holy Light on yourself first, then drink." end
  return "Drink before the next pull."
end

local SPARE_MANA = { tip = true, label = "Health low", fix = "Holy Light", needs = "Holy Light", hint = "Holy Light on yourself: you have mana to spare, and it saves food.",
  check = function(s) return s.healthPct ~= nil and s.healthPct < 60 and s.manaPct ~= nil and s.manaPct > 60 end }

local function onYourself(macro, spell, about)
  return { name = macro, about = about,
    body = function(s) return s:known(spell) and ("#showtooltip %s\n/cast [@player] %s"):format(name(s, spell), name(s, spell)) or nil end }
end
local PULL_MACRO = { name = "CC Pull", about = "Starts your swings and uses Judgement. Put your Seal on first.",
  body = function(s) return s:known("Judgement") and ("#showtooltip %s\n/startattack [harm,nodead]\n/cast [harm,nodead] %s"):format(name(s, "Judgement"), name(s, "Judgement")) or nil end }
local SELF_HEAL = onYourself("CC Self Heal", "Holy Light", "Heals you, also with an enemy or a friend targeted.")

local function tipUnused(key, seconds, line)
  return function(f, s) if s:known(key) and n(f, key) == 0 and f.duration > seconds then return line end end
end
local TIP_JUDGEMENT = tipUnused("Judgement", 10, "You did not use Judgement. It takes no time and your Seal stays on: press it whenever it is ready.")
local TIP_STRIKE = tipUnused("Holy Strike", 12, "You did not use Holy Strike. It costs very little: press it whenever it is ready.")
local function sealCasts(f)
  local casts = 0
  for _, key in ipairs(SEALS) do casts = casts + n(f, key) end
  return casts
end
-- 32 seconds: longer than one from before the fight can last
local function tipNoSeal(f) if f.duration > 32 and sealCasts(f) == 0 then return "You fought without a Seal for a while. It lasts 30 seconds: cast it again when it runs out." end end

local function side(alliance, horde) return function(s) return s.faction == "Horde" and horde or alliance end end
local ICON = "Interface\\Icons\\"
local MILESTONES = {
  { level = 4, text = "Judgement", icon = ICON .. "Spell_Holy_RighteousFury", hint = "Cast your Seal, run in, press Judgement. The Seal stays on." },
  { level = 8, text = "Hammer of Justice", icon = ICON .. "Spell_Holy_SealOfMight", hint = "It stuns an enemy, also one that is casting. Stun it, then heal yourself." },
  { level = 10, text = "Your two life savers", icon = ICON .. "Spell_Holy_LayOnHands",
    hint = "Lay on Hands heals you fully, for all your mana. Blessing of Protection stops all weapon hits for a moment." },
  { level = 12, text = "Redemption class quest", icon = ICON .. "Spell_Holy_Resurrection",
    hint = side("The Tome of Divinity, Stormwind Cathedral: you learn to bring the dead back. Do it before dungeons.",
      "A Lesson in Divinity, Tirisfal Glades: you learn to bring the dead back. Do it before dungeons.") },
  { level = 20, text = "Biggest trainer visit", icon = ICON .. "Spell_Holy_InnerFire",
    hint = "Consecration for several enemies, Blessing of Kings, Flash of Light, and Exorcism for undead and demons." },
  { level = 22, text = "Your class weapon quest", icon = ICON .. "Ability_Thunderclap",
    hint = side("The Test of Righteousness, Jordan Stilwell outside Ironforge: Verigan's Fist. It needs three dungeons.",
      "Diplomatic Incident, Danitha Morr in Bandarion Keep: Wolfsbane. It needs three dungeons.") },
  { level = 34, text = "Divine Shield", icon = ICON .. "Spell_Holy_DivineIntervention", hint = "Nothing can hurt you for 10 seconds, every 5 minutes: heal up or run." },
  { level = 40, text = "Free mount from a class quest", icon = ICON .. "Spell_Nature_Swiftness",
    hint = side("The Tome of Nobility, Duthorian Rall in Stormwind Cathedral: Summon Warhorse and riding.",
      "Starts in Undercity, then Danitha Morr in Bandarion Keep: Summon Warhorse and riding.") },
  { level = 40, text = "Plate armor and a second talent set", icon = ICON .. "INV_Shield_05",
    hint = "Learn plate at a trainer. There you can also buy a second set of talents, to tank or heal in dungeons." },
  { level = 50, text = "Class quest dungeon", icon = ICON .. "INV_Misc_Book_11",
    hint = side("Starts in Stormwind Cathedral, then Western Plaguelands and Sunken Temple. The reward waits in Western Plaguelands.", "The Knight of Mourning in Tirisfal Glades. It ends in Blackmaw Hold, for level 58.") },
  { level = 60, text = "Epic mount quests", icon = ICON .. "Ability_Mount_Charger",
    hint = side("Lord Grayson Shadowbreaker in Stormwind. It costs 350 gold and more: save up.", "Danitha Morr in Bandarion Keep. It costs 350 gold and more: save up.") },
}
local function milestones(more)
  local out = join(MILESTONES, more)
  table.sort(out, function(a, b) if a.level ~= b.level then return a.level < b.level end return a.text < b.text end)
  return out
end

local function calculator(code) return IV .. "paladin-talent-calculator#tc-" .. code .. "~70755-d1899b7d" end

-- In a fight the key only casts Holy Strike, and Judgement with it, which takes no time: a list of casts would
-- stand still on the cooldown of Judgement. Not for the one who heals the group: there it is once an enemy.
local function smartKey(s)
  return { attack = true, pull = true, combat = { "Holy Strike", "Judgement" }, with = not (s.inGroup and s.role == "heal") and "Judgement" or nil }
end

-- For somebody who does not heal the group. Only in a fight: before it, a friend is there for a Blessing.
local function inFight(s) return s.inCombat end
local HELP = {
  { spell = "Flash of Light", mana = "medium", when = inFight, why = "Only when this player is badly hurt: a quick heal." },
  { spell = "Holy Light", mana = "medium", when = inFight, why = "Only when this player is badly hurt: a big heal." },
}

---------------------------------------------------------------------------
-- Retribution: a big two-handed weapon, a Seal, Judgement and Holy Strike
---------------------------------------------------------------------------
do
  local function mainSeal(s)
    if s:known(COMMAND) and slowWeapon(s) and not s:known("Holy Shock") then return COMMAND end
    return RIGHTEOUSNESS
  end
  local function otherSeal(s) return mainSeal(s) == COMMAND and RIGHTEOUSNESS or COMMAND end

  -- Unsealed Wrath: your swings store up to three copies of the Seal, the first hit with another one sets them off.
  local function hasWrath(s)
    if not (s:known(COMMAND) and s:known(RIGHTEOUSNESS)) then return false end
    local rank = s:talent("Unsealed Wrath")
    if rank == nil then return s.level >= 40 and not s:known("Holy Shock") end   -- no talents to read: the default build has it by then
    return rank > 0
  end
  -- A switch, and the mark, take two Seals: about 14% of your mana. The first alone is mana thrown away.
  local function twoSeals(s) return s:manaAtLeast("medium") and (s.manaPct or 100) >= 40 end
  -- Your hits with this Seal. A stored copy lasts 15 seconds, so never more than this fight can have had.
  local function swings(s, key)
    local since = s:swingsSince(key) or math.floor((30 - (s:buffLeft(key) or 30)) / speed(s))
    return math.min(since, math.floor(s.fightTime / speed(s)) + 1)
  end

  -- The Crusader mark goes on with the first Judgement, and your swings keep it there. Which Seal a
  -- Judgement was made with is not remembered, so a first one with another Seal counts as well.
  local function marked(s) return s:castsOnTarget("Judgement") > 0 end
  local function markWaits(s) return seal(s) == CRUSADER and not marked(s) and s:ready("Judgement") ~= false end
  -- Only on an enemy that lives long enough to pay it back (about 20 seconds); of several only the first.
  local function wantMark(s)
    local now = seal(s)
    if not (tough(s) and s:known(CRUSADER) and s:known("Judgement") and twoSeals(s)) then return false end
    if marked(s) or now == CRUSADER or s:ready("Judgement") == false then return false end
    if s:enemies() >= 2 and s:sinceCast(CRUSADER) <= s.fightTime + RUN_IN then return false end
    if not (s.inCombat and hasWrath(s)) then return true end
    -- one source (MythicSim): this Seal throws the stored copies away. The guides want the mark first, so one or
    -- two are lost, but three are not: first the switch, and its hit
    if now == mainSeal(s) then return swings(s, now) < 3 end
    return now ~= otherSeal(s) or swings(s, now) > 0
  end

  local function wanted(s)
    local thrifty = thriftySeal(s)
    if thrifty then return thrifty end
    local main, other, now = mainSeal(s), otherSeal(s), seal(s)
    if not (s.inCombat and hasWrath(s)) then return main end
    if now == main and swings(s, main) >= 3 and twoSeals(s) or now == other and swings(s, other) == 0 then return other end
    return main
  end
  local function why(key, otherwise)
    return function(s)
      local now = seal(s)
      if now == key then return "Your Seal runs out: cast it again." end
      if now == CRUSADER and marked(s) then return "The enemy is marked: now the Seal for your damage." end
      if s.inCombat and hasWrath(s) and (now == COMMAND or now == RIGHTEOUSNESS) then return "Switch: your next hit sets off what your last hits stored." end
      return otherwise
    end
  end
  local WHY = {
    [RIGHTEOUSNESS] = why(RIGHTEOUSNESS, "Holy damage with every hit, for 30 seconds."),
    [COMMAND] = why(COMMAND, "With your slow weapon some hits do much more damage."),
    [WISDOM] = "Mana low in a long fight: your hits give some back.",
  }
  local MARK_WHY = "A hard enemy: this Seal first, then Judgement. It then takes more Holy damage."

  ns.RegisterProfile({
    class = "PALADIN", spec = "Retribution", default = true, role = "damage",
    freeDamage = "your melee swings", mana = { low = 25, medium = 50 }, restHint = restHint,
    sources = join({
      source("Icy Veins", "leveling", IV .. "retribution-paladin-leveling", "2026-11-15"),
      source("Icy Veins", "rotation", IV .. "retribution-paladin-melee-dps-pve-rotation-cooldowns-abilities", "2026-11-14"),
      source("Icy Veins", "level 60 builds", IV .. "retribution-paladin-melee-dps-pve-spec-builds-talents", "2026-11-04"),
      source("Method", "rotation", "https://www.method.gg/wow-forever/class-guides/retribution-paladin/rotation-and-playstyle", "2026-11-09"),
      source("MythicSim", "level 60 rotation", "https://github.com/sage3648/mythicsim-forever-engine", "2026-12-23"),
    }, SOURCES),
    spells = Kit.spells(SPELLS, {
      [COMMAND]  = { buff = 30, one = "seal", core = true },
      [CRUSADER] = { buff = 30, one = "seal" },
      ["Hammer of Wrath"] = { harm = true, proc = true },
      ["Holy Wrath"]  = { harm = true, cdTime = shorter(60, "Purifying Power", 10) },
      ["Holy Shock"]  = { harm = true },
      ["Repentance"]  = { harm = true },
    }),

    opener = join({
      { spell = "Exorcism", mana = "medium", when = function(s) return undeadOrDemon(s) and not s.inGroup end, why = EXORCISM_PULL.why },
      { spell = CRUSADER, when = wantMark, why = MARK_WHY },
    }, sealEntries(wanted, WHY, RUN_IN, markWaits), { JUDGEMENT_PULL }),

    priority = join({
      { spell = "Hammer of Wrath", why = "The enemy is almost dead: this finishes it, also when it runs." },
      { spell = CRUSADER, when = wantMark, why = MARK_WHY },
      { spell = "Judgement", when = markWaits, why = "Now Judgement: it marks the enemy to take more Holy damage." },
    }, sealEntries(wanted, WHY, RENEW, markWaits), {
      { spell = "Holy Wrath", mana = "medium", enemies = 2, when = undeadOrDemon, why = "Several undead or demons: it hurts and stuns them all." },
      CONSECRATION_MANY, JUDGEMENT, HOLY_STRIKE, EXORCISM,
      { spell = "Holy Shock", mana = "medium", why = "Instant Holy damage, every time it is ready." },
      CONSECRATION_ONE,
    }),
    filler = { { label = "Melee", why = "Keep hitting: your Seal works through your swings." } },
    support = HELP,

    choices = {
      blessing(function(s)
        local alone = not s.inGroup
        return {
          alone and ranDry(s) and wish(WIS, "Your last fight ended almost without mana: this gives some back.")
            or not alone and wish(KINGS)
            or s.level >= KINGS_FROM and wish(KINGS) or wish(MIGHT, "Alone: more damage with every hit."),
          wish(s.level >= KINGS_FROM and KINGS or MIGHT), wish(KINGS), wish(MIGHT), wish(WIS) }
      end, function() return { MIGHT, KINGS, WIS } end, {
        { MIGHT, "Alone, up to level 39: more damage with every hit." },
        { KINGS, "In a group from level 20, and alone from level 40: all your stats 10% higher." },
        { WIS, "Alone, when your fights often end almost without mana: you drink less." },
      }),
      FIGHTER_AURA,
      sealFamily(wanted, WHY, {
        { RIGHTEOUSNESS, "Holy damage with every hit. Until you have Seal of Command, and with a fast weapon (under 3.0)." },
        { COMMAND, "From your talents, with a slow weapon (3.0 or more): some hits do much more damage." },
        { CRUSADER, "Only on a hard enemy: once with Judgement, then your damage Seal." },
        { WISDOM, "In a long fight with little mana: your hits give some back." },
        JUSTICE_ROW,
      }),
    },
    checklist = {
      SPARE_MANA,
      { tip = true, label = "No two-handed weapon", icon = ICON .. "Ability_Thunderclap", hint = "Use a slow two-handed weapon: each hit is harder, and your spells grow with it.",
        check = function(s) return s.level >= 6 and s.twoHand == false and not s:known("Holy Shock") end },   -- that build wants a fast weapon
    },

    advice = {
      low = function(s)
        return "Mana low: " .. (s:known("Consecration") and "no Consecration, " or "") .. "keep your Seal on and keep hitting."
      end,
      medium = function(s)
        return s:known("Consecration") and "Mana half: Consecration only on several enemies." or "Mana half: keep your Seal on and keep hitting."
      end,
    },
    tips = {
      TIP_JUDGEMENT, TIP_STRIKE,
      function(f, s)
        if n(f, COMMAND) + n(f, RIGHTEOUSNESS) >= 3 and f.duration < 25 and not hasWrath(s) then return "You cast your Seal again too early. It lasts 30 seconds." end
      end,
      function(f, s)
        if rank(s, "Unsealed Wrath") > 0 and f.duration > 20 and (f.endPct or 0) >= 50 and (n(f, COMMAND) == 0) ~= (n(f, RIGHTEOUSNESS) == 0) then
          return "Use both your Seals: three hits with one, then one hit with the other. The ring shows when."
        end
      end,
      function(f, s)
        if n(f, CRUSADER) > 0 and not f.elite and not s.inGroup and f.duration < 20 then return "Seal of the Crusader is for hard enemies. On a normal one, start with your damage Seal." end
      end,
      tipNoSeal,
    },

    macros = {
      PULL_MACRO,
      -- Icy Veins shows Judgement sharing one press with another spell
      { name = "CC Strike", about = "Judgement and Holy Strike in one press.",
        body = function(s)
          return s:known("Holy Strike") and s:known("Judgement")
            and ("#showtooltip %s\n/startattack [harm,nodead]\n/cast %s\n/cast %s"):format(name(s, "Holy Strike"), name(s, "Judgement"), name(s, "Holy Strike")) or nil
        end },
      { name = "CC Repent", about = "Puts a humanoid to sleep and uses Judgement at once: more damage, and it stays asleep.",
        body = function(s)
          return s:known("Repentance") and s:known("Judgement")
            and ("#showtooltip %s\n/cast %s\n/cast %s"):format(name(s, "Repentance"), name(s, "Repentance"), name(s, "Judgement")) or nil
        end },
      SELF_HEAL,
    },
    smart = smartKey,
    bars = {
      -- Judgement has its own button: else the coach lights a macro that casts it, and CC Repent is one
      fight = { { COMMAND }, { RIGHTEOUSNESS }, { "macro:CC Pull" }, { "Judgement" }, { "macro:CC Strike", "Holy Strike" }, { "Consecration" }, { CRUSADER },
        { "Exorcism" }, { "Hammer of Wrath" }, { "Holy Shock" }, { "Holy Wrath" }, { WISDOM } },
      react = { { "Hammer of Justice" }, { "macro:CC Repent", "Repentance" }, { "Divine Shield", "Divine Protection" }, { "Lay on Hands" }, { "Blessing of Protection" },
        { "Blessing of Freedom" }, { "Holy Light" }, { "Flash of Light" }, { "item:healingpotion" }, { "book:Cleanse", "book:Purify" }, { "racial:react" }, { "item:manapotion" } },
      prep = { { KINGS }, { MIGHT }, { WIS }, { THORNS }, { DEVOTION }, { CONCENTRATION }, { "book:Redemption" }, { "book:Summon Charger", "book:Summon Warhorse" },
        { "macro:CC Rest" }, { "item:bandage" }, { "item:hearth" }, { "macro:CC Self Heal" } },
    },
    milestones = milestones({
      { level = 23, text = "Seal of Command", icon = ICON .. "Ability_Warrior_InnerRage", hint = "From your talents, for a slow two-handed weapon. Buy its new ranks at 30, 40, 50 and 60." },
      { level = 40, text = "Switch between two Seals", icon = ICON .. "Spell_Holy_SealOfFury", hint = "With the talent Unsealed Wrath: three hits with one Seal, one hit with the other. The ring shows when." },
      { level = 44, text = "Hammer of Wrath", icon = ICON .. "Ability_Thunderclap", hint = "Finishes an enemy that is almost dead, also when it runs away." },
    }),
    builds = {
      -- Icy Veins gives it for level 60. From level 10 on is our choice: every point is legal in this order,
      -- and a beginner never has to start over
      { name = "Icy Veins: level 60, also good while leveling (12/8/31)", link = calculator("yyyyyzzBBBDDDEFFIIIH5JJJKLLLLLN11111jjjOOOOO44444AA") },
      { name = "Icy Veins: leveling, takes less damage (18/0/33)", link = calculator("xxxxxzzBBBFFEDDHIIIDJJJKCLLLLLNOOOOO77444AA4488ccCC") },
      -- the three Maxroll orders stand in the data of its leveling page, not in its text (read 30 December 2026)
      { name = "Maxroll: leveling, runs faster early (12/8/31)", points = {
        { 10, 14, "Benediction" }, { 15, 17, "Conviction" }, { 18, 19, "Sanctified Judgement" }, { 20, 20, "Seal of Command" }, { 21, 22, "Pursuit of Justice" },
        { 23, 23, "Sanctified Judgement" }, { 24, 24, "Improved Judgement" }, { 25, 27, "Two-Handed Weapon Specialization" }, { 28, 28, "Sacred Arbiter" },
        { 29, 29, "Improved Judgement" }, { 30, 32, "Vengeance" }, { 33, 33, "Repentance" }, { 34, 34, "Deflection" }, { 35, 39, "Champion of the Light" },
        { 40, 40, "Unsealed Wrath" }, { 41, 45, "Divine Strength" }, { 46, 47, "Reverence" }, { 48, 52, "Improved Seals" }, { 53, 57, "Divine Intellect" },
        { 58, 60, "Precision" } } },
      { name = "Icy Veins: level 60 with Holy Shock (21/0/30)", link = calculator("yyyyyzzBBBDDDEFFIIIH5JJJKLLLLLOOOOO44444AA877bcc86d") },
    },
  })
end

---------------------------------------------------------------------------
-- Protection: a shield, Seal of Fury, and enemies that stay on you
---------------------------------------------------------------------------
do
  local function elsewhere(s) return s.inGroup and s.tanking == false end
  local function wanted(s)
    -- in a group only while the enemy is surely on you: Judgement holds it, or brings it back, only with Seal of Fury
    local thrifty = (not s.inGroup or s.tanking == true) and thriftySeal(s)
    if thrifty then return thrifty end
    -- alone without a shield it protects nobody, and Righteousness does more damage (Icy Veins)
    if s:known(FURY) and (s.inGroup or s.twoHand ~= true) then return FURY end
    return RIGHTEOUSNESS
  end
  local WHY = {
    [FURY] = function(s) return hasShield(s) and "Holy damage with every hit, and as much protection for you." or "Holy damage with every hit. It also protects you once you carry a shield." end,
    [RIGHTEOUSNESS] = "Holy damage with every hit, for 30 seconds.",
    [WISDOM] = "Mana low in a long fight: your hits give some back.",
  }
  local BRING_BACK = "It attacks a friend: this makes it attack you. Leave it when another tank has it."

  ns.RegisterProfile({
    class = "PALADIN", spec = "Protection", role = "tank",
    freeDamage = "your melee swings", mana = { low = 25, medium = 50 }, restHint = restHint,
    sources = join({
      source("Icy Veins", "leveling", IV .. "protection-paladin-leveling", "2026-11-16"),
      source("Icy Veins", "rotation", IV .. "protection-paladin-tank-pve-rotation-cooldowns-abilities", "2026-11-27"),
      source("Method", "rotation", "https://www.method.gg/wow-forever/class-guides/protection-paladin/rotation-and-playstyle", "2026-12-19"),
      source("Maxroll", "level 60 rotation", "https://maxroll.gg/wow-forever/class-guides/paladin-endgame-guide", "2026-12-23"),
    }, SOURCES),
    spells = Kit.spells(SPELLS, {
      [FURY] = { buff = 30, one = "seal", core = true },
      ["Righteous Fury"]  = { buff = 1800 },
      ["Holy Shield"]     = { core = true, buff = 10 },
      ["Swift Judgement"] = { harm = true, needsOne = "seal", offGcd = true },
      ["Templar's Bulwark"] = { self = true, cdTime = shorter(300, "Sacred Duty", 30) },
      ["Hammer of Wrath"] = { harm = true, proc = true },
      ["Holy Wrath"]      = { harm = true, cdTime = shorter(60, "Purifying Power", 10) },
    }),

    opener = join(sealEntries(wanted, WHY, RUN_IN), {
      EXORCISM_PULL,
      { spell = "Judgement", when = sealUp, why = function(s)
          return s.inGroup and "You pull. Wait until the healer has mana, then walk close and press this." or JUDGEMENT_PULL.why
        end },
    }),

    priority = join({
      { spell = FURY, when = function(s) return elsewhere(s) and seal(s) ~= FURY and (s:ready("Judgement") ~= false or s:ready("Swift Judgement") == true) end,
        why = "It attacks a friend: this Seal first, then Judgement makes it attack you." },
      { spell = "Judgement", when = function(s) return elsewhere(s) and seal(s) == FURY end, why = BRING_BACK },
      -- not right after the first one: the enemy needs a moment to turn round
      { spell = "Swift Judgement", when = function(s) return elsewhere(s) and seal(s) == FURY and s:sinceCast("Judgement") > 1.5 end, why = BRING_BACK },
      CONSECRATION_MANY,
    }, sealEntries(wanted, WHY, RENEW), {
      { spell = "Holy Shield", when = function(s) return s.offHand ~= "weapon" and s.twoHand ~= true end, why = "You block more hits, and each block hurts the enemy." },
      { spell = "Judgement", when = sealUp, why = function(s)
          return seal(s) == FURY and "Damage, and it makes the enemy attack you. It takes no time: press it whenever it is ready." or JUDGEMENT.why(s)
        end },
      { spell = "Holy Strike", why = "Cheap damage that keeps the enemy on you, every time it is ready." },
      -- in a group it is kept for an enemy that runs to a friend
      { spell = "Swift Judgement", when = function(s) return sealUp(s) and not s.inGroup end, why = "A second Judgement, for free, once a minute." },
      EXORCISM,
      -- its cast stops your swings and blocks, so not while you are being hit
      { spell = "Hammer of Wrath", when = function(s) return s.tanking == false end, why = "The enemy is almost dead and not on you: finish it from here." },
      CONSECRATION_ONE,
    }),
    filler = { { label = "Melee", why = "Keep hitting: your Seal works through your swings." } },
    support = HELP,

    choices = {
      blessing(function(s)
        local kings = wish(KINGS, "You take the hits: all your stats 10% higher, so more health.")
        if ranDry(s) then return { kings, wish(WIS), wish(MIGHT) } end
        return { kings, wish(MIGHT), wish(WIS) }
      end, function(s)
        -- Once Wisdom is on, fights no longer end empty. Only one that ended with plenty left says it is not needed.
        if s:known(KINGS) and (endedAt(s) or 0) >= 60 then return {} end
        return { WIS }
      end, {
        { KINGS, "From level 20: all stats 10% higher, so more health for the one who takes the hits." },
        { MIGHT, "Up to level 19: more damage, and enemies stay on you better." },
        { WIS, "When Consecration often leaves you without mana: some back every 5 seconds." },
      }),
      FIGHTER_AURA,
      sealFamily(wanted, WHY, {
        { FURY, "With a shield, nearly always: it protects you, and its Judgement makes the enemy attack you." },
        { RIGHTEOUSNESS, "Up to level 9, alone without a shield, or when another tank should keep the enemy." },
        { WISDOM, "In a long fight with little mana, while the enemy stays on you." },
        JUSTICE_ROW,
      }),
    },
    checklist = {
      { check = function(s)
          local left = s:buffLeft("Righteous Fury")
          -- with the talent it also lowers the damage you take, so then alone too
          return left ~= nil and left < 300 and (s.inGroup or rank(s, "Improved Righteous Fury") > 0)
        end, needs = "Righteous Fury", fix = "Righteous Fury",
        label = function(s) return s:buff("Righteous Fury") and "Righteous Fury ends soon" or "No Righteous Fury" end,
        hint = function(s) return s.inGroup and "Cast it, then drink. Without it enemies run to your friends." or "Cast it, then drink. With your talent you take less damage." end },
      { check = function(s) return s.inGroup and (s.twoHand == true or s.offHand == "weapon") end, needs = FURY, label = "No shield",
        icon = ICON .. "INV_Shield_05", hint = "Put on a one-handed weapon and a shield before you tank." },
      { tip = true, slot = 17, needs = FURY, label = "No shield", icon = ICON .. "INV_Shield_05", hint = "Get a one-handed weapon and a shield: Seal of Fury protects you only with a shield." },
      SPARE_MANA,
    },

    advice = {
      low = function(s) return "Mana low: " .. (s:known("Consecration") and "no Consecration, " or "") .. "keep your Seal on" .. (s:known("Holy Strike") and " and use Holy Strike." or " and keep hitting.") end,
      medium = function(s)
        return s:known("Consecration") and "Mana half: Consecration only on several enemies." or "Mana half: keep your Seal on and keep hitting."
      end,
    },
    tips = {
      function(f, s)
        if s:known("Consecration") and f.most >= 2 and n(f, "Consecration") == 0 and (f.endPct or 0) > 40 then return "Several enemies and no Consecration: it is what keeps them all on you." end
      end,
      TIP_JUDGEMENT, TIP_STRIKE,
      function(f, s)
        if s:known("Holy Shield") and hasShield(s) and n(f, "Holy Shield") == 0 and f.duration > 12 then return "You did not use Holy Shield. Press it whenever it is ready: you block more." end
      end,
      function(f, s)
        if rank(s, "Shieldsworn") > 0 and f.duration > 20 and n(f, "Holy Strike") < f.duration / 10 then return "Holy Strike is ready every 6 seconds now, and gives you mana: use it more." end
      end,
      tipNoSeal,
    },

    macros = {
      PULL_MACRO,
      { name = "CC Taunt", about = "Judgement on the enemy under your mouse, else on your target. With Seal of Fury it then attacks you.",
        body = function(s)
          return s:known(FURY) and s:known("Judgement") and ("#showtooltip %s\n/cast [@mouseover,harm,nodead][harm,nodead] %s"):format(name(s, "Judgement"), name(s, "Judgement")) or nil
        end },
      { name = "CC Drop Bubble", about = "Ends Divine Shield early, so that enemies come back to you.",
        body = function(s) return s:known("Divine Shield") and ("#showtooltip %s\n/cancelaura %s"):format(name(s, "Divine Shield"), name(s, "Divine Shield")) or nil end },
      SELF_HEAL,
    },
    smart = smartKey,
    bars = {
      fight = { { FURY }, { "macro:CC Pull", "Judgement" }, { "Holy Strike" }, { "Consecration" }, { "Holy Shield" }, { "Swift Judgement" }, { "macro:CC Taunt" },
        { "Exorcism" }, { RIGHTEOUSNESS }, { "Hammer of Wrath" }, { WISDOM }, { "Holy Wrath" } },
      react = { { "Templar's Bulwark" }, { "Hammer of Justice" }, { "Lay on Hands" }, { "Divine Shield", "Divine Protection" }, { "Blessing of Protection" },
        { "Blessing of Freedom" }, { "Flash of Light" }, { "Holy Light" }, { "item:healingpotion" }, { "item:manapotion" }, { "book:Cleanse", "book:Purify" }, { "racial:react" } },
      prep = { { "Righteous Fury" }, { KINGS }, { MIGHT }, { WIS }, { THORNS }, { DEVOTION }, { CONCENTRATION }, { "book:Redemption" },
        { "book:Summon Charger", "book:Summon Warhorse" }, { "macro:CC Rest" }, { "item:bandage" }, { "item:hearth" } },
    },
    milestones = milestones({
      { level = 10, text = "Your tank spells", icon = ICON .. "Spell_Holy_SealOfFury", hint = "Righteous Fury keeps enemies on you, Seal of Fury makes Judgement pull them back. With a shield that Seal also protects you." },
      { level = 20, text = "Hold several enemies", icon = ICON .. "Spell_Holy_InnerFire", hint = "Consecration hurts the first 4 enemies most: stand still in the middle and pull no more than 4." },
    }),
    builds = {
      -- its last point is Icy Veins' level 60 "Deep Protection" build
      { name = "Icy Veins: leveling and level 60 (0/35/16)", link = calculator("yyyyyBBBzzFFiiiiijjjppoothhqnnnlwuuuuuvvvlmlllDDDHh") },
      { name = "Maxroll: tank spells early, for dungeons (7/31/13)", points = {
        { 10, 14, "Redoubt" }, { 15, 16, "Sacred Duty" }, { 17, 18, "Guardian's Favor" }, { 19, 19, "Divine Intellect" }, { 20, 21, "Shield Specialization" },
        { 22, 22, "Templar's Bulwark" }, { 23, 24, "Divine Intellect" }, { 25, 25, "Swift Judgement" }, { 26, 28, "Improved Righteous Fury" },
        { 29, 29, "Divine Intellect" }, { 30, 30, "Holy Shield" }, { 31, 34, "Reckoning" }, { 35, 37, "Iron Creed" }, { 38, 38, "Reckoning" },
        { 39, 39, "Divine Intellect" }, { 40, 40, "Shieldsworn" }, { 41, 45, "Deflection" }, { 46, 48, "Conviction" }, { 49, 50, "Benediction" },
        { 51, 52, "Pursuit of Justice" }, { 53, 57, "Divine Strength" }, { 58, 59, "Reverence" }, { 60, 60, "Benediction" } } },
    },
  })
end

---------------------------------------------------------------------------
-- Holy: heals the group; alone it fights like the others, with Holy Shock
---------------------------------------------------------------------------
do
  local VIGIL, SHOCK, OATH = "Light's Vigil", "Holy Shock", "Oath of Light"
  local function wanted(s)
    if s.inGroup then return s:known(WISDOM) and WISDOM or s:known(LIGHT) and LIGHT or RIGHTEOUSNESS end
    return thriftySeal(s) or RIGHTEOUSNESS
  end
  local WHY = {
    [RIGHTEOUSNESS] = "Holy damage with every hit, for 30 seconds.",
    [LIGHT] = "Your hits heal you. After Judgement, everybody who hits that enemy gets health back.",
    [WISDOM] = function(s)
      return s.inGroup and "Your hits give mana back. After Judgement, everybody's hits on that enemy do." or "Mana low in a long fight: your hits give some back."
    end,
  }
  local function alone(s) return not s.inGroup end
  local function helpsAll(s) return seal(s) == WISDOM or seal(s) == LIGHT end
  -- A healer's mana is for heals: a Seal for damage only when there is plenty. Seal of Wisdom gives mana back.
  local NEEDS = { [RIGHTEOUSNESS] = "high", [LIGHT] = "medium" }
  local function saves(s) return s.inGroup and not s:manaAtLeast(NEEDS[wanted(s)]) end
  -- ...and one who stands back has no use for a Seal.
  local function noSeal(s) return s.inGroup and s.inMelee ~= true or saves(s) end
  -- The mark lasts 40 seconds and only his own hits renew it. Somebody who stayed close lands ten or more in
  -- that time; a few are what he lands while he comes back.
  local function wantJudgement(s)
    if not (s.inGroup and helpsAll(s)) then return false end
    return s:castsOnTarget("Judgement") == 0 or s:sinceCast("Judgement") > 40 and (s:swingsSince("Judgement") or 0) < 5
  end
  -- Light's Vigil waits on this friend, and no Holy Shock came after it.
  local function vigilWaits(s) return s:hotLeft(VIGIL) > 0 and s:sinceCast(SHOCK) > s:sinceCast(VIGIL) end
  local function only(entry, when)
    local copy = {}
    for field, value in pairs(entry) do copy[field] = value end
    copy.when = function(s) return when(s) and (not entry.when or entry.when(s)) end
    return copy
  end

  ns.RegisterProfile({
    class = "PALADIN", spec = "Holy", role = "heal",
    freeDamage = "your melee swings", mana = { low = 25, medium = 50 }, restHint = restHint,
    sources = join({
      source("Icy Veins", "leveling", IV .. "holy-paladin-leveling", "2026-11-16"),
      source("Icy Veins", "Holy after the 15 December hotfix", IV .. "holy-paladin-healer-pve-guide", "2026-12-22"),
      source("Icy Veins", "level 60 builds", IV .. "holy-paladin-healer-pve-spec-builds-talents", "2026-11-28"),
      source("Method", "rotation", "https://www.method.gg/wow-forever/class-guides/holy-paladin/rotation-and-playstyle", "2026-11-30"),
      source("MythicSim", "level 60 rotation", "https://github.com/sage3648/mythicsim-forever-engine", "2026-12-23"),
    }, SOURCES),
    spells = Kit.spells(SPELLS, {
      [LIGHT] = { buff = 30, one = "seal" },
      [SHOCK] = { harm = true, core = true },
      [VIGIL] = { hot = 30 },   -- no heal over time, but a timer on a friend all the same
      [OATH]  = { buff = 3600 },
      ["Divine Favor"] = { self = true },
      ["Holy Light"]     = { self = true, core = true },
      ["Flash of Light"] = { self = true, core = true },
    }),

    opener = join(sealEntries(wanted, WHY, RUN_IN, saves), {
      EXORCISM_PULL,
      { spell = SHOCK, mana = "medium", when = alone, why = "Instant damage from 20 yards: it comes to you." },
      only(JUDGEMENT_PULL, function(s) return alone(s) or helpsAll(s) end),
    }),
    priority = join(sealEntries(wanted, WHY, RENEW, noSeal), {
      { spell = "Judgement", when = wantJudgement, why = function(s)
          return ("On the strongest enemy: whoever hits it gets %s back. Your hits keep it on, else it ends after 40 seconds."):format(seal(s) == WISDOM and "mana" or "health")
        end },
      { spell = SHOCK, mana = "medium", when = alone, why = "Instant Holy damage, every time it is ready." },
      only(CONSECRATION_MANY, alone), only(JUDGEMENT, alone), only(HOLY_STRIKE, alone), only(EXORCISM, alone),
    }),
    filler = {
      { label = "Heal", when = function(s) return s.inGroup end, why = function(s)
          if s:known(VIGIL) and s:known(SHOCK) then return "Click who gets hurt. Several hurt: Light's Vigil on one, then Holy Shock on the same player." end
          return "Click the player who gets hurt. Nobody hurt: cast nothing, and your mana comes back faster."
        end },
      { label = "Melee", why = "Keep hitting: it costs nothing and your mana comes back meanwhile." },
    },
    support = {
      { spell = SHOCK, when = vigilWaits, why = "Light's Vigil is on this player: Holy Shock now heals the whole group." },
      { spell = "Holy Light", when = function(s) return s:lit("Holy Light") == true end, why = "Its button lights up: for a moment your big heal is faster." },
      -- a normal heal since its healing doubled on 15 December: older guides keep it for emergencies
      { spell = SHOCK, mana = "medium", why = "If this player is hurt: your instant heal, every time it is ready." },
      { spell = "Flash of Light", why = "If this player is hurt: quick and cheap. Badly hurt: Holy Light heals more." },
      { spell = "Holy Light", why = "If this player is hurt: your big heal. Start it early, it takes a moment." },
    },

    choices = {
      blessing(function(s)
        if s.inGroup then return { wish(WIS, "You heal, and mana is what runs out: some back every 5 seconds."), wish(KINGS), wish(MIGHT) } end
        return { wish(KINGS), s.level >= 20 and wish(WIS) or wish(MIGHT), wish(MIGHT), wish(WIS) }
      end, function(s) return s.inGroup and { KINGS } or { WIS } end, {
        { WIS, "When you heal a group, from level 14: some mana back every 5 seconds." },
        { KINGS, "Alone, from level 20: all your stats 10% higher." },
        { MIGHT, "Alone, up to level 19: more damage with every hit." },
      }),
      { id = "oath", name = OATH, kind = "info", of = { OATH },
        pick = function() return OATH, "On the tank, before the first pull: your heals on that player are stronger." end,
        rows = { { OATH, "On one friend, best the tank: your heals on that player are stronger. Alone: on yourself." } },
        friend = function(_, who) if isTank(who) then return OATH, "The tank gets most of your heals: they are stronger on this player now." end end,
        note = "It costs no mana and lasts an hour. Only one player at a time can have it from you." },
      aura(function(s)
        if s.inGroup then
          return { { DEVOTION, "Your whole group takes less damage from hits." }, { CONCENTRATION, "Being hit delays your heals less." }, { THORNS, HURTS_BACK } }
        end
        return fighterAura(s)
      end, function(s) return s.inGroup and { CONCENTRATION } or { DEVOTION, THORNS } end, {
        { DEVOTION, "In a group, and alone up to level 15: everybody takes less damage from hits." },
        { CONCENTRATION, "In a group, when enemies hit you while you heal: your heals are delayed less." },
        { THORNS, "Alone, from level 16: enemies hurt themselves when they hit you." },
      }),
      sealFamily(wanted, WHY, {
        { WISDOM, "In a group from level 38: use Judgement with it, and whoever hits that enemy gets mana back." },
        { LIGHT, "In a group, level 30 to 37, or when another Paladin has Seal of Wisdom: health instead of mana." },
        { RIGHTEOUSNESS, "Alone: Holy damage with every hit." },
        JUSTICE_ROW,
      }),
    },
    checklist = { SPARE_MANA },

    advice = {
      low = function(s)
        if not s.inGroup then return "Mana low: keep your Seal on and keep hitting." end
        return s:known("Flash of Light") and "Mana low: only Flash of Light, and only on who really needs it." or "Mana low: heal only who really needs it."
      end,
      medium = function(s)
        if not s.inGroup then return "Mana half: keep your Seal on and keep hitting." end
        return s:known("Flash of Light") and "Mana half: Flash of Light first, Holy Light only for big wounds." or "Mana half: heal only who really needs it."
      end,
    },
    tips = {
      function(f, s) if n(f, VIGIL) > n(f, SHOCK) and s:known(SHOCK) then return "After Light's Vigil, use Holy Shock on the same player: that is what heals the group." end end,
      function(f, s)
        if s:known("Flash of Light") and f.spent > 0 and (f.spentBy["Holy Light"] or 0) > 0.7 * f.spent and (f.endPct or 100) < 15 then
          return "Holy Light took most of your mana. Use Flash of Light for small wounds."
        end
      end,
      function(f, s)
        if s:known(SHOCK) and s.inGroup and f.duration > 40 and n(f, SHOCK) == 0 then return "You did not use Holy Shock. It is an instant heal: use it whenever somebody is hurt." end
      end,
      function(f, s) if not s.inGroup then return TIP_JUDGEMENT(f, s) end end,
      function(f, s) if not s.inGroup then return TIP_STRIKE(f, s) end end,
    },

    macros = {
      PULL_MACRO,
      { name = "CC Flash", about = "Flash of Light on the friend under your mouse, else on your target, else on you.",
        body = function(s)
          local heal = s:known("Flash of Light") and name(s, "Flash of Light")
          return heal and ("#showtooltip %s\n/cast [@mouseover,help,nodead][help,nodead][@player] %s"):format(heal, heal) or nil
        end },
      SELF_HEAL,
    },
    smart = smartKey,
    bars = {
      fight = { { "macro:CC Flash", "Flash of Light" }, { "Holy Light" }, { SHOCK }, { VIGIL }, { "Divine Favor" }, { "macro:CC Pull", "Judgement" }, { RIGHTEOUSNESS },
        { WISDOM }, { LIGHT }, { "Holy Strike" }, { "Consecration" }, { "Exorcism" } },
      react = { { "Lay on Hands" }, { "Blessing of Protection" }, { "Divine Shield", "Divine Protection" }, { "Hammer of Justice" }, { "book:Cleanse", "book:Purify" },
        { "Blessing of Freedom" }, { "book:Blessing of Sacrifice" }, { "macro:CC Self Heal" }, { "item:manapotion" }, { "item:healingpotion" }, { "racial:react" }, { "book:Divine Intervention" } },
      prep = { { OATH }, { WIS }, { KINGS }, { MIGHT }, { DEVOTION }, { CONCENTRATION }, { THORNS }, { "book:Redemption" }, { "book:Summon Charger", "book:Summon Warhorse" },
        { "macro:CC Rest" }, { "item:bandage" }, { "item:hearth" } },
    },
    milestones = milestones({
      { level = 20, text = "Your cheap heal", icon = ICON .. "Spell_Holy_FlashHeal", hint = "Flash of Light is quick and costs little: your normal heal from now on. Holy Light for big wounds." },
      { level = 38, text = "Seal of Wisdom", icon = ICON .. "Spell_Holy_RighteousnessAura", hint = "In a group: use Judgement with it on the strongest enemy, and whoever hits it gets mana back. Your own hits keep it on." },
    }),
    builds = {
      { name = "Icy Veins: leveling, also alone (34/5/12)", link = calculator("yyyyyBBBzzFF3333377222aaaaa699AAdPPbefffffg11111e44") },
      { name = "Maxroll: healing spells early, for dungeons (31/8/12)", points = {
        { 10, 14, "Spiritual Focus" }, { 15, 16, "Reverence" }, { 17, 19, "Healing Light" }, { 20, 20, "Divine Favor" }, { 21, 24, "Illumination" },
        { 25, 25, "Oath of Light" }, { 26, 26, "Illumination" }, { 27, 28, "Infusion of Light" }, { 29, 29, "Purifying Power" }, { 30, 30, "Holy Shock" },
        { 31, 32, "Boundless Light" }, { 33, 33, "Purifying Power" }, { 34, 34, "Holy Conduit" }, { 35, 39, "Holy Power" }, { 40, 40, "Light's Vigil" },
        { 41, 45, "Benediction" }, { 46, 48, "Conviction" }, { 49, 50, "Sanctified Judgement" }, { 51, 52, "Pursuit of Justice" },
        { 53, 57, "Divine Intellect" }, { 58, 59, "Guardian's Favor" }, { 60, 60, "Sacred Duty" } } },
      { name = "Icy Veins: level 60, heals the group (31/7/13)", link = calculator("yyyyy11111ppBBB3333377222aaaaab88c996dPPfffffgDDDFF") },
    },
  })
end
