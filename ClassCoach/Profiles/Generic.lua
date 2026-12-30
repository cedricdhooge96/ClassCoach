-- For a class that Forever may add later: all nine of today have their own file. The rest of
-- the addon counts on a profile, and food, repairs, the journey list and the fight report need no class.
local _, ns = ...

ns.RegisterProfile({
  class = "ANY",
  spec = "General",
  freeDamage = "your auto attack",
  spells = {},
  priority = {},
  filler = {
    { label = "Your main attacks", why = "ClassCoach has no guide for this class yet. The journey list and the fight report do work." },
  },
})
