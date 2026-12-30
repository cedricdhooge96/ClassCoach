-- What the leveling guides say to do when: milestones every class shares,
-- and where to quest and which dungeon fits your level. Class milestones live
-- in each profile (`milestones = { ... }`).
--
-- A milestone: { level, text, hint, icon, done = function(s) }
--   with `done`    it stays on the list from that level until it is done, ten levels at most;
--                  nil from it means that the game won't say, and then it goes as one without
--   without        it shows for that level and the next (the addon can't tell)
local _, ns = ...

local OWN_MOUNT = { PALADIN = true, WARLOCK = true }   -- they get mount and riding from a class quest
local ICON = "Interface\\Icons\\"

-- From level 24 (dungeons) and 34 (zones) both sides go to the same places.
local function both(shared, own)
  for _, row in ipairs(shared) do own[#own + 1] = row end
  return own
end

-- { from, to, zones }, one row for each level: rows that overlapped made the coach name
-- the hardest zone. Where quests of your level start decides, and the guides only break a
-- tie: until 1.4 the zone most guides named won, and that sent the Horde at 14 to a zone with
-- 18 quests past one with 54, and the Alliance at 48 to one with 7. The guides stand alone for
-- Riverglades and Mount Hyjal: no count exists for them. Counted on 30 December 2026.
local ZONES = {
  { 34, 39, "Stranglethorn Vale or Desolace" }, { 40, 44, "Riverglades or Stranglethorn Vale" }, { 45, 47, "Tanaris or Feralas" },
  { 48, 50, "Tanaris or Searing Gorge" }, { 51, 54, "Un'Goro Crater or Felwood" }, { 55, 57, "Western Plaguelands or Felwood" },
  { 58, 59, "Mount Hyjal or Winterspring" },
}

-- { from, to, dungeon (where it is), what to do first by side }. It starts at the later of
-- two levels: where Icy Veins' 24 Forever leveling guides start sending you, and where the game's own group finder starts to
-- list it (Warcraft Tavern's dungeon page, same day), so you are never too low for
-- the one named; Dire Maul is earlier than the guides say, for its easier east side. It ends where the group finder's range ends.
local DUNGEONS = {
  { 24, 32, "Blackfathom Deeps (Ashenvale)" }, { 27, 33, "Excavation Site: Wetlands" },
  { 31, 35, "City of Dalaran (Alterac Mountains)", { Alliance = "first do An Alarming Request in Southshore",
    Horde = "first see Magus Wordeen Voidglare in Tarren Mill" } },
  { 31, 41, "Scarlet Monastery (Graveyard, then Library)" },
  { 35, 42, "The Drowned City (Stranglethorn Vale)" }, { 36, 46, "Scarlet Monastery (Armory, then Cathedral)" },
  { 39, 46, "Razorfen Downs (The Barrens)" }, { 41, 47, "Krol'dok Stronghold (Riverglades)" }, { 41, 51, "Uldaman (Badlands)" },
  { 45, 54, "Zul'Farrak (Tanaris)" }, { 47, 55, "Maraudon (Desolace)" }, { 48, 55, "Alcaz Prison (Dustwallow Marsh)" },
  { 51, 60, "Sunken Temple (Swamp of Sorrows)" }, { 53, 60, "Blackrock Depths" }, { 55, 60, "Lower Blackrock Spire" },
  { 55, 60, "Blackmaw Hold (Azshara)" }, { 56, 60, "Dire Maul, first the east side (Feralas)" }, { 58, 60, "Scholomance (Western Plaguelands)" },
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
        return "It starts at the Burned-Out Remains, " .. (s.faction == "Horde" and "south of Camp Taurajo in The Barrens (46, 74)"
          or "a farm in Westfall (37, 50)") .. ". A long trip: never abandon a quest of it. 3% more XP for 2 hours."
      end,
      done = function(s) return s.journey and s.journey.hasItem and s.journey.hasItem("Cozy Sleeping Bag") end },
    { level = 40, text = "Your first mount", icon = ICON .. "Ability_Mount_RidingHorse", skip = OWN_MOUNT,
      hint = "Save 100 gold (90 when Honored with your side): most have it at 42 to 45. Your riding trainer's quest then gives the mount.",
      done = function(s) return s.journey and s.journey.riding end },
    { level = 40, text = "Dual Specialization", icon = ICON .. "Ability_Marksmanship",
      hint = function(s)
        return "Your class trainer sells a second set of talents for about 50 gold: one for alone, one for dungeons."
          .. (s.journey and s.journey.riding == false and " Get your mount first." or "")
      end,
      done = function(s) return s.journey and s.journey.twoSets end },
  },

  -- What matters most now and why, shown under "Quest in". The first row that fits counts; { from, to, text, skip, when(s, putAway) }.
  focus = {
    { 1, 9, "Do every quest here: quests give most of your XP, and your first gear." },
    { 10, 17, "Quests first. From level 13 also a dungeon: collect all its quests before you go in." },
    { 30, 39, "Save your gold now: riding costs 100 gold at level 40, and you travel much faster.", skip = OWN_MOUNT },
    { 18, 39, "Quest in two zones: one runs out of quests. Run each dungeon once, for its quests." },
    { 40, 50, "Your mount comes first: less walking is faster leveling. Other big buys can wait.", skip = OWN_MOUNT,
      when = function(s, putAway) return s.journey and s.journey.riding == false and not putAway["milestone 40 Your first mount"] end },
    { 40, 44, "Riverglades has nearly 200 quests: one zone can bring you to level 45." },
    { 45, 57, "Quests are far apart now: collect those of two zones, then do them in one trip." },
    { 58, 59, "Nearly 60. Do the quests of Mount Hyjal, and leave its elite enemies for a group." },
  },

  -- The same place on the list at 60, in this order; `item`: done when you carry it. Read on 30 December 2026 at OnlyFarms
  -- and wow4ever, who agree on the raids and the amulet; the order and the weekly quests are OnlyFarms' alone.
  at60 = {
    { id = "hyjal", text = "the quests of Mount Hyjal", why = "They give gear and gold, and they lead you to the raid entrances." },
    { id = "amulet", text = "the Drakefire Amulet", item = "Drakefire Amulet", why = "A long quest, partly with a group. You need it only for the raid Onyxia's Lair." },
    { id = "dungeons", text = "dungeons, for better gear", why = "Take what is better in your weakest slot. Your mouse here: which dungeons." },
    { id = "raid", text = "the raid Barrow Deeps", why = "Ten players, and nobody needs a key: the easiest first raid." },
  },
  week = "Every week you can do each raid again, and Dire Maul and Gadgetzan have quests that come back.",

  -- What you do in a dungeon group, by role: `why` stands on the journey list, the rest in its tooltip and on the page
  -- "What to use". `stops`: only for who can stop a cast. All of it but the numbers stands in at least two guides (Lore
  -- Forever, World of Matticus, MeinMMO, read on 30 December 2026); "count to three" is ours. Who may take what sells
  -- well is disputed between players, so there it says: ask.
  jobs = {
    damage = { name = "damage", why = "Let the tank hit first, then hit what the tank hits.",
      { "Let the tank hit first and count to three. Hit the enemy with the skull, or the tank's target." },
      { "It turns to you? Stop, and walk to the tank." },
      { "It casts a spell? Stop it: the ring shows your key.", stops = true } },
    tank = { name = "tank", why = "One group of enemies at a time. Before each pull, look at the healer's mana.",
      { "Look at the healer's mana before every pull. One group at a time, and look for enemies that walk around." },
      { "Right-click your target to put a skull on it: that one dies first." },
      { "Something runs to the healer? Bring that one back first." },
      { "To see how well you hold your target as a number, type /console threatShowNumeric 1" } },
    heal = { name = "healer", why = "The tank first, then yourself, then the others.",
      { "The tank first, then yourself, then the others. Drink after every fight, and say when you need a moment." },
      { "Stand where you see the tank, but not beside the enemies." },
      { "An enemy on you? Walk to the tank, do not run away." } },
    all = {
      { "Need is for what you will wear now, Greed for the rest. Something valuable? Ask before you roll." },
      { "Leaving? Say so first. Lost after everybody died? Ask the group to wait at the entrance." } },
  },

  -- The first zone, by the race's file name in the client. A Skyborne picks a side but starts on the same island.
  startZones = {
    Human = "Elwynn Forest", Dwarf = "Dun Morogh", Gnome = "Dun Morogh", NightElf = "Teldrassil",
    Orc = "Durotar", Troll = "Durotar", Tauren = "Mulgore", Scourge = "Tirisfal Glades", Skyborne = "Zephras Isle",
  },
  startUntil = { Skyborne = 12 },   -- the others leave at 10; Zephras Isle has quests for longer
  -- 10 to 17: the zone next to where you started, by race, else by side
  nextZones = { Dwarf = "Loch Modan", Gnome = "Loch Modan", NightElf = "Darkshore", Scourge = "Silverpine Forest",
    Alliance = "Westfall", Horde = "The Barrens" },
  zones = {
    Alliance = both(ZONES, {
      { 18, 20, "Redridge Mountains or Darkshore" }, { 21, 23, "Redridge Mountains or Duskwood" }, { 24, 26, "Duskwood or Ashenvale" },
      { 27, 30, "Wetlands or Ashenvale" }, { 31, 33, "Wetlands or Stranglethorn Vale" },
    }),
    Horde = both(ZONES, {
      { 18, 23, "The Barrens or Stonetalon Mountains" }, { 24, 26, "Ashenvale or Hillsbrad Foothills" },
      { 27, 30, "Thousand Needles or Hillsbrad Foothills" }, { 31, 33, "Thousand Needles or Desolace" },
    }),
  },
  dungeons = {
    Alliance = both(DUNGEONS, {
      { 13, 20, "Hall of Thanes (Ironforge)" }, { 18, 26, "The Deadmines (Westfall)" }, { 24, 32, "The Stockade (Stormwind)" },
      { 29, 38, "Gnomeregan (Dun Morogh)" },
    }),
    Horde = both(DUNGEONS, {
      { 13, 18, "Ragefire Chasm (Orgrimmar)" }, { 15, 22, "Ruins of Lordaeron (Tirisfal Glades)",
        { Horde = "start its quests in Undercity and Silverpine Forest soon, they turn grey" } },
      { 18, 24, "Wailing Caverns (The Barrens)" },
      { 21, 30, "Shadowfang Keep (Silverpine Forest)" }, { 29, 38, "Razorfen Kraul (The Barrens)" },
    }),
  },

  -- For who shoots an old wand, the best one by name: { from, where }.
  wands = {
    { 13, "The Greater Magic Wand (level 13): an enchanter makes it; look in the auction house too." },
    { 24, "The Gravestone Scepter comes from the quest Blackfathom Villainy, in Blackfathom Deeps." },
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
-- line a beginner can act on, and nothing the journey list says by itself. Sources, read in November 2026: Gfinity Esports
-- "Beginner's Tips For World of Warcraft: Forever"; Icy Veins "Veteran Players
-- Share What They Wish They Knew Before WoW Forever"; Dving "WoW Forever Beginner
-- Guide"; Blizzard's forum post of 14 November (the 12 levels). Numbers come from those pages and are
-- not checked in the game by this addon.
ns.JourneyData.tips = {
  "Use your potions. Veterans' advice to new players: don't save consumables for a perfect moment.",
  "Set your Hearthstone at the inn of the quest hub you are working from, from level 10 on. It saves a lot of walking.",
  "Don't buy every spell rank. Take your main damage spells and core utility first, and save gold for riding at level 40.",
  "Sell ore, herbs, leather and spare cloth on the auction house from level 1. It is steady money for your mount.",
  "Run each dungeon once, with all its quests: the XP is in the quests. If a friend is more than 12 levels above an enemy, nobody gets XP for it.",
}
