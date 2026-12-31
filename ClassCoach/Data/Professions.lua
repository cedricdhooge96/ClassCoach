-- Professions in WoW Forever: what to do next in each, which two suit a class, and
-- what each brings to a campfire.
--
-- steps = { fromSkill, toSkill, "what", "where the recipe is" }: one line per stretch, the
-- guide's main path; the last only when no trainer teaches it (from the same guide, no second source). tiers = the skill caps, what the next rank needs, and how you get it.
-- verb = the word that goes in front of a step ("craft", "mine", "pick", "skin",
-- "cook", "fish in"). A text that differs by side is { Alliance = ..., Horde = ... }.
--
-- The steps are wow-professions.com's Forever guides
-- (https://www.wow-professions.com/forever), read 27 December 2026: Blizzard still
-- changes recipes (Coarse Grinding Stone, 10 November), so read them again after a
-- patch. Where the guide has a cheaper way that needs a recipe from the auction
-- house, the steps take the way without it; only Runecloth Shoulders has none. Checked the same day against Warcraft
-- Tavern's and Icy Veins' Forever pages: trainers, books and quests agree, the First
-- Aid, Cooking and gathering steps nearly so; the crafting recipes differ by taste, so
-- those were checked against the client's own skill table instead (none is grey).
--
-- In Forever, Cooking, First Aid and Fishing do not use one of your two
-- profession slots, healing potions are made with First Aid, and the first
-- rank of every profession has no level requirement (same guides).
local _, ns = ...

local CITY = "Learn it from a trainer in a capital city: ask a guard"
local function craft(expert, artisan)
  return {
    { cap = 75, name = "Journeyman", needs = "skill 50, level 10 and 5 silver", how = CITY },
    { cap = 150, name = "Expert", needs = "skill 125, level 20 and 50 silver", how = expert },
    { cap = 225, name = "Artisan", needs = "skill 200, level 35 and 5 gold", how = artisan },
  }
end
-- the junior trainers in the starting areas stop at 75
local GATHER = {
  { cap = 75, name = "Journeyman", needs = "skill 50", how = CITY },
  { cap = 150, name = "Expert", needs = "skill 125", how = CITY },
  { cap = 225, name = "Artisan", needs = "skill 200", how = CITY },
}
local function sides(alliance, horde) return { Alliance = alliance, Horde = horde } end

local OILS, KANIA = "the Enchanting vendor next to a trainer in most cities", "Kania in Silithus"
local STAMINA = sides("Mythrin'dir in Darnassus", "Daniel Bartlett in Undercity")

ns.ProfessionData = {
  Alchemy = {
    verb = "craft", about = "Potions and elixirs. Pairs with Herbalism.",
    tiers = craft(sides("Learn it from Ainethil in Darnassus", "Learn it from Doctor Herbert Halsey in Undercity"),
      sides("Learn it from Kylanna Windwhisper at Feathermoon Stronghold in Feralas", "Learn it from Rogvar at Stonard in the Swamp of Sorrows")),
    steps = {
      { 1, 11, "Elixir of Minor Force" }, { 11, 56, "Elixir of Minor Defense" }, { 56, 70, "Minor Mana Potion" },
      { 70, 90, "Elixir of Minor Fortitude" }, { 90, 120, "Elixir of Wisdom" }, { 120, 130, "Lesser Mana Potion" },
      { 130, 150, "Fire Oil" }, { 150, 166, "Elixir of Fire Power" }, { 166, 195, "Mana Potion" },
      { 195, 235, "Nature Protection Potion", "Glyx Brewright in Booty Bay or Alchemist Pestlezugg in Tanaris" }, { 235, 240, "Elixir of Greater Intellect" }, { 240, 250, "Elixir of Greater Agility" },
      { 250, 260, "Stonescale Oil" }, { 260, 265, "Elixir of Greater Agility" }, { 265, 300, "Elixir of Greater Defense" },
    },
  },
  Blacksmithing = {
    verb = "craft", about = "Mail and plate armor and weapons. Pairs with Mining.",
    tiers = craft(sides("Learn it from Bengus Deepforge in Ironforge", "Learn it from Saru Steelfury in Orgrimmar"),
      "Learn it from Brikk Keencraft in Booty Bay"),
    steps = {
      { 1, 25, "Rough Sharpening Stone" }, { 25, 75, "Rough Grinding Stone" }, { 75, 84, "Coarse Grinding Stone" },
      { 84, 95, "Rough Bronze Leggings" }, { 95, 100, "Patterned Bronze Bracers" }, { 100, 115, "Heavy Grinding Stone" },
      { 115, 126, "Patterned Bronze Bracers" }, { 126, 136, "Silvered Bronze Boots" }, { 136, 140, "Silvered Bronze Gauntlets" },
      { 140, 175, "Green Iron Bracers" }, { 175, 180, "Solid Grinding Stone" }, { 180, 185, "Solid Sharpening Stone" },
      { 185, 195, "Golden Scale Bracers" }, { 195, 210, "Mithril Plate Pants" }, { 210, 215, "Heavy Mithril Axe" },
      { 215, 225, "Mithril Coif" }, { 225, 235, "Dense Sharpening Stone" }, { 235, 240, "Big Black Mace" },
      { 240, 245, "Imperial Plate Belt" }, { 245, 270, "Imperial Plate Bracers" }, { 270, 290, "Imperial Plate Boots" },
      { 290, 300, "Imperial Plate Leggings" },
    },
  },
  Enchanting = {
    verb = "craft", about = "Enchants for your gear, from items you take apart. Needs no gathering profession.",
    tiers = craft(sides("Learn it from Kitta Firewind at the Tower of Azora in Elwynn Forest", "Learn it from Hgarth at Sun Rock Retreat in the Stonetalon Mountains"),
      "Learn it from Annora, deep inside the dungeon Uldaman: go with a group"),
    steps = {
      { 1, 2, "Runed Copper Rod" }, { 2, 21, "Enchant Bracer - Inferior Stamina" }, { 21, 85, "Enchant Chest - Inferior Stamina" },
      { 85, 100, "Enchant Bracer - Minor Stamina" }, { 100, 109, "Enchant Cloak - Minor Protection" }, { 109, 110, "Runed Silver Rod" },
      { 110, 130, "Enchant Cloak - Minor Protection" }, { 130, 150, "Enchant Boots - Minor Stamina" }, { 150, 151, "Runed Golden Rod" },
      { 151, 165, "Minor Mana Oil", OILS }, { 165, 200, "Enchant Boots - Lesser Agility" }, { 200, 201, "Runed Truesilver Rod" },
      { 201, 220, "Lesser Wizard Oil", OILS }, { 220, 225, "Enchant Cloak - Greater Defense" }, { 225, 250, "Enchant Gloves - Agility" },
      { 250, 270, "Lesser Mana Oil", KANIA }, { 270, 275, "Enchant Shield - Greater Stamina", STAMINA }, { 275, 295, "Wizard Oil", KANIA },
      { 295, 299, "Enchant Shield - Greater Stamina", STAMINA }, { 299, 300, "Runed Arcanite Rod" },
    },
  },
  Engineering = {
    verb = "craft", about = "Bombs, gadgets and scopes. Pairs with Mining.",
    tiers = craft(sides("Learn it from Springspindle Fizzlegear in Ironforge", "Learn it from Roxxik in Orgrimmar"),
      "Learn it from Buzzek Bracketswing in Gadgetzan"),
    steps = {
      { 1, 35, "Rough Blasting Powder" }, { 35, 55, "Handful of Copper Bolts" }, { 55, 56, "Arclight Spanner" },
      { 56, 75, "Rough Copper Bomb" }, { 75, 93, "Coarse Blasting Powder" }, { 93, 97, "Coarse Dynamite" }, { 97, 105, "Silver Contact" },
      { 105, 125, "Bronze Tube" }, { 125, 145, "Heavy Blasting Powder" }, { 145, 170, "Big Bronze Bomb" }, { 170, 175, "Gyrochronatom" },
      { 175, 193, "Solid Blasting Powder" }, { 193, 195, "Gyromatic Micro-Adjustor" }, { 195, 200, "Mithril Tube" },
      { 200, 215, "Unstable Trigger" }, { 215, 238, "Mithril Casing" }, { 238, 250, "Hi-Explosive Bomb" },
      { 250, 260, "Dense Blasting Powder" }, { 260, 285, "Thorium Widget", sides("Gearcutter Cogspinner in Ironforge", "Sovik in Orgrimmar") }, { 285, 300, "Thorium Tube", "Xizzer Fizzbolt in Winterspring or Kor'gar in the Riverglades" },
    },
  },
  Leatherworking = {
    verb = "craft", about = "Leather and mail armor. Pairs with Skinning.",
    tiers = craft(sides("Learn it from Telonis in Darnassus", "Learn it from Una in Thunder Bluff"),
      sides("Learn it from Drakk Stonehand at Aerie Peak in The Hinterlands", "Learn it from Hahrana Ironhide at Camp Mojache in Feralas")),
    steps = {
      { 1, 30, "Light Leather (from Ruined Leather Scraps)" }, { 30, 40, "Cured Light Hide" }, { 40, 70, "Embossed Leather Gloves" },
      { 70, 80, "Embossed Leather Pants" }, { 80, 95, "Cured Medium Hide" }, { 95, 105, "Fine Leather Belt" },
      { 105, 125, "Dark Leather Belt" }, { 125, 130, "Heavy Leather" }, { 130, 143, "Cured Heavy Hide" },
      { 143, 150, "Hillman's Leather Gloves" }, { 150, 165, "Barbaric Shoulders" }, { 165, 175, "Guardian Gloves" },
      { 175, 185, "Barbaric Harness" }, { 185, 205, "Nightscape Headband" }, { 205, 235, "Nightscape Pants" },
      { 235, 265, "Wicked Leather Gauntlets" }, { 265, 300, "Runic Leather Headband" },
    },
  },
  Tailoring = {
    verb = "craft", about = "Cloth armor and bags, from cloth that enemies drop. Needs no gathering profession.",
    tiers = craft(sides("Learn it from Georgio Bolero in Stormwind", "Learn it from Josef Gregorian in Undercity"),
      sides("Learn it from Timothy Worthington at Theramore in Dustwallow Marsh", "Learn it from Daryl Stack at Tarren Mill in the Hillsbrad Foothills")),
    steps = {
      { 1, 30, "Bolt of Linen Cloth" }, { 30, 55, "Linen Belt" }, { 55, 80, "Bolt of Woolen Cloth" }, { 80, 95, "Woolen Cape" },
      { 95, 100, "Double-stitched Woolen Shoulders" }, { 100, 120, "Bolt of Silk Cloth" }, { 120, 125, "Azure Silk Hood" },
      { 125, 140, "Small Silk Pack" }, { 140, 150, "Bolt of Mageweave" }, { 150, 171, "Crimson Silk Vest" },
      { 171, 185, "Crimson Silk Pantaloons" }, { 185, 200, "Black Mageweave Leggings" }, { 200, 205, "Black Mageweave Shoulders" },
      { 205, 215, "Bolt of Runecloth" }, { 215, 225, "Red Mageweave Bag" }, { 225, 240, "Runecloth Belt" },
      { 240, 260, "Runecloth Gloves", "Qia in Winterspring (go there with this character: the recipe binds to it)" }, { 260, 300, "Runecloth Shoulders", "the auction house (a rare drop)" },
    },
  },

  -- Gathering: you level these by doing them where the right nodes or animals are.
  Mining = {
    verb = "mine", gather = true, about = "Ore from veins, smelted into bars. Sells well, and feeds Blacksmithing and Engineering.", tiers = GATHER,
    steps = {
      { 1, 65, "Copper in your starting zone" }, { 65, 125, sides("Tin in the Wetlands or Ashenvale", "Tin in The Barrens or the Hillsbrad Foothills") },
      { 125, 175, "Iron, and Gold from 155, in Thousand Needles or the Arathi Highlands" }, { 175, 245, "Mithril in The Hinterlands or Tanaris" },
      { 245, 275, "Small Thorium Veins in Un'Goro Crater" }, { 275, 300, "Rich Thorium Veins in Un'Goro Crater or Winterspring" },
    },
  },
  Herbalism = {
    verb = "pick", gather = true, about = "Herbs. Sells well, and feeds Alchemy.", tiers = GATHER,
    steps = {
      { 1, 70, "Peacebloom, Silverleaf and Earthroot in your starting zone" },
      { 70, 115, sides("Mageroyal and Briarthorn in Loch Modan or Darkshore", "Mageroyal and Briarthorn in Silverpine Forest or The Barrens") },
      { 115, 170, "Bruiseweed, Wild Steelbloom and Kingsblood in the Stonetalon Mountains or the Hillsbrad Foothills" },
      { 170, 205, "Goldthorn, Fadeleaf and Khadgar's Whisker in Stranglethorn Vale or the Arathi Highlands" },
      { 205, 230, "Firebloom and Purple Lotus in Tanaris" }, { 230, 270, "Sungrass and Purple Lotus in The Hinterlands" },
      { 270, 300, "Dreamfoil, Gromsblood and Golden Sansam in Felwood" },
    },
  },
  Skinning = {
    verb = "skin", gather = true, about = "Leather from the beasts you kill anyway. Easy gold, and feeds Leatherworking.", tiers = GATHER,
    steps = {
      { 1, 75, "beasts in your starting zone" },
      { 75, 130, sides("boars, bears and crocolisks in Loch Modan", "raptors, zhevras and plainstriders in The Barrens") },
      { 130, 150, sides("raptors at Whelgar's Excavation Site in the Wetlands", "raptors west of Northwatch Hold in The Barrens") },
      { 150, 160, "bears and mountain lions in the Hillsbrad Foothills" }, { 160, 225, "yetis in the Foothill Caverns in the Hillsbrad Foothills" },
      { 225, 250, "yetis at Feral Scar Vale in Feralas" }, { 250, 300, "raptors in the east of Un'Goro Crater" },
    },
  },

  -- Secondary: every character can learn all three; they use no profession slot.
  ["First Aid"] = {
    verb = "make", secondary = true, about = "Bandages, and in Forever also the healing potions.",
    -- the skill each healing potion is learned at (Icy Veins and Warcraft Tavern give the same); a trainer teaches these three, better ones are drops
    potions = { { 1, "Minor Healing Potion" }, { 55, "Lesser Healing Potion" }, { 110, "Healing Potion" } },
    tiers = {
      { cap = 75, name = "Journeyman", needs = "skill 50", how = "Every First Aid trainer teaches it" },
      { cap = 150, name = "Expert", needs = "skill 125", how = sides("Read the book Expert First Aid - Under Wraps, sold by Deneb Walker in the Arathi Highlands",
        "Read the book Expert First Aid - Under Wraps, sold by Balai Lok'Wein in Dustwallow Marsh") },
      { cap = 225, name = "Artisan", needs = "skill 225 and level 35", how = sides("Do the quest Triage for Doctor Gustaf VanHowzen at Theramore in Dustwallow Marsh",
        "Do the quest Triage for Doctor Gregory Victor at Hammerfall in the Arathi Highlands") },
    },
    steps = {
      { 1, 40, "Linen Bandage" }, { 40, 80, "Heavy Linen Bandage" }, { 80, 115, "Wool Bandage" }, { 115, 150, "Heavy Wool Bandage" },
      { 150, 180, "Silk Bandage" }, { 180, 210, "Heavy Silk Bandage" }, { 210, 240, "Mageweave Bandage" },
      { 240, 260, "Heavy Mageweave Bandage" }, { 260, 290, "Runecloth Bandage" }, { 290, 300, "Heavy Runecloth Bandage" },
    },
  },
  Cooking = {
    verb = "cook", secondary = true, about = "Food that restores health and gives the Well Fed buff. It also teaches the campfire kit.",
    tiers = {
      { cap = 75, name = "Journeyman", needs = "skill 50", how = "Every Cooking trainer teaches it" },
      { cap = 150, name = "Expert", needs = "skill 125", how = sides("Read the Expert Cookbook, sold by Shandrina at Mystral Lake in Ashenvale",
        "Read the Expert Cookbook, sold by Wulan at Shadowprey Village in Desolace") },
      { cap = 225, name = "Artisan", needs = "skill 225 and level 35", how = "Do the quest Clamlette Surprise for Dirge Quikcleave in Gadgetzan" },
    },
    steps = {
      { 1, 50, "Brilliant Smallfish or Slitherskin Mackerel" }, { 50, 100, "Longjaw Mud Snapper or Rainbow Fin Albacore" },
      { 100, 150, "Bristle Whisker Catfish" }, { 150, 175, "Goblin Deviled Clams" }, { 175, 225, "Roast Raptor or Mithril Headed Trout" },
      { 225, 285, "Spotted Yellowtail or Filet of Redgill" }, { 285, 300, "Nightfin Soup" },
    },
  },
  Fishing = {
    verb = "fish in", secondary = true, gather = true, about = "Fish for Cooking, and a calm way to earn a little.",
    tiers = {
      { cap = 75, name = "Journeyman", needs = "skill 50 and level 10", how = "Every Fishing trainer teaches it" },
      { cap = 150, name = "Expert", needs = "skill 125 and level 20", how = "Read the book Expert Fishing - The Bass and You, sold by Old Man Heming in Booty Bay" },
      { cap = 225, name = "Artisan", needs = "skill 225 and level 35", how = "Do the quest Nat Pagle, Angler Extreme for Nat Pagle in Dustwallow Marsh" },
    },
    steps = {
      { 1, 75, "any water in your starting zone" }, { 75, 150, sides("Stormwind, Darnassus or Loch Modan", "Orgrimmar, Undercity or Thunder Bluff") },
      { 150, 225, "Dustwallow Marsh, with Bright Baubles on your line" }, { 225, 300, "Feralas, The Hinterlands or Tanaris, with Bright Baubles" },
    },
  },
}

-- Which two professions suit a class, by what you want from them.
--
-- The leveling pairs are the ones two Forever guides agree on (Gfinity Esports'
-- "best profession pairings for every class" and RankedBoost's "best professions",
-- both checked in November 2026): the crafter that makes your armor type plus
-- what feeds it. The level 60 pairs are RankedBoost's raid picks. "Gold" is the
-- same guides' advice to take two gatherers; Mining and Skinning are named
-- because neither depends on the other and Skinning needs no searching.
-- These are recommendations, not rules: the settings let you pick your own two.
local function set(...) local out = {}; for _, class in ipairs({ ... }) do out[class] = true end; return out end
local MANA = set("DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "SHAMAN", "WARLOCK")
local MELEE = set("DRUID", "PALADIN", "ROGUE", "SHAMAN", "WARRIOR")
local CLOTH = { gear = { "Tailoring", "Enchanting" }, balanced = { "Tailoring", "Herbalism" }, gold = { "Mining", "Skinning" }, endgame = { "Tailoring", "Enchanting" } }
local function leather(endgame) return { gear = { "Skinning", "Leatherworking" }, balanced = { "Skinning", "Leatherworking" }, gold = { "Mining", "Skinning" }, endgame = endgame } end
local function plate() return { gear = { "Mining", "Blacksmithing" }, balanced = { "Mining", "Blacksmithing" }, gold = { "Mining", "Skinning" }, endgame = { "Mining", "Engineering" } } end

ns.ProfessionPicks = {
  read = "27 December 2026",   -- when the steps were last compared with their guides (/coach professions says it)
  primary = { "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Herbalism", "Leatherworking", "Mining", "Skinning", "Tailoring" },
  secondary = { "First Aid", "Cooking", "Fishing" },
  goals = {
    { "gear", "Make my own gear" }, { "balanced", "Gear and some gold" },
    { "gold", "Gold: gather and sell" }, { "endgame", "Ready for level 60 dungeons and raids" },
  },
  why = {
    gear = "You make armor for your class.",
    balanced = "One makes gear for you, the other gathers things you can sell.",
    gold = "Both gather things that sell on the auction house, and cost you nothing.",
    endgame = "What guides advise for your class at level 60. It costs more to level.",
  },
  byClass = {
    MAGE = CLOTH, PRIEST = CLOTH, WARLOCK = CLOTH,
    DRUID = { gear = { "Skinning", "Leatherworking" }, balanced = { "Skinning", "Leatherworking" }, gold = { "Herbalism", "Skinning" }, endgame = { "Herbalism", "Alchemy" } },
    ROGUE = leather({ "Mining", "Engineering" }), HUNTER = leather({ "Mining", "Engineering" }), SHAMAN = leather({ "Herbalism", "Alchemy" }),
    WARRIOR = plate(), PALADIN = plate(),
  },
  any = { gear = { "Mining", "Skinning" }, balanced = { "Mining", "Skinning" }, gold = { "Mining", "Skinning" }, endgame = { "Mining", "Engineering" } },

  -- What a profession of skill 20 or more adds to a campfire, the most useful first.
  -- You can add one an hour, so the coach names one. Each is a weaker copy of a class
  -- buff (`twin`, and its number for a client in another language) and gives nothing while you have the real one: it is not for the
  -- class that casts it (`from`), nor while the twin is on you.
  -- Engineering (a vendor) gives no buff, and Leatherworking's Camp Tent (rested XP) has its own line.
  -- Sources, 27 December 2026: the camping guides of wow-professions.com, Warcraft
  -- Tavern and Icy Veins; Blizzard's hotfix of 18 December. The order is this addon's own judgement.
  camp = {
    { profession = "Fishing", item = "Fish Bowl", gives = "more of every stat", twin = "Blessing of Kings", twinId = 20217, from = "PALADIN" },
    { profession = "Enchanting", item = "Enchanted Lute", gives = "more armor and stats", twin = "Mark of the Wild", twinId = 1126, from = "DRUID" },
    { profession = "Mining", item = "Lodestone", gives = "harder hits", twin = "Blessing of Might", twinId = 19740, from = "PALADIN", only = MELEE },
    { profession = "Blacksmithing", item = "Sharpening Wheel", gives = "more Strength", twin = "Strength of Earth", twinId = 8076, from = "SHAMAN", only = MELEE },
    { profession = "Herbalism", item = "Incense Candle", gives = "more Intellect", twin = "Arcane Intellect", twinId = 1459, from = "MAGE", only = MANA },
    { profession = "Skinning", item = "Camp Chair", gives = "more critical strikes", twin = "Moonkin Aura", twinId = 24907, from = "DRUID" },
    { profession = "Alchemy", item = "Mana Well", gives = "faster mana", twin = "Blessing of Wisdom", twinId = 19742, from = "PALADIN", only = MANA },
    { profession = "First Aid", item = "First Aid Kit", gives = "more health", twin = "Power Word: Fortitude", twinId = 1243, from = "PRIEST" },
    { profession = "Tailoring", item = "Faction Banner", gives = "more Spirit", twin = "Divine Spirit", twinId = 14752, from = "PRIEST", only = MANA },
  },
  -- A Paladin has one Blessing on at a time, so the copy of another one still helps:
  -- only the copy of the one that is on is left out, and nothing is said before one is.
  oneTwin = { PALADIN = "Blessing of" },
}
