-- What the leveling guides say to do when: milestones every class shares,
-- and where to quest and which dungeon fits your level. Class milestones live
-- in each profile (`milestones = { ... }`).
--
-- A milestone: { level, text, hint, icon, done = function(s) }
--   with `done`    it stays on the list from that level until it is done
--   without        it shows for that level and the next (the addon can't tell)
local _, ns = ...

local ICON = "Interface\\Icons\\"

-- From level 24 (dungeons) and 31 (zones) both sides go to the same places.
local function both(shared, own)
  for _, row in ipairs(shared) do own[#own + 1] = row end
  return own
end

-- { from, to, zones }, one row for each level: rows that overlapped made the coach
-- name the hardest zone. The names are the ones Icy Veins' 24 Forever leveling guides
-- give most for those levels (read 27 December 2026). None starts more than a level
-- below what Warcraft Tavern recommends, except Mount Hyjal (60; the guides say 58).
local ZONES = {
  { 31, 33, "Arathi Highlands or Stranglethorn Vale" }, { 34, 36, "Desolace or Dustwallow Marsh" },
  { 37, 40, "Stranglethorn Vale or Badlands" }, { 41, 44, "Riverglades or Tanaris" }, { 45, 47, "Tanaris or Searing Gorge" },
  { 48, 50, "The Hinterlands or Feralas" }, { 51, 54, "Un'Goro Crater or Felwood" },
  { 55, 57, "Winterspring or Western Plaguelands" }, { 58, 60, "Mount Hyjal or Winterspring" },
}

-- { from, to, dungeon (where it is) }. It starts at the later of two levels: where
-- those guides start sending you, and where the game's own group finder starts to
-- list it (Warcraft Tavern's dungeon page, same day), so you are never too low for
-- the one named. It ends where the group finder's range ends.
local DUNGEONS = {
  { 24, 32, "Blackfathom Deeps (Ashenvale)" }, { 27, 33, "Excavation Site: Wetlands" },
  { 31, 35, "City of Dalaran (Alterac Mountains)" }, { 31, 41, "Scarlet Monastery (Graveyard, then Library)" },
  { 35, 42, "The Drowned City (Stranglethorn Vale)" }, { 36, 46, "Scarlet Monastery (Armory, then Cathedral)" },
  { 39, 46, "Razorfen Downs (The Barrens)" }, { 41, 47, "Krol'dok Stronghold (Riverglades)" }, { 41, 51, "Uldaman (Badlands)" },
  { 45, 54, "Zul'Farrak (Tanaris)" }, { 47, 55, "Maraudon (Desolace)" }, { 48, 55, "Alcaz Prison (Dustwallow Marsh)" },
  { 51, 60, "Sunken Temple (Swamp of Sorrows)" }, { 53, 60, "Blackrock Depths" }, { 55, 60, "Lower Blackrock Spire" },
  { 55, 60, "Blackmaw Hold (Azshara)" }, { 58, 60, "Dire Maul (Feralas)" }, { 58, 60, "Scholomance (Western Plaguelands)" },
  { 58, 60, "Stratholme (Eastern Plaguelands)" }, { 58, 60, "Shaper's Terrace (Un'Goro Crater)" },
}

ns.JourneyData = {
  -- skip = { CLASS = true }: not for that class
  milestones = {
    { level = 10, text = "First talent point", icon = ICON .. "Ability_Marksmanship",
      hint = "You get one point per level. Press N to spend it: the talent to take glows and says Next.",
      -- done once you have spent a point or have none to spend; gone by level 12 if the game won't say
      done = function(s)
        local j = s.journey
        if s.level >= 12 or not j then return s.level >= 12 end
        return j.talentPoints == 0 or (type(j.talentsSpent) == "number" and j.talentsSpent > 0)
      end },
    { level = 14, text = "Cozy Sleeping Bag quest chain", icon = ICON .. "INV_Misc_Bag_10",
      hint = function(s)
        return "It starts at " .. (s.faction == "Horde" and "the Burned-Out Remains in The Barrens" or "a Nailed Plank on Alexston Farmstead in Westfall")
          .. ". The bag gives 3% more XP for two hours."
      end,
      done = function(s) return s.journey and s.journey.hasItem and s.journey.hasItem("Cozy Sleeping Bag") end },
    -- a Paladin and a Warlock get mount and riding from a class quest, which is in their own milestones
    { level = 40, text = "Your first mount", icon = ICON .. "Ability_Mount_RidingHorse", skip = { PALADIN = true, WARLOCK = true },
      hint = "Save 100 gold for Apprentice Riding at your race's riding trainer. The mount is then the reward of the trainer's quest." },
    { level = 40, text = "Dual Specialization", icon = ICON .. "Ability_Marksmanship",
      hint = "Your class trainer sells a second set of talents (about 50 gold): one for questing alone, one for dungeons." },
  },

  -- Levels 1 to 9, by the race's file name in the client. A Skyborne picks a side but starts on the same island.
  startZones = {
    Human = "Elwynn Forest", Dwarf = "Dun Morogh", Gnome = "Dun Morogh", NightElf = "Teldrassil",
    Orc = "Durotar", Troll = "Durotar", Tauren = "Mulgore", Scourge = "Tirisfal Glades", Skyborne = "Zephras Isle",
  },
  zones = {
    Alliance = both(ZONES, {
      { 10, 13, "Loch Modan or Darkshore" }, { 14, 17, "Westfall or Darkshore" }, { 18, 20, "Westfall or Redridge Mountains" },
      { 21, 23, "Redridge Mountains or Duskwood" }, { 24, 26, "Duskwood or Ashenvale" }, { 27, 30, "Wetlands or Ashenvale" },
    }),
    Horde = both(ZONES, {
      { 10, 13, "The Barrens" }, { 14, 17, "Silverpine Forest" }, { 18, 20, "The Barrens or Stonetalon Mountains" },
      { 21, 23, "Stonetalon Mountains or Hillsbrad Foothills" }, { 24, 26, "Ashenvale or Hillsbrad Foothills" },
      { 27, 30, "Hillsbrad Foothills or Thousand Needles" },
    }),
  },
  dungeons = {
    Alliance = both(DUNGEONS, {
      { 13, 20, "Hall of Thanes (Ironforge)" }, { 18, 26, "The Deadmines (Westfall)" }, { 24, 32, "The Stockade (Stormwind)" },
      { 29, 38, "Gnomeregan (Dun Morogh)" },
    }),
    Horde = both(DUNGEONS, {
      { 13, 18, "Ragefire Chasm (Orgrimmar)" }, { 15, 22, "Ruins of Lordaeron (Tirisfal Glades)" }, { 18, 24, "Wailing Caverns (The Barrens)" },
      { 21, 30, "Shadowfang Keep (Silverpine Forest)" }, { 29, 38, "Razorfen Kraul (The Barrens)" },
    }),
  },

  -- What innkeepers and food vendors sell, by the level you can use it: { level, name }.
  -- Forever's vendors sell the original game's bread and drinks at the same levels.
  drinks = {
    { 1, "Refreshing Spring Water" }, { 5, "Ice Cold Milk" }, { 15, "Melon Juice" }, { 25, "Sweet Nectar" },
    { 35, "Moonberry Juice" }, { 45, "Morning Glory Dew" },
  },
  foods = {
    { 1, "Tough Hunk of Bread" }, { 5, "Freshly Baked Bread" }, { 15, "Moist Cornbread" }, { 25, "Mulgore Spice Bread" },
    { 35, "Soft Banana Bread" }, { 45, "Homemade Cherry Pie" },
  },
}

-- /coach tips: preparation habits that Forever guides agree on. Each is one
-- line a beginner can act on. Sources, read in November 2026: Gfinity Esports
-- "Beginner's Tips For World of Warcraft: Forever"; Icy Veins "Veteran Players
-- Share What They Wish They Knew Before WoW Forever" and "Healing Potions Now
-- Crafted by First Aid in WoW Forever"; Warcraft Tavern "First Aid Overview";
-- Dving "WoW Forever Beginner Guide". Numbers come from those pages and are
-- not checked in the game by this addon.
ns.JourneyData.tips = {
  "Use your potions. Veterans' advice to new players: don't save consumables for a perfect moment.",
  "Carry a healing potion. It is instant and works in a fight. In Forever First Aid makes them: Minor from skill 1, Lesser from 55, Healing from 110.",
  "Learn First Aid on every character. Bandages heal you between fights at no mana cost, so you drink and eat less often.",
  "Buy bags with your first silver. The backpack fills fast; trade vendors and the auction house sell small bags.",
  "Set your Hearthstone at the inn of the quest hub you are working from, from level 10 on. It saves a lot of walking.",
  "Don't buy every spell rank. Take your main damage spells and core utility first, and save gold for riding at level 40.",
  "Sell ore, herbs, leather and spare cloth on the auction house from level 1. It is steady money for your mount.",
  "Eat cooked food before you go out: the Well Fed buff adds XP from kills. The journey list reminds you.",
  "Run each dungeon once for its quests. Grinding enemies inside gives less XP than questing outside.",
  "Finish a zone's quest chapters. Guides say that earns Legacy Points; the non-combat branches give perks such as more rested XP.",
}
