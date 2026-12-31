-- Which spell is on cooldown. During the global cooldown (after every cast and every wand shot) all
-- spells look busy, and the game does not say which one really is.
local T = ...
local M = T.M
local check, target = T.check, T.target
local D = T.duel

-- 1. Seconds come from the client's data, unless the profile knows better
local ns = T.load()
check("no profile of the addon has a problem", #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, " | "))
local test = ns.RegisterProfile({ class = "PRIEST", spec = "Test", spells = {
  ["Penance"] = { cd = true, harm = true }, ["Mind Blast"] = { harm = true }, ["Power Word: Shield"] = { cdTime = 15 }, ["Smite"] = { harm = true },
  ["Made Up"] = { ids = { 1 }, cd = true } } })
check("a cooldown without seconds gets them from the data", test.spells["Penance"].cdTime == 12, test.spells["Penance"].cdTime)
check("also without the word cd", test.spells["Mind Blast"].cdTime == 8 and test.spells["Mind Blast"].cd == true)
check("the profile's own seconds win", test.spells["Power Word: Shield"].cdTime == 15 and test.spells["Power Word: Shield"].cd == true)
check("a spell without a cooldown stays one", test.spells["Smite"].cdTime == nil and test.spells["Smite"].cd == nil)
check("nobody knows the seconds: noted, the profile is kept", #ns.Profiles.problems == 1 and ns.Profiles.problems[1]:find("Made Up", 1, true) ~= nil, ns.Profiles.problems[1])
ns.Profiles.problems[1] = nil   -- or this first copy of the addon logs it below

-- 2. What the game says in its cooldown event is remembered through the global cooldown
ns = D.login("Blade")
target(D.enemy()); D.look(ns, 1); D.pull(); D.go("Jolt"); local f = D.look(ns, 1.6)
check("Cut is ready", f.name.text == "Cut", f.name.text)
-- its cooldown is longer than the profile thinks (12 seconds, not 8)
D.go("Cut"); M.P.cooldowns[D.ID.Cut] = M.now + 12; M.gcdUntil = M.now + 1.5; M.fire("SPELL_UPDATE_COOLDOWN")
D.look(ns, 1.6); D.go("Gash"); D.look(ns, 5)
local wrong = 0
for _ = 1, 5 do   -- 8 to 12 seconds after it, always inside a global cooldown
  M.gcdUntil = M.now + 1.5; M.fire("SPELL_UPDATE_COOLDOWN")
  f = D.look(ns, 1); if f.name.text == "Cut" and M.P.cooldowns[D.ID.Cut] > M.now then wrong = wrong + 1 end
end
check("a spell that is really on cooldown is not asked for", wrong == 0, wrong)
-- and the other way: a reset, seen as soon as the game can say it
M.P.cooldowns[D.ID.Cut] = nil; M.advance(2); D.go("Cut"); M.fire("SPELL_UPDATE_COOLDOWN"); M.gcdUntil = nil; D.look(ns, 1.6)
M.P.cooldowns[D.ID.Cut] = nil; f = D.look(ns, 0.1)
check("a reset is seen at once", f.name.text == "Cut", f.name.text)

-- ...while it runs, "busy" is no "not ready": a spell with a cooldown that you did not cast stays
for _, noSpell in ipairs({ false, true }) do   -- some clients do not know the game's "global cooldown" spell
  M.noGcdSpell = noSpell or nil
  M.P.cooldowns, M.gcdUntil = {}, nil; D.look(ns, 10); D.go("Cut"); D.look(ns, 1.6); D.go("Gash"); M.gcdUntil = M.now + 1.5; f = D.look(ns, 0.5)
  check("busy with the global cooldown is unknown, not 'not ready'" .. (noSpell and " (the client does not know that spell)" or ""),
    ns.API.ready(D.ID.Jolt) == nil and f.name.text == "Jolt", tostring(ns.API.ready(D.ID.Jolt)) .. " " .. f.name.text)
end
M.noGcdSpell, M.gcdUntil = nil, nil

-- 3. Outside that event the game's word about the global cooldown is not to be trusted
M.P.cooldowns[D.ID.Cut] = nil; D.go("Cut"); M.gcdUntil, M.gcdFlag = M.now + 1.5, true; f = D.look(ns, 0.5)
check("Cut was cast half a second ago: not ready, whatever the flag says", f.name.text ~= "Cut", f.name.text)
M.gcdUntil, M.gcdFlag = nil, nil
D.leave()

-- 3b. An enemy takes spells from you for a moment: a silence, a stopped cast, a stun
do
  local archer = D.login("Archer")
  target(D.enemy({ elite = true })); D.look(archer, 1); D.pull(); D.look(archer, 1)
  local function ring() return D.look(archer).name.text end
  local usual = ring()
  check("(the usual step)", usual == "Burn", usual)
  M.P.locked = { [D.ID.Burn] = true }
  check("one spell is locked: the next best", ring() == "Blast", ring())
  local later = {}
  for _, st in ipairs(archer.C.lastView.chain) do later[st.key] = true end
  check("...and it comes back in the steps after it: nobody knows how long it lasts", later.Burn == true)
  M.P.locked = {}
  for name, id in pairs(D.ID) do M.P.locked[id] = name ~= "Shoot" or nil end
  check("silenced: the wand still works", ring() == "Shoot", ring())
  M.P.locked[D.ID.Shoot], M.P.locked[D.ID.Mend] = true, nil
  check("stunned: the ring stays as it is, also when a spell that does not hit still works", ring() == usual, ring())
  M.P.locked = true
  check("...and when nothing does", ring() == usual, ring())
  M.P.locked = { [D.ID.Burn] = true }
  local ask = C_Spell.GetSpellLossOfControlCooldownInfo
  C_Spell.GetSpellLossOfControlCooldownInfo = function() end
  check("the game does not say: as before", ring() == usual, ring())
  C_Spell.GetSpellLossOfControlCooldownInfo = ask
  M.P.locked = nil
  D.leave()
  check("no errors with locked spells", archer.C.lastError == nil and T.errors() == 0, archer.C.lastError)
end
ns = D.login("Blade"); D.look(ns, 5)

-- 4. What you cast is still known after a /reload and a login: what lasts for hours is not asked for again
local function again(seconds)
  M.fire("PLAYER_LOGOUT"); M.advance(seconds)
  ns = T.frozen("tests/fixtures/duelist.lua"); D.look(ns, 1)
  return ns.C.lastState
end
D.look(ns, 5); D.go("Tonic")
local s = again(30)
check("after a /reload: your last cast, and the cooldown that still runs", math.abs(s:sinceCast("Tonic") - 32) < 1 and math.abs(s:cooldownLeft("Tonic") - 88) < 1, s:sinceCast("Tonic"))
s = again(5400)
check("after a pause of an hour and a half too", math.abs(s:sinceCast("Tonic") - 5434) < 3, s:sinceCast("Tonic"))
check("a spell never cast stays never cast", s:sinceCast("Mend") == math.huge)
s = again(3600)
check("after more than two hours it says nothing any more", s:sinceCast("Tonic") == math.huge, s:sinceCast("Tonic"))
ClassCoachCharDB.casts = { Tonic = "x", [3] = {}, Mend = time() + 1e6 }
ns = T.frozen("tests/fixtures/duelist.lua"); D.look(ns, 1)
check("a saved table that makes no sense is left alone", ns.C.lastState:sinceCast("Tonic") == math.huge and ns.C.lastState:sinceCast("Mend") == math.huge)

check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
