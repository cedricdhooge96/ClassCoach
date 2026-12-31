-- With others: the enemy that goes after you, and a report that does not talk after every pack.
local T = ...
local M, duel = T.M, T.duel
local check, tick, target = T.check, T.tick, T.target

local ns = duel.login("Blade")
local f
local function run(seconds) for _ = 1, seconds * 2 do M.advance(0.5); f = tick(ns) end return f end
local function group(...)
  M.P.party = {}
  for i, role in ipairs({ ... }) do M.P.party[i] = { class = i == 1 and "WARRIOR" or "MAGE", level = 20, role = role ~= "none" and role or nil } end
  if #M.P.party == 0 then M.P.party = nil end
  M.fire("GROUP_ROSTER_UPDATE")
end
local function leave() duel.over(); run(1); target(nil); ns.Panel.msgUntil = nil; run(2) end

-- 1. It attacks you
local LINE = "It attacks you: stop for a moment and walk to the tank."
local function says() return f.status.shown and f.status.text or "" end
group("TANK", "DAMAGER")
target(duel.enemy({ threat = 1 })); run(1); duel.pull(); run(4)
check("the tank has it: nothing", says() ~= LINE, says())
M.P.target.threat = 3; M.advance(0.5); f = tick(ns); M.advance(1); f = tick(ns)
check("a moment of it is no news", says() ~= LINE, says())
run(1.5)
check("after two seconds: stop, and walk to the tank", says() == LINE, says())
local function warnings() local n = 0; for _, id in ipairs(M.sounds) do if id == 12867 then n = n + 1 end end return n end
check("...with one sound of its own, not one a second", warnings() == 1, warnings())
M.P.party[1].dead = true; run(3)
check("the tank is dead: nobody to walk to", says() ~= LINE, says())
M.P.party[1].dead = nil; run(3)
check("...alive again", says() == LINE, says())
M.P.target.threat = 1; M.advance(0.1); f = tick(ns)
check("the tank has it back: gone at once", says() ~= LINE, says())
M.P.target.threat = 3; run(3)
target(duel.enemy({ threat = 3 })); M.advance(0.1); f = tick(ns)
check("another enemy: counted anew", says() ~= LINE, says())
run(3)
M.P.role = "HEALER"; M.advance(0.1); f = tick(ns)
check("a healer goes on healing", says() == "It attacks you: walk to the tank.", says())
M.P.role = "TANK"; M.advance(0.1); f = tick(ns)
check("the tank wants to be attacked", not says():find("attacks you", 1, true), says())
M.P.role = nil; ns.C.profile.role = "tank"; M.advance(0.1); f = tick(ns)
check("...also when the group chose no roles and he plays one", not says():find("attacks you", 1, true), says())
M.P.role = "DAMAGER"; M.advance(0.1); f = tick(ns)
check("...but not when the group has him for damage", says() == LINE, says())
M.P.role, ns.C.profile.role = nil, "damage"
M.P.target.threat = nil; run(3)
check("unknown says nothing", says() ~= LINE, says())
M.P.target.threat = 3
group("none", "none"); run(3)
check("two friends without a tank: one of them gets hit, that is all", says() ~= LINE, says())
M.P.instance = true; run(3)
check("...in a dungeon somebody is the tank", says() == LINE, says())
group("DAMAGER", "HEALER"); run(3)
check("...unless everybody has another role", says() ~= LINE, says())
M.P.instance = nil; group(); run(3)
check("alone it is what enemies do", says() ~= LINE, says())
leave()

-- 2. Why you died in a group
local function lost(threat)
  group("TANK", "HEALER"); target(duel.enemy({ threat = threat })); run(1); duel.pull(); duel.go("Cut"); run(5)
  M.P.dead = true; M.fire("PLAYER_DEAD"); duel.over(); run(1)
  local said = T.note(f)
  M.P.dead = nil; M.fire("PLAYER_UNGHOST"); leave()
  return said
end
check("it was after you", lost(3):find("You died. It attacked you, not the tank.", 1, true) ~= nil)
check("the tank had it: the coach does not know why", not lost(1):find("You died", 1, true))

-- 3. The report
ns.C.profile.tips = {}
local function fight(seconds, more)
  target(duel.enemy(more)); run(1); duel.pull(); duel.go("Cut"); run(seconds); M.P.target.dead = true; duel.over(); run(1)
  local said = T.note(f)
  M.printed = {}; SlashCmdList.CLASSCOACH("last")
  local kept = table.concat(M.printed, " ")
  leave()
  return said, kept
end
group()
check("alone: every fight", fight(8) ~= "")
group("TANK", "HEALER")
local said, kept = fight(8)
check("in a group: a pack without advice says nothing", said == "", said)
check("...but /coach last has it", kept:find("8s", 1, true) ~= nil or kept:find("9s", 1, true) ~= nil, kept)
check("a long fight with an elite does", fight(35, { elite = true }) ~= "")
check("a long one with small enemies does not", fight(35) == "")
ns.C.profile.tips = { function() return "Use Jolt more." end }
said = fight(8)
check("advice is always said", said:find("Next fight. Use Jolt more.", 1, true) ~= nil, said)

-- 4. The card "Your job"
local function first() ns.C.journey = nil; M.advance(1); f = tick(ns); local l = ns.C.lastJourney.lines[1]; return l and l.kind == "where" and l or { text = "", hint = "", why = "" } end
local char = ClassCoachCharDB
group("TANK", "HEALER")
check("a group on a quest: where to quest", first().text:find("^Quest in: ") ~= nil, first().text)
M.P.role = "DAMAGER"
check("on the way to a dungeon, with roles: your job", first().text == "Your job: damage" and first().why:find("tank hit first", 1, true) ~= nil, first().text)
M.P.raid = true; M.fire("GROUP_ROSTER_UPDATE")
check("not in a raid", first().text:find("^Quest in: ") ~= nil, first().text)
M.P.raid = nil; M.fire("GROUP_ROSTER_UPDATE"); M.P.role = nil
check("no visit was counted out there", char.dungeons.damage == nil and char.dungeons.at == nil)
M.P.instance = "party"
check("in a dungeon also without roles: what your profile is for", first().text == "Your job: damage", first().text)
check("the visit counts once", char.dungeons.damage == 1, char.dungeons.damage)
for _ = 1, 3 do M.advance(1000); first() end
check("...however long it takes", char.dungeons.damage == 1, char.dungeons.damage)
M.P.instance = nil; M.advance(600); first(); M.P.instance = "party"; first()
check("running back in is no new one", char.dungeons.damage == 1, char.dungeons.damage)
local hint = first().hint
check("the tooltip: the job and what counts for all, and no word on casts for who cannot stop one", hint:find("count to three", 1, true) ~= nil and hint:find("Need is for", 1, true) ~= nil
  and not hint:find("stop it", 1, true) and select(2, hint:gsub("\n", "")) <= 6, hint)
ns.C.profile.interrupts = { "Cut" }; ns.C.profile.group = function(s) return s:known("Cut") and "Bring your best knife." end
hint = first().hint
check("who can stop a cast reads it, and the line of his class", hint:find("stop it. The ring shows your key.", 1, true) ~= nil and hint:find("Your class: Bring your best knife.", 1, true) ~= nil, hint)
for role, job in pairs({ TANK = "tank", HEALER = "healer" }) do
  M.P.role = role
  check("the card of a " .. job, first().text == "Your job: " .. job and #first().why <= 85 and first().hint ~= hint, first().text)
end
M.P.role = nil; first()
local page = ns.Window.show("learn"); page.scripts.OnUpdate(page, 0.6)
check("the page How you fight has it too", page.jobHead.text == "In a dungeon group: damage" and page.job.words == first().hint, page.jobHead.text)
check("...each point with its name as a heading", page.job.rows[1].head.text == "Wait for the tank" and page.job.rows[1].text.text == "Let the tank hit first, and count to three.", page.job.rows[1].text.text)
for _ = 2, 5 do M.advance(4000); first() end
check("the fifth dungeon still shows it", char.dungeons.damage == 5 and first().text == "Your job: damage", char.dungeons.damage)
M.advance(4000); first()
check("after five you know it: the line is gone, the page keeps it", first().text:find("^Quest in: ") ~= nil and page.job.words:find("count to three", 1, true) ~= nil, first().text)
M.P.role = "TANK"
check("...but the first time as a tank is new", first().text == "Your job: tank", first().text)
char.putAway["job tank"] = true
check("put away, the zone has its place back, and it can come back", first().text:find("^Quest in: ") ~= nil and ns.C.lastJourney.away[1] == "job tank", first().text)
M.P.role, M.P.instance, char.putAway["job tank"] = nil, "raid", nil
check("a raid is no dungeon", first().text:find("^Quest in: ") ~= nil and char.dungeons.damage == 6, char.dungeons.damage)
M.P.instance = "party"; group(); M.advance(4000)
check("alone in a dungeon you have no job", first().text:find("^Quest in: ") ~= nil and char.dungeons.damage == 6, first().text)
ns.Window.close(); M.P.instance = nil
local damaged = { dungeons = { damage = "x", at = 5 } }
ns.Options.sanitize(ClassCoachDB, damaged)
check("a damaged count starts anew", damaged.dungeons.damage == nil and damaged.dungeons.at == 5)

check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
