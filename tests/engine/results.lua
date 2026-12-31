-- What became of a cast: a strike that is dodged, and a totem that is destroyed. The game says
-- neither whose attack it was nor what happened to the totem. Played with duelist.lua.
local T = ...
local M = T.M
local check, target = T.check, T.target
local D = T.duel

local ns = D.login("Blade")
local function left() return ns.C.tracker:debuffLeft(ns.C.targetKey, "Gash", M.now) end
local function result(action) M.fire("UNIT_COMBAT", "target", action, "", 0, 1) end
target(D.enemy()); D.look(ns, 1); D.pull(); D.look(ns, 1); D.go("Cut"); local f = D.look(ns, 1.6)
check("Gash is next", f.name.text == "Gash", f.name.text)

-- 1. A strike of yours that misses
D.go("Gash"); M.advance(0.1); result("DODGE"); f = D.look(ns, 0.3)
check("dodged: nothing bleeds, and the ring says why it asks again", left() == 0 and f.name.text == "Gash" and f.why.text == "Gash was dodged. Cast it again.", left() .. " " .. f.why.text)
D.look(ns, 1.3)
D.go("Gash"); M.fire("PLAYER_SWING", 3, 0); result("MISS"); D.look(ns, 0.3)
check("you swung at the same moment: it was the swing that missed", left() > 11, left())
D.look(ns, 12)
D.go("Gash"); result("PARRY"); M.fire("PLAYER_SWING", 3, 0); D.look(ns, 0.3)
check("also when the swing is told after it", left() > 11, left())
D.look(ns, 12)
D.go("Gash"); M.advance(0.6); result("DODGE"); D.look(ns, 0.3)
check("half a second later: not that strike", left() > 10, left())
D.look(ns, 12)
M.P.group = true; D.go("Gash"); result("DODGE"); D.look(ns, 0.3)
check("in a group it may be anybody's attack", left() > 11, left())
M.P.group = nil; D.look(ns, 12); M.P.pet = {}
D.go("Gash"); result("DODGE"); D.look(ns, 0.3)
check("with a pet too", left() > 11, left())
M.P.pet = nil; D.look(ns, 12)
D.go("Jolt"); result("MISS"); D.look(ns, 0.3)
check("a spell is not a strike", ns.C.lastState:castsOnTarget("Jolt") == 1)
D.look(ns, 8); D.go("Jolt"); result("RESIST"); D.look(ns, 0.3)
check("a resist is news", ns.C.lastState:justMissed() ~= nil)
D.look(ns, 9)
check("nine seconds later it is not: nothing is 'cast again' for it", ns.C.lastState:justMissed() == nil)
-- 1b. A spell that is resisted, or an enemy that is immune: whose spell?
local function immune() return ns.C.lastState:immune("Burn") end
local function burn() return ns.C.tracker:debuffLeft(ns.C.targetKey, "Burn", M.now) end
local before = ns.C.tracker.fight.missed or 0
M.P.group = true
for _, what in ipairs({ "RESIST", "IMMUNE", "EVADE", "REFLECT", "DEFLECT" }) do D.go("Burn"); result(what) end
D.look(ns, 0.3)
check("in a group it is mostly somebody else's: the timer stays", burn() > 5 and not immune() and (ns.C.tracker.fight.missed or 0) == before, burn())
M.P.group = nil; M.P.pet = {}; D.look(ns, 20)
D.go("Burn"); M.advance(1); result("IMMUNE"); D.look(ns, 0.3)
check("with a pet, a second after your cast: not yours", burn() > 5, burn())
D.look(ns, 20)
D.go("Burn"); M.advance(0.2); result("IMMUNE"); D.look(ns, 0.3)
check("with a pet, at the moment of your cast: cast it again, not 'immune'", burn() == 0 and not immune(), burn())
D.go("Burn"); M.advance(0.2); result("IMMUNE"); D.look(ns, 0.3)
check("the second time it is immune", immune())
M.P.pet = nil
D.over(); D.look(ns, 0.5); ns.C.tracker.last.missed = 0; D.look(ns, 5); target(D.enemy()); D.look(ns, 1); D.pull(); D.look(ns, 1)
D.go("Burn"); M.advance(0.2); result("IMMUNE"); D.look(ns, 0.3)
check("alone, the first time is enough", immune())
D.over(); D.look(ns, 5); target(D.enemy()); D.look(ns, 1); D.pull(); D.look(ns, 1)
D.go("Gash"); result("DODGE"); D.look(ns, 0.3)
D.over(); D.look(ns, 0.5)
check("a dodge is no resisted cast in the report", ns.C.tracker.last.missed == 0, ns.C.tracker.last.missed)
target(nil); D.look(ns, 5)

-- 2. Totems in a fight
local function up() return ns.C.lastState:totemUp("earth") end
target(D.enemy()); D.look(ns, 1); D.pull(); D.look(ns, 1)
D.go("Banner"); M.fire("PLAYER_TOTEM_UPDATE", 2); D.look(ns)
check("you planted it: it stands", up() == true)
D.look(ns, 5); M.fire("PLAYER_TOTEM_UPDATE", 1); D.look(ns)
check("another totem changed: this one stands", up() == true)
M.fire("PLAYER_TOTEM_UPDATE", 2); D.look(ns)
check("it changed and you did nothing: it is gone", up() == false)
D.go("Banner"); D.look(ns, 3); M.P.spells[8143] = { name = "Tremor Totem", cost = 10 }
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 8143); M.fire("PLAYER_TOTEM_UPDATE", 2); D.look(ns)
check("a totem the coach does not know took its place: he leaves it", up() == true)
D.leave()

-- 3. Totems you planted before the coach looked: how long they stand
M.P.totems = { [2] = true }; D.look(ns, 2)
target(D.enemy()); D.look(ns, 1); D.pull(); D.look(ns, 60)
check("a totem of an unknown kind: as long as the longest of that element you know", up() == true)
D.look(ns, 70)
check("...and no longer", up() == false)
D.leave(); M.P.totems = { [2] = { from = M.now - 60, lasts = 120 } }; D.look(ns, 2); target(D.enemy()); D.look(ns, 1); D.pull(); D.look(ns, 45)
check("the game says how long it still stands", up() == true)
D.look(ns, 20)
check("...that goes before the length in the profile", up() == false)
D.leave(); M.P.totems = {}; D.look(ns, 2)
M.P.totems = { [2] = "slot" }; D.look(ns, 2)
check("a slot with a totem of no length: none stands", up() == false)
M.P.totems = {}; D.look(ns, 2)

-- 4. One cast that plants them all
local profile = ns.C.profile
profile.spells.Tonic.totem = "all"
local s = ns.C.lastState
check("the plan: after it the single totem is not asked for", s:totemUp("earth") == false and ns.Engine.chain(setmetatable({ opener = {
  { spell = "Tonic", when = function(st) return not st:totemUp("earth") end }, { spell = "Banner", when = function(st) return not st:totemUp("earth") end }, { spell = "Jolt" } } },
  { __index = profile }), setmetatable({ target = { exists = true, hostile = true, key = "x" } }, { __index = s }), 3)[2].key == "Jolt")
D.go("Tonic"); M.fire("PLAYER_TOTEM_UPDATE", 2); D.look(ns)
target(D.enemy()); D.pull(); D.look(ns, 60)
check("it is cast: they stand", up() == true)
D.look(ns, 70)
check("...as long as the totem of that element", up() == false)
D.leave()
local seen
ns.Engine.plan(setmetatable({ opener = { { spell = "Jolt", when = function(st) seen = st:sinceCast("Tonic") return true end } } }, { __index = profile }), ns.C.lastState)
check("the plan for the next pull knows when you cast it", seen < 200, seen)
profile.spells.Tonic.cdTime = nil
ns.Engine.plan(setmetatable({ opener = { { spell = "Jolt", when = function(st) seen = st:sinceCast("Tonic") return true end } } }, { __index = profile }), ns.C.lastState)
check("...also when it has no cooldown", seen < 200, seen)
profile.spells.Tonic.totem, profile.spells.Tonic.cdTime = nil, 120

check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
