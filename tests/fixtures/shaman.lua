-- A small Shaman for the tests of the choices: a buff on each weapon. And a Warlock's demons, who are a choice too.
local _, ns = ...
local IMBUES = { "Rockbiter Weapon", "Flametongue Weapon", "Windfury Weapon" }
local ROWS = { { "Windfury Weapon", "Extra swings." }, { "Flametongue Weapon", "Fire with every hit." }, { "Rockbiter Weapon", "Until level 10." } }

ns.RegisterProfile({
  class = "SHAMAN", spec = "Enhancement", default = true,
  spells = ns.Kit.spells({ ["Rockbiter Weapon"] = { self = true }, ["Flametongue Weapon"] = { self = true }, ["Windfury Weapon"] = { self = true },
    ["Earth Shock"] = { harm = true } }),
  choices = {
    { id = "main", name = "weapon buff", kind = "weapon", of = IMBUES, rows = ROWS, pick = function() return "Windfury Weapon", "Extra swings." end },
    { id = "off", name = "off-hand buff", kind = "offhand", of = IMBUES, rows = ROWS, pick = function() return "Flametongue Weapon", "Fire with every hit." end },
  },
  opener = { { spell = "Earth Shock", why = "Pull with it." } },
  priority = { { spell = "Earth Shock", why = "Every time it is ready." } },
  filler = { { label = "Melee" } },
})
