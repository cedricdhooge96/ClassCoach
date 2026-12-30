-- What the ring asks for, and when it must not ask: a cast or a channel under way, a pull in the
-- air, nobody to hit, and a tank who pulls. Played with a class that does not exist (duelist.lua).
local T = ...
local M = T.M
M.readable.mana = "rest"   -- this test sets your mana and looks at the advice that follows
local check, tick, target, nextText = T.check, T.tick, T.target, T.nextText

local D = T.duel
local ID, enemy, login, pull, leave, go, start, channel, look = D.ID, D.enemy, D.login, D.pull, D.leave, D.go, D.start, D.channel, D.look

local ns = login("Archer")
check("the made-up class is in use", ns.C.profile.spec == "Archer" and #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, " | "))

-- 1. Casting: the ring shows what follows the cast
target(enemy({ elite = true })); local f = look(ns, 1)
check("the pull", f.name.text == "Dart" and f.why.text == "Pull with Dart.", f.name.text)
start("Dart", 2.5); f = look(ns, 1)
check("the pull is being cast: what follows it", f.name.text == "Burn", f.name.text)
M.advance(1.5); go("Dart"); f = look(ns, 0.6)
check("it flies: not a second pull spell", f.name.text == "Burn", f.name.text)
check("the Dart in the air counts", ns.C.lastState:castsOnTarget("Dart") == 1)
f = look(ns, 3)
check("nothing came of it (three seconds): the pull again", f.name.text == "Dart" and f.why.text == "Pull with Dart.", f.name.text)
go("Dart"); pull(); f = look(ns, 0.5); go("Burn"); f = look(ns, 1.6)
check("in the fight", f.name.text == "Blast", f.name.text)
start("Blast", 2); f = look(ns, 1.7)
check("Blast is being cast: Volley is next, not Blast again", f.name.text == "Volley" and nextText(f):find("^Dart") ~= nil, f.name.text .. " / " .. nextText(f))
M.advance(0.3); go("Blast")

-- 2. Channelling: let it finish
channel("Volley", 5)
for _, at in ipairs({ 0.5, 1.5, 2, 0.8 }) do
  f = look(ns, at)
  check("channelling: the ring keeps it", f.name.text == "Volley" and f.why.text:find("let it finish", 1, true) ~= nil, f.name.text .. " " .. f.why.text)
end
check("and shows what comes after it", nextText(f):find("^Dart") ~= nil, nextText(f))
check("the button is not lit: nothing to press", ns.BarGlow.slot == nil)
f = look(ns, 0.5)
check("it is done: on with the fight", f.name.text == "Dart", f.name.text)
channel("Volley", 5); ns.C.profile.spells.Volley.channelWhy = function(st) return st.inCombat and "It burns you too: stop when you are hurt." end; f = look(ns, 0.5)
check("a channel that is not harmless has its own words", f.name.text == "Volley" and f.why.text == "It burns you too: stop when you are hurt.", f.why.text)
ns.C.profile.spells.Volley.channelWhy = nil; look(ns, 6)
M.P.channel = { id = 746, name = "First Aid", from = M.now, ends = M.now + 6 }; f = look(ns, 1)
check("a channel the coach does not know is left alone too", f.name.text == "First Aid", f.name.text)
M.P.channel = nil; leave()
M.P.channel = { id = 7620, name = "Fishing", from = M.now, ends = M.now + 20 }; f = look(ns, 1)
check("fishing is nobody's business", f.name.text == "Dart" and ns.C.lastView.planning, f.name.text)
M.P.channel = nil

-- the plan knows how long a press takes
look(ns, 20); target(enemy({ elite = true })); look(ns, 1); pull(); go("Dart"); go("Dart"); go("Burn"); go("Blast"); f = look(ns, 4.1)
check("five seconds of Volley, and Blast is back", f.name.text == "Volley" and nextText(f):find("^Blast") ~= nil and not nextText(f):find("^Blast in"), f.name.text .. " / " .. nextText(f))
leave()

-- 3. Nobody to hit
ns = login("Blade")
local a, b = enemy(), enemy()
target(a); look(ns, 1); pull(); go("Jolt"); f = look(ns, 1.6)
check("a living enemy: hit it", f.name.text == "Cut", f.name.text)
target({ name = "Friend", level = 20, hostile = false, player = true, guid = "Player-7" }); f = look(ns)
check("a friend targeted: no strike, pick an enemy", f.name.text == "Pick an enemy" and f.why.text:find("Tab", 1, true) ~= nil and nextText(f) == "", f.name.text .. " / " .. nextText(f))
target(nil); f = look(ns)
check("nobody targeted", f.name.text == "Pick an enemy" and f.status.text:find("action bars", 1, true) == nil, f.name.text .. " / " .. f.status.text)
target(b); go("Jolt"); look(ns, 1); target(a); a.dead = true; f = look(ns)
check("it is dead and another one is on you: the next enemy", f.name.text == "It is dead" and f.why.text:find("Tab", 1, true) ~= nil, f.name.text .. " " .. f.why.text)
target(b); b.dead = true; f = look(ns)
check("the last one dies: no Tab, which would pull another", f.name.text == "It is dead" and f.why.text:find("Tab", 1, true) == nil, f.why.text)
f = look(ns, 2.5)
check("the fight goes on: somebody still hits you", f.why.text:find("Tab", 1, true) ~= nil, f.why.text)
table.insert(ns.C.profile.priority, 1, { spell = "Banner", why = "A banner." }); f = look(ns)
check("nobody left to hit: nothing is planted for nothing", f.name.text == "It is dead", f.name.text)
target(nil); f = look(ns)
check("...with nobody targeted, in the middle of a fight, it is", f.name.text == "Banner", f.name.text)
table.remove(ns.C.profile.priority, 1); target(b)
M.P.mana, M.readable.mana = 100, true; f = look(ns)
check("mana back is right at any time", f.name.text == "Tonic" and nextText(f) == "", f.name.text .. " / " .. nextText(f))
M.P.mana, M.readable.mana = 2000, "rest"; leave()

-- 4. In a group the tank pulls
M.P.group = true; target(enemy({ elite = true })); f = look(ns, 1)
check("an untouched enemy in a group: wait for the tank, then this", f.name.text == "Jolt" and f.why.text:find("let the tank hit it first", 1, true) ~= nil, f.name.text .. " " .. f.why.text)
target(nil); f = look(ns)
check("and the plan before you pick one says the same", ns.C.lastView.planning and f.name.text == "Jolt" and f.why.text:find("let the tank", 1, true) ~= nil, f.why.text)
target(enemy({ elite = true })); look(ns)
M.P.actions[3], M.P.bindings.ACTIONBUTTON3 = ID.Jolt, "3"; M.fire("ACTIONBAR_SLOT_CHANGED", 3); M.advance(3); f = look(ns)
check("its button is not lit while you wait", ns.C.slots.Jolt == 3 and ns.BarGlow.slot == nil, tostring(ns.BarGlow.slot))
M.P.target.fighting = true; f = look(ns)
check("the tank has it: the fight list, though you are not in it yet", f.name.text == "Cut" and f.why.text:find("tank", 1, true) == nil, f.name.text .. " " .. f.why.text)
M.P.target.fighting, ns.C.profile.opener[2].precast = nil, true; f = look(ns)
check("a slow cast that may begin before he hits keeps its own words", f.name.text == "Jolt" and f.why.text == "Pull with Jolt." and ns.BarGlow.slot == 3, f.why.text)
ns.C.profile.opener[2].precast = nil
M.P.buffs = {}; M.fire("UNIT_AURA", "player"); M.P.target.fighting = nil; f = look(ns, 1.2)
check("a buff on yourself does not wait for the tank", f.name.text == "Guard" and f.why.text == "Guard first.", f.why.text)
M.P.buffs = { Guard = true }; M.fire("UNIT_AURA", "player")
ns.C.profile.role = "tank"; f = look(ns, 1.2)
check("a tank pulls", f.name.text == "Jolt" and f.why.text == "Pull with Jolt.", f.why.text)
ns.C.profile.role = nil

-- the smart key never pulls for you in a group either
local function key(profileNs)
  SlashCmdList.CLASSCOACH("smart"); M.advance(5); tick(profileNs); M.advance(5); tick(profileNs); M.advance(5); tick(profileNs)
  return profileNs.Smart.button:GetAttribute("cc-text")
end
local text = key(ns)
check("the key swings and casts only once you are in the fight", text:find("/startattack [combat,", 1, true) ~= nil and text:find("/castsequence [combat] ", 1, true) ~= nil, text)
check("pressed before the tank has it: nothing", (M.press(ns.Smart.button)) == "macrotext")
M.P.bindings["CLICK ClassCoachSmartButton:LeftButton"] = "7"; M.advance(3); f = look(ns)
check("so before the fight the ring shows the spell's own key", f.key.text == "3", tostring(f.key.text))
M.P.target.fighting = true; pull(); go("Jolt"); f = look(ns, 1.6)
check("in the fight the key works", select(2, M.press(ns.Smart.button)) ~= nil and f.name.text ~= "", f.name.text)
leave(); M.P.group = nil
for _ = 1, 4 do look(ns, 2.1) end
text = ns.Smart.button:GetAttribute("cc-text")
check("alone again: the key pulls again", text:find("[combat", 1, true) == nil, text)

ns = login("Archer"); M.P.group = true; M.P.pet = {}
check("nor does it send your pet in", key(ns):find("/petattack [combat,pet,", 1, true) ~= nil, ns.Smart.button:GetAttribute("cc-text"))
M.P.group, M.P.pet = nil, nil

-- 5. A healer in a group is no fighter
ns = login("Mender"); M.P.group = true
target(enemy({ elite = true })); f = look(ns, 1)
check("before the fight: his own line, not 'run in and attack'", f.name.text == "Heal" and f.why.text == "Watch the health bars.", f.name.text .. " " .. f.why.text)
pull(); go("Mend"); target({ name = "Friend", level = 20, hostile = false, player = true, guid = "Player-7" }); f = look(ns, 1.6)
check("with a friend targeted: healing, not 'pick an enemy'", f.name.text == "Heal", f.name.text)
leave()
check("his key holds nothing against an enemy, so it need not wait", not ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).waits)

-- 5b. A heal before the fight starts none: what follows it is not the list of a fight
local p = ns.C.profile
p.support, p.spells.Mend.self = { { spell = "Blast", when = function(s) return s.inCombat end, why = "In a fight." }, { spell = "Guard", why = "Before one." } }, nil
target({ name = "Friend", level = 20, hostile = false, player = true, guid = "Player-7" }); f = look(ns, 1)
check("a hurt friend, no fight", f.name.text == "Guard", f.name.text)
start("Mend", 2.5); f = look(ns, 1)
check("while you heal him: still no fight", f.name.text == "Guard" and not ns.C.lastState.inCombat, f.name.text)
M.P.cast = nil; pull(); start("Mend", 2.5); f = look(ns, 1)
check("in a fight it is one", f.name.text == "Blast", f.name.text)
M.P.cast = nil; leave(); p.support, p.spells.Mend.self = {}, true

-- 6. Dead, or on a flight path: nothing can be cast, so nothing is asked for
ns = login("Blade"); M.P.group, M.readable.health, M.P.health = nil, true, 40
f = look(ns, 1.2)
check("alive and hurt: something is asked for", f.status.text ~= "" and T.missing(ns) ~= "", f.status.text)
target(enemy()); M.P.ghost = true; f = look(ns, 1.2)
check("a ghost: only the way back", T.missing(ns) == "" and f.status.text == "You are dead: walk to your body.", T.missing(ns) .. " / " .. f.status.text)
check("and the ring steps back, also with the enemy still targeted", ns.C.lastView.planning and ns.Panel.quiet)
M.P.ghost, M.P.taxi = nil, true; f = look(ns, 1.2)
check("on a flight: quiet", T.missing(ns) == "" and f.status.text == "" and ns.Panel.quiet, T.missing(ns) .. " / " .. f.status.text)
M.P.taxi, M.readable.life = nil, false; f = look(ns, 1.2)
check("a client that does not say: asked for as before", T.missing(ns) ~= "" and not ns.C.lastView.planning, T.missing(ns))
M.readable.life, M.readable.health = nil, nil

check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
