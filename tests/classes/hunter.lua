-- The Hunter's three specs: levels 1 to 9 without a pet, the round at range, what to do when the enemy
-- reaches you, two hawks, the shared cooldowns, Survival in melee, and which Aspect, trap and tracking now.
local T = ...
local M = T.M
M.readable.mana = "rest"   -- this test sets your mana and looks at the advice that follows
local check, tick, target, look = T.check, T.tick, T.target, T.duel.look
local enemy, leave = T.duel.enemy, T.duel.leave

local DATA = {}
assert(loadfile(T.ROOT .. "/ClassCoach/Data/Spells.lua"))("ClassCoach", DATA)
local ALL = DATA.SpellData.HUNTER
local MELEE = { ["Raptor Strike"] = true, ["Mongoose Bite"] = true, ["Wing Clip"] = true, ["Disengage"] = true, ["Strider Kick"] = true }
local NEAR = { ["Summon Hawk"] = 35, ["Hunter's Mark"] = 100 }
local SHOT = { "Auto Shot", "Serpent Sting", "Arcane Shot", "Concussive Shot", "Multi-Shot", "Aimed Shot", "Sniper Shot" }
for _, name in ipairs(SHOT) do NEAR[name] = 35 end
local CAST = { ["Aimed Shot"] = 2, ["Sniper Shot"] = 4 }
-- One press starts the cooldown of the whole group (client data: seconds by the spell you pressed)
local GROUPS = { { "Arcane Shot", "Summon Hawk" }, { "Aimed Shot", "Multi-Shot", "Strider Kick" }, { "Immolation Trap", "Explosive Trap", "Freezing Trap", "Frost Trap" } }

local ns, id
-- A Hunter who trained everything for his level. o: talents = the talent spells he has, tree = other talents,
-- pet (default out and happy from 10; false = none), without = spells he lacks, weapon = a sub-class of weapon
local function login(spec, level, o)
  o = o or {}
  local spells, book, has = {}, {}, {}
  id = {}
  for _, name in ipairs(o.talents or {}) do has[name] = true end
  for name, spell in pairs(ALL) do
    if (has[name] or not spell.talent and (spell.level or 0) <= level and spell.taughtBy ~= "unknown") and not (o.without and o.without[name]) then
      id[name] = spell.ids[1]
      spells[id[name]] = { name = name, cost = name ~= "Auto Shot" and 20 or 0, range = MELEE[name] and 5 or NEAR[name], cast = CAST[name] }
      book[#book + 1] = id[name]
    end
  end
  table.sort(book)
  M.player({ class = "HUNTER", className = "Hunter", level = level, mana = 1000, maxMana = 1000, spells = spells, book = book, equipped = { [18] = 1 },
    pet = o.pet ~= false and level >= 10 and { happy = 3, family = "Cat" } or nil })
  M.P.itemClass = { [1] = { 2, o.weapon or 2 } }
  M.P.items = { [2512] = 1000, [2516] = 1000 }
  M.P.unusable = { [ALL["Mongoose Bite"].ids[1]] = true }   -- nothing dodged yet
  M.P.buffs = { ["Aspect of the Hawk"] = true, ["Trueshot Aura"] = true, ["Well Fed"] = true }
  M.P.tree = o.tree
  ClassCoachDB, ClassCoachCharDB = nil, { specChoice = spec }
  ns = T.load()
  M.advance(3); tick(ns)
  return ns
end
local function s() return ns.C.lastState end
local function ring() return tick(ns).name.text end
local function why() return tick(ns).why.text end
local function chain() local out = {} for _, st in ipairs(ns.C.lastView.chain) do out[#out + 1] = st.label end return table.concat(out, " > ") end
local function missing() return T.missing(ns) end
local function family(want) for _, f in ipairs(ns.Engine.choices(ns.C.profile, s())) do if f.id == want then return f end end end

-- An enemy at a distance; near = it stands next to you; busy = with your pet or the tank
local function foe(more)
  local t = enemy({ level = M.P.level, yards = 25, inMelee = false })
  for k, v in pairs(more or {}) do t[k] = v end
  target(t); look(ns)
  return t
end
-- One of so many, all in a fight with you or your group
local function crowd(count)
  M.P.plates = {}
  for i = 1, count do M.P.plates["nameplate" .. i] = i > 1 and enemy({ fighting = true, threat = 0 }) or foe({ fighting = true, threat = 0 }) end
  for i = 1, count do M.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
  look(ns)
end
local function near(threat) M.P.target.yards, M.P.target.inMelee, M.P.target.threat = 3, true, threat; look(ns) end
local function away() M.P.target.yards, M.P.target.inMelee = 25, false; look(ns) end
local function fight() M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); look(ns) end
-- You press it, and the game starts its cooldowns.
local function press(name)
  if CAST[name] then
    M.P.cast = { id = id[name], from = M.now, ends = M.now + CAST[name] }
    M.fire("UNIT_SPELLCAST_START", "player", "g", id[name]); M.advance(CAST[name])
  end
  M.P.cast = nil
  T.cast(id[name])
  local seconds = ALL[name].cooldown
  local shared = { name }
  for _, group in ipairs(GROUPS) do for _, other in ipairs(group) do if other == name then shared = group end end end
  for _, other in ipairs(seconds and shared or {}) do if id[other] then M.P.cooldowns[id[other]] = M.now + seconds end end
  if name == "Auto Shot" then M.P.repeating = id[name] end
  look(ns)
end
-- What a player presses who does what the ring says, for so many seconds.
local function play(seconds)
  local out, till = {}, M.now + seconds
  while M.now < till do
    local now = ring()
    if out[#out] ~= now then out[#out + 1] = now end
    if id[now] and not (now == "Auto Shot" and M.P.repeating) then press(now) end
    M.advance((now == "Raptor Strike" or now == "Rapid Fire" or now == "Bestial Wrath") and 0.1 or 1.5); look(ns)
  end
  return table.concat(out, " > ")
end
local function over() M.P.target.dead = true; look(ns); leave(); M.P.plates, M.P.group, M.P.repeating, M.P.cooldowns, M.P.mana = nil, nil, nil, {}, 1000; look(ns) end

if os.getenv("SWEEP_PRINT") == "yes" then   -- to read the round: the sweep's enemy always stands next to you
  local TAL = { ["Beast Mastery"] = { [25] = "Summon Hawk", [36] = "Intimidation", [40] = "Bestial Wrath" }, ["Marksmanship"] = { [25] = "Trueshot Aura", [40] = "Sniper Shot", [57] = "Summon Hawk" },
    ["Survival"] = { [30] = "Strider Kick", [60] = "Summon Hawk" } }
  for _, spec in ipairs({ "Beast Mastery", "Marksmanship", "Survival" }) do
    for _, level in ipairs({ 1, 4, 8, 12, 20, 30, 40, 50, 60 }) do
      local talents = {}
      for at, name in pairs(TAL[spec]) do if level >= at then talents[#talents + 1] = name end end
      local function out(what, line) print_real(("%-13s L%-2d %-18s %s"):format(spec, level, what, line)) end
      login(spec, level, { talents = talents })
      out("plan", chain())
      foe(); fight(); out("at range", play(26)); over()
      foe(); fight(); press("Auto Shot"); near(3); out("it is on you", play(14)); over()
      foe(); fight(); near(1); out("next to you, busy", play(14)); over()
      foe({ elite = true }); fight(); out("elite", play(30)); over()
      M.P.group = true; foe({ elite = true, fighting = true }); fight(); out("group", play(30)); over()
      M.P.group = true; foe({ elite = true, fighting = true }); fight(); near(1); out("group, near", play(20)); over()
      crowd(3); fight(); out(("%d enemies, alone"):format(s():enemies()), play(20)); over()
      M.P.group = true; crowd(3); fight(); out(("%d, group"):format(s():enemies()), play(20)); near(1); out("3, group, near", play(12)); over()
      M.P.mana = 150; foe(); look(ns); fight(); out("low mana", play(20) .. "   | " .. tostring(tick(ns).status.text)); over()
      if ns.C.lastError then print_real("ERROR " .. tostring(ns.C.lastError)) end
    end
  end
end

-- Shots need 8 yards as well; the fake client only knows how far a spell reaches.
local inRange, shoots = C_Spell.IsSpellInRange, {}
for _, name in ipairs(SHOT) do shoots[ALL[name].ids[1]] = true end
C_Spell.IsSpellInRange = function(spell, unit)
  if shoots[spell] and M.P.target and (M.P.target.yards or 99) < 8 then return false end
  return inRange(spell, unit)
end

---------------------------------------------------------------------------
-- Levels 1 to 9: no pet
---------------------------------------------------------------------------
login("Beast Mastery", 1)
check("Beast Mastery is the one you start with", ns.C.profile.default == true)
foe()
check("level 1: your weapon shoots by itself", ring() == "Auto Shot", ring())
fight(); press("Auto Shot"); near(3)
check("...it reached you: Raptor Strike", ring() == "Raptor Strike", ring())
press("Raptor Strike")
check("...then your weapon", ring() == "Melee", ring())
over()

login("Beast Mastery", 8)
check("before the pet: the Aspect that lets you dodge, and no word about a pet", family("aspect").pick == "Aspect of the Monkey" and not missing():find("pet"), missing())
foe()
check("the mark, then the poison", ring() == "Hunter's Mark" and chain():find("Hunter's Mark > Serpent Sting", 1, true) == 1, chain())
press("Hunter's Mark"); press("Serpent Sting"); fight()
check("it runs at you: slow it once", ring() == "Concussive Shot", ring())
press("Concussive Shot")
check("...then shoot", ring() == "Arcane Shot", ring())
over()

---------------------------------------------------------------------------
-- The pet, food and ammunition
---------------------------------------------------------------------------
login("Beast Mastery", 12)
check("the plan trusts your pet: no slow in it", chain():find("Hunter's Mark > Serpent Sting > Arcane Shot", 1, true) == 1, chain())
check("a happy pet, enough arrows: nothing to do", missing() == "", missing())
M.P.pet.happy = 1; look(ns, 1.1)
check("an unhappy pet", missing():find("Your pet is unhappy", 1, true) ~= nil, missing())
M.P.pet.happy = 2; look(ns, 1.1)
check("...one that is content does not hold up the pull", missing() == "", missing())
M.P.pet.dead = true; look(ns, 1.1)
check("a dead pet: Revive Pet", missing() == "Your pet is dead" and tick(ns).missing[1].spell == "Revive Pet", missing())
M.P.pet = nil; look(ns, 1.1)
check("no pet: Call Pet", missing() == "No pet at your side" and tick(ns).missing[1].spell == "Call Pet", missing())
M.P.items = { [2512] = 60, [2515] = 60 }; look(ns, 6)
check("arrows of every kind count together", T.journey(ns):find("Only 120 arrows left", 1, true) ~= nil, T.journey(ns))
M.P.bag = { { id = 159, count = 20, class = 0, sub = 5, use = "Drink", name = "Refreshing Spring Water", min = 1 } }; M.fire("BAG_UPDATE_DELAYED")
M.fire("MERCHANT_SHOW"); look(ns, 6)
check("...at a vendor: buy some, said once", T.journey(ns):find("Buy arrows: 120 left", 1, true) ~= nil and not T.journey(ns):find("Only 120", 1, true), T.journey(ns))
M.P.items = { [2512] = 1000 }; look(ns, 6)
check("...plenty", not T.journey(ns):find("Buy arrows", 1, true), T.journey(ns))
M.fire("MERCHANT_CLOSED")
M.P.items = { [2512] = 150, [2515] = 100 }; look(ns, 6)
check("...enough", not T.journey(ns):find("arrows", 1, true), T.journey(ns))
login("Beast Mastery", 12, { weapon = 3 })
M.P.items = { [2512] = 1000 }; look(ns, 6)
check("a gun needs bullets: arrows do not help", T.journey(ns):find("Check your bullets", 1, true) ~= nil, T.journey(ns))
M.P.items = { [10513] = 1000 }; look(ns, 6)
check("...bullets an Engineer made count too", not T.journey(ns):find("bullets", 1, true), T.journey(ns))
login("Beast Mastery", 11, { pet = false, without = { ["Call Pet"] = true, ["Revive Pet"] = true, ["Feed Pet"] = true } })
check("no pet of your own yet: the class quest", T.journey(ns):find("No pet yet", 1, true) ~= nil and missing() == "", T.journey(ns) .. missing())

---------------------------------------------------------------------------
-- Beast Mastery
---------------------------------------------------------------------------
local BM = { "Summon Hawk", "Intimidation", "Bestial Wrath" }
login("Beast Mastery", 60, { talents = BM, tree = { { name = "Rapid Killing", max = 2, rank = 2 }, { name = "Improved Arcane Shot", max = 5, rank = 5 } } })
check("talents shorten Rapid Fire and Arcane Shot", s():cooldown("Rapid Fire") == 180 and s():cooldown("Arcane Shot") == 4.5, s():cooldown("Rapid Fire"))
foe({ elite = true }); fight()
check("a tough fight: the big cooldowns first", chain():find("Bestial Wrath > Rapid Fire > Hunter's Mark", 1, true) == 1, chain())
for _, name in ipairs({ "Bestial Wrath", "Rapid Fire", "Hunter's Mark" }) do press(name) end
check("...then the poison", ring() == "Serpent Sting", ring())
press("Serpent Sting")
check("...a hawk", ring() == "Summon Hawk", ring())
press("Summon Hawk")
check("...Aimed Shot while the hawk is not ready again", ring() == "Aimed Shot", ring())
look(ns, 6)
check("the second hawk", ring() == "Summon Hawk" and why():find("keep two", 1, true) ~= nil, ring())
press("Summon Hawk"); press("Aimed Shot"); look(ns, 4)
check("two hawks are out: Arcane Shot instead of a third", ring() == "Arcane Shot", ring())
press("Arcane Shot"); look(ns, 6)
if ring() == "Serpent Sting" then press("Serpent Sting") end
if ring() == "Aimed Shot" then press("Aimed Shot") end
check("the first hawk is gone: a hawk again", ring() == "Summon Hawk", ring())
over()
foe(); fight(); press("Serpent Sting")
check("alone on a normal enemy the long cooldowns stay", ring() == "Summon Hawk", ring())
over()

-- the enemy dies too fast for a hawk
ClassCoachCharDB.kill = { n = 10, avg = 8 }; look(ns)
foe(); fight(); press("Serpent Sting"); press("Aimed Shot")
check("your enemies die within 12 seconds: Arcane Shot, no hawk", ring() == "Arcane Shot", ring())
over(); ClassCoachCharDB.kill = nil

-- it reaches you
foe(); fight(); press("Serpent Sting"); near(3)
check("it is next to you: hit back", ring() == "Raptor Strike", ring())
press("Raptor Strike")
check("...your pet stuns it", ring() == "Intimidation", ring())
press("Intimidation")
check("...it goes back to the pet", ring() == "Disengage" and why():find("your pet", 1, true) ~= nil, why())
press("Disengage")
check("...slow it and leave", ring() == "Wing Clip", ring())
press("Wing Clip"); press("Summon Hawk")
check("...walk back", ring() == "Step back" and why():find("slow now", 1, true) ~= nil, ring())
M.P.target.yards, M.P.target.inMelee = 6, false; look(ns)
check("five to eight yards: still too close, and not \"Step closer\"", ring() == "Step back" and why():find("run away", 1, true) ~= nil, ring() .. " " .. why())
M.P.target.yards = 10; look(ns)
check("...past eight yards too: a slow enemy gives you four seconds", ring() == "Step back", ring())
away(); look(ns, 4)
check("...far enough: shoot", ring() == "Aimed Shot", ring())
near(1)
check("your pet has it and you stand next to it: no strikes, step back", ring() == "Step back", ring())
over()

-- too close, too far, or it runs at you
foe(); fight(); press("Serpent Sting"); M.P.target.threat = 3; look(ns)
check("your pet lost it: slow it", ring() == "Concussive Shot", ring())
press("Concussive Shot"); M.P.target.yards = 6; look(ns)
check("...it runs at you: no word about stepping closer to shoot, or back", ring() == "Melee", ring() .. " " .. why())
M.P.target.threat = 1; press("Disengage")
check("...your pet has it again, you are still too close", ring() == "Step back" and why():find("Walk back a few steps", 1, true) ~= nil, ring() .. " " .. why())
over()

-- a second enemy in a fight alone
foe(); fight(); press("Hunter's Mark"); press("Serpent Sting"); look(ns, 10)
target(enemy({ level = 60, yards = 25, threat = 3 })); look(ns)
check("a new enemy: the pet goes at that one too", ring() == "Hunter's Mark" and why():find("send your pet", 1, true) ~= nil, ring() .. " " .. why())
over()

-- a caster
foe(); fight(); press("Serpent Sting"); M.P.target.casts = "cast"; look(ns)
check("the enemy casts: the pet stuns it", ring() == "Intimidation" and why():find("casting", 1, true) ~= nil, ring())
over()

-- more than one, and a group
crowd(2); fight(); press("Serpent Sting")
check("two enemies: Multi-Shot, not Aimed Shot", chain():find("Bestial Wrath", 1, true) == 1 and (press("Bestial Wrath") or ring() == "Multi-Shot"), ring())
press("Multi-Shot"); look(ns)
check("...they share a cooldown", s():ready("Aimed Shot") == false and ring() ~= "Aimed Shot", ring())
over()
M.P.group = true; foe()
check("in a group the mark goes before the tank", ring() == "Hunter's Mark" and not ns.C.lastView.next.wait)
press("Hunter's Mark")
check("...the poison waits for him", ring() == "Serpent Sting" and ns.C.lastView.next.wait == true, why())
crowd(3); fight()
for _, name in ipairs({ "Bestial Wrath", "Rapid Fire", "Hunter's Mark", "Serpent Sting", "Multi-Shot" }) do press(name) end
check("three enemies in a group: Volley", ring() == "Volley", ring())
near(1)
check("...in the middle of them: Explosive Trap", ring() == "Explosive Trap", ring())
near(3)
check("...it attacks you: play dead", ring() == "Feign Death" and why():find("tank", 1, true) ~= nil, ring())
M.P.group = true; foe({ elite = true }); fight(); M.P.cooldowns[id["Feign Death"]] = M.now + 30; M.P.target.threat = 3; look(ns)
check("in a group on you, no Feign Death: slow it", ring() == "Concussive Shot", ring())
press("Concussive Shot")
check("...then to the tank, no big cooldown and no shot", ring() == "Run to the tank" and why():find("run to the tank", 1, true) ~= nil, ring() .. " " .. why())
near(3)
check("...next to you: Disengage, no strike", ring() == "Disengage", ring())
over()
M.P.mana = 450; foe(); fight(); press("Serpent Sting"); press("Summon Hawk"); look(ns, 6); press("Summon Hawk"); press("Aimed Shot"); look(ns, 4.5)
check("half mana: no Arcane Shot, and the line names what the ring asks for", s().manaLevel == "medium" and ring() ~= "Arcane Shot"
  and tick(ns).status.text:find("Serpent Sting, Summon Hawk and Aimed Shot", 1, true) ~= nil, ring() .. " " .. tick(ns).status.text)
over()
M.P.mana = 150; foe(); fight()
check("low mana: the poison only, then your free shots", ring() == "Serpent Sting" and chain():find("Serpent Sting > Auto Shot", 1, true) == 1, chain())
press("Serpent Sting"); press("Auto Shot")
check("...and the shots go on", ring() == "Auto Shot" and tick(ns).status.text:find("your weapon and your pet", 1, true) ~= nil, tick(ns).status.text)
over()

---------------------------------------------------------------------------
-- Marksmanship
---------------------------------------------------------------------------
login("Marksmanship", 50, { talents = { "Trueshot Aura", "Sniper Shot" }, tree = { { name = "Rapid Killing", max = 2, rank = 2 }, { name = "Lone Wolf", max = 1, rank = 0 } } })
M.P.buffs["Trueshot Aura"] = nil; M.fire("UNIT_AURA", "player"); look(ns, 1.1)
check("Trueshot Aura is missing", missing() == "No Trueshot Aura", missing())
M.P.buffs["Trueshot Aura"] = true; M.fire("UNIT_AURA", "player")
foe(); press("Hunter's Mark")
check("the pull: Sniper Shot", ring() == "Sniper Shot", ring())
M.P.mana = 450; look(ns)
check("...at half mana it is too dear for a normal enemy", ring() ~= "Sniper Shot", ring())
M.P.mana = 1000; look(ns)
press("Sniper Shot"); fight()
check("...then the poison and Aimed Shot", ring() == "Serpent Sting" and chain():find("Serpent Sting > Aimed Shot", 1, true) == 1, chain())
look(ns, 16)
press("Serpent Sting"); press("Aimed Shot"); press("Arcane Shot")
check("a normal enemy alone: no 4 seconds for a second Sniper Shot", ring() ~= "Sniper Shot", ring())
over()
ClassCoachCharDB.kill = { n = 10, avg = 6 }; look(ns)
foe(); press("Sniper Shot"); fight(); press("Aimed Shot"); look(ns, 1)
check("Rapid Killing: poison an enemy that is nearly dead too", ring() == "Serpent Sting" and why():find("whoever kills it", 1, true) ~= nil, ring() .. " " .. why())
over(); ClassCoachCharDB.kill = nil
foe({ elite = true }); fight()
for _, name in ipairs({ "Rapid Fire", "Hunter's Mark", "Serpent Sting", "Aimed Shot" }) do press(name) end
check("a tough enemy: Sniper Shot in the fight", ring() == "Sniper Shot", ring())
near(3)
check("...not when it is on you", ring() == "Raptor Strike", ring())
over()

login("Marksmanship", 60, { talents = { "Trueshot Aura", "Sniper Shot", "Summon Hawk" } })
foe(); fight(); press("Serpent Sting")
check("with the hawk, alone: before Aimed Shot", chain():find("Summon Hawk > Aimed Shot", 1, true) == 1, chain())
over()

login("Marksmanship", 60, { talents = { "Trueshot Aura", "Sniper Shot" }, pet = false, tree = { { name = "Lone Wolf", max = 1, rank = 1 } } })
check("Lone Wolf: no word about a missing pet", missing() == "", missing())
M.P.group = true; foe({ elite = true }); fight(); press("Rapid Fire"); press("Hunter's Mark")
check("level 60: Aimed Shot, the poison, Sniper Shot", chain():find("Aimed Shot > Serpent Sting > Sniper Shot", 1, true) == 1, chain())
over()
M.P.pet = { happy = 3 }; look(ns, 1.1)
check("...a pet at your side takes the bonus away", missing() == "Lone Wolf wants no pet", missing())

---------------------------------------------------------------------------
-- Survival
---------------------------------------------------------------------------
login("Survival", 26)
check("before Strider Kick it shoots like the others", family("aspect").pick == "Aspect of the Hawk", family("aspect").pick)
foe(); fight(); press("Serpent Sting")
check("...with Aimed Shot", ring() == "Aimed Shot", ring())
over()

login("Survival", 40, { talents = { "Strider Kick" }, tree = { { name = "Survivalist's Discipline", max = 2, rank = 2 }, { name = "Improved Tracking", max = 5, rank = 5 } } })
check("in melee: Aspect of the Beast", missing() == "Better: Aspect of the Beast", missing())
foe(); press("Serpent Sting"); fight()
check("running in: one shot", ring() == "Arcane Shot", ring())
press("Arcane Shot")
check("...then into melee", ring() == "Raptor Strike" and why():find("Step closer", 1, true) ~= nil, why())
near(3); press("Raptor Strike")
check("...a fire trap at your feet", ring() == "Immolation Trap", ring())
press("Immolation Trap")
check("...Strider Kick", ring() == "Strider Kick", ring())
M.P.unusable = {}; look(ns)
check("Mongoose Bite lights up: at once", ring() == "Mongoose Bite", ring())
M.P.unusable = { [id["Mongoose Bite"]] = true }; press("Strider Kick")
check("...and then your swings, no shot next to it", ring() == "Melee", ring())
check("all traps share one cooldown, 18 seconds with the talent", s():cooldown("Freezing Trap") == 18 and s():ready("Explosive Trap") == false, s():cooldown("Freezing Trap"))
check("the kick keeps Aimed Shot and Multi-Shot waiting", s():ready("Multi-Shot") == false and s():cooldownLeft("Aimed Shot") > 6)
over()
crowd(2); fight(); near(3); press("Raptor Strike")
check("two enemies: Explosive Trap", ring() == "Explosive Trap" and family("trap").pick == "Explosive Trap", ring())
over()

ClassCoachCharDB.kill = { n = 10, avg = 14 }; look(ns)
foe(); press("Serpent Sting"); fight(); look(ns, 7); near(3); press("Raptor Strike")
check("it still lives for a while when you arrive: the trap", ring() == "Immolation Trap", ring())
look(ns, 8)
check("...not when it is nearly dead", ring() ~= "Immolation Trap", ring())
over(); ClassCoachCharDB.kill = nil

login("Survival", 30, { talents = { "Strider Kick" } })
crowd(2); fight(); near(3); press("Raptor Strike")
check("two enemies before Explosive Trap: the trap you have", ring() == "Immolation Trap", ring())
over()
M.P.mana = 10; foe()
check("no mana: one shot, then run in", chain():find("Auto Shot", 1, true) ~= nil and not why():find("stand still", 1, true), chain() .. " " .. why())
over()

login("Survival", 60, { talents = { "Strider Kick", "Summon Hawk" } })
M.P.group = true; foe({ elite = true })
check("level 60 in a group: Aimed Shot first", chain():find("Hunter's Mark > Aimed Shot", 1, true) == 1, chain())
fight(); near(1)
for _, name in ipairs({ "Rapid Fire", "Hunter's Mark", "Raptor Strike", "Immolation Trap" }) do press(name) end
check("...in melee the hawk comes before the kick", chain():find("Summon Hawk > Strider Kick", 1, true) == 1, chain())
over()

---------------------------------------------------------------------------
-- Which one now, the macros and the smart key
---------------------------------------------------------------------------
login("Beast Mastery", 60, { talents = BM })
M.P.buffs = { ["Aspect of the Cheetah"] = true, ["Trueshot Aura"] = true, ["Well Fed"] = true }; M.fire("UNIT_AURA", "player"); look(ns, 1.1)
check("on the road Aspect of the Cheetah is fine", missing() == "", missing())
foe({ kind = "Undead" }); look(ns, 1.1)
check("...not with an enemy in front of you", missing() == "Better: Aspect of the Hawk", missing())
check("tracking follows the enemy", family("tracking").pick == "Track Undead", family("tracking").pick)
check("the sting that does damage; a trap for one enemy too many", family("sting").pick == "Serpent Sting" and family("trap").pick == "Freezing Trap")
target(nil); look(ns)
local bodies = {}
for _, m in ipairs(ns.Engine.macros(ns.C.profile, s())) do bodies[m.name] = m.body end
check("CC Pull marks and sends the pet, in a group only once the fight is on", bodies["CC Pull"] == "#showtooltip Hunter's Mark\n/petattack [nogroup,harm,nodead][combat,harm,nodead]\n/cast [harm,nodead] Hunter's Mark", bodies["CC Pull"])
check("CC Shoot never stops your shots", bodies["CC Shoot"] == "#showtooltip Auto Shot\n/petattack [combat,harm,nodead]\n/cast !Auto Shot", bodies["CC Shoot"])
check("CC Pet: revive, call or heal", bodies["CC Pet"] == "#showtooltip\n/cast [@pet,dead] Revive Pet; [nopet] Call Pet; Mend Pet", bodies["CC Pet"])
for _, spec in ipairs({ "Beast Mastery", "Marksmanship", "Survival" }) do
  login(spec, 60, { talents = { "Summon Hawk", "Sniper Shot", "Bestial Wrath", "Strider Kick" } })
  local built = ns.Engine.smartSteps(ns.C.profile, s(), {})
  check(spec .. ": a plain Auto Shot on the smart key would stop your shots", built.macrotext ~= nil and not built.macrotext:find("[^!]Auto Shot"), built.macrotext)
  check(spec .. ": the smart key sends the pet", built.macrotext:find("^/petattack ") ~= nil, built.macrotext)
  for _, m in ipairs(ns.C.profile.milestones) do check(("%s: the hint of \"%s\" fits under the list"):format(spec, m.text), #m.hint < 150, #m.hint) end
end

for level, wants in pairs({ [2] = "/cast [@target,harm,nodead] !Auto Shot", [16] = "/cast [combat,@target,harm,nodead] !Auto Shot" }) do
  login("Survival", level)
  local body = ns.Engine.smartSteps(ns.C.profile, s(), {}).macrotext or ""
  check(("Survival %d: the smart key shoots, it does not strike"):format(level), body:find(wants, 1, true) ~= nil and not body:find("Raptor Strike", 1, true), body)
end

-- Tips after a fight
login("Beast Mastery", 60, { talents = BM })
local function tip(f)
  f.castCount, f.spentBy, f.targets, f.duration, f.hadPet = f.castCount or {}, {}, f.targets or 1, f.duration or 25, f.hadPet ~= false
  f.most = f.most or f.targets
  for _, rule in ipairs(ns.C.profile.tips) do local said = rule(f, s()) if said then return said end end
end
local ROUND = { ["Serpent Sting"] = 2, ["Summon Hawk"] = 2 }
check("tip: no pet", (tip({ hadPet = false }) or ""):find("without your pet", 1, true) ~= nil)
check("tip: it reached you", (tip({ swings = 4 }) or ""):find("reached you", 1, true) ~= nil)
check("tip: no poison", (tip({}) or ""):find("Serpent Sting", 1, true) ~= nil)
check("tip: no hawk", (tip({ castCount = { ["Serpent Sting"] = 1 } }) or ""):find("hawk", 1, true) ~= nil)
check("tip: the big cooldowns", (tip({ elite = true, castCount = ROUND }) or ""):find("Bestial Wrath and Rapid Fire", 1, true) ~= nil)
check("tip: extra enemies that came at you say nothing about your first shot", not (tip({ swings = 4, targets = 3, castCount = ROUND }) or ""):find("reached you", 1, true))
check("tip: Arcane Shot only when the ring did not ask for it", tip({ startPct = 100, endPct = 15, castCount = { ["Serpent Sting"] = 2, ["Summon Hawk"] = 2, ["Arcane Shot"] = 4 } }) == nil
  and (tip({ startPct = 40, endPct = 15, castCount = { ["Serpent Sting"] = 2, ["Summon Hawk"] = 2, ["Arcane Shot"] = 4 } }) or ""):find("Arcane Shot", 1, true) ~= nil)
login("Beast Mastery", 8)
local spent = { duration = 30, castCount = { ["Arcane Shot"] = 9, ["Serpent Sting"] = 5 }, spent = 192, spentBy = {}, targets = 5, most = 1, endPct = 35, swings = 3, missed = 0, missedBy = {},
  casts = { { name = "Arcane Shot", count = 9, mana = 117 }, { name = "Serpent Sting", count = 5, mana = 75 } } }
check("Arcane Shot at half mana is what the ring asks for: never too much", not table.concat(ns.Engine.report(ns.C.profile, spent, s()).tips, " "):find("Most of your mana", 1, true))
check("no pet yet: nobody talks about it", ns.C.profile.freeDamage(setmetatable({ hasPet = false }, { __index = s() })) == "your free shots")
login("Beast Mastery", 60, { talents = BM })
check("a good fight: no tip", tip({ castCount = ROUND }) == nil, tip({ castCount = ROUND }))
check("no errors", T.errors() == 0 and ns.C.lastError == nil, ns.C.lastError)
C_Spell.IsSpellInRange = inRange
