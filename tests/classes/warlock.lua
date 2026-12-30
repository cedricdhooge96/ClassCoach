-- Affliction Warlock: damage over time per enemy, resists, the demon, the wand, the smart
-- key's whole fight, and the ring that follows the key.
local T = ...
local M = T.M
M.readable.mana = "rest"   -- this test sets your mana and looks at the advice that follows
local check, load, tick, cast, target, missing, journey, errors, nextText, dotIcons, timers = T.check, T.load, T.tick, T.cast, T.target, T.missing, T.journey, T.errors, T.nextText, T.dotIcons, T.timers

M.player({
  class = "WARLOCK", className = "Warlock", level = 12, mana = 300, maxMana = 300,
  spells = {
    [686] = { name = "Shadow Bolt", cost = 25 }, [695] = { name = "Shadow Bolt", cost = 40 },
    [348] = { name = "Immolate", cost = 25 }, [172] = { name = "Corruption", cost = 35, text = "Corrupts the target, causing 40 Shadow damage over 12 sec." },
    [980] = { name = "Bane of Agony", cost = 25 }, [1454] = { name = "Life Tap", cost = 0 },
    [1120] = { name = "Drain Soul", cost = 55 }, [5782] = { name = "Fear", cost = 40 },
    [687] = { name = "Demon Skin", cost = 50 }, [688] = { name = "Summon Imp", cost = 60 },
    [697] = { name = "Summon Voidwalker", cost = 100 }, [5019] = { name = "Shoot", cost = 0 },
  },
  book = { 686, 695, 348, 172, 980, 1454, 1120, 5782, 687, 688, 697, 5019 },
  equipped = { [18] = 11287 },
})
local ns = load()
check("warlock profile chosen", ns.C.profile.spec == "Affliction", ns.C.profile.spec)
-- Icons: the picture the game shows wins over the spell id's own picture
local agony = function() return ns.C.spells["Bane of Agony"].icon end
check("icon: the spell id's own when nothing better is known", agony() == "Interface\\Icons\\spell_980", tostring(agony()))
M.P.bookIcons = { [980] = 136139 }
M.fire("SPELLS_CHANGED"); M.advance(1)
check("icon: the spellbook's picture comes before the id's", agony() == 136139, tostring(agony()))
M.P.barIcons = { [980] = 237514 }
M.P.actions[7] = 980; M.P.bindings.ACTIONBUTTON7 = "7"
M.fire("ACTIONBAR_SLOT_CHANGED", 7); M.advance(1)
check("icon: the action bar button's picture comes first", agony() == 237514, tostring(agony()))
M.P.actions[7] = nil; M.P.bindings.ACTIONBUTTON7 = nil; M.P.barIcons, M.P.bookIcons = nil, nil
M.fire("SPELLS_CHANGED"); M.advance(1)
check("icon: back to the id's own when both are gone", agony() == "Interface\\Icons\\spell_980", tostring(agony()))
local f = tick(ns)
check("checklist: no demon, and no Soul Shard for a better one: the Imp", missing(ns):find("No demon") ~= nil and f.missing[1].spell == "Summon Imp", tostring(f.missing[1].spell))
M.P.items[6265] = 2; f = tick(ns)
check("checklist: no demon, fixed by the Voidwalker", missing(ns):find("No demon") ~= nil and f.missing[1].spell == "Summon Voidwalker", missing(ns) .. " / " .. tostring(f.missing[1].spell))
M.P.pet = { family = "Voidwalker" }
M.P.buffs = { ["Demon Skin"] = true, ["Well Fed"] = true }
M.P.items[6265] = 2
M.fire("UNIT_AURA", "player")
f = tick(ns)
check("checklist clear with pet", not missing(ns):find("demon"), missing(ns))
M.P.health = 80; f = tick(ns)
check("health is always hidden (the game's documentation): nothing is said about it", missing(ns):find("Health", 1, true) == nil, missing(ns))
M.readable.health = true; f = tick(ns)
check("on a client that shows it: low health, with the number on the icon", missing(ns):find("Health 40%%") ~= nil and f.missing[1].badgeText.text == "40", missing(ns))
M.readable.health = nil; M.P.health = 200
target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-5" })
f = tick(ns)
check("opener Bane of Agony", f.name.text == "Bane of Agony", f.name.text)
check("opener is told for the Voidwalker", f.why.text:find("Send your Voidwalker in and cast Bane of Agony at once") ~= nil, f.why.text)
check("warlock chain", nextText(f) == "Corruption > Immolate", nextText(f))
check("durations read from the spell text", ns.C.spells["Corruption"].duration == 12 and ns.C.spells["Bane of Agony"].duration == 24,
  tostring(ns.C.spells["Corruption"].duration))

-- The pull lands a moment before combat starts: it still counts.
cast(980); M.advance(0.4)
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
f = tick(ns)
check("pull spell counted in the fight", ns.C.tracker:castsOnTarget("g:Creature-5", "Bane of Agony") == 1)
check("mana start includes the pull spell", ns.C.tracker.fight.manaStart == 300, ns.C.tracker.fight.manaStart)
check("then Corruption", f.name.text == "Corruption", f.name.text)
check("the step nearest the ring shows Bane ticking", f.done[1].shown and f.done[1].timer.text == "24s" and rawget(f.done[1], "title") == "Bane of Agony", f.done[1].timer.text)
check("no line of words for timers any more", f.dots.text == "" and f.leftLabel.text == "already cast", f.dots.text)
check("above the ring: Bane of Agony as a debuff icon with its time left", dotIcons(f) == "Bane of Agony 24s"
  and f.dotIcons[1].icon.texture ~= nil and rawget(f.dotIcons[1], "duration") == 24, dotIcons(f))
cast(172); M.advance(2); f = tick(ns)
check("then Immolate (mana high)", f.name.text == "Immolate", f.name.text)
cast(348); M.advance(2); f = tick(ns)
check("then wand", f.name.text == "Shoot", f.name.text)
check("chain says when Corruption comes back", nextText(f) == "Corruption in 8s", nextText(f))
check("two done slots, the latest nearest the ring", f.done[1].timer.text == "13s" and f.done[2].timer.text == "8s", f.done[1].timer.text .. "/" .. f.done[2].timer.text)
check("every spell ticking on the enemy as an icon above the ring, in the order you cast them", dotIcons(f) == "Bane of Agony 20s, Corruption 8s, Immolate 13s"
  and f.dots.text == "", dotIcons(f) .. " / " .. f.dots.text)
local x1, x3 = f.dotIcons[1].point[4], f.dotIcons[3].point[4]
check("the icons sit centred above the ring", x1 == -x3 and x1 < 0 and f.dotIcons[2].point[4] == 0 and f.dotIcons[1].point[3] == "TOP",
  tostring(x1) .. "/" .. tostring(x3))
local startBefore = rawget(f.dotIcons[2], "start")
M.advance(0.2); f = tick(ns)
check("the sweep is not restarted while the spell just ticks", rawget(f.dotIcons[2], "start") == startBefore)
ClassCoachDB.showDots = false; f = tick(ns)
check("the setting hides them", dotIcons(f) == "", dotIcons(f))
ClassCoachDB.showDots = nil; f = tick(ns)
-- How many steps show on each side is a setting (0 to 4)
check("by default two before, two after", f.done[2].shown and not f.done[3].shown and not f.upcoming[3].shown)
ClassCoachDB.stepsBefore, ClassCoachDB.stepsAfter = 4, 4
f = tick(ns)
check("four before: all three casts on this enemy show, the latest nearest", f.done[1].shown and f.done[2].shown and f.done[3].shown and not f.done[4].shown
  and f.done[1].timer.text == "13s" and f.done[2].timer.text == "8s" and f.done[3].timer.text == "19s" and f.dots.text == "",
  tostring(f.done[2].timer.text) .. "/" .. tostring(f.done[3].timer.text) .. "/" .. f.dots.text)
check("steps further from the ring are smaller and sit higher", rawget(f.done[1], "width") == 34 and rawget(f.done[4], "width") == 22
  and f.done[1].point[5] == 0 and f.done[4].point[5] == 45 and f.upcoming[4].point[4] == 218, tostring(f.done[4].point[5]))
check("the captions sit outside the outermost step, never over the ring", f.leftLabel.point[4] < -(170 + 13) and f.chainLabel.point[4] > 74 + 17,
  tostring(f.leftLabel.point[4]) .. "/" .. tostring(f.chainLabel.point[4]))
ClassCoachDB.stepsBefore, ClassCoachDB.stepsAfter = 0, 1
f = tick(ns)
check("none before", not f.done[1].shown and not f.done[2].shown and not f.done[3].shown and not f.done[4].shown)
check("one after: the list under the icon names one step at most", not f.upcoming[2].shown and not nextText(f):find(">", 1, true), nextText(f))
ClassCoachDB.stepsAfter = 0
f = tick(ns)
check("none after: only the current step", not f.upcoming[1].shown and f.name.text == "Shoot" and nextText(f) == "", nextText(f))
ClassCoachDB.stepsBefore, ClassCoachDB.stepsAfter = "lots", -3
f = tick(ns)
local sane = { ns.Panel.steps(ClassCoachDB) }
check("a damaged setting falls back to a sane count", sane[1] == 2 and sane[2] == 0 and f.done[2].shown and not f.upcoming[1].shown, sane[1] .. "/" .. sane[2])
ClassCoachDB.stepsBefore, ClassCoachDB.stepsAfter = 2, 2
f = tick(ns)
M.advance(8.5); f = tick(ns)
check("Corruption ran out: cast it again", f.name.text == "Corruption", f.name.text)
cast(172); M.advance(1.5)

-- A second enemy joins: its own timers, and the first one keeps ticking.
target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-6" })
f = tick(ns)
check("new enemy needs its own Bane", f.name.text == "Bane of Agony", f.name.text)
check("other enemy still ticking", f.dots.text == "1 other enemy still ticking", f.dots.text)
check("no done slots on a fresh enemy", not f.done[1].shown and not f.done[2].shown)
target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-5" })
f = tick(ns)
check("back on the first: its timers are remembered", f.name.text == "Shoot" and timers(f):find("Corruption") ~= nil, f.name.text .. " / " .. timers(f))
-- Immolate started on this enemy, then you pick the other one before it lands: it is this enemy's
M.fire("UNIT_SPELLCAST_START", "player", "cast-1", 348)
M.advance(1)
target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-6" })
cast(348); M.advance(1); f = tick(ns)
check("a cast lands on the enemy it was started on: the new target still needs Immolate",
  ns.C.tracker:debuffLeft("g:Creature-6", "Immolate", M.now) == 0 and ns.C.tracker:debuffLeft("g:Creature-5", "Immolate", M.now) > 0,
  tostring(ns.C.tracker:debuffLeft("g:Creature-6", "Immolate", M.now)))
target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-5" })
M.advance(0.5); f = tick(ns)
-- a resist on the enemy you just switched to never undoes a spell that landed on the other one
cast(172); M.advance(0.2)
target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-6" })
M.fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32); M.advance(0.1)
check("a resist on the other enemy leaves this one's Corruption alone", ns.C.tracker:debuffLeft("g:Creature-5", "Corruption", M.now) > 10,
  tostring(ns.C.tracker:debuffLeft("g:Creature-5", "Corruption", M.now)))
target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-5" })
M.advance(0.5); f = tick(ns)

M.P.mana = 50; M.advance(3); f = tick(ns)
check("low mana: Life Tap", f.name.text == "Life Tap", f.name.text)
check("low mana advice", f.status.text:find("Life Tap") ~= nil, f.status.text)
M.advance(10)
M.P.target.dead = true   -- only a kill teaches a kill time
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
local tips = table.concat(ns.C.lastReport.tips, " | ")
check("no tip for casting together with the Voidwalker: that is how the pull key works now", not tips:find("Voidwalker", 1, true), tips)
check("dots forgotten after the fight", #ns.C.tracker:dotsOn("g:Creature-5", M.now) == 0)
check("kill time learned", ClassCoachCharDB.kill and ClassCoachCharDB.kill.n == 1 and ClassCoachCharDB.kill.avg > 10, ClassCoachCharDB.kill and ClassCoachCharDB.kill.avg)
check("kill time: the middle of your last few single-enemy kills", ClassCoachCharDB.kill.v == 2 and #ClassCoachCharDB.kill.recent == 1
  and ClassCoachCharDB.kill.recent[1] == ClassCoachCharDB.kill.avg)

-- Enemy nearly dead (by your usual kill time): no new damage over time.
ClassCoachCharDB.kill = { avg = 8, n = 5 }
M.P.mana = 300; target({ name = "Wolf", level = 11, hostile = true, guid = "Creature-7" })
M.advance(1); f = tick(ns)
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
f = tick(ns)
check("short fights: Bane of Agony is skipped", f.name.text == "Corruption", f.name.text)
cast(172); M.advance(6); f = tick(ns)
check("late in the fight: no Immolate, just wand", f.name.text == "Shoot", f.name.text)
check("and it says why", f.status.text:find("nearly dead") ~= nil, f.status.text)
check("the step after the wand: what comes back once this enemy outlasts your usual kill", nextText(f) == "Bane of Agony in 2s", nextText(f))
M.advance(2.5); f = tick(ns)
check("it outlasted your usual kill: a tougher one, damage over time again", f.name.text == "Bane of Agony" and not f.status.text:find("nearly dead"), f.name.text .. " / " .. f.status.text)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
ClassCoachCharDB.kill = nil

-- Enemy ids hidden and no nameplates: every target change is a new enemy, timers never leak across.
M.P.instance = true
target({ name = "Boar", level = 11, hostile = true, guid = "Creature-8" })
M.advance(1); f = tick(ns)
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
cast(980); cast(172); M.advance(1.5); f = tick(ns)
check("hidden ids: timers on the current enemy work", timers(f):find("Bane of Agony %d+s") ~= nil, timers(f))
target({ name = "Boar", level = 11, hostile = true, guid = "Creature-9" })
f = tick(ns)
check("hidden ids: the next enemy starts clean", f.name.text == "Bane of Agony", f.name.text)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
M.P.instance = nil
target(nil)

-- The Imp: no waiting, and a nudge towards the Voidwalker when solo.
M.P.pet = { family = "Imp" }; M.advance(1); f = tick(ns)
check("Imp out: nudge to the Voidwalker", missing(ns):find("Better: Summon Voidwalker", 1, true) ~= nil, missing(ns))
target({ name = "Boar", level = 11, hostile = true, guid = "Creature-10" })
f = tick(ns)
check("Imp pull text", f.why.text:find("Imp out: cast Bane of Agony right away") ~= nil, f.why.text)
target(nil)
-- Family hidden: the last summon you cast is remembered.
M.P.pet = {}; cast(697); M.advance(1); f = tick(ns)
check("demon known from the summon cast", ns.C.lastState.demon == "Voidwalker", tostring(ns.C.lastState.demon))

-- A fight without the demon
M.P.pet = nil; M.P.mana = 300; M.advance(1); f = tick(ns)
target({ name = "Boar", level = 11, hostile = true, guid = "Creature-11" })
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
cast(980); M.advance(10)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
tips = table.concat(ns.C.lastReport.tips, " | ")
check("no-demon tip", tips:find("demon") ~= nil, tips)
target(nil)

-- Macros
M.P.pet = { family = "Voidwalker" }; M.advance(1); tick(ns)
SlashCmdList.CLASSCOACH("macros")
local pull = M.macros[GetMacroIndexByName("CC Pull")]
check("pull macro made", pull ~= nil and pull.perChar == true)
check("pull macro: demon in and one fixed spell on the same press", pull and pull.body ==
  "#showtooltip\n/petattack [harm,nodead]\n/cast Bane of Agony",
  pull and pull.body)
check("wand macro made; the retired demon and opener macros are not", GetMacroIndexByName("CC Wand") > 0
  and GetMacroIndexByName("CC Demon") == 0 and GetMacroIndexByName("CC Open") == 0)
check("macros fit the game's limit", #pull.body <= 255)
-- A client that hands macro text back changed must not make us rewrite it forever.
local realBody, edits = GetMacroBody, 0
local realEdit = EditMacro
GetMacroBody = function(i) return (realBody(i) or "") .. "\n" end
EditMacro = function(...) edits = edits + 1; return realEdit(...) end
for _ = 1, 3 do M.fire("SPELLS_CHANGED"); M.advance(1); tick(ns) end
check("unchanged macros are not rewritten", edits == 0, edits)
GetMacroBody, EditMacro = realBody, realEdit
-- Short kills change the plan, but not CC Pull: one key must cast the same spell every fight.
ClassCoachCharDB.kill = { avg = 7, n = 5 }
target({ name = "Boar", level = 11, hostile = true, guid = "Creature-12" })
M.advance(1); tick(ns)
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
cast(172); M.advance(6)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
pull = M.macros[GetMacroIndexByName("CC Pull")]
check("the pull macro does not follow the plan", pull.body == "#showtooltip\n/petattack [harm,nodead]\n/cast Bane of Agony", pull.body)
ClassCoachCharDB.kill = nil; target(nil)
-- No wand: no filler rides along, the pull stays one spell.
M.P.equipped = {}; M.fire("PLAYER_EQUIPMENT_CHANGED"); M.advance(1); tick(ns); M.advance(1)
SlashCmdList.CLASSCOACH("macros")
pull = M.macros[GetMacroIndexByName("CC Pull")]
check("no wand: still the one pull spell, no sequence", pull.body == "#showtooltip\n/petattack [harm,nodead]\n/cast Bane of Agony", pull.body)

-- A resisted spell: the game only says "something was resisted on your target".
M.P.equipped = { [18] = 11287 }; M.fire("PLAYER_EQUIPMENT_CHANGED"); M.advance(1); tick(ns)
M.P.mana = 300
target({ name = "Murloc", level = 12, hostile = true, guid = "Creature-40" })
M.advance(1); tick(ns)
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
cast(980); M.fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32)
M.advance(0.1); f = tick(ns)
check("resisted: the coach asks for the same spell again", f.name.text == "Bane of Agony", f.name.text)
check("and says why", f.why.text == "Bane of Agony was resisted. Cast it again.", f.why.text)
check("the icon nearest the ring shows the miss", f.done[1].timer.text == "miss", tostring(f.done[1].timer.text))
check("a resisted cast does not count as on the enemy", ns.C.tracker:castsOnTarget("g:Creature-40", "Bane of Agony") == 0
  and not timers(f):find("Bane of Agony %d+s"), timers(f))
cast(980); M.advance(1.5); f = tick(ns)
check("it landed the second time", f.name.text == "Corruption" and timers(f):find("Bane of Agony %d+s") ~= nil, f.name.text .. " / " .. timers(f))
cast(172); M.advance(1.2)
M.fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32); f = tick(ns)
check("a resist long after your cast is someone else's", f.name.text ~= "Corruption" and timers(f):find("Corruption %d+s") ~= nil, f.name.text .. " / " .. timers(f))
-- a resisted refresh keeps the old one running
M.advance(1); local left = ns.C.tracker:debuffLeft("g:Creature-40", "Corruption", M.now)
cast(172); M.fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32)
check("a resisted recast leaves the running one alone", math.abs(ns.C.tracker:debuffLeft("g:Creature-40", "Corruption", M.now) - left) < 0.01)
-- immune: with a pet out it takes a second cast to be sure (the first may have been the Imp's)
cast(348); M.fire("UNIT_COMBAT", "target", "IMMUNE", "", 0, 4)
M.advance(1.5); cast(348); M.fire("UNIT_COMBAT", "target", "IMMUNE", "", 0, 4)
M.advance(0.2); f = tick(ns)
check("immune: not suggested again on this enemy", f.name.text ~= "Immolate" and not nextText(f):find("Immolate"), f.name.text .. " / " .. nextText(f))
check("immune: explained", f.status.text:find("immune to Immolate") ~= nil, f.status.text)
check("immune: marked on the icon nearest the ring", f.done[1].timer.text == "immune", tostring(f.done[1].timer.text))
M.advance(12)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
check("the report counts resists", ns.C.lastReport.headline:find("4 resisted") ~= nil, ns.C.lastReport.headline)
check("and puts them in perspective", table.concat(ns.C.lastReport.tips, " | "):find("4 of your 6 casts were resisted") ~= nil, table.concat(ns.C.lastReport.tips, " | "))
target(nil); M.advance(1); tick(ns)

-- The smart key: one key walks the plan as the game's own /castsequence.
check("no secure button until you ask for the smart key", ns.Smart.button == nil)
M.P.mana = 300; M.advance(1); tick(ns)
SlashCmdList.CLASSCOACH("errors")
SlashCmdList.CLASSCOACH("smart")
local b = ns.Smart.button
local text = b and b:GetAttribute("cc-text") or ""
check("smart key: made and loaded with one cast sequence", b ~= nil and text:find("\n/castsequence reset=target/combat Bane of Agony, Corruption, Immolate, Shoot, ", 1, true) ~= nil, text)
check("smart key: it fits one macro, and every press also sends the demon in", #text <= 255 and text:find("^/petattack %[pet,@target,harm,nodead%]\n") ~= nil, text)
local steps = table.concat(ns.Smart.describe(), ", ")
check("the key holds a whole fight: each damage over time again as it runs out, the wand between", steps:find("^1 Bane of Agony, 2 Corruption, 3 Immolate, 4 Shoot, 5 Corruption, 6 Shoot") ~= nil
  and steps:find("(then it starts over)", 1, true) ~= nil, steps)
check("Life Tap is never on the key", not steps:find("Life Tap"), steps)
check("the wand is written Shoot when the game would not follow !Shoot in a sequence", text:find(", Shoot,", 1, true) ~= nil and not text:find("!Shoot", 1, true), text)
M.bangSpells = true; ns.C.syncSmart()
check("... and !Shoot (never switches a firing wand off) when it would", b:GetAttribute("cc-text"):find(", !Shoot,", 1, true) ~= nil, b:GetAttribute("cc-text"))
M.bangSpells = nil; ns.C.syncSmart()
M.P.mana = 300; M.advance(2.5); tick(ns); M.advance(2.5); tick(ns)
check("a plan that only flickers is never loaded", (function()
  local before = ns.C.planSeen
  ns.C.planNext = "flicker"; M.advance(2.1); tick(ns)
  return ns.C.planSeen == before
end)())
target({ name = "Crab", level = 12, hostile = true, guid = "Creature-41" })
M.advance(1); tick(ns)
local kind, what = M.press(b)
check("first press: the sequence's first spell, and the demon goes in with it", what == "Bane of Agony" and M.ranText:find("/petattack", 1, true) ~= nil, tostring(what))
kind, what = M.press(b)
check("a cast that did not go off (out of range): the next press is the same spell, nothing skipped", what == "Bane of Agony", tostring(what))
cast(980); M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
kind, what = M.press(b)
check("once it went off: Corruption", what == "Corruption", tostring(what))
cast(172); kind, what = M.press(b)
check("then Immolate", what == "Immolate", tostring(what))
cast(348); kind, what = M.press(b)
check("then the wand", what == "Shoot", tostring(what))
cast(5019); kind, what = M.press(b)
check("after the wand: the spell that runs out first, Corruption", what == "Corruption", tostring(what))
M.channeling = true; kind = M.press(b); M.channeling = false
check("never cuts off a channel", kind == nil)
kind = M.press(b, "RightButton")
check("other mouse buttons on the key do nothing", kind == nil)
local ok = pcall(b.SetAttribute, b, "cc-text", "/cast Fear")
check("the addon cannot touch the key during a fight", ok == false and ns.C.syncSmart() == false)
target({ name = "Crab", level = 12, hostile = true, guid = "Creature-42" })
kind, what = M.press(b)
check("a new target: the game starts the sequence over by itself", what == "Bane of Agony", tostring(what))
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
check("fight over: back at the start too", ns.Smart.status().step == 1, tostring(ns.Smart.status().step))

-- The coach follows the smart key: the ring shows what the key's next press casts, always.
local killKept = ClassCoachCharDB.kill
ClassCoachCharDB.kill = nil
M.P.bindings["CLICK ClassCoachSmartButton:LeftButton"] = "1"
M.P.mana, M.P.maxMana = 900, 900   -- a long fight: Immolate is only asked for while there is mana to spare
local function keyNext() return ns.Smart.status().nextLabel end
target({ name = "Crab", level = 12, hostile = true, guid = "Creature-43" })
M.advance(2.1); f = tick(ns)
check("follow: before the pull the ring is the key's first step, on the key", f.name.text == keyNext() and f.name.text == "Bane of Agony" and f.key.text == "1", f.name.text .. "/" .. tostring(f.key.text))
check("follow: what comes next is the key's own order", nextText(f) == "Corruption > Immolate", nextText(f))
M.press(b); M.advance(1.5); f = tick(ns)   -- out of range: nothing went off
check("follow: out of range, the ring and the key both stay on Bane of Agony", f.name.text == "Bane of Agony" and keyNext() == "Bane of Agony" and f.key.text == "1", f.name.text)
M.press(b); cast(980); M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); M.advance(1.5); f = tick(ns)
check("follow: Corruption, as on the key", f.name.text == "Corruption" and keyNext() == "Corruption" and f.key.text == "1", f.name.text)
M.press(b); cast(172); M.advance(1.5); f = tick(ns)
check("follow: Immolate, as on the key", f.name.text == "Immolate" and keyNext() == "Immolate" and f.key.text == "1", f.name.text)
M.press(b); cast(348); M.advance(2); f = tick(ns)
check("follow: the wand, as on the key", f.name.text == "Shoot" and keyNext() == "Shoot" and f.key.text == "1", f.name.text)
M.press(b); cast(5019); M.advance(1); f = tick(ns)
check("follow: wand firing; next is the key's next, Corruption, with when", f.name.text == "Shoot" and keyNext() == "Corruption"
  and nextText(f):find("^Corruption in %d+s > Shoot") ~= nil, f.name.text .. " / " .. nextText(f))
for _ = 1, 40 do M.advance(0.5); f = tick(ns); if f.name.text ~= "Shoot" then break end end
check("follow: Corruption ran out: the ring and the key both say Corruption", f.name.text == "Corruption" and keyNext() == "Corruption" and f.key.text == "1", f.name.text .. "/" .. tostring(keyNext()))
M.press(b); cast(172); M.advance(1.5); f = tick(ns)
check("follow: then the wand again", f.name.text == "Shoot" and keyNext() == "Shoot", f.name.text .. "/" .. tostring(keyNext()))
-- the wand step skipped: Immolate runs out while the key is still on the wand step before it
for _ = 1, 40 do M.advance(0.5); f = tick(ns); if f.name.text ~= "Shoot" or f.why.text:find("then Immolate") then break end end
check("follow: the key's wand step comes first, then the spell after it", f.name.text == "Shoot" and keyNext() == "Shoot" and f.key.text == "1"
  and f.why.text:find("then Immolate") ~= nil and nextText(f):find("^Immolate") ~= nil, f.name.text .. " / " .. f.why.text .. " / " .. nextText(f))
M.press(b); cast(5019); M.advance(0.2); f = tick(ns)
check("follow: then Immolate on the key", f.name.text == "Immolate" and keyNext() == "Immolate" and f.key.text == "1", f.name.text)
-- a resist: the cast went off, so the sequence moved on; the coach asks for it again with its own key
M.P.mana = 900
M.press(b); cast(348); M.fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32); M.advance(0.1); f = tick(ns)
check("follow: resisted: the coach asks for it again, and not with the smart key", f.name.text == "Immolate" and f.key.text ~= "1"
  and f.why.text:find("resisted") ~= nil, f.name.text .. "/" .. tostring(f.key.text) .. " " .. f.why.text)
-- low mana: Life Tap is not on the key, so the coach asks for it with its own key
M.P.mana = 40; M.advance(0.5); f = tick(ns)
check("follow: low mana, the coach takes over with Life Tap and not the smart key", f.name.text == "Life Tap" and f.key.text ~= "1", f.name.text .. "/" .. tostring(f.key.text))
M.P.mana, M.P.maxMana = 300, 300
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
ClassCoachCharDB.kill = killKept
-- pulled with the wand anyway: the time on the enemy starts with your first real spell
local killBefore = ClassCoachCharDB.kill
ClassCoachCharDB.kill = { n = 5, avg = 12 }   -- your enemies usually die in 12 seconds
tick(ns)   -- the game refreshes between two fights: the coach reads your full mana then
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
for _ = 1, 6 do cast(5019); M.advance(1.5) end
f = tick(ns)
check("nine seconds of wand on a 12-second enemy: the coach still wants your damage over time", f.name.text == "Bane of Agony", f.name.text)
ClassCoachCharDB.kill = killBefore
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
target(nil)
SlashCmdList.CLASSCOACH("check")
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
check("no tick error", ns.C.lastError == nil, ns.C.lastError)

-- Forever's guides: from level 20 the Succubus or Incubus is the leveling demon
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.P.target = nil; M.fire("PLAYER_TARGET_CHANGED")
M.P.pet = nil
M.P.spells[712] = { name = "Summon Succubus", cost = 100 }; M.P.book[#M.P.book + 1] = 712
M.P.knownIds = M.P.knownIds or {}; M.P.knownIds[712] = true
M.P.level = 20; M.fire("PLAYER_LEVEL_UP", 20); M.fire("SPELLS_CHANGED"); M.advance(3)
local f20 = tick(ns)
local shown
for _, slot in ipairs(f20.missing) do if rawget(slot, "spell") == "Summon Succubus" then shown = true end end
check("level 20: no demon is fixed by the Succubus", missing(ns):find("No demon") ~= nil and shown == true, missing(ns))

-- What the trainer and the class quest still owe you
local function learned(level, names, mana, pet)
  local spells, book = {}, {}
  for i, name in ipairs(names) do spells[i], book[i] = { name = name, cost = name == "Life Tap" and 0 or 20 }, i end
  M.player({ class = "WARLOCK", className = "Warlock", level = level, mana = mana, maxMana = 300, spells = spells, book = book, pet = pet })
  M.fire("PLAYER_LEVEL_UP", level); M.fire("SPELLS_CHANGED"); M.advance(3)
  ns.Panel.msgUntil = nil
  return tick(ns)
end
f = learned(4, { "Shadow Bolt", "Immolate", "Demon Skin", "Summon Imp", "Shoot" }, 300)
check("trainer reminder for an unlearned spell", journey(ns):find("Not trained: Corruption") ~= nil, journey(ns))
check("and it is not suggested", not nextText(f):find("Corruption"), nextText(f))
for level = 1, 9 do
  learned(level, { "Shadow Bolt", "Immolate", "Demon Skin" }, 300)
  check(level .. " without the Imp: points at its quest, not at a missing demon", journey(ns):find("No Imp yet") ~= nil and not missing(ns):find("No demon"),
    journey(ns) .. " / " .. missing(ns))
end
f = learned(12, { "Shadow Bolt", "Immolate", "Corruption", "Life Tap", "Bane of Agony", "Drain Soul", "Demon Skin", "Summon Imp", "Summon Voidwalker" }, 60, {})
check("low mana out of combat: Life Tap icon and hint", missing(ns):find("Mana 20%%") ~= nil and f.missing[2].spell == "Life Tap"
  and f.missing[2].badgeText.text == "20" and f.missing[2].hint:find("Life Tap") ~= nil, missing(ns) .. " / " .. tostring(f.missing[2].spell))
check("no errors at the end", errors() == 0 and ns.C.lastError == nil, tostring(ns.C.lastError))

---------------------------------------------------------------------------
-- The guide itself: the round of each spec, and which demon, curse, Bane and stone when
---------------------------------------------------------------------------
local enemyNo = 100
-- Logs in with every trainer spell of the level. o: talents = { [name] = points } (those that are
-- spells are learned too), pet, group, shards, wand = false, mana (share), without = { [spell] = true }
local function play(spec, level, o)
  o = o or {}
  ClassCoachDB, ClassCoachCharDB = nil, { specChoice = spec }
  M.player({ class = "WARLOCK", className = "Warlock", level = level, spells = {}, book = {} })
  ns = load()
  local tree, spells, book, id = {}, {}, {}, {}
  for name, rank in pairs(o.talents or { ["Suppression"] = 0 }) do tree[#tree + 1] = { name = name, max = 5, rank = rank } end
  for key, spell in pairs(ns.C.profile.spells) do
    local data = ns.SpellData.WARLOCK[key]
    local has = key == "Shoot" or data and (data.talent and o.talents and o.talents[key] or not data.talent and level >= data.level)
    if has and not (o.without and o.without[key]) then
      id[key] = spell.ids[1]
      spells[id[key]] = { name = key, cost = (key == "Life Tap" or key == "Shoot" or key == "Demonic Sacrifice" or key == "Amplify Curse") and 0 or 20 }
      book[#book + 1] = id[key]
    end
  end
  M.player({ class = "WARLOCK", className = "Warlock", level = level, mana = 1000 * (o.mana or 1), maxMana = 1000, spells = spells, book = book,
    equipped = o.wand ~= false and { [18] = 11287 } or {}, pet = o.pet and { family = o.pet } or nil })
  M.P.tree, M.P.group, M.P.items[6265] = tree, o.group, o.shards or 3
  M.P.buffs = { ["Demon Skin"] = level < 20 or nil, ["Demon Armor"] = level >= 20 or nil }
  M.fire("PLAYER_LEVEL_UP", level); M.fire("SPELLS_CHANGED"); M.fire("PLAYER_TALENT_UPDATE"); M.fire("PLAYER_EQUIPMENT_CHANGED"); M.advance(4)
  tick(ns)
  return id
end
local function enemy(more)
  enemyNo = enemyNo + 1
  local t = { name = "Boar", level = M.P.level, hostile = true, guid = "Creature-" .. enemyNo }
  for k, v in pairs(more or {}) do t[k] = v end
  target(t); M.advance(1)
  return tick(ns)
end
local function begin() M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED") end
local function stop() M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5) end
local COOLDOWN = { ["Conflagrate"] = 10, ["Shadowburn"] = 15, ["Bane of Doom"] = 60, ["Amplify Curse"] = 180 }
-- Presses what the ring says, `count` times, 1.5 seconds each (a channel 5): "A > B > C"
local function round(id, count)
  local said = {}
  for i = 1, count do
    local name = tick(ns).name.text
    said[i] = name
    if id[name] then
      cast(id[name])
      if COOLDOWN[name] then M.P.cooldowns[id[name]] = M.now + COOLDOWN[name] end
    end
    if i == 1 and not M.P.combat then begin() end
    M.advance((name == "Drain Life" or name == "Wrack") and 5 or 1.5)
  end
  return table.concat(said, " > ")
end
local function plays(what, spec, level, o, on, expected)
  local id = play(spec, level, o)
  enemy(on)
  local _, more = expected:gsub(" > ", "")
  local got = round(id, more + 1)
  check(what, got == expected, got)
  check(what .. ": no error", ns.C.lastError == nil and errors() == 0, tostring(ns.C.lastError))
  return id
end
local ELITE, RAID = { elite = true, fighting = true }, { elite = true, level = -1, fighting = true }
local GROUP = { group = true, pet = "Succubus" }

-- Levels 1 to 9: the same for all three
for _, spec in ipairs({ "Affliction", "Demonology", "Destruction" }) do
  plays(spec .. " 1", spec, 1, { wand = false, pet = "Imp" }, nil, "Shadow Bolt > Immolate > Shadow Bolt > Shadow Bolt")
  plays(spec .. " 5", spec, 5, { pet = "Imp" }, nil, "Corruption > Immolate > Shoot")
end
plays("Affliction 8", "Affliction", 8, { pet = "Imp" }, nil, "Bane of Agony > Corruption > Immolate > Shoot")
plays("Destruction 8", "Destruction", 8, { pet = "Imp" }, nil, "Bane of Agony > Immolate > Corruption > Shoot")

-- Affliction
plays("Affliction 20, alone", "Affliction", 20, { pet = "Succubus" }, nil, "Bane of Agony > Corruption > Immolate > Shoot")
plays("Affliction 20, an elite in a group", "Affliction", 20, GROUP, ELITE, "Curse of the Elements > Bane of Agony > Corruption > Immolate > Shoot")
plays("Affliction 20, no wand", "Affliction", 20, { wand = false }, nil, "Bane of Agony > Corruption > Immolate > Shadow Bolt")
plays("Affliction 30: Drain Life takes the place of the wand", "Affliction", 30, { pet = "Succubus" }, nil, "Bane of Agony > Corruption > Immolate > Drain Life")
local SIPHON = { ["Siphon Life"] = 1, ["Amplify Curse"] = 1 }
plays("Affliction 40, alone: Siphon Life takes the place of Immolate", "Affliction", 40, { pet = "Succubus", talents = SIPHON }, nil,
  "Bane of Agony > Corruption > Siphon Life > Drain Life")
plays("Affliction 40, an elite: everything", "Affliction", 40, { pet = "Succubus", talents = SIPHON }, { elite = true },
  "Bane of Agony > Curse of the Elements > Corruption > Siphon Life > Immolate > Drain Life")
local WRACK = { ["Siphon Life"] = 1, ["Amplify Curse"] = 1, ["Wrack"] = 1, ["Demonic Sacrifice"] = 1 }
local id = plays("Affliction 60 with Wrack, an elite in a group", "Affliction", 60, { group = true, talents = WRACK }, ELITE,
  "Curse of the Elements > Amplify Curse > Bane of Agony > Corruption > Siphon Life > Wrack > Wrack")
check("a boss: Wrack wants Bane of Agony, not Bane of Doom", (function() play("Affliction", 60, { group = true, talents = WRACK }); enemy(RAID)
  return not round(id, 6):find("Doom", 1, true) end)())
plays("Affliction 60 with a demon and Shadow Bolt, a boss", "Affliction", 60, { group = true, pet = "Succubus", talents = { ["Ruin"] = 5 } }, RAID,
  "Curse of the Elements > Bane of Doom > Corruption > Immolate > Shadow Bolt")
-- Wrack only on top of the other two, and only with mana to spare when you are alone
id = play("Affliction", 50, { pet = "Succubus", talents = WRACK }); enemy(); round(id, 3)
check("Wrack once the damage it speeds up is on", tick(ns).name.text == "Wrack", ns.Panel.frame.name.text)
enemy()
check("a new enemy: not Wrack", ns.Panel.frame.name.text == "Bane of Agony", ns.Panel.frame.name.text)
stop()

-- An instant Shadow Bolt: only when the game lights its button
id = play("Affliction", 56, { pet = "Succubus", talents = SIPHON }); enemy(); round(id, 3)
check("no Shadow Bolt by itself", tick(ns).name.text == "Drain Life", ns.Panel.frame.name.text)
M.P.lit = { [id["Shadow Bolt"]] = true }; M.advance(0.5)
check("lit up: use it at once", tick(ns).name.text == "Shadow Bolt" and ns.Panel.frame.why.text:find("at once", 1, true) ~= nil, ns.Panel.frame.name.text)
stop()

-- Out of mana. One Life Tap, then the health has to come back: never one after another, though the bar stays low.
local function taps(spec, level, o, seconds)
  o.mana = 0.06
  local spells = play(spec, level, o)
  enemy(o.group and ELITE or nil); begin()
  local at, last, closest = 0, nil, math.huge
  for _ = 1, seconds do
    M.P.mana = 60   -- it never gets better
    local name = tick(ns).name.text
    if spells[name] then cast(spells[name]) end
    if COOLDOWN[name] then M.P.cooldowns[spells[name]] = M.now + COOLDOWN[name] end
    if name == "Life Tap" then
      at = at + 1
      if last then closest = math.min(closest, M.now - last) end
      last = M.now
    end
    M.advance(1)
  end
  stop()
  return at, closest
end
for _, spec in ipairs({ "Affliction", "Demonology", "Destruction" }) do
  for _, level in ipairs({ 8, 35, 60 }) do
    local count, closest = taps(spec, level, { pet = "Imp" }, 60)
    check(("%s %d alone: Life Tap is asked for"):format(spec, level), count >= 1, count)
    check(("%s %d alone: at most one in 12 seconds"):format(spec, level), closest >= 12 and count <= 5, count .. " / " .. closest)
  end
end
local count, closest = taps("Affliction", 60, { group = true, talents = WRACK }, 60)
check("in a group: sooner, but never one after another", count >= 1 and closest >= 4, count .. " / " .. closest)
id = play("Affliction", 35, { pet = "Succubus", mana = 0.2 }); enemy(); round(id, 1)
check("low on mana: the tap", tick(ns).name.text == "Life Tap" and ns.Panel.frame.why.text:find("if your health is above half", 1, true) ~= nil, ns.Panel.frame.name.text)
cast(id["Life Tap"]); M.advance(1.5)
check("...then the drain that brings the health back", tick(ns).name.text == "Drain Life", ns.Panel.frame.name.text)
stop()

-- A Soul Shard from an enemy that is nearly dead, only when you are short of them
for have, name in pairs({ [1] = "Drain Soul", [3] = "Shoot" }) do
  id = play("Affliction", 20, { pet = "Succubus", shards = have })
  ClassCoachCharDB.kill = { v = 2, n = 5, avg = 20, recent = { 20 } }
  enemy(); round(id, 3); M.advance(12.5)
  check(("%d Soul Shards, nearly dead: %s"):format(have, name), tick(ns).name.text == name, ns.Panel.frame.name.text)
  stop()
end

-- The line under the ring and the ring say the same at half mana
for _, want in ipairs({ { "Affliction", 24, "then wand" }, { "Affliction", 40, "then Drain Life" }, { "Demonology", 40, "then wand" },
  { "Destruction", 20, "then Shadow Bolt" }, { "Destruction", 45, "then Incinerate" } }) do
  play(want[1], want[2], { pet = "Succubus", mana = 0.45, talents = want[1] == "Destruction" and want[2] == 45 and { ["Incinerate"] = 1 } or nil })
  enemy(); begin(); tick(ns)
  check(("%s %d, half mana: %s"):format(want[1], want[2], want[3]), ns.Panel.frame.status.text:find(want[3], 1, true) ~= nil, ns.Panel.frame.status.text)
  stop()
end

-- so many enemies on screen, in a fight with you
local function onScreen(howMany, level)
  M.P.plates = {}
  for i = 1, howMany do
    M.P.plates["nameplate" .. i] = { name = "Boar", level = level, hostile = true, guid = "Creature-9" .. i, fighting = true, threat = 1 }
    M.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i)
  end
end
-- Several enemies on a tank: not alone, not when they hit you
local function pack(o, threat, close)
  id = play("Affliction", 40, o)
  enemy({ fighting = true, threat = threat, inMelee = close == true }); begin()
  onScreen(3, 40)
  cast(id["Corruption"]); M.advance(6)
  local name = tick(ns).name.text
  check("the coach counts three enemies", ns.C.lastState:enemies() >= 3, ns.C.lastState:enemies())
  stop(); M.P.plates = nil
  return name
end
-- Hellfire burns you: only for who stands between them already
check("three on the tank, and you stand there: Hellfire", pack({ group = true, pet = "Succubus" }, 0, true) == "Hellfire", ns.Panel.frame.name.text)
check("...not when they hit you", pack({ group = true, pet = "Succubus" }, 3, true) ~= "Hellfire", ns.Panel.frame.name.text)
id = play("Affliction", 40, { group = true, pet = "Succubus" }); enemy({ fighting = true }); begin()
M.P.channel = { id = id["Hellfire"], name = "Hellfire", from = M.now, ends = M.now + 15 }; M.advance(1); tick(ns)
check("...while it burns: how to stop it, not \"let it finish\"", ns.Panel.frame.why.text:find("burns you too", 1, true) ~= nil, ns.Panel.frame.why.text)
M.P.channel = nil; stop()
check("three on the tank: Rain of Fire", pack({ group = true, pet = "Succubus" }, 0) == "Rain of Fire", ns.Panel.frame.name.text)
check("three on you: not that", pack({ group = true, pet = "Succubus" }, 3) ~= "Rain of Fire", ns.Panel.frame.name.text)
check("three and alone: scare one away", pack({ pet = "Succubus" }, 0) == "Fear", ns.Panel.frame.name.text)

-- Demonology: Searing Pain only with Demonic Brand, and only with a demon
plays("Demonology 24", "Demonology", 24, { pet = "Succubus" }, nil, "Bane of Agony > Corruption > Immolate > Shoot")
plays("Demonology 26 without the talent", "Demonology", 26, { pet = "Succubus" }, nil, "Bane of Agony > Corruption > Shoot")
local BRAND = { ["Demonic Brand"] = 3, ["Demonic Sacrifice"] = 1, ["Soul Link"] = 1, ["Demonic Pact"] = 0 }
plays("Demonology 28: the mark comes back every ten seconds", "Demonology", 28, { pet = "Succubus", talents = { ["Demonic Brand"] = 3 } }, nil,
  "Searing Pain > Bane of Agony > Corruption > Shoot > Shoot > Shoot > Shoot > Searing Pain")
plays("Demonology 28 without a demon", "Demonology", 28, { talents = { ["Demonic Brand"] = 3 } }, nil, "Bane of Agony > Corruption > Shoot")
plays("Demonology 35", "Demonology", 35, { pet = "Succubus", talents = BRAND }, nil, "Searing Pain > Bane of Agony > Corruption > Shoot")
plays("Demonology 35, no wand", "Demonology", 35, { pet = "Succubus", talents = BRAND, wand = false }, nil, "Searing Pain > Bane of Agony > Corruption > Drain Life")
BRAND["Demonic Pact"] = 1
plays("Demonology 60, a boss", "Demonology", 60, { group = true, pet = "Succubus", talents = BRAND }, RAID,
  "Bane of Doom > Curse of the Elements > Searing Pain > Corruption > Immolate > Shadow Bolt")

-- Destruction
plays("Destruction 12", "Destruction", 12, { pet = "Voidwalker" }, nil, "Shadow Bolt > Immolate > Bane of Agony > Shadow Bolt")
local BURN = { ["Shadowburn"] = 1, ["Conflagrate"] = 1, ["Shadow and Flame"] = 0 }
id = plays("Destruction 30: Conflagrate waits for the end of Immolate", "Destruction", 30, { pet = "Succubus", talents = BURN }, nil,
  "Shadow Bolt > Immolate > Bane of Agony > Shadow Bolt > Shadow Bolt > Shadow Bolt > Shadow Bolt > Shadow Bolt > Shadow Bolt > Conflagrate")
BURN["Shadow and Flame"], BURN["Incinerate"], BURN["Bane of Havoc"] = 5, 1, 1
plays("Destruction 45: both whenever they are ready", "Destruction", 45, { pet = "Succubus", talents = BURN }, nil,
  "Immolate > Bane of Agony > Conflagrate > Shadowburn > Incinerate > Incinerate > Incinerate > Incinerate > Incinerate > Conflagrate > Immolate")
plays("Destruction 45 without a Soul Shard: no Shadowburn", "Destruction", 45, { pet = "Succubus", shards = 0, talents = BURN }, nil,
  "Immolate > Bane of Agony > Conflagrate > Incinerate")
plays("Destruction 60, a boss", "Destruction", 60, { group = true, pet = "Succubus", talents = BURN }, RAID,
  "Bane of Doom > Curse of the Elements > Immolate > Corruption > Conflagrate > Shadowburn > Incinerate")
BURN["Amplify Curse"] = 1
plays("Destruction 60, an elite: Amplify Curse goes with Bane of Agony", "Destruction", 60, { group = true, pet = "Succubus", talents = BURN }, ELITE,
  "Curse of the Elements > Immolate > Amplify Curse > Bane of Agony > Corruption")
plays("...and not with Bane of Doom", "Destruction", 60, { group = true, pet = "Succubus", talents = BURN }, RAID, "Bane of Doom > Curse of the Elements > Immolate > Corruption")
BURN["Amplify Curse"] = nil
-- two enemies: Bane of Havoc once, and it is never overwritten by the other Bane
id = play("Destruction", 45, { group = true, pet = "Imp", talents = BURN })
enemy({ fighting = true }); begin(); cast(id["Corruption"]); M.advance(1.5)
enemy({ fighting = true }); round(id, 1)
check("two enemies: Bane of Havoc for the other one", tick(ns).name.text == "Bane of Havoc" and ns.Panel.frame.why.text:find("NOT attack", 1, true) ~= nil, ns.Panel.frame.name.text)
cast(id["Bane of Havoc"]); M.advance(1.5)
local after = round(id, 6)
check("...once, and no other Bane on top of it", not after:find("Bane", 1, true), after)
stop()

-- After the Tab the target is the enemy to leave alone: the ring sends you back
id = play("Destruction", 45, { group = true, pet = "Imp", talents = BURN })
enemy({ fighting = true }); begin(); cast(id["Corruption"]); M.advance(1.5)
enemy({ fighting = true }); cast(id["Bane of Havoc"]); M.advance(1.5)
check("on the enemy with Bane of Havoc: go back", tick(ns).name.text == "Other enemy" and ns.Panel.frame.why.text:find("go back to the first one", 1, true) ~= nil, ns.Panel.frame.why.text)
stop()

-- Two enemies and nobody to help: one is scared away, and no big hit brings it back
for _, spec in ipairs({ "Affliction", "Demonology", "Destruction" }) do
  id = play(spec, 24, { pet = "Succubus" })
  enemy(); begin(); onScreen(2, 24); M.advance(0.5)
  check(spec .. ", two at once: Fear", tick(ns).name.text == "Fear", ns.Panel.frame.name.text)
  cast(id["Fear"]); M.advance(1.5)
  check("...then what does not wake it", tick(ns).name.text == "Bane of Agony" and ns.Panel.frame.why.text:find("press Tab", 1, true) ~= nil, ns.Panel.frame.name.text)
  cast(id["Bane of Agony"]); M.advance(1.5)
  local rest = round(id, 3)
  check("...and then the other enemy", rest:find("Other enemy", 1, true) ~= nil, rest)
  check("...and no Immolate, no second Fear", not rest:find("Immolate", 1, true) and not nextText(ns.Panel.frame):find("Fear", 1, true), ns.Panel.frame.name.text)
  stop(); M.P.plates = nil
end
play("Affliction", 24, { pet = "Succubus" })
enemy({ kind = "Undead" }); begin(); onScreen(2, 24); M.advance(0.5)
check("Undead do not run", tick(ns).name.text ~= "Fear" and ns.C.lastState.target.kind == "Undead", ns.Panel.frame.name.text)
stop(); M.P.plates = nil
-- three on the tank, no Rain of Fire yet: the next enemy gets a spell too
id = play("Affliction", 16, { group = true, pet = "Voidwalker" })
enemy({ fighting = true }); begin(); onScreen(3, 16); round(id, 3)
check("three in a group: the wand's line sends you to the next one", tick(ns).name.text == "Shoot" and ns.Panel.frame.why.text:find("on the next", 1, true) ~= nil, ns.Panel.frame.why.text)
stop(); M.P.plates = nil

-- An enemy far below you leaves no Soul Shard
id = play("Affliction", 40, { pet = "Succubus", shards = 0 })
ClassCoachCharDB.kill = { v = 2, n = 5, avg = 8, recent = { 8 } }
enemy({ level = 5 }); begin(); cast(id["Corruption"]); M.advance(4.5)
check("no Drain Soul on an enemy that gives no shard", tick(ns).name.text ~= "Drain Soul", ns.Panel.frame.name.text)
stop()

-- The mana is low, and the finish still comes
BURN["Shadow and Flame"], BURN["Incinerate"] = 0, nil
id = play("Destruction", 30, { pet = "Succubus", talents = BURN })
enemy(); begin(); cast(id["Immolate"]); cast(id["Bane of Agony"]); M.advance(12); M.P.mana = 200; M.advance(0.5)
check("low mana, the fire nearly out: Conflagrate", tick(ns).name.text == "Conflagrate", ns.Panel.frame.name.text)
stop()
id = play("Destruction", 24, { pet = "Succubus", talents = BURN, without = { ["Conflagrate"] = true } })
ClassCoachCharDB.kill = { v = 2, n = 5, avg = 12, recent = { 12 } }
enemy(); begin(); cast(id["Immolate"]); cast(id["Bane of Agony"]); M.advance(9); M.P.mana = 200; M.advance(0.5)
check("low mana, nearly dead: Shadowburn", tick(ns).name.text == "Shadowburn", ns.Panel.frame.name.text)
stop()
BURN["Shadow and Flame"], BURN["Incinerate"] = 5, 1

-- It hits you: one Drain Life, then your own round again
id = play("Destruction", 30, { pet = "Succubus" })
enemy({ threat = 3 }); begin(); cast(id["Immolate"]); cast(id["Bane of Agony"]); M.advance(1.5)
local s = setmetatable({ tanking = true, inMelee = true }, { __index = ns.C.lastState })
check("Destruction, it hits you: Drain Life", ns.Engine.pick(ns.C.profile.priority, s).key == "Drain Life", ns.Engine.pick(ns.C.profile.priority, s).key)
cast(id["Drain Life"]); M.advance(5); tick(ns)
s = setmetatable({ tanking = true, inMelee = true }, { __index = ns.C.lastState })
check("...one at a time", ns.Engine.pick(ns.C.profile.priority, s).key ~= "Drain Life", ns.Engine.pick(ns.C.profile.priority, s).key)
stop()

-- A wand from the first level on, asked for in one line at a time
for _, level in ipairs({ 2, 8, 11, 12, 20 }) do
  play("Affliction", level, { wand = false }); M.P.equipped = {}; M.fire("PLAYER_EQUIPMENT_CHANGED"); M.advance(4); tick(ns)
  local list = T.journeyNow(ns)
  local soon, missingWand = list:find("Get a wand |", 1, true) ~= nil, list:find("No wand", 1, true) ~= nil
  check(("level %d without a wand: one line about it"):format(level), soon == (level < 12) and missingWand == (level >= 12), list)
end
-- On a boss the first bolt is started while the tank runs in
play("Affliction", 60, { group = true, pet = "Succubus" })
enemy({ level = -1, elite = true, threat = 0 })
check("Affliction 60, a boss: the bolt, and when to start it", ns.Panel.frame.name.text == "Shadow Bolt" and ns.Panel.frame.why.text:find("when the tank runs in", 1, true) ~= nil,
  ns.Panel.frame.name.text .. ": " .. ns.Panel.frame.why.text)
check("...the smart key waits for the fight", (ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).macrotext or ""):find("/castsequence [combat] ", 1, true) ~= nil)
stop()
-- In a group the ring names before the fight what it asks for in it
for _, want in ipairs({ { "Affliction", 40, ELITE }, { "Affliction", 60, ELITE }, { "Demonology", 30, ELITE }, { "Demonology", 60, RAID },
  { "Destruction", 14 }, { "Destruction", 24, ELITE }, { "Destruction", 60, RAID } }) do
  play(want[1], want[2], { group = true, pet = "Succubus", talents = { ["Demonic Brand"] = 3 } })
  local on = {}
  for k, v in pairs(want[3] or {}) do on[k] = v end
  on.fighting = nil
  enemy(on)
  local before, why = ns.Panel.frame.name.text, ns.Panel.frame.why.text
  begin(); tick(ns)
  check(("%s %d in a group: the same spell before and after the pull"):format(want[1], want[2]), before == ns.Panel.frame.name.text
    and why:find("let the tank hit it first", 1, true) ~= nil, before .. " / " .. ns.Panel.frame.name.text)
  stop()
end

-- Which one now
local function family(name)
  for _, f in ipairs(ns.Engine.choices(ns.C.profile, ns.C.lastState)) do if f.id == name then return f end end
end
local function demon(what, spec, level, o, on, pick, ok, why)
  play(spec, level, o)
  if on then enemy(on) end
  local f = family("demon")
  check("demon: " .. what, f.pick == pick and f.ok == ok and (not why or f.why:find(why, 1, true) ~= nil), f.pick .. " " .. tostring(f.ok) .. " " .. tostring(f.why))
end
demon("the Imp up to level 9", "Affliction", 5, { pet = "Imp" }, nil, "Summon Imp", true)
demon("the Voidwalker from 10, alone", "Affliction", 14, { pet = "Imp" }, nil, "Summon Voidwalker", false, "takes the hits")
demon("in a group the Imp", "Affliction", 14, { pet = "Voidwalker", group = true }, nil, "Summon Imp", true)
demon("Succubus or Incubus from 20", "Affliction", 24, { pet = "Imp" }, nil, "Summon Succubus", false)
demon("the quest not done yet: still the Voidwalker", "Affliction", 24, { pet = "Voidwalker", without = { ["Summon Succubus"] = true, ["Summon Incubus"] = true } }, nil,
  "Summon Voidwalker", true)
demon("the Incubus is as good", "Affliction", 24, { pet = "Incubus" }, nil, "Summon Succubus", true)
demon("a Felhunter was your own choice", "Affliction", 34, { pet = "Felhunter" }, nil, "Summon Succubus", true)
demon("an elite, alone: the Voidwalker", "Affliction", 34, { pet = "Succubus" }, { elite = true }, "Summon Voidwalker", false, "tough enemy")
demon("none, and no Soul Shard: the Imp", "Affliction", 24, { shards = 0 }, nil, "Summon Imp", false, "no Soul Shard")
demon("none, with a Soul Shard", "Affliction", 24, {}, nil, "Summon Succubus", false)
demon("the Imp is out, and no Soul Shard for another", "Affliction", 24, { pet = "Imp", shards = 0 }, nil, "Summon Imp", true)
demon("Destruction at 60 in a group: not the Imp", "Destruction", 60, { group = true }, nil, "Summon Succubus", false)
demon("Destruction in a group: the Imp", "Destruction", 34, { pet = "Succubus", group = true }, nil, "Summon Imp", true)

-- Giving up a demon: the Wrack build fights without one
demon("Wrack build: first the Imp", "Affliction", 60, { pet = "Succubus", talents = WRACK }, nil, "Summon Imp", false, "Demonic Sacrifice")
id = play("Affliction", 60, { pet = "Imp", talents = WRACK })
check("the Imp is out: give it up", missing(ns):find("Demon's power not used", 1, true) ~= nil and ns.C.lastView.missing[1].spell == "Demonic Sacrifice", missing(ns))
cast(id["Demonic Sacrifice"]); M.P.pet = nil; M.advance(2); tick(ns)
local f60 = family("demon")
check("given up: no demon is named to call", f60.pick == nil and f60.ok == true and f60.why:find("Nothing to do", 1, true) ~= nil and not missing(ns):find("emon", 1, true), f60.why .. " / " .. missing(ns))
enemy(); round(id, 6); M.advance(2); stop()
check("...and no word about fighting without one", not table.concat(ns.C.lastReport.tips, " | "):find("without your demon", 1, true), table.concat(ns.C.lastReport.tips, " | "))
play("Affliction", 60, { talents = WRACK }); M.P.buffs["Burning Shadow"] = true; M.fire("UNIT_AURA", "player"); M.advance(1); tick(ns)
check("after a login its buff tells", family("demon").pick == nil and not missing(ns):find("No demon", 1, true), missing(ns))

-- Alone, while leveling, with Icy Veins' builds without a demon: the Felhunter, which heals you
demon("Icy Veins from 41, alone", "Affliction", 45, { pet = "Imp", talents = { ["Demonic Sacrifice"] = 1 } }, nil, "Summon Felhunter", false, "health")
demon("...in a group", "Affliction", 45, { pet = "Felhunter", group = true, talents = { ["Demonic Sacrifice"] = 1 } }, nil, "Summon Imp", false)
play("Affliction", 45, { pet = "Felhunter", talents = { ["Demonic Sacrifice"] = 1 } })
check("...the Felhunter is out: give it up", ns.C.lastView.missing[1].spell == "Demonic Sacrifice", missing(ns))

local function onPrep(name)
  for _, e in ipairs(ns.Engine.bars(ns.C.profile, ns.C.lastState, { macro = function() end, book = function() end, item = function() end }).prep) do if e.label == name then return true end end
end
check("both have a button", onPrep("Summon Felhunter") and onPrep("Demonic Sacrifice"))

-- Demonic Pact: the Imp's power and another demon
BRAND["Demonic Pact"] = 0
demon("Demonology before Demonic Pact: nothing to give up", "Demonology", 35, { pet = "Succubus", talents = BRAND }, nil, "Summon Succubus", true)
BRAND["Demonic Pact"] = 1
demon("Demonology with it: first the Imp", "Demonology", 45, { pet = "Succubus", talents = BRAND }, nil, "Summon Imp", false, "Demonic Sacrifice")
demon("Demonology, no Soul Shard: keep the Imp", "Demonology", 45, { pet = "Imp", shards = 0, talents = BRAND }, nil, "Summon Imp", true)
check("...and do not give it up", not missing(ns):find("power not used", 1, true), missing(ns))
id = play("Demonology", 45, { pet = "Imp", talents = BRAND })
check("no link to a demon you give up next", not missing(ns):find("Soul Link", 1, true), missing(ns))
cast(id["Demonic Sacrifice"]); M.P.pet = nil; M.advance(2); tick(ns)
check("...then another one", family("demon").pick == "Summon Succubus" and missing(ns):find("No demon", 1, true) ~= nil, family("demon").pick)
cast(id["Summon Succubus"]); M.P.pet = { family = "Succubus" }; M.advance(2); tick(ns)
check("...and the link to it", family("demon").ok == true and missing(ns):find("No Soul Link", 1, true) ~= nil, missing(ns))
cast(id["Soul Link"]); M.advance(2); tick(ns)
check("linked: nothing left to say", missing(ns) == "", missing(ns))
cast(id["Summon Imp"]); M.P.pet = { family = "Imp" }; M.advance(2); tick(ns)
check("the Imp again: its power is lost, and the coach says so", missing(ns):find("Demon's power not used", 1, true) ~= nil, missing(ns))

play("Affliction", 24, { pet = "Succubus" })
check("armor: the better one is on", family("armor").ok == true and family("armor").pick == "Demon Armor")
M.P.buffs = { ["Demon Skin"] = true }; M.fire("UNIT_AURA", "player"); M.advance(1); tick(ns)
check("armor: the old one is not as good", missing(ns):find("Better: Demon Armor", 1, true) ~= nil, missing(ns))
check("Curse, alone at 24: spare the mana", family("curse").pick == nil and family("curse").note:find("save your mana", 1, true) ~= nil, family("curse").pick)
play("Affliction", 24, GROUP)
check("Curse, in a group", family("curse").pick == "Curse of the Elements", family("curse").pick)
play("Affliction", 44, { pet = "Succubus" })
check("Curse, alone at 44", family("curse").pick == "Curse of the Elements", family("curse").pick)
check("the stone for Shadow spells, and never missing before a pull", family("stone").pick == "Create Spellstone" and family("stone").ok == nil and not missing(ns):find("stone", 1, true))
play("Affliction", 30, { pet = "Succubus" })
check("...until 36 the other one, for what it really does", family("stone").pick == "Create Firestone" and family("stone").why:find("Fire spells", 1, true) ~= nil, family("stone").why)
play("Destruction", 60, GROUP); enemy(RAID)
check("a stone for Fire spells, and Bane of Doom for a boss", family("stone").pick == "Create Firestone" and family("bane").pick == "Bane of Doom", family("bane").pick)
enemy(ELITE)
check("an elite does not live long enough for it", family("bane").pick == "Bane of Agony", family("bane").pick)

-- The macros say the same as the pull
local function macro(name)
  for _, m in ipairs(ns.Engine.macros(ns.C.profile, ns.C.lastState)) do if m.name == name then return m.body end end
end
for _, want in ipairs({ { "Affliction", 30, nil, "Bane of Agony" }, { "Demonology", 30, BRAND, "Searing Pain" }, { "Demonology", 20, nil, "Bane of Agony" },
  { "Destruction", 30, nil, "Shadow Bolt" }, { "Destruction", 45, BURN, "Immolate" } }) do
  play(want[1], want[2], { pet = "Succubus", talents = want[3] })
  local ring = enemy().name.text
  check(("%s %d: CC Pull casts what the ring opens with"):format(want[1], want[2]), ring == want[4]
    and ns.Panel.frame.why.text:find("your pull key does both", 1, true) ~= nil and macro("CC Pull") == "#showtooltip\n/petattack [harm,nodead]\n/cast " .. want[4], ring .. " / " .. tostring(macro("CC Pull")))
end
play("Affliction", 40, { pet = "Succubus", talents = SIPHON })
check("one key for Amplify Curse and Bane of Agony", macro("CC Agony") == "#showtooltip Bane of Agony\n/cast Amplify Curse\n/cast Bane of Agony", macro("CC Agony"))
check("the cheapest rank for a Soul Shard", macro("CC Shard") == "#showtooltip Drain Soul\n/cast Drain Soul(Rank 1)", macro("CC Shard"))

-- After the fight
local function tipsOf(fight, s)
  local f = { duration = 20, castCount = {}, spentBy = {}, targets = 1, hadPet = true, endPct = 80 }
  for k, v in pairs(fight) do f[k] = v end
  f.most = f.most or f.targets
  return table.concat(ns.Engine.report(ns.C.profile, setmetatable({ casts = fight.casts or {}, spent = fight.spent or 0 }, { __index = f }), s or ns.C.lastState).tips, " | ")
end
check("a Bane cast over itself", tipsOf({ castCount = { ["Bane of Agony"] = 2, ["Drain Life"] = 1 } }):find("too soon", 1, true) ~= nil)
check("...a second one in time is fine", tipsOf({ duration = 30, castCount = { ["Bane of Agony"] = 2, ["Drain Life"] = 1 } }) == "")
check("...or after a resist", tipsOf({ castCount = { ["Bane of Agony"] = 2, ["Drain Life"] = 1 }, missedBy = { ["Bane of Agony"] = 1 } }) == "")
check("nothing between the damage over time", tipsOf({}):find("Use Drain Life", 1, true) ~= nil, tipsOf({}))
check("two enemies, no Fear", tipsOf({ targets = 2, castCount = { ["Drain Life"] = 1 } }):find("scare one away", 1, true) ~= nil)
check("too many taps", tipsOf({ castCount = { ["Life Tap"] = 3, ["Drain Life"] = 1 } }):find("Many Life Taps", 1, true) ~= nil)

-- What the ring asked for is never blamed
for spec, casts in pairs({ Destruction = { ["Shadow Bolt"] = 5, ["Immolate"] = 1 }, Demonology = { ["Rain of Fire"] = 1, ["Searing Pain"] = 1 } }) do
  play(spec, 22, { pet = "Succubus" })
  check(spec .. ": no word about the wand", not tipsOf({ castCount = casts }):find("wand", 1, true), tipsOf({ castCount = casts }))
end
play("Demonology", 35, { group = true, pet = "Succubus" })
local rainy = tipsOf({ castCount = { ["Rain of Fire"] = 2 }, casts = { { name = "Rain of Fire", count = 2, mana = 600 } }, spent = 800, endPct = 35 })
check("nor Rain of Fire for the mana it takes", not rainy:find("Most of your mana", 1, true), rainy)
play("Destruction", 45, { group = true, pet = "Imp", talents = BURN })
check("nor a Conflagrate you could not cast during it", not tipsOf({ duration = 25, castCount = { ["Rain of Fire"] = 2, ["Immolate"] = 1 } }):find("Conflagrate", 1, true))

-- The builds, in the order they are taken: the talent each guide's page names at that level
local function at(spec, build, level)
  for _, p in ipairs(ns.Profiles.list) do
    if p.class == "WARLOCK" and p.spec == spec then
      local b = p.builds[build]
      local order = b.points and ns.Engine.talentOrder(b.points) or ns.Engine.decodeBuild(b.link, "WARLOCK", ns.TalentLinks)
      return order[level - 9].name
    end
  end
end
check("Affliction levels with Warcraft Tavern: Wrack at 47", at("Affliction", 1, 37) == "Siphon Life" and at("Affliction", 1, 47) == "Wrack")
check("Icy Veins of 17 December: Demonic Sacrifice at 41, Wrack at 51", at("Affliction", 2, 41) == "Demonic Sacrifice" and at("Affliction", 2, 51) == "Wrack",
  at("Affliction", 2, 41) .. " " .. at("Affliction", 2, 51))
check("Demonology: the mark from 25, Demonic Pact at 40", at("Demonology", 1, 25) == "Demonic Brand" and at("Demonology", 1, 40) == "Demonic Pact"
  and at("Demonology", 2, 40) == "Demonic Pact", at("Demonology", 1, 25))
check("Destruction: Conflagrate at 25, Incinerate at 40", at("Destruction", 1, 25) == "Conflagrate" and at("Destruction", 1, 40) == "Incinerate"
  and at("Destruction", 2, 25) == "Conflagrate" and at("Destruction", 2, 40) == "Incinerate", at("Destruction", 2, 25))
check("no errors in the guide", errors() == 0 and ns.C.lastError == nil, tostring(ns.C.lastError))
