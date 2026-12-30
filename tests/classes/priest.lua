-- The three Priests: what the guide in Profiles/Priest.lua promises, played on the ring. Each fight below is
-- played by somebody who presses what the ring says, with real cooldowns and cast times.
local T = ...
local M = T.M
M.readable.mana = true
local check, load, tick, cast, target, missing, errors, nextText, look = T.check, T.load, T.tick, T.cast, T.target, T.missing, T.errors, T.nextText, T.duel.look

local DATA = {}
assert(loadfile("ClassCoach/Data/Spells.lua"))("ClassCoach", DATA)
local PRIEST = DATA.SpellData.PRIEST
-- the price in % of your mana, about right at every level; what is not here costs 5
local COST = { ["Shoot"] = 0, ["Inner Focus"] = 0, ["Power Word: Shield"] = 8, ["Devouring Plague"] = 18, ["Penance"] = 8, ["Smite"] = 5, ["Greater Heal"] = 12, ["Flash Heal"] = 10 }
local SECONDS = { ["Smite"] = 2, ["Mind Blast"] = 1.5, ["Holy Fire"] = 3.5, ["Penance"] = 2, ["Mind Flay"] = 3, ["Starshards"] = 6 }
local TALENTS = { Discipline = { ["Inner Focus"] = 25, ["Penance"] = 38 }, Holy = { ["Holy Nova"] = 38, ["Prayer of Mending"] = 58, ["Inner Focus"] = 60 },
  Shadow = { ["Mind Flay"] = 20, ["Vampiric Embrace"] = 25, ["Shadowform"] = 40, ["Silence"] = 58 } }

local ns, ID
-- o: race, wand = false, kill (seconds a fight usually takes), group, buffs, tree
local function login(spec, level, o)
  o = o or {}
  local spells, book, forms = { [5019] = { name = "Shoot", cost = 0, range = 30 } }, { 5019 }, {}
  ID = { Shoot = 5019 }
  for name, sp in pairs(PRIEST) do
    local at = sp.talent and (TALENTS[spec][name] or 99) or sp.level
    if at <= level and sp.taughtBy ~= "book" and (not sp.races or sp.races[1] == o.race) then
      ID[name] = sp.ids[1]
      spells[ID[name]] = { name = name, cost = (COST[name] or 5) * 10, range = 30 }
      book[#book + 1] = ID[name]
    end
  end
  table.sort(book)
  M.P.combat, M.P.target, M.P.group, M.P.tree = false, nil, nil, nil
  M.player({ class = "PRIEST", className = "Priest", level = level, mana = 1000, maxMana = 1000, spells = spells, book = book,
    equipped = o.wand == false and {} or { [18] = 5240 } })
  if ID["Shadowform"] then forms[1] = { id = ID["Shadowform"] } end
  M.forms(forms)
  ClassCoachDB, ClassCoachCharDB = nil, { specChoice = spec, kill = o.kill and { avg = o.kill, n = 9, v = 2, recent = { o.kill } } or nil }
  ns = load()
  M.P.buffs = o.buffs or { ["Power Word: Fortitude"] = true, ["Inner Fire"] = true, ["Divine Spirit"] = true, ["Well Fed"] = true }
  M.P.group, M.P.tree = o.group, o.tree
  M.fire("PLAYER_TALENT_UPDATE"); M.fire("GROUP_ROSTER_UPDATE"); M.fire("UNIT_AURA", "player")
  M.advance(3); look(ns)
end
local serial = 0
local function enemy(more)
  serial = serial + 1
  local t = { name = "Boar", level = 20, hostile = true, guid = "Creature-" .. serial }
  for k, v in pairs(more or {}) do t[k] = v end
  target(t)
  return t
end
local function ring() return tick(ns).name.text end
local function why() return tick(ns).why.text end
local function begin() M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED") end
local function done() M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); target(nil); M.P.mana = 1000; M.advance(20) end

local AFTER_PULL = { ["Power Word: Shield"] = true, ["Shadowform"] = true, ["Fade"] = true }
local function press(name)
  local id = ID[name]
  M.advance(SECONDS[name] or 0)
  cast(id)
  if name == "Shadowform" then M.shape(1) end
  local cd = PRIEST[name] and PRIEST[name].cooldown
  if cd and cd > 1.5 then M.P.cooldowns[id] = M.now + cd end
  if not AFTER_PULL[name] and not M.P.combat then begin() end
  if not SECONDS[name] then M.advance(1.5) end
  look(ns)
end
-- Plays a fight as the ring says and returns what was pressed; the wand counts once while it goes on.
local function play(seconds, more)
  enemy(more); look(ns)
  local from, line = M.now, {}
  for _ = 1, 60 do
    if M.now - from >= seconds then break end
    local name = ring()
    if not ID[name] then line[#line + 1] = name M.advance(1.5) look(ns)
    else press(name); line[#line + 1] = name end
    if #line > 1 and line[#line] == line[#line - 1] and (name == "Shoot" or name == "Melee") then line[#line] = nil end
  end
  done()
  return table.concat(line, " > ")
end
local function is(what, got, wanted) check(what, got == wanted, got) end
local function starts(what, got, wanted) check(what, got:sub(1, #wanted) == wanted, got) end
local function family(id) for _, f in ipairs(ns.Engine.choices(ns.C.profile, ns.C.lastState)) do if f.id == id then return f end end end

if os.getenv("PRIEST_PRINT") then   -- to read the rounds: PRIEST_PRINT=yes lua5.1 tests/run.lua priest tests/classes/priest.lua
  for _, spec in ipairs({ "Discipline", "Holy", "Shadow" }) do
    for _, level in ipairs({ 1, 4, 8, 12, 20, 30, 40, 50, 60 }) do
      for _, how in ipairs({ "alone", "usual 15 s", "no wand", "elite", "group" }) do
        login(spec, level, { group = how == "group", wand = how ~= "no wand" and level >= 5, kill = how == "usual 15 s" and 15 or nil })
        print_real(("%s %d %s: %s"):format(spec, level, how, play(how == "elite" and 45 or 24, { elite = how == "elite" or nil, level = level, fighting = how == "group" })))
      end
    end
  end
end

---------------------------------------------------------------------------
-- The round alone
---------------------------------------------------------------------------
local S, P, MB, W = "Power Word: Shield", "Shadow Word: Pain", "Mind Blast", "Shoot"
local function line(...) return table.concat({ ... }, " > ") end

login("Discipline", 1, { wand = false })
check("Discipline is the default", (function() for _, p in ipairs(ns.Profiles.forClass("PRIEST")) do if p.default then return p.spec end end end)() == "Discipline")
starts("1: Smite", play(8), line("Smite", "Smite", "Smite"))
login("Discipline", 4, { wand = false })
starts("4: Smite, Shadow Word: Pain, Smite", play(10), line("Smite", P, "Smite"))
login("Discipline", 8)
is("8: shield, Smite, Pain, one more Smite, then the wand", play(12), line(S, "Smite", P, "Smite", W))
login("Discipline", 14)
is("10 to 19: shield, Mind Blast, Pain, wand, and no Smite", play(14), line(S, MB, P, W))
login("Discipline", 14, { wand = false })
starts("without a wand: Smite", play(12), line(S, MB, P, "Smite", "Smite"))
check("...no word about a wand key", not why():find("Finish it with your wand", 1, true))
login("Discipline", 24)
is("20 to 37: Holy Fire from far away first", play(14), line(S, "Holy Fire", P, MB, W))
M.P.mana = 500; look(ns, 3); enemy(); look(ns)
if ring() == S then press(S) end
check("Holy Fire only on full mana", ring() == MB, ring())
done()
login("Discipline", 40)
starts("38 and up: Penance in the round", play(16), line(S, "Holy Fire", P, MB, "Penance", "Smite", "Smite", W))
login("Holy", 30)
is("Holy alone plays the same", play(14), line(S, "Holy Fire", P, MB, W))
login("Shadow", 12)
is("Shadow below 20 as well: what the coach picks at 14 to 18 does not matter", play(14), line(S, MB, P, W))
login("Shadow", 24)
is("Shadow 20 to 39: one Mind Flay, then the wand", play(14), line(S, MB, P, "Mind Flay", W))
login("Shadow", 44)
starts("Shadow 40 and up", play(22), line("Shadowform", S, MB, P, "Devouring Plague", "Mind Flay"))
local round = play(26)
local _, flays = round:gsub("Mind Flay", "")
check("...three times Mind Flay, then the wand", flays == 3 and round:find("Mind Flay > Shoot", 1, true) ~= nil, round)
check("...the form is still on", not round:find("Shadowform", 1, true), round)
login("Shadow", 44, { tree = { { name = "Improved Mind Blast", max = 5, rank = 4 } } })
check("...with 4 points Mind Blast is planned every 6 seconds", ns.C.lastState:cooldown(MB) == 6, ns.C.lastState:cooldown(MB))
login("Shadow", 44, { wand = false })
check("...8 seconds without", ns.C.lastState:cooldown(MB) == 8, ns.C.lastState:cooldown(MB))
_, flays = play(30):gsub("Mind Flay", "")
check("...without a wand Mind Flay goes on", flays > 3, flays)

-- Shadow at 60 in a group: the order five sources agree on
login("Shadow", 60, { group = true, tree = {} })
M.shape(1); look(ns)
enemy({ elite = true, level = 62, fighting = true }); begin(); look(ns)
local got = {}
for _ = 1, 7 do local name = ring(); got[#got + 1] = name; press(name) end
is("60, a group", table.concat(got, " > "), line(P, "Devouring Plague", MB, "Shadow Word: Death", "Vampiric Embrace", "Mind Flay", "Mind Flay"))
enemy({ elite = true, level = 62, fighting = true, casting = false }); look(ns)
check("the next enemy: Shadow Word: Pain on it too", ring() == P, ring())
done()

---------------------------------------------------------------------------
-- Mana, the last blow, long fights, three enemies, before the talent is there
---------------------------------------------------------------------------
login("Discipline", 20)
M.P.mana = 200; look(ns, 3); enemy(); begin(); look(ns)
check("no mana: the wand", ring() == W and tick(ns).status.text:find("wand", 1, true) ~= nil, ring() .. " " .. tick(ns).status.text)
done()
login("Discipline", 20, { wand = false }); M.P.mana = 200; look(ns, 3); enemy(); begin(); look(ns)
check("no mana, no wand: your weapon", ring() == "Melee", ring())
done()

login("Discipline", 34)
check("Shadow Word: Death: never while nobody knows how long your fights take", not play(30):find("Death", 1, true))
login("Discipline", 34, { kill = 15 })
check("...the last blow when the enemy is about to die", play(18):find("Shoot > Shadow Word: Death", 1, true) ~= nil)
check("...never on an elite", not play(20, { elite = true }):find("Death", 1, true))
login("Shadow", 60, { kill = 15 })
check("Shadow alone at 60: also only the last blow", play(30):find("Shadow Word: Death", 1, true) ~= nil)
enemy(); begin(); look(ns)
if ring() == "Shadowform" then press("Shadowform") end
for _ = 1, 5 do if ring() ~= "Shadow Word: Death" then press(ring()) end end
check("...not in the first seconds", ns.C.tracker:sinceCast("Shadow Word: Death", M.now) > 15 or ns.C.lastState.fightTime > 12, ring())
done()

login("Discipline", 34)
local long = play(40, { elite = true })
check("an elite: the shield again, Mind Blast again, Devouring Plague", select(2, long:gsub(S, "")) >= 2 and select(2, long:gsub(MB, "")) >= 2 and long:find("Devouring Plague", 1, true) ~= nil
  and long:find("Inner Focus > Mind Blast", 1, true) ~= nil, long)
local short = play(26)
check("a normal enemy: one shield, no Devouring Plague", select(2, short:gsub(S, "")) == 1 and not short:find("Plague", 1, true), short)
login("Discipline", 36, { tree = { { name = "Soul Warding", max = 1, rank = 1 } } })
check("with Soul Warding: a shield whenever it can", select(2, play(26):gsub(S, "")) == 2)
M.P.mana = 200; look(ns, 3); enemy(); look(ns)
check("...also on low mana", ring() == S, ring())
target(nil)
check("...and the plan knows it has no cooldown left", ns.C.lastState:cooldown(S) == 0, ns.C.lastState:cooldown(S))
login("Discipline", 30); M.P.mana = 200; look(ns, 3); enemy(); look(ns)
check("...without it not", ring() ~= S, ring())
target(nil)

login("Discipline", 30)
M.P.mana = 200; look(ns, 3)
begin()
for i = 1, 3 do
  enemy(); look(ns); cast(ID[P], 0); look(ns, 1.5)
  check("on low mana with " .. i .. " on you", ring() == (i == 3 and "Psychic Scream" or W), ring())
end
done()

for _, spec in ipairs({ "Discipline", "Shadow" }) do
  local at = TALENTS[spec]["Inner Focus"]
  TALENTS[spec]["Inner Focus"] = 25   -- the Shadow builds take it later or not at all
  login(spec, 30)
  TALENTS[spec]["Inner Focus"] = at
  M.P.mana = 200; look(ns, 3); enemy({ elite = true }); begin(); look(ns)
  local seen = {}
  for i = 1, 2 do seen[i] = ring(); press(seen[i]) end
  is(spec .. ": on low mana the free cast is not lost", table.concat(seen, " > "), line("Inner Focus", MB))
  done()
end

for _, spec in ipairs({ "Discipline", "Holy", "Shadow" }) do
  login(spec, 30); M.P.mana = 200; look(ns, 3); enemy(); look(ns)
  check(spec .. ": on low mana the pull is the wand", ring() == W and why():find("Little mana", 1, true) ~= nil, ring() .. " " .. why())
  target(nil)
  login(spec, 30, { wand = false }); M.P.mana = 200; look(ns, 3); enemy(); look(ns)
  check(spec .. ": ...without one Smite", ring() == "Smite", ring())
  target(nil)
end

-- The ring must not call an enemy nearly dead and long-lived in the same moments.
for _, spec in ipairs({ "Discipline", "Shadow" }) do
  login(spec, 52, { kill = 20 })
  enemy(); look(ns)
  local wrong, from
  for _ = 1, 40 do
    local name = ring()
    from = from or M.P.combat and M.now
    local part = from and (M.now - from) / 20 or 0
    if part > 0.85 and part < 1.2 and (name == P or name == "Devouring Plague") then wrong = name .. " at " .. part end
    if ID[name] then press(name) else M.advance(1.5); look(ns) end
    if part > 1.3 then break end
  end
  check(spec .. ": no new damage over time while the last blow is due", wrong == nil, wrong)
  done()
end

login("Shadow", 20)
check("Shadow Word: Pain: 18 seconds", ns.C.lastState:duration(P) == 18, ns.C.lastState:duration(P))
login("Shadow", 20, { tree = { { name = "Improved Shadow Word: Pain", max = 2, rank = 2 } } })
check("...24 with the talent, whatever language the client speaks", ns.C.lastState:duration(P) == 24, ns.C.lastState:duration(P))

login("Discipline", 12, { race = "NightElf" })
starts("a Night Elf: Starshards behind the shield", play(16), line(S, MB, P, "Starshards", W))

---------------------------------------------------------------------------
-- In a group
---------------------------------------------------------------------------
login("Discipline", 40, { group = true })
enemy(); look(ns)
check("the tank pulls", why():find("let the tank hit it first", 1, true) ~= nil, why())
target(nil); begin(); look(ns)
check("nobody targeted: look at the health bars, do not go looking for an enemy", ring() == "Watch their health" and why():find("Click the player", 1, true) ~= nil, ring() .. " " .. why())
local boar = enemy({ fighting = true }); look(ns)
press(ring())
check("an enemy targeted: the wand, mana is for the others", ring() == W and why():find("nobody needs you", 1, true) ~= nil, ring() .. " " .. why())
boar.threat = 3; look(ns)
check("it comes for you: Fade", ring() == "Fade", ring())
press("Fade")
check("...then the shield", ring() == S, ring())
press(S); boar.threat = 0; look(ns)
local friend = { name = "G", player = true, hostile = false, class = "WARRIOR", level = 40, guid = "Player-1", role = "TANK", buffs = {} }
M.advance(4); target(friend); look(ns)
check("your own shield does not count for a friend", ring() == S, ring())
press(S)
check("then Penance", ring() == "Penance", ring())
press("Penance")
check("then the normal heal for your level", ring() == "Greater Heal" and why():find("Flash Heal", 1, true) ~= nil, ring() .. " " .. why())
M.P.mana = 400; look(ns, 3)
check("less mana: Inner Focus first", ring() == "Inner Focus", ring())
press("Inner Focus")
M.advance(16); look(ns)
check("Penance is back, and after 15 seconds the shield", ring() == "Penance" or ring() == S, ring())
done()
login("Discipline", 40, { group = true, tree = { { name = "Renewed Hope", max = 5, rank = 5 } } }); begin(); friend.guid = "Player-3"; target(friend); look(ns)
check("Renewed Hope: heals bring the shield back sooner", ring() == S and why():find("sooner", 1, true) ~= nil, ring() .. " " .. why())
local function wait() return ns.C.lastState:hotLeft(S) end
press(S); press("Greater Heal")
check("...five seconds sooner with each", wait() > 4 and wait() < 8.6, wait())
press("Penance"); press("Flash Heal")
check("...so he can have the next one", ring() == S, ring() .. " " .. wait())
press(S); target(nil); enemy({ fighting = true }); press(S); local own = wait(); press("Penance")
check("Penance on an enemy is no heal: your own shield waits as before", own - wait() < 4.5, own .. " -> " .. wait())
friend.guid = "Player-4"; target(friend); look(ns)
M.P.mana = 60; look(ns, 3)
press("Inner Focus")
check("nearly no mana: the smallest heal, which has a button, and it is called cheap", ring() == "Lesser Heal" and why():find("cheap", 1, true) ~= nil, ring() .. " " .. why())
done()
login("Discipline", 16, { group = true, wand = false }); begin(); M.P.mana = 450; look(ns, 3); enemy({ fighting = true }); look(ns)
check("a healer without a wand keeps half his mana for the others", ring() == "Watch their health", ring())
done()
login("Discipline", 6, { group = true, wand = false }); begin(); target(friend); look(ns); press(S)
check("level 6: Lesser Heal, and no spell from later", ring() == "Lesser Heal" and not why():find("Flash", 1, true), ring() .. " " .. why())
done()
login("Holy", 60, { group = true }); begin(); target(friend); look(ns)
got = {}
for _ = 1, 4 do local name = ring(); got[#got + 1] = name; press(name) end
is("Holy: Prayer of Mending, shield, Renew, Greater Heal", table.concat(got, " > "), line("Prayer of Mending", S, "Renew", "Greater Heal"))
done()
login("Shadow", 44, { group = true }); M.shape(1); begin(); target(friend); look(ns)
check("Shadow helps with a shield, which leaves the form on", ring() == S, ring())
press(S)
check("...and names no heal, which would end it", ring() ~= "Greater Heal" and ring() ~= "Renew", ring())
done()

---------------------------------------------------------------------------
-- What must be on
---------------------------------------------------------------------------
login("Discipline", 34, { buffs = { ["Well Fed"] = true } })
is("three long buffs", missing(ns), "No Fortitude | No Divine Spirit | No Inner Fire")
check("...the first one and its spell", tick(ns).missing[1].spell == "Power Word: Fortitude")
login("Discipline", 34, { buffs = { ["Prayer of Fortitude"] = { from = "party1" }, ["Inner Fire"] = true, ["Prayer of Spirit"] = { from = "party1" }, ["Well Fed"] = true } })
is("the prayers of another Priest are as good", missing(ns), "")
login("Discipline", 11, { buffs = { ["Well Fed"] = true } })
is("before level 12 no Inner Fire", missing(ns), "No Fortitude")
friend.buffs = {}; target(friend); look(ns)
check("a friend without it: Fortitude", ring() == "Power Word: Fortitude", ring())
login("Discipline", 34)
friend.buffs = { ["Power Word: Fortitude"] = { left = 900 } }; target(friend); look(ns)
check("Divine Spirit is nothing for a Warrior", ring() ~= "Divine Spirit", ring())
friend.class, friend.guid = "MAGE", "Player-2"; target(friend); look(ns)
check("...and right for a Mage", ring() == "Divine Spirit", ring())
friend.buffs = { ["Prayer of Fortitude"] = { left = 900, from = "party2" }, ["Prayer of Spirit"] = { left = 900, from = "party2" } }; look(ns, 3)
check("he has both from another Priest: nothing to give", ring() ~= "Divine Spirit" and ring() ~= "Power Word: Fortitude", ring())
target(nil)
login("Discipline", 24, { race = "Troll" })
is("a Troll's own ward", missing(ns), "No race spell")
check("...is Shadowguard", tick(ns).missing[1].spell == "Shadowguard", tick(ns).missing[1].spell)
login("Discipline", 24, { race = "Scourge" })
check("an Undead's is Touch of Weakness", tick(ns).missing[1].spell == "Touch of Weakness", tostring(tick(ns).missing[1].spell))
login("Discipline", 24)
check("other races hear nothing of it", family("ward") == nil and missing(ns) == "", missing(ns))
login("Shadow", 44)
is("Shadowform is missing", missing(ns), "No Shadowform")
M.shape(1); look(ns)
is("...and is on", missing(ns), "")
login("Shadow", 39)
check("before the talent nobody asks for it", family("form") == nil and missing(ns) == "", missing(ns))
for spec, wanted in pairs({ Discipline = { [6] = "Lesser Heal", [20] = "Heal", [38] = "Penance" }, Holy = { [20] = "Heal", [40] = "Greater Heal", [58] = "Prayer of Mending" },
  Shadow = { [20] = "Heal", [44] = "Greater Heal" } }) do
  for level, key in pairs(wanted) do
    login(spec, level)
    local f = family("heal")
    check(("which heal, %s %d"):format(spec, level), f.pick == key and f.ok == nil, f.pick)
  end
end

---------------------------------------------------------------------------
-- The smart key, macros, interrupt
---------------------------------------------------------------------------
local function key() return ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, { shoot = "!Shoot" }) end
for _, spec in ipairs({ "Discipline", "Holy", "Shadow" }) do
  for _, level in ipairs({ 8, 14, 24, 34, 44, 60 }) do
    login(spec, level)
    local seq = key().sequence or ""
    check(("%s %d: the smart key reaches the wand"):format(spec, level), seq:find("!Shoot", 1, true) ~= nil, seq)
    for _, own in ipairs({ S, "Holy Fire", "Shadow Word: Death", "Fade", "Inner Focus", "Shadowform" }) do
      check(("%s %d: %s keeps its own key"):format(spec, level, own), not seq:find(own, 1, true), seq)
    end
  end
end
-- On a healer's own word ("Watch their health") the key ended after one spell and cast it for ever.
for _, spec in ipairs({ "Discipline", "Holy" }) do
  for _, level in ipairs({ 5, 14, 24, 60 }) do
    login(spec, level, { group = true })
    check(("%s %d in a group: the smart key reaches the wand"):format(spec, level), (key().sequence or ""):find("!Shoot", 1, true) ~= nil, key().sequence)
  end
end
for _, level in ipairs({ 24, 44, 60 }) do
  for _, wand in ipairs({ true, false }) do
    login("Shadow", level, { wand = wand })
    local seq = key().sequence or ""
    check(("Shadow %d, %s: Mind Flay between two Mind Blasts"):format(level, wand and "a wand" or "no wand"),
      seq:find("Mind Flay", 1, true) ~= nil and seq:find(P, 1, true) ~= nil and not seq:find("Mind Blast, Mind Blast", 1, true), seq)
  end
end
login("Discipline", 40)
local bodies = {}
for _, m in ipairs(ns.Engine.macros(ns.C.profile, ns.C.lastState)) do bodies[m.name] = m end
check("CC Heal Me never hits the enemy", bodies["CC Heal Me"].body == "#showtooltip\n/cast [@player] Penance", bodies["CC Heal Me"].body)
check("CC Shield is for you", bodies["CC Shield"].body == "#showtooltip\n/cast [@player] Power Word: Shield")
check("CC Pull stays retired", bodies["CC Pull"].keepOnly == true and bodies["CC Pull"].body == "#showtooltip\n/cast Shadow Word: Pain")
login("Shadow", 60); M.shape(1)
boar = enemy({ casting = true }); begin(); M.P.target.casts = { [1] = 20 }; look(ns)
check("Silence is the interrupt", ns.C.profile.interrupts[1] == "Silence" and #ns.C.profile.interrupts == 1)
done()

---------------------------------------------------------------------------
-- After the fight
---------------------------------------------------------------------------
local function tip(what, f, wanted)
  local full = { castCount = {}, spentBy = {}, casts = {}, duration = 12, targets = 1, most = 1, missed = 0, spent = 0, endPct = 80 }
  for k, v in pairs(f) do full[k] = v end
  local goal = ns.Engine.report(ns.C.profile, full, ns.C.lastState).goal
  check(what, wanted == nil and goal == nil or wanted ~= nil and goal ~= nil and goal:find(wanted, 1, true) ~= nil, goal)
end
local NOTREE = { { name = "Soul Warding", max = 1, rank = 0 } }
login("Discipline", 30, { tree = NOTREE })
tip("no wand used", { castCount = { [S] = 1 }, endPct = 40, duration = 20 }, "Finish enemies with your wand")
tip("...before the ring asks for it", { castCount = { [S] = 1 }, endPct = 40 }, nil)
tip("Smite all the time", { castCount = { [S] = 1, Shoot = 1, Smite = 4 }, endPct = 30 }, "Smite ×4")
tip("...two on each of two enemies is what the ring asks", { castCount = { [S] = 1, Shoot = 1, Smite = 4 }, endPct = 30, targets = 2 }, nil)
tip("Flash Heal", { castCount = { [S] = 1, Shoot = 1, ["Flash Heal"] = 2 }, endPct = 30 }, "Use Heal when")
tip("no shield", { castCount = { Shoot = 1, [MB] = 2 } }, "Shield yourself before you pull")
tip("two shields", { castCount = { Shoot = 1, [S] = 2 } }, "Two shields")
tip("a good fight", { castCount = { Shoot = 1, [S] = 1, [MB] = 1, [P] = 1 } }, nil)
login("Discipline", 40, { tree = { { name = "Soul Warding", max = 1, rank = 1 } } })
tip("two shields with Soul Warding are fine", { castCount = { Shoot = 1, [S] = 2 } }, nil)
tip("Shadow Word: Death twice", { castCount = { Shoot = 1, [S] = 1, ["Shadow Word: Death"] = 2 } }, "30% of your health")
login("Discipline", 30, { group = true })
tip("a healer who healed needs no wand", { castCount = { Heal = 5 }, endPct = 40, duration = 40 }, nil)
login("Shadow", 44, { group = true })
tip("Shadow who only helped his group", { castCount = { [S] = 2 }, endPct = 60, duration = 40 }, nil)
login("Shadow", 44)
tip("a heal ends Shadowform", { castCount = { Shoot = 1, [S] = 1, Renew = 1 } }, "ended your Shadowform")
login("Holy", 60, { group = true })
tip("Prayer of Mending", { castCount = { Shoot = 1 }, duration = 30 }, "Prayer of Mending on the tank")

-- Who presses what the ring says hears no goal against it.
for _, spec in ipairs({ "Discipline", "Holy", "Shadow" }) do
  for _, level in ipairs({ 1, 14, 24, 44 }) do
    for _, how in ipairs({ "a wand", "no wand", "an elite" }) do
      login(spec, level, { wand = how ~= "no wand" and level >= 5 })
      for _, seconds in ipairs({ 12, 30 }) do
        ns.C.lastReport = nil
        local pressed = play(seconds, { elite = how == "an elite" or nil })
        local goal = ns.C.lastReport and ns.C.lastReport.goal
        check(("%s %d, %s, %d seconds: no scolding"):format(spec, level, how, seconds), goal == nil or goal:find("Drink", 1, true) == 1, tostring(goal) .. " after " .. pressed)
      end
    end
  end
end

---------------------------------------------------------------------------
-- Builds and milestones
---------------------------------------------------------------------------
login("Discipline", 38)
local function takes(build, talent)
  local order = ns.Engine.decodeBuild(build.link, "PRIEST", ns.TalentLinks)
  for i, t in ipairs(order) do if t.name == talent then return i + 9 end end
end
local profile = ns.C.profile
for _, m in ipairs(profile.milestones) do
  -- 0.25.0 said "Penance talent" at 30 while the build it followed takes it at 38
  for name, talent in pairs({ ["Penance talent"] = "Penance", ["Soul Warding talent"] = "Soul Warding", ["Power Infusion talent"] = "Power Infusion" }) do
    if m.text == name then check("milestone " .. name .. " at the level of the build", m.level == takes(profile.builds[1], talent), m.level) end
  end
end
check("the wand build is followed first", profile.builds[1].name:lower():find("wand", 1, true) ~= nil and takes(profile.builds[1], "Spirit Tap") == 12)
for _, p in ipairs(ns.Profiles.forClass("PRIEST")) do
  if p.spec == "Shadow" then check("Shadowform at 40, right after the change", takes(p.builds[1], "Shadowform") == 40, takes(p.builds[1], "Shadowform")) end
end
check("no profile was left out or corrected", #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, " | "))
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
check("no tick error", ns.C.lastError == nil, ns.C.lastError)
