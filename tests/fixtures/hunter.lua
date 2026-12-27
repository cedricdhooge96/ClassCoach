-- A small Hunter for the tests of the engine: a pet, a mark, stings, traps that share a cooldown. Not advice.
local _, ns = ...

ns.RegisterProfile({
  class = "HUNTER", spec = "Beast Mastery", default = true, freeDamage = "your bow",
  spells = ns.Kit.spells({
    ["Auto Shot"]       = { auto = true, harm = true },
    ["Hunter's Mark"]   = { mark = 120 },
    ["Serpent Sting"]   = { debuff = 15, slot = "sting" },
    ["Scorpid Sting"]   = { mark = 20, slot = "sting", harm = true },
    ["Immolation Trap"] = { cd = "trap", self = true },
    ["Freezing Trap"]   = { cd = "trap", self = true, cdTime = 20 },   -- shorter, to tell it from the other
    ["Mend Pet"]        = { channel = 5, self = true, needsPet = true },
    ["Raptor Strike"]   = { melee = true, harm = true, queued = true },
  }),
  opener = {
    { spell = "Hunter's Mark", when = function(s) return not s:debuffUp("Hunter's Mark") end, why = "Your shots hit harder." },
    { spell = "Serpent Sting", why = "Pull with it." },
  },
  priority = {
    { spell = "Mend Pet", when = function(s) return s.pet.happy == 1 end, why = "Your pet needs you." },
    { spell = "Serpent Sting", when = function(s) return not s:debuffUp("Serpent Sting") end, why = "Damage over time." },
    { spell = "Raptor Strike", when = function(s) return s.inMelee end, why = "It is on you." },
  },
  filler = { { spell = "Auto Shot", why = "Your bow fires by itself." } },
})
