-- Priest profiles for WoW Forever: Discipline (default), Holy and Shadow, up to the patch of 23 December 2026.
-- Ids, levels and cooldowns come from Data/Spells.lua; the pages behind the advice are in `sources`.
--
-- The route three sites give to somebody who levels alone (Maxroll, Method, Icy Veins): shield, a few cheap
-- spells and the wand up to 39, then Shadow at 40, when Shadowform halves the price of every Shadow spell.
-- So below 40 the three specs play nearly the same round.
local _, ns = ...

local Kit = ns.Kit
local n, tough = Kit.count, Kit.tough

local SHIELD, PAIN, DEATH, PLAGUE = "Power Word: Shield", "Shadow Word: Pain", "Shadow Word: Death", "Devouring Plague"

local PRIEST_SPELLS = {
  -- `core` on Smite and Shadow Word: Death: TIPS has its own, fairer word about too many of them.
  ["Smite"]              = { harm = true, core = true },
  -- A function: the client's text is only read in English.
  [PAIN]                 = { harm = true, debuff = function(s) return 18 + 3 * (s:talent("Improved Shadow Word: Pain") or 0) end, core = true },
  -- 8 seconds in Data/Spells.lua; the Shadow builds take it down to 6.
  ["Mind Blast"]         = { harm = true, core = true, cdTime = function(s) return 8 - 0.5 * (s:talent("Improved Mind Blast") or 0) end },
  ["Holy Fire"]          = { harm = true, debuff = 10 },
  ["Penance"]            = { harm = true, channel = 2, core = true },
  [DEATH]                = { harm = true, core = true },
  [PLAGUE]               = { harm = true, debuff = 24 },
  ["Starshards"]         = { harm = true, channel = 6 },
  ["Psychic Scream"]     = { harm = true },
  -- Not how long the shield holds: 15 seconds is Weakened Soul, which refuses a second one on the same
  -- player. A function, because the client's own text says 30 seconds and would win from a number. With the
  -- talent Renewed Hope heals end it sooner; a timer cannot be shortened, so the coach is late there and says so.
  [SHIELD]               = { hot = function() return 15 end, core = true, cdTime = function(s) return 4 - 4 * (s:talent("Soul Warding") or 0) end },
  ["Renew"]              = { hot = 15, core = true },
  -- A heal ends Shadowform by itself, so it needs no step to leave it.
  ["Lesser Heal"]        = { form = "none", core = true },
  ["Heal"]               = { form = "none", core = true },
  ["Greater Heal"]       = { form = "none", core = true },
  ["Flash Heal"]         = { form = "none" },
  ["Prayer of Healing"]  = { form = "none" },
  ["Inner Focus"]        = { self = true, offGcd = true },
  ["Fade"]               = { self = true },
  ["Power Word: Fortitude"] = { buff = 3600 },
  ["Prayer of Fortitude"]   = { buff = 3600 },
  ["Divine Spirit"]      = { buff = 3600 },
  ["Prayer of Spirit"]   = { buff = 3600 },
  ["Inner Fire"]         = { buff = 600 },
  ["Touch of Weakness"]  = { buff = 600 },
  ["Shadowguard"]        = { buff = 600 },
  ["Shoot"]              = { ids = { 5019 }, core = true, auto = true },
}

---------------------------------------------------------------------------
-- What the specs share
---------------------------------------------------------------------------

-- A healer in a group keeps his mana for the others.
local function healing(s) return s.inGroup and s.role == "heal" end
local function hard(s) return not s.inGroup and s.target ~= nil and s.target.elite == true end
local function has(s, talent) return (s:talent(talent) or 0) > 0 end
local function soulWarding(s) return has(s, "Soul Warding") end

local function canShield(s)
  -- Since 15 December Soul Warding takes 60% off the price: then a shield is right on any mana.
  return s:hotLeft(SHIELD) == 0 and (s.manaLevel ~= "low" or soulWarding(s))
end

-- An enemy's health is hidden, so "nearly dead" is a guess from how long your fights usually take. An enemy that
-- outlasts it by far proves the guess wrong. Never on an elite: Shadow Word: Death costs 30% of your health when it lives.
local function nearlyDead(s)
  if s.inGroup or hard(s) or not s.killTime then return false end
  local part = s:timeOnTarget() / s.killTime
  return part > 0.8 and part < 1.3
end
-- Worth a damage over time: not in the same moments in which the ring calls the enemy nearly dead.
local function fresh(s, key) return not s:debuffUp(key) and not nearlyDead(s) end

-- Icy Veins and MythicSim spend it on Mind Blast. FOCUS_BLAST has no mana line, or on low mana the free cast is lost.
local function focus(when)
  return { spell = "Inner Focus", when = function(s) return when(s) and s:known("Mind Blast") and s:ready("Mind Blast") ~= false end,
    why = "A tough fight: your next spell is free and hits hard more often." }
end
local FOCUS_BLAST = { spell = "Mind Blast", why = "This one is free, and it is your hardest hit.",
  when = function(s) return s:sinceCast("Inner Focus") < 6 and s:sinceCast("Mind Blast") > s:sinceCast("Inner Focus") end }

-- In front of everything, in every spec.
local STAY_ALIVE = {
  { spell = "Fade", when = function(s) return s.inGroup and s.tanking == true end,
    why = "It is after you: Fade sends it back to the tank for 10 seconds." },
  { spell = SHIELD,
    when = function(s)
      if not canShield(s) then return false end
      if s.inGroup then return s.tanking == true end
      return s.fightTime < 4 or hard(s) or s:enemies() >= 2 or soulWarding(s)
    end,
    why = "Shield yourself: while it holds, hits do not slow your casts." },
  { spell = DEATH, mana = "medium", when = nearlyDead,
    why = "Only if its health bar is nearly empty: this kills it. If it lives, you lose 30% of your health." },
}

local LAST_RESORT = { spell = "Psychic Scream", enemies = 3,
  when = function(s) return not s.inGroup and s.manaLevel == "low" and s.inMelee == true end,
  why = "Three on you and no mana: scare most of them off and get away. They may bring friends." }

-- Numbers only: by far the most damage for its mana (foreverchanges.pro), but no guide gives it a place in the
-- round. It needs 6 quiet seconds, so only right behind a fresh shield.
local STARSHARDS = { spell = "Starshards", mana = "medium", when = function(s) return not s.inGroup and s:hotLeft(SHIELD) > 7 end,
  why = "Your best damage for its mana. Stand still for 6 seconds while the shield holds." }

local function lists(...)
  local out = {}
  for _, list in ipairs({ ... }) do for _, entry in ipairs(list) do out[#out + 1] = entry end end
  return out
end

local OPEN_SHIELD = { spell = SHIELD, when = function(s) return not s.inGroup and canShield(s) end,
  why = "Shield yourself first: hits then do not slow your casts." }
local OPEN_PAIN = { spell = PAIN, mana = "medium", why = "Costs little and keeps hurting it while you do something else." }
local OPEN_WAND = { spell = "Shoot", when = function(s) return s.hasWand end, why = "Little mana: start with your wand, from far away." }
local OPEN_SMITE = { spell = "Smite", why = "Start from as far away as you can: you get more casts in." }

local BIG_HEAL = { "Greater Heal", "Heal", "Lesser Heal" }
local function bestHeal(s) for _, key in ipairs(BIG_HEAL) do if s:known(key) then return key end end end

local function healSteps()
  local out = {}
  for i, key in ipairs(BIG_HEAL) do
    out[i] = { spell = key, when = function(s) return s.inCombat end,
      why = function(s)
        if bestHeal(s) ~= key then return "Little mana left: this one is cheap." end
        local flash = s.manaLevel ~= "low" and s:known("Flash Heal")
        return "Your normal heal." .. (flash and " In an emergency Flash Heal is faster, but it costs a lot." or " Stop casting if they no longer need it.")
      end }
  end
  return out
end

local function shieldAgain(s) return "The same player can have the next one after 15 seconds" .. (has(s, "Renewed Hope") and ", or sooner when you heal them." or ".") end
local SUPPORT_SHIELD = { spell = SHIELD, when = function(s) return s.inCombat and canShield(s) end,
  why = function(s) return "It takes the next hits for them. " .. shieldAgain(s) end }
local SUPPORT_FOCUS = { spell = "Inner Focus", when = function(s) return s.inCombat and s.manaLevel ~= "high" end,
  why = "Your next spell is free: follow it with your biggest heal." }

local function armor()
  return { id = "innerfire", name = "Inner Fire", of = { "Inner Fire" },
    pick = function() return "Inner Fire", "More armor. It is gone after 10 minutes or 20 hits." end,
    rows = { { "Inner Fire", "Always, from level 12: more armor. Look again after a hard fight: 20 hits use it up." } } }
end

-- Two spells give the same: one to a single player, one to the whole group. Only explained here, and asked for by
-- the checklist: a family asks for "yours" while another Priest already gave you the group's version.
local function longBuff(id, name, single, group, why, always, forGroup, wants)
  return { id = id, name = name, kind = "info", of = { single, group },
    pick = function() return single, why end,
    rows = { { single, always }, { group, forGroup } },
    friend = function(_, who)
      if who.taken[group] or who.taken[single] or wants and not wants(who) then return nil end
      return single, why
    end }
end

local CHECKLIST = {
  { buff = { "Power Word: Fortitude", "Prayer of Fortitude" }, needs = "Power Word: Fortitude", fix = "Power Word: Fortitude", label = "No Fortitude",
    hint = "More health for an hour." },
  { buff = { "Divine Spirit", "Prayer of Spirit" }, needs = "Divine Spirit", fix = "Divine Spirit", label = "No Divine Spirit", hint = "Mana comes back faster, for an hour." },
  Kit.wandTip(),
}

local function hasMana(who) return who.class ~= "WARRIOR" and who.class ~= "ROGUE" end

-- The heals are no family of which one can be on. It is a page to read: which heal, when.
local HEAL_ROWS = {
  ["Penance"] = "First, whenever it is ready: a lot of health for little mana. Also on yourself.",
  ["Prayer of Mending"] = "On the tank, whenever it is ready: it heals at the next hit and jumps on to the next player.",
  [SHIELD] = function(s) return "Just before somebody gets hit. " .. shieldAgain(s) end,
  ["Greater Heal"] = "Your normal big heal from level 40.",
  ["Heal"] = "Your normal heal from level 16 to 39. It is slow, so start it early.",
  ["Lesser Heal"] = "Your normal heal up to level 15. Later for small wounds: it stays cheap.",
  ["Flash Heal"] = "Only in an emergency: fast, but it costs the most mana.",
  -- Method's advice of 16 December; Maxroll puts it on the tank before the pull.
  ["Renew"] = "For small damage that keeps coming, or while you walk. Not before a pull: it can draw the enemy to you.",
  ["Prayer of Healing"] = "When most of your group is hurt. Inner Focus first makes it free.",
  ["Power Infusion"] = "In a hard fight, on a Mage, a Warlock or another caster: you both get stronger for 15 seconds.",
}
local function heals(...)
  local order, rows = { ... }, {}
  for i, key in ipairs(order) do rows[i] = { key, HEAL_ROWS[key] } end
  return { id = "heal", name = "Heal", kind = "info", of = order,
    pick = function(s)
      for _, key in ipairs(order) do if s:known(key) then return key, ns.Engine.text(HEAL_ROWS[key], s) end end
    end,
    rows = rows,
    note = "The coach cannot see who is hurt: watch the health bars. A heal you stop before it is done costs nothing." }
end

local function choices(...)
  return lists({
    longBuff("fortitude", "Fortitude", "Power Word: Fortitude", "Prayer of Fortitude", "More health for an hour.",
      "Always, on yourself and on everybody in your group.", "From level 48: your whole group at once. If your trainer does not teach it, a book from the auction house does."),
    armor(),
    longBuff("spirit", "Divine Spirit", "Divine Spirit", "Prayer of Spirit", "Mana comes back faster, for an hour.",
      "Always, from level 30: on yourself and on everybody who has mana.", "At level 60: your whole group at once. It uses up a candle.", hasMana),
    -- Not one of the two: your race decides which one you can have.
    { id = "ward", name = "race spell", of = { "Touch of Weakness", "Shadowguard" },
      pick = function(s) return s:known("Touch of Weakness") and "Touch of Weakness" or "Shadowguard", "Cheap damage to whoever hits you. Put it on before a fight." end,
      rows = { { "Touch of Weakness", "Undead: before a fight. The next enemy that hits you is hurt and hits softer." },
        { "Shadowguard", "Troll: before a fight. It hurts the next three that hit you." } } },
  }, { ... })
end

-- For the two healers.
local function healerAdvice()
  return {
    low = function(s)
      if healing(s) then return "Mana low: heal only who is badly hurt" .. (s.hasWand and ", and use your wand in between." or ".") end
      return "Mana low: " .. Kit.wandOrMelee(s) .. " until it dies, then drink."
    end,
    medium = function(s)
      if healing(s) then return "Mana half: keep it for healing." end
      local main = s:have({ PAIN, "Mind Blast", "Penance" })
      return (main and (main .. ", then ") or "Then ") .. Kit.wandOrMelee(s) .. "." .. (s.hasWand and " Skip Smite." or "")
    end,
  }
end

local HEALS = { "Lesser Heal", "Heal", "Greater Heal", "Flash Heal", "Renew", "Penance" }

local TIPS = {
  -- Only where the ring asks for the wand early: not from a healer, and not in Shadowform, which goes on with Mind Flay.
  wand = function(f, s)
    if s.hasWand and not healing(s) and not s:known("Shadowform") and n(f, "Shoot") == 0 and f.duration > (s.level >= 20 and 14 or 8) and (f.endPct or 100) < 60 then
      return "Finish enemies with your wand: it costs nothing and your mana comes back while you shoot."
    end
  end,
  smite = function(f, s)
    if s.hasWand and s.level < 40 and n(f, "Smite") >= 3 and (f.endPct or 100) < 45 then
      return ("Smite ×%d cost %d mana. One or two per fight, then your wand."):format(n(f, "Smite"), f.spentBy["Smite"] or 0)
    end
  end,
  shield = function(f, s)
    -- The fight only counts casts of its last 3 seconds before the start; a shield and a slow pull take longer.
    local before = s:sinceCast(SHIELD) < f.duration + 15
    if s:known(SHIELD) and not before and not s.inGroup and n(f, SHIELD) == 0 and f.duration > 10 and n(f, "Mind Blast") + n(f, "Smite") >= 2 then
      return "Shield yourself before you pull: while it holds, hits do not slow your casts."
    end
  end,
  shields = function(f, s)
    if s:talent("Soul Warding") == 0 and not s.inGroup and n(f, SHIELD) >= 2 and f.duration < 20 and not f.elite then
      return "Two shields in a short fight cost a lot of mana. One at the start is enough on a normal enemy."
    end
  end,
  flash = function(f, s)
    if n(f, "Flash Heal") >= 2 and (f.endPct or 100) < 45 then
      local other = s:have({ "Penance" }) or bestHeal(s)
      return "Flash Heal costs the most mana of all your heals." .. (other and (" Use " .. other .. " when you have the time.") or "")
    end
  end,
  death = function(f)
    if n(f, DEATH) >= 2 and f.targets == 1 and not f.elite then
      return "Shadow Word: Death twice on one enemy: the first did not kill it and cost you 30% of your health. Keep it for the last blow."
    end
  end,
  mending = function(f, s)
    if s:known("Prayer of Mending") and s.inGroup and f.duration > 15 and n(f, "Prayer of Mending") == 0 then
      return "Keep Prayer of Mending on the tank, every 10 seconds: it is your cheapest healing."
    end
  end,
  mix = function(f, s)
    if has(s, "Litany of Light") and n(f, "Greater Heal") >= 4 and n(f, "Renew") + n(f, "Prayer of Mending") + n(f, "Flash Heal") == 0 then
      return "Do not cast the same heal twice in a row: another one in between gives you some mana back."
    end
  end,
}

local MACRO = {
  -- Retired: it was a /castsequence that changed with the plan, and stood still on Mind Blast's cooldown. The spells'
  -- own buttons and the smart key cover the pull. keepOnly gives a copy the player still has one fixed meaning.
  pull = { name = "CC Pull", keepOnly = true, about = "Casts Shadow Word: Pain on your target (Smite before you learn it).",
    body = function(s)
      local key = s:known(PAIN) and PAIN or s:known("Smite") and "Smite"
      return key and "#showtooltip\n/cast " .. s.spells[key].name or nil
    end },
  shield = { name = "CC Shield", about = "Shields you without dropping your target.",
    body = function(s) return s:known(SHIELD) and "#showtooltip\n/cast [@player] " .. s.spells[SHIELD].name or nil end },
  -- Penance hurts an enemy and heals a friend: with an enemy targeted its own button never heals you.
  healMe = { name = "CC Heal Me", about = "Heals you with Penance without dropping your target.",
    body = function(s) return s:known("Penance") and "#showtooltip\n/cast [@player] " .. s.spells["Penance"].name or nil end },
}

-- Off the smart key: the shield goes on you, Holy Fire is only for an enemy far away, Starshards needs the shield
-- the key does not cast, and the rest is right only sometimes.
local function smart()
  return { skip = { [SHIELD] = true, ["Holy Fire"] = true, [DEATH] = true, ["Fade"] = true, ["Psychic Scream"] = true, ["Inner Focus"] = true,
    ["Starshards"] = true } }
end

local RACE_FIGHT = { "Starshards", "book:Hex of Weakness", "book:Chastise", "book:Feedback" }
local RACE_REACT = { "book:Desperate Prayer", "book:Divine Grace", "book:Contingency Plan", "book:Confounding Flash", "book:Dark Sacrifice", "book:Elune's Grace" }
local WAND = { "macro:CC Wand", "Shoot" }

local PREP = {
  { "Power Word: Fortitude" }, { "Inner Fire" }, { "Divine Spirit" }, { "book:Fear Ward" }, { "book:Shadow Protection" },
  { "book:Abolish Disease", "book:Cure Disease" }, { "book:Resurrection" }, { "Touch of Weakness", "Shadowguard" }, { "Prayer of Fortitude" },
  { "racial:prep" }, { "macro:CC Rest", "item:bandage" }, { "item:hearth" },
}

-- Rank 1 of Prayer of Fortitude wants another candle, whose number no Forever source confirms: so only at 60.
local SUPPLIES = { { item = 17029, name = "Sacred Candle", needs = "Prayer of Spirit", low = 5 } }

local function milestones(own)
  return lists({
    { level = 1, text = "Get a wand", icon = "Interface\\Icons\\INV_Wand_01", done = function(s) return s.hasWand end,
      hint = "Your free damage. Ask an enchanter, the auction house or a wand seller in a city: the Novice's Practice Wand works from level 1." },
    { level = 4, text = "Your first Priest quest", hint = "Your first trainer starts it. Cast Lesser Heal, then Power Word: Fortitude on the wounded guard. You get a robe." },
    { level = 10, text = "Your race's Priest quest", hint = "Your class trainer starts it. It is only talking, and you get a spell that only your race has. At 20 there is a second one." },
    { level = 13, text = "A better wand", icon = "Interface\\Icons\\INV_Wand_01", hint = "The Greater Magic Wand (level 13) does about half more damage. An enchanter makes it; look in the auction house too." },
    { level = 14, text = "Psychic Scream", icon = "Interface\\Icons\\Spell_Shadow_PsychicScream",
      hint = "Your panic button: enemies near you run away for 8 seconds. They can bring others, so only in an emergency." },
    { level = 20, text = "Second quest for your race", hint = "Your class trainer has the second spell of your race. Train too: this level brings many new spells." },
    { level = 24, text = "A much better wand", icon = "Interface\\Icons\\INV_Wand_01",
      hint = "The Gravestone Scepter, from the quest Blackfathom Villainy in the dungeon Blackfathom Deeps. It lasts you until about level 37." },
    { level = 32, text = "Shadow Word: Death", hint = "Only for the last blow: if the enemy lives, you lose 30% of your health." },
    -- foreverchanges.pro has no trainer price for it, and one article (29 November) names the book; Warcraft Tavern's older list says trainer.
    { level = 48, text = "Fortitude for the whole group", hint = "If your trainer does not teach it, a book does: look in the auction house." },
    { level = 50, text = "Priest quest in Azshara", hint = "Cenarion Aid leads you to Ogtinc in Azshara. It ends in the Sunken Temple, with a Shadow wand or a trinket." },
  }, own)
end

local function wandFiller(why)
  return Kit.wandFiller("Smite", function(s) return healing(s) and "Free damage while nobody needs you. Watch their health bars." or why end)
end

-- Dates: the pages were read again for the patch of 23 December, which changed nothing for the Priest.
local READ = "2026-12-27"
local IV, WT = "https://www.icy-veins.com/wow-forever/", "https://www.warcrafttavern.com/forever/guides/"
local function mythicsim(what, updated)
  return { site = "MythicSim", for_ = what, read = "2026-12-30", updated = updated, url = "https://github.com/sage3648/mythicsim-forever-engine/tree/main/presets/priest" }
end
local function sources(own)
  return lists(own, {
    { site = "Maxroll", for_ = "leveling", read = READ, updated = "2026-12-09", url = "https://maxroll.gg/wow-forever/class-guides/priest-leveling-guide" },
    { site = "Method", for_ = "leveling", read = READ, updated = "2026-12-05", url = "https://www.method.gg/wow-forever/wow-forever-priest-leveling-guide-and-talents" },
    { site = "Warcraft Tavern", for_ = "leveling", read = READ, url = WT .. "priest-leveling/" },
    { site = "foreverchanges.pro", for_ = "spells, talents and patch notes", read = READ, updated = "2026-12-23", url = "https://foreverchanges.pro/spellbook/priest" },
  })
end
local CALCULATOR = IV .. "priest-talent-calculator#tc-"

---------------------------------------------------------------------------
-- Discipline and Holy: the same round alone, other heals in a group
--   1-3   Smite, then your weapon             4-9    Smite, Shadow Word: Pain, wand
--   6+    Power Word: Shield before the pull  10-19  Mind Blast, Shadow Word: Pain, wand
--   20+   Holy Fire from far away on full mana, then the same (Penance once you have it)
---------------------------------------------------------------------------
local function healerPriority(...)
  return lists(STAY_ALIVE, {
    -- One source (MythicSim's list for Smite damage) keeps the burn of Holy Fire up; only behind a shield.
    { spell = "Holy Fire", mana = "high", minLevel = 60, when = function(s) return hard(s) and s:debuffLeft("Holy Fire") < 3 and s:hotLeft(SHIELD) > 4 end,
      why = "A long fight, and your shield holds: a big hit that keeps burning." },
    { spell = PAIN, mana = "medium",
      when = function(s) return fresh(s, PAIN) and (not healing(s) or s.manaLevel == "high") end,
      why = "It keeps hurting the enemy while you do something else." },
    STARSHARDS,
    focus(hard), FOCUS_BLAST,
    { spell = "Mind Blast", mana = "medium",
      when = function(s) return not s.inGroup and (s:castsOnTarget("Mind Blast") == 0 or hard(s)) end,
      why = function(s) return hard(s) and "Your hardest hit: every time it is ready." or "Your hardest hit: once on every enemy." end },
    { spell = "Penance", mana = "medium", when = function(s) return not s.inGroup end,
      why = "Three hits in a row. Badly hurt? Then use it on yourself: it heals even more." },
    { spell = PLAGUE, mana = "high", when = function(s) return hard(s) and not s:debuffUp(PLAGUE) end,
      why = "A long fight: it hurts the enemy and heals you." },
  }, { ... }, {
    -- With a wand Smite is a poor buy from level 10 on. From 40 it beats most wands: one source (Maxroll).
    { spell = "Smite", mana = "high",
      when = function(s)
        if s.inGroup or not s.hasWand or s.level >= 10 and s.level < 40 then return false end
        return s:castsOnTarget("Smite") < 2 or s.level >= 40 and hard(s)
      end,
      why = "Mana to spare: two of these at most, then your wand." },
    LAST_RESORT,
  })
end

-- Holy Fire takes 3.5 seconds: Maxroll and Icy Veins use it only on an enemy that does not run at you yet.
local HEALER_OPENER = {
  OPEN_SHIELD,
  { spell = "Holy Fire", mana = "high", when = function(s) return not s.inGroup end, why = "Slow but strong: start it while the enemy is still far away." },
  { spell = PAIN, mana = "medium", when = function(s) return s.inGroup end, why = OPEN_PAIN.why },
  { spell = "Mind Blast", mana = "medium", why = "Your hardest hit: start from as far away as you can." },
  { spell = "Smite", mana = "medium", when = function(s) return not s.inGroup end, why = OPEN_SMITE.why },
  OPEN_PAIN,
  OPEN_WAND,
  OPEN_SMITE,
}

local function healFirst(filler)
  -- Not in a plan: that has no target, and the smart key would end here instead of on the wand.
  table.insert(filler, 1, { label = "Watch their health", icon = "Interface\\Icons\\Spell_Holy_FlashHeal",
    when = function(s)
      if not healing(s) or s.planned then return false end
      local t = s.target
      return not (t and t.exists and t.hostile and not t.dead) or not s.hasWand and s.manaLevel ~= "high"
    end,
    why = "Click the player who gets hurt, and the coach says which spell." })
  return filler
end

ns.RegisterProfile({
  class = "PRIEST", spec = "Discipline", default = true, role = "heal",
  freeDamage = "your wand",
  mana = { low = 30, medium = 60 },
  sources = sources({
    { site = "Method", for_ = "level 60 healing", read = READ, updated = "2026-12-16", url = "https://www.method.gg/wow-forever/class-guides/discipline-priest/rotation-and-playstyle" },
    { site = "Icy Veins", for_ = "leveling", read = READ, updated = "2026-11-16", url = IV .. "discipline-priest-leveling" },
    { site = "Icy Veins", for_ = "level 60 rotation", read = READ, updated = "2026-11-29", url = IV .. "discipline-priest-healer-pve-rotation-cooldowns-abilities" },
    { site = "Icy Veins", for_ = "level 60 talents", read = READ, updated = "2026-11-04", url = IV .. "discipline-priest-healer-pve-spec-builds-talents" },
    mythicsim("level 60 healing and Smite", "2026-12-19"),
  }),
  spells = Kit.spells(PRIEST_SPELLS, { ["Power Infusion"] = {} }),
  opener = HEALER_OPENER,
  priority = healerPriority(),
  filler = healFirst(wandFiller("Free damage, and your mana comes back while you shoot.")),
  -- Shield, Penance, then the normal heal: Method's order of 16 December, after both became stronger.
  support = lists({
    SUPPORT_SHIELD,
    { spell = "Penance", when = function(s) return s.inCombat end, why = "Your best heal: a lot of health for little mana." },
    SUPPORT_FOCUS,
  }, healSteps()),
  choices = choices(heals("Penance", "Greater Heal", "Heal", "Lesser Heal", SHIELD, "Flash Heal", "Renew", "Prayer of Healing", "Power Infusion")),
  checklist = CHECKLIST,
  advice = healerAdvice(),
  tips = { TIPS.death, TIPS.wand, TIPS.smite, TIPS.flash, TIPS.shield, TIPS.shields },
  macros = { MACRO.pull, MACRO.shield, MACRO.healMe, Kit.wandMacro() },
  smart = smart(),
  bars = {
    fight = { WAND, { PAIN }, { "Mind Blast" }, { "Smite" }, { "Penance" }, { "Holy Fire" }, { DEATH }, { PLAGUE }, RACE_FIGHT,
      { "Inner Focus" }, { "Power Infusion" }, { "racial:fight", "book:Shackle Undead" } },
    react = { { "macro:CC Shield", SHIELD }, { "macro:CC Heal Me" }, { "Flash Heal", "Lesser Heal" }, BIG_HEAL, { "Renew" }, { "Psychic Scream" }, RACE_REACT,
      { "Prayer of Healing" }, { "Fade" }, { "book:Dispel Magic" }, { "item:manapotion" }, { "item:healingpotion", "racial:react" } },
    prep = PREP,
  },
  supplies = SUPPLIES,
  milestones = milestones({
    { level = 35, text = "Soul Warding talent", hint = "Your shield now costs 60% less: put it on before every pull, also when your mana is low." },
    -- 38 is where both leveling builds below take it; the earliest a tree allows is 30.
    { level = 38, text = "Penance talent", done = function(s) return s:known("Penance") end,
      hint = "Your best heal, and good damage too. Aim it at an enemy to hurt it, at yourself or a friend to heal." },
    { level = 40, text = "Alone? Change to Shadow", hint = "Your trainer resets your talents (1 gold the first time). Shadow kills much faster from 40. Stay Discipline if you heal groups." },
    { level = 47, text = "Power Infusion talent", hint = "Cast it on a Mage, a Warlock or another caster in a hard fight: both of you get stronger for 15 seconds." },
  }),
  -- Builds without a link on their page are written in the calculator's own signs: a list of points cannot hold a
  -- talent with a colon in its name (Improved Power Word: Shield).
  builds = {
    -- Joined here for who stays Discipline: no page shows the two halves together, and Maxroll changes to Shadow at 40.
    { name = "Wand leveling: Maxroll to 39, then Icy Veins' healer talents (31/13/7)", link = CALCULATOR .. "11BBBBB222422558aaa777999dDDefffffggghkkkkkmmmmmppp" },
    { name = "Icy Veins: Discipline leveling (33/13/5)", link = CALCULATOR .. "11BBBBBiii00000555aaa55999d7effffgfgg7hkkkkkmmmmm78~70755-d1899b7d" },
    -- Read from the pictures on the page: it has no link.
    { name = "Warcraft Tavern: leveling in groups (34/17/0)", link = CALCULATOR .. "1122245555aaa8522777e999dfffffhgggiiikkmmmmmpppkktn" },
    { name = "Icy Veins: level 60 healer (31/20/0)", link = CALCULATOR .. "22222555558777aaa999dfffffeggghkkkkkmmmmmiiinpppssq~70755-d1899b7d" },
  },
})

---------------------------------------------------------------------------
-- Holy: a healer for groups. Every source calls it slow alone, so alone it plays the round above.
---------------------------------------------------------------------------
ns.RegisterProfile({
  class = "PRIEST", spec = "Holy", role = "heal",
  freeDamage = "your wand",
  mana = { low = 30, medium = 60 },
  sources = sources({
    { site = "Method", for_ = "level 60 healing", read = READ, updated = "2026-12-16", url = "https://www.method.gg/wow-forever/class-guides/holy-priest/rotation-and-playstyle" },
    { site = "Icy Veins", for_ = "leveling", read = READ, updated = "2026-11-16", url = IV .. "holy-priest-leveling" },
    { site = "Icy Veins", for_ = "level 60 rotation", read = READ, updated = "2026-11-29", url = IV .. "holy-priest-healer-pve-rotation-cooldowns-abilities" },
    { site = "Icy Veins", for_ = "level 60 talents", read = READ, updated = "2026-12-13", url = IV .. "holy-priest-healer-pve-spec-builds-talents" },
    mythicsim("level 60 Smite", "2026-11-07"),
  }),
  spells = Kit.spells(PRIEST_SPELLS, { ["Holy Nova"] = { harm = true }, ["Prayer of Mending"] = { form = "none", core = true } }),
  opener = HEALER_OPENER,
  -- One source (Icy Veins) uses Holy Nova for damage, and only against a crowd: it costs a lot.
  priority = healerPriority({ spell = "Holy Nova", mana = "high", enemies = 3, when = function(s) return not s.inGroup and s.inMelee == true end,
    why = "Three enemies next to you: this hurts all of them and heals you." }),
  filler = healFirst(wandFiller("Free damage, and your mana comes back while you shoot.")),
  support = lists({
    { spell = "Prayer of Mending", when = function(s) return s.inCombat end, why = "It heals at the next hit, then jumps on to the next player. Best on the tank." },
    SUPPORT_SHIELD,
    { spell = "Penance", when = function(s) return s.inCombat end, why = "A strong heal for little mana." },
    { spell = "Renew", mana = "medium", when = function(s) return s.inCombat and s:hotLeft("Renew") < 1 end, why = "It heals them bit by bit for 15 seconds, while you do something else." },
    SUPPORT_FOCUS,
  }, healSteps()),
  choices = choices(heals("Prayer of Mending", "Greater Heal", "Heal", "Lesser Heal", SHIELD, "Renew", "Flash Heal", "Prayer of Healing")),
  checklist = CHECKLIST,
  advice = healerAdvice(),
  tips = { TIPS.death, TIPS.mending, TIPS.mix, TIPS.wand, TIPS.flash, TIPS.shield },
  macros = { MACRO.pull, MACRO.shield, Kit.wandMacro() },
  smart = smart(),
  bars = {
    fight = { WAND, { PAIN }, { "Mind Blast" }, { "Smite" }, { "Holy Fire" }, { "Holy Nova" }, { "Penance" }, { DEATH }, { PLAGUE }, RACE_FIGHT,
      { "Inner Focus" }, { "racial:fight", "book:Shackle Undead" } },
    react = { { "macro:CC Shield", SHIELD }, { "Prayer of Mending" }, { "Flash Heal", "Lesser Heal" }, BIG_HEAL, { "Renew" }, { "Prayer of Healing" },
      { "Psychic Scream" }, RACE_REACT, { "Fade" }, { "book:Dispel Magic" }, { "item:manapotion" }, { "item:healingpotion", "racial:react" } },
    prep = PREP,
  },
  supplies = SUPPLIES,
  milestones = milestones({
    { level = 38, text = "Holy Nova talent", hint = "It hurts enemies next to you and heals friends next to you. It costs a lot, so only against three or more." },
    { level = 40, text = "Greater Heal", hint = "Train it: your normal big heal from now on. Start it early, it takes 3 seconds." },
    { level = 58, text = "Prayer of Mending talent", done = function(s) return s:known("Prayer of Mending") end,
      hint = "Keep it on the tank: it heals at every hit and jumps through your group. If you only heal groups you can take it at 40." },
  }),
  builds = {
    { name = "Icy Veins: Holy leveling (32/14/5)", link = CALCULATOR .. "11BBBBBiiijjj22255555aaammmmnpmkkssrrrvuuwwxxxwwyw8~70755-d1899b7d" },
    -- Read from the pictures on the page: it has no link.
    { name = "Warcraft Tavern: healing groups all the way (35/16/0)", points = {
      { 10, 14, "Holy Specialization" }, { 15, 19, "Divine Fury" }, { 20, 22, "Inspiration" }, { 23, 23, "Holy Nova" }, { 24, 24, "Twilight Focus" },
      { 25, 25, "Holy Binding" }, { 26, 28, "Improved Healing" }, { 29, 29, "Twilight Focus" }, { 30, 30, "Litany of Light" }, { 31, 34, "Spiritual Guidance" },
      { 35, 36, "Spiritual Healing" }, { 37, 37, "Spirit of Redemption" }, { 38, 38, "Spiritual Healing" }, { 39, 39, "Spiritual Guidance" },
      { 40, 40, "Prayer of Mending" }, { 41, 45, "Twin Disciplines" }, { 46, 50, "Mental Strength" }, { 51, 53, "Meditation" }, { 54, 54, "Litany of Light" },
      { 55, 57, "Mental Agility" }, { 58, 60, "Improved Renew" },
    } },
    -- Icy Veins' talents, not its link: the order in there asks for Prayer of Mending and Meditation before the game allows them.
    { name = "Icy Veins: level 60 group healer (32/19/0)", link = CALCULATOR .. "jjjkkkkkmmmmmnppprrruuvwwwwwxxxy22222555333aaa8999d" },
  },
})

---------------------------------------------------------------------------
-- Shadow: from 40 the fastest Priest alone
--   up to 39  the same round, with one Mind Flay on full mana (20+)
--   40-59     Shadowform, shield, Mind Blast, Shadow Word: Pain, Devouring Plague, three times Mind Flay, wand
--   60        Shadow Word: Pain, Devouring Plague, Mind Blast, Shadow Word: Death, Vampiric Embrace, Mind Flay
---------------------------------------------------------------------------
local function formed(s) return s:known("Shadowform") end
local function endgame(s) return s.level >= 60 and tough(s) end

ns.RegisterProfile({
  class = "PRIEST", spec = "Shadow", role = "damage",
  freeDamage = "your wand",
  -- Its spells cost half in Shadowform, so it can go on for longer than a healer. No source gives a number.
  mana = { low = 25, medium = 50 },
  sources = sources({
    { site = "Icy Veins", for_ = "leveling", read = READ, updated = "2026-11-17", url = IV .. "shadow-priest-leveling" },
    { site = "Icy Veins", for_ = "level 60 rotation", read = READ, updated = "2026-11-17", url = IV .. "shadow-priest-ranged-dps-pve-rotation-cooldowns-abilities" },
    { site = "Method", for_ = "level 60 rotation", read = READ, updated = "2026-12-04", url = "https://www.method.gg/wow-forever/class-guides/shadow-priest/rotation-and-playstyle" },
    { site = "Warcraft Tavern", for_ = "level 60 rotation", read = READ, url = WT .. "shadow-priest/" },
    { site = "Maxroll", for_ = "level 60 rotation", read = READ, updated = "2026-12-14", url = "https://maxroll.gg/wow-forever/class-guides/priest-endgame-guide" },
    { site = "Icy Veins", for_ = "level 60 talents", read = READ, updated = "2026-11-04", url = IV .. "shadow-priest-ranged-dps-pve-spec-builds-talents" },
    mythicsim("level 60 rotation", "2026-11-07"),
  }),
  spells = Kit.spells(PRIEST_SPELLS, {
    ["Shadowform"] = { isForm = "shadow" },
    ["Mind Flay"] = { harm = true, channel = 3, core = true },
    [PLAGUE] = { harm = true, debuff = 24, core = true },
    ["Vampiric Embrace"] = { harm = true, mark = 30 },
    ["Silence"] = { harm = true, interrupt = true },
  }),
  opener = {
    { spell = "Shadowform", why = "Your Shadow spells cost half and hit harder." },
    OPEN_SHIELD,
    -- Mind Blast draws extra attention: the tank needs a moment first. Icy Veins and Warcraft Tavern open with Fade and
    -- Mind Blast at 60; Fade lasts 10 seconds and must be timed to the tank's pull, so here it waits for an enemy that turns to you.
    { spell = PAIN, mana = "medium", when = function(s) return s.inGroup end, why = OPEN_PAIN.why },
    { spell = "Mind Blast", mana = "medium", why = "Your hardest hit: start from as far away as you can." },
    { spell = "Smite", mana = "medium", maxLevel = 9, why = OPEN_SMITE.why },
    OPEN_PAIN,
    OPEN_WAND,
    OPEN_SMITE,
  },
  priority = lists(STAY_ALIVE, {
    { spell = "Shadowform", mana = "medium", when = function(s) return s.form == "none" and tough(s) end, why = "Back into it: your Shadow spells cost half again." },
    { spell = PAIN, mana = "medium", when = function(s) return fresh(s, PAIN) end, why = "It keeps hurting the enemy while you cast other spells." },
    { spell = PLAGUE, mana = "medium", when = function(s) return endgame(s) and not s:debuffUp(PLAGUE) end, why = "It hurts the enemy and heals you. Keep it on." },
    STARSHARDS,
    focus(tough), FOCUS_BLAST,
    { spell = "Mind Blast", mana = "medium", when = function(s) return formed(s) or tough(s) or s:castsOnTarget("Mind Blast") == 0 end,
      why = function(s) return (formed(s) or tough(s)) and "Your hardest hit: every time it is ready." or "Your hardest hit: once on every enemy." end },
    -- Dear without Shadowform: then only where the fight is long.
    { spell = PLAGUE, mana = "medium", when = function(s) return fresh(s, PLAGUE) and (formed(s) or hard(s) and s.manaLevel == "high") end,
      why = "It hurts the enemy for 24 seconds and heals you." },
    -- All five sources press it whenever it is ready at 60. Alone it stays the last blow (STAY_ALIVE).
    { spell = DEATH, mana = "medium", minLevel = 60, when = function(s) return s.inGroup end,
      why = "Press it when your health is good: if the enemy lives, you lose 30% of it." },
    { spell = "Vampiric Embrace", mana = "medium",
      when = function(s) return not s:debuffUp("Vampiric Embrace") and (tough(s) or s:enemies() >= 2) end,
      why = function(s) return s.inGroup and "Your damage on this enemy now heals your group." or "Your damage on this enemy now heals you." end },
    -- Icy Veins finishes with the wand so that mana comes back sooner, Maxroll goes on while there is mana: three,
    -- then the wand. Before Shadowform a wand is as strong, and free.
    { spell = "Mind Flay", mana = "medium", again = true,
      when = function(s)
        if not s.hasWand then return true end
        if tough(s) then return formed(s) or s.manaLevel == "high" end
        if formed(s) then return s:castsOnTarget("Mind Flay") < 3 end
        return s.manaLevel == "high" and s:castsOnTarget("Mind Flay") == 0
      end,
      why = function(s) return "It hurts and slows the enemy. Stand still until it is done" .. (has(s, "Improved Mind Flay") and ": the last part hits hardest." or ".") end },
    { spell = "Smite", mana = "high", maxLevel = 9, when = function(s) return s.hasWand and not s.inGroup and s:castsOnTarget("Smite") < 2 end,
      why = "Mana to spare: two of these at most, then your wand." },
    LAST_RESORT,
  }),
  filler = wandFiller("Finish it with your wand: free, and your mana starts to come back."),
  -- The heals are left out: each of them ends Shadowform, and a group has somebody else for it.
  support = { SUPPORT_SHIELD },
  choices = lists({
    { id = "form", name = "Shadowform", kind = "form", of = { "Shadowform" },
      pick = function() return "Shadowform", "Your Shadow spells cost half and hit harder." end,
      rows = { { "Shadowform", "Always, from level 40. A heal ends it, a shield does not: heal yourself first, then put it back on." } } },
  }, choices(heals("Greater Heal", "Heal", "Lesser Heal", SHIELD, "Flash Heal", "Renew"))),
  checklist = CHECKLIST,
  advice = {
    low = function(s) return "Mana low: " .. Kit.wandOrMelee(s) .. " until it dies, then drink." end,
    medium = function(s)
      local main = s:have({ PAIN, "Mind Blast" })
      if not main then return "Then " .. Kit.wandOrMelee(s) .. "." end
      return main .. ", then " .. (formed(s) and s:have({ "Mind Flay" }) or Kit.wandOrMelee(s)) .. "."
    end,
  },
  tips = {   -- those with Shadow Word: Pain in them: who only helped his group did nothing wrong
    TIPS.death,
    function(f, s)
      if not formed(s) then return nil end
      for _, key in ipairs(HEALS) do
        if n(f, key) > 0 then return key .. " ended your Shadowform. Put it back on before the next pull; a shield does not end it." end
      end
    end,
    function(f, s)
      if s:known("Mind Blast") and n(f, PAIN) > 0 and f.duration > 12 and n(f, "Mind Blast") == 0 and (f.endPct or 0) >= 40 then
        return "Use Mind Blast whenever it is ready: it is your hardest hit."
      end
    end,
    function(f, s)
      if s:known("Vampiric Embrace") and n(f, PAIN) > 0 and s.inGroup and f.duration > 20 and n(f, "Vampiric Embrace") == 0 then
        return "In a group, put Vampiric Embrace on the enemy: your damage then heals everybody."
      end
    end,
    TIPS.wand, TIPS.shield,
  },
  macros = { MACRO.pull, MACRO.shield, Kit.wandMacro() },
  smart = smart(),
  bars = {
    fight = { { PAIN }, { "Mind Blast" }, { "Mind Flay" }, { PLAGUE }, { DEATH }, { "Vampiric Embrace" }, WAND, { "Smite" }, RACE_FIGHT, { "Inner Focus" },
      { "racial:fight" }, { "book:Shackle Undead" } },
    react = { { "macro:CC Shield", SHIELD }, { "Silence" }, { "Psychic Scream" }, { "Flash Heal", "Lesser Heal" }, BIG_HEAL, { "Renew" }, { "Fade" }, RACE_REACT,
      { "book:Dispel Magic" }, { "item:manapotion" }, { "item:healingpotion" }, { "racial:react" } },
    prep = { { "Shadowform" }, { "Power Word: Fortitude" }, { "Inner Fire" }, { "Divine Spirit" }, { "book:Fear Ward" }, { "book:Shadow Protection" },
      { "book:Abolish Disease", "book:Cure Disease" }, { "book:Resurrection" }, { "Touch of Weakness", "Shadowguard" }, { "racial:prep" },
      { "macro:CC Rest", "item:bandage" }, { "item:hearth" } },
  },
  supplies = SUPPLIES,
  milestones = milestones({
    { level = 20, text = "Mind Flay talent", hint = "It hurts an enemy and slows it by half: use it while the enemy walks to you." },
    { level = 40, text = "The last Shadow talent", icon = "Interface\\Icons\\Spell_Shadow_Shadowform", done = formed,
      hint = "It gives you a form in which Shadow spells cost half and hit harder. Put it on and leave it on; a heal ends it." },
  }),
  builds = {
    { name = "Icy Veins: Shadow leveling, or change to it at 40 (35/13/3)", link = CALCULATOR .. "BBBBBDDCCCGHHCzJIIIIIMMKKOOOOOP1122222555aaaiiiKLzz~70938-3ee47080" },
    { name = "Icy Veins: Shadow from level 10, stronger wand first", link = CALCULATOR .. "11BBBBBDDCCCGHHCzJIIIIIMMKKOOOOOP22222555aaaiiiKLzz~70938-3ee47080" },
    { name = "Icy Veins: level 60 Shadow (33/15/3)", link = CALCULATOR .. "zzzzzDDCCCCEGHHJIIIIIKKKMMLOOOOOPiii2222233355aaa55~71309-de92effd" },
  },
})
