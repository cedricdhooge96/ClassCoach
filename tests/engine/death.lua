-- After a death: why, as one thing to do differently, and how to get back.
local T = ...
local M, duel = T.M, T.duel
local check, tick, target = T.check, T.tick, T.target

local ns = duel.login("Blade")
local f
local function run(seconds) for _ = 1, seconds * 2 do M.advance(0.5); f = tick(ns) end return f end
local function up() M.P.dead, M.P.ghost = nil, nil; M.fire("PLAYER_UNGHOST"); target(nil); M.P.plates = nil; ns.Panel.msgUntil = nil; run(3) end
-- One fight that you lose. o: more fields of the enemy; seconds; cast; late: the game tells your death after the end of the fight
local function die(o, seconds, late)
  target(duel.enemy(o)); run(1); duel.pull(); duel.go("Cut"); run(seconds or 6)
  M.P.dead = true
  if late then duel.over(); M.fire("PLAYER_DEAD") else M.fire("PLAYER_DEAD"); duel.over() end
  run(1)
  return T.note(f)
end

-- 1. Why
local said = die()
check("nothing special: leave sooner", said:find("You died. Leave sooner next time: walk away while you still have a third of your health.", 1, true) ~= nil, said)
check("only that, and the rest in /coach last", select(2, said:gsub("\n", "")) <= 2 and not said:find("Next fight:", 1, true), said)
M.printed = {}; SlashCmdList.CLASSCOACH("last")
check("/coach last has it too", table.concat(M.printed, " "):find("Leave sooner", 1, true) ~= nil)
up()
said = die(nil, 6, true)
check("the game may tell the death after the end of the fight", said:find("You died.", 1, true) ~= nil, said)
up()
said = die(nil, 1)
check("a very short fight too: that is when you want to know", said:find("You died.", 1, true) ~= nil, said)
up()
target(duel.enemy()); run(1); duel.pull(); duel.go("Cut"); run(1); duel.over(); run(1)
check("...but a short fight you lived through still has no report", T.note(f) == "", T.note(f))
up()
local a, b, c = duel.enemy({ threat = 3 }), duel.enemy({ threat = 3 }), duel.enemy({ threat = 3 })
local function pack(name, more)
  target(a); run(1); duel.pull(); duel.go("Cut")
  M.P.plates = { nameplate1 = a, nameplate2 = b, nameplate3 = more }
  for i = 1, more and 3 or 2 do M.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
  run(5); M.P.dead = true; M.fire("PLAYER_DEAD"); duel.over(); run(1)
  check(name, T.note(f):find(more and "Three enemies at once. Pull one from far away" or "Two enemies at once. Pull one", 1, true) ~= nil, T.note(f))
  up()
end
pack("three enemies: one at a time", c)
pack("two")
said = die({ elite = true, level = 24 })
check("an elite goes before its level", said:find("An elite: bring a friend.", 1, true) ~= nil, said); up()
said = die({ level = 24 })
check("four levels above you", said:find("It was 4 levels above you. Pick one of your own level.", 1, true) ~= nil, said); up()
said = die({ level = -1 })
check("a skull has no level to count with", said:find("It was far above your level.", 1, true) ~= nil, said); up()

target(duel.enemy()); run(1); duel.pull(); duel.go("Cut"); run(5); M.P.dead, M.P.feign = true, true; duel.over(); run(1)
check("a Hunter who plays dead did not die", not T.note(f):find("You died", 1, true) and not (f.status.text or ""):find("Release", 1, true), T.note(f) .. " / " .. f.status.text)
M.P.feign = nil; up()
target(duel.enemy({ level = 24 })); run(1); target(nil); run(1); duel.pull(); duel.go("Cut"); run(5); M.P.dead = true; M.fire("PLAYER_DEAD"); duel.over(); run(1)
check("attacked by something you never targeted: not the level of the enemy you looked at before", T.note(f):find("Leave sooner", 1, true) ~= nil and not T.note(f):find("24", 1, true), T.note(f)); up()

local E = ns.Engine
local function cause(fight, state)
  local s = setmetatable(state or {}, { __index = ns.C.lastState })
  local lost = setmetatable(fight, { __index = ns.C.tracker.last })
  lost.died, lost.targetLevel = fight.died ~= false, 20
  return E.report(ns.C.profile, lost, s).cause or ""
end
check("half your mana", cause({ startPct = 45.6 }, { usesMana = true }) == "You started with 45% of your mana. Drink first.", cause({ startPct = 45.6 }, { usesMana = true }))
check("mana that nobody could read is not blamed, nor in a class without it", cause({}, { usesMana = true }):find("^Leave sooner") ~= nil and cause({ startPct = 10 }, { usesMana = false }):find("^Leave sooner") ~= nil)
check("a count that may be wrong says so", cause({ most = 3, unsure = true }):find("^Probably several enemies at once") ~= nil)
check("you lived: nothing", cause({ died = false }) == "")
check("not in a battleground, nor against a player", cause({}, { place = "pvp" }) == "" and cause({}, { place = "arena" }) == "" and cause({ player = true }) == "")
check("in a group others choose what is pulled", cause({ most = 5 }, { inGroup = true }) == "")

-- 2. The way back
target(duel.enemy()); M.P.dead = true; run(1.5)
check("alone: release, then walk", f.status.shown and f.status.text == "Release your spirit, then walk to your body.", f.status.text)
check("the ring shows no spell, and nothing is lit", f.name.text == "" and ns.BarGlow.slot == nil and #ns.C.lastView.chain == 0, f.name.text)
M.P.selfRes = { { name = "Reincarnation", canUse = true } }; run(1.5)
check("a Soulstone or Reincarnation: use it, do not release", f.status.text == "You can come back to life right here: click \"Reincarnation\" in the game's window.", f.status.text)
M.P.selfRes[1].canUse = false; run(1.5)
check("...not when it cannot be used", f.status.text:find("^Release") ~= nil, f.status.text)
M.P.selfRes = nil
M.P.party = { { class = "WARRIOR", level = 20 } }; M.fire("GROUP_ROSTER_UPDATE"); run(1.5)
check("nobody in the group can bring you back", f.status.text == "Release your spirit, then walk to your body.", f.status.text)
M.P.party[2] = { class = "PRIEST", level = 20 }; M.fire("GROUP_ROSTER_UPDATE"); run(1.5)
check("a Priest can: wait", f.status.text:find("^Wait a moment: somebody may bring you back%.") ~= nil, f.status.text)
M.P.ghost = true; run(1.5)
check("released: where to go, and what the Spirit Healer costs", f.status.text == "Walk to your body: it is on the map. The Spirit Healer costs 25% of the durability of all your gear, and leaves you weak for some minutes.", f.status.text)
M.P.level = 10; M.fire("PLAYER_LEVEL_UP", 10); run(1.5)
check("up to level 10 he does not leave you weak", f.status.text:find("all your gear.", 1, true) ~= nil and not f.status.text:find("weak", 1, true), f.status.text)
M.P.instance = "pvp"; run(1.5)
check("a battleground has its own way", f.status.text == "You are dead.", f.status.text)
M.P.instance = nil
-- dead while the game still calls it a fight
M.P.ghost = nil; M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); run(1)
check("the fight goes on without you: still the way back, no spell", f.status.text:find("^Wait a moment") ~= nil and #ns.C.lastView.chain == 0, f.status.text)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.P.party = nil; up()
check("alive again: the ring is back", f.name.text ~= "" and #ns.C.lastView.chain > 0, f.name.text)

check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))

-- 4. Hardcore: no way back to your body, and no promise of one
local E = ns.Engine
local function back(o) o.level, o.spells = 20, {}; o.groupHas = function() return true end; return E.wayBack(o) end
check("Hardcore: death is final, whatever else is true", back({ hardcore = true, ghost = true, selfRes = "Reincarnation" }):find("death is final", 1, true) ~= nil)
check("anywhere else, or unknown: the way back", back({ hardcore = false, ghost = true }):find("Walk to your body", 1, true) ~= nil and back({ ghost = true }):find("Walk to your body", 1, true) ~= nil)
M.P.hardcore = true; tick(ns); check("the game is asked", ns.C.lastState.hardcore == true)
M.P.hardcore = nil
