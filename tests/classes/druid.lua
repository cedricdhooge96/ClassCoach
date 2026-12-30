-- What the Druid's guide promises: the round of each spec at the levels where it changes, cat or bear, the
-- group, and every choice. The player below pays what a spell costs in Forever, so the rounds are real ones.
local T = ...
local M, check, tick, target, missing, look = T.M, T.check, T.tick, T.target, T.missing, T.duel.look
local enemy, pull, leave = T.duel.enemy, T.duel.pull, T.duel.leave
-- The game hides mana in a fight. Readable here, so that a test can set it; "hidden" further down plays without.
M.readable.mana = true

local DATA = {}
assert(loadfile(T.ROOT .. "/ClassCoach/Data/Spells.lua"))("ClassCoach", DATA)
DATA = DATA.SpellData.DRUID

local ENERGY = { Claw = 40, Rake = 35, Shred = 60, Ravage = 60, Pounce = 50, Rip = 30, ["Ferocious Bite"] = 35 }
local RAGE = { Maul = 10, Swipe = 15, ["Demoralizing Roar"] = 10, Bash = 10, Lacerate = 15, ["Primal Bite"] = 15, ["Challenging Roar"] = 15 }
local MANA = { Wrath = 20, Moonfire = 60, Starfire = 100, ["Insect Swarm"] = 60, ["Faerie Fire"] = 40, Rejuvenation = 60, Regrowth = 100, ["Healing Touch"] = 150,
  ["Bear Form"] = 150, ["Dire Bear Form"] = 150, ["Cat Form"] = 150, ["Moonkin Form"] = 100, ["Shifting Power"] = 150, ["Mark of the Wild"] = 80, Thorns = 60, Hurricane = 350 }
local FORM = { ["Bear Form"] = "bear", ["Dire Bear Form"] = "bear", ["Cat Form"] = "cat", ["Moonkin Form"] = "moonkin" }
local STRIKE = { Claw = 1, Rake = 1, Shred = 1, Ravage = 1, Pounce = 1, Rip = 0, ["Ferocious Bite"] = 0 }
local CAST = { Wrath = 2, Starfire = 3.5, Regrowth = 2, ["Healing Touch"] = 3 }
local BAR = { cat = { bar = 1, power = 3 }, bear = { bar = 3, power = 1 }, moonkin = {}, travel = {}, aquatic = {} }

local ns, ID, SHAPE
local function s() return ns.C.lastState end
local function ring() return tick(ns).name.text end
local function why() return tick(ns).why.text end
local function plan()
  local out = {}
  for _, st in ipairs(ns.C.lastView.chain) do out[#out + 1] = st.label end
  return table.concat(out, " > ")
end

-- A Druid of this level who followed that build of the profile (its number), with every spell trained.
local loaded
local function login(spec, level, build, more)
  if not loaded then
    M.player({ class = "DRUID", className = "Druid", level = 1 })
    loaded = T.load()
  end
  local profile
  for _, p in ipairs(loaded.Profiles.forClass("DRUID")) do if p.spec == spec then profile = p end end
  local b = profile.builds[build or 1]
  local order = b.points and loaded.Engine.talentOrder(b.points) or loaded.Engine.decodeBuild(b.link, "DRUID", loaded.TalentLinks)
  local rank, tree = {}, {}
  for i = 1, level - 9 do rank[order[i].name] = (rank[order[i].name] or 0) + 1 end
  for _, name in pairs(loaded.TalentLinks.iv.DRUID) do tree[#tree + 1] = { name = name, max = 5, rank = rank[name] or 0 } end
  local spells, book, forms = {}, {}, {}
  ID, SHAPE = {}, {}
  for name, spell in pairs(DATA) do
    if spell.talent and rank[name] or not spell.talent and (spell.level or 0) <= level then
      local id = spell.ids[1]
      ID[name], book[#book + 1] = id, id
      local meta = profile.spells[name] or {}
      spells[id] = { name = name, cost = MANA[name] or 0, energy = name == "Shred" and 60 - 6 * (rank["Shredding Attacks"] or 0) or ENERGY[name], rage = RAGE[name], stealth = meta.stealth, points = meta.spends, cast = CAST[name],
        range = meta.melee and 5 or (meta.harm or meta.debuff) and name ~= "Demoralizing Roar" and 30 or nil }
      if meta.isForm and BAR[meta.isForm] and not (name == "Bear Form" and level >= 40) then
        forms[#forms + 1] = { id = id, bar = BAR[meta.isForm].bar, power = BAR[meta.isForm].power }
        SHAPE[meta.isForm] = #forms
      end
    end
  end
  local player = { class = "DRUID", className = "Druid", level = level, mana = 1000, maxMana = 1000, manaToo = true, spells = spells, book = book,
    power = { [1] = 0, [3] = 100 }, equipped = { [16] = 1, [18] = 2 } }
  for k, v in pairs(more or {}) do player[k] = v end
  M.player(player)
  M.P.tree = tree
  M.P.buffs = { ["Mark of the Wild"] = { left = 3000 }, Thorns = { left = 500 }, ["Well Fed"] = true }
  M.forms(forms)
  for name in pairs(ID) do   -- the forms are numbered now
    local form = profile.spells[name] and profile.spells[name].form
    local list = type(form) == "table" and form or { form }
    for _, f in ipairs(list) do if f == "none" then list = {} end end
    if #list > 0 then spells[ID[name]].form = {}; for _, f in ipairs(list) do table.insert(spells[ID[name]].form, SHAPE[f]) end end
  end
  ClassCoachDB, ClassCoachCharDB = nil, { specChoice = spec }
  ns = T.load()
  M.advance(1); look(ns, 3)
end

-- Presses one spell, and pays for it.
local function press(name)
  local id, P = ID[name], M.P
  local sp = P.spells[id]
  T.cast(id)
  if sp.energy then P.power[3] = math.max(0, P.power[3] - sp.energy) end
  if sp.rage then P.power[1] = math.max(0, P.power[1] - sp.rage) end
  if name == "Shifting Power" then P.power[3] = math.min(100, P.power[3] + 40) end
  if name == "Enrage" then P.power[1] = math.min(100, P.power[1] + 30) end
  if STRIKE[name] then P.target.points = STRIKE[name] == 0 and 0 or math.min(5, (P.target.points or 0) + 1) end
  if name == "Prowl" then M.stealth(true, 1); M.mainBar(1)
  elseif P.stealthed and sp.energy then M.stealth(false); M.mainBar(1) end
  if FORM[name] then M.shape(SHAPE[FORM[name]]) elseif P.form and MANA[name] and name ~= "Faerie Fire" and name ~= "Shifting Power" and FORM[name] == nil
    and P.form ~= SHAPE.moonkin then M.shape(nil) end
  local cooldown = DATA[name].cooldown
  if cooldown and cooldown > 1.5 then P.cooldowns[id] = M.now + cooldown end
  if name == "Maul" then P.queued = id end
  return name == "Maul" and 0.1 or CAST[name] or sp.energy and 1 or 1.5
end
local function time(seconds)
  local P = M.P
  M.advance(seconds)
  P.power[3] = math.min(100, P.power[3] + 10 * seconds)
  if P.combat then P.power[1] = math.min(100, P.power[1] + 6 * seconds) end
  if P.queued and (P.swung or 0) + 2.5 <= M.now then P.queued, P.swung = nil, M.now end
end
-- Does what the ring says for so many seconds. The enemy reaches you after the third press.
local function play(seconds)
  local out, ends, presses = {}, M.now + seconds, 0
  while M.now < ends do
    local name = ring()
    if ID[name] then
      out[#out + 1] = name
      presses = presses + 1
      if presses == 3 and M.P.target.inMelee == false then M.P.target.inMelee = true end
      local quiet = ns.Engine.quiet(ns.C.profile, name)
      time(press(name))
      if not quiet and not M.P.combat then pull() end
    else
      if out[#out] ~= name then out[#out + 1] = name end
      if not M.P.combat then pull() end
      time(0.5)
    end
  end
  return out, table.concat(out, " > ")
end
local function count(list, name) local c = 0 for _, v in ipairs(list) do if v == name then c = c + 1 end end return c end
local function starts(what, line, expected) check(what, line:sub(1, #expected) == expected, line) end
-- More enemies on screen in this fight
local function company(howMany)
  M.P.target.threat = 3
  M.plate("nameplate1", M.P.target)
  for i = 2, 6 do M.plate("nameplate" .. i, i <= howMany and enemy({ threat = 3 }) or nil) end
end
local function alone() for i = 1, 6 do M.plate("nameplate" .. i, nil) end end
local function fresh(more) leave(); alone(); M.P.power = { [1] = 0, [3] = 100 }; M.P.mana = 1000; M.P.cooldowns = {}; M.P.queued = nil; look(ns, 60)
  M.P.buffs["Mark of the Wild"], M.P.buffs.Thorns = { left = 3000 }, { left = 500 }
  target(enemy(more)); look(ns) end
local function show(name, line) if os.getenv("DRUID_PRINT") then print_real(name .. ": " .. line) end end

---------------------------------------------------------------------------
-- Feral, level by level
---------------------------------------------------------------------------
login("Feral", 1)
check("no mistakes in the profiles", #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, " | "))
check("Feral is the default", ns.C.profile.default == true and ns.C.profile.spec == "Feral")
target(enemy()); look(ns)
local list, line = play(10); show("Feral 1", line)
starts("level 1: Wrath, there is nothing else", line, "Wrath > Wrath > Wrath")
M.P.mana = 100; look(ns, 6)
check("...low on mana: your weapon", ring() == "Melee" and why():find("Mana low", 1, true) ~= nil, ring() .. " " .. why())

login("Feral", 8)
target(enemy({ inMelee = false })); look(ns)
list, line = play(12); show("Feral 8", line)
check("level 8: Wrath first, then Moonfire once", list[1] == "Wrath" and count(list, "Moonfire") <= 2 and count(list, "Moonfire") >= 1, line)

login("Feral", 12)
check("level 12: the plan is your spells, then the bear", plan() == "Wrath > Moonfire > Bear Form", plan())
target(enemy({ inMelee = false })); look(ns)
list, line = play(20); show("Feral 12", line)
starts("level 12: two Wraths and Moonfire while it comes, then the bear with rage", line, "Wrath > Wrath > Moonfire > Bear Form > Enrage")
check("...as a bear Demoralizing Roar once, and Maul", count(list, "Demoralizing Roar") == 1 and count(list, "Maul") >= 2 and count(list, "Bear Form") == 1, line)
fresh()
check("still a bear at the next pull: walk in, a second change costs too much", s().form == "bear" and ring() == "Melee", ring())

login("Feral", 20)
target(enemy()); look(ns)
list, line = play(25); show("Feral 20", line)
starts("level 20: the cat hides and strikes from behind", line, "Cat Form > Prowl > Shred > Claw")
check("...no spells from a cat, no second change", count(list, "Wrath") == 0 and count(list, "Moonfire") == 0 and count(list, "Cat Form") == 1, line)

login("Feral", 32)
target(enemy()); look(ns)
list, line = play(30); show("Feral 32", line)
starts("level 32: Ravage from hiding, then Rake", line, "Cat Form > Prowl > Ravage > Rake")
check("...combo points are spent", count(list, "Rip") + count(list, "Ferocious Bite") >= 1, line)
local rakes = count(list, "Rake")
check("...Rake only when the last one is over", rakes <= 30 / 9 + 1, line)

login("Feral", 41)
target(enemy()); look(ns)
list, line = play(40); show("Feral 41", line)
check("level 41: Shifting Power for energy, while there is much mana", count(list, "Shifting Power") >= 2 and count(list, "Shifting Power") <= 4, line)
M.P.mana = 500; M.P.cooldowns = {}; M.P.power[3] = 0; look(ns, 6)
check("...not on half mana: after it a heal and a form would be impossible", s().manaLevel == "medium" and ring() ~= "Shifting Power", ring())
M.P.group = true; look(ns)
check("...in a group it is", ring() == "Shifting Power", ring())
M.P.group = nil
M.P.mana = 200; M.P.cooldowns = {}; M.P.power[3] = 0; look(ns, 6)
check("...not on low mana: a heal and a form have to stay possible", ring() ~= "Shifting Power" and ring() ~= "Faerie Fire", ring())
check("...the line under the ring says to stay a cat", ns.Engine.advice(ns.C.profile, s()):find("stay a cat", 1, true) ~= nil)

login("Feral", 60, 2)
target(enemy({ elite = true, level = 60 })); M.P.group = true; look(ns)
check("in a group: the form first", ring() == "Cat Form" and ns.C.lastView.next.wait ~= true, ring() .. " " .. why())
press("Cat Form"); time(1.5); look(ns)
check("...then let the tank hit it first", ring() == "Faerie Fire" and ns.C.lastView.next.wait == true, ring())
M.P.target.threat = 1; pull(); look(ns)
list, line = play(60); show("Feral 60", line)
starts("level 60: Faerie Fire, Rake, Claw", line, "Faerie Fire > Rake > Claw")
check("...it goes on bleeding", count(list, "Rip") >= 3 and count(list, "Rake") >= 5, line)
check("...Claw, not Shred: this build has no Shredding Attacks", count(list, "Shred") == 0 and count(list, "Claw") > 10, line)
for i, name in ipairs(list) do
  if name == "Rip" then
    local points = 0
    for k = i - 1, 1, -1 do if STRIKE[list[k]] == 0 then break end points = points + (STRIKE[list[k]] or 0) end
    check("...Rip only with five points", points >= 5, points .. " in " .. line)
  end
end
leave(); target(enemy({ level = 60, threat = 1 })); look(ns); pull(); press("Faerie Fire"); press("Rake"); M.P.power[3] = 60
M.P.lit = { [ID["Shred"]] = true }; M.P.cooldowns[ID["Shifting Power"]] = M.now + 5; time(1); look(ns)
check("a free strike goes to Shred", ring() == "Shred", ring())
M.P.target.threat = 3; look(ns)
check("...not when the enemy looks at you", ring() == "Claw", ring())
M.P.target.threat = 1; M.readable.power, M.readable.points = true, true
press("Rip"); M.P.lit = { [ID["Shred"]] = true, [ID["Ferocious Bite"]] = true }; M.P.target.points, M.P.power[3] = 5, 30; time(1); look(ns)
check("...nor at five points: they wait for a free bite", ring() ~= "Shred", ring())
M.P.power[3] = 45; look(ns)
check("...which needs only 40 energy", ring() == "Ferocious Bite", ring())
M.readable.power, M.readable.points = nil, nil
M.P.lit = nil

login("Feral", 60, 3)
M.P.group = true; target(enemy({ level = 60 })); look(ns); press("Cat Form"); time(1.5); M.P.target.threat = 1; pull(); look(ns)
list, line = play(30); show("Cat 60", line)
check("the cat build strikes with Shred from behind", count(list, "Shred") >= 4 and count(list, "Claw") == 0, line)
M.P.target.threat = 3; M.P.power[3], M.P.target.points = 100, 0; look(ns)
press("Ferocious Bite"); press("Rake"); time(1); look(ns)
check("...with Claw when the enemy looks at you", ring() == "Claw", ring())

-- Hidden, and the enemy still far away
for _, level in ipairs({ 24, 40 }) do
  login("Feral", level)
  target(enemy({ inMelee = false, yards = 28 })); look(ns); press("Cat Form"); time(1.5); press("Prowl"); time(1.5); look(ns)
  local first = level >= 32 and "Ravage" or "Shred"
  check("hiding, far away: walk up to it, no Faerie Fire", ring() == first and why():find("Step closer", 1, true) ~= nil, ring() .. " " .. why())
end

-- With readable energy the bite waits for 70
login("Feral", 40)
M.readable.power, M.readable.points = true, true
target(enemy({ elite = false })); look(ns); press("Cat Form"); time(1.5); pull()
ClassCoachCharDB.kill = { n = 20, avg = 14 }
press("Rake"); press("Faerie Fire"); time(6)
M.P.target.points, M.P.power[3] = 5, 50; look(ns)
check("five points, 50 energy: the bite waits", s():talent("Predatory Discipline") == 1 and ring() == "Wait", ring() .. " " .. why())
M.P.power[3] = 75; look(ns)
check("...75: bite", ring() == "Ferocious Bite", ring())
M.P.power[3] = 40; time(5); M.P.power[3] = 40; M.P.target.points = 5; look(ns)
check("...an enemy that usually is dead by now: bite at once", ring() == "Ferocious Bite" or ring() == "Rip", ring())
M.readable.power, M.readable.points = nil, nil
ClassCoachCharDB.kill = nil

-- Hidden mana, as in the game: it is counted from your own casts, and the round is the same
M.readable.mana = "rest"
login("Feral", 41)
target(enemy()); look(ns)
list, line = play(40); show("Feral 41, hidden", line)
starts("mana, energy and combo points hidden: the same round", line, "Cat Form > Prowl > Ravage > Shifting Power > Rake")
check("...Rip and Shifting Power as well", count(list, "Rip") >= 2 and count(list, "Shifting Power") >= 2, line)
M.readable.mana = true

-- The smart key must not swing at an enemy while the cat is still hiding
login("Feral", 40)
local key = ns.Engine.smartSteps(ns.C.profile, s(), {})
check("the smart key: from hiding Ravage, then Claw, and no swing that shows you", key.macrotext:find("Ravage", 1, true) ~= nil
  and key.macrotext:find("/cast [combat] Claw", 1, true) ~= nil and key.macrotext:find("/startattack [nostealth,", 1, true) ~= nil, key.macrotext)

-- ...and never empty, from the first level on
for level, strike in pairs({ [2] = "Wrath", [12] = "Maul", [20] = "Claw" }) do
  login("Feral", level)
  key = ns.Engine.smartSteps(ns.C.profile, s(), {})
  check(("Feral %d: the smart key fights with %s"):format(level, strike), (key.macrotext or ""):find("/cast [combat] " .. strike, 1, true) ~= nil, key.macrotext)
end

-- Cat or bear
login("Feral", 40)
target(enemy({ elite = true })); look(ns)
check("an elite, alone: the bear", ring() == "Dire Bear Form", ring())
target(enemy()); look(ns)
check("a normal one: the cat", ring() == "Cat Form", ring())
press("Cat Form"); time(1.5); pull(); press("Rake"); company(3); look(ns)
check("three on you: change into the bear", ring() == "Dire Bear Form", ring())
press("Dire Bear Form"); time(1.5); look(ns)
list, line = play(20); show("Feral 40, three enemies", line)
starts("...rage, then the roar and swipes", line, "Enrage > Faerie Fire > Demoralizing Roar")
check("...Swipe is the main strike", count(list, "Swipe") >= 4 and count(list, "Lacerate") == 0 and count(list, "Cat Form") == 0, line)
company(1); look(ns)
check("one left: stay a bear", s().form == "bear" and ring() ~= "Cat Form", ring())
M.P.target.casts = "cast"; M.P.target.yards = 3; M.P.cooldowns[ID["Feral Charge"]] = M.now + 10; M.P.power[1] = 30; look(ns)
check("it casts: stop it as a bear", ring() == "Bash" and ns.C.lastView.next.interrupt == true, ring())
M.P.cooldowns[ID["Feral Charge"]] = nil; M.P.target.yards = 15; look(ns)
check("...from a few steps away: Feral Charge", ring() == "Feral Charge" and ns.C.lastView.next.interrupt == true, ring())
M.P.cooldowns[ID["Feral Charge"]] = M.now + 10; M.P.target.yards = 3; look(ns)
M.shape(SHAPE.cat); look(ns)
check("...a cat does not change form for that", ring() ~= "Bash" and ring() ~= "Dire Bear Form", ring())
fresh()

-- In a group a bear by choice stays one, and leaves the enemy to the tank
login("Feral", 40)
M.P.group = true; M.shape(SHAPE.bear); target(enemy({ threat = 1 })); look(ns); pull(); M.P.power[1] = 50; look(ns)
check("a bear in a group stays one", ring() ~= "Growl" and s().form == "bear" and ring() ~= "Cat Form", ring())
login("Feral", 16)
M.P.group = true; target(enemy({ elite = true, threat = 1 })); look(ns); pull(); look(ns)
list, line = play(20); show("Feral 16, group", line)
check("...also below 20: never Growl", count(list, "Growl") == 0 and count(list, "Maul") >= 2, line)

login("Feral", 16)
M.shape(SHAPE.bear); target(enemy()); look(ns); pull(); company(3); look(ns)
list, line = play(20); show("Feral 16, three enemies", line)
check("three enemies before Lacerate: the rage goes to Swipe, not to Maul", count(list, "Swipe") >= 4 and count(list, "Maul") == 0, line)
alone(); leave()

-- Nothing to hit: Enrage must not hide the word about the target
M.shape(SHAPE.bear); target(enemy()); look(ns); pull(); M.P.cooldowns = {}; M.P.power[1] = 0; look(ns, 20)
check("a bear without rage: Enrage", ring() == "Enrage", ring())
M.P.target.dead = true; look(ns)
check("...not over a corpse", ring() == "It is dead", ring())
leave()

---------------------------------------------------------------------------
-- Feral Tank
---------------------------------------------------------------------------
login("Feral Tank", 60)
M.P.group = true; target(enemy({ elite = true, level = 62, yards = 20 })); look(ns)
check("the tank: the bear first", ring() == "Dire Bear Form" and not ns.C.lastView.next.wait, ring())
press("Dire Bear Form"); time(1.5); look(ns)
check("...Enrage before the pull", ring() == "Enrage", ring())
press("Enrage"); M.P.buffs.Enrage = { left = 10 }; M.fire("UNIT_AURA", "player"); time(1.5); look(ns)
check("...he pulls, nobody says to wait", ring() == "Faerie Fire" and not ns.C.lastView.next.wait, ring())
press("Faerie Fire"); pull(); M.P.target.yards, M.P.target.threat = 4, 3; time(1.5); look(ns)
list, line = play(60); show("Tank 60", line)
check("the bite before the roar", (line:find("Primal Bite", 1, true) or 999) < (line:find("Demoralizing Roar", 1, true) or 0), line)
check("...the bite whenever it is ready", count(list, "Primal Bite") >= 8, line)
check("...Lacerate in between, no Swipe on one enemy", count(list, "Lacerate") >= 5 and count(list, "Swipe") == 0, line)
check("...Barkskin on a tough one", count(list, "Barkskin") >= 1, line)
check("five cuts and no more", s():stacks("Lacerate") == 5, s():stacks("Lacerate"))
company(3); target(enemy({ threat = 3 })); press("Demoralizing Roar"); time(1.5); press("Faerie Fire"); M.P.cooldowns = {}; M.P.power[1] = 60; look(ns)
target(enemy({ threat = 3 })); time(1); look(ns)
check("the next enemy: the roar reached it too", plan():find("Demoralizing Roar", 1, true) == nil, plan())
alone(); target(enemy({ elite = true, threat = 3 })); look(ns)
M.P.target.threat = 1; M.P.cooldowns[ID["Growl"]] = nil; look(ns)
check("it turns to somebody else: Growl", ring() == "Growl", ring())
M.P.target.threat = 3; company(4); M.P.power[1] = 60; look(ns)
list, line = play(20); show("Tank 60, four enemies", line)
check("four enemies: Swipe, and Tab", count(list, "Swipe") >= 4, line)
alone(); leave()
M.readable.power = true
target(enemy({ level = 60 })); look(ns); pull(); press("Primal Bite"); press("Faerie Fire"); press("Demoralizing Roar"); press("Enrage"); press("Barkskin"); time(1)
M.P.power[1] = 50; look(ns)
check("rage to spare: Maul with it", ring() == "Maul", ring())
press("Maul"); look(ns)
check("...once for each swing", ring() == "Lacerate", ring())
M.readable.power = nil
leave()
login("Feral Tank", 60)
M.P.group = true; M.shape(SHAPE.bear); target(enemy({ elite = true, inMelee = false, yards = 28 })); look(ns)
press("Enrage"); pull(); M.P.power[1] = 30; look(ns)
check("Enrage started the fight, nobody hits you yet: first the pull, then Barkskin and the roar", ring() == "Faerie Fire", ring())
press("Faerie Fire"); time(1.5); look(ns)
check("...still too far for both", ring() ~= "Barkskin" and ring() ~= "Demoralizing Roar", ring())
M.P.target.inMelee, M.P.target.yards, M.P.target.threat = true, 3, 3; look(ns)
check("...now it reaches you", ring() == "Barkskin", ring())
leave()

---------------------------------------------------------------------------
-- Balance
---------------------------------------------------------------------------
login("Balance", 8)
target(enemy()); look(ns)
list, line = play(12); show("Balance 8", line)
starts("level 8: a heal on yourself, Wrath, Moonfire", line, "Rejuvenation > Wrath > Moonfire > Wrath")

login("Balance", 30)
target(enemy()); look(ns)
list, line = play(30); show("Balance 30", line)
starts("level 30: Insect Swarm and Moonfire, then Wrath", line, "Rejuvenation > Wrath > Insect Swarm > Moonfire > Wrath")
check("...each again only when it is over (14 and 15 seconds with the talent)", count(list, "Moonfire") <= 2 and count(list, "Insect Swarm") <= 3 and count(list, "Starfire") == 0, line)
M.P.lit = { [ID["Starfire"]] = true }; look(ns)
if s():debuffUp("Moonfire") and s():debuffUp("Insect Swarm") then check("...Starfire when it is free", ring() == "Starfire", ring()) end
M.P.lit = nil

login("Balance", 45, 1, { mana = 4000, maxMana = 4000 })
target(enemy()); look(ns)
list, line = play(30); show("Balance 45", line)
check("Eclipse: two Starfires after each Wrath", line:find("Moonfire > Starfire > Starfire > Wrath > Starfire", 1, true) ~= nil and count(list, "Starfire") <= 2 * count(list, "Wrath"), line)
M.P.mana = 300; look(ns, 6)
check("...low on mana: Wrath still, at half its cost", ring() == "Wrath", ring())

login("Balance", 60, 2)
check("the Moonkin before the pull", plan() == "Moonkin Form > Wrath > Insect Swarm", plan())
target(enemy()); look(ns)
list, line = play(20); show("Balance 60", line)
starts("level 60", line, "Moonkin Form > Wrath > Insect Swarm > Moonfire > Starfire > Starfire > Wrath")
fresh(); M.P.group = true; target(enemy()); look(ns)
check("in a group: wait for the tank", ns.C.lastView.next.wait == true and ring() == "Wrath", ring())
M.P.target.threat = 1; pull(); company(5); M.P.mana = 1000; time(1.5); look(ns)
check("five enemies: Barkskin, then the storm", ring() == "Barkskin", ring())
press("Barkskin"); time(1.5); look(ns)
check("...the storm before anything else", ring() == "Hurricane", ring())
company(4); look(ns); press("Insect Swarm"); press("Moonfire"); time(1.5); look(ns)
check("...four are too few at 60", ring() ~= "Hurricane", ring())
local function hint() return ns.Engine.advice(ns.C.profile, s()) or "" end
M.P.mana = 500; look(ns, 6)
check("half the mana in a group: Innervate for the healer, both get it", hint():find("give the healer Innervate. You get all", 1, true) ~= nil, hint())
alone(); leave()

login("Balance", 40)
target(enemy({ elite = true })); look(ns); pull(); M.P.mana = 100; look(ns, 6)
check("alone, no mana, a tough one: Innervate", ring() == "Innervate" and hint():find("Innervate on yourself", 1, true) ~= nil, ring() .. " " .. hint())
press("Innervate"); company(2); time(1.5); look(ns)
check("a second enemy: Nature's Grasp", ring() == "Nature's Grasp", ring())
alone(); leave()

login("Balance", 45)
target(enemy()); look(ns); pull(); M.P.mana = 100; look(ns, 6)
check("a normal enemy: the line does not name an Innervate the ring does not give", ring() ~= "Innervate" and not hint():find("Innervate", 1, true), hint())
leave()

---------------------------------------------------------------------------
-- Which spec your talents say
---------------------------------------------------------------------------
local function auto(spec, level, build)
  login(spec, level, build)
  ClassCoachCharDB.specChoice = "auto"; look(ns, 3)
  return ns.C.profile.spec
end
check("the leveling build is Feral, not the tank", auto("Feral", 30) == "Feral", ns.C.profile.spec)
check("the bear build is the tank", auto("Feral Tank", 50) == "Feral Tank", ns.C.profile.spec)
check("Balance", auto("Balance", 30) == "Balance", ns.C.profile.spec)
check("Restoration", auto("Restoration", 30) == "Restoration", ns.C.profile.spec)
check("...also the build that starts with damage, once it heals", auto("Restoration", 45, 2) == "Restoration", ns.C.profile.spec)
login("Feral", 30)
M.P.group = true; M.shape(SHAPE.bear); look(ns, 3)
check("a bear in a group is told about the tank's profile", T.journey(ns):find("Are you the tank?", 1, true) ~= nil, T.journey(ns))

---------------------------------------------------------------------------
-- Restoration
---------------------------------------------------------------------------
login("Restoration", 30)
target(enemy()); look(ns)
list, line = play(12); show("Restoration 30", line)
starts("alone he fights", line, "Rejuvenation > Wrath > Moonfire > Wrath")
leave()

login("Restoration", 45, 1, { mana = 4000, maxMana = 4000 })
target(enemy()); look(ns); pull(); company(4); look(ns)
list, line = play(12); show("Restoration 45, four enemies", line)
check("alone with four enemies: the storm", count(list, "Hurricane") >= 1, line)
alone(); leave()

login("Restoration", 45)
local warrior = { name = "F", player = true, hostile = false, class = "WARRIOR", level = 45, role = "TANK", guid = "Player-9", buffs = { ["Mark of the Wild"] = { left = 900 }, Thorns = { left = 90 } } }
local mage = { name = "G", player = true, hostile = false, class = "MAGE", level = 45, role = "DAMAGER", guid = "Player-10", buffs = { ["Mark of the Wild"] = { left = 900 } } }
M.P.group = true; target(warrior); look(ns)
check("the tank before the pull: Rejuvenation", ring() == "Rejuvenation", ring())
target(mage); look(ns)
check("...nobody else needs one yet", ns.C.lastView.planning == true, ring())
target(warrior); pull(); look(ns)
local order = {}
for i = 1, 5 do order[i] = ring(); time(press(order[i])); look(ns) end
line = table.concat(order, " > "); show("Restoration 45 heals", line)
check("a heal that lasts, Swiftmend, Regrowth", line == "Rejuvenation > Swiftmend > Regrowth > Regrowth > Regrowth", line)
check("...the first Regrowth must go on", why():find("lower rank", 1, true) ~= nil, why())
while s():hotLeft("Rejuvenation") > 1 do M.advance(0.5); look(ns) end
check("...not again before it is over", ring() ~= "Rejuvenation", ring())
M.advance(1.5); look(ns)
check("...then at once", ring() == "Rejuvenation", ring())
leave(); target(enemy()); look(ns)
check("...nor does he wait for a pull of his own", ring() == "Heal", ring())
pull(); M.P.target.threat = 1; look(ns)
check("an enemy targeted: heal, do not fight", ring() == "Heal" and why():find("Wild Growth", 1, true) ~= nil, ring() .. " " .. why())
target(nil); look(ns)
check("nobody targeted: the same", ring() == "Heal", ring())
M.P.mana = 450; look(ns, 6)
check("half the mana gone: Innervate", ring() == "Innervate", ring())
leave()
M.shape(SHAPE.bear); look(ns); target(warrior); pull(); look(ns)
check("a heal takes a bear out of his form by itself", ring() == "Rejuvenation" or ring() == "Swiftmend" or ring() == "Regrowth", ring())
leave()

login("Restoration", 60)
M.P.group = true; target(warrior); pull(); look(ns)
for i = 1, 3 do order[i] = ring(); time(press(order[i])); look(ns) end
check("at 60 Regrowth goes first", table.concat(order, " > ", 1, 3) == "Regrowth > Rejuvenation > Swiftmend", table.concat(order, " > ", 1, 3))
leave()

login("Restoration", 8)
M.P.group = true; target(warrior); pull(); look(ns); press("Rejuvenation"); time(1.5); look(ns)
check("level 8: Healing Touch is all there is besides", ring() == "Healing Touch", ring())
leave()

---------------------------------------------------------------------------
-- Which one now
---------------------------------------------------------------------------
local function family(id)
  for _, f in ipairs(ns.Engine.choices(ns.C.profile, s())) do if f.id == id then return f end end
end
login("Feral", 9)
M.P.buffs = { ["Well Fed"] = true }; M.fire("UNIT_AURA", "player"); look(ns)
check("nothing on you: both are asked for", missing(ns):find("No Mark of the Wild", 1, true) ~= nil and missing(ns):find("No Thorns", 1, true) ~= nil, missing(ns))
check("no form yet: no word about forms", family("form") == nil)
login("Feral", 12)
check("level 12: the bear", family("form").pick == "Bear Form" and family("form").why:find("until level 20", 1, true) ~= nil, family("form").why)
login("Feral", 45)
check("level 45, alone: the cat", family("form").pick == "Cat Form" and family("form").why:find("One enemy", 1, true) ~= nil)
target(enemy({ elite = true })); look(ns)
check("...an elite: the bear", family("form").pick == "Dire Bear Form")
M.P.group = true; look(ns)
check("...in a group: the cat, the tank gets hit", family("form").pick == "Cat Form" and family("form").why:find("The tank", 1, true) ~= nil)
login("Feral Tank", 45)
M.P.group = true; look(ns)
check("the tank: the bear", family("form").pick == "Dire Bear Form" and family("form").why:find("You are the tank", 1, true) ~= nil)
login("Balance", 30)
check("a caster at 30: Travel Form for the road, no form in a fight", family("form").pick == "Travel Form" and family("form").why:find("no form", 1, true) ~= nil)
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); M.advance(1); look(ns)
check("...in the fight none", family("form").pick == nil and family("form").note:find("In a fight no form", 1, true) ~= nil, family("form").pick); leave()
login("Balance", 12)
check("a caster at 12: the bear is no form to use", family("form").pick == nil, family("form").pick)
login("Balance", 60)
check("...with the talent: the Moonkin", family("form").pick == "Moonkin Form")
check("Mark of the Wild alone", family("mark").pick == "Mark of the Wild" and family("mark").ok == true)
M.P.group = true; M.P.items = { [17026] = 3 }; look(ns)
check("Gift of the Wild for a group, when you carry what it needs", family("mark").pick == "Gift of the Wild", family("mark").pick)
check("...and yours is good enough", family("mark").ok == true)
target({ name = "R", player = true, hostile = false, class = "ROGUE", level = 60, guid = "Player-21", buffs = {} }); look(ns)
check("...a friend without it: the same one cast for all", ring() == "Gift of the Wild", ring())
target(nil)
M.P.items = {}; look(ns)
check("...without it Mark of the Wild", family("mark").pick == "Mark of the Wild", family("mark").pick)

-- Friends
login("Balance", 30)
local rogue = { name = "R", player = true, hostile = false, class = "ROGUE", level = 30, guid = "Player-20", buffs = {} }
target(rogue); look(ns)
check("somebody you meet: Mark of the Wild", ring() == "Mark of the Wild", ring())
rogue.buffs["Mark of the Wild"] = { left = 900 }; look(ns)
check("...and Thorns", ring() == "Thorns", ring())
M.P.group = true; rogue.role = "DAMAGER"; look(ns)
check("...in a group Thorns goes to the tank only", ring() ~= "Thorns", ring())
rogue.role = "TANK"; look(ns)
check("...the tank", ring() == "Thorns" and why():find("tank", 1, true) ~= nil, ring())
target(nil)

---------------------------------------------------------------------------
-- After a fight, macros, the seeds of Rebirth, talents
---------------------------------------------------------------------------
local KILLS
local function goal(spec, level, f, group)
  login(spec, level)
  ClassCoachCharDB.kill = KILLS
  M.P.group = group; look(ns)
  f.casts, f.spent, f.targets, f.duration = {}, 0, f.targets or 1, f.duration or 20
  f.most = f.most or f.targets
  return ns.Engine.report(ns.C.profile, f, s()).goal or ""
end
check("tip: spells instead of the cat", goal("Feral", 24, { castCount = { Wrath = 5 } }):find("Fight as a cat", 1, true) ~= nil)
check("tip: combo points never spent", goal("Feral", 40, { castCount = { Claw = 6, Rake = 2 } }):find("Spend your combo points", 1, true) ~= nil)
check("tip: Rake too early", goal("Feral", 40, { castCount = { Rake = 5, ["Ferocious Bite"] = 1 } }):find("Rake was still bleeding", 1, true) ~= nil)
local function short() return goal("Feral", 40, { castCount = { Rip = 1, Claw = 4 }, duration = 11 }) end
check("tip: no word about Rip while the ring asks for it itself", short() == "", short())
KILLS = { n = 20, avg = 11 }
check("...once your fights are known to be short", short():find("before Rip did its work", 1, true) ~= nil, short())
KILLS = nil
check("tip: Moonfire forgotten", goal("Balance", 20, { castCount = { Wrath = 6 }, startPct = 100 }):find("Use Moonfire early", 1, true) ~= nil)
check("...not when there was no mana for it", goal("Balance", 20, { castCount = { Wrath = 6 }, startPct = 35 }) == "")
check("tip: Enrage forgotten", goal("Feral", 16, { castCount = { Maul = 4 } }):find("Start with Enrage", 1, true) ~= nil)
login("Feral", 16); press("Enrage"); M.advance(30); look(ns)
check("...not when it was not back yet", ns.Engine.report(ns.C.profile, { castCount = { Maul = 4 }, casts = {}, spent = 0, targets = 1, most = 1, duration = 20 }, s()).goal == nil)
login("Restoration", 60)
M.P.group = true; look(ns)
check("no report blames what the ring asked for", ns.Engine.report(ns.C.profile, { castCount = { Regrowth = 9, Swiftmend = 1 }, casts = { { name = "Regrowth", count = 9, mana = 900 } },
  spent = 1000, targets = 1, most = 1, duration = 20, endPct = 35 }, s()).goal == nil)
check("tip: back and forth between forms", goal("Feral", 40, { castCount = { ["Dire Bear Form"] = 2, ["Cat Form"] = 2 } }):find("Pick one for the fight", 1, true) ~= nil)
check("tip: the bear's best hit", goal("Feral Tank", 50, { castCount = { Lacerate = 8, Enrage = 1 }, duration = 40 }):find("Press Primal Bite", 1, true) ~= nil)
check("tip: Moonfire over Moonfire", goal("Balance", 20, { castCount = { Moonfire = 4 } }):find("Moonfire was still burning", 1, true) ~= nil)
check("tip: Healing Touch only", goal("Restoration", 20, { castCount = { ["Healing Touch"] = 5 } }, true):find("slow and costly", 1, true) ~= nil)
check("a good fight: nothing to say", goal("Feral", 40, { castCount = { ["Cat Form"] = 1, Rake = 2, Claw = 5, ["Ferocious Bite"] = 1 } }) == "")

local function macro(name) for _, m in ipairs(ns.Engine.macros(ns.C.profile, s())) do if m.name == name then return m.body end end end
login("Feral", 12)
check("the pull until 20: Wrath", macro("CC Pull") == "#showtooltip\n/cast Wrath", macro("CC Pull"))
login("Feral", 25)
check("...a cat pulls without leaving the form", macro("CC Pull") == "#showtooltip\n/cast Faerie Fire", macro("CC Pull"))
login("Balance", 60)
check("Innervate goes to a friend, else to yourself", macro("CC Innervate"):find("/cast [@mouseover,help,nodead][help,nodead][@player] Innervate", 1, true) ~= nil, macro("CC Innervate"))
login("Restoration", 45)
check("...the healer keeps it", macro("CC Innervate"):find("/cast [@player] Innervate", 1, true) ~= nil, macro("CC Innervate"))
check("the emergency: both in one press", macro("CC Emergency") and macro("CC Emergency"):find("/cast Nature's Swiftness\n/cast [@mouseover,help,nodead][help,nodead][@player] Healing Touch", 1, true) ~= nil)
check("the water form only when you swim", macro("CC Travel") == "#showtooltip\n/cast [swimming] Aquatic Form; Travel Form", macro("CC Travel"))

M.P.bag = { { id = 159, count = 20, class = 0, sub = 5, use = "Drink", name = "Refreshing Spring Water", min = 1 } }; M.fire("BAG_UPDATE_DELAYED"); look(ns, 3)
check("alone: no word about seeds", not T.journey(ns):find("Seed", 1, true), T.journey(ns))
M.fire("MERCHANT_SHOW"); look(ns, 3)
check("...but at a vendor", T.journey(ns):find("Buy Ashwood Seed: 0 left", 1, true) ~= nil, T.journey(ns))
M.fire("MERCHANT_CLOSED"); M.P.group = true; look(ns, 3)
check("in a group: the seed for your rank", T.journey(ns):find("Out of Ashwood Seed", 1, true) ~= nil, T.journey(ns))
M.P.items = { [17036] = 1 }; look(ns, 3)
check("...you carry one", not T.journey(ns):find("Seed", 1, true), T.journey(ns))

-- Every build can be taken in the order it is written: five points in a tree open its next row.
local ROW = { ["Starlight Wrath"] = "B1", Genesis = "B1", Moonglow = "B2", ["Moon and Stars"] = "B2", ["Nature's Majesty"] = "B2", ["Nature's Reach"] = "B2",
  ["Improved Entangling Roots"] = "B3", ["Nature's Splendor"] = "B3", ["Insect Swarm"] = "B4", Vengeance = "B4", ["Improved Starfire"] = "B4", Overgrowth = "B5",
  ["Nature's Grace"] = "B5", Eclipse = "B5", Dreamstate = "B6", ["Moonkin Form"] = "B7", Ferocity = "F1", Furor = "F1", ["Feral Swiftness"] = "F2",
  ["Feral Instinct"] = "F2", ["Brutal Impact"] = "F2", ["Thick Hide"] = "F2", ["Shredding Attacks"] = "F3", ["Savage Fury"] = "F3", ["Feral Charge"] = "F3",
  ["Sharpened Claws"] = "F3", ["Predatory Strikes"] = "F4", Lacerate = "F4", ["Predatory Discipline"] = "F4", ["Blood Frenzy"] = "F4", ["Leader of the Pack"] = "F5",
  ["Natural Instinct"] = "F5", ["Rend and Tear"] = "F6", ["Natural Reaction"] = "F6", ["Primal Bite"] = "F7", ["Shifting Power"] = "F7", ["Nature's Focus"] = "R1",
  ["Heart of the Wild"] = "R1", Naturalist = "R2", Reflection = "R2", ["Natural Shapeshifter"] = "R2", Subtlety = "R3", ["Gift of Nature"] = "R3", Bloom = "R3",
  ["Tranquil Spirit"] = "R4", ["Improved Rejuvenation"] = "R4", Swiftmend = "R4", ["Nature's Swiftness"] = "R5", ["Living Spirit"] = "R5", ["Improved Tranquility"] = "R5",
  ["Improved Regrowth"] = "R6", ["Wild Growth"] = "R7" }
for _, p in ipairs(ns.Profiles.forClass("DRUID")) do
  for _, b in ipairs(p.builds) do
    local spent = { B = 0, F = 0, R = 0 }
    for i, t in ipairs(b.points and ns.Engine.talentOrder(b.points) or ns.Engine.decodeBuild(b.link, "DRUID", ns.TalentLinks)) do
      local tree, row = ROW[t.name]:match("(%a)(%d)")
      if spent[tree] < 5 * (row - 1) then check(("%s: point %d can be taken"):format(b.name, i), false, t.name) end
      spent[tree] = spent[tree] + 1
    end
  end
end
check("no errors logged", T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
