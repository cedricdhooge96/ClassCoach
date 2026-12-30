-- The Mage in World of Warcraft: Forever, up to date with the patch of 23 December 2026: Frost (the
-- default), Arcane and Fire. Numbers and levels are the client's own (foreverchanges.pro); what to press
-- comes from the guides in SOURCES. "One source" and "judgement" mark what two guides do not both say.
--
-- What the coach cannot see: Forever hides your buffs and the enemy's effects in a fight. So nobody can
-- read that an enemy is frozen, that Arcane Missiles is free, or how hot Pyroblast is. Each step below
-- therefore goes by your own casts, or by the light the game puts on the button (s:lit). That light is in
-- the client but nobody has seen it work here, so no step depends on it alone.
local _, ns = ...

local Kit = ns.Kit
local n, tough = Kit.count, Kit.tough

---------------------------------------------------------------------------
-- What all three specs share
---------------------------------------------------------------------------

local function fireBlastEvery(s) return 8 - (s:talent("Improved Fire Blast") or 0) end
local SPELLS = {
  ["Fireball"]         = { core = true, harm = true, travel = true },
  ["Frostbolt"]        = { core = true, harm = true, travel = true },
  ["Fire Blast"]       = { harm = true, cdTime = fireBlastEvery },
  ["Frost Nova"]       = { harm = true, cdTime = function(s) return 25 - 2 * (s:talent("Improved Frost Nova") or 0) end },
  ["Cone of Cold"]     = { harm = true },
  ["Arcane Blast"]     = { core = true, harm = true },
  ["Arcane Missiles"]  = { harm = true, channel = 5 },
  ["Pyroblast"]        = { harm = true, travel = true },   -- its burn is a small part of it: no `debuff`
  ["Ice Lance"]        = { harm = true },
  ["Ice Block"]        = { self = true },
  -- `core`: against many enemies the ring asks for these again and again, so nobody used them too much
  ["Arcane Explosion"] = { core = true, harm = true },
  ["Flamestrike"]      = { core = true, harm = true },
  ["Polymorph"]        = { harm = true },
  ["Counterspell"]     = { harm = true, interrupt = true, offGcd = true },
  -- 15 times your normal mana regeneration for 8 seconds, "most of your mana": the share is a guess
  ["Evocation"]        = { restores = 0.6, channel = 8 },
  -- One spell for every mana gem you carry. Only Icy Veins' database names it (one source), so nothing
  -- needs it: a player whose spellbook lacks it never sees this step.
  ["Mana Gems"]        = { ids = { 1318827 }, cdTime = 120, restores = 0.25 },
  ["Conjure Mana Agate"] = {}, ["Conjure Mana Jade"] = {}, ["Conjure Mana Citrine"] = {}, ["Conjure Mana Ruby"] = {},
  ["Conjure Water"]    = {},
  ["Conjure Food"]     = {},
  ["Frost Armor"]      = { buff = 1800, one = "armor" },
  ["Ice Armor"]        = { buff = 1800, one = "armor" },
  ["Mage Armor"]       = { buff = 1800, one = "armor" },
  ["Arcane Intellect"]  = { buff = 3600 },
  ["Arcane Brilliance"] = { buff = 3600 },
  ["Shoot"]            = { ids = { 5019 }, core = true, auto = true },   -- no class spell, so not in Data/Spells.lua
}

-- A passive talent. While the game does not show your talents: at the level where the build takes it.
local function has(s, talent, from)
  local rank = s:talent(talent)
  if rank == nil then return s.level >= from end
  return rank > 0
end

local function weapon(s) return s.hasWand and "wand" or "weapon" end

-- "Nearly dead". An enemy's health is hidden, so this goes by how long your kills usually take. An enemy
-- that is still up long after that is a strong one: then the full round again.
local function late(s, part)
  if tough(s) or not s.killTime then return false end
  local t = s:timeOnTarget()
  return t >= part * s.killTime and t < 1.3 * s.killTime
end
local WAND_FROM = 0.85   -- judgement, like the numbers of casts below: the guides only say "low on health"

-- Without a wand, or on a strong enemy, the main spell goes on. Else some casts, and the free wand does the rest.
local function castMore(s, key, high, medium)
  if not s.hasWand or tough(s) then return true end
  if late(s, WAND_FROM) then return false end
  return s:castsOnTarget(key) < (s.manaLevel == "high" and high or medium)
end

-- At the end of the fight. While your usual kill time is unknown: after three casts of the main spell.
local function finisher(s, main)
  if s.killTime and not tough(s) then return late(s, 0.6) end
  return s:castsOnTarget(main) >= 3
end

local GEM_ITEMS = { 5514, 5513, 8007, 8008 }
local GEM_SPELLS = { "Conjure Mana Ruby", "Conjure Mana Citrine", "Conjure Mana Jade", "Conjure Mana Agate" }
-- true / false, nil when the game won't say
local function hasGem(s)
  for _, id in ipairs(GEM_ITEMS) do
    local count = s.itemCount and s.itemCount(id)
    if count == nil then return nil end
    if count > 0 then return true end
  end
  return false
end
local function bestGemSpell(s)
  for _, key in ipairs(GEM_SPELLS) do if s:known(key) then return key end end
end

local GEM = { spell = "Mana Gems", when = function(s) return hasGem(s) ~= false and (s.manaLevel == "low" or tough(s) and s.manaLevel == "medium") end,
  why = "Mana back at once, every 2 minutes." }
-- Alone against a normal enemy the wand ends the fight: Evocation (8 minutes) is then better used after it.
local function longFight(s) return tough(s) or not s.hasWand end

local ICE = 8   -- seconds Frost Nova holds; any damage ends it earlier
local BREAKS_ICE = { "Frostbolt", "Fireball", "Frostfire Bolt", "Scorch", "Fire Blast", "Ice Lance", "Cone of Cold", "Pyroblast",
  "Arcane Blast", "Arcane Missiles", "Arcane Wrath", "Shoot" }
-- Frozen by your Frost Nova, and nothing of yours has hit it since. A cast that ended in the same moment came before the ice.
local function inIce(s)
  local since = s:sinceCast("Frost Nova")
  if since >= ICE then return false end
  for _, key in ipairs(BREAKS_ICE) do if s:sinceCast(key) < since then return false end end
  return true
end
-- "make sure you'll be able to channel it all the way to full mana without interruption" (Icy Veins, one source)
local EVOCATION = { spell = "Evocation",
  when = function(s) return s.manaLevel == "low" and longFight(s) and (s.inGroup or s.inMelee ~= true or inIce(s)) end,
  why = function(s)
    if s.inMelee and inIce(s) then return "It is stuck in the ice: walk back a few steps, then stand still for 8 seconds. Most of your mana comes back." end
    return "Almost no mana: when nothing is hitting you, stand still for 8 seconds and most of it comes back."
  end }

-- Never in a group: a frozen enemy that cannot reach the tank hits whoever is next to it (Icy Veins, one source).
-- At low mana only to make room for Evocation: else the wand comes next, and its first shot breaks the ice.
-- When the game does not say whether it reached you, the coach asks you to look; not in a plan, where nobody can look.
local function novaDue(s)
  if s.inGroup or late(s, WAND_FROM) or s:sinceCast("Frost Nova") < ICE then return false end
  if s.manaLevel == "low" and not (longFight(s) and s:known("Evocation") and s:ready("Evocation") ~= false) then return false end
  if s.inMelee == nil then return not s.planned and s:timeOnTarget() > 4 and s:castsOnTarget("Frost Nova") == 0 end
  return s.inMelee
end
local function nova(after)
  return { spell = "Frost Nova", when = novaDue, why = function(s)
    return (s.inMelee and "It reached you: freeze it" or "Is it next to you? Freeze it") .. ", walk back a few steps, "
      .. (s.manaLevel == "low" and "then cast Evocation" or after and after(s) or "then cast again") .. "."
  end }
end
-- Without this the wand could come right after Frost Nova.
local function castOnIce(spell) return { spell = spell, when = inIce, why = "It is stuck in the ice: walk back a few steps, then cast." } end
-- Its slow gets you away once Frost Nova is used up.
local CONE_AWAY = { spell = "Cone of Cold", mana = "medium",
  when = function(s) return not s.inGroup and s.inMelee == true and not late(s, WAND_FROM) and s:castsOnTarget("Cone of Cold") == 0 end,
  why = "It is next to you again: this slows it, so you can walk away." }

local function restHint(s)
  if s:known("Evocation") then return "Evocation if it is ready (every 8 minutes), else drink your own water." end
  return s:known("Conjure Water") and "Drink your own water before the next pull." or "Drink before the next pull."
end
local function lowMana(s)
  local back = {}
  if hasGem(s) then back[1] = "use your mana gem" end
  if s:known("Evocation") and s:ready("Evocation") ~= false and tough(s) then back[#back + 1] = "cast Evocation" end
  if #back > 0 then return "Mana low: " .. table.concat(back, " or ") .. "." end
  return "Mana low: finish it with your " .. weapon(s) .. ", then drink."
end
-- A line and no step: only the player can pick the enemy it is for. In a fight the game hides what kind an enemy is,
-- so the line names what it works on.
local SHEEP = { Beast = true, Humanoid = true, Critter = true }
local function sheep(s)
  if s.inGroup or not s:known("Polymorph") or s:enemies() < 2 then return nil end
  if s:sinceCast("Polymorph") <= s.fightTime + 10 then
    return s:castsOnTarget("Polymorph") > 0 and "Press Tab for the other enemy: any damage wakes the sheep." or nil
  end
  local kind = s.target and s.target.kind
  if kind and not SHEEP[kind] or s:usable("Polymorph") == false then return nil end
  return "Two enemies? Press Tab and cast Polymorph on the other, if it is an animal or a person."
end
-- medium: the line of the spec at half mana
local function advice(medium)
  return { high = sheep, medium = function(s) return sheep(s) or medium(s) end, low = function(s) return sheep(s) or lowMana(s) end }
end

-- alone: the armor of this spec while nobody else takes the hits
local function armor(alone)
  local regen = alone == "Mage Armor"
  return { id = "armor", name = "Armor", of = { "Frost Armor", "Ice Armor", "Mage Armor" },
    pick = function(s)
      if s:known("Mage Armor") and (regen or s.inGroup) then
        return "Mage Armor", s.inGroup and "Others take the hits: more mana comes back while you cast." or "Your mana keeps coming back while you cast."
      end
      return s:known("Ice Armor") and "Ice Armor" or "Frost Armor", "Enemies that hit you get slower."
    end,
    -- Warcraft Tavern keeps the cold armor on alone, Icy Veins does not: both are fine
    also = function(s) return regen and not s.inGroup and "Ice Armor" or nil end,
    rows = {
      { "Frost Armor", "Until you learn Ice Armor at level 30: enemies that hit you get slower." },
      { "Ice Armor", regen and "Alone, when you are hit a lot: enemies that hit you get slower." or "Alone, from level 30: enemies that hit you get slower." },
      { "Mage Armor", regen and "From level 34, alone and in a group: your mana keeps coming back while you cast."
        or "In a group, from level 34: others take the hits, and more of your mana comes back." },
    },
    note = "One armor at a time, for 30 minutes. A new one replaces it." }
end

-- "info", with a line in the checklist below: as a normal choice, Arcane Brilliance from another Mage read as
-- "No Arcane Intellect", since a buff of somebody else only counts when it is the picked spell itself.
local NO_MANA = { WARRIOR = true, ROGUE = true }
local INTELLECT = { id = "intellect", name = "Arcane Intellect", kind = "info", of = { "Arcane Intellect", "Arcane Brilliance" },
  pick = function() return "Arcane Intellect", "More mana for every fight." end,
  rows = {
    { "Arcane Intellect", "Always, on yourself and on every friend who has mana." },
    { "Arcane Brilliance", "From level 56, for your whole group at once. It costs Arcane Powder." },
  },
  friend = function(_, who)
    if NO_MANA[who.class] or who.taken["Arcane Intellect"] or who.taken["Arcane Brilliance"] then return nil end
    return "Arcane Intellect", "More mana for them, for an hour."
  end,
  note = "Target a friend out of a fight: the ring says when he lacks it." }

local CHECKLIST = {
  { buff = { "Arcane Intellect", "Arcane Brilliance" }, needs = "Arcane Intellect", fix = "Arcane Intellect", label = "No Arcane Intellect",
    hint = "Cast it on yourself: more mana for an hour." },
  Kit.wandTip("Get a wand (Lesser Magic Wand, level 5): free damage, and at low levels it beats many of your spells."),
  { tip = true, label = "No mana gem", fix = bestGemSpell, check = function(s) return bestGemSpell(s) ~= nil and hasGem(s) == false end,
    hint = function(s) return "Cast " .. s.spells[bestGemSpell(s)].name .. " between fights: use the gem when your mana runs low." end },
}

local WAND_WHY = "Your wand is free: let it finish the enemy while your mana comes back."

-- Your own cast is stopped first: whether Forever asks for that is unconfirmed, and it never hurts here.
local function stopThen(key, name, about)
  return { name = name, about = about, body = function(s)
    local spell = s.spells[key]
    return spell and ("#showtooltip %s\n/stopcasting\n/cast %s"):format(spell.name, spell.name) or nil
  end }
end
-- pulls: the spells to start a fight with, best first. One fixed spell: a key that does something else
-- from fight to fight cannot be learned.
local function macros(pulls)
  local function pull(s)
    for _, key in ipairs(pulls) do if s:known(key) then return s.spells[key].name end end
  end
  return {
    { name = "CC Pull", about = function(s) return ("Casts %s, from as far away as you can."):format(pull(s) or "your first spell") end,
      body = function(s) return pull(s) and "#showtooltip\n/cast " .. pull(s) or nil end },
    Kit.wandMacro(),
    stopThen("Counterspell", "CC Stop", "Stops your own cast, then the enemy's."),
    stopThen("Ice Block", "CC Block", "Stops your cast and hides you in ice: nothing can hurt you for 10 seconds."),
    -- Retired: with Shift it cast Arcane Intellect, and a player who binds Shift+1 never got the armor.
    { name = "CC Armor", keepOnly = true, about = "Casts your armor against enemies that hit you.",
      body = function(s)
        local spell = s.spells["Ice Armor"] or s.spells["Frost Armor"]
        return spell and "#showtooltip\n/cast " .. spell.name or nil
      end },
  }
end

-- one: the first two buttons
local function prepBar(one, two)
  return { one, two, { "Arcane Intellect" }, { "Conjure Water" }, { "Conjure Food" }, GEM_SPELLS, { "racial:prep" },
    { "book:Remove Lesser Curse" }, { "book:Slow Fall" }, { "macro:CC Rest" }, { "item:bandage" }, { "item:hearth" } }
end

-- The tips. Each may only blame a player for what the ring did ask of him: it is his goal for the next fight.
local function strong(f, s) return f.elite or s.inGroup end
local function area(f) return n(f, "Blizzard") + n(f, "Arcane Explosion") + n(f, "Flamestrike") + n(f, "Blast Wave") > 0 end
-- Was it off cooldown when the fight began?
local function wasReady(f, s, key, cooldown) return s:known(key) and n(f, key) == 0 and s:sinceCast(key) > cooldown + f.duration end

local function novaTip(f, s)
  if s:known("Frost Nova") and not s.inGroup and n(f, "Frost Nova") == 0 and f.duration > 15 then
    return "Did the enemy reach you? Freeze it with Frost Nova, walk back and cast again."
  end
end
local function sheepTip(f, s)
  if s:known("Polymorph") and not s.inGroup and (f.targets or 1) >= 2 and n(f, "Polymorph") == 0 and not area(f) then
    return "Two enemies at once? Cast Polymorph on one and kill the other first. It works on animals and people."
  end
end
local function dryTip(f, s)
  if (f.endPct or 100) >= 20 or f.duration <= 30 or not wasReady(f, s, "Evocation", 480) or not (strong(f, s) or not s.hasWand) then return nil end
  return s.inGroup and "You ran out of mana: Evocation (every 8 minutes) brings most of it back."
    or "You ran out of mana: freeze the enemy, walk back and cast Evocation (every 8 minutes)."
end
local function wandTip(f, s)
  if s.hasWand and n(f, "Shoot") == 0 and not strong(f, s) and f.duration > 10 and (f.endPct or 100) < 20 then
    return "You ran low on mana: let your wand finish the enemy, it costs nothing."
  end
end

local MILESTONES = {
  { level = 1, text = "Get a wand", icon = "Interface\\Icons\\INV_Wand_01", done = function(s) return s.hasWand end,
    hint = "Free damage. From an enchanter or the auction house: Novice's Practice Wand at level 1, Lesser Magic Wand at 5, Greater Magic Wand at 13." },
  { level = 4, text = "Your own water", icon = "Interface\\Icons\\INV_Drink_07", hint = "Conjure Water before you go out, and food from level 6: a Mage never has to buy them." },
  { level = 8, text = "Polymorph", hint = "Two enemies? Turn one into a sheep and kill the other. Works on animals and people, not on the undead. Any damage wakes it." },
  { level = 10, text = "Frost Nova", hint = "It freezes enemies next to you. Then walk back first, and cast after that." },
  { level = 20, text = "Blink, Evocation and teleports", icon = "Interface\\Icons\\Spell_Arcane_Blink",
    hint = "Blink gets you away. The portal trainer teaches teleports: set your hearthstone to a town you cannot teleport to." },
  { level = 24, text = "Counterspell", hint = "It stops an enemy's cast. Put it on an easy key: the ring says when." },
  { level = 28, text = "Mana gems", icon = "Interface\\Icons\\INV_Misc_Gem_Emerald_01", hint = "Make one between fights and always carry it: mana back in the middle of a fight." },
  { level = 35, text = "Quest for a better wand", icon = "Interface\\Icons\\INV_Wand_07",
    hint = "Journey to the Marsh, from a Mage trainer in a city (level 30). Enemies are level 36 and up, one step is in Scarlet Monastery." },
  { level = 40, text = "Quest for the Celestial Orb", icon = "Interface\\Icons\\INV_Misc_Orb_03",
    hint = "Return to the Marsh, from a Mage trainer in a city. Two steps need help. The orb gives you mana back." },
  { level = 50, text = "Quest: Destroy Morphaz", hint = "Start with Magecraft, from a Mage trainer in a city. It ends in Sunken Temple, with a reward for your spec." },
  { level = 60, text = "The best water", icon = "Interface\\Icons\\INV_Drink_18", hint = "The quest Arcane Refreshment in Dire Maul teaches it. You need a group." },
}
-- A talent spell that not every build has at that level: named to who has it, and to who can still plan for it.
local function named(key, level, else_)
  return function(s) return (s.level < level or s:known(key)) and key .. " (talent)" or else_ end
end
local function milestones(own)
  local all = {}
  for level = 1, 60 do
    for _, list in ipairs({ own, MILESTONES }) do for _, m in ipairs(list) do if m.level == level then all[#all + 1] = m end end end
  end
  return all
end

local WT = "https://www.warcrafttavern.com/forever/guides/"
local IV = "https://www.icy-veins.com/wow-forever/"
local IV_BUILD = IV .. "mage-talent-calculator#tc-"
local function guide(site, for_, url, updated) return { site = site, for_ = for_, url = url, updated = updated, read = "2026-12-27" } end
local SOURCES = {
  guide("foreverchanges.pro", "spells, levels and talents", "https://foreverchanges.pro/spellbook/mage", "2026-12-23"),
  guide("Warcraft Tavern", "leveling", WT .. "mage-leveling/"),
  guide("Icy Veins", "class quests", IV .. "mage-class-quests", "2026-11-17"),
  guide("Maxroll", "level 60", "https://maxroll.gg/wow-forever/class-guides/mage-endgame-guide", "2026-12-22"),
}
local function sources(...)
  local all = { ... }
  for _, src in ipairs(SOURCES) do all[#all + 1] = src end
  return all
end

local SUPPLIES = { { item = 17020, name = "Arcane Powder", needs = "Arcane Brilliance", low = 5 } }

---------------------------------------------------------------------------
-- Frost: Frostbolt, and a big Ice Lance on a frozen enemy
--   1-3    Fireball
--   4-9    Frostbolt, then the wand; Fire Blast to finish from 6
--   10-19  the same, with Frost Nova when the enemy reaches you
--   20-39  Frost Nova, Frostbolt, Ice Lance; Cone of Cold from 26
--   40+    Ice Barrier before a pull; from 42 five Frostbolts, then Cone of Cold
---------------------------------------------------------------------------

local FROST_SPELLS = {
  ["Ice Barrier"] = { buff = 60 },
  ["Blizzard"]    = { core = true, harm = true, channel = 8 },
}

-- Ice Lance breaks the ice, so it goes with the Frostbolt: pressed as that one leaves your hands, both hit the
-- ice (Icy Veins, Method). A Frostbolt flies about a second.
local function lanceNow(s)
  if s:lit("Ice Lance") == true then return true end
  local since, bolt = s:sinceCast("Frost Nova"), s:sinceCast("Frostbolt")
  return since < ICE + 1 and bolt < since and bolt <= 1.5 and s:sinceCast("Ice Lance") > since
end
-- Frostbolts it takes for five layers of Winter's Chill: each rank of the talent adds 20% chance.
local function chillCasts(s)
  local rank = s:talent("Winter's Chill")
  if rank == nil then rank = math.min(5, s.level - 41) end
  return rank > 0 and math.ceil(25 / rank) or nil
end
local function chilled(s)
  local need = chillCasts(s)
  return need and s:castsOnTarget("Frostbolt") >= need * (s:castsOnTarget("Cone of Cold") + 1)
end

ns.RegisterProfile({
  class = "MAGE", spec = "Frost", role = "damage", default = true,
  freeDamage = "your wand",
  mana = { low = 25, medium = 50 },
  restFix = "Evocation", restHint = restHint,
  conjure = { drink = "Conjure Water", food = "Conjure Food" },
  sources = sources(
    guide("Icy Veins", "Frost leveling", IV .. "frost-mage-leveling", "2026-11-17"),
    guide("Icy Veins", "Frost at level 60", IV .. "frost-mage-ranged-dps-pve-rotation-cooldowns-abilities", "2026-11-09"),
    guide("Method", "Frost at level 60", "https://www.method.gg/wow-forever/class-guides/frost-mage/rotation-and-playstyle", "2026-12-02"),
    guide("Warcraft Tavern", "Frost", WT .. "frost-mage/")),
  spells = Kit.spells(SPELLS, FROST_SPELLS),

  opener = {
    { spell = "Ice Barrier", mana = "medium", when = function(s) return (s:buffLeft("Ice Barrier") or 0) < 20 end,
      why = "A shield, and more Frost damage for a minute." },
    { spell = "Frostbolt", why = "From as far away as you can: it slows the enemy, so you get more casts in." },
    { spell = "Fireball", why = "From as far away as you can." },
  },
  priority = {
    GEM,
    nova(function(s) return s:known("Ice Lance") and "then Frostbolt and Ice Lance" or "then cast again" end),
    EVOCATION,
    { spell = "Ice Lance", when = lanceNow, why = "Frozen: it hits four times as hard. Press it just as your Frostbolt leaves." },
    castOnIce("Frostbolt"),
    -- Method: only when the fight goes on for more than 25 seconds, so not in the middle of a normal one. In a group
    -- nobody hits you, and at half mana two more Frostbolts are worth more than the bonus.
    { spell = "Ice Barrier", mana = "medium",
      when = function(s) return tough(s) and (not s.inGroup or s.manaLevel == "high") and (s:buffLeft("Ice Barrier") or 0) < 3 end,
      why = "Again every minute: a shield, and more Frost damage." },
    { spell = "Cone of Cold", mana = "medium", when = chilled,
      why = "Your Frostbolts made it brittle: step close, this now hits up to twice as hard." },
    { spell = "Cone of Cold", mana = "medium", enemies = 3, when = function(s) return s.inGroup or s.inMelee == true end,
      why = "Three or more enemies: step close, it hits all in front of you." },
    { spell = "Blizzard", mana = "medium", enemies = 3, when = function(s) return s.inGroup and s.tanking ~= true end,
      why = "Three or more enemies: aim it at the middle of them." },
    CONE_AWAY,
    { spell = "Fire Blast", mana = "medium",
      -- on a strong enemy a Frostbolt is worth more, once you have the talents
      when = function(s) return finisher(s, "Frostbolt") and (not tough(s) or s.level < 20) end,
      why = function(s) return tough(s) and "Damage at once, without a cast." or "Is it nearly dead? This hits at once." end },
    { spell = "Frostbolt", mana = "medium",
      when = function(s) return castMore(s, "Frostbolt", s.level < 10 and 3 or s.level < 20 and 4 or math.huge, s.level < 20 and 2 or 4) end,
      why = function(s)
        if not s:known("Ice Lance") or s:ready("Ice Lance") == false then return "Your main spell: it hurts, and it slows the enemy." end
        if has(s, "Fingers of Frost", 30) then return "Your main spell. Fingers of Frost on you, or the enemy stuck in ice? Press Ice Lance." end
        return "Your main spell. Is the enemy stuck in ice? Then press Ice Lance."
      end },
    { spell = "Fireball", mana = "medium", when = function(s) return not s:known("Frostbolt") end, why = "Your main spell for now." },
  },
  filler = Kit.wandFiller("Frostbolt", WAND_WHY),

  choices = { armor("Ice Armor"), INTELLECT },
  checklist = CHECKLIST,
  advice = advice(function(s)
    return ("Mana half: a few more casts of %s, then your %s."):format(s:known("Frostbolt") and "Frostbolt" or "Fireball", weapon(s))
  end),
  tips = {
    function(f, s)
      if s:known("Ice Lance") and n(f, "Ice Lance") >= 3 and n(f, "Ice Lance") >= n(f, "Frostbolt") then
        return "Ice Lance is weak on an enemy that is not frozen. Cast Frostbolt until it freezes, then Ice Lance."
      end
    end,
    function(f, s)
      -- the enemy may have died in the ice before a cast was possible
      if s:known("Ice Lance") and n(f, "Frost Nova") > 0 and n(f, "Ice Lance") == 0 and s:sinceCast("Frost Nova") > 6 then
        return "You froze it but did not use Ice Lance: on a frozen enemy it hits four times as hard."
      end
    end,
    novaTip,
    function(f, s)
      if s:known("Cone of Cold") and chillCasts(s) == 5 and n(f, "Frostbolt") >= 8 and n(f, "Cone of Cold") == 0 then
        return "After five Frostbolts step close and use Cone of Cold: it hits up to twice as hard."
      end
    end,
    sheepTip, dryTip, wandTip,
  },

  macros = macros({ "Frostbolt", "Fireball" }),
  -- Each of these is right only at its own moment, and a list of casts would stand still on it.
  smart = { skip = { ["Frost Nova"] = true, ["Ice Lance"] = true, ["Cone of Cold"] = true, ["Ice Barrier"] = true, ["Blizzard"] = true } },
  bars = {
    fight = { { "macro:CC Pull", "Frostbolt", "Fireball" }, { "macro:CC Wand", "Shoot" }, { "Ice Lance" }, { "Fire Blast" }, { "Cone of Cold" },
      { "Blizzard" }, { "Arcane Explosion" }, { "Flamestrike" }, { "book:Cold Snap" }, { "racial:fight" } },
    react = { { "Frost Nova" }, { "Ice Barrier" }, { "book:Blink" }, { "macro:CC Stop", "Counterspell" }, { "Polymorph" }, { "macro:CC Block", "Ice Block" },
      { "Mana Gems" }, { "Evocation" }, { "item:healingpotion" }, { "item:manapotion" }, { "book:Mana Shield" }, { "racial:react" } },
    prep = prepBar({ "Ice Armor", "Frost Armor" }, { "Mage Armor" }),
  },
  supplies = SUPPLIES,
  milestones = milestones({
    { level = 10, text = "Your first talent points", hint = "/coach build marks each one. Frost is slow at first and very safe from 20 on." },
    { level = 20, text = named("Ice Lance", 20, "Soon: an attack for frozen enemies"), hint = "Only for frozen enemies: Frost Nova, walk back, Frostbolt, and Ice Lance right behind it." },
    { level = 26, text = "Cone of Cold", hint = "It slows all enemies in front of you. Use it to walk away when Frost Nova is not ready." },
    { level = 30, text = "Fingers of Frost (talent)",
      hint = "Sometimes a Frostbolt gives you this buff: your next spells hit as if the enemy is frozen. Then press Ice Lance." },
    { level = 34, text = "Mage Armor", icon = "Interface\\Icons\\Spell_MageArmor", hint = "Wear it in a group: more mana. Alone keep Ice Armor." },
    { level = 40, text = named("Ice Barrier", 40, "Soon: a shield from your talents"), hint = "Cast it before each pull: a shield, and more Frost damage for a minute." },
    { level = 46, text = "Winter's Chill is full (talent)",
      hint = "On a long fight: five Frostbolts, then step close for Cone of Cold." },
  }),
  builds = {
    { name = "Icy Veins: Frost leveling (7/0/44)", link = IV_BUILD .. "CCBBBEEEBBJDDDDMMMDLPPONNNHHHIRCQQQQQKKGGIIA3330044~70888-0650090c" },
    -- Their link takes two talents before the game allows it. The same 51 points, in an order that works.
    { name = "Icy Veins: Frost at 60, dungeons and raids (18/0/33)", points = {
      { 10, 14, "Improved Frostbolt" }, { 15, 17, "Precision" }, { 18, 19, "Ice Shards" }, { 20, 20, "Ice Lance" }, { 21, 23, "Ice Shards" },
      { 24, 24, "Improved Blizzard" }, { 25, 27, "Shatter" }, { 28, 28, "Ice Block" }, { 29, 29, "Arctic Reach" }, { 30, 31, "Fingers of Frost" },
      { 32, 32, "Cold Snap" }, { 33, 35, "Improved Cone of Cold" }, { 36, 40, "Winter's Chill" }, { 41, 41, "Ice Barrier" }, { 42, 42, "Arctic Reach" },
      { 43, 44, "Wand Specialization" }, { 45, 47, "Arcane Resilience" }, { 48, 52, "Arcane Concentration" }, { 53, 54, "Arcane Subtlety" },
      { 55, 56, "Magic Absorption" }, { 57, 57, "Arcane Geometry" }, { 58, 60, "Arcane Meditation" },
    } },
    { name = "Icy Veins: Frost at 60, many enemies (18/0/33)", link = IV_BUILD .. "AACCCGGGFFDDDDDJIIIHHHMMMPPNNNOR333006666644999dddL~70888-0650090c" },
  },
})

---------------------------------------------------------------------------
-- What Arcane and Fire share. Icy Veins' Fire build spends levels 10 to 29 in Arcane.
---------------------------------------------------------------------------

-- Rounds: a few Arcane Blasts, Arcane Missiles, then the stacks must run out, or each Blast costs far more.
-- They last 18 seconds from the FIRST Blast of a round; counted here as 15 from the last one. Per enemy, so
-- that a round is not begun again on a new enemy while the stacks of the last one are still on you.
local STACKS_GONE = 15
local function blasts(s) return s:castsOnTarget("Arcane Blast"), s:castsOnTarget("Arcane Missiles") end
local function missilesDue(s, size)
  local blast, missiles = blasts(s)
  return s:known("Arcane Blast") and blast >= size * (missiles + 1)
end
local function blastDue(s, size)
  local blast, missiles = blasts(s)
  if blast >= size * (missiles + 1) then return false end
  if blast == 0 and missiles == 0 then return s:sinceCast("Arcane Blast") >= STACKS_GONE end
  if missiles == 0 then return true end
  return s:sinceCast("Arcane Blast") < s:sinceCast("Arcane Missiles") or s:sinceCast("Arcane Blast") >= STACKS_GONE
end
local function nth(s, size)
  local blast, missiles = blasts(s)
  return math.max(1, math.min(size, blast - size * missiles + 1))
end

local MISSILES_LIT = { spell = "Arcane Missiles", when = function(s) return s:lit("Arcane Missiles") == true end,
  why = "Its button lights up: now it is free and twice as fast." }
-- The coach cannot see the buff, the player can.
local function missilesWhy(s)
  if not has(s, "Missile Barrage", 15) then return "Your Arcane Blasts made it stronger." end
  return "Free and faster while you have the buff Missile Barrage. No buff? Use your " .. weapon(s) .. " instead."
end

-- In a group the fight has begun as soon as the tank has the enemy: these keep what the opener promised.
local GROUP_PYRO = { spell = "Pyroblast", mana = "medium",
  when = function(s) return s.inGroup and s.fightTime < 10 and s:timeOnTarget() == 0 and s:sinceCast("Pyroblast") > 10 end,
  why = "The tank has it: start with your slow, big spell." }
local GROUP_BLAST = { spell = "Arcane Blast", mana = "medium", when = function(s) return s.inGroup and blastDue(s, 1) end,
  why = "Each one makes all your spells stronger." }

-- Heating Up: Fire Blast always heats Pyroblast once, twice when it crits; three times makes it four times as
-- fast, and all guides wait for the third. Nobody counts Fire Blasts since the last Pyroblast, so this goes by
-- time: two of its cooldowns, in which nothing kept you from pressing it. Right behind a Pyroblast a second one
-- is slow again (Blizzard, 1 December).
local RESTARTS = { ["Pyroblast"] = 1, ["Shoot"] = 1, ["Evocation"] = 9 }   -- seconds until Fire Blasts go on after it
local function pyroHot(s)
  if s:lit("Pyroblast") == true then return true end
  local fire = s:sinceCast("Fire Blast")
  if s:castsOnTarget("Fire Blast") < 3 or fire >= 20 then return false end
  for key, wait in pairs(RESTARTS) do if s:sinceCast(key) - fire < wait + 2 * fireBlastEvery(s) then return false end end
  return true
end
local function hotPyro(heating)
  return { spell = "Pyroblast", mana = "medium", when = function(s) return heating(s) and pyroHot(s) end,
    why = "Your Fire Blasts heated it up: now it is four times as fast." }
end
local HEAT_WHY = "It heats up your next Pyroblast. Is the buff Heating Up at 3? Then cast Pyroblast first."
local HEAT_MILESTONE = "Fire Blast makes your next Pyroblast faster. After three it is four times as fast."
-- Four: the ring asks for Pyroblast after the third, and the enemy may die just then.
local function pyroTip(f, s)
  if s:known("Pyroblast") and (s:talent("Heating Up") or 0) > 0 and (f.targets or 1) == 1 and n(f, "Fire Blast") >= 4 and n(f, "Pyroblast") == 0 then
    return "Fire Blast heats up Pyroblast. After three of them, cast it."
  end
end

---------------------------------------------------------------------------
-- Arcane: Arcane Blast three times, then Arcane Missiles
--   4-19   Frostbolt, then the wand
--   20-57  the round of Arcane Blast and Arcane Missiles; Arcane Wrath from 27
--   58+    Fire Blast heats up Pyroblast; in groups at 60 Arcane Blast never stops
---------------------------------------------------------------------------

local ARCANE_SPELLS = {
  ["Arcane Wrath"]     = { harm = true, travel = true },
  ["Presence of Mind"] = { self = true },
  ["Arcane Power"]     = { self = true },
}

local function arcaneHeat(s) return s:known("Pyroblast") and has(s, "Heating Up", 58) end
-- Where four stacks are worth their mana. Alone it is three (Icy Veins; Maxroll goes to four).
local function round(s) return tough(s) and 4 or 3 end
local function holdStacks(s) return tough(s) and arcaneHeat(s) end
local function stacked(s) return not s:known("Arcane Blast") or nth(s, 4) >= 4 or not blastDue(s, 4) end

ns.RegisterProfile({
  class = "MAGE", spec = "Arcane", role = "damage",
  freeDamage = "your wand",
  mana = { low = 25, medium = 50 },
  restFix = "Evocation", restHint = restHint,
  conjure = { drink = "Conjure Water", food = "Conjure Food" },
  sources = sources(
    guide("Icy Veins", "Arcane leveling", IV .. "arcane-mage-leveling", "2026-11-19"),
    guide("Icy Veins", "Arcane at level 60", IV .. "arcane-mage-ranged-dps-pve-rotation-cooldowns-abilities", "2026-11-10"),
    guide("Method", "Arcane at level 60", "https://www.method.gg/wow-forever/class-guides/arcane-mage/rotation-and-playstyle", "2026-12-02"),
    guide("Warcraft Tavern", "Arcane", WT .. "arcane-mage/")),
  spells = Kit.spells(SPELLS, ARCANE_SPELLS),

  opener = {
    { spell = "Pyroblast", mana = "medium", why = "From as far away as you can: a slow cast, so do it before the fight." },
    GROUP_BLAST,
    { spell = "Frostbolt", why = "From as far away as you can: it slows the enemy, so you get more casts in." },
    { spell = "Fireball", why = "From as far away as you can." },
  },
  priority = {
    GEM,
    nova(),
    EVOCATION,
    -- "all you need to do is stand near the tank and press Arcane Explosion"; for three or fewer it is a waste (Icy Veins)
    { spell = "Arcane Explosion", mana = "medium", enemies = 4, when = function(s) return s.inGroup and s.tanking ~= true end,
      why = "Four or more enemies: stand near the tank and hit them all." },
    GROUP_PYRO,
    { spell = "Arcane Power", mana = "medium", when = function(s) return tough(s) and stacked(s) end,
      why = "A strong enemy: 15 seconds of much more damage." },
    hotPyro(arcaneHeat),
    { spell = "Fire Blast", mana = "medium", when = arcaneHeat, why = HEAT_WHY },
    -- Missiles before Arcane Wrath: Maxroll and Method, against Icy Veins. The free cast runs out, Arcane Wrath does not.
    MISSILES_LIT,
    { spell = "Presence of Mind", mana = "medium", when = function(s) return tough(s) and stacked(s) and s:ready("Arcane Wrath") ~= false and s:known("Arcane Wrath") end,
      why = "Your next spell needs no cast time: use it for Arcane Wrath." },
    -- on a strong enemy only on top of your stacks (Warcraft Tavern, Method); alone every time (Icy Veins, Maxroll)
    { spell = "Arcane Wrath", mana = "medium", when = function(s) return not tough(s) or stacked(s) end,
      why = "Your biggest hit: every time it is ready." },
    { spell = "Arcane Blast", mana = "medium", again = true, when = holdStacks, why = "Keep casting it: each one makes all your spells stronger, up to four." },
    { spell = "Arcane Missiles", mana = "medium", when = function(s) return missilesDue(s, round(s)) end,
      why = missilesWhy },
    { spell = "Arcane Blast", mana = "medium", again = true, when = function(s) return not late(s, WAND_FROM) and blastDue(s, round(s)) end,
      why = function(s) return ("Number %d of %d: your spells get stronger, and the next one costs more."):format(nth(s, round(s)), round(s)) end },
    { spell = "Fire Blast", mana = "medium", when = function(s) return s:known("Arcane Blast") or finisher(s, "Frostbolt") end,
      why = "Damage at once." },
    CONE_AWAY,
    { spell = "Frostbolt", mana = "medium", when = function(s) return not s:known("Arcane Blast") and castMore(s, "Frostbolt", 4, 2) end,
      why = "Your main spell for now: it hurts, and it slows the enemy." },
    -- between two rounds on a strong enemy; else the wand, so that mana comes back (Warcraft Tavern, one source)
    { spell = "Frostbolt", mana = "high", when = function(s) return s:known("Arcane Blast") and tough(s) end, why = "While your Arcane Blast stacks run out." },
    { spell = "Fireball", mana = "medium", when = function(s) return not s:known("Frostbolt") end, why = "Your main spell for now." },
    castOnIce("Frostbolt"),
  },
  filler = Kit.wandFiller("Frostbolt", WAND_WHY),

  choices = { armor("Mage Armor"), INTELLECT },
  checklist = CHECKLIST,
  advice = advice(function(s)
    return ("Mana half: %s, then your %s."):format(s:known("Arcane Blast") and "one more round of Arcane Blast at most" or "a cast or two more", weapon(s))
  end),
  tips = {
    function(f, s)
      local size = strong(f, s) and 4 or 3
      if size == 4 and arcaneHeat(s) then return nil end   -- there the ring never stops them
      if s:known("Arcane Blast") and n(f, "Arcane Blast") >= size * (n(f, "Arcane Missiles") + 1) + 2 and (f.endPct or 100) < 40 then
        return "Too many Arcane Blasts in a row: each one costs more. Cast " .. (size == 4 and "four" or "three") .. ", then Arcane Missiles, then wait for the stacks to end."
      end
    end,
    function(f, s)
      if s:known("Arcane Wrath") and n(f, "Arcane Wrath") == 0 and f.duration > 8 then return "You did not use Arcane Wrath: your biggest hit, every 6 seconds." end
    end,
    pyroTip,
    function(f, s)
      if strong(f, s) and f.duration > 20 and wasReady(f, s, "Arcane Power", 180) then
        return "Use Arcane Power on a strong enemy: 15 seconds of 30% more damage."
      end
    end,
    sheepTip, dryTip, wandTip,
  },
  macros = macros({ "Pyroblast", "Frostbolt", "Fireball" }),
  smart = { skip = { ["Frost Nova"] = true, ["Cone of Cold"] = true, ["Arcane Power"] = true, ["Presence of Mind"] = true, ["Arcane Explosion"] = true } },
  bars = {
    fight = { { "macro:CC Pull", "Pyroblast", "Fireball" }, { "macro:CC Wand", "Shoot" }, { "Arcane Blast" }, { "Arcane Missiles" }, { "Arcane Wrath" }, { "Fire Blast" },
      { "Frostbolt" }, { "Arcane Power" }, { "Presence of Mind" }, { "Arcane Explosion" }, { "racial:fight" } },
    react = { { "Frost Nova" }, { "book:Blink" }, { "macro:CC Stop", "Counterspell" }, { "Polymorph" }, { "Cone of Cold" }, { "Mana Gems" }, { "Evocation" },
      { "item:healingpotion" }, { "item:manapotion" }, { "book:Mana Shield" }, { "Flamestrike" }, { "racial:react" } },
    prep = prepBar({ "Mage Armor", "Ice Armor", "Frost Armor" }, { "Arcane Brilliance" }),
  },
  supplies = SUPPLIES,
  milestones = milestones({
    { level = 15, text = "Missile Barrage (talent)", hint = "Sometimes your spells make Arcane Missiles free and fast. See that buff? Cast it." },
    { level = 20, text = named("Arcane Blast", 20, "Soon: Arcane's main spell"), icon = "Interface\\Icons\\Spell_Arcane_Blast", hint = "Three times, then Arcane Missiles, then let the stacks run out: each one in a row costs more." },
    { level = 27, text = named("Arcane Wrath", 27, "Soon: your biggest hit"), hint = "Your biggest hit. Cast it every time it is ready, every 6 seconds." },
    { level = 34, text = "Mage Armor", icon = "Interface\\Icons\\Spell_MageArmor", hint = "Wear it from now on: your mana keeps coming back while you cast." },
    { level = 42, text = named("Arcane Power", 42, "Soon: a talent for strong enemies"), icon = "Interface\\Icons\\Spell_Nature_Lightning", hint = "Keep it for strong enemies and groups. The ring says when." },
    { level = 58, text = "Heating Up (talent)", icon = "Interface\\Icons\\Spell_Fire_Fireball02", hint = HEAT_MILESTONE },
  }),
  builds = {
    { name = "Icy Veins: Arcane leveling (31/17/3)", link = IV_BUILD .. "0022277666aCC2266eddd4fggggghhh4ikkkkkllllljjmmrumC~70755-d1899b7d" },
    { name = "Icy Veins: Arcane at 60 (32/16/3)", link = IV_BUILD .. "22222446666677999adddegggggfhhhillkkkkCCCmmmmmkrjju~70755-d1899b7d" },
  },
})

---------------------------------------------------------------------------
-- Fire: Fire Blast heats up Pyroblast
--   1-19   Fireball, then the wand
--   20-43  one or two Arcane Blasts, Arcane Missiles, Fire Blast; Scorch when it is close
--   44+    Pyroblast and Heating Up; at 60 five Scorches first on a strong enemy
-- Fireball from level 1 on, also where Frost and Arcane pull with Frostbolt: Icy Veins' Fire guide and Maxroll
-- do it that way, and the key stays the same.
---------------------------------------------------------------------------

local function fireHeat(s) return s:known("Pyroblast") and has(s, "Heating Up", 45) end
-- Each rank gives Scorch a third of a chance: only with all three can five casts be counted as five stacks.
local function scorchCounts(s)
  local rank = s:talent("Improved Scorch")
  if rank == nil then return s.level >= 58 end
  return rank >= 3
end
local FIRE_SPELLS = {
  ["Scorch"]         = { core = true, harm = true, stacks = 5, mark = function(s) return scorchCounts(s) and 30 or nil end },
  ["Frostfire Bolt"] = { core = true, harm = true, travel = true },
  ["Blast Wave"]     = { harm = true },
  ["Combustion"]     = { self = true },
}

local function burned(s) return not scorchCounts(s) or s:stacks("Scorch") >= 5 end
-- the build that mixes Fire with Frost (Icy Veins, Method, Warcraft Tavern)
local function frostfire(s) return (s:talent("Fingers of Frost") or 0) > 0 and s:known("Frostfire Bolt") end
local function oneBlast(s) return tough(s) and fireHeat(s) end   -- then only for the stronger spells, once every 18 seconds

ns.RegisterProfile({
  class = "MAGE", spec = "Fire", role = "damage",
  freeDamage = "your wand",
  mana = { low = 25, medium = 50 },
  restFix = "Evocation", restHint = restHint,
  conjure = { drink = "Conjure Water", food = "Conjure Food" },
  sources = sources(
    guide("Icy Veins", "Fire leveling", IV .. "fire-mage-leveling", "2026-11-19"),
    guide("Icy Veins", "Fire at level 60", IV .. "fire-mage-ranged-dps-pve-rotation-cooldowns-abilities", "2026-12-13"),
    guide("Method", "Fire at level 60", "https://www.method.gg/wow-forever/class-guides/fire-mage/rotation-and-playstyle", "2026-12-02"),
    guide("Warcraft Tavern", "Fire", WT .. "fire-mage/")),
  spells = Kit.spells(SPELLS, FIRE_SPELLS),

  opener = {
    -- six seconds of casting: a normal enemy dies sooner with two faster spells (judgement; Warcraft Tavern keeps it for bosses)
    { spell = "Pyroblast", mana = "medium", when = tough, why = "From as far away as you can: a slow cast, so do it before the fight." },
    GROUP_BLAST,
    { spell = "Frostfire Bolt", why = "From as far away as you can: it slows the enemy, so you get more casts in." },
    { spell = "Fireball", why = "From as far away as you can: it is slow, so cast it while the enemy walks." },
  },
  priority = {
    GEM,
    nova(),
    EVOCATION,
    -- the fire on the ground burns for 8 seconds, and a second one replaces it
    { spell = "Flamestrike", mana = "medium", enemies = 3, when = function(s) return s.inGroup and s.tanking ~= true and s:sinceCast("Flamestrike") >= 8 end,
      why = "Three or more enemies: aim it at the middle of them." },
    { spell = "Blast Wave", mana = "medium", enemies = 3, when = function(s) return s.inGroup and s.tanking ~= true or s.inMelee == true end,
      why = "Three or more enemies: stand next to them, it hits and slows all." },
    { spell = "Cone of Cold", mana = "medium", enemies = 3, when = function(s) return s.inGroup and s.tanking ~= true end,   -- Icy Veins, one source
      why = "Three or more enemies: step close, it hits all in front of you." },
    { spell = "Arcane Explosion", mana = "medium", enemies = 3, when = function(s) return s.inGroup and s.tanking ~= true end,
      why = "While the ground burns: stand near the tank and hit them all." },
    GROUP_PYRO,
    -- while leveling Icy Veins starts with these: they make everything after them stronger
    { spell = "Arcane Missiles", mana = "medium", when = function(s) return not oneBlast(s) and missilesDue(s, 2) end,
      why = missilesWhy },
    { spell = "Arcane Blast", mana = "medium", again = true, when = function(s) return not oneBlast(s) and not late(s, WAND_FROM) and blastDue(s, 2) end,
      why = function(s) return nth(s, 2) == 1 and "All your spells hit harder for 18 seconds." or "Once more: now they hit harder still." end },
    hotPyro(fireHeat),
    { spell = "Scorch", mana = "medium", when = function(s) return tough(s) and scorchCounts(s) and (s:stacks("Scorch") < 5 or s:debuffLeft("Scorch") < 5) end,
      why = function(s)
        if s:stacks("Scorch") >= 5 then return "Refresh it: your fire keeps hitting 15% harder." end
        return ("Number %d of 5: each one makes your fire hit harder."):format(s:stacks("Scorch") + 1)
      end },
    { spell = "Combustion", mana = "medium", when = function(s) return tough(s) and burned(s) end, why = "A strong enemy: your fire crits more and more." },
    { spell = "Fire Blast", mana = "medium", when = function(s) return fireHeat(s) or s:known("Arcane Blast") or finisher(s, "Fireball") end,
      why = function(s) return fireHeat(s) and HEAT_WHY or "Damage at once." end },
    MISSILES_LIT,
    { spell = "Arcane Blast", mana = "medium", when = function(s) return oneBlast(s) and s:sinceCast("Arcane Blast") >= 18 end,
      why = "One is enough: all your spells hit harder for 18 seconds." },
    CONE_AWAY,
    { spell = "Frostfire Bolt", mana = "medium", when = function(s) return frostfire(s) and castMore(s, "Frostfire Bolt", math.huge, 4) end,
      -- Fire Blast: Icy Veins and Method. Ice Lance: Warcraft Tavern, for when Fire Blast is not ready.
      why = function(s)
        local now = s:ready("Fire Blast") ~= false and "Fire Blast" or s:known("Ice Lance") and s:ready("Ice Lance") ~= false and "Ice Lance"
        return "Your main spell." .. (now and " Is the buff Fingers of Frost on you? Then press " .. now .. "." or " It also slows the enemy.")
      end },
    { spell = "Fireball", mana = "medium", when = function(s)
        if not s:known("Scorch") then return castMore(s, "Fireball", 3, 2) end
        return tough(s) or s.inMelee == false
      end,
      why = function(s) return s:known("Scorch") and s.inMelee == false and "Your main spell while the enemy is far away." or "Your main spell: a big hit that burns on for a moment." end },
    { spell = "Scorch", mana = "medium", when = function(s) return castMore(s, "Scorch", math.huge, 3) end, why = "Fast and cheap: right when the enemy is close." },
    castOnIce("Fireball"),
  },
  filler = Kit.wandFiller("Fireball", WAND_WHY),

  choices = { armor("Mage Armor"), INTELLECT },
  checklist = CHECKLIST,
  advice = advice(function(s) return "Mana half: a cast or two more, then your " .. weapon(s) .. "." end),
  tips = {
    pyroTip,
    function(f, s)
      if strong(f, s) and (f.targets or 1) == 1 and s:known("Scorch") and scorchCounts(s) and n(f, "Scorch") < 5 and f.duration > 25 then
        return "On a strong enemy cast Scorch five times first: all your fire then hits 15% harder."
      end
    end,
    function(f, s)
      if (s:known("Arcane Blast") or fireHeat(s)) and n(f, "Fire Blast") == 0 and f.duration > 16 and (f.endPct or 100) >= 40 and not area(f) then
        return "You did not use Fire Blast: damage at once, every few seconds."
      end
    end,
    novaTip,
    sheepTip, dryTip, wandTip,
  },
  macros = macros({ "Frostfire Bolt", "Fireball" }),
  smart = { skip = { ["Frost Nova"] = true, ["Cone of Cold"] = true, ["Pyroblast"] = true, ["Combustion"] = true, ["Blast Wave"] = true, ["Flamestrike"] = true, ["Arcane Explosion"] = true } },
  bars = {
    fight = { { "macro:CC Pull", "Frostfire Bolt" }, { "macro:CC Wand", "Shoot" }, { "Fireball" }, { "Fire Blast" }, { "Pyroblast" }, { "Scorch" }, { "Arcane Blast", "Ice Lance" },
      { "Arcane Missiles" }, { "Blast Wave" }, { "Flamestrike" }, { "Combustion" }, { "racial:fight" } },
    react = { { "Frost Nova" }, { "book:Blink" }, { "macro:CC Stop", "Counterspell" }, { "Polymorph" }, { "Cone of Cold" }, { "Arcane Explosion" }, { "Mana Gems" },
      { "Evocation" }, { "item:healingpotion" }, { "item:manapotion" }, { "macro:CC Block", "Ice Block", "book:Mana Shield" }, { "racial:react" } },
    prep = prepBar({ "Mage Armor", "Ice Armor", "Frost Armor" }, { "Arcane Brilliance" }),
  },
  supplies = SUPPLIES,
  milestones = milestones({
    { level = 10, text = "Choose your spec", hint = "Up to level 45 this build plays like Arcane, and it drinks a lot. Tell the coach with /coach spec Fire." },
    { level = 20, text = named("Arcane Blast", 20, "Soon: Arcane's main spell"), icon = "Interface\\Icons\\Spell_Arcane_Blast", hint = "Once or twice at the start of a fight: all your spells hit harder for 18 seconds." },
    { level = 22, text = "Scorch", hint = "Fast and cheap. Use it when the enemy is close, and Fireball while it is far away." },
    { level = 34, text = "Mage Armor", icon = "Interface\\Icons\\Spell_MageArmor", hint = "Wear it from now on: your mana keeps coming back while you cast." },
    { level = 40, text = "Frostfire Bolt", hint = "Your new first spell: it burns and slows." },
    { level = 45, text = "Heating Up (talent)", icon = "Interface\\Icons\\Spell_Fire_Fireball02", hint = HEAT_MILESTONE },
    { level = 60, text = named("Combustion", 60, "Soon: your last Fire talent"), hint = "For strong enemies, after five times Scorch." },
  }),
  builds = {
    { name = "Icy Veins: Fire leveling (18/31/2)", link = IV_BUILD .. "0022277666aCC2266dddkkkkkllllljjmmrummmsxwwwsyyysvz~70755-d1899b7d" },
    { name = "Warcraft Tavern: Fire from level 10 (13/35/3)",
      link = "https://www.warcrafttavern.com/forever/tools/talent-calculator/mage#?t=C222B2222244444a8881e1111hhhbbmmmccpcA111117766666BfffA4" },
    { name = "Icy Veins: Fire at 60 (16/32/3)", link = IV_BUILD .. "22222446666677adkkkkklllllmmmmmrjjvvvussswwwyyyzCCC~70755-d1899b7d" },
    { name = "Icy Veins: Frostfire at 60 (0/29/22)", link = IV_BUILD .. "CCCAADDDDDFHHHJMMMLEPPlllllkkkkkmmmmmrjjuvssswwwyyy~70755-d1899b7d" },
  },
})
