-- Copy this to ClassCoach/Profiles/<Class>.lua, add the file to ClassCoach.toc and make it yours.
-- It is a small Frost Mage that works: the tests play it from level 1 to 60 like every shipped
-- profile. docs/EXTENDING.md says what each field means and shows rage, energy, forms and pets.
local _, ns = ...

local Kit = ns.Kit   -- pieces several classes share: see Profiles/Kit.lua
local n, tough = Kit.count, Kit.tough

-- Ids, trainer levels and cooldowns come from Data/Spells.lua: write only what that table cannot know.
local SPELLS = {
  ["Fireball"]    = { core = true, harm = true, travel = true },
  ["Frostbolt"]   = { core = true, harm = true, travel = true },
  ["Fire Blast"]  = { harm = true },
  ["Frost Nova"]  = { harm = true },
  ["Evocation"]   = { restores = 0.6, channel = 8 },
  ["Frost Armor"] = { buff = 1800, one = "armor" },
  ["Ice Armor"]   = { buff = 1800, one = "armor" },
  ["Mage Armor"]  = { buff = 1800, one = "armor" },
  ["Arcane Intellect"] = { buff = 1800 },
  ["Conjure Water"] = {},
  ["Conjure Food"]  = {},
  ["Shoot"]       = { ids = { 5019 }, core = true, auto = true },   -- no class spell, so not in that table
}

-- A beginner starts at level 1: no text and no button may need a spell he learns later.
local function mainSpell(s) return s:known("Frostbolt") and "Frostbolt" or "Fireball" end

ns.RegisterProfile({
  class = "MAGE", spec = "My Spec", role = "damage",
  default = true,   -- used until your talents say otherwise; one spec per class has it
  freeDamage = "your wand",
  mana = { low = 25, medium = 55 },
  conjure = { drink = "Conjure Water", food = "Conjure Food" },
  -- the pages you really read, at least two sites
  sources = {
    { site = "Icy Veins", for_ = "Frost leveling", read = "2026-12-27", updated = "2026-11-17", url = "https://www.icy-veins.com/wow-forever/frost-mage-leveling" },
    { site = "foreverchanges.pro", for_ = "spells and levels", read = "2026-12-27", url = "https://foreverchanges.pro/spellbook/mage" },
  },
  spells = Kit.spells(SPELLS),

  -- Before the fight, with an enemy targeted.
  opener = {
    { spell = "Frostbolt", why = "Pull from far away: it slows the enemy, so you get more casts in." },
    { spell = "Fireball", why = "Pull from far away with Fireball." },
  },
  -- In the fight: the first entry that fits is shown.
  priority = {
    { spell = "Evocation", when = function(s) return s.manaLevel == "low" and tough(s) end, why = "Almost no mana and this will take a while: it fills you up." },
    { spell = "Frost Nova", when = function(s) return not s.inGroup and s.inMelee == true and s:castsOnTarget("Frost Nova") == 0 end,
      why = "It reached you: freeze it, step back, keep casting." },
    { spell = "Fire Blast", mana = "medium", when = function(s) return s:castsOnTarget("Frostbolt") >= 2 end, why = "Instant damage, every 8 seconds." },
    { spell = "Frostbolt", mana = "medium", why = "Your main spell: it hits hard and slows the enemy." },
    { spell = "Fireball", mana = "medium", maxLevel = 3, why = "Your main spell for now." },
  },
  -- When nothing above fits: the wand, or your main spell without one, or your swings.
  filler = Kit.wandFiller("Fireball", "Wand: free damage while your mana comes back."),

  -- Of which only one can be on: which one now, and why. `rows` is shown under /coach use.
  choices = {
    { id = "armor", name = "armor", of = { "Frost Armor", "Ice Armor", "Mage Armor" },
      pick = function(s)
        if s.inGroup and s:known("Mage Armor") then return "Mage Armor", "Others take the hits: more mana comes back." end
        if s:known("Ice Armor") then return "Ice Armor", "Alone: enemies that hit you get slower." end
        return "Frost Armor", "Enemies that hit you get slower."
      end,
      rows = {
        { "Frost Armor", "Until you learn Ice Armor." },
        { "Ice Armor", "Alone, from level 30: enemies that hit you get slower." },
        { "Mage Armor", "In a group, from level 34: more mana comes back." },
      } },
    { id = "intellect", name = "Arcane Intellect", of = { "Arcane Intellect" },
      pick = function() return "Arcane Intellect", "More mana for every fight." end,
      rows = { { "Arcane Intellect", "Always, on yourself and on everybody who has mana." } },
      friend = function(_, who)
        if who.class ~= "WARRIOR" and who.class ~= "ROGUE" then return "Arcane Intellect", "More mana for them." end
      end },
  },

  checklist = { Kit.wandTip() },   -- anything else a pull or a trip needs

  advice = {
    low = function(s) return "Mana low: " .. Kit.wandOrMelee(s) .. " it down, then drink." end,
    medium = function(s) return "Mana half: only " .. mainSpell(s) .. "." end,
  },
  -- After a fight: one sentence about what to do better, or nothing. The first that speaks is the goal.
  tips = {
    function(f, s)
      if s:known("Frost Nova") and not s.inGroup and n(f, "Frost Nova") == 0 and f.duration > 15 then
        return "It was on you for a while: Frost Nova freezes it, so you can step back and cast."
      end
    end,
    function(f, s)
      if s.hasWand and n(f, "Shoot") == 0 and (f.endPct or 100) < 30 then return "You ran dry: finish a nearly dead enemy with your wand." end
    end,
  },

  macros = {
    { name = "CC Pull", about = "Starts the fight from far away.",   -- `body` returns nil while you cannot use it
      body = function(s) return s:known("Fireball") and "#showtooltip\n/cast " .. s.spells[mainSpell(s)].name or nil end },
    Kit.wandMacro(),
  },
  smart = { skip = { ["Frost Nova"] = true } },   -- only right when the enemy is next to you: its own key

  -- At most twelve entries a bar. The first one of an entry that you can use gets the button.
  bars = {
    fight = { { "macro:CC Pull", "Frostbolt" }, { "macro:CC Wand", "Shoot" }, { "Frostbolt" }, { "Fireball" }, { "Fire Blast" }, { "racial:fight" } },
    react = { { "Frost Nova" }, { "book:Counterspell" }, { "Evocation" }, { "item:healingpotion" }, { "item:manapotion" }, { "racial:react" } },
    prep = { { "Mage Armor" }, { "Ice Armor", "Frost Armor" }, { "Arcane Intellect" }, { "Conjure Water" }, { "Conjure Food" }, { "macro:CC Rest" }, { "item:hearth" } },
  },
  supplies = { { item = 17020, name = "Arcane Powder", needs = "Arcane Brilliance", low = 5 } },
  milestones = {
    { level = 4, text = "Your own water", hint = "Conjure Water before you go out: a Mage never has to buy it.", icon = "Interface\\Icons\\INV_Drink_07" },
  },

  -- The first is the one a new player follows. `link` from Icy Veins' or Warcraft Tavern's calculator, or
  -- points = { { 10, 14, "Improved Frostbolt" }, ... } for a build without one.
  builds = {
    { name = "Icy Veins: Frost leveling", link = "https://www.icy-veins.com/wow-forever/mage-talent-calculator#tc-CCBBBEEEBBJDDDDMMMDLPPONNNHHHIRCQQQQQKKGGIIA3330044~70888-0650090c" },
  },
})
