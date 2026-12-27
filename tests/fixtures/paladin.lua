-- A small Paladin for the tests of the choices: Blessings, Auras, Seals, heals. Not advice: that is
-- in ClassCoach/Profiles/Paladin.lua.
local _, ns = ...
local Kit = ns.Kit

local SPELLS = {
  ["Blessing of Might"]  = { buff = 300, one = "blessing" },
  ["Blessing of Wisdom"] = { buff = 300, one = "blessing" },
  ["Blessing of Kings"]  = { buff = 300, one = "blessing" },
  ["Devotion Aura"]      = { self = true, one = "aura" },
  ["Retribution Aura"]   = { self = true, one = "aura" },
  ["Seal of Righteousness"] = { buff = 30, one = "seal" },
  ["Seal of the Crusader"]  = { buff = 30, one = "seal" },
  ["Judgement"]     = { harm = true, offGcd = true, cdTime = function(s) return 10 - (s:talent("Improved Judgement") or 0) end },
  ["Exorcism"]      = { harm = true },
  ["Holy Light"]    = {},
}
local CASTERS = { PRIEST = true, MAGE = true, WARLOCK = true, DRUID = true, SHAMAN = true }

-- Yours, unless another Paladin already gives it: then the next one.
local function first(s, ...)
  for _, key in ipairs({ ... }) do if s:known(key) and s:taken(key) ~= true then return key end end
end
local CHOICES = {
  { id = "blessing", name = "Blessing", of = { "Blessing of Might", "Blessing of Wisdom", "Blessing of Kings" },
    pick = function(s)
      if s.role == "heal" then return first(s, "Blessing of Wisdom", "Blessing of Kings"), "You heal: mana back every 5 seconds." end
      if s.role == "tank" or s.level >= 40 then return first(s, "Blessing of Kings", "Blessing of Might"), "10% more of everything you have." end
      return first(s, "Blessing of Might", "Blessing of Kings"), "Alone: more damage with every hit."
    end,
    rows = {
      { "Blessing of Might", "Alone, up to level 39: more damage with every hit." },
      { "Blessing of Kings", "From level 40, or when you tank: 10% more of everything." },
      { "Blessing of Wisdom", "When you heal: mana back every 5 seconds." },
    },
    friend = function(_, who)
      if (who.role == "heal" or CASTERS[who.class]) and not who.taken["Blessing of Wisdom"] then return "Blessing of Wisdom", "They live on mana." end
      if not who.taken["Blessing of Kings"] then return "Blessing of Kings", "10% more of everything." end
      return "Blessing of Might", "More damage with every hit."
    end,
    note = "One Blessing from you on each player: a new one replaces it." },
  { id = "aura", name = "Aura", of = { "Devotion Aura", "Retribution Aura" },
    pick = function(s) if s.role == "tank" then return "Devotion Aura", "You are hit less hard." end return "Retribution Aura", "Who hits you is hurt." end,
    also = function(s) return s.level < 20 and "Devotion Aura" or nil end,
    rows = { { "Devotion Aura", "More armor." }, { "Retribution Aura", "Hurts who hits you." } } },
  { id = "seal", name = "Seal", kind = "info", of = { "Seal of Righteousness", "Seal of the Crusader" },
    pick = function() return "Seal of Righteousness", "Holy damage with every swing." end,
    rows = { { "Seal of Righteousness", "Most of the time." }, { "Seal of the Crusader", "First, to judge it on a tough enemy." } } },
}
local function spec(name, role, default)
  ns.RegisterProfile({
    class = "PALADIN", spec = name, role = role, default = default, freeDamage = "your melee swings",
    spells = Kit.spells(SPELLS), choices = CHOICES,
    opener = { { spell = "Seal of Righteousness", when = function(s) return s:buffLeft("Seal of Righteousness") == 0 end, why = "Your Seal first." },
      { spell = "Judgement", why = "It reaches further than your weapon." } },
    priority = {
      { spell = "Seal of Righteousness", when = function(s) return s.role ~= "heal" and s:buffLeft("Seal of Righteousness") == 0 end, why = "Your Seal ran out." },
      { spell = "Judgement", why = "It costs little and does not use up the Seal." },
    },
    support = role == "heal" and { { spell = "Holy Light", why = "Your big heal." } } or nil,
    bars = {
      fight = { { "Judgement" }, { "Seal of Righteousness" } }, react = { { "Holy Light" } },
      prep = { { "Blessing of Might" }, { "Blessing of Wisdom" }, { "Blessing of Kings" }, { "Devotion Aura" }, { "Retribution Aura" } },
    },
    filler = { { label = "Heal", when = function(s) return s.inGroup and s.role == "heal" end, why = "Click the player who gets hurt." },
      { label = "Melee", why = "Your swings cost nothing." } },
  })
end
spec("Retribution", "damage", true)
spec("Protection", "tank")
spec("Holy", "heal")
