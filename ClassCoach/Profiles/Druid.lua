-- Druid for WoW: Forever, up to date with the patch of 23 December 2026.
--
-- Four profiles for three specs. Feral fights as a cat or as a bear, and who pulls in a group is fixed
-- per profile: "Feral" waits for the tank, "Feral Tank" is the tank. The rest of the two is the same.
--
-- Besides the pages under `sources` the research used Method's Druid pages (leveling 29 November, cat 2,
-- bear 11, Restoration 13 and Balance 23 December 2026), guided.news (16 November) and Blizzard's hotfix
-- post up to 18 December. Method and guided.news were read live and not saved, so they cannot be looked up again here.
-- Where the guides disagree, the choice is explained at the line it is about.
local _, ns = ...

local Kit = ns.Kit
local n, tough = Kit.count, Kit.tough

local CASTER = { "none", "moonkin" }   -- cast as a cat or a bear, these take you out of the form

-- Seconds, plus what the talent Nature's Splendor adds. A function, because nobody could confirm
-- whether the client's own text already has the extra seconds in it.
local function lasting(seconds, splendor)
  return function(s) return seconds + splendor * (s:talent("Nature's Splendor") or 0) end
end

-- `core` in these tables: the ring asks for it, so the report must not say you used it too much.
local BASE = {
  ["Wrath"]             = { form = CASTER, core = true, harm = true, travel = true },
  -- 9 seconds at its first rank, 12 from the second (level 10)
  ["Moonfire"]          = { form = CASTER, core = true, harm = true, debuff = function(s) return (s.level < 10 and 9 or 12) + 3 * (s:talent("Nature's Splendor") or 0) end },
  ["Faerie Fire"]       = { core = true, harm = true, mark = 40 },   -- works in every form of a fight
  ["Entangling Roots"]  = { form = CASTER, harm = true },
  ["Nature's Grasp"]    = { buff = 45 },
  ["Barkskin"]          = { buff = 15 },
  ["Innervate"]         = { form = CASTER, buff = 20 },
  ["Mark of the Wild"]  = { form = CASTER, buff = 3600 },
  ["Gift of the Wild"]  = { form = CASTER, buff = 3600 },
  ["Thorns"]            = { form = CASTER, buff = 600 },
  ["Rejuvenation"]      = { form = "none", core = true, hot = lasting(12, 3) },
  ["Regrowth"]          = { form = "none", core = true, hot = lasting(21, 6) },
  ["Healing Touch"]     = { form = "none", core = true, self = true },   -- `self`, here and below: a heal starts no fight, and is never booked on an enemy
  ["Rebirth"]           = { form = CASTER, self = true },
  ["Bear Form"]         = { isForm = "bear", core = true },
  ["Dire Bear Form"]    = { isForm = "bear", core = true },
  ["Cat Form"]          = { isForm = "cat", core = true },
  ["Moonkin Form"]      = { isForm = "moonkin", core = true },
  ["Travel Form"]       = { isForm = "travel", core = true },
  ["Aquatic Form"]      = { isForm = "aquatic", core = true },
}

local FERAL = {
  ["Prowl"]             = { isForm = "stealth", form = "cat", offGcd = true },
  ["Ravage"]            = { form = "cat", stealth = true, melee = true, harm = true, builds = 1 },
  ["Pounce"]            = { form = "cat", stealth = true, melee = true, harm = true, builds = 1 },
  ["Shred"]             = { form = "cat", melee = true, harm = true, builds = 1 },
  ["Claw"]              = { form = "cat", core = true, melee = true, harm = true, builds = 1 },
  ["Rake"]              = { form = "cat", melee = true, harm = true, builds = 1, debuff = 9, worth = 0.65 },
  ["Rip"]               = { form = "cat", melee = true, harm = true, spends = true, debuff = 12, worth = 0.8 },
  ["Ferocious Bite"]    = { form = "cat", melee = true, harm = true, spends = true },
  ["Shifting Power"]    = { form = "cat", core = true, self = true },
  ["Maul"]              = { form = "bear", melee = true, harm = true, queued = true },
  ["Swipe"]             = { form = "bear", melee = true, harm = true },
  ["Lacerate"]          = { form = "bear", melee = true, harm = true, debuff = 15, stacks = 5 },
  ["Primal Bite"]       = { form = "bear", melee = true, harm = true },
  ["Demoralizing Roar"] = { form = "bear", harm = true, mark = 30 },
  ["Growl"]             = { form = "bear", harm = true, offGcd = true },
  ["Enrage"]            = { form = "bear", buff = 10, offGcd = true },
  -- Both stop a cast, but have no `interrupt`: the engine would then send a cat into Bear Form for it,
  -- and the cast is over before the rage is there.
  ["Bash"]              = { form = "bear", melee = true, harm = true },
  ["Feral Charge"]      = { form = { "bear", "cat" }, harm = true, offGcd = true, cdTime = function(s) return s.form == "cat" and 30 or 15 end },
  ["Frenzied Regeneration"] = { form = "bear", self = true },
  ["Challenging Roar"]  = { form = "bear", harm = true },
}

-- One list out of several. A new table each time: RegisterProfile adds the racials to the one it gets.
local function join(...)
  local out = {}
  for _, list in ipairs({ ... }) do for _, entry in ipairs(list) do out[#out + 1] = entry end end
  return out
end

---------------------------------------------------------------------------
-- Everybody: buffs, forms, macros
---------------------------------------------------------------------------

-- What Gift of the Wild needs at its two ranks, and Rebirth at its five.
local function giftItem(s) return s.level >= 60 and 17026 or 17021 end
local SEEDS = { { 60, 17038, "Ironwood Seed" }, { 50, 17037, "Hornbeam Seed" }, { 40, 17036, "Ashwood Seed" }, { 30, 17035, "Stranglethorn Seed" }, { 20, 17034, "Maple Seed" } }
local function seed(s)
  for _, row in ipairs(SEEDS) do if s.level >= row[1] then return row[2], row[3] end end
end

local function giftReady(s) return s.inGroup and s:known("Gift of the Wild") and (s.itemCount(giftItem(s)) or 0) > 0 end

local MARK = { id = "mark", name = "Mark of the Wild", of = { "Mark of the Wild", "Gift of the Wild" },
  pick = function(s)
    if giftReady(s) then return "Gift of the Wild", "One cast for your whole group: more armor and more of everything, for an hour." end
    return "Mark of the Wild", "More armor and more of everything, for an hour."
  end,
  also = { "Mark of the Wild", "Gift of the Wild" },
  rows = {
    { "Mark of the Wild", "Always on yourself, and on every friend you meet. It lasts an hour." },
    { "Gift of the Wild", "In a group, from level 50: the same for everybody at once. It uses up an item from a reagent vendor." },
  },
  friend = function(s)
    if giftReady(s) then return "Gift of the Wild", "One cast for your whole group, for an hour." end
    return "Mark of the Wild", "More armor and more of everything, for an hour."
  end }

-- On yourself also in a group: Icy Veins and Warcraft Tavern keep it up all the time.
local THORNS = { id = "thorns", name = "Thorns", of = { "Thorns" },
  pick = function() return "Thorns", "Every enemy that hits you hurts itself. It lasts 10 minutes." end,
  rows = { { "Thorns", "Always on yourself. In a group also on the tank, who gets hit the most." } },
  -- outside a group you do not know what they are, and help everybody
  friend = function(s, who)
    if who.role == "tank" then return "Thorns", "The tank gets hit the most: each hit hurts the enemy." end
    if not s.inGroup or not who.role and who.class == "WARRIOR" then return "Thorns", "Enemies that hit them hurt themselves." end
  end }

-- A caster stands without a form in a fight, and no choice can say "none": so this one only explains.
local CASTER_FORM = { id = "form", name = "form", kind = "info",
  of = { "Moonkin Form", "Travel Form", "Dire Bear Form", "Bear Form", "Cat Form", "Aquatic Form" },
  pick = function(s)
    if s:known("Moonkin Form") then return "Moonkin Form", "In every fight: 10% more damage and much more armor." end
    if s:known("Travel Form") then return "Travel Form", "Between fights, outdoors: you run 40% faster. In a fight: no form." end
    return "Bear Form", "Only when an enemy beats on you: more health and armor. Else no form, your spells need none."
  end,
  rows = {
    { "Moonkin Form", "For damage, in every fight. You cannot heal in it: not when you are the healer." },
    { "Travel Form", "On the road, outdoors, from level 30: 40% faster." },
    { "Dire Bear Form", "When you cannot get away: much more health and armor." },
    { "Bear Form", "When you cannot get away: more health and armor." },
    { "Cat Form", "To sneak past enemies." },
    { "Aquatic Form", "In water: you swim faster and do not have to breathe." },
  },
  note = "Changing form costs mana, but it also frees you when something holds or slows you." }

-- The seed changes with the rank of Rebirth, so `supplies` cannot name it.
local SEED_TIP = { tip = true, needs = "Rebirth", fix = "Rebirth", label = "No seed for Rebirth",
  check = function(s)
    local id = seed(s)
    local count = s.inGroup and id and s.itemCount(id)
    return count == 0
  end,
  hint = function(s)
    local _, name = seed(s)
    return ("Buy a %s from a reagent vendor: with it you bring a dead friend back in the middle of a fight."):format(name or "seed")
  end }
local IDOL_TIP = { tip = true, slot = 18, minLevel = 18, label = "No idol", icon = "Interface\\Icons\\INV_Relics_IdolofRejuvenation",
  hint = "A Druid wears an idol where others have a wand. The quest for the water form gives your first one." }

local function named(s, key) return s.spells[key].name end
local PULL = { name = "CC Pull", about = "Starts the fight from far away.",
  body = function(s) return s:known("Wrath") and "#showtooltip\n/cast " .. named(s, "Wrath") or nil end }
local HEAL = { name = "CC Heal", about = "Heals the friend you point at, else the one you target, else yourself.",
  body = function(s)
    local key = s:known("Regrowth") and "Regrowth" or "Healing Touch"
    return s:known(key) and ("#showtooltip %s\n/cast [@mouseover,help,nodead][help,nodead][@player] %s"):format(named(s, key), named(s, key)) or nil
  end }
local TRAVEL = { name = "CC Travel", about = "The fast form: for the water when you swim, else for the road.",
  body = function(s)
    if not s:known("Travel Form") then return nil end
    return "#showtooltip\n/cast " .. (s:known("Aquatic Form") and "[swimming] " .. named(s, "Aquatic Form") .. "; " or "") .. named(s, "Travel Form")
  end }
-- Only a healer keeps it for himself: from the others it belongs to the healer (Icy Veins on its Balance and
-- Feral pages, Maxroll), and with the talent Dreamstate it works on both.
local function innervate(about, whom)
  return { name = "CC Innervate", about = about,
    body = function(s) return s:known("Innervate") and ("#showtooltip %s\n/cast %s %s"):format(named(s, "Innervate"), whom, named(s, "Innervate")) or nil end }
end
local INNERVATE_SELF = innervate("Innervate on yourself, whoever you target.", "[@player]")
local INNERVATE_GIVE = innervate("Innervate on the friend you point at, else the one you target, else yourself.", "[@mouseover,help,nodead][help,nodead][@player]")

local PREP = {
  { "Mark of the Wild" }, { "Gift of the Wild" }, { "Thorns" }, { "macro:CC Travel", "Travel Form" }, { "Aquatic Form" }, { "book:Revive" },
  { "book:Teleport: Moonglade" }, { "Rebirth" }, { "racial:prep" }, { "macro:CC Rest" }, { "item:bandage" }, { "item:hearth" },
}

local MILESTONES = {
  { level = 4, text = "Moonfire and Rejuvenation", hint = "Visit your trainer: damage that goes on by itself, and a heal that does the same.", icon = "Interface\\Icons\\Spell_Nature_StarFall" },
  { level = 10, text = "The quest for Bear Form", hint = "Ask your Druid trainer and do it at once: more health, more armor, and strikes that cost no mana.", icon = "Interface\\Icons\\Ability_Racial_BearForm" },
  { level = 14, text = "The quest to cure poison", hint = "Ask your Druid trainer. Do it when your road leads past it." },
  { level = 16, text = "The quest for Aquatic Form", hint = "A long trip. You swim faster, never have to breathe, and get your first idol.", icon = "Interface\\Icons\\Ability_Druid_AquaticForm" },
  { level = 20, text = "The quest for Cat Form", hint = "Ask your Druid trainer. It sends you to Moonglade: you can teleport there.", icon = "Interface\\Icons\\Ability_Druid_CatForm" },
  { level = 30, text = "Travel Form", hint = "40% faster outdoors: you do not need a mount yet.", icon = "Interface\\Icons\\Ability_Druid_TravelForm" },
  { level = 40, text = "Innervate and a second specialization", hint = "Innervate gives a lot of mana back. Your trainer sells a second set of talents for 50 gold." },
  { level = 44, text = "Barkskin", hint = "Costs nothing and works in every form: you take 20% less damage from weapons and claws.", icon = "Interface\\Icons\\Spell_Nature_StoneClawTotem" },
  { level = 50, text = "Your class quest for the Sunken Temple", hint = "It starts with A Better Ingredient. Learn to put animals to sleep first: your trainer teaches it." },
}

local READ = "2026-12-30"
local FACTS = { site = "foreverchanges.pro", for_ = "spells, levels and talents", read = READ, updated = "2026-12-22", url = "https://foreverchanges.pro/spellbook/druid" }
local TAVERN = { site = "Warcraft Tavern", for_ = "leveling, all specs", read = READ, url = "https://www.warcrafttavern.com/forever/guides/druid-leveling/" }
local MAXROLL = { site = "Maxroll", for_ = "level 60, all specs", read = READ, updated = "2026-12-30", url = "https://maxroll.gg/wow-forever/class-guides/druid-endgame-guide" }
local MAXROLL_LEVELING = { site = "Maxroll", for_ = "leveling, all specs", read = READ, updated = "2026-12-08", url = "https://maxroll.gg/wow-forever/class-guides/druid-leveling-guide" }

---------------------------------------------------------------------------
-- Feral
--   1-9    no form: Wrath, Moonfire, your weapon
--   10-19  the same to pull, then fight as a bear
--   20+    cat for one enemy, bear for several, for an elite, and as the tank
---------------------------------------------------------------------------

-- Bear or cat now. In a fight a bear stays one: a change costs more than half of your base mana.
local function asBear(s)
  if not s:known("Bear Form") and not s:known("Dire Bear Form") then return false end
  if s.role == "tank" or not s:known("Cat Form") then return true end
  if s.form == "bear" and (s.inCombat or s.inGroup) then return true end
  if s.inGroup or s.manaLevel == "low" then return false end
  return s:enemies() >= 2 or s.target ~= nil and s.target.elite == true
end
local function asCat(s) return s:known("Cat Form") and not asBear(s) end
local function bearKey(s) return s:known("Dire Bear Form") and "Dire Bear Form" or "Bear Form" end

-- Your spells come before the bear only until level 20: a cat sneaks up instead.
local function spellsFirst(s) return not s:known("Cat Form") and s.inMelee ~= true and not (s.role == "tank" and s.inGroup) end
local function noForms(s) return not asBear(s) and not asCat(s) end

-- Four combo points while leveling, all five at 60 (Icy Veins, Warcraft Tavern, Method).
local function enoughPoints(s) return s:comboPoints() >= (s.level >= 60 and 5 or 4) end
-- Rip pays only over its whole time. Icy Veins would drop it for Ferocious Bite once you have Predatory
-- Discipline, Warcraft Tavern puts it first; on an enemy that lasts, all of them use it.
local function ripPays(s) return s:known("Rip") and s:worthDot("Rip") end
-- With Predatory Discipline a bite hits harder for energy it does not use up: Icy Veins, Warcraft Tavern
-- and Method wait for 70. Not on an enemy that is about to die, and not when the energy is hidden. A free
-- bite needs only what it adds: 35 or 40 by build (Icy Veins alone).
local function biteNow(s)
  if s:lit("Ferocious Bite") == true and s:powerAtLeast(40) ~= false then return true end
  if (s:talent("Predatory Discipline") or 0) == 0 or s:powerAtLeast(70) ~= false then return true end
  return s.killTime ~= nil and not tough(s) and s:timeOnTarget() > s.killTime * 0.7
end
-- Hidden energy: too little for Shred means under 60, and then 40 more is never wasted.
local function lowEnergy(s)
  if s.power then return s.power < 50 end
  return s:powerAtLeast(60) == false
end
-- An enemy that fights somebody else shows you its back.
-- Shred only with Shredding Attacks (Icy Veins and Method at 60): without that talent Claw does more for its energy.
local function shreds(s) return s.inGroup and s.tanking == false and (s:talent("Shredding Attacks") or 0) >= 3 end

-- Without this Enrage, which needs no enemy, hides "It is dead" and "Pick an enemy".
local function foe(s) return s.target ~= nil and s.target.hostile and not s.target.dead end
-- Armor counts most when much hits you: then only at the start (Warcraft Tavern: careful with it).
local function enrages(s)
  return asBear(s) and foe(s) and s:buff("Enrage") ~= true
    and (s.fightTime < 10 or not tough(s) and s:enemies() < 2 and s:powerAtLeast(15) == false)
end
-- One roar reaches all enemies near you, but the timers are kept per enemy: so by your last roar in this
-- fight. The price: an enemy that joins later waits for the next one.
local function roarOver(s)
  return asBear(s) and s.inMelee ~= false and s:sinceCast("Demoralizing Roar") >= math.min(27, s.fightTime + 3)
end

local FERAL_OPENER = {
  { spell = "Dire Bear Form", when = function(s) return asBear(s) and not spellsFirst(s) end, why = "First the bear: much more health and armor." },
  { spell = "Bear Form", when = function(s) return asBear(s) and not spellsFirst(s) and not s:known("Dire Bear Form") end, why = "First the bear: more health and armor." },
  -- before the pull it costs you no armor yet (Icy Veins; Method: 10 seconds before)
  { spell = "Enrage", form = "bear", when = function(s) return s.role == "tank" and s:buff("Enrage") ~= true end, why = "30 rage, but less armor for 10 seconds. So press it now, then pull." },
  { spell = "Faerie Fire", form = "bear", when = asBear, why = "Pulls from far away, and all your hits land harder." },
  { spell = "Feral Charge", form = "bear", when = function(s) return asBear(s) and s:inRange("Feral Charge") == true end, why = "You are on it at once, and it cannot move." },
  { spell = "Prowl", when = function(s) return asCat(s) and not s.inGroup end, why = "Hide, and walk up behind it." },
  { spell = "Ravage", when = asCat, why = "Your biggest hit. From behind, while you are hidden." },
  { spell = "Shred", stealth = true, when = function(s) return asCat(s) and not s:known("Ravage") end, why = "Your best first hit. From behind, while you are hidden." },
  -- never from hiding: it would show you to the enemy, and the hit from behind is lost
  { spell = "Faerie Fire", form = "cat", stealth = false, when = asCat, why = "All hits on it land harder." },
  { spell = "Rake", when = asCat, why = "It bleeds, and you have your first combo point." },
  { spell = "Claw", when = asCat, why = "Run in and hit it." },
  { spell = "Wrath", form = "none", when = function(s) return spellsFirst(s) and s:castsOnTarget("Wrath") < 2 end, why = "From far away: free hits before it reaches you." },
}

-- Two Wraths and Moonfire while it walks to you (Method, guided.news), then the bear.
local BEFORE_THE_BEAR = {
  { spell = "Wrath", form = "none", mana = "medium", when = function(s) return asBear(s) and spellsFirst(s) and s:castsOnTarget("Wrath") < 2 end,
    why = "It is still on its way: hit it once more." },
  { spell = "Moonfire", form = "none", mana = "medium", when = function(s) return asBear(s) and spellsFirst(s) and not s:debuffUp("Moonfire") end,
    why = "It goes on burning after you change into a bear." },
}
local WITHOUT_A_FORM = {
  { spell = "Moonfire", mana = "medium", when = function(s) return noForms(s) and not s:debuffUp("Moonfire") end, why = "It burns by itself for a while. Once for each enemy." },
  { spell = "Wrath", mana = "medium", when = noForms, why = "Your main attack, and it costs little." },
}

local BEAR = {
  { spell = "Feral Charge", form = "bear", when = function(s) return s.targetCasting == true and s:inRange("Feral Charge") == true end, why = "The enemy is casting: this stops it." },
  { spell = "Bash", form = "bear", when = function(s) return s.targetCasting == true and s.inMelee ~= false end, why = "The enemy is casting: this stuns it." },
  { spell = "Growl", form = "bear", when = function(s) return s.role == "tank" and s.inGroup and s.tanking == false end, why = "It hits somebody else: bring it back to you." },
  { spell = "Enrage", when = enrages, why = "30 rage, but less armor for 10 seconds. Best right at the start." },
  { spell = "Barkskin", form = "bear", when = function(s) return s.inMelee ~= false and (s:enemies() >= 2 or tough(s)) end,
    why = "Free: 20% less damage from weapons and claws for 15 seconds." },
  { spell = "Lacerate", always = true, when = function(s) return asBear(s) and s:stacks("Lacerate") >= 5 and s:debuffLeft("Lacerate") <= 3 end,
    why = "All five cuts are about to close: keep them open." },
  { spell = "Faerie Fire", form = "bear", mana = "medium", when = function(s) return asBear(s) and not s:debuffUp("Faerie Fire") end, why = "Takes armor away: all hits on it land harder." },
  { spell = "Demoralizing Roar", enemies = 3, when = roarOver, why = "All of them hit you softer for 30 seconds." },
  { spell = "Primal Bite", when = asBear, why = "Your strongest hit: each time it is ready." },
  -- After the bite: Maxroll and Method (December) against Icy Veins (4 November).
  { spell = "Demoralizing Roar", when = function(s)
      return roarOver(s) and (tough(s) or s:enemies() >= 2 or s.level < 20 and s.fightTime < 10)
    end, why = "Everything near you hits softer for 30 seconds." },
  -- Two enemies: Icy Veins swipes, Method cuts both in turn. One button is easier for a beginner.
  { spell = "Swipe", enemies = 2, when = asBear, why = function(s)
      if s:enemies() >= 4 then return "Hits three of them at once. Press Tab between two swipes, so that all stay on you." end
      return "Hits up to three enemies at once. Rage to spare? Add Maul."
    end },
  { spell = "Maul", when = function(s) return asBear(s) and (s.power or 0) >= 35 end, why = "Rage to spare: it goes with your next swing." },
  { spell = "Lacerate", always = true, when = asBear, why = function(s)
      local on = s:stacks("Lacerate")
      if on >= 5 then return "Five cuts are open: keep pressing it. Rage to spare? Add Maul." end
      return ("Cut %d of 5: each one makes the next hit harder."):format(on + 1)
    end },
  -- Before Lacerate: Maul (Method, Warcraft Tavern, guided.news), where Icy Veins would swipe. Not on
  -- several: it is cheaper than Swipe, and would eat the rage for it.
  { spell = "Maul", when = function(s) return asBear(s) and not s:known("Lacerate") and (s:enemies() < 2 or not s:known("Swipe")) end,
    why = "Puts your rage into your next swing." },
}

local CAT = {
  { spell = "Ravage", when = asCat, why = "Your biggest hit. From behind, while you are hidden." },
  { spell = "Faerie Fire", mana = "medium", form = "cat", when = function(s) return asCat(s) and tough(s) and not s:debuffUp("Faerie Fire") end,
    why = "Takes armor away: all hits on it land harder." },
  { spell = "Ferocious Bite", when = function(s)
      return asCat(s) and enoughPoints(s) and (not ripPays(s) or s:debuffLeft("Rip") >= 4) and biteNow(s)
    end, why = "Turns your combo points into one big hit." },
  -- It costs as much as a change of form: alone, one of those and a heal must be left after it
  { spell = "Shifting Power", mana = "medium", when = function(s) return asCat(s) and lowEnergy(s) and (s.inGroup or s.manaLevel == "high") end,
    why = "Turns mana into 40 energy. Keep some mana to heal." },
  -- Clearcasting makes the next strike free, and the dear one is worth the most then. At five points it
  -- waits for the bite, unless Rip has to come first.
  { spell = "Shred", when = function(s)
      return asCat(s) and s:lit("Shred") == true and s.tanking == false and (s:comboPoints() < 5 or ripPays(s) and s:debuffLeft("Rip") < 4)
    end, why = "It is free now: use it from behind." },
  { spell = "Rip", when = function(s) return asCat(s) and enoughPoints(s) and not s:debuffUp("Rip") end, why = "A strong bleed, for an enemy that lives long enough." },
  { spell = "Rake", when = function(s) return asCat(s) and s:comboPoints() < 5 and not s:debuffUp("Rake") end, why = "It bleeds for 9 seconds, and you get a combo point." },
  { spell = "Shred", when = function(s) return asCat(s) and shreds(s) and s:comboPoints() < 5 end,
    why = "Stand behind it: your best strike, and a combo point." },
  { spell = "Claw", when = function(s) return asCat(s) and not shreds(s) and (s:comboPoints() < 5 or not s:known("Ferocious Bite")) end, why = "A quick hit that gives you a combo point." },
  { spell = "Faerie Fire", mana = "medium", form = "cat", when = function(s) return asCat(s) and not s:debuffUp("Faerie Fire") end,
    why = "While your energy comes back: this costs mana, not energy." },
}

local FERAL_FILLER = {
  { label = "Wait", form = "cat", why = "Your energy comes back by itself, 10 each second. Your claws keep hitting." },
  { label = "Melee", form = "bear", why = "Every swing gives you rage for the next strike." },
  { label = "Melee", why = function(s) return s.manaLevel == "low" and "Mana low: finish it with your weapon." or "Hit it with your weapon: that costs nothing." end },
}

local FERAL_FORM = { id = "form", name = "form", kind = "info",
  of = { "Cat Form", "Dire Bear Form", "Bear Form", "Travel Form", "Aquatic Form" },
  pick = function(s)
    if asCat(s) then return "Cat Form", s.inGroup and "The tank gets hit, you do the damage." or "One enemy: the cat kills it fastest." end
    return bearKey(s), s.role == "tank" and "You are the tank: you need the health and the armor."
      or s:known("Cat Form") and "Several enemies, or a tough one: the bear can take it." or "For every fight until level 20: your strikes cost no mana."
  end,
  rows = {
    { "Cat Form", "From level 20: one enemy at a time, or damage in a group." },
    { "Dire Bear Form", "From level 40, instead of Bear Form: several enemies, a tough one, or when you are the tank." },
    { "Bear Form", "Every fight until level 20. After that: several enemies, a tough one, or when you are the tank." },
    { "Travel Form", "On the road, outdoors, from level 30: 40% faster." },
    { "Aquatic Form", "In water: you swim faster and do not have to breathe." },
  },
  note = "Buff and heal first, change form last: every change costs mana. Tank for a group? Type /coach spec Feral Tank." }

local function feralAdvice(s)
  if s.form == "cat" then return "Mana low: stay a cat. Your claws need energy, not mana." end
  if s.form == "bear" then return "Mana low: stay a bear. Your strikes need rage, not mana." end
  return "Mana low: finish it with your weapon, then drink."
end

local CAT_TIPS = {
  function(f, s)
    if s:known("Cat Form") and not s.inGroup and n(f, "Wrath") >= 3 and n(f, "Cat Form") + n(f, "Claw") + n(f, "Maul") + n(f, "Swipe") == 0 then
      return "Fight as a cat: it kills faster than your spells, and saves your mana."
    end
  end,
  function(f, s)
    if n(f, "Bear Form") + n(f, "Dire Bear Form") + n(f, "Cat Form") >= 4 then return "Each change of form costs a lot of mana. Pick one for the fight and stay in it." end
  end,
  function(f, s)
    if s:known("Ferocious Bite") and f.targets == 1 and n(f, "Claw") + n(f, "Rake") + n(f, "Shred") >= 6 and n(f, "Rip") + n(f, "Ferocious Bite") == 0 then
      return "Spend your combo points: Ferocious Bite when you have 4 or 5."
    end
  end,
  function(f, s)
    if f.targets == 1 and n(f, "Rake") > f.duration / 9 + 1 then return "Rake was still bleeding. Wait the full 9 seconds before the next one." end
  end,
  function(f, s)
    -- before your usual fight is known the ring asks for Rip as well
    if n(f, "Rip") >= 1 and s:known("Ferocious Bite") and s.killTime and s.killTime < 15 and f.duration < 15 and not f.elite then
      return "It died before Rip did its work: use Ferocious Bite in short fights."
    end
  end,
  function(f, s)
    -- two may have been the ring's
    if n(f, "Shifting Power") >= 3 and not s.inGroup and (f.endPct or 100) < 30 then return "Shifting Power ate your mana. Keep some to heal and to change form." end
  end,
}
local BEAR_TIPS = {
  function(f, s)
    if s:known("Maul") and not s:known("Cat Form") and n(f, "Wrath") >= 5 and n(f, "Maul") == 0 then return "Change into a bear when it reaches you: Maul costs no mana." end
  end,
  function(f, s)
    if s:known("Swipe") and f.targets >= 2 and n(f, "Maul") >= 3 and n(f, "Swipe") == 0 then return "Several enemies: Swipe hits up to three at once." end
  end,
  function(f, s)
    if s:known("Primal Bite") and n(f, "Maul") + n(f, "Lacerate") + n(f, "Swipe") >= 3 and n(f, "Primal Bite") < f.duration / 12 then
      return "Press Primal Bite each time it is ready: it is your strongest hit."
    end
  end,
  function(f, s)
    if s:known("Enrage") and f.duration > 15 and n(f, "Maul") + n(f, "Swipe") + n(f, "Lacerate") >= 2 and s:sinceCast("Enrage") > f.duration + 60 then
      return "Start with Enrage, just before the fight: 30 rage, once a minute."
    end
  end,
}

-- As a cat Wrath would take you out of the form: from then on Faerie Fire is the pull that works in all of them.
local FERAL_PULL = { name = "CC Pull", about = "Starts the fight from far away.",
  body = function(s)
    if s:known("Faerie Fire") and (s:known("Cat Form") or s.role == "tank") then return "#showtooltip\n/cast " .. named(s, "Faerie Fire") end
    return PULL.body(s)
  end }

local CAT_BAR = { { "Claw" }, { "Rake" }, { "Ferocious Bite" }, { "Rip" }, { "Shred" }, { "Ravage" }, { "Shifting Power" }, { "Faerie Fire" },
  { "Prowl" }, { "Feral Charge" }, { "Pounce" }, { "racial:fight" } }
local BEAR_BAR = { { "Maul" }, { "Swipe" }, { "Lacerate" }, { "Primal Bite" }, { "Faerie Fire" }, { "Demoralizing Roar" }, { "Enrage" },
  { "macro:CC Taunt", "Growl" }, { "Feral Charge" }, { "Bash" }, { "Frenzied Regeneration" }, { "Challenging Roar" } }
-- Your own main bar is gone while you are a bear, and the next pull may need Wrath: so it is the last of these.
local FERAL_PREP = {
  { "Mark of the Wild" }, { "Gift of the Wild" }, { "Thorns" }, { "macro:CC Travel", "Travel Form" }, { "Aquatic Form" }, { "book:Revive" },
  { "book:Teleport: Moonglade" }, { "Rebirth" }, { "macro:CC Rest" }, { "item:bandage" }, { "item:hearth" }, { "Wrath" },
}
-- No bar of its own for stealth: hidden, a cat keeps the bar of the cat, so a second list would overwrite the first.
local FERAL_BARS = {
  fight = { { "macro:CC Pull", "Wrath" }, { "Wrath" }, { "Moonfire" }, { "Cat Form" }, { "Dire Bear Form", "Bear Form" }, { "macro:CC Heal", "Regrowth", "Healing Touch" },
    { "Rejuvenation" }, { "Regrowth" }, { "Healing Touch" }, { "Entangling Roots" }, { "Faerie Fire" }, { "racial:fight" } },
  react = { { "Barkskin" }, { "Nature's Grasp" }, { "Growl" }, { "Bash" }, { "book:Dash" }, { "racial:react" }, { "item:healingpotion" },
    { "macro:CC Innervate", "Innervate" }, { "book:Abolish Poison", "book:Cure Poison" }, { "book:Remove Curse" }, { "book:Hibernate" }, { "book:Cower" } },
  prep = FERAL_PREP,
  forms = { cat = CAT_BAR, bear = BEAR_BAR },
}

-- The leveling build of Icy Veins; up to level 41 Warcraft Tavern takes the same 32 points.
local FERAL_LEVELING = { name = "Icy Veins: Feral leveling (9/32/10)",
  link = "https://www.icy-veins.com/wow-forever/druid-talent-calculator#tc-gggggjjjiionnpprttqsvwwssyyyyyzuBBBBBCCCCC111115544~70755-f7fd84eb" }
local FERAL_SOURCES = {
  { site = "Icy Veins", for_ = "Feral leveling", read = READ, updated = "2026-12-16", url = "https://www.icy-veins.com/wow-forever/feral-druid-leveling" },
  { site = "Icy Veins", for_ = "Feral at level 60", read = READ, updated = "2026-11-04", url = "https://www.icy-veins.com/wow-forever/feral-druid-melee-dps-and-tank-pve-rotation-cooldowns-abilities" },
  { site = "Warcraft Tavern", for_ = "Feral", read = READ, url = "https://www.warcrafttavern.com/forever/guides/feral-druid/" },
  TAVERN, MAXROLL_LEVELING, MAXROLL, FACTS,
}
local FERAL_MILESTONES = join(MILESTONES, {
  { level = 24, text = "Rake and Ferocious Bite", hint = "The cat is complete: strikes give combo points, and the bite spends them.", icon = "Interface\\Icons\\Ability_Druid_FerociousBite" },
  { level = 32, text = "Ravage", hint = "Your new first hit: hide as a cat, walk up behind it, and strike.", icon = "Interface\\Icons\\Ability_Druid_Ravage" },
  { level = 36, text = "Pounce and Frenzied Regeneration", hint = "The first stuns from hiding. The second turns a bear's rage into health: press it with much rage." },
  { level = 40, text = "Dire Bear Form", hint = "Replaces Bear Form: far more armor and health. Put it on the same key.", icon = "Interface\\Icons\\Ability_Racial_BearForm" },
})

ns.RegisterProfile({
  class = "DRUID", spec = "Feral", default = true, role = "damage",
  -- Not "energy": then the coach forgets your mana in a fight, and a cat has to watch it for
  -- Shifting Power and for the way back into the form. Rage and energy are read by form anyway.
  power = "mana",
  freeDamage = "melee swings",
  mana = { low = 30, medium = 60 },   -- a change of form and one heal have to stay possible
  sources = FERAL_SOURCES,
  spells = Kit.spells(BASE, FERAL),
  opener = FERAL_OPENER,
  priority = join(BEFORE_THE_BEAR, BEAR, CAT, WITHOUT_A_FORM),
  filler = FERAL_FILLER,
  choices = { MARK, THORNS, FERAL_FORM },
  checklist = { SEED_TIP, IDOL_TIP,
    { tip = true, label = "Are you the tank?", check = function(s) return s.inGroup and s.form == "bear" end, fix = bearKey,
      hint = "Then type /coach spec Feral Tank: the coach lets you pull, and keeps you a bear. /coach spec auto brings this back." } },
  advice = { low = feralAdvice, medium = function(s)
    if s.form == "bear" then return "Mana half: your strikes need rage, not mana." end
    if s.form ~= "cat" then return "Mana half: only your main attack." end
    return s.inGroup and "Mana half: stay a cat, each change of form costs a lot." or "Mana half: save the rest for a heal and your next change of form."
  end },
  tips = join(CAT_TIPS, BEAR_TIPS),
  macros = { FERAL_PULL, HEAL, TRAVEL, INNERVATE_GIVE },
  -- One fixed list cannot walk through three forms: out of a fight the key pulls, in it it claws. No `attack`:
  -- a swing from hiding shows you to the enemy, and the first hit that needs stealth is lost.
  smart = { pull = true, combat = "Claw" },
  bars = FERAL_BARS,
  milestones = FERAL_MILESTONES,
  builds = {
    FERAL_LEVELING,
    -- The points of the link on Icy Veins' page (13 December), in an order you can take them in: its own is not.
    { name = "Icy Veins: level 60 cat and bear (8/33/10)", points = {
      { 10, 14, "Ferocity" }, { 15, 17, "Feral Instinct" }, { 18, 19, "Feral Swiftness" }, { 20, 20, "Feral Charge" }, { 21, 22, "Savage Fury" },
      { 23, 24, "Sharpened Claws" }, { 25, 25, "Lacerate" }, { 26, 26, "Predatory Discipline" }, { 27, 29, "Predatory Strikes" }, { 30, 30, "Leader of the Pack" },
      { 31, 32, "Natural Instinct" }, { 33, 35, "Thick Hide" }, { 36, 40, "Rend and Tear" }, { 41, 41, "Primal Bite" }, { 42, 42, "Shifting Power" },
      { 43, 47, "Heart of the Wild" }, { 48, 52, "Naturalist" }, { 53, 57, "Genesis" }, { 58, 58, "Nature's Majesty" }, { 59, 60, "Nature's Reach" } } },
    -- the same: Icy Veins' points, in an order that works
    { name = "Icy Veins: level 60 cat only (8/33/10)", points = {
      { 10, 14, "Ferocity" }, { 15, 16, "Feral Swiftness" }, { 17, 19, "Furor" }, { 20, 22, "Shredding Attacks" }, { 23, 24, "Savage Fury" }, { 25, 26, "Sharpened Claws" },
      { 27, 27, "Feral Charge" }, { 28, 28, "Predatory Discipline" }, { 29, 30, "Blood Frenzy" }, { 31, 33, "Predatory Strikes" }, { 34, 34, "Leader of the Pack" },
      { 35, 36, "Natural Instinct" }, { 37, 41, "Rend and Tear" }, { 42, 42, "Shifting Power" }, { 43, 47, "Heart of the Wild" }, { 48, 52, "Naturalist" },
      { 53, 57, "Genesis" }, { 58, 59, "Nature's Majesty" }, { 60, 60, "Nature's Reach" } } },
  },
})

ns.RegisterProfile({
  class = "DRUID", spec = "Feral Tank", role = "tank",
  freeDamage = "melee swings",
  mana = { low = 30, medium = 60 },
  sources = FERAL_SOURCES,
  spells = Kit.spells(BASE, FERAL),
  opener = FERAL_OPENER,
  priority = join(BEFORE_THE_BEAR, BEAR, WITHOUT_A_FORM),
  filler = FERAL_FILLER,
  choices = { MARK, THORNS, FERAL_FORM },
  checklist = { SEED_TIP, IDOL_TIP },
  advice = { low = feralAdvice, medium = feralAdvice },
  tips = join(BEAR_TIPS, {
    function(f, s)
      if s.inGroup and s:known("Demoralizing Roar") and f.targets >= 2 and f.duration > 15 and n(f, "Demoralizing Roar") == 0 then
        return "Use Demoralizing Roar on a group of enemies: all of them hit you softer."
      end
    end,
    function(f, s)
      if s:known("Barkskin") and f.duration > 25 and (f.elite or f.targets >= 2) and n(f, "Barkskin") == 0 then return "Press Barkskin early: it is free, and back after a minute." end
    end,
  }),
  macros = { FERAL_PULL, HEAL, TRAVEL, INNERVATE_GIVE,
    { name = "CC Taunt", about = "Growl at the enemy you point at, else at your target.",
      body = function(s) return s:known("Growl") and ("#showtooltip %s\n/cast [@mouseover,harm,nodead][] %s"):format(named(s, "Growl"), named(s, "Growl")) or nil end } },
  -- Swipe holds every enemy near you and has no cooldown to stand still on; Primal Bite keeps its own key.
  smart = { attack = true, pull = true, combat = "Swipe" },
  bars = FERAL_BARS,
  milestones = FERAL_MILESTONES,
  builds = {
    -- Icy Veins (13 December), Maxroll (22 December) and Method (11 December) have the same 51 points; the
    -- order is one you can level in.
    { name = "Icy Veins: bear tank (0/41/10)", points = {
      { 10, 14, "Ferocity" }, { 15, 16, "Feral Swiftness" }, { 17, 19, "Feral Instinct" }, { 20, 22, "Thick Hide" }, { 23, 25, "Shredding Attacks" },
      { 26, 27, "Savage Fury" }, { 28, 29, "Sharpened Claws" }, { 30, 30, "Feral Charge" }, { 31, 31, "Lacerate" }, { 32, 34, "Predatory Strikes" },
      { 35, 35, "Leader of the Pack" }, { 36, 40, "Rend and Tear" }, { 41, 41, "Primal Bite" }, { 42, 46, "Natural Reaction" }, { 47, 48, "Natural Instinct" },
      { 49, 49, "Predatory Discipline" }, { 50, 50, "Shifting Power" }, { 51, 55, "Heart of the Wild" }, { 56, 60, "Naturalist" } } },
    FERAL_LEVELING,
  },
})

---------------------------------------------------------------------------
-- Balance and Restoration: the spells they share. In a group Restoration heals.
---------------------------------------------------------------------------

local function heals(s) return s.role == "heal" and s.inGroup end
local function fights(s) return not heals(s) end
local function alone(s) return not s.inGroup end
-- alone, in a fight that is long enough for it
local function innervatesSelf(s) return alone(s) and (tough(s) or s:enemies() >= 2) end

local CASTERS = Kit.spells(BASE, {
  ["Insect Swarm"] = { form = CASTER, core = true, harm = true, debuff = lasting(12, 2) },
  ["Hurricane"]    = { form = CASTER, core = true, harm = true, channel = 10 },
})

-- Each Wrath makes the next two Starfires faster, for 15 seconds. The coach counts your casts on this enemy.
local function eclipse(s)
  return (s:talent("Eclipse") or 0) >= 3 and s:sinceCast("Wrath") < 15 and s:castsOnTarget("Starfire") < 2 * s:castsOnTarget("Wrath")
end
-- Three while leveling (Icy Veins, on both caster pages), five at 60 (Icy Veins, Warcraft Tavern; Method says four).
local function stormy(s) return fights(s) and s:enemies() >= (s.level >= 60 and 5 or 3) and (s.manaLevel == "high" or s:lit("Hurricane") == true) end
-- With all of Starlight Wrath it costs half. In a group others take the hits, so your staff is no help.
local function wrathPays(s) return fights(s) and (s.manaLevel ~= "low" or s.inGroup or (s:talent("Starlight Wrath") or 0) >= 5) end

local function eachOf(line) return function(s) return s:enemies() >= 2 and line .. " Then press Tab and do the same to the next one." or line .. " Once for each enemy." end end

local CASTER_REACT = {
  -- A damage dealer in a group gives it away: the ring cannot see who needs it, so the line under it says so
  { spell = "Innervate", when = function(s)
      if heals(s) then return s.manaLevel ~= "high" end
      return s.manaLevel == "low" and innervatesSelf(s)
    end, why = "On yourself: a lot of mana comes back in 20 seconds. Ready again in 6 minutes." },
  { spell = "Nature's Grasp", enemies = 2, when = function(s) return alone(s) and s.tanking ~= false end, why = "Two on you: the next one that hits you gets stuck in roots. Step away from it." },
  { spell = "Barkskin", enemies = 2, when = alone, why = "20% less damage from weapons and claws, and hits no longer slow your casts." },
}
local CASTER_ROUND = {
  { spell = "Barkskin", when = stormy, why = "Before the big storm: hits no longer slow your casts." },
  -- So many: the storm alone (Warcraft Tavern, Maxroll). Fewer: first what burns by itself (Icy Veins)
  { spell = "Hurricane", enemies = 5, when = stormy, why = "So many: the storm hits them all. Stand still until it is over." },
  -- Insect Swarm first: Icy Veins, Maxroll. Method starts with Moonfire on one enemy; the difference is tiny.
  { spell = "Insect Swarm", mana = "medium", when = function(s) return fights(s) and not s:debuffUp("Insect Swarm") end, why = eachOf("Damage by itself, and the enemy hits less often.") },
  { spell = "Moonfire", mana = "medium", when = function(s) return fights(s) and not s:debuffUp("Moonfire") end, why = eachOf("It burns by itself for a while.") },
  { spell = "Hurricane", when = stormy, why = "The storm hits them all. Stand still until it is over." },
}
local WRATH = { spell = "Wrath", when = wrathPays, why = "Your main attack, and it costs little." }
local CASTER_MELEE = { label = "Melee", why = function(s)
  return s.manaLevel == "low" and "Mana low: finish it with your weapon." or "Hit it with your weapon: that costs nothing."
end }
-- Icy Veins, on both caster pages: heal yourself before the pull. No other guide says it.
local HEAL_FIRST = { spell = "Rejuvenation", mana = "high", when = function(s) return alone(s) and not s:known("Moonkin Form") and s:hotLeft("Rejuvenation") < 3 end,
  why = "On yourself: it heals you while the enemy hits you." }
local OPEN_WRATH = { spell = "Wrath", why = function(s)
  return "From as far as you can: a free hit." .. (s:known("Moonfire") and " Other players around? Moonfire, it is faster." or "")
end }

-- The same conditions as on the ring, so that the line under it never says something else.
local CASTER_ADVICE = {
  low = function(s)
    if heals(s) then return "Mana low: heal only who is in danger. Stop casting for 5 seconds, and your mana comes back faster." end
    if innervatesSelf(s) and s:known("Innervate") and s:ready("Innervate") ~= false then return "Mana low: Innervate on yourself." end
    return wrathPays(s) and "Mana low: only Wrath, then your weapon." or "Mana low: finish it with your weapon, then drink."
  end,
  medium = function(s)
    if heals(s) then return "Mana half: heals that work over time save mana." end
    if s.inGroup and s:known("Innervate") and s:ready("Innervate") ~= false then
      return (s:talent("Dreamstate") or 0) >= 5 and "Mana half: give the healer Innervate. You get all of it too." or "Mana half: give the healer Innervate. It brings a lot of mana back."
    end
    return s:known("Moonfire") and "Mana half: cast Moonfire again only when the last one is gone." or "Mana half: keep some for a heal."
  end,
}
local function moonfireTip(f, s)
  -- with less mana at the start the ring itself leaves it out
  if fights(s) and s:known("Moonfire") and n(f, "Moonfire") + n(f, "Hurricane") == 0 and f.duration > 12 and (f.startPct or 0) >= 60 then
    return "Use Moonfire early on every enemy: it burns while you cast."
  end
end
-- Spells that are right only sometimes, and would hold up the smart key
local CASTER_SMART = { skip = { ["Barkskin"] = true, ["Nature's Grasp"] = true, ["Innervate"] = true, ["Hurricane"] = true } }

local CASTER_REACT_BAR = { { "Barkskin" }, { "Nature's Grasp" }, { "Entangling Roots" }, { "macro:CC Heal", "Regrowth" }, { "Rejuvenation" }, { "Regrowth" },
  { "Healing Touch" }, { "macro:CC Innervate", "Innervate" }, { "racial:react" }, { "item:healingpotion" }, { "item:manapotion" }, { "Dire Bear Form", "Bear Form" } }

ns.RegisterProfile({
  class = "DRUID", spec = "Balance",
  freeDamage = "melee swings",
  sources = {
    { site = "Icy Veins", for_ = "Balance leveling", read = READ, updated = "2026-11-26", url = "https://www.icy-veins.com/wow-forever/balance-druid-leveling" },
    { site = "Icy Veins", for_ = "Balance at level 60", read = READ, updated = "2026-11-04", url = "https://www.icy-veins.com/wow-forever/balance-druid-ranged-dps-pve-rotation-cooldowns-abilities" },
    { site = "Warcraft Tavern", for_ = "Balance", read = READ, url = "https://www.warcrafttavern.com/forever/guides/balance-druid/" },
    TAVERN, MAXROLL_LEVELING, MAXROLL, FACTS,
  },
  spells = Kit.spells(CASTERS, { ["Starfire"] = { form = CASTER, core = true, harm = true } }),
  opener = {
    { spell = "Moonkin Form", why = "10% more damage and much more armor. Stay in it." },
    HEAL_FIRST,
    OPEN_WRATH,
  },
  priority = join({
    { spell = "Moonkin Form", mana = "high", why = "10% more damage and much more armor. Stay in it." },
  }, CASTER_REACT, CASTER_ROUND, {
    -- Without Eclipse it is too slow, unless it is free: Icy Veins and Warcraft Tavern
    { spell = "Starfire", when = function(s) return s:lit("Starfire") == true end, why = "It is free now: your biggest spell." },
    { spell = "Starfire", mana = "medium", when = eclipse, why = "Your last Wrath made it faster: two of these after each Wrath." },
    WRATH,
  }),
  filler = { CASTER_MELEE },
  choices = { MARK, THORNS, CASTER_FORM },
  checklist = { SEED_TIP, IDOL_TIP },
  advice = CASTER_ADVICE,
  tips = {
    function(f, s)
      if f.targets == 1 and n(f, "Moonfire") > f.duration / 12 + 1 then return "Moonfire was still burning. Cast it again only when it is gone: it costs a lot." end
    end,
    function(f, s)
      if f.targets == 1 and n(f, "Insect Swarm") > f.duration / 12 + 1 then return "Let Insect Swarm run out before you cast it again." end
    end,
    function(f, s)
      if n(f, "Starfire") >= 2 and s:talent("Eclipse") ~= nil and s:talent("Eclipse") < 3 and (f.endPct or 100) < 40 then
        return "Starfire is slow and costly until you have all of the talent Eclipse: use Wrath."
      end
    end,
    function(f, s)
      if (s:talent("Eclipse") or 0) >= 3 and n(f, "Starfire") > 2 * n(f, "Wrath") + 1 then return "One Wrath first, then two Starfires: each Wrath makes the next two faster." end
    end,
    function(f, s)
      if n(f, "Hurricane") >= 1 and f.targets < 3 and not s.inGroup then return "Hurricane costs a lot of mana: keep it for three enemies or more." end
    end,
    moonfireTip,
  },
  macros = { PULL, HEAL, TRAVEL, INNERVATE_GIVE },
  smart = CASTER_SMART,
  bars = {
    fight = { { "macro:CC Pull", "Wrath" }, { "Wrath" }, { "Insect Swarm" }, { "Moonfire" }, { "Starfire" }, { "Hurricane" }, { "Moonkin Form" }, { "Faerie Fire" }, { "racial:fight" } },
    react = CASTER_REACT_BAR, prep = PREP,
  },
  milestones = join(MILESTONES, {
    { level = 40, text = "Hurricane", hint = "For three enemies or more, with much mana. Stand still while it rages.", icon = "Interface\\Icons\\Spell_Nature_Cyclone" },
  }),
  builds = {
    { name = "Icy Veins: Balance leveling (33/0/18)", link = "https://www.icy-veins.com/wow-forever/druid-talent-calculator#tc-0000055244722118AAAAADDD1113cddd3aa999f99CCHCCCBBBB~71139-3690ff24" },
    -- Icy Veins and Maxroll have the same 51 points; the order is Maxroll's, the one of the link cannot be taken
    { name = "Maxroll: Balance at level 60 (36/0/15)", points = {
      { 10, 14, "Starlight Wrath" }, { 15, 16, "Nature's Reach" }, { 17, 18, "Moon and Stars" }, { 19, 20, "Nature's Majesty" }, { 21, 21, "Nature's Splendor" },
      { 22, 24, "Moonglow" }, { 25, 28, "Vengeance" }, { 29, 29, "Insect Swarm" }, { 30, 30, "Vengeance" }, { 31, 31, "Nature's Grace" }, { 32, 34, "Eclipse" },
      { 35, 39, "Dreamstate" }, { 40, 40, "Moonkin Form" }, { 41, 45, "Nature's Focus" }, { 46, 50, "Naturalist" }, { 51, 53, "Reflection" },
      { 54, 58, "Genesis" }, { 59, 60, "Heart of the Wild" } } },
  },
})

-- Swiftmend heals only somebody who has one of these from you, and leaves it running.
local function healsRunning(s) return s:hotLeft("Rejuvenation") > 0 or s:hotLeft("Regrowth") > 0 end
local function onTank(s) return s.friend ~= nil and s.friend.role == "tank" end
-- Out of a fight only the tank gets a heal, just before he pulls: nobody else needs one yet.
local function healNow(s) return s.inCombat or onTank(s) end
-- Its 2 seconds of casting are the margin: it lands when the last one is over.
local function regrowthOver(s) return s.inCombat and s:hotLeft("Regrowth") < 2 end
local REGROWTH_WHY = "Heals now, and goes on healing for a while."

ns.RegisterProfile({
  class = "DRUID", spec = "Restoration", role = "heal",
  freeDamage = "melee swings",
  sources = {
    { site = "Icy Veins", for_ = "Restoration leveling", read = READ, updated = "2026-11-04", url = "https://www.icy-veins.com/wow-forever/restoration-druid-leveling" },
    { site = "Icy Veins", for_ = "Restoration at level 60", read = READ, updated = "2026-11-04", url = "https://www.icy-veins.com/wow-forever/restoration-druid-healer-pve-rotation-cooldowns-abilities" },
    { site = "Warcraft Tavern", for_ = "Restoration", read = READ, url = "https://www.warcrafttavern.com/forever/guides/restoration-druid/" },
    TAVERN, MAXROLL_LEVELING, MAXROLL, FACTS,
  },
  spells = Kit.spells(CASTERS, {
    ["Swiftmend"]          = { form = "none", core = true, self = true },
    ["Wild Growth"]        = { form = "none", core = true, self = true },
    ["Nature's Swiftness"] = { form = "none", self = true, offGcd = true },
    ["Tranquility"]        = { form = "none", core = true, self = true, channel = 10 },
  }),
  opener = { HEAL_FIRST, { spell = "Wrath", when = fights, why = OPEN_WRATH.why } },
  priority = join(CASTER_REACT, {
    -- Fewer hits on the tank (Icy Veins, Method). Only with much mana: your heals come first.
    { spell = "Insect Swarm", mana = "high", when = function(s) return heals(s) and s.target.elite == true and not s:debuffUp("Insect Swarm") end,
      why = "It hits the tank less often. Then back to healing." },
  }, CASTER_ROUND, { WRATH }),
  filler = {
    { label = "Heal", when = heals, why = function(s)
        local many = s:known("Wild Growth") and "Wild Growth" or s:known("Tranquility") and "Tranquility"
        return "Click the player who gets hurt: I say which heal." .. (many and " Three or more hurt? " .. many .. "." or "")
      end },
    CASTER_MELEE,
  },
  support = {
    -- At 60 Regrowth goes first (Maxroll, Icy Veins; Warcraft Tavern on the tank). While leveling Rejuvenation
    -- (Icy Veins, Maxroll): it is the cheap one. Neither before the last one is over: with the talent Bloom
    -- it heals once more when it ends by itself.
    { spell = "Regrowth", minLevel = 60, when = regrowthOver, why = REGROWTH_WHY },
    { spell = "Rejuvenation", when = function(s) return healNow(s) and s:hotLeft("Rejuvenation") <= 0 end, why = "Heals them for a while, and you can go on at once." },
    -- Icy Veins: too good to save it. Maxroll: for emergencies. The ring cannot see who is hurt, so the text leaves it to you
    { spell = "Swiftmend", when = function(s) return s.inCombat and healsRunning(s) end, why = "Badly hurt? A big heal at once. Only a little hurt? Use Regrowth." },
    { spell = "Regrowth", when = regrowthOver, why = REGROWTH_WHY },
    -- Healing Touch is weak and dear once you have Regrowth (Icy Veins, Method; Warcraft Tavern still fills with it)
    { spell = "Regrowth", when = function(s) return s.inCombat end, why = function(s)
        -- its second rank comes at 18
        return s.level >= 18 and "Still hurt? A lower rank of Regrowth: the first one then goes on healing." or "Still hurt? Once more."
      end },
    { spell = "Healing Touch", when = function(s) return s.inCombat end, why = "Your big heal, for somebody who is badly hurt." },
  },
  choices = { MARK, THORNS, CASTER_FORM },
  checklist = { SEED_TIP, IDOL_TIP },
  advice = CASTER_ADVICE,
  tips = {
    function(f, s)
      if s:known("Regrowth") and n(f, "Healing Touch") >= 4 and n(f, "Regrowth") <= 1 then return "Healing Touch is slow and costly: start with Rejuvenation and Regrowth." end
    end,
    function(f, s)
      if s.inGroup and s:known("Swiftmend") and n(f, "Swiftmend") == 0 and n(f, "Rejuvenation") + n(f, "Regrowth") >= 4 then
        return "Use Swiftmend on somebody who has Rejuvenation: it heals at once, and the other heal goes on."
      end
    end,
    function(f, s)
      if s.inGroup and n(f, "Wild Growth") >= 2 and (f.endPct or 100) < 20 then return "Wild Growth costs a lot of mana: keep it for when three or more are hurt." end
    end,
    function(f, s)
      if s.inGroup and s:known("Innervate") and n(f, "Innervate") == 0 and f.duration > 40 and (f.endPct or 100) < 30 then
        return "Use Innervate on yourself when half your mana is gone, not at the end."
      end
    end,
    moonfireTip,
    function(f, s)
      if not s.inGroup and n(f, "Regrowth") >= 2 and n(f, "Rejuvenation") == 0 then return "Rejuvenation on yourself before the pull is cheaper than healing in the fight." end
    end,
  },
  macros = { PULL, HEAL, TRAVEL, INNERVATE_SELF,
    { name = "CC Emergency", about = "A big heal at once, every 3 minutes: for somebody who is about to die.",
      body = function(s)
        if not (s:known("Nature's Swiftness") and s:known("Healing Touch")) then return nil end
        return ("#showtooltip %s\n/stopcasting\n/cast %s\n/cast [@mouseover,help,nodead][help,nodead][@player] %s")
          :format(named(s, "Nature's Swiftness"), named(s, "Nature's Swiftness"), named(s, "Healing Touch"))
      end } },
  smart = CASTER_SMART,
  bars = {
    fight = { { "Rejuvenation" }, { "Regrowth" }, { "Swiftmend" }, { "Wild Growth" }, { "Healing Touch" }, { "macro:CC Pull", "Wrath" }, { "Wrath" }, { "Moonfire" },
      { "Insect Swarm" }, { "Hurricane", "Faerie Fire" }, { "macro:CC Heal" }, { "racial:fight" } },
    react = { { "macro:CC Emergency", "Nature's Swiftness" }, { "Tranquility" }, { "Barkskin" }, { "macro:CC Innervate", "Innervate" }, { "Nature's Grasp" }, { "Entangling Roots" },
      { "book:Abolish Poison", "book:Cure Poison" }, { "book:Remove Curse" }, { "racial:react" }, { "item:manapotion" }, { "item:healingpotion" }, { "Dire Bear Form", "Bear Form" } },
    prep = PREP,
  },
  milestones = join(MILESTONES, {
    { level = 12, text = "Regrowth", hint = "Heals at once and goes on for a while. Better than your first heal: put it next to it.", icon = "Interface\\Icons\\Spell_Nature_ResistNature" },
    { level = 30, text = "Tranquility", hint = "Heals your whole group while you stand still. Every 5 minutes.", icon = "Interface\\Icons\\Spell_Nature_Tranquility" },
  }),
  builds = {
    { name = "Warcraft Tavern: Restoration leveling (13/0/38)", link = "https://www.warcrafttavern.com/forever/tools/talent-calculator/druid#?t=C2222255544444aafaaabhhhgdddddeeepA2222266111a11C11111" },
    -- damage first, for who levels alone and wants to stay a healer
    { name = "Icy Veins: Restoration leveling alone (18/0/33)", link = "https://www.icy-veins.com/wow-forever/druid-talent-calculator#tc-00000AAAAADDD55442722118CCHCCCGKGGGGLMMMJJJOOOOOP11~70755-6b631983" },
    -- 49 of these 51 points are also in Maxroll's (22 December) and in Method's (13 December)
    { name = "Warcraft Tavern: Restoration at level 60 (13/0/38)", link = "https://www.warcrafttavern.com/forever/tools/talent-calculator/druid#?t=C222221111155544444aaaaabfeeehhhgmmmmmpA222226677444a" },
  },
})
