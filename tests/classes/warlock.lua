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
check("Imp out: nudge to the Voidwalker", missing(ns):find("Imp is out") ~= nil, missing(ns))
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
M.P.mana = 300
M.press(b); cast(348); M.fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32); M.advance(0.1); f = tick(ns)
check("follow: resisted: the coach asks for it again, and not with the smart key", f.name.text == "Immolate" and f.key.text ~= "1"
  and f.why.text:find("resisted") ~= nil, f.name.text .. "/" .. tostring(f.key.text) .. " " .. f.why.text)
-- low mana: Life Tap is not on the key, so the coach asks for it with its own key
M.P.mana = 40; M.advance(0.5); f = tick(ns)
check("follow: low mana, the coach takes over with Life Tap and not the smart key", f.name.text == "Life Tap" and f.key.text ~= "1", f.name.text .. "/" .. tostring(f.key.text))
M.P.mana = 300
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
