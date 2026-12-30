-- A small Rogue for the tests of the engine: energy, combo points, stealth, poisons. Not advice.
local _, ns = ...
local Kit = ns.Kit

ns.RegisterProfile({
  class = "ROGUE", spec = "Combat", default = true, power = "energy", freeDamage = "your swings",
  spells = Kit.spells({
    ["Stealth"]         = { isForm = "stealth" },
    ["Cheap Shot"]      = { stealth = true, melee = true, harm = true, builds = 2 },
    ["Garrote"]         = { stealth = true, melee = true, debuff = 18, builds = 1 },
    ["Sinister Strike"] = { melee = true, harm = true, builds = 1 },
    ["Slice and Dice"]  = { spends = true, buff = function(_, points) return 6 + 3 * points end },
    ["Rupture"]         = { melee = true, spends = true, debuff = function(_, points) return 4 + 2 * points end },
    ["Eviscerate"]      = { melee = true, harm = true, spends = true },
    ["Riposte"]         = { melee = true, harm = true, proc = true },
    ["Kick"]            = { melee = true, harm = true, interrupt = true },
    ["Adrenaline Rush"] = { self = true },
  }),
  opener = {
    { spell = "Stealth", why = "Hide first." },
    { spell = "Garrote", when = function(s) return s.mainHand == "dagger" end, why = "From behind: it bleeds." },
    { spell = "Cheap Shot", why = "It is stunned and you have two combo points." },
  },
  priority = {
    { spell = "Riposte", why = "You parried: strike back." },
    { spell = "Slice and Dice", points = 1, when = function(s) return s:buffLeft("Slice and Dice") < 2 end, why = "You swing faster." },
    { spell = "Eviscerate", points = 5, why = "Five combo points: finish it." },
    { spell = "Sinister Strike", why = "Builds a combo point." },
  },
  filler = { { label = "Melee", why = "Wait for energy." } },
  bars = {
    fight = { { "Sinister Strike" }, { "Eviscerate" }, { "Slice and Dice" } },
    prep = { { "Stealth" } },
    forms = { stealth = { { "Cheap Shot" }, { "Garrote" } } },
  },
})
