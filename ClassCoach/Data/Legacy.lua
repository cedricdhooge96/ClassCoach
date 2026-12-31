-- Legacy points: the perks, which to take in which order for what you like to do, and the
-- points that are easiest to earn next.
--
-- They belong to the account; every character may spend them again, 16 at most for now (the
-- game says the real number, so 16 stands nowhere in the code).
--
-- Sources, read 30 December 2026:
--   Numbers, ids and unlock rules: the client's own tables of build 1.60.1.71619 (wago.tools) and
--     Blizzard's "Get to Know the Legacy System". Some guides still show the beta's numbers
--     (Reinforce 20%, Working Overtime 10%, Master Chef 30%): the client says 40, 20 and 50%.
--   What to pick: Method (best way to spend, 9 October, beta; fastest way to earn, 21 December),
--     Icy Veins' leveling pages for Enhancement, Restoration Shaman and Subtlety, and, as support,
--     Spawnwise, Half-Baked Warcraft and TopBuilds. Icy Veins' and Warcraft Tavern's own Legacy
--     pages give the numbers and no advice.
--   What no page says is marked "own judgement" below.
local _, ns = ...

-- tree    which of the three trees; `trees` below has the game's number of each
-- node    the game's number of the perk. Never look one up by name: names are translated.
-- gate    points you must have spent in that tree first; needs = the perk that must be full first
-- does    what it does, for the page
-- forClass  the same, where the class changes the reason
local PERKS = {
  rested = { name = "Well Rested", tree = "adventure", node = 110301, spell = 1225478, max = 5, gate = 0,
    does = "Rested XP builds up to 20% faster and holds more. All five ranks open Talented." },
  thrill = { name = "Thrill of Adventure", tree = "adventure", node = 110296, spell = 1225472, max = 5, gate = 0,
    does = "Each kill gives back some health and mana, so you sit down less. Not in dungeons.",
    forClass = {
      MAGE = "Each kill gives back some mana and health, so you stop to drink less. Not in dungeons.",
      WARRIOR = "Each kill gives back some health, so you stop to eat less. Not in dungeons.",
      ROGUE = "Each kill gives back some health, so you stop to eat less. Not in dungeons.",
      WARLOCK = "Each kill gives back health and mana, and Life Tap turns that health into mana. Not in dungeons.",
      HUNTER = "Each kill gives back some health and mana. A kill by your pet may not count. Not in dungeons.",
    } },
  talented = { name = "Talented", tree = "adventure", node = 110298, spell = 1225474, max = 5, gate = 5, needs = "rested",
    does = "One talent point sooner for each rank. All five help until level 55; at 60 they do nothing." },
  guide = { name = "Field Guide", tree = "adventure", node = 110304, spell = 1225479, max = 3, gate = 5,
    does = "You can add to a camp again sooner. All three ranks open Frequent Flier." },
  medicine = { name = "Field Medicine", tree = "adventure", node = 110303, spell = 1225475, max = 2, gate = 5,
    does = "You can use a bandage again 5 seconds sooner for each rank. Not in dungeons." },
  alert = { name = "High Alert", tree = "adventure", node = 110305, spell = 1225477, max = 2, gate = 5,
    does = "You see enemies in stealth from further away. Not in battlegrounds." },
  flier = { name = "Frequent Flier", tree = "adventure", node = 110300, spell = 1225490, max = 1, gate = 10, needs = "guide",
    does = "Flights cost half and go faster, for good." },

  overtime = { name = "Working Overtime", tree = "professions", node = 110290, spell = 1225451, max = 5, gate = 0,
    does = "A better chance of a skill point when you craft, so nothing at 300. Some players say it does not work yet." },
  harvest = { name = "Bountiful Harvest", tree = "professions", node = 110291, spell = 1225435, max = 5, gate = 0,
    does = "Up to twice the chance of Scarce materials. Look at the auction house first: they may sell for little." },
  bartering = { name = "Bartering", tree = "professions", node = 110286, spell = 1225459, max = 2, gate = 5,
    does = "Vendors ask up to 10% less. Both ranks open Dedicated Study." },
  bonus = { name = "Performance Bonus", tree = "professions", node = 110292, spell = 1225456, max = 3, gate = 5, needs = "harvest",
    does = "Sometimes double Merchant's Favor for a crate. If you never bring in crates, take Master Chef." },
  chef = { name = "Master Chef", tree = "professions", node = 110289, spell = 1225457, max = 5, gate = 5,
    does = "Sometimes an extra dish when you cook: 10% more chance for each rank." },
  lures = { name = "Luremaster", tree = "professions", node = 110293, spell = 1225455, max = 2, gate = 5,
    does = "Sometimes an extra fish while a lure is on your line." },
  study = { name = "Dedicated Study", tree = "professions", node = 110284, spell = 1225469, max = 1, gate = 10, needs = "bartering",
    does = "A button for once a day: a skill point in your lowest profession, or essences once all five are at 300." },

  gourmand = { name = "Gourmand", tree = "resourcefulness", node = 110313, spell = 1225499, max = 3, gate = 0,
    does = "Food buffs last up to twice as long. All three ranks open Permanence." },
  quick = { name = "The Quick and the Dead", tree = "resourcefulness", node = 110315, spell = 1225500, max = 2, gate = 0,
    does = "You run back to your body faster, and your buffs are free for a moment after you rise." },
  reinforce = { name = "Reinforce", tree = "resourcefulness", node = 110318, spell = 1225497, max = 5, gate = 0,
    does = "Your gear loses less when you die, so repairs cost less." },
  honor = { name = "For Great Honor", tree = "resourcefulness", node = 110319, spell = 1225501, max = 5, gate = 5,
    does = "2% more Honor for each rank." },
  diplomat = { name = "Diplomat", tree = "resourcefulness", node = 110314, spell = 1225485, max = 5, gate = 5,
    does = "2% more reputation for each rank." },
  permanence = { name = "Permanence", tree = "resourcefulness", node = 110316, spell = 1225502, max = 2, gate = 5, needs = "gourmand",
    does = "Your long group buffs and the buffs from a camp last up to twice as long." },
  reagents = { name = "Reagent Economy", tree = "resourcefulness", node = 110309, spell = 1225503, max = 1, gate = 10, needs = "quick",
    does = "Your spells no longer use up things you buy from a vendor.",
    forClass = {
      MAGE = "No more runes to buy for teleports and portals, and no Arcane Powder.",
      SHAMAN = "No more Ankhs to buy. One player says it fails for Shamans: check that yours is still there after use.",
      ROGUE = "No more Flash Powder to buy for Vanish. Poisons are probably not included.",
    } },
}

-- The orders, one entry per stretch of ranks: { perk, how many ranks }. Taken from top to bottom
-- every one of them passes the unlock rules (tests/engine/legacy.lua buys them rank by rank).
local ORDERS = {
  -- Method, Spawnwise and the three Icy Veins pages: Thrill of Adventure first. The pages then go on
  -- with Well Rested and Talented.
  few = { about = "Thrill of Adventure helps from its first rank, so it comes first while you have few points.",
    { "thrill", 5 }, { "rested", 5 }, { "talented", 5 }, { "medicine", 1 } },
  -- Icy Veins (Enhancement), Half-Baked Warcraft, TopBuilds
  pair = { about = "You have the 10 points for Well Rested and Talented together: five extra talent points until level 55.",
    { "rested", 5 }, { "talented", 5 }, { "thrill", 5 }, { "medicine", 1 } },
  -- The first 11 points: Method and Spawnwise. From which level (LATE, PAIR_ENDS), and the last 5: own judgement.
  lasting = { about = "Only perks that still help you at level 60, so a point you spend here never has to move.",
    { "thrill", 5 }, { "medicine", 2 }, { "guide", 3 }, { "flier", 1 }, { "quick", 2 }, { "gourmand", 3 } },
  -- Method for the first ten points; the last 6: own judgement
  rivals = { about = "Like leveling, and you see a Rogue or a Druid in stealth sooner.",
    { "rested", 5 }, { "talented", 5 }, { "alert", 2 }, { "thrill", 4 } },
  -- Method, Spawnwise
  trainee = { about = "Fights and travel first. Working Overtime comes last: some players say it does not work yet.",
    { "thrill", 5 }, { "guide", 3 }, { "medicine", 2 }, { "flier", 1 }, { "overtime", 5 } },
  traineeDone = { about = "All your professions are at 300, so Working Overtime is not on this list: it does nothing for you.",
    { "thrill", 5 }, { "guide", 3 }, { "medicine", 2 }, { "flier", 1 }, { "quick", 2 }, { "gourmand", 3 } },
  -- Own judgement, from parts of Method
  crafter = { about = "For a character that mostly crafts. Working Overtime is first because it opens the others.",
    { "overtime", 5 }, { "bartering", 2 }, { "chef", 3 }, { "study", 1 }, { "thrill", 5 } },
  -- The tree opens after five points, and only Bountiful Harvest can still be worth them: own judgement
  crafterDone = { about = "All your professions are at 300: Working Overtime does nothing for you. Bountiful Harvest opens the others too.",
    { "harvest", 5 }, { "bartering", 2 }, { "chef", 3 }, { "study", 1 }, { "thrill", 5 } },
  -- Spawnwise; the last 5: own judgement (Method says Thrill of Adventure helps farming at 60)
  gatherer = { about = "For gathering at level 60. Guides like it; players say Scarce materials sell for little.",
    { "harvest", 5 }, { "bartering", 2 }, { "bonus", 3 }, { "study", 1 }, { "thrill", 5 } },
  -- The same 16 points as Spawnwise; the order: own judgement
  group = { about = "Comfort for dungeons and raids. No Legacy perk makes you hit or heal harder.",
    { "quick", 2 }, { "gourmand", 3 }, { "permanence", 2 }, { "reinforce", 3 }, { "reagents", 1 }, { "reinforce", 2 }, { "diplomat", 3 } },
  groupPlain = { about = "Comfort for dungeons and raids. No Legacy perk makes you hit or heal harder.",
    { "quick", 2 }, { "gourmand", 3 }, { "permanence", 2 }, { "reinforce", 5 }, { "diplomat", 4 } },
  -- Spawnwise; Method names the same two main perks. Without reagents: own judgement
  battle = { about = "The first five points only open the way to the Honor and the reputation.",
    { "quick", 2 }, { "gourmand", 3 }, { "honor", 5 }, { "reagents", 1 }, { "diplomat", 5 } },
  battlePlain = { about = "The first five points only open the way to the Honor and the reputation.",
    { "quick", 2 }, { "gourmand", 3 }, { "honor", 5 }, { "diplomat", 5 }, { "permanence", 1 } },
  -- The three Adventure perks: Method and Spawnwise; the last 7 points: own judgement
  world = { about = "For fights with players out in the world. The first three perks do nothing in a battleground.",
    { "thrill", 5 }, { "alert", 2 }, { "medicine", 2 }, { "quick", 2 }, { "gourmand", 3 }, { "honor", 2 } },
}

local PAIR_ENDS = 50   -- own judgement: Well Rested and Talented are worth too little from here to be started
-- Without the points for both, they are not started from here on: a first character has about 9 points at
-- level 60 (Method), so Talented would mostly never open. Own judgement.
local LATE = 40
local FADE = 60   -- both are worth nothing from this level on
-- Classes whose everyday spells use something a vendor sells. A Warlock's Soul Shards are not sold. The stones
-- for Inferno and Ritual of Doom are (one source, Warcraft Tavern), but those two are cast too rarely for a point.
local BUYS = { MAGE = true, PRIEST = true, DRUID = true, PALADIN = true, ROGUE = true, SHAMAN = true }

-- Leveling. When both perks are full their list stays until they fade: another one would call ten good points wrong.
local function leveling(who, pair, lasting)
  local full = who.ranks.rested == PERKS.rested.max and who.ranks.talented == PERKS.talented.max
  if full and who.level < FADE then return pair end
  if who.level >= PAIR_ENDS then return lasting end
  if who.pair then return pair end
  return who.level >= LATE and who.ranks.rested == 0 and lasting or "few"
end

-- What a player can want. order(who) names the list. who = { level, class, pair, ranks, trained }
--   pair     Well Rested and Talented can both be filled with the points this character has
--   ranks    of every perk; 0 when the game does not say
--   trained  every profession of this character is at the top
local GOALS = {
  { id = "level", name = "Leveling", order = function(who) return leveling(who, "pair", "lasting") end },
  { id = "rivals", name = "Leveling on a PvP realm", order = function(who) return leveling(who, "rivals", "world") end },
  { id = "trainee", name = "Leveling and crafting", order = function(who)
    return who.trained and who.ranks.overtime < PERKS.overtime.max and "traineeDone" or "trainee"   -- full: those points did their work
  end },
  { id = "crafter", name = "Mostly crafting", order = function(who)
    return who.trained and who.ranks.overtime == 0 and "crafterDone" or "crafter"   -- started: its points already count for opening the tree
  end },
  { id = "gatherer", name = "Gathering at 60", order = function() return "gatherer" end },
  { id = "group", name = "Dungeons and raids at 60", order = function(who) return BUYS[who.class] and "group" or "groupPlain" end },
  { id = "battle", name = "Battlegrounds at 60", order = function(who) return BUYS[who.class] and "battle" or "battlePlain" end },
  { id = "world", name = "PvP in the open world", order = function() return "world" end },
}

-- The goal nobody picked yet, and why. A crafting goal is never picked: the perk it is about may not work.
local function auto(who)
  if who.level < 60 then return "level", "Picked for you: you are still leveling." end
  local gathers, main = 0, 0
  for _, p in ipairs(who.professions or {}) do
    if p.primary then
      main = main + 1
      if p.name == "Mining" or p.name == "Herbalism" or p.name == "Skinning" then gathers = gathers + 1 end
    end
  end
  if gathers == 2 and main == 2 then return "gatherer", "Picked for you: you are level 60 and both your professions gather." end
  return "group", "Picked for you: you are level 60."
end

---------------------------------------------------------------------------
-- Earning points: 65 challenges, one point each, once for the whole account
---------------------------------------------------------------------------

-- The achievement for skill 150 in each crafting profession; 225 and 300 are the next two numbers.
-- Gathering, Cooking, First Aid and Fishing give nothing.
local CRAFTS = { Alchemy = 62012, Blacksmithing = 62015, Enchanting = 62018, Engineering = 62021, Leatherworking = 62024, Tailoring = 62028 }
-- The achievements for level 25, 45 and 60 with a class
local CLASSES = {
  WARRIOR = { 61499, 61500, 61501 }, DRUID = { 61502, 61503, 61504 }, HUNTER = { 61989, 61992, 61993 }, MAGE = { 61994, 61995, 61996 },
  PALADIN = { 61997, 61998, 61999 }, PRIEST = { 62000, 62001, 62002 }, ROGUE = { 62003, 62004, 62005 }, SHAMAN = { 62006, 62007, 62008 },
  WARLOCK = { 62009, 62010, 62011 },
}
-- The least work first. That order is own judgement, built on Method's "fastest way to get points"
-- and Spawnwise. from = the level at which it makes sense; one you are too low for comes later.
--   craft = the skill to reach, tier = 1 to 3 in CRAFTS; reach = the level, tier in CLASSES
--   other = a second class; id = one achievement
local CHALLENGES = {
  { craft = 150, tier = 1, from = 10 },
  { reach = 25, tier = 1, from = 1 },
  { craft = 225, tier = 2, from = 20 },
  { id = 62031, from = 25, text = "Six dungeons for Novice Spelunker: %s, Ruins of Lordaeron, Wailing Caverns, The Deadmines, Shadowfang Keep and Excavation Site: Wetlands.",
    side = { Alliance = "Hall of Thanes", Horde = "Ragefire Chasm" } },
  { id = 62041, from = 25, text = "Rank 3 in PvP: battlegrounds bring you there. One guide counts about 40 of them.", pvp = true },
  { id = 62032, from = 40, text = "Ten dungeons for Experienced Spelunker: from City of Dalaran to Krol'dok Stronghold. Your Legacy window (Y) lists them." },
  { reach = 45, tier = 2, from = 26 },
  { craft = 300, tier = 3, from = 35 },
  { reach = 60, tier = 3, from = 46 },
  { other = true, from = 25, text = "Another class to level 25: a second character of the same class gives nothing." },
  -- Only week 4 is described by two sources; nobody describes week 10.
  { any = { 63340, 63341, 63342 }, from = 60, text = "The weekly PvP quests: Wizzik Dustfizz in Gadgetzan has them. Weeks 4, 7 and 10 give a point each. Week 4 is three matches of Arathi Basin.", pvp = true },
  { id = 62033, from = 55, text = "The dungeons of Master Spelunker: from Razorfen Downs to Stratholme. Your Legacy window (Y) lists them." },
  { id = 62382, from = 40, text = "Explore the whole world: easier with a fast mount." },
  { id = 62035, from = 60, text = "The raid Barrow Deeps: defeat eight bosses. The last ones are behind a locked door, so it takes more than one visit." },
  { id = 62042, from = 60, text = "Rank 7 in PvP.", pvp = true },
}   -- left out: the higher PvP ranks, the reputations and the later raids. The page shows three, and those are months of work.

-- Every achievement to ask the game about.
local ids = {}
for _, first in pairs(CRAFTS) do for i = 0, 2 do ids[#ids + 1] = first + i end end
for _, list in pairs(CLASSES) do for _, id in ipairs(list) do ids[#ids + 1] = id end end
for _, c in ipairs(CHALLENGES) do
  for _, id in ipairs(c.any or { c.id }) do ids[#ids + 1] = id end
end

ns.LegacyData = {
  trees = { professions = 1187, adventure = 1188, resourcefulness = 1189 },   -- the game's Constants.LegacyConsts
  treeNames = { professions = "Professions", adventure = "Adventure", resourcefulness = "Resourcefulness" },
  account = 2802,   -- the reward track whose level is the number of points your account earned
  perks = PERKS, orders = ORDERS, goals = GOALS, auto = auto,
  crafts = CRAFTS, classes = CLASSES, challenges = CHALLENGES, achievements = ids,
  topSkill = 300, fadeAt = FADE, fades = { "rested", "talented" },
  icon = "Interface\\Icons\\INV_Misc_Note_02",
  earn = "Every point is one challenge, once for your whole account: level 25, 45 and 60 with each class, a crafting profession at 150, 225 and 300, sets of dungeons, PvP ranks, three weekly PvP quests and raids.",
  -- its own 12 points are left out: the live client has no word for them yet (Warcraft Tavern on the rules)
  hardcore = "On a Hardcore realm: only points you earned in Hardcore count. It has 12 points of its own, which are not on this list yet.",
  sources = {
    { site = "Blizzard and the game's own data", for_ = "numbers and rules", read = "2026-12-30", updated = "2026-12-22" },
    { site = "Method", for_ = "what to take, written in the beta", read = "2026-12-30", updated = "2026-10-09" },
    { site = "Method", for_ = "how to earn points", read = "2026-12-30", updated = "2026-12-21" },
    { site = "Icy Veins", for_ = "what to take while leveling", read = "2026-12-30", updated = "2026-12-07" },
    { site = "Spawnwise", for_ = "what to take at 60", read = "2026-12-30", updated = "2026-12-23" },
  },
}
