-- Retribution Paladin (Icy Veins' Forever guide): the Crusader mark, the damage Seal
-- counted from your casts, Judgement and Holy Strike, Exorcism on Undead, Hammer of
-- Wrath only when the game allows it, Seal of Wisdom on low mana, and the Unsealed
-- Wrath Seal switching by weapon speed.
local T = ...
local M = T.M
local check, load, tick, cast, target, missing, errors, nextText = T.check, T.load, T.tick, T.cast, T.target, T.missing, T.errors, T.nextText

local PAL = {
  [20289] = { name = "Seal of Righteousness", cost = 80 }, [20915] = { name = "Seal of Command", cost = 90 },
  [20305] = { name = "Seal of the Crusader", cost = 100 }, [20271] = { name = "Judgement", cost = 30 },
  [680] = { name = "Holy Strike", cost = 30 }, [20116] = { name = "Consecration", cost = 300 },
  [5614] = { name = "Exorcism", cost = 200 }, [5588] = { name = "Hammer of Justice", cost = 60 },
  [20217] = { name = "Blessing of Kings", cost = 80 }, [10291] = { name = "Devotion Aura", cost = 0 },
  [1042] = { name = "Holy Light", cost = 300 }, [20066] = { name = "Repentance", cost = 60 },
}
local function book(extra)
  local spells, list = {}, {}
  for id, sp in pairs(PAL) do spells[id] = sp; list[#list + 1] = id end
  for id, sp in pairs(extra or {}) do spells[id] = sp; list[#list + 1] = id end
  return spells, list
end
local spells, list = book()
M.player({ class = "PALADIN", className = "Paladin", level = 34, mana = 1000, maxMana = 1000, spells = spells, book = list,
  talents = { 0, 0, 24 } })
M.P.swingSpeed = 3.6
local ns = load()
check("paladin profile chosen", ns.C.profile.spec == "Retribution", ns.C.profile.spec)
check("Holy Light found by name", ns.C.spells["Holy Light"] and ns.C.spells["Holy Light"].id == 1042)

local lv = ns.Engine.decodeBuild(ns.C.profile.builds[1].link, "PALADIN", ns.TalentLinks)
local at = function(level) return lv and lv[level - 9] and lv[level - 9].name end
check("leveling link: Seal of Command 22, Repentance 33, Unsealed Wrath 40",
  at(22) == "Seal of Command" and at(33) == "Repentance" and at(40) == "Unsealed Wrath",
  tostring(at(22)) .. " " .. tostring(at(33)) .. " " .. tostring(at(40)))
local shock = ns.Engine.decodeBuild(ns.C.profile.builds[3].link, "PALADIN", ns.TalentLinks)
check("the Shockadin link takes Holy Shock", shock and shock[#shock].name == "Holy Shock", shock and shock[#shock].name)

local f = tick(ns)
check("checklist: a Blessing and an Aura", missing(ns):find("No Blessing") ~= nil and missing(ns):find("No Aura") ~= nil, missing(ns))
M.P.buffs = { ["Blessing of Kings"] = true, ["Devotion Aura"] = true, ["Well Fed"] = true }
M.fire("UNIT_AURA", "player"); M.advance(1)

-- a Beast: Seal of the Crusader, Judgement to mark it, then Seal of Command
target({ name = "Boar", level = 33, hostile = true, guid = "Creature-34", kind = "Beast" })
f = tick(ns)
check("pull: Seal of the Crusader", f.name.text == "Seal of the Crusader", f.name.text)
check("plan: Judgement, then Seal of Command", nextText(f):find("^Judgement > Seal of Command") ~= nil, nextText(f))
check("no Exorcism on a Beast", not nextText(f):find("Exorcism", 1, true), nextText(f))
cast(20305); M.advance(2); f = tick(ns)
check("Seal of the Crusader up out of the fight: open with Judgement", f.name.text == "Judgement", f.name.text)
check("out of reach: run in first", f.why.text:find("run in", 1, true) ~= nil, f.why.text)
M.P.target.inMelee = true; M.advance(0.1); f = tick(ns)
check("in reach (Forever's swing range check): Judgement now", f.why.text:find("In reach", 1, true) ~= nil, f.why.text)
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(0.5); f = tick(ns)
check("in the fight: Judgement marks the enemy", f.name.text == "Judgement" and f.why.text:find("mark", 1, true) ~= nil, f.name.text .. " / " .. f.why.text)
cast(20271); M.P.cooldowns[20271] = M.now + 10; M.advance(1); f = tick(ns)
check("then Seal of Command (slow weapon)", f.name.text == "Seal of Command" and f.why.text:find("marked", 1, true) ~= nil, f.name.text .. " / " .. f.why.text)
cast(20915); M.advance(1.5); f = tick(ns)
check("then Holy Strike", f.name.text == "Holy Strike", f.name.text)
cast(680); M.P.cooldowns[680] = M.now + 10; M.advance(1.5); f = tick(ns)
check("mana high, one enemy: Consecration after Judgement and Holy Strike", f.name.text == "Consecration", f.name.text)
cast(20116); M.P.cooldowns[20116] = M.now + 8; M.advance(1.5); f = tick(ns)
check("all on cooldown: keep hitting", f.name.text == "Melee", f.name.text)
check("no Seal of the Crusader again on a marked enemy", not nextText(f):find("Crusader", 1, true), nextText(f))
M.advance(10); f = tick(ns)
check("Judgement back: Judgement, not a new Seal yet", f.name.text == "Judgement", f.name.text)
cast(20271); M.P.cooldowns[20271] = M.now + 10; M.advance(13); f = tick(ns)   -- the Seal is 27.5 s old
check("Seal of Command about to run out: cast it again", f.name.text == "Seal of Command" and f.why.text:find("runs out", 1, true) ~= nil,
  f.name.text .. " / " .. f.why.text)
check("the smart key leaves Exorcism and Hammer of Wrath to their own keys",
  not ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).sequence:find("Exorcism", 1, true))
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
target(nil)

-- an Undead: pull with Exorcism, and Exorcism in the fight
M.P.cooldowns = {}; M.P.mana = 1000
M.advance(31)
target({ name = "Skeleton", level = 33, hostile = true, guid = "Creature-35", kind = "Undead" })
f = tick(ns)
check("an Undead: pull with Exorcism", f.name.text == "Exorcism", f.name.text)
cast(5614); M.P.cooldowns[5614] = M.now + 15
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(1.5)
for _, id in ipairs({ 20305, 20271, 20915, 680 }) do cast(id); M.P.cooldowns[id] = M.now + 10; M.advance(1.5) end
M.advance(9); M.P.cooldowns[5614] = nil; M.P.cooldowns[20271] = M.now + 5; M.P.cooldowns[680] = M.now + 5; M.P.cooldowns[20116] = M.now + 5; f = tick(ns)
check("its type hidden in the fight: the coach remembers it, Exorcism comes back", f.name.text == "Exorcism", f.name.text)
check("the macro: Repentance and Judgement together", (function()
  for _, m in ipairs(ns.Engine.macros(ns.C.profile, ns.C.lastState)) do
    if m.name == "CC Repent" then return m.body:find("/cast Repentance\n/cast Judgement", 1, true) ~= nil end
  end
end)() == true)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
target(nil)

-- level 44: Unsealed Wrath (switch Seals by weapon speed), Hammer of Wrath, Seal of Wisdom
spells, list = book({ [24275] = { name = "Hammer of Wrath", cost = 300 }, [20166] = { name = "Seal of Wisdom", cost = 120 } })
M.player({ class = "PALADIN", className = "Paladin", level = 44, mana = 2000, maxMana = 2000, spells = spells, book = list,
  talents = { 0, 0, 34 } })
M.P.swingSpeed = 3.6
M.P.unusable = { [24275] = true }   -- the enemy is above 20% health
M.P.buffs = { ["Blessing of Kings"] = true, ["Devotion Aura"] = true, ["Well Fed"] = true }
M.fire("PLAYER_LEVEL_UP", 44); M.fire("SPELLS_CHANGED"); M.advance(31)
target({ name = "Ogre", level = 43, hostile = true, guid = "Creature-44", kind = "Giant" })
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
for _, id in ipairs({ 20305, 20271 }) do cast(id); M.advance(1.5) end
M.P.cooldowns[20271] = M.now + 10
f = tick(ns)
check("44: no Hammer of Wrath while the game says no", f.name.text ~= "Hammer of Wrath" and not nextText(f):find("Hammer of Wrath", 1, true),
  f.name.text .. " > " .. nextText(f))
check("slow weapon: Seal of Command first", f.name.text == "Seal of Command", f.name.text)
cast(20915); M.advance(1.5); cast(680); M.P.cooldowns[680] = M.now + 10; M.advance(9.5); f = tick(ns)
check("three swings with Command: switch to Righteousness", f.name.text == "Seal of Righteousness" and f.why.text:find("Switch", 1, true) ~= nil,
  f.name.text .. " / " .. f.why.text)
cast(20289); M.advance(3.7); f = tick(ns)
check("one swing with Righteousness: back to Command", f.name.text == "Seal of Command", f.name.text)
M.P.unusable = nil; M.advance(0.1); f = tick(ns)
check("below 20%: Hammer of Wrath first", f.name.text == "Hammer of Wrath", f.name.text)
M.P.unusable = { [24275] = true }
-- mana runs low (read between two pulls: in a fight the game hides it)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.P.mana = 400; M.advance(1); tick(ns)
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(0.5); f = tick(ns)
check("mana low: Seal of Wisdom", f.name.text == "Seal of Wisdom", f.name.text .. " / " .. f.why.text)
cast(20166); M.advance(1.5); f = tick(ns)
check("Seal of Wisdom up: no switching back while mana is low", not f.name.text:find("^Seal of"), f.name.text)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
target(nil)

-- Seal of the Crusader makes you swing 40% faster: that reading is not the weapon's speed
M.P.swingSpeed = 3.6 * 0.6; M.fire("SPELLS_CHANGED"); M.advance(2)
check("a haste buff does not make a slow weapon fast", ns.C.swingSpeed == 3.6, tostring(ns.C.swingSpeed))
-- Forever's swing timer: count real swings, not the clock
M.P.mana = 2000; M.P.cooldowns = {}
M.advance(31); tick(ns)
target({ name = "Ogre", level = 43, hostile = true, guid = "Creature-46", kind = "Giant" })
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
for _, id in ipairs({ 20305, 20271 }) do cast(id); M.advance(1.5) end
M.P.cooldowns[20271] = M.now + 20; M.P.cooldowns[680] = M.now + 20
cast(20915); M.advance(0.5)
M.fire("PLAYER_SWING", 3.6, 0); M.advance(1); M.fire("PLAYER_SWING", 3.6, 0); M.advance(12); f = tick(ns)
check("two real swings with Command, though 13 s went by: keep Command", f.name.text ~= "Seal of Righteousness", f.name.text)
M.fire("PLAYER_SWING", 3.6, 0); M.advance(0.1); f = tick(ns)
check("the third swing: switch to Righteousness", f.name.text == "Seal of Righteousness", f.name.text)
M.fire("PLAYER_SWING", 2.0, 2); M.advance(0.1)
check("a ranged swing does not count as a melee one", ns.C.tracker:swingsSince("Seal of Command", M.now) == 3)
-- the game reports the Seal removed (an aura update in the fight): cast it again
cast(20289); M.advance(1); f = tick(ns)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
M.P.buffs = { ["Blessing of Kings"] = true, ["Devotion Aura"] = true, ["Seal of Righteousness"] = true }
M.fire("UNIT_AURA", "player"); M.advance(1.5); tick(ns)
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(0.5); f = tick(ns)
check("Seal of Righteousness up: not cast again yet", f.name.text ~= "Seal of Righteousness" or f.why.text:find("Switch", 1, true) ~= nil, f.name.text)
M.fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { M.auraId("Seal of Righteousness") } }); M.advance(0.1); f = tick(ns)
check("the game says it fell off: a Seal again", f.name.text:find("^Seal of") ~= nil and f.why.text:find("Switch", 1, true) == nil,
  f.name.text .. " / " .. f.why.text)
check("/coach check counts the buff seen falling off", ns.C.dropsSeen == 1, tostring(ns.C.dropsSeen))
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
target(nil)

-- a fast weapon: three swings with Righteousness, one with Command
M.P.mana = 2000; M.P.swingSpeed = 2.4; M.P.cooldowns = {}; M.P.equipped[16] = 12345
M.fire("PLAYER_EQUIPMENT_CHANGED"); M.advance(31); tick(ns)
check("a new weapon: its own speed", ns.C.swingSpeed == 2.4, tostring(ns.C.swingSpeed))
target({ name = "Ogre", level = 43, hostile = true, guid = "Creature-45", kind = "Giant" })
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
for _, id in ipairs({ 20305, 20271 }) do cast(id); M.advance(1.5) end
M.P.cooldowns[20271] = M.now + 10
f = tick(ns)
check("fast weapon: Seal of Righteousness first", f.name.text == "Seal of Righteousness", f.name.text)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1)
check("after the fight: one goal, the first tip", ns.C.lastReport and ns.C.lastReport.goal == ns.C.lastReport.tips[1],
  ns.C.lastReport and tostring(ns.C.lastReport.goal))

-- your race's damage cooldown on the ring (an Orc would have Blood Fury): first on an elite, never on the smart key
spells, list = book({ [24275] = { name = "Hammer of Wrath", cost = 300 }, [20166] = { name = "Seal of Wisdom", cost = 120 },
  [20572] = { name = "Blood Fury", cost = 0 } })
M.player({ class = "PALADIN", className = "Paladin", level = 44, mana = 2000, maxMana = 2000, spells = spells, book = list,
  talents = { 0, 0, 34 } })
M.P.unusable = { [24275] = true }
M.P.buffs = { ["Blessing of Kings"] = true, ["Devotion Aura"] = true, ["Well Fed"] = true }
M.fire("SPELLS_CHANGED"); M.advance(31); tick(ns)
target({ name = "Ogre Boss", level = 45, hostile = true, elite = true, guid = "Creature-47", kind = "Giant" })
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(0.5); f = tick(ns)
check("an elite: Blood Fury first", f.name.text == "Blood Fury", f.name.text .. " / " .. f.why.text)
check("Blood Fury keeps its own key", not ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).sequence:find("Blood Fury", 1, true))
M.P.group = true; M.advance(0.1); f = tick(ns)
check("in a group: Blood Fury first too", f.name.text == "Blood Fury", f.name.text)
local pull
for _, m in ipairs(ns.Engine.macros(ns.C.profile, ns.C.lastState)) do if m.name == "CC Pull" then pull = m.body end end
check("never in the CC Pull macro (its cooldown would stop the sequence)", pull ~= nil and not pull:find("Blood Fury", 1, true), tostring(pull))
M.P.group = nil
-- the report: a resist note is about the enemy, so it is never the goal
local r = ns.Engine.report(ns.C.profile, { duration = 20, casts = { { name = "Judgement", count = 8, mana = 0 } },
  castCount = { Judgement = 8 }, spent = 0, spentBy = {}, missed = 3, missedBy = {}, targets = 1 }, ns.C.lastState)
check("report: the resist note is a note", r.note and r.note:find("resisted", 1, true) ~= nil, tostring(r.note))
check("report: the goal is about your play (Holy Strike unused)", r.goal and r.goal:find("Holy Strike", 1, true) ~= nil, tostring(r.goal))
cast(20572); M.P.cooldowns[20572] = M.now + 120; M.advance(1.5); f = tick(ns)
check("then not again while it cools down", f.name.text ~= "Blood Fury", f.name.text)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
target(nil)
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
check("no tick error", ns.C.lastError == nil, ns.C.lastError)
