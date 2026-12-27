-- A class that does not exist, for the tests of the engine's own rules: one spec that strikes, one
-- that casts and carries a wand, one that heals. No guide can change it, so a class file may.
local _, ns = ...
local Kit = ns.Kit

local SPELLS = {
  ["Cut"]    = { ids = { 9001 }, melee = true, cd = true, cdTime = 8 },
  ["Gash"]   = { ids = { 9002 }, melee = true, debuff = 12 },
  ["Jolt"]   = { ids = { 9013, 9003 }, harm = true, cd = true, cdTime = 6 },
  ["Guard"]  = { ids = { 9004 }, self = true },
  ["Banner"] = { ids = { 9005 }, totem = "earth", lasts = 120 },
  ["Dart"]   = { ids = { 9006 }, harm = true, travel = true },
  ["Burn"]   = { ids = { 9007 }, debuff = 18 },
  ["Volley"] = { ids = { 9008 }, harm = true, channel = 5, cd = true, cdTime = 20 },
  ["Blast"]  = { ids = { 9009 }, harm = true, cd = true, cdTime = 8 },
  ["Tonic"]  = { ids = { 9010 }, restores = 0.3, cd = true, cdTime = 120 },
  ["Mend"]   = { ids = { 9011 }, self = true, cd = true, cdTime = 10 },
  ["Shoot"]  = { ids = { 5019 }, core = true, auto = true },
}
local function due(key) return function(s) return not s:debuffUp(key) end end
local LOW = { spell = "Tonic", when = function(s) return s.manaLevel == "low" end, why = "Mana low: drink your Tonic." }

ns.RegisterProfile({
  class = "DUELIST", spec = "Blade", default = true, freeDamage = "your melee swings",
  builds = { { name = "Blade", points = { { 10, 14, "Common Ground" }, { 15, 19, "Sharp Edge" } } } },
  spells = Kit.spells(SPELLS),
  priority = {
    LOW,
    { spell = "Cut", why = "Cut every time it is ready." },
    { spell = "Gash", when = due("Gash"), why = "Gash: it bleeds." },
    { spell = "Jolt", why = "Jolt: reaches far." },
  },
  filler = { { label = "Melee", why = "Your swings cost nothing." } },
  opener = {
    { spell = "Guard", when = function(s) return s:buff("Guard") == false end, why = "Guard first." },
    { spell = "Jolt", why = "Pull with Jolt." },
  },
  smart = { attack = true },
})

ns.RegisterProfile({
  class = "DUELIST", spec = "Archer", freeDamage = "your wand",
  builds = { { name = "Archer", points = { { 10, 14, "Common Ground" }, { 15, 19, "Long Reach" } } } },
  spells = Kit.spells(SPELLS),
  priority = {
    LOW,
    { spell = "Burn", mana = "medium", when = due("Burn"), why = "Burn: damage over time." },
    { spell = "Blast", mana = "medium", why = "Blast every time it is ready." },
    { spell = "Volley", mana = "high", when = function(s) return s.target.elite end, why = "A tough enemy: Volley." },
    { spell = "Dart", mana = "high", when = function(s) return s:castsOnTarget("Dart") < 2 end, why = "Spare mana: a Dart or two." },
  },
  filler = Kit.wandFiller("Dart", "Wand: free damage."),
  opener = { { spell = "Dart", why = "Pull with Dart." } },
  smart = { pet = true },
})

ns.RegisterProfile({
  class = "DUELIST", spec = "Mender", role = "heal", freeDamage = "your melee swings",
  builds = { { name = "Mender", points = { { 10, 14, "Common Ground" }, { 15, 19, "Soft Hands" } } } },
  spells = Kit.spells(SPELLS),
  priority = {
    { spell = "Mend", when = function(s) return s.inGroup end, why = "Mend the most hurt player." },
    { spell = "Jolt", when = function(s) return not s.inGroup end, why = "Jolt." },
  },
  filler = {
    { label = "Heal", when = function(s) return s.inGroup end, why = "Watch the health bars." },
    { label = "Melee", why = "Your swings cost nothing." },
  },
  opener = { { spell = "Jolt", when = function(s) return not s.inGroup end, why = "Pull with Jolt." } },
})
