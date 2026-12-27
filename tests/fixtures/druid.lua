-- A small Druid for the tests of the engine: three resources, forms, heals over time. Not advice.
local _, ns = ...
local Kit = ns.Kit

local CASTER = { "none", "moonkin" }   -- cast in another form these take you out of it
local SPELLS = {
  ["Bear Form"]      = { isForm = "bear" },
  ["Dire Bear Form"] = { isForm = "bear" },
  ["Cat Form"]       = { isForm = "cat" },
  ["Moonkin Form"]   = { isForm = "moonkin" },
  ["Prowl"]          = { isForm = "stealth", form = "cat" },
  ["Wrath"]          = { form = CASTER, harm = true, travel = true },
  ["Moonfire"]       = { form = CASTER, debuff = 12 },
  ["Rejuvenation"]   = { form = { "none" }, hot = 12 },
  ["Maul"]           = { form = "bear", melee = true, harm = true, queued = true },
  ["Pounce"]         = { form = "cat", stealth = true, melee = true, harm = true, builds = 1 },
  ["Claw"]           = { form = "cat", melee = true, harm = true, builds = 1 },
  ["Rip"]            = { form = "cat", melee = true, debuff = 12, spends = true },
}

ns.RegisterProfile({
  class = "DRUID", spec = "Feral", default = true, power = "energy", freeDamage = "melee: your claws",
  spells = Kit.spells(SPELLS),
  opener = {
    { spell = "Prowl", why = "Sneak up on it." },
    { spell = "Pounce", why = "It cannot move for a moment." },
    { spell = "Moonfire", when = function(s) return not s:known("Cat Form") end, why = "Pull from far." },
  },
  priority = {
    { spell = "Rip", points = 5, when = function(s) return not s:debuffUp("Rip") end, why = "It bleeds." },
    { spell = "Claw", why = "Builds a combo point." },
    { spell = "Maul", form = "bear", why = "With your next swing." },
  },
  filler = { { label = "Melee", why = "Wait for energy." } },
  bars = {
    fight = { { "Wrath" }, { "Moonfire" } }, react = { { "Rejuvenation" } }, prep = { { "Dire Bear Form", "Bear Form" }, { "Cat Form" }, { "Prowl" } },
    forms = { bear = { { "Maul" } }, cat = { { "Claw" }, { "Rip" } }, stealth = { { "Pounce" } } },
  },
})

ns.RegisterProfile({
  class = "DRUID", spec = "Restoration", role = "heal", freeDamage = "your staff",
  spells = Kit.spells(SPELLS),
  opener = { { spell = "Moonfire", why = "Pull with it." } },
  priority = { { spell = "Moonfire", when = function(s) return not s.inGroup and not s:debuffUp("Moonfire") end, why = "Damage over time." },
    { spell = "Wrath", when = function(s) return not s.inGroup end, why = "Your main damage." } },
  support = { { spell = "Rejuvenation", when = function(s) return s:hotLeft("Rejuvenation") < 2 end, why = "It heals them for 12 seconds." } },
  filler = { { label = "Heal", why = "Click the player who gets hurt." } },
  bars = { fight = { { "Moonfire" }, { "Wrath" } }, react = { { "Rejuvenation" } } },
})
