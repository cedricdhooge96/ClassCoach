-- A small Warrior for the tests of the engine: stances, rage, procs, shouts. Not advice: that is
-- in ClassCoach/Profiles/Warrior.lua.
local _, ns = ...
local Kit = ns.Kit

local SPELLS = {
  ["Battle Stance"]    = { isForm = "battle" },
  ["Defensive Stance"] = { isForm = "defensive" },
  ["Berserker Stance"] = { isForm = "berserker" },
  ["Charge"]       = { form = "battle", harm = true },
  ["Rend"]         = { form = { "battle", "defensive" }, melee = true, bleed = true, debuff = 15 },
  ["Overpower"]    = { form = "battle", melee = true, harm = true, proc = true },
  ["Execute"]      = { form = { "battle", "berserker" }, melee = true, harm = true, proc = true },
  ["Revenge"]      = { form = "defensive", melee = true, harm = true, proc = true },
  ["Taunt"]        = { form = "defensive", harm = true },
  ["Sunder Armor"] = { melee = true, harm = true, mark = 30, stacks = 5 },
  ["Heroic Strike"] = { melee = true, harm = true, queued = true },
  ["Thunder Clap"] = { form = "battle", harm = true, mark = 14 },
  ["Pummel"]       = { form = "berserker", melee = true, harm = true, interrupt = true },
  ["Shield Bash"]  = { form = { "battle", "defensive" }, melee = true, harm = true, interrupt = true },
  ["Bloodrage"]    = { self = true, offGcd = true },
  ["Battle Shout"] = { buff = function(s) return s:talent("Booming Voice") == 5 and 180 or 120 end },
}
local CHOICES = {
  { id = "stance", name = "Stance", kind = "form", of = { "Battle Stance", "Defensive Stance", "Berserker Stance" },
    pick = function(s)
      if s.role == "tank" then return "Defensive Stance", "You take 10% less damage and enemies stay on you." end
      return "Battle Stance", "Charge only works in it."
    end,
    rows = { { "Battle Stance", "To start a fight: Charge only works in it." }, { "Defensive Stance", "When you tank." }, { "Berserker Stance", "To hit harder." } } },
}
local function due(key) return function(s) return s:debuffLeft(key) < 2 end end
local function shout(s) return s:buffLeft("Battle Shout") == 0 end

local BARS = {
  react = { { "Shield Bash" }, { "Pummel" } },
  prep = { { "Battle Shout" } },
  forms = {
    battle = { { "Charge" }, { "Rend" }, { "Overpower" }, { "Execute" }, { "Heroic Strike" }, { "Thunder Clap" }, { "Sunder Armor" } },
    defensive = { { "Taunt" }, { "Revenge" }, { "Sunder Armor" }, { "Rend" } },
    berserker = { { "Rend" }, { "Execute" }, { "Heroic Strike" } },
  },
}

ns.RegisterProfile({
  class = "WARRIOR", spec = "Arms", default = true, power = "rage", freeDamage = "your melee swings",
  spells = Kit.spells(SPELLS), choices = CHOICES,
  opener = {
    { spell = "Battle Shout", power = 10, when = shout, why = "Shout first: more attack power." },
    { spell = "Charge", why = "You run at it and it is stunned for a moment." },
  },
  priority = {
    { spell = "Execute", why = "It is nearly dead: this hits hardest." },
    { spell = "Overpower", why = "It dodged: this cannot be dodged." },
    { spell = "Battle Shout", power = 10, when = shout, why = "Your shout ran out." },
    { spell = "Thunder Clap", enemies = 3, when = due("Thunder Clap"), why = "Three enemies: slow them all." },
    { spell = "Rend", when = due("Rend"), why = "It bleeds." },
    { spell = "Heroic Strike", power = 30, form = { "battle", "berserker" }, why = "Rage to spare: it goes with your next swing." },
  },
  filler = { { label = "Melee", why = "Your swings bring rage." } },
  bars = BARS,
})

ns.RegisterProfile({
  class = "WARRIOR", spec = "Protection", role = "tank", power = "rage", freeDamage = "your melee swings",
  spells = Kit.spells(SPELLS), choices = CHOICES,
  opener = { { spell = "Taunt", why = "Pull with it: it has to come to you." } },
  priority = {
    { spell = "Taunt", when = function(s) return s.tanking == false end, why = "It hits somebody else: bring it back." },
    { spell = "Revenge", why = "You blocked: the cheapest strike you have." },
    { spell = "Sunder Armor", when = function(s) return s:stacks("Sunder Armor") < 5 or s:debuffLeft("Sunder Armor") < 5 end,
      why = function(s) return ("Sunder Armor: %d of 5."):format(s:stacks("Sunder Armor") + 1) end },
  },
  bars = BARS,
  filler = { { label = "Melee", why = "Your swings bring rage." } },
})
