-- Shaman for WoW Forever: Enhancement, Elemental, Restoration, up to the patch notes of 23 December 2026.
-- The pages behind it are in each spec's `sources`; where they disagree, the reason for the choice
-- is at the line. Blizzard's posts and the client's own numbers go before a guide.
local _, ns = ...

local Kit = ns.Kit
local n, tough = Kit.count, Kit.tough
local join = Kit.join

---------------------------------------------------------------------------
-- What the specs share
---------------------------------------------------------------------------

local function solo(s) return not s.inGroup end

-- Will this enemy live that much longer? Its health is hidden, so it goes by your usual kill. One that
-- takes half as long again is a tougher one: yes.
local function lives(s, seconds)
  if tough(s) or not s.killTime then return true end
  local left = s.killTime - s:timeOnTarget()
  return left >= seconds or left < -s.killTime / 2
end

local function shockCooldown(s) return 6 - 0.2 * (s:talent("Reverberation") or 0) end

local SPELLS = {
  ["Lightning Bolt"]   = { core = true, harm = true, travel = true },
  -- Lightning Mastery takes its cooldown away
  ["Chain Lightning"]  = { core = true, harm = true, cdTime = function(s) return (s:buffLeft("Lightning Mastery") or 0) > 0 and 0 or 6 end },
  ["Earth Shock"]      = { core = true, harm = true, interrupt = true, cd = "shock", cdTime = shockCooldown },
  ["Flame Shock"]      = { core = true, harm = true, cd = "shock", cdTime = shockCooldown, debuff = function(s) return 12 + 3 * (s:talent("Call of Flame") or 0) end },
  ["Frost Shock"]      = { harm = true, cd = "shock", cdTime = shockCooldown },
  -- bursts from your Fire totem, not from you
  ["Fire Nova"]        = { core = true, harm = true, cdTime = function(s) return 10 - 2 * (s:talent("Trial by Fire") or 0) end },
  ["Lightning Shield"] = { buff = 600, one = "shield" },
  ["Water Shield"]     = { buff = 600, one = "shield" },
  ["Rockbiter Weapon"] = { self = true },
  ["Flametongue Weapon"] = { self = true },
  ["Frostbrand Weapon"] = { self = true },
  ["Windfury Weapon"]  = { self = true },
  -- the longest a rank stands (30 to 55 s, 20 to 40 s with Trial by Fire): the game says when one is gone earlier
  ["Searing Totem"]    = { totem = "fire", lasts = 55 },
  ["Magma Totem"]      = { totem = "fire", lasts = 40 },
  ["Strength of Earth Totem"] = { totem = "earth", lasts = 300 },
  ["Stoneskin Totem"]  = { totem = "earth", lasts = 300 },
  ["Stoneclaw Totem"]  = { totem = "earth", lasts = 15 },
  ["Earthbind Totem"]  = { totem = "earth", lasts = 45 },
  ["Tremor Totem"]     = { totem = "earth", lasts = 300 },
  ["Mana Spring Totem"] = { totem = "water", lasts = 300 },
  ["Healing Stream Totem"] = { totem = "water", lasts = 300 },
  ["Poison Cleansing Totem"] = { totem = "water", lasts = 300 },
  ["Windfury Totem"]   = { totem = "air", lasts = 300 },
  ["Grace of Air Totem"] = { totem = "air", lasts = 300 },
  ["Grounding Totem"]  = { totem = "air", lasts = 45 },
  ["Call of the Elements"] = { totem = "all" },
  ["Totemic Recall"]   = { self = true },
  ["Healing Wave"]     = { self = true },
  ["Lesser Healing Wave"] = { self = true },
  ["Ghost Wolf"]       = { self = true },
  ["Reincarnation"]    = { self = true },
}

-- Which totem of each element. melee: you live off your own swings.
local function earthTotem(melee)
  return function(s)
    if (melee or s.inGroup) and s.level >= 10 then return "Strength of Earth Totem", "Stronger swings for you and your group." end
    return "Stoneskin Totem", "Enemies hurt you less with every hit."
  end
end
-- In a group Windfury also when you cast: it is the totem melee players want from you.
local function airTotem(melee)
  return function(s)
    if melee or s.inGroup then return "Windfury Totem", "Extra swings for everybody who fights up close." end
    return "Grounding Totem", "It catches one spell that was meant for you."
  end
end

-- Totems before the fight. In a group one cast drops all four (3 seconds, which nobody hits you in); alone one
-- by one, as Icy Veins says: each is instant.
-- Alone the 5-minute ones ask for more mana than "high": a set for every enemy on the road ends in a drink after each. The
-- guides differ: Icy Veins drops a fresh set at every place, Warcraft Tavern and Maxroll leave out what you walk away from. 70% is our own.
local function freshSet(s) return s.inGroup or (s.manaPct or 100) >= 70 end
local function forFive(what)
  return function(s) return what .. ", for 5 minutes" .. (solo(s) and ": fight the next enemies here too." or ".") end
end
local function noTotem(s, element) return not s:totemUp(element) end
local function totemsFirst(melee)
  local earth, air = earthTotem(melee), airTotem(melee)
  local function when(element, pick, key)
    return function(s) return noTotem(s, element) and freshSet(s) and (not pick or pick(s) == key) end
  end
  return {
    { spell = "Call of the Elements", mana = "high",
      -- `sinceCast`: with an empty totem bar it plants nothing, and would be asked for without end
      when = function(s)
        return s.inGroup and not (s:totemUp("earth") or s:totemUp("water") or s:totemUp("air")) and s:sinceCast("Call of the Elements") > 60
      end, why = "One cast drops the four totems you chose on the totem bar." },
    { spell = "Strength of Earth Totem", mana = "high", when = when("earth", earth, "Strength of Earth Totem"),
      why = forFive("Stronger swings") },
    { spell = "Stoneskin Totem", mana = "high", when = when("earth", earth, "Stoneskin Totem"),
      why = forFive("Enemies hurt you less") },
    { spell = "Windfury Totem", mana = "high", when = when("air", air, "Windfury Totem"),
      why = forFive("Extra swings up close") },
    { spell = "Mana Spring Totem", mana = "high", when = when("water"), why = forFive("Mana back every few seconds") },
    { spell = "Healing Stream Totem", mana = "high",
      when = function(s) return s.inGroup and noTotem(s, "water") and not s:known("Mana Spring Totem") end,
      why = "Heals your group a little all the time, for 5 minutes." },
    -- last: it stands the shortest. In a group a fighter drops his inside the pack, a caster where he stands
    { spell = "Searing Totem", mana = "medium", when = function(s) return noTotem(s, "fire") and lives(s, 10) and (solo(s) or not melee) end,
      why = "It shoots the enemy for you, and costs little." },
  }
end

local function noShield(s) return s:buff("Lightning Shield") == false and s:buff("Water Shield") == false end
local SHIELD_FIRST = {
  { spell = "Water Shield", when = function(s) return s:buff("Water Shield") == false end, why = "It costs nothing and gives mana back." },
  -- before 20 a shield costs as much as a shock (Shamanistic Focus makes both cheap): only with mana to spare
  { spell = "Lightning Shield", maxLevel = 19, mana = "high", when = noShield, why = "It hits back at whoever hits you." },
  { spell = "Lightning Shield", minLevel = 20, mana = "medium", when = function(s) return noShield(s) and not s:known("Water Shield") end,
    why = "It hits back at whoever hits you." },
}
local SHIELD_AGAIN = { spell = "Water Shield", when = function(s) return s:buffLeft("Water Shield") == 0 end,
  why = "Your shield is gone: it is free and gives mana back." }

-- Levels 1 to 9 alone are the same for every spec: nobody has a talent yet.
-- One shock for each enemy until 20, because before Shamanistic Focus a shock is a big part of the mana: wowfdb, and
-- ConquestCapped (it refuses programs, so it is not in `sources`). Icy Veins shocks every time it is ready.
local EARLY = {
  { spell = "Earth Shock", maxLevel = 9, mana = "medium", when = function(s) return solo(s) and s:castsOnTarget("Earth Shock") == 0 end,
    why = "One shock for each enemy, then let your weapon do the work." },
  { spell = "Lightning Bolt", maxLevel = 9, mana = "high",
    when = function(s) return solo(s) and s.inMelee == false and s:castsOnTarget("Lightning Bolt") < 2 end,
    why = "It is still walking to you: one more bolt." },
}

-- Once a fight: it takes the place of your Earth totem.
local STONECLAW = { spell = "Stoneclaw Totem", mana = "medium",
  when = function(s) return solo(s) and s:enemies() >= 2 and s:sinceCast("Stoneclaw Totem") > s.fightTime end,
  why = "Two on you: this totem draws them off for a moment." }

-- It burns 8 yards around itself and lands at your feet: in a fight only when you stand at the enemy.
local function canMagma(s) return s.manaLevel == "high" and (not s.inCombat or s.inMelee ~= false) end
-- `now`: the spec's rule, the same one its Fire totem choice goes by, or the ring and that page tell two stories.
-- Also over a Searing Totem that stands: in a group Call of the Elements puts one down before the pull.
local function magmaTotem(now)
  return { spell = "Magma Totem",
    when = function(s) return now(s) and (not s:totemUp("fire") or s:sinceCast("Magma Totem") > 20 + 10 * (s:talent("Trial by Fire") or 0)) end,
    why = "It burns everything close around it: put it next to the enemies." }
end
local SEARING = { spell = "Searing Totem", mana = "medium", when = function(s) return not s:totemUp("fire") and lives(s, 10) end,
  why = "It shoots the enemy for you, and costs little." }

-- Nobody's health can be read: not for somebody who only walks by.
local function mayNeedHeal(s) return s.inCombat or s.inGroup end
local HEAL_FRIEND = {
  { spell = "Healing Wave", when = mayNeedHeal,
    why = function(s)
      return "Heals the player you clicked, when he is hurt." .. (s:known("Lesser Healing Wave") and " In a hurry: Lesser Healing Wave." or "")
    end },
}

-- melee: you live off your own swings. magma: function(s), when Magma Totem is the Fire totem (none: never by itself)
local function choices(melee, magma)
  local weapon = {
    id = "weapon", name = "weapon buff", kind = "weapon",
    of = { "Rockbiter Weapon", "Flametongue Weapon", "Frostbrand Weapon", "Windfury Weapon" },
    pick = function(s)
      if s:known("Windfury Weapon") then return "Windfury Weapon", "Now and then you swing two extra times. Lasts an hour." end
      if s.inGroup and s:known("Flametongue Weapon") then return "Flametongue Weapon", "In a group: fire damage, and enemies stay on the tank." end
      return "Rockbiter Weapon", "Your weapon hits harder for an hour."
    end,
    rows = {
      { "Rockbiter Weapon", "Alone, until level 30: every hit is harder. It also makes enemies angrier, so not in a group." },
      { "Flametongue Weapon", "In a group from level 10 to 29: fire damage without the extra anger." },
      { "Windfury Weapon", "From level 30, always: now and then two extra swings." },
      { "Frostbrand Weapon", "Only to slow somebody who runs. It does less damage." },
    },
  }
  if not melee then
    -- No guide names one for a caster after the first levels (Warcraft Tavern: Rockbiter there). So any will do,
    -- and the one shown is the one that keeps enemies on the tank.
    weapon.pick = function(s)
      if s:known("Flametongue Weapon") then return "Flametongue Weapon", "Fire damage for the swings between your spells. Lasts an hour." end
      return "Rockbiter Weapon", "Your weapon hits harder for an hour."
    end
    weapon.also = weapon.of
    weapon.rows = {
      { "Flametongue Weapon", "From level 10: fire damage for the swings between your spells." },
      { "Rockbiter Weapon", "Until level 10. In a group it makes enemies angry at you." },
      { "Windfury Weapon", "Fine too. It only helps when you swing." },
      { "Frostbrand Weapon", "Only to slow somebody who runs." },
    }
  end
  return {
    { id = "shield", name = "shield", of = { "Water Shield", "Lightning Shield" },
      pick = function(s)
        if s:known("Water Shield") then return "Water Shield", "It costs nothing and gives mana back." end
        return "Lightning Shield", "It hits back at whoever hits you, for 10 minutes."
      end,
      rows = {
        { "Water Shield", "Always, from the day you take the talent: free, and it gives mana back." },
        { "Lightning Shield", "Until then: it hits back at whoever hits you." },
      },
      note = "A new shield replaces the old one." },
    weapon,
    { id = "earth", name = "Earth totem", kind = "info",
      of = { "Strength of Earth Totem", "Stoneskin Totem", "Stoneclaw Totem", "Earthbind Totem", "Tremor Totem" }, pick = earthTotem(melee),
      rows = {
        { "Strength of Earth Totem", melee and "Nearly always: stronger swings." or "In a group: stronger swings for those who fight up close." },
        { "Stoneskin Totem", melee and "Before level 10, or when many enemies hit you." or "Alone, or when the tank is hit hard: every hit hurts less." },
        { "Stoneclaw Totem", "A second enemy came along: it draws the enemies off you for a moment." },
        { "Earthbind Totem", "To run away: enemies near it walk slowly." },
        { "Tremor Totem", "Against enemies that scare, charm or put you to sleep." },
      },
      note = "One totem of each element stands at a time. Walk too far away and it is gone." },
    { id = "fire", name = "Fire totem", kind = "info", of = { "Searing Totem", "Magma Totem" },
      pick = function(s)
        if magma and magma(s) then return "Magma Totem", "It burns everything around it." end
        return "Searing Totem", "It shoots one enemy, and costs little."
      end,
      rows = {
        { "Searing Totem", "One or two enemies: it shoots them for you, and costs little." },
        { "Magma Totem", melee and "Three or more enemies, and mana to spare. At level 60 also on a boss."
          or magma and "Three or more enemies that stand next to you, and mana to spare."
          or "It costs a lot: only for three or more enemies, when nobody needs a heal." },
      },
      note = "Fire Nova bursts from your Fire totem: put it next to the enemies." },
    { id = "water", name = "Water totem", kind = "info", of = { "Mana Spring Totem", "Healing Stream Totem", "Poison Cleansing Totem" },
      pick = function() return "Mana Spring Totem", "Mana back for you and your group." end,
      rows = {
        { "Mana Spring Totem", "From level 26, nearly always: mana back." },
        { "Healing Stream Totem", "Until then, or when the whole group keeps getting hurt." },
        { "Poison Cleansing Totem", "Against enemies that poison your group again and again." },
      } },
    { id = "air", name = "Air totem", kind = "info", of = { "Windfury Totem", "Grounding Totem", "Grace of Air Totem" }, pick = airTotem(melee),
      rows = {
        { "Windfury Totem", melee and "From level 32, always: it works together with the buff on your weapon." or "In a group: extra swings for those who fight up close." },
        { "Grounding Totem", "Against enemies that cast: it catches one spell." },
        { "Grace of Air Totem", "When another Shaman in your group already has Windfury." },
      } },
  }
end

-- Only where the ring asked for it: three enemies, mana to spare, and a fight long enough for a totem first.
local function noNova(f, s)
  if f.most >= 3 and f.duration > 15 and (f.endPct or 0) > 50 and s:known("Fire Nova") and n(f, "Fire Nova") == 0 then
    return "Three or more enemies: Fire Nova hits all of them around your Fire totem."
  end
end

local ANKH = "Interface\\Icons\\INV_Jewelry_Talisman_06"
local CHECKLIST = {
  { check = function(s) return s.healthPct ~= nil and s.healthPct < 60 and s.healthPct >= 50 and s.manaLevel ~= "low" end,
    label = "Hurt", fix = "Healing Wave", hint = "Healing Wave on yourself first, then drink: mana comes back while you sit." },
  { tip = true, item = 17030, needs = "Reincarnation", label = "No Ankh", icon = ANKH, hint = "Buy one from a reagent vendor: with it you can stand up again after you die." },
}
local SUPPLIES = { { item = 17030, name = "Ankhs", needs = "Reincarnation", low = 2, icon = ANKH } }

-- Macros. Each does one thing on every press.
local function castLine(s, key) return "/cast " .. s.spells[key].name end
local function lowest(s, key)
  local sp = s.spells[key]
  return sp.name .. (sp.lowest and sp.lowest ~= sp.id and "(Rank 1)" or "")
end
-- One button while your race has something to add; else the spell's own button does it.
local function burst(key, first)
  return { name = "CC Burst", about = "Your race's ability and " .. key .. " in one press.",
    body = function(s)
      if not s:known(key) then return nil end
      for _, racial in ipairs({ "Berserking", "Blood Fury" }) do
        if s:known(racial) then
          return "#showtooltip " .. s.spells[key].name .. "\n" .. (first or "") .. castLine(s, racial) .. "\n" .. castLine(s, key)
        end
      end
    end }
end
local MACROS = {
  -- rank 1 stops a spell just as well as the dearest rank, for a tenth of the mana
  { name = "CC Interrupt", about = "Stops what you cast and breaks off the enemy's spell with the cheapest Earth Shock.",
    body = function(s)
      return s:known("Earth Shock") and "#showtooltip " .. s.spells["Earth Shock"].name .. "\n/stopcasting\n/cast " .. lowest(s, "Earth Shock") or nil
    end },
  -- [@player]: the enemy stays targeted
  { name = "CC Heal", about = "Heals you while the enemy stays targeted.",
    body = function(s)
      local key = s:known("Lesser Healing Wave") and "Lesser Healing Wave" or s:known("Healing Wave") and "Healing Wave"
      return key and "#showtooltip\n/cast [@player] " .. s.spells[key].name or nil
    end },
  -- Gone, because their Shift clauses cast another spell on a key bound with Shift. A copy still on a bar becomes the plain spell.
  { name = "CC Shock", keepOnly = true, about = "Earth Shock.",
    body = function(s) return s:known("Earth Shock") and "#showtooltip\n" .. castLine(s, "Earth Shock") or nil end },
  { name = "CC Totems", keepOnly = true, about = "Drops all four totems.",
    body = function(s) return s:known("Call of the Elements") and "#showtooltip\n" .. castLine(s, "Call of the Elements") or nil end },
}
-- A caster pulls with the bolt itself. His CC Pull from the time as Enhancement would stay at rank 1.
local OLD_PULL = { name = "CC Pull", keepOnly = true, about = "Lightning Bolt.",
  body = function(s) return s:known("Lightning Bolt") and "#showtooltip\n" .. castLine(s, "Lightning Bolt") or nil end }

local REACT = {
  { "macro:CC Heal", "Lesser Healing Wave", "Healing Wave" }, { "macro:CC Interrupt" }, { "Healing Wave" }, { "Stoneclaw Totem" },
  { "Earthbind Totem" }, { "Grounding Totem" }, { "Tremor Totem" }, { "book:Purge" }, { "book:Cure Poison" }, { "book:Cure Disease" },
  { "racial:react" }, { "item:healingpotion" },
}
local TRAVEL = { { "Call of the Elements" }, { "Totemic Recall" }, { "Ghost Wolf" }, { "book:Ancestral Spirit" }, { "macro:CC Rest" }, { "item:bandage" }, { "item:hearth" } }

local function learned(key) return function(s) return s:known(key) end end
-- The totem quests stay on the list until they are done. The one for Air teaches no spell, so nobody can see that it is.
local MILESTONES = {
  { level = 1, text = "Rockbiter Weapon", hint = "10 copper at your trainer: your weapon hits harder for an hour. Buy it before anything else." },
  { level = 4, text = "Earth Totem quest", hint = "Your trainer starts it. Without that totem in your bags no Earth totem works.", done = learned("Stoneskin Totem") },
  { level = 10, text = "Fire Totem quest", done = learned("Searing Totem"),
    hint = "Your trainer starts it. A fight waits at the end. Too hard? Come back two levels later, or bring a friend." },
  { level = 20, text = "Water Totem quest", done = learned("Healing Stream Totem"),
    hint = "Your trainer starts it. A long trip: do it bit by bit and finish by level 26, for the totem that gives mana back." },
  { level = 20, text = "Ghost Wolf and Totemic Recall", hint = "The wolf runs faster. Moving on? Totemic Recall takes your totems back and returns a quarter of their mana." },
  { level = 30, text = "Air Totem quest", hint = "Your trainer starts it, and it is short. Carry an Ankh from now on: with it you can stand up again after you die." },
  { level = 40, text = "Mail armor and a second specialization", hint = "Mail protects better than leather. A second set of talents lets you fight alone and heal in dungeons." },
  { level = 50, text = "Class quest for the Sunken Temple",
    hint = "It starts with Bath'rah in the Alterac Mountains. Horde: a trainer in a capital city sends you. Do it when you go to that dungeon anyway." },
}

local function source(site, for_, updated, url) return { site = site, for_ = for_, read = "2026-12-30", updated = updated, url = url } end
local ICY = "https://www.icy-veins.com/wow-forever/"
local WOWFDB = "https://wowfdb.com/classes/shaman/"
local SOURCES = {
  source("Blizzard", "what changed", "2026-12-18", "https://news.blizzard.com/en-us/article/24315281/wow-forever-hotfixes-december-18-2026"),
  source("foreverchanges.pro", "spells, levels and costs", "2026-12-22", "https://foreverchanges.pro/spellbook/shaman"),
  source("Maxroll", "leveling", "2026-12-08", "https://maxroll.gg/wow-forever/class-guides/shaman-leveling-guide"),
  source("Maxroll", "level 60", "2026-12-23", "https://maxroll.gg/wow-forever/class-guides/shaman-endgame-guide"),
  source("Warcraft Tavern", "leveling", nil, "https://www.warcrafttavern.com/forever/guides/shaman-leveling/"),
}

---------------------------------------------------------------------------
-- Enhancement: swings are free, and every spell stops the mana that comes back for five seconds.
---------------------------------------------------------------------------

-- Stormstrike makes the next Earth Shock 20% harder for 12 seconds. It is back every 8 and a shock
-- every 6, so a shock just before it would miss that. Out of its reach nothing is held back.
local function afterStrike(s)
  if not s:known("Stormstrike") then return true end
  local since = s:sinceCast("Stormstrike")
  return since < 6 or since > 12
end
-- Burnt out it gives more for its mana than Earth Shock, cut short less (the client's numbers). The guides
-- disagree for a fight alone: Icy Veins shocks with Earth Shock, Warcraft Tavern and ConquestCapped with Flame Shock.
local function flameShock(s)
  if s:debuffUp("Flame Shock") or not lives(s, 12) then return false end
  if tough(s) then return true end
  return s:castsOnTarget("Flame Shock") == 0 and (s.level >= 20 or s:castsOnTarget("Earth Shock") == 0) and s:sinceCast("Stormstrike") > 12
end
local function shocks(s) return s:castsOnTarget("Earth Shock") + s:castsOnTarget("Flame Shock") end
local function magma(s) return canMagma(s) and (s:enemies() >= 3 or s.level >= 60 and tough(s)) end
local function maelstrom(s) return (s:talent("Maelstrom Weapon") or 0) > 0 end

ns.RegisterProfile({
  class = "SHAMAN", spec = "Enhancement", default = true, role = "damage",
  freeDamage = "your melee swings",
  -- no guide gives numbers for leveling
  mana = { low = 25, medium = 55 },
  sources = join({
    source("Icy Veins", "leveling", "2026-12-07", ICY .. "enhancement-shaman-leveling"),
    source("Icy Veins", "rotation", "2026-12-07", ICY .. "enhancement-shaman-melee-dps-pve-rotation-cooldowns-abilities"),
    source("Warcraft Tavern", "rotation", nil, "https://www.warcrafttavern.com/forever/guides/enhancement-shaman/"),
    source("wowfdb", "leveling", "2026-12-29", WOWFDB .. "enhancement/leveling/"),
    source("wowfdb", "rotation", "2026-12-29", WOWFDB .. "enhancement/rotation/"),
  }, SOURCES),
  spells = Kit.spells(SPELLS, {
    ["Stormstrike"] = { core = true, melee = true, harm = true },
    ["Rage of the Farseer"] = { buff = 25 },
  }),

  opener = join(SHIELD_FIRST, totemsFirst(true), {
    -- without that macro on a bar the ring shows no key for rank 1: so the text names it
    { spell = "Lightning Bolt", rank = 1,
      why = function(s)
        local bolt = s.spells["Lightning Bolt"]
        return bolt.lowest and bolt.lowest ~= bolt.id and "Bring the enemy to you. The weakest rank is enough: the macro CC Pull casts that one." or "It brings the enemy to you."
      end },
  }),
  priority = join({
    magmaTotem(magma),
    { spell = "Fire Nova", enemies = 3, mana = "high", when = function(s) return s:totemUp("fire") end,
      why = "Three or more: it hits everything around your Fire totem." },
    -- Icy Veins and Maxroll: less anger than Earth Shock
    { spell = "Frost Shock", mana = "medium", when = function(s) return s.inGroup and s.tanking == true and afterStrike(s) end,
      why = "It turned on you: this shock makes it less angry than Earth Shock." },
    { spell = "Flame Shock", mana = "medium", when = flameShock, why = "It burns for a while: best at the start of a long fight." },
    { spell = "Rage of the Farseer", when = function(s) return s.inMelee ~= false and (tough(s) or s:enemies() >= 2) and lives(s, 25) end,
      why = "A long fight: swing much faster for 25 seconds." },
    { spell = "Stormstrike", why = "Your best strike: press it every time it is ready." },
    -- The stacks are hidden in a fight. Whether Forever lights the button is not confirmed: the filler says where to look.
    -- After Stormstrike, which makes this bolt 20% harder (Maxroll casts the bolt first).
    { spell = "Lightning Bolt", when = function(s) return maelstrom(s) and s:lit("Lightning Bolt") == true end,
      why = "It lights up: this bolt is free, instant and hits hard." },
    SHIELD_AGAIN,
    STONECLAW,
    SEARING,
  }, EARLY, {
    { spell = "Earth Shock", maxLevel = 19, mana = "medium", when = function(s) return shocks(s) == 0 or tough(s) end,
      why = "One shock for each enemy is enough for now: your swings are free." },
    { spell = "Earth Shock", minLevel = 20, mana = "medium", when = afterStrike,
      why = function(s)
        return s:known("Stormstrike") and "Right after Stormstrike: it hits harder now." or "Every time it is ready: strong, and at once."
      end },
    { spell = "Fire Nova", mana = "high",
      when = function(s) return s:totemUp("fire") and (s:enemies() >= 2 or s.level >= 60 and tough(s)) end,
      why = "Mana to spare: it hits everything around your Fire totem." },
  }),
  filler = {
    { label = "Melee", why = function(s)
        return maelstrom(s) and "Your swings are free. When Maelstrom Weapon shows 5 in your buffs: Lightning Bolt."
          or "Your swings cost nothing. Let them work until the next spell."
      end },
  },
  support = HEAL_FRIEND,
  choices = choices(true, magma),
  checklist = CHECKLIST,

  advice = {
    low = function(s) return (s:known("Stormstrike") and "Mana low: only Stormstrike and swings." or "Mana low: only swings.") .. " Drink after the fight." end,
    medium = function(s)
      if s.level < 20 then return "Mana half: swings do the rest." .. (s:known("Earth Shock") and " Keep a shock for an enemy that casts." or "") end
      return s:known("Stormstrike") and "Mana half: Stormstrike, a shock after it, no extras." or "Mana half: swings and a shock, no extras."
    end,
  },
  tips = {
    noNova,
    function(f, s)
      local count = n(f, "Earth Shock") + n(f, "Flame Shock")
      if s.level < 20 and solo(s) and not f.elite and f.targets == 1 and count >= 2 and (f.endPct or 100) < 60 then
        return ("%d shocks on one enemy. Before level 20 your mana lasts longer with one: your swings are free."):format(count)
      end
    end,
    function(f, s)
      if s:known("Stormstrike") and f.duration > 10 and n(f, "Stormstrike") < f.duration / 16 then
        return "Press Stormstrike every time it lights up: every 8 seconds. It is your best strike."
      end
    end,
    function(f, s)
      local points = s:talent("Maelstrom Weapon")
      if s.level >= 10 and s.level < 60 and (points == 0 or points == nil and s.level < 43) and f.targets == 1 and n(f, "Lightning Bolt") >= 3 then
        return "A bolt cast up close costs you a swing. One Lightning Bolt to pull is enough."
      end
    end,
    -- while your usual kill time is unknown the ring asks for these itself
    function(f, s)
      if not s.killTime then return nil end
      local key = n(f, "Flame Shock") > 0 and "Flame Shock" or n(f, "Searing Totem") > 0 and "Searing Totem"
      if key and f.duration < 8 then return key .. " needs time to pay off, and this fight was short. Keep it for tougher enemies." end
    end,
    function(f)
      if n(f, "Rage of the Farseer") > 0 and f.duration < 20 then return "Rage of the Farseer lasts 25 seconds: keep it for a strong enemy or several at once." end
    end,
  },

  macros = join({
    { name = "CC Pull", about = "Lightning Bolt at rank 1: it brings the enemy to you for very little mana.",
      body = function(s) return s:known("Lightning Bolt") and "#showtooltip\n/cast " .. lowest(s, "Lightning Bolt") or nil end },
    { name = "CC Strike", about = "Stormstrike, and it makes sure you are swinging.",
      body = function(s) return s:known("Stormstrike") and "#showtooltip\n/startattack\n" .. castLine(s, "Stormstrike") or nil end },
    burst("Rage of the Farseer", "/startattack\n"),
  }, MACROS),
  -- in a fight only the one spell that is right whenever it is ready; the shocks depend on your mana
  smart = { attack = true, pull = true, combat = "Stormstrike" },
  bars = {
    fight = {
      { "macro:CC Pull", "Lightning Bolt" }, { "macro:CC Strike", "Stormstrike" }, { "Earth Shock" }, { "Flame Shock" },
      { "Lightning Bolt" },   -- again: the pull is rank 1, Maelstrom Weapon wants the highest
      { "Searing Totem" }, { "Fire Nova" }, { "Magma Totem" }, { "macro:CC Burst", "Rage of the Farseer" }, { "racial:fight" }, { "Frost Shock" },
      { "Strength of Earth Totem", "Stoneskin Totem" },
    },
    react = REACT,
    prep = join({
      { "Water Shield", "Lightning Shield" }, { "Windfury Weapon", "Rockbiter Weapon" }, { "Flametongue Weapon" }, { "Windfury Totem" },
      { "Mana Spring Totem", "Healing Stream Totem" },
    }, TRAVEL),
  },
  supplies = SUPPLIES,
  milestones = join(MILESTONES, {
    { level = 16, text = "Weapon first, then Strength", hint = "A slow two-handed weapon matters most. Then Strength: it gives twice the attack power of Intellect." },
    { level = 25, text = "Stormstrike talent", hint = "Your best strike from here on. Put it on an easy key." },
    { level = 30, text = "Windfury Weapon", hint = "It replaces Rockbiter on your weapon: now and then two extra swings." },
    { level = 32, text = "Windfury Totem", hint = "Your Air totem from here on, also alone: it works together with your weapon." },
    { level = 35, text = "Rage of the Storm", hint = "A strong two-handed weapon from your class quest The Tempest's Weapons. It needs a group for Razorfen Kraul." },
    { level = 43, text = "Maelstrom Weapon talent", hint = "Your swings charge it. At 5 your strongest Lightning Bolt is free and instant: cast it at once." },
    { level = 46, text = "Water Shield talent", hint = "It replaces Lightning Shield: free, and it gives mana back." },
  }),
  builds = {
    { name = "Icy Veins: Enhancement leveling",
      link = ICY .. "shaman-talent-calculator#tc-hhhhhkkkiiopppisllrrvvtzzzzzAAAuuwDDG00000222556rrr~71309-de92effd" },
    { name = "Icy Veins: level 60, alone and dungeons",
      link = ICY .. "shaman-talent-calculator#tc-hhhhhiiiiikkknoslrrlrrrvvuutwwwwwxzzzzzAAA000002225~71309-de92effd" },
    { name = "Icy Veins: level 60, raids",
      link = ICY .. "shaman-talent-calculator#tc-iiiiihhhhhkkkonrrrrrsllvvuutwwwwwx11111222555633388~71309-de92effd" },
    { name = "Warcraft Tavern: leveling, more damage and more drinking",
      link = "https://www.warcrafttavern.com/forever/tools/talent-calculator/shaman#?t=B1111155522a8882effddiihhdmddmmpA22222444BmmgA7787C22222" },
  },
})

---------------------------------------------------------------------------
-- Elemental: bolts from far away. Since 7 December the talent Call of Thunder halves their cost.
---------------------------------------------------------------------------

local function packMagma(s) return canMagma(s) and s:enemies() >= 3 end

ns.RegisterProfile({
  class = "SHAMAN", spec = "Elemental", role = "damage",
  freeDamage = "your melee swings",
  mana = { low = 25, medium = 50 },   -- for Chain Lightning, below
  sources = join({
    source("Icy Veins", "leveling", "2026-11-20", ICY .. "elemental-shaman-leveling"),
    source("Icy Veins", "rotation", "2026-11-07", ICY .. "elemental-shaman-ranged-dps-pve-rotation-cooldowns-abilities"),
    source("Warcraft Tavern", "rotation", nil, "https://www.warcrafttavern.com/forever/guides/elemental-shaman/"),
    source("wowfdb", "rotation", "2026-12-29", WOWFDB .. "elemental/rotation/"),
  }, SOURCES),
  spells = Kit.spells(SPELLS, {
    ["Lightning Mastery"] = { buff = 15 },
  }),

  opener = join(SHIELD_FIRST, totemsFirst(false), {
    { spell = "Lightning Bolt", why = "Start from as far away as you can: it takes damage while it walks to you." },
  }),
  priority = join({
    SHIELD_AGAIN,
    magmaTotem(packMagma),
    SEARING,
    STONECLAW,
    { spell = "Lightning Mastery", enemies = 2, when = function(s) return s:known("Chain Lightning") end,
      why = "Several enemies: for 15 seconds Chain Lightning is ready again at once." },
    -- above half your mana (ConquestCapped alone, see EARLY), and in Lightning Mastery, whose 15 seconds are for this. Maxroll: always
    { spell = "Chain Lightning", enemies = 2, mana = "medium",
      when = function(s) return s.manaLevel == "high" or (s:buffLeft("Lightning Mastery") or 0) > 0 end, why = "It jumps from one enemy to the next." },
    -- it bursts 10 yards around the totem, which stands where you stand: from far away it hits nothing
    { spell = "Fire Nova", enemies = 3, mana = "medium", when = function(s) return s:totemUp("fire") and s.inMelee ~= false end,
      why = "Three or more: it hits everything around your Fire totem." },
  }, EARLY, {
    { spell = "Flame Shock", mana = "medium", when = function(s) return not s:debuffUp("Flame Shock") and lives(s, 12) end,
      why = "It keeps burning while you cast. Again only when it has run out." },
    -- one enemy: more bolts, not Chain Lightning, which costs more than twice as much for about half as much damage again
    { spell = "Lightning Mastery", when = function(s) return lives(s, 15) end, why = "Faster bolts for 15 seconds. Use it often: it is back in 2 minutes." },
    { spell = "Chain Lightning", when = function(s) return s:lit("Chain Lightning") == true end, why = "It lights up: this one is free." },
    { spell = "Lightning Bolt", mana = "medium",
      -- before 30, when a bolt costs double, the last seconds of an enemy are for your weapon
      when = function(s) return s.inGroup or s.level >= 30 or s.level >= 10 and (s.manaLevel == "high" or lives(s, 4)) end,
      why = "Your main spell: keep casting it." },
  }),
  filler = {
    -- No guide says what a caster in a group does on low mana. Not swings: that sends him into the pack.
    { spell = "Lightning Bolt", when = function(s) return s.inGroup end, why = "Mana low: only this one, from where you stand." },
    { label = "Wait", when = function(s) return s.inGroup end, stay = true, why = "Too little mana for a bolt. Stay here: it comes back while you do not cast." },
    { label = "Melee", why = "Swings cost nothing, and your mana comes back." },
  },
  support = HEAL_FRIEND,
  choices = choices(false, packMagma),
  checklist = CHECKLIST,

  advice = {
    low = function(s) return s.inGroup and "Mana low: only Lightning Bolt now. Drink after the fight." or Kit.lowMana(s) end,
    medium = function(s)
      return s:known("Flame Shock") and "Mana half: Flame Shock and Lightning Bolt, nothing else on one enemy." or "Mana half: let your weapon do the work."
    end,
  },
  tips = {
    noNova,
    function(f, s)
      if s:known("Flame Shock") and f.duration > 20 and n(f, "Flame Shock") == 0 and n(f, "Chain Lightning") < 2 then
        return "Cast Flame Shock early in a long fight: it burns while you cast your bolts."
      end
    end,
    function(f)
      if n(f, "Flame Shock") >= 3 and n(f, "Flame Shock") > f.duration / 12 + f.targets then
        return "Flame Shock came too early. Wait until the burn has run out, then cast it again."
      end
    end,
    function(f, s)
      if f.duration > 45 and n(f, "Lightning Mastery") == 0 and s:known("Lightning Mastery") and s:sinceCast("Lightning Mastery") > 140 then   -- there for 20 seconds, not just now
        return "Lightning Mastery was ready. It is back every 2 minutes, so use it often."
      end
    end,
    function(f, s)
      if s.level < 30 and solo(s) and n(f, "Lightning Bolt") >= 5 and Kit.wentLow(f, 25) then
        return "You ran dry. Let your weapon finish an enemy that is nearly dead."
      end
    end,
  },

  macros = join({ OLD_PULL, burst("Lightning Mastery") }, MACROS),
  -- Not the whole fight: Flame Shock reaches less far than the bolt, and the key would stand still on it.
  -- Alone before level 10 the weapon does the work after the pull, as in `priority`: then the key only swings.
  smart = function(s)
    return { attack = true, pull = true, combat = (s.level >= 10 or s.inGroup) and "Lightning Bolt" or nil }
  end,
  bars = {
    fight = {
      { "Lightning Bolt" }, { "Flame Shock" }, { "Chain Lightning" }, { "Fire Nova" }, { "Searing Totem" }, { "Magma Totem" },
      { "macro:CC Burst", "Lightning Mastery" }, { "Earth Shock" }, { "Frost Shock" }, { "racial:fight" }, { "Stoneskin Totem" }, { "item:manapotion" },
    },
    react = REACT,
    prep = join({
      { "Water Shield", "Lightning Shield" }, { "Flametongue Weapon", "Rockbiter Weapon" }, { "Strength of Earth Totem" }, { "Windfury Totem" },
      { "Mana Spring Totem", "Healing Stream Totem" },
    }, TRAVEL),
  },
  supplies = SUPPLIES,
  milestones = join(MILESTONES, {
    { level = 25, text = "Earthbound talent", hint = "Earthbind Totem now holds enemies near it in place for 5 seconds: time to step back and cast." },
    { level = 30, text = "Call of Thunder talent", hint = "Lightning Bolt costs half from now on. This is where the spec gets good." },
    { level = 32, text = "Chain Lightning", hint = "For two or more enemies that stand together. On one enemy Lightning Bolt is cheaper." },
    { level = 35, text = "Lightning's Grasp", hint = "A weapon for casters from your class quest The Tempest's Weapons. It needs a group for Razorfen Kraul." },
    { level = 40, text = "Lightning Mastery talent", hint = "Faster bolts for 15 seconds, every 2 minutes. Use it often." },
    { level = 51, text = "Water Shield talent", hint = "It replaces Lightning Shield: free, and it gives mana back." },
  }),
  builds = {
    { name = "Icy Veins: Elemental leveling",
      link = ICY .. "shaman-talent-calculator#tc-111114445565000a8899cddd9eeeeefzzzzzAAADDGhhhhh00ii~70755-d1899b7d" },
    -- Icy Veins' points. The order in its own link cannot be followed: it takes talents before their row is open.
    { name = "Icy Veins: level 60, raids", points = {
      { 10, 14, "Concussion" }, { 15, 17, "Elemental Alacrity" }, { 18, 21, "Convection" }, { 22, 24, "Call of Flame" }, { 25, 25, "Elemental Focus" },
      { 26, 27, "Trial by Fire" }, { 28, 29, "Eye of the Storm" }, { 30, 30, "Call of Thunder" }, { 31, 33, "Lightning Overload" },
      { 34, 34, "Eye of the Storm" }, { 35, 39, "Elemental Fury" }, { 40, 40, "Lightning Mastery" }, { 41, 44, "Thundering Strikes" },
      { 45, 49, "Tidal Focus" }, { 50, 52, "Mindfulness" }, { 53, 54, "Totemic Focus" }, { 55, 55, "Water Shield" }, { 56, 56, "Thundering Strikes" },
      { 57, 57, "Convection" }, { 58, 60, "Ancestral Knowledge" },
    } },
    { name = "Warcraft Tavern: level 60",
      link = "https://www.warcrafttavern.com/forever/tools/talent-calculator/shaman#?t=A222226667787111ccfddhiiigmmmmmpC2222244466aAgB11111A11d" },
  },
})

---------------------------------------------------------------------------
-- Restoration: for groups. Nobody's health can be read, so in a group it keeps your cooldowns and mana in
-- view and says the healing order. Alone it is a careful caster who swings to save mana.
---------------------------------------------------------------------------

-- The healing order, with only what you know.
local function healOrder(s)
  if s:known("Chain Heal") then
    return "Click who is hurt. One: Healing Wave. Several: Chain Heal" .. (s:known("Riptide") and ", first on the one with Riptide." or ".")
  end
  if s:known("Lesser Healing Wave") then return "Click who is hurt: Healing Wave. Nearly dead: Lesser Healing Wave, it is faster." end
  return "Click the player who is hurt and cast Healing Wave."
end

-- In `priority` and in `support`: a healer fights with a friend targeted, and then only `support` is looked at.
-- The guides: at about 80%, or some of it is wasted. Not in the first seconds: a short fight does not need it.
local MANA_TIDE = { spell = "Mana Tide Totem",
  when = function(s)
    if not s.inGroup or not s.inCombat or s.fightTime < 10 then return false end
    if s.manaPct then return s.manaPct <= 80 end
    return s.manaLevel ~= "high"
  end, why = "Mana back for the whole group. Do not wait until you are empty." }
local SPRING_AGAIN = { spell = "Mana Spring Totem", mana = "medium",
  when = function(s) return s.inGroup and s.inCombat and not s:totemUp("water") and s:sinceCast("Mana Tide Totem") < 60 end,
  why = "Mana Tide Totem is gone: put this one back." }

ns.RegisterProfile({
  class = "SHAMAN", spec = "Restoration", role = "heal",
  freeDamage = "your melee swings",
  mana = { low = 30, medium = 60 },
  sources = join({
    source("Icy Veins", "leveling", "2026-11-16", ICY .. "restoration-shaman-leveling"),
    source("Icy Veins", "rotation", "2026-11-04", ICY .. "restoration-shaman-healer-pve-rotation-cooldowns-abilities"),
    source("Icy Veins", "guide", "2026-12-28", ICY .. "restoration-shaman-healer-pve-guide"),
    source("Warcraft Tavern", "rotation", nil, "https://www.warcrafttavern.com/forever/guides/restoration-shaman/"),
  }, SOURCES),
  spells = Kit.spells(SPELLS, {
    ["Healing Wave"] = { self = true, core = true },
    ["Riptide"] = { self = true, hot = 15 },
    ["Chain Heal"] = { self = true },
    ["Nature's Swiftness"] = { self = true },
    ["Mana Tide Totem"] = { totem = "water", lasts = 12 },
  }),

  opener = join(SHIELD_FIRST, totemsFirst(false), {
    { spell = "Lightning Bolt", when = solo, why = "Start from as far away as you can: it takes damage while it walks to you." },
  }),
  priority = join({
    SHIELD_AGAIN,
    MANA_TIDE,
    { spell = "Riptide", mana = "medium", when = function(s) return s.inGroup end, why = "Every 8 seconds, on the player who is hit the most: usually the tank." },
    SPRING_AGAIN,
    STONECLAW,
    SEARING,
    { spell = "Chain Lightning", enemies = 2, mana = "high", when = solo, why = "It jumps from one enemy to the next." },
    { spell = "Fire Nova", enemies = 3, mana = "high", when = function(s) return solo(s) and s:totemUp("fire") end,
      why = "Three or more: it hits everything around your Fire totem." },
    { spell = "Flame Shock", mana = "medium", when = function(s) return solo(s) and not s:debuffUp("Flame Shock") and lives(s, 12) end,
      why = "It keeps burning while you swing." },
    { spell = "Lightning Bolt", minLevel = 10, mana = "medium",
      when = function(s) return solo(s) and s:castsOnTarget("Lightning Bolt") < 3 end, why = "A few bolts, then let your weapon finish it." },
  }, EARLY),
  filler = {
    { label = "Heal", icon = "Interface\\Icons\\Spell_Nature_MagicImmunity", when = function(s) return s.inGroup end, why = healOrder },
    { label = "Melee", why = "Your swings cost nothing. Save your mana for a heal." },
  },
  support = {
    SHIELD_AGAIN,
    MANA_TIDE,
    { spell = "Riptide", when = function(s) return s.inCombat and s:hotLeft("Riptide") < 2 end, why = "It heals him for 15 seconds, and makes Chain Heal on him stronger." },
    SPRING_AGAIN,
    { spell = "Healing Wave", when = mayNeedHeal,
      why = function(s)
        return "When he is hurt: your main heal." .. (s:known("Chain Heal") and s.inGroup and " Several hurt: Chain Heal." or "")
          .. (s:known("Lesser Healing Wave") and " Nearly dead: Lesser Healing Wave." or "")
      end },
  },
  choices = choices(false),
  checklist = CHECKLIST,

  advice = {
    low = function(s) return s.inGroup and "Mana low: only heal who really needs it, with a lower rank." or "Mana low: only swings. Drink after the fight." end,
    medium = function(s) return s.inGroup and "Mana half: a lower rank of Healing Wave for a small wound." or "Mana half: swing, and keep the rest for a heal." end,
  },
  tips = {
    function(f, s)
      if s.inGroup and s:known("Riptide") and f.duration > 20 and n(f, "Riptide") < f.duration / 16 then
        return "Press Riptide more often: it is ready every 8 seconds. Put it on whoever is hit the most."
      end
    end,
    function(f, s)
      if s.inGroup and s:known("Mana Tide Totem") and (f.endPct or 100) < 30 and n(f, "Mana Tide Totem") == 0 and s:cooldownLeft("Mana Tide Totem") == 0 then
        return "You ran low. Drop Mana Tide Totem when about a fifth of your mana is gone."
      end
    end,
    function(f, s)
      if s.inGroup and n(f, "Lesser Healing Wave") > n(f, "Healing Wave") and (f.endPct or 100) < 40 then
        return "Lesser Healing Wave costs more mana for the same healing. Keep it for danger."
      end
    end,
    function(f, s)
      if solo(s) and n(f, "Lightning Bolt") > 3 * f.targets and (f.endPct or 100) < 30 then   -- the ring asks for three on each
        return ("%d bolts left you without mana. Alone, swing more and keep mana for a heal."):format(n(f, "Lightning Bolt"))
      end
    end,
  },

  macros = join({ OLD_PULL,
    -- the tooltip shows Nature's Swiftness, so the button shows the one cooldown that matters
    { name = "CC Swift Heal", about = "An instant big heal on the player you target. Your emergency button.",
      body = function(s)
        if not (s:known("Nature's Swiftness") and s:known("Healing Wave")) then return nil end
        return "#showtooltip " .. s.spells["Nature's Swiftness"].name .. "\n" .. castLine(s, "Nature's Swiftness") .. "\n" .. castLine(s, "Healing Wave")
      end },
  }, MACROS),
  -- only the pull: a healer's fight is no fixed list, and alone no spell is right on every press
  smart = { attack = true, pull = true },
  bars = {
    fight = {
      -- Earth Shock itself: alone before 10 it is an attack, and the macro casts its weakest rank
      { "Healing Wave" }, { "Riptide" }, { "Chain Heal", "Earth Shock" }, { "Lesser Healing Wave" }, { "macro:CC Swift Heal", "Nature's Swiftness" }, { "Mana Tide Totem" },
      { "macro:CC Interrupt", "Earth Shock" }, { "Lightning Bolt" }, { "Flame Shock" }, { "Chain Lightning" }, { "Fire Nova" }, { "racial:fight" },
    },
    react = {
      { "Mana Spring Totem", "Healing Stream Totem" }, { "Searing Totem" }, { "Grounding Totem" }, { "Tremor Totem" }, { "Stoneclaw Totem" }, { "Earthbind Totem" },
      { "book:Purge" }, { "book:Cure Poison" }, { "book:Cure Disease" }, { "racial:react" }, { "item:healingpotion" }, { "item:manapotion" },
    },
    prep = join({
      { "Water Shield", "Lightning Shield" }, { "Flametongue Weapon", "Rockbiter Weapon" }, { "Strength of Earth Totem" }, { "Stoneskin Totem" }, { "Windfury Totem" },
    }, TRAVEL),
  },
  supplies = SUPPLIES,
  milestones = join(MILESTONES, {
    { level = 20, text = "Water Shield talent", hint = "It replaces Lightning Shield: free, and it gives mana back. Keep it up in fights too." },
    { level = 25, text = "Mana Tide Totem talent", hint = "Mana for the whole group. Drop it when about a fifth of your mana is gone." },
    { level = 30, text = "Nature's Swiftness talent", hint = "Your next heal is instant: for the player who is about to die." },
    { level = 35, text = "Tidebringer's Claw", hint = "A weapon for healers from your class quest The Tempest's Weapons. It needs a group for Razorfen Kraul." },
    { level = 40, text = "Riptide and Chain Heal", hint = "Riptide every 8 seconds. Several players hurt: Chain Heal, first on the one with Riptide." },
  }),
  builds = {
    { name = "Icy Veins: Restoration, leveling and level 60",
      link = ICY .. "shaman-talent-calculator#tc-zzzzzAAAyyGyyyFJHHHHLKKKHMMMMMNFFEEEhhhhhIIIIIiiiii~70755-d1899b7d" },
  },
})
