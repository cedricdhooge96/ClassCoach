-- Mage profiles for WoW Forever. Spell ids are each rank's, lowest first; a
-- spell Forever added (Arcane Blast and Arcane Wrath are Forever talents) is
-- found by its English name instead.
--
-- Source: Icy Veins' Forever Arcane Mage guide by Farmerfarms, read in full on
-- 30 November 2026 (introduction of 23 Nov, leveling of 19 Nov, talents of
-- 4 Nov, rotation of 10 Nov, class quests of 17 Nov):
--   https://www.icy-veins.com/wow-forever/arcane-mage-ranged-dps-pve-guide
-- Every rank id, trainer level, cost and cooldown below was checked in Icy
-- Veins' Forever database (db.icy-veins.com/wow-forever) the same day.
--
-- What the coach CANNOT see: Forever hides your buffs in a fight, so Missile
-- Barrage, Clearcasting, Heating Up and the Arcane Blast stacks are invisible
-- to the addon. The plan below is counted from your own casts instead (three
-- Arcane Blasts, then Arcane Missiles; two Fire Blasts, then Pyroblast), and
-- the texts tell you which glow to watch for. Area damage (Arcane Explosion,
-- Flamestrike) is not on the ring: the coach cannot count the enemies around
-- you. It is on your bars and in the milestones.
local _, ns = ...

local function n(f, key) return f.castCount[key] or 0 end

local MAGE_SPELLS = {
  ["Fireball"]         = { ids = { 133, 143, 145, 3140, 8400, 8401, 8402, 10148, 10149, 10150, 10151, 25306 }, harm = true, travel = true },
  ["Frostbolt"]        = { ids = { 116, 205, 837, 7322, 8406, 8407, 8408, 10179, 10180, 10181, 25304 }, harm = true, travel = true, learn = 4 },
  ["Fire Blast"]       = { ids = { 2136, 2137, 2138, 8412, 8413, 10197, 10199 }, cd = true, cdTime = 8, harm = true, learn = 6 },
  ["Arcane Missiles"]  = { ids = { 5143, 5144, 5145, 8416, 8417, 10211, 10212, 25345 }, harm = true, learn = 8 },
  ["Frost Nova"]       = { ids = { 122, 865, 6131, 10230 }, cd = true, cdTime = 25, harm = true, learn = 10 },
  -- Forever talents (Arcane): by name. Arcane Blast at 20, Arcane Wrath (3.5 s cast, 6 s cooldown) at 27 in the build
  ["Arcane Blast"]     = { core = true, harm = true },
  ["Arcane Wrath"]     = { cd = true, cdTime = 6, harm = true, travel = true },
  ["Arcane Power"]     = { self = true, ids = { 12042 }, cd = true, cdTime = 180 },       -- talent, 42 in the build
  -- talent, 57 in the build. Not `debuff`: its 12 seconds of burning are a small part of it
  ["Pyroblast"]        = { ids = { 11366, 12505, 12522, 12523, 12524, 12525, 12526, 18809 }, harm = true, travel = true },
  -- Mana back. Evocation speeds your regen 1500% for 8 s ("most of your mana", the guide): the share is a guess.
  ["Evocation"]        = { ids = { 12051 }, cd = true, cdTime = 480, restores = 0.5, learn = 20 },
  -- Forever's one spell for every mana gem you carry (2 minute cooldown). Agate gives about a third of your mana at 28.
  -- No `learn`: no source says the trainer teaches it or that it sits in your spellbook.
  ["Mana Gems"]        = { ids = { 1318827 }, cd = true, cdTime = 120, restores = 0.25 },
  ["Conjure Mana Agate"]   = { ids = { 759 }, learn = 28 },
  ["Conjure Mana Jade"]    = { ids = { 3552 }, learn = 38 },
  ["Conjure Mana Citrine"] = { ids = { 10053 }, learn = 48 },
  ["Conjure Mana Ruby"]    = { ids = { 10054 }, learn = 58 },
  ["Conjure Water"]    = { ids = { 5504, 5505, 5506, 6127, 10138, 10139, 10140 }, learn = 4 },
  ["Conjure Food"]     = { ids = { 587, 597, 990, 6129, 10144, 10145, 28612 }, learn = 6 },
  ["Frost Armor"]      = { self = true, ids = { 168, 7300, 7301 } },
  ["Ice Armor"]        = { self = true, ids = { 7302, 7320, 10219, 10220 }, learn = 30 },
  ["Mage Armor"]       = { self = true, ids = { 6117, 22782, 22783 }, learn = 34 },
  ["Arcane Intellect"] = { self = true, ids = { 1459, 1460, 1461, 10156, 10157 } },
  ["Shoot"]            = { ids = { 5019 }, core = true, auto = true },
}

-- The mana gems you can carry (items), best last.
local GEM_ITEMS = { 5514, 5513, 8007, 8008 }   -- Mana Agate, Jade, Citrine, Ruby
local GEM_SPELLS = { "Conjure Mana Ruby", "Conjure Mana Citrine", "Conjure Mana Jade", "Conjure Mana Agate" }

-- What Forever's trainer teaches at each level (Icy Veins' database and its
-- leveling milestones; Forever's levels match the original game's for a Mage).
local TRAINER = {
  [1] = "Fireball, Frost Armor, Arcane Intellect",
  [4] = "Frostbolt, Conjure Water",
  [6] = "Fire Blast, Conjure Food",
  [8] = "Arcane Missiles, Polymorph",
  [10] = "Frost Nova",
  [12] = "Slow Fall, Dampen Magic",
  [14] = "Arcane Explosion",
  [16] = "Flamestrike",
  [18] = "Remove Lesser Curse, Amplify Magic",
  [20] = "Blink, Evocation, Mana Shield, Blizzard, Fire Ward, and your first city teleports",
  [22] = "Scorch",
  [24] = "Counterspell",
  [26] = "Cone of Cold",
  [28] = "Conjure Mana Agate",
  [30] = "Ice Armor and more city teleports",
  [34] = "Mage Armor",
  [38] = "Conjure Mana Jade",
  [40] = "Frostfire Bolt, city portals, riding and Dual Specialization",
  [48] = "Conjure Mana Citrine",
  [58] = "Conjure Mana Ruby",
}

local function wandOrMelee(s) return s.hasWand and "wand" or "melee" end

-- A fight worth your big cooldown: an elite, or a group.
local function tough(s) return s.inGroup or (s.target and s.target.elite) end

-- Level 58 brings Heating Up (the build's 58th point): Fire Blast feeds Pyroblast from then on.
local function heating(s) return s.level >= 58 and s:known("Pyroblast") end

-- The level 60 dungeon and raid rotation ("Arcane Fire"): hold four Arcane
-- Blast stacks, Fire Blast and Arcane Wrath on cooldown, Pyroblast at three
-- Heating Up stacks, Missiles only when Missile Barrage lights them up.
-- Alone, the leveling rotation stays: its mana lasts.
local function endgame(s) return heating(s) and tough(s) end

-- The leveling cycle: Arcane Blast up to three times, then Arcane Missiles, then
-- let the stacks drop. Each Blast in a row costs double, and the stacks last 18
-- seconds from the first one, so the next round waits until they are gone
-- (about 15 seconds after the last Blast). Counted per enemy from your casts.
local function blasts(s) return s:castsOnTarget("Arcane Blast"), s:castsOnTarget("Arcane Missiles") end
local function missilesDue(s)
  local ab, am = blasts(s)
  return ab >= 3 * (am + 1)
end
local function blastDue(s)
  local ab, am = blasts(s)
  if ab >= 3 * (am + 1) then return false end
  -- a new enemy: not while the stacks from the last one are still up (the next Blast would cost four times as much)
  if ab == 0 and am == 0 then return s:sinceCast("Arcane Blast") >= 15 end
  if am == 0 then return true end
  -- after a round of Missiles: wait for the stacks to drop, unless the new round has begun
  return s:sinceCast("Arcane Blast") < s:sinceCast("Arcane Missiles") or s:sinceCast("Arcane Blast") >= 15
end

-- A mana gem in your bags: true / false, nil when the game won't say.
local function hasGem(s)
  if not s.itemCount then return nil end
  for _, id in ipairs(GEM_ITEMS) do
    local count = s.itemCount(id)
    if count == nil then return nil end
    if count > 0 then return true end
  end
  return false
end

-- The best mana gem spell you know.
local function bestGemSpell(s)
  for _, key in ipairs(GEM_SPELLS) do if s:known(key) then return key end end
end

-- The armor to wear: Mage Armor from 34 (half your mana regen keeps going while
-- you cast; with Arcane Meditation the guide counts 100%), else Ice Armor, else Frost Armor.
local function bestArmor(s)
  return s:known("Mage Armor") and "Mage Armor" or s:known("Ice Armor") and "Ice Armor" or "Frost Armor"
end

-- The pull, in the opener's order. Frost Nova never: it only works with the enemy next to you.
local function pullSpell(s)
  for _, key in ipairs({ "Pyroblast", "Frostbolt", "Fireball" }) do
    if s:known(key) then return key end
  end
end

-- The spells that give mana back in a fight, named when you know them.
local function manaBack(s) return s:have({ "Mana Gems", "Evocation" }) end

local function missilesHint(s)
  return s:known("Arcane Missiles") and s.level >= 15
    and " If Arcane Missiles lights up (Missile Barrage), cast it: free and fast." or ""
end

---------------------------------------------------------------------------
-- Arcane: Arcane Blast and Arcane Missiles, Arcane Wrath, then Fire talents
--   1-3    Fireball, then melee (a wand from 5)
--   4-19   Frostbolt to pull (it slows), Fire Blast when ready, a Fireball or
--          two, then wand. (The Arcane guide starts at 20; this band follows
--          its opener and Icy Veins' Fire leveling guide: "Fireball if you
--          haven't learned" the others.)
--   20+    Arcane Blast x3, Arcane Missiles, Frost Nova if it reached you,
--          Fire Blast, wand to finish (Icy Veins' leveling rotation)
--   27+    Arcane Wrath every time it is ready
--   57+    pull with Pyroblast; from 58 Fire Blast on cooldown feeds Pyroblast
--   60     in groups and on elites: the "Arcane Fire" rotation (4 stacks)
---------------------------------------------------------------------------
ns.RegisterProfile({
  class = "MAGE", spec = "Arcane", tab = 1, default = true,
  freeDamage = "your wand",
  mana = { low = 25, medium = 50 },
  restFix = "Evocation",
  restHint = function(s)
    if s:known("Evocation") then return "Evocation if it is ready (every 8 minutes), else drink your conjured water." end
    if s:known("Conjure Water") then return "Drink your conjured water before the next pull." end
    return "Drink before the next pull."
  end,
  -- the journey panel says "cast this" instead of "buy some" when you run out
  conjure = { drink = "Conjure Water", food = "Conjure Food" },
  spells = MAGE_SPELLS,

  priority = {
    { spell = "Arcane Power", mana = "medium", when = tough,
      why = "A tough fight: Arcane Power now. 15 seconds of harder hits; your spells cost more meanwhile." },
    -- mana back: the gem first (2 minutes), Evocation after (8 minutes)
    { spell = "Mana Gems", when = function(s) return s.manaLevel == "low" and hasGem(s) ~= false end,
      why = "Mana low: use a mana gem. It is instant." },
    { spell = "Evocation", when = function(s) return s.manaLevel == "low" end,
      why = function(s)
        return "Mana low: channel Evocation (8 seconds) to get most of it back."
          .. (s:known("Frost Nova") and " Frost Nova first if the enemy is next to you: hits slow it down." or "")
      end },
    -- 58+: Fire Blast gives Heating Up (2 stacks when it crits); Pyroblast at 3 stacks casts fast
    { spell = "Pyroblast", mana = "medium", minLevel = 58,
      -- counted from your casts: two Fire Blasts on this enemy, one of them since the last Pyroblast, which was
      -- at least 9 seconds ago (Fire Blast's 8 second cooldown: about two since then)
      when = function(s)
        return heating(s) and s:castsOnTarget("Fire Blast") >= 2 and s:sinceCast("Pyroblast") > 9
          and s:sinceCast("Fire Blast") < s:sinceCast("Pyroblast")
      end,
      why = "Pyroblast once Heating Up shows 3 stacks: then it casts fast. Not yet 3? One more Fire Blast first." },
    { spell = "Arcane Wrath", mana = "medium",
      why = "Arcane Wrath every time it is ready (every 6 seconds): your biggest hit." },
    { spell = "Fire Blast", mana = "medium", when = heating,
      why = "Fire Blast on cooldown: each one builds Heating Up for Pyroblast." },
    -- the guide's leveling step: after Missiles, freeze the enemy that reached you and step back
    { spell = "Frost Nova",
      when = function(s)
        return not s.inGroup and s:castsOnTarget("Frost Nova") == 0 and s:sinceCast("Arcane Missiles") < 8
      end,
      why = "If the enemy is next to you: Frost Nova freezes it. Step back, then keep casting." },
    -- level 60, groups and elites: hold four stacks, Missiles only on the glow
    { spell = "Arcane Blast", mana = "medium", again = true, when = endgame,
      why = function(s)
        return "Arcane Blast: keep 4 stacks up (they last 18 seconds)."
          .. (s:known("Arcane Missiles") and " Arcane Missiles first whenever Missile Barrage lights it up." or "")
      end },
    -- leveling: three Blasts, then Missiles, then let the stacks drop
    { spell = "Arcane Missiles", mana = "medium", when = function(s) return not endgame(s) and s:known("Arcane Blast") and missilesDue(s) end,
      why = "Arcane Missiles now. With Missile Barrage it is free and twice as fast." },
    { spell = "Arcane Blast", mana = "medium", again = true, when = function(s) return not endgame(s) and blastDue(s) end,
      why = function(s)
        local ab, am = blasts(s)
        local nth = ab - 3 * am + 1
        if nth < 1 or nth > 3 then nth = 1 end
        return ("Arcane Blast (%d of 3). Each one in a row costs double."):format(nth)
          .. (s:known("Arcane Missiles") and " If Arcane Missiles lights up, cast it now instead." or "")
      end },
    -- the guide's leveling order: Fire Blast after the round of Blasts and Missiles, while the stacks drop
    -- (before Arcane Blast: every time it is ready)
    { spell = "Fire Blast", mana = "medium", when = function(s) return not heating(s) end,
      why = function(s)
        if s:known("Arcane Blast") then return "Fire Blast while your Arcane Blast stacks drop: instant damage." end
        return "Fire Blast: instant damage, every 8 seconds." .. missilesHint(s)
      end },
    -- before Arcane Blast, with a wand: a Fireball or two, then the free wand
    { spell = "Fireball", mana = "high",
      when = function(s) return s.hasWand and not s:known("Arcane Blast") and s:castsOnTarget("Fireball") < 2 end,
      why = function(s) return "Spare mana: a Fireball or two, then wand." .. missilesHint(s) end },
  },
  filler = {
    { spell = "Shoot", when = function(s) return s.hasWand end,
      why = "Wand: free damage. Finish low enemies with it instead of a big spell." },
    { spell = "Fireball", mana = "medium", when = function(s) return not s.hasWand end,
      why = function(s) return "No wand yet: Fireball while you have mana." .. missilesHint(s) end },
    { label = "Melee", why = function(s)
        if s.hasWand then return "Hit it with your weapon." end
        return s.level >= 5 and "Mana low and no wand: melee it down. Buy a Lesser Magic Wand."
          or "Mana low: finish it in melee."
      end },
  },

  opener = {
    { spell = "Pyroblast", mana = "medium",
      why = "Open with Pyroblast from max range: it lands before the enemy reaches you." },
    { spell = "Frostbolt", mana = "medium",
      why = "Open with Frostbolt from max range: it slows the enemy, so you get more casts in." },
    { spell = "Fireball", why = "Open with Fireball from max range." },
  },

  checklist = {
    { buff = { "Mage Armor", "Ice Armor", "Frost Armor" }, label = "No armor", fix = bestArmor,
      hint = function(s)
        if s:known("Mage Armor") then return "Cast Mage Armor: your mana keeps coming back while you cast." end
        return "Cast " .. bestArmor(s) .. ": it lasts 30 minutes."
      end },
    { buff = "Arcane Intellect", label = "No Arcane Intellect", hint = "Cast Arcane Intellect: more mana for every fight." },
    { tip = true, slot = 18, needs = "Shoot", minLevel = 5, label = "No wand", icon = "Interface\\Icons\\INV_Wand_01",
      hint = "Get a wand as soon as you can (Lesser Magic Wand, level 5): at low levels it often beats your spells, and costs no mana." },
    -- a gem in the bag before a long fight (2 minute cooldown, so the journey panel, not every pull)
    { tip = true, label = "No mana gem", fix = bestGemSpell,
      check = function(s) return bestGemSpell(s) ~= nil and hasGem(s) == false end,
      hint = function(s)
        local key = bestGemSpell(s)
        return "Cast " .. (key and s.spells[key].name or "your gem spell") .. " between fights: it gives you mana back in an emergency."
      end },
  },

  advice = {
    low = function(s)
      local back = manaBack(s)
      return "Mana low: " .. (back and (back .. " if ready, then ") or "") .. wandOrMelee(s) .. "."
    end,
    medium = function(s)
      if s:known("Arcane Blast") then
        return "Mana half: one round of Arcane Blast at most, then Arcane Missiles and your " .. wandOrMelee(s) .. "."
      end
      return "Mana half: " .. (s:known("Fire Blast") and "Fire Blast to finish, then " or "") .. wandOrMelee(s) .. "."
    end,
  },

  tips = {
    function(f, s)
      if s:known("Arcane Blast") and n(f, "Arcane Blast") >= 3 * (n(f, "Arcane Missiles") + 1) + 2 and (f.endPct or 100) < 40 then
        return ("Arcane Blast ×%d cost %d mana: each one in a row costs double. Cast 1 to 3, then Arcane Missiles, and let the stacks drop.")
          :format(n(f, "Arcane Blast"), f.spentBy["Arcane Blast"] or 0)
      end
    end,
    function(f, s)
      if s:known("Arcane Wrath") and n(f, "Arcane Wrath") == 0 and f.duration > 8 then
        return "Arcane Wrath wasn't used. Cast it every time it is ready (every 6 seconds): it is your biggest hit."
      end
    end,
    function(f, s)
      if s.hasWand and n(f, "Shoot") == 0 and f.duration > 10 and (f.endPct or 100) < 50 then
        return "Avoid overkill: finish a nearly dead enemy with your wand, not a big spell."
      end
    end,
    function(f, s)
      if s:known("Evocation") and (f.endPct or 100) < 20 and n(f, "Evocation") == 0 then
        return "Out of mana after the fight: Evocation (every 8 minutes) refills most of it, faster than drinking."
      end
    end,
    function(f, s)
      if s:known("Frost Nova") and not s.inGroup and n(f, "Frost Nova") == 0 and f.duration > 15 then
        return "A long fight: when the enemy reaches you, Frost Nova freezes it. Step back and keep casting."
      end
    end,
  },

  -- /coach macros builds these from the spells you know.
  macros = {
    -- One fixed spell, not the pull plan as a /castsequence: a sequence that followed
    -- mana and cooldowns cast something different from fight to fight, and stalled on
    -- Fire Blast's cooldown. The name stays so the copy already on the bar is rewritten.
    { name = "CC Pull",
      about = function(s)
        local key = pullSpell(s)
        if not key then return nil end
        return "Casts " .. s.spells[key].name .. " to start the fight, the same spell on every press."
          .. (s:known("Shoot") and " Then use CC Wand." or "")
      end,
      body = function(s)
        local key = pullSpell(s)
        if not key then return nil end
        return "#showtooltip\n/cast " .. s.spells[key].name
      end },
    { name = "CC Wand", about = "Starts your wand; pressing it again won't stop it.",
      body = function(s)
        if not s:known("Shoot") then return nil end
        local shoot = s.spells["Shoot"].name
        return "#showtooltip " .. shoot .. "\n/cast !" .. shoot
      end },
    -- Retired: with Shift it cast Arcane Intellect, and a player who binds Shift+1
    -- never got the armor. A copy still on a bar is rewritten to the armor alone;
    -- the prep bar has plain armor and Arcane Intellect buttons instead.
    { name = "CC Armor", keepOnly = true, about = "Casts your best armor.",
      body = function(s)
        local key = bestArmor(s)
        if not s:known(key) then return nil end
        return "#showtooltip\n/cast " .. s.spells[key].name
      end },
  },

  trainer = TRAINER,

  -- The smart key is one fixed /castsequence: Frost Nova is only right when the enemy
  -- is next to you, so it keeps its own key (react bar) and the coach shows when.
  -- Pyroblast stays on the key from 58: the guide casts it after Fire Blasts.
  smart = { skip = { ["Frost Nova"] = true } },

  -- /coach bar: three bars by purpose, the entries in the order they belong on the bar, best candidate first.
  -- An entry you cannot use yet takes no button (or leaves a gap, with the "fixed buttons" setting).
  bars = {
    -- Pyroblast only as CC Pull's stand-in: from 57 CC Pull casts it, and without
    -- the macro (the automatic fill makes none) Pyroblast still gets a button.
    fight = {
      { "macro:CC Pull", "Pyroblast" },
      { "macro:CC Wand", "Shoot" },
      { "Arcane Blast" },
      { "Arcane Missiles" },
      { "Arcane Wrath" },
      { "Fire Blast" },
      { "Fireball" },
      { "Frostbolt" },
      { "Arcane Power" },
      { "book:Presence of Mind" },
      { "book:Arcane Explosion" },
      { "racial:fight" },   -- your race's damage cooldown (Data/Racials.lua)
    },
    -- Left out for room: Ice Block (a Frost talent the build never takes), Blizzard
    -- (Arcane Explosion and Flamestrike cover groups of enemies) and Frostfire Bolt
    -- (not in the rotation).
    react = {
      { "Frost Nova" },
      { "book:Blink" },
      { "book:Counterspell" },
      { "book:Polymorph" },
      { "Mana Gems" },
      { "Evocation" },
      { "item:healingpotion" },
      { "book:Mana Shield" },
      { "item:manapotion" },
      { "book:Cone of Cold" },
      { "book:Flamestrike" },
      { "racial:react" },
    },
    -- Left out for room: Dampen Magic and Amplify Magic, rarely pressed while leveling.
    prep = {
      { "Mage Armor", "Ice Armor", "Frost Armor" },
      { "Arcane Intellect" },
      { "Conjure Water" },
      { "Conjure Food" },
      { "Conjure Mana Ruby", "Conjure Mana Citrine", "Conjure Mana Jade", "Conjure Mana Agate" },
      { "racial:prep" },
      { "book:Remove Lesser Curse" },
      { "book:Slow Fall" },
      { "book:Fire Ward" },
      { "macro:CC Rest" },
      { "item:bandage" },
      { "item:hearth" },
    },
  },

  -- From the guide's leveling milestones and class quest page. Levels of talent
  -- spells follow the build's link (Arcane Blast 20, Arcane Wrath 27, Arcane
  -- Power 42, Pyroblast 57, Heating Up 58). The guide's own table says 25 for
  -- Missile Barrage; its link takes it at 15 and 16.
  milestones = {
    { level = 5, text = "Get a wand", hint = "A Lesser Magic Wand (level 5) from an enchanter or the auction house: free damage while leveling.",
      icon = "Interface\\Icons\\INV_Wand_01", done = function(s) return s.hasWand end },
    { level = 4, text = "Conjure your own water", icon = "Interface\\Icons\\INV_Drink_07",
      hint = "Make food and water when you log in, and share some: Mages never need to buy them." },
    { level = 14, text = "Arcane Explosion", icon = "Interface\\Icons\\Spell_Nature_WispSplode",
      hint = "Against 4 or more enemies on you: Frost Nova, then Arcane Explosion. Against 3 or fewer it is not worth the mana." },
    { level = 20, text = "Arcane Blast, Blink and Evocation", icon = "Interface\\Icons\\Spell_Arcane_Blast",
      hint = "Arcane Blast 1 to 3 times, then Arcane Missiles, then let the stacks drop. Blink gets you out of trouble; city teleports save travel time." },
    { level = 27, text = "Arcane Wrath",
      hint = "Your build's next big talent: cast it every time it is ready (every 6 seconds)." },
    { level = 28, text = "Mana gems", icon = "Interface\\Icons\\INV_Misc_Gem_Emerald_01",
      hint = "Conjure a gem between fights; use it when your mana runs low in a long fight." },
    { level = 30, text = "Mage's Wand quest chain", icon = "Interface\\Icons\\INV_Wand_07",
      hint = "From any city's Mage trainer. A long chain with level 36+ enemies and Scarlet Monastery: take the Nether Force Wand." },
    { level = 34, text = "Mage Armor", icon = "Interface\\Icons\\Spell_MageArmor",
      hint = "Wear it from now on: with Arcane Meditation your mana keeps coming back while you cast." },
    { level = 35, text = "Celestial Power quest chain", icon = "Interface\\Icons\\INV_Misc_Orb_03",
      hint = "From any city's Mage trainer; every step is level 40, two need a group. Take the Celestial Orb: its mana refill stays useful." },
    { level = 42, text = "Arcane Power", icon = "Interface\\Icons\\Spell_Nature_Lightning",
      hint = "Your burst: use it on elites and in groups. The coach shows it on tough fights." },
    { level = 50, text = "Destroy Morphaz quest chain",
      hint = "From any city's Mage trainer; it ends in Sunken Temple. The Arcane Crystal Pendant lasts you to 60." },
    { level = 57, text = "Pyroblast and Heating Up", icon = "Interface\\Icons\\Spell_Fire_Fireball02",
      hint = "Pull with Pyroblast. From 58: Fire Blast on cooldown, and Pyroblast when Heating Up shows 3 stacks." },
    { level = 60, text = "Arcane Refreshment", icon = "Interface\\Icons\\INV_Drink_18",
      hint = "A Dire Maul quest (Lorekeeper Lydros, Dire Maul North) teaches the best Conjure Water. Needs a group." },
  },

  -- Builds you can follow (/coach build). The first is the default; with points
  -- already spent, the one that fits them best is followed.
  talentsName = "Icy Veins: Arcane leveling (31/17/3)",
  builds = {
    -- the leveling page's calculator: one symbol per point, levels 10 to 60 in order
    { name = "Icy Veins: Arcane leveling (31/17/3)", first = true,
      link = "https://www.icy-veins.com/wow-forever/mage-talent-calculator#tc-0022277666aCC2266eddd4fggggghhh4ikkkkkllllljjmmrumC~70755-d1899b7d" },
    -- the level 60 dungeon and raid build ("Arcane Fire")
    { name = "Icy Veins: Arcane Fire (32/16/3)",
      link = "https://www.icy-veins.com/wow-forever/mage-talent-calculator#tc-22222446666677999adddegggggfhhhillkkkkCCCmmmmmkrjju~70755-d1899b7d" },
  },
  -- The same leveling build as level ranges, for the level-up line when the game won't list your talents.
  talents = {
    { 10, 11, "Wand Specialization" }, { 12, 14, "Improved Channeling" }, { 15, 16, "Missile Barrage" },
    { 17, 19, "Arcane Concentration" }, { 20, 20, "Arcane Blast" }, { 21, 22, "Precision (Frost)" },
    { 23, 24, "Improved Channeling" }, { 25, 26, "Arcane Concentration" }, { 27, 27, "Arcane Wrath" },
    { 28, 30, "Arcane Meditation" }, { 31, 31, "Arcane Subtlety" }, { 32, 32, "Presence of Mind" },
    { 33, 37, "Arcane Mind" }, { 38, 40, "Arcane Instability" }, { 41, 41, "Arcane Subtlety" },
    { 42, 42, "Arcane Power" }, { 43, 47, "Incineration (Fire)" }, { 48, 52, "Accelerant (Fire)" },
    { 53, 54, "Improved Fire Blast (Fire)" }, { 55, 56, "Ignite (Fire)" }, { 57, 57, "Pyroblast (Fire)" },
    { 58, 58, "Heating Up (Fire)" }, { 59, 59, "Ignite (Fire)" }, { 60, 60, "Precision (Frost)" },
  },
})
