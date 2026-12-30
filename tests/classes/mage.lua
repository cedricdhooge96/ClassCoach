-- The Mage's guide (Profiles/Mage.lua): Frost, Arcane and Fire in a fight, the choices, mana back,
-- conjuring, and which spec your talents pick.
local T = ...
local M = T.M
local check, load, tick, target, missing, journey, errors, nextText = T.check, T.load, T.tick, T.target, T.missing, T.journey, T.errors, T.nextText

M.readable.mana = "rest"   -- this test sets your mana and looks at the advice that follows
local COST = { ["Shoot"] = 0, ["Evocation"] = 0, ["Mana Gems"] = 0, ["Arcane Power"] = 0, ["Presence of Mind"] = 0, ["Combustion"] = 0 }
local SHOOT_AND_GEMS = { ["Shoot"] = 1, ["Mana Gems"] = 28 }   -- not in Data/Spells.lua
local ns, id
-- Every talent there is, as in the game: also the ones without a point.
local function talents(ranks)
  local tree, seen = {}, {}
  for _, name in pairs(ns.TalentLinks.iv.MAGE) do
    if not seen[name] then seen[name] = true; tree[#tree + 1] = { name = name, rank = ranks[name] or 0, max = 5 } end
  end
  table.sort(tree, function(a, b) return a.name < b.name end)
  M.P.tree = tree
  M.fire("PLAYER_TALENT_UPDATE")
end
-- The points a player has spent at this level who follows a build of this spec.
local function pointsOf(spec, build, level)
  for _, p in ipairs(ns.Profiles.forClass("MAGE")) do
    if p.spec == spec then
      local ranks = {}
      for i, step in ipairs(ns.C.buildsFor(p)[build].order) do if i + 9 <= level then ranks[step.name] = (ranks[step.name] or 0) + 1 end end
      return ranks, p
    end
  end
end
-- A Mage of this level, trained, with the talents of that build. o: build, wand = false
local function login(spec, level, o)
  o = o or {}
  M.player({ class = "MAGE", className = "Mage", level = level })
  ClassCoachDB, ClassCoachCharDB = nil, nil
  ns = load()
  local ranks, profile = pointsOf(spec, o.build or 1, level)
  local spells, book = {}, {}
  id = {}
  for key, meta in pairs(profile.spells) do
    local data = ns.SpellData.MAGE[key]
    local at = SHOOT_AND_GEMS[key] or data and not data.taughtBy and data.level or 99
    if data and data.talent then at = ranks[key] and 1 or 99 end
    if level >= at and not (key == "Shoot" and o.wand == false) then
      id[key], book[#book + 1] = meta.ids[1], meta.ids[1]
      spells[meta.ids[1]] = { name = key, cost = COST[key] or 20 }
    end
  end
  M.player({ class = "MAGE", className = "Mage", level = level, mana = 2000, maxMana = 2000, spells = spells, book = book,
    equipped = o.wand ~= false and { [18] = 5240 } or {} })
  M.P.buffs = { ["Frost Armor"] = true, ["Arcane Intellect"] = true, ["Well Fed"] = true }
  talents(ranks)
  M.fire("SPELLS_CHANGED"); M.fire("PLAYER_EQUIPMENT_CHANGED"); M.advance(3)
  tick(ns)
  check(("%d points of the %s build make a %s Mage"):format(math.max(0, level - 9), spec, spec), level < 10 or ns.C.profile.spec == spec, ns.C.profile.spec)
end
local enemies = 0
local function enemy(more)
  enemies = enemies + 1
  local t = { name = "Boar", level = 20, hostile = true, inMelee = false, guid = "Creature-" .. enemies }
  for k, v in pairs(more or {}) do t[k] = v end
  target(t)
  return t
end
local function look(seconds) M.advance(seconds or 0.1); return tick(ns) end
local function ring() return ns.Panel.frame.name.text end
local function why() return ns.Panel.frame.why.text end
-- What the ring says is pressed, `count` times; returns the names. The first press starts the fight.
local function press(name, seconds)
  local spell = id[name]
  T.cast(spell)
  if not M.P.combat then M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED") end
  local cd = ns.C.profile.spells[name].cdTime
  if type(cd) == "function" then cd = cd(ns.C.lastState) end
  if cd and cd > 0 then M.P.cooldowns[spell] = M.now + cd end
  look(seconds or 1.5)
end
local function follow(count, seconds)
  local out = {}
  look()
  for i = 1, count do
    out[i] = ring()
    if not id[out[i]] then break end
    press(out[i], seconds)
  end
  return table.concat(out, " > ")
end
local function round(what, count, expected, seconds)
  local got = follow(count, seconds)
  check(what, got == expected, got)
end
local function over() M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5); target(nil); look(20) end
local function fresh(more) M.P.mana = 2000; M.P.cooldowns = {}; look(1); return enemy(more) end
-- In a fight the number is hidden: the coach sees that you cannot pay for a spell any more.
local function dry() M.P.mana = 10; look(1) end
local function line() return ns.Panel.frame.status.text end
-- The tank has it: in a group the fight begins with that, not with your cast.
local function tanked(t) t.fighting = true; look() end
local function family(name)
  for _, f in ipairs(ns.Engine.choices(ns.C.profile, ns.C.lastState)) do if f.id == name then return f end end
end
local function tip(fight)
  for k, v in pairs({ castCount = {}, spentBy = {}, duration = 20, endPct = 80, targets = 1 }) do if fight[k] == nil then fight[k] = v end end
  fight.most = fight.most or fight.targets
  for _, rule in ipairs(ns.C.profile.tips) do local said = rule(fight, ns.C.lastState); if said then return said end end
  return ""
end

---------------------------------------------------------------------------
-- Frost
---------------------------------------------------------------------------
login("Frost", 1, { wand = false })
check("a new Mage: Frost, and its leveling build", ns.C.profile.spec == "Frost" and ns.C.talentState.build.name:find("Frost leveling", 1, true) ~= nil, ns.C.profile.spec)
fresh(); round("level 1: Fireball", 3, "Fireball > Fireball > Fireball"); over()

login("Frost", 8)
fresh(); round("level 8: Frostbolt, Fire Blast to finish, the wand", 5, "Frostbolt > Frostbolt > Frostbolt > Fire Blast > Shoot"); over()
M.P.mana = 700; M.P.cooldowns = {}; enemy()
round("half your mana: one Frostbolt less, then the wand", 3, "Frostbolt > Frostbolt > Shoot"); over()

M.P.group = true; fresh({ elite = true }); press("Frostbolt"); press("Frostbolt"); press("Frostbolt")
check("a strong enemy is not called nearly dead", ring() == "Fire Blast" and why():find("dead", 1, true) == nil, ring() .. " " .. why())
M.P.group = nil; over()

login("Frost", 24)
local foe = fresh()
check("the pull: Frostbolt from far away", (look() and ring()) == "Frostbolt" and why():find("far away", 1, true) ~= nil, ring() .. " " .. why())
press("Frostbolt"); press("Frostbolt")
foe.inMelee = true; look()
check("it reached you: Frost Nova, and what comes after it", ring() == "Frost Nova" and why():find("then Frostbolt and Ice Lance", 1, true) ~= nil, ring() .. " " .. why())
check("the smart key leaves the spells of one moment to their own keys", not ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).sequence:find("Frost Nova", 1, true)
  and not ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).sequence:find("Ice Lance", 1, true))
press("Frost Nova"); foe.inMelee = false; look()
check("frozen: not Ice Lance yet, it would break the ice", ring() == "Frostbolt" and why():find("walk back", 1, true) ~= nil, ring() .. " " .. why())
check("the plan: Ice Lance right behind it", nextText(ns.Panel.frame):find("^Ice Lance") ~= nil, nextText(ns.Panel.frame))
M.P.cast = { id = id["Frostbolt"], from = M.now, ends = M.now + 2.5 }; M.fire("UNIT_SPELLCAST_START", "player", "g", id["Frostbolt"]); look(2)
check("while you cast it: Ice Lance is next", ring() == "Ice Lance", ring())
M.P.cast = nil; press("Frostbolt", 0.3); check("and just after", ring() == "Ice Lance", ring())
press("Ice Lance"); check("then Ice Lance waits", ring() ~= "Ice Lance", ring())
M.P.cooldowns[id["Ice Lance"]] = nil; look(6)
check("never on an enemy that is not frozen", ring() ~= "Ice Lance", ring())
M.P.lit = { [id["Ice Lance"]] = true }; look()
check("unless the game lights it up", ring() == "Ice Lance", ring())
M.P.lit = nil; look()
over()
-- both in one moment: the Frostbolt that ended as Frost Nova went off
foe = fresh({ inMelee = true }); press("Frostbolt"); T.cast(id["Frostbolt"]); press("Frost Nova"); foe.inMelee = false; look()
check("Frost Nova at the end of a Frostbolt: still in the ice", ring() == "Frostbolt" and why():find("stuck in the ice", 1, true) ~= nil, ring() .. " " .. why())
over()
foe = fresh({ inMelee = true }); press("Frostbolt"); dry()
check("low mana, a normal enemy: no Frost Nova, the first wand shot would break it", ring() == "Shoot", ring())
over()
-- two enemies, alone
fresh(); press("Frostbolt")
check("one enemy: nothing about Polymorph", line():find("Polymorph", 1, true) == nil, line())
enemy(); press("Frostbolt")
check("two enemies: Polymorph for the other one", ns.C.lastState:enemies() == 2 and line():find("cast Polymorph on the other", 1, true) ~= nil, line())
press("Polymorph"); check("...then leave the sheep alone", line():find("wakes the sheep", 1, true) ~= nil, line())
enemy(); look(); check("...and nothing more about it", line():find("Polymorph", 1, true) == nil, line())
over()
fresh({ kind = "Undead" }); press("Frostbolt")
M.P.plates = { nameplate1 = { name = "Ghoul", level = 24, hostile = true, guid = "Ghoul-1", threat = 3 }, nameplate2 = { name = "Ghoul", level = 24, hostile = true, guid = "Ghoul-2", threat = 3 } }
for unit in pairs(M.P.plates) do M.fire("NAME_PLATE_UNIT_ADDED", unit) end
look(1); check("an undead one: nothing about Polymorph", ns.C.lastState:enemies() == 2 and line():find("Polymorph", 1, true) == nil, ns.C.lastState:enemies() .. " " .. line())
M.P.plates = nil; for i = 1, 2 do M.fire("NAME_PLATE_UNIT_REMOVED", "nameplate" .. i) end
over()

login("Frost", 33)
fresh({ inMelee = true }); press("Frostbolt"); press("Frost Nova"); press("Frostbolt", 0.2); press("Ice Lance")
press("Fire Blast")   -- not again for 8 seconds
check("next to you again, no Frost Nova: Cone of Cold to get away", ring() == "Cone of Cold" and why():find("slows it", 1, true) ~= nil, ring() .. " " .. why())
over()
M.P.group = true; fresh({ inMelee = true }); look()
check("in a group the tank goes first", why():find("let the tank hit it first", 1, true) ~= nil, why())
press("Frostbolt")
check("...and no Frost Nova there", ring() == "Frostbolt", ring())
M.P.plates = {}
for i = 1, 3 do M.P.plates["nameplate" .. i] = { name = "Rat", level = 30, hostile = true, guid = "Rat-" .. i, fighting = true }; M.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
look()
check("a group against many: Cone of Cold", ns.C.lastState:enemies() >= 3 and ring() == "Cone of Cold" and why():find("Three or more", 1, true) ~= nil, ns.C.lastState:enemies() .. " " .. ring())
press("Cone of Cold"); check("then Blizzard", ring() == "Blizzard", ring())
M.P.plates, M.P.group = nil, nil; for i = 1, 3 do M.fire("NAME_PLATE_UNIT_REMOVED", "nameplate" .. i) end
over()

login("Frost", 50)
fresh({ elite = true })
round("elite at 50: Ice Barrier, five Frostbolts, Cone of Cold", 8, "Ice Barrier > Frostbolt > Frostbolt > Frostbolt > Frostbolt > Frostbolt > Cone of Cold > Frostbolt")
dry()
check("almost no mana on an elite: Evocation", ring() == "Evocation", ring())
over()
foe = fresh({ elite = true, inMelee = true }); press("Frostbolt"); press("Frost Nova"); look(9); M.P.cooldowns[id["Evocation"]] = nil; dry()
check("low mana, next to you and no Frost Nova: no Evocation", ring() == "Shoot", ring())
M.P.cooldowns[id["Frost Nova"]], M.P.mana = nil, 200; look(20)
check("...with Frost Nova: freeze it for Evocation", ring() == "Frost Nova" and why():find("then cast Evocation", 1, true) ~= nil, ring() .. " " .. why())
press("Frost Nova")
check("...and then Evocation, from a few steps away", ring() == "Evocation" and why():find("walk back", 1, true) ~= nil, ring() .. " " .. why())
over()
M.P.group = true; foe = fresh({ elite = true }); tanked(foe); M.advance(60); M.P.mana = 800; look(1); press("Frostbolt")
check("in a group at half mana: Frostbolt, not a new Ice Barrier", ring() == "Frostbolt", ring())
M.P.group = nil; over()
fresh(); look()
look(60); check("Ice Barrier again before a pull once it runs out", ring() == "Ice Barrier", ring())
press("Ice Barrier"); press("Frostbolt"); dry()
check("a normal enemy: the wand ends it, Evocation waits", ring() == "Shoot", ring())
over()
-- points in another order: what you lack is not advised, what you have is
talents({ ["Improved Frostbolt"] = 5, ["Winter's Chill"] = 3 }); look(3)
check("three points in Winter's Chill: nine Frostbolts, not five", (function()
  fresh({ elite = true }); press("Ice Barrier")
  for _ = 1, 5 do press("Frostbolt") end
  local after5 = ring()
  for _ = 1, 4 do press("Frostbolt") end
  return after5 ~= "Cone of Cold" and ring() == "Cone of Cold"
end)(), ring())
over()

-- Frost: which armor, and buffs for friends
M.P.buffs = { ["Mage Armor"] = true }; M.fire("UNIT_AURA", "player"); look(2)
check("alone: Ice Armor, also when Mage Armor is on", family("armor").pick == "Ice Armor" and missing(ns):find("Better: Ice Armor", 1, true) ~= nil, missing(ns))
check("no Arcane Intellect: said", missing(ns):find("No Arcane Intellect", 1, true) ~= nil, missing(ns))
M.P.group = true; look(2)
check("in a group: Mage Armor", family("armor").pick == "Mage Armor" and missing(ns):find("Better", 1, true) == nil, missing(ns))
M.P.group = nil
M.P.buffs = { ["Ice Armor"] = true, ["Arcane Brilliance"] = true }; M.fire("UNIT_AURA", "player"); look(2)
check("Arcane Brilliance from another Mage is just as good", missing(ns):find("Intellect", 1, true) == nil, missing(ns))
local friend = { class = "PRIEST", level = 50, player = true, hostile = false, name = "Friend", guid = "Player-7", buffs = {} }
target(friend); look()
check("a friend with mana: Arcane Intellect", ring() == "Arcane Intellect", ring())
friend.buffs = { ["Arcane Brilliance"] = true }; look(3)
check("...not when he has Arcane Brilliance", ring() ~= "Arcane Intellect", ring())
friend.buffs, friend.class = {}, "WARRIOR"; look(3)
check("...and not a Warrior", ring() ~= "Arcane Intellect", ring())
target(nil)

-- the goals after a fight
check("tip: Ice Lance on what is not frozen", tip({ castCount = { ["Ice Lance"] = 4, Frostbolt = 3 } }):find("weak on an enemy that is not frozen", 1, true) ~= nil)
check("tip: frozen, but no Ice Lance", tip({ castCount = { ["Frost Nova"] = 1, Frostbolt = 5 } }):find("did not use Ice Lance", 1, true) ~= nil)
check("tip: no Frost Nova in a long fight", tip({ castCount = { Frostbolt = 5 } }):find("Freeze it with Frost Nova", 1, true) ~= nil)
-- a goal only for what the ring did ask, and what was possible
check("tip: Evocation, while it was ready", tip({ castCount = { ["Frost Nova"] = 1, ["Ice Lance"] = 1 }, elite = true, duration = 40, endPct = 5 }):find("cast Evocation", 1, true) ~= nil)
check("...not for a normal enemy", tip({ castCount = { ["Frost Nova"] = 1, ["Ice Lance"] = 1, Shoot = 1 }, duration = 40, endPct = 5 }) == "")
-- after it, with little mana: Evocation while it is ready, else the water
M.P.mana = 700; look(3)
local function rest() for _, item in ipairs(ns.C.lastView.missing) do if item.text:find("^Mana") then return item end end return {} end
check("little mana after a fight: Evocation", rest().spell == "Evocation" and rest().use == nil, rest().hint)
T.cast(id["Evocation"]); M.P.cooldowns[id["Evocation"]] = M.now + 480
M.P.mana = 700; look(3)
check("...on cooldown: drink, and no word about it", rest().spell == nil and rest().use == "rest" and rest().hint == "Drink your own water before the next pull.", rest().hint)
M.P.mana = 2000; T.cast(id["Frost Nova"]); look(3)
check("...nor two minutes after the last one", tip({ castCount = { ["Frost Nova"] = 1, ["Ice Lance"] = 1 }, elite = true, duration = 40, endPct = 5 }) == "")
check("it died in the ice at once: no tip about Ice Lance", tip({ castCount = { ["Frost Nova"] = 1, Frostbolt = 5 } }) == "")
check("the ring never asked for the wand: no tip about it", tip({ castCount = { ["Frost Nova"] = 1, ["Ice Lance"] = 1, Frostbolt = 5 }, endPct = 40 }) == "")
check("tip: two enemies and no Polymorph", tip({ castCount = { ["Frost Nova"] = 1, ["Ice Lance"] = 1 }, targets = 2 }):find("Polymorph on one", 1, true) ~= nil)
check("a good fight: no tip", tip({ castCount = { ["Frost Nova"] = 1, ["Ice Lance"] = 1, Frostbolt = 5, Shoot = 1 } }) == "")

-- out of water and food: conjure, not buy
login("Frost", 28)
M.P.bag = { { id = 2589, count = 12, class = 7, sub = 5, name = "Linen Cloth", min = 1 } }
look(3)
local function rowHint(label)
  for _, r in ipairs(ns.Journey.frame.rows) do if r.shown and r.label.text == label then return rawget(r, "hint") or "" end end
  return ""
end
check("out of water: cast Conjure Water, not buy", rowHint("Out of water"):find("^Cast Conjure Water") ~= nil, rowHint("Out of water"))
check("out of food: cast Conjure Food", rowHint("Out of food"):find("^Cast Conjure Food") ~= nil, rowHint("Out of food"))
M.P.bag = nil; look(3)
check("no gem in the bag: conjure one", journey(ns):find("No mana gem", 1, true) ~= nil, journey(ns))
fresh({ elite = true }); press("Frostbolt"); dry()
check("low mana, no gem in the bags: not the gem", ring() == "Evocation", ring())
M.P.items[5514] = 1; look(1)
check("low mana with a gem: the gem first", ring() == "Mana Gems", ring())
over()

---------------------------------------------------------------------------
-- Which spec, by your talents: Arcane before, Frost from now on
---------------------------------------------------------------------------
talents(pointsOf("Arcane", 1, 28)); look(3)
check("points of the Arcane build: Arcane", ns.C.profile.spec == "Arcane", ns.C.profile.spec)
for level = 12, 60 do
  talents(pointsOf("Arcane", 1, 28)); look(3)
  talents(pointsOf("Frost", 1, level)); look(3)
  if ns.C.profile.spec ~= "Frost" or not ns.C.talentState.build.name:find("Frost leveling", 1, true) then
    check("respec from Arcane to Frost at level " .. level, false, ns.C.profile.spec .. " " .. ns.C.talentState.build.name)
  end
end
check("after that respec the Frost build is the one to follow", ns.C.talentState.build.name:find("Frost leveling", 1, true) ~= nil)
for _, build in ipairs({ 2, 3 }) do
  talents(pointsOf("Frost", build, 60)); look(3)
  check("a Frost build for level 60 is Frost too: " .. build, ns.C.profile.spec == "Frost", ns.C.profile.spec)
end
local PREREQUISITE = { ["Fingers of Frost"] = "Ice Lance", ["Ice Barrier"] = "Cold Snap" }
local ROWS = { ["Precision"] = 1, ["Improved Frostbolt"] = 1, ["Frost Warding"] = 1, ["Ice Shards"] = 2, ["Frostbite"] = 2, ["Permafrost"] = 2, ["Improved Frost Nova"] = 2,
  ["Frost Channeling"] = 3, ["Improved Blizzard"] = 3, ["Ice Lance"] = 3, ["Arctic Reach"] = 4, ["Ice Block"] = 4, ["Shatter"] = 4,
  ["Improved Cone of Cold"] = 5, ["Cold Snap"] = 5, ["Fingers of Frost"] = 5, ["Winter's Chill"] = 6, ["Ice Barrier"] = 7 }
local _, frost = pointsOf("Frost", 1, 60)
for i, build in ipairs(ns.C.buildsFor(frost)) do
  local spent, has, bad = 0, {}, nil
  for point, step in ipairs(build.order) do
    local row, needs = ROWS[step.name], PREREQUISITE[step.name]
    if row and spent < 5 * (row - 1) or needs and not has[needs] then bad = bad or (point + 9 .. " " .. step.name) end
    if row then spent = spent + 1 end
    has[step.name] = true
  end
  check("the game allows every point of Frost build " .. i .. " in this order", bad == nil, bad)
end

---------------------------------------------------------------------------
-- Arcane
---------------------------------------------------------------------------
login("Arcane", 28)
local lv = ns.Engine.decodeBuild(ns.C.profile.builds[1].link, "MAGE", ns.TalentLinks)
local function at(level) return lv[level - 9].name end
check("the leveling link takes the talents where the milestones say", at(15) == "Missile Barrage" and at(20) == "Arcane Blast" and at(27) == "Arcane Wrath" and at(42) == "Arcane Power"
  and at(57) == "Pyroblast" and at(58) == "Heating Up")
fresh()
round("28: Frostbolt, Arcane Wrath, the round of three, Arcane Missiles, Fire Blast, the wand", 9,
  "Frostbolt > Arcane Wrath > Arcane Blast > Arcane Blast > Arcane Blast > Arcane Wrath > Arcane Missiles > Fire Blast > Shoot")
over()

login("Arcane", 16)
foe = fresh(); for _ = 1, 4 do press("Frostbolt") end; press("Fire Blast"); foe.inMelee = true; look()
check("16: it reached you, Frost Nova", ring() == "Frost Nova", ring())
press("Frost Nova"); check("...then a cast, not the wand that breaks the ice", ring() == "Frostbolt", ring())
press("Frostbolt"); foe.inMelee = false; check("...and then the wand", ring() == "Shoot", ring())
over()

login("Arcane", 22)
M.P.group = true; foe = fresh(); look()
check("in a group: Arcane Blast once the tank has it", why():find("Then Arcane Blast", 1, true) ~= nil, why())
tanked(foe); check("...and that is what comes", ring() == "Arcane Blast", ring())
M.P.group = nil; over(); look(20)
foe = fresh(); press("Frostbolt")
check("Arcane Blast counts the round", ring() == "Arcane Blast" and why():find("1 of 3", 1, true) ~= nil, why())
press("Arcane Blast"); check("...the second", why():find("2 of 3", 1, true) ~= nil, why())
press("Arcane Blast"); press("Arcane Blast"); press("Arcane Missiles", 5); press("Fire Blast")
check("then the wand, not a fourth Blast", ring() == "Shoot", ring())
look(12); check("stacks gone: a new round", ring() == "Arcane Blast" and why():find("1 of 3", 1, true) ~= nil or ring() == "Fire Blast", ring() .. " " .. why())
press("Arcane Blast"); press("Arcane Missiles", 3)
check("Missiles cast early: no Blast until the stacks drop", ring() ~= "Arcane Blast", ring())
enemy(); look()
check("a new enemy while the stacks are up: no new round yet", ring() ~= "Arcane Blast", ring())
M.P.lit = { [id["Arcane Missiles"]] = true }; look()
check("Arcane Missiles lights up: at once", ring() == "Arcane Missiles", ring())
M.P.lit = nil; over()

login("Arcane", 60, { build = 2 })
M.P.group = true; foe = fresh({ elite = true }); look()
check("60: pull with Pyroblast, after the tank", ring() == "Pyroblast" and why():find("let the tank", 1, true) ~= nil, ring() .. " " .. why())
tanked(foe); check("...also at the moment the tank has it", ring() == "Pyroblast" and why():find("The tank has it", 1, true) ~= nil, ring() .. " " .. why())
round("60 in a group: three stacks, Arcane Power, then Arcane Wrath without a cast time", 9,
  "Pyroblast > Fire Blast > Arcane Blast > Arcane Blast > Arcane Blast > Arcane Power > Fire Blast > Presence of Mind > Arcane Wrath")
look(3); check("two Fire Blasts: no Pyroblast yet", ring() == "Fire Blast", ring())
press("Fire Blast"); check("three: Pyroblast", ring() == "Pyroblast", ring())
press("Pyroblast")
check("never two Pyroblasts in a row", ring() ~= "Pyroblast", ring())
check("in a group at 60 the ring never stops the Blasts: no tip", tip({ castCount = { ["Arcane Blast"] = 12, ["Arcane Power"] = 1, ["Arcane Wrath"] = 1 }, endPct = 20 }) == "")
local calm = { ["Pyroblast"] = 1, ["Fire Blast"] = 2, ["Arcane Blast"] = 3, ["Arcane Power"] = 1 }
check("a weak enemy died before the four stacks: Arcane Wrath was not forgotten", tip({ castCount = calm }) == "", tip({ castCount = calm }))
calm["Arcane Blast"] = 6
check("...after them it was", tip({ castCount = calm }):find("did not use Arcane Wrath", 1, true) ~= nil, tip({ castCount = calm }))
M.P.group = nil; over()
local dear = { castCount = { ["Arcane Wrath"] = 2, ["Arcane Missiles"] = 1 }, casts = { { name = "Arcane Missiles", count = 1, mana = 300 } }, manaMax = 2000 }
dear.endPct = 18; check("a dear spell the ring asked for ended the mana: no word about the wand", tip(dear) == "", tip(dear))
dear.endPct = 5; check("...cast on when it was low already: the wand", tip(dear):find("let your wand finish", 1, true) ~= nil, tip(dear))
look(2); check("Arcane wears Mage Armor, also alone", family("armor").pick == "Mage Armor", family("armor").pick)
check("tip: too many Arcane Blasts", tip({ castCount = { ["Arcane Blast"] = 7, ["Arcane Missiles"] = 1 }, endPct = 20 }):find("each one costs more", 1, true) == nil
  and tip({ castCount = { ["Arcane Blast"] = 8, ["Arcane Missiles"] = 1 }, endPct = 20 }):find("each one costs more", 1, true) ~= nil)

---------------------------------------------------------------------------
-- Fire
---------------------------------------------------------------------------
login("Fire", 60, { build = 3 })
M.P.group = true; fresh({ elite = true })
round("60 in a group: Pyroblast, five Scorches, Combustion, Fire Blast, one Arcane Blast, Fireball", 10,
  "Pyroblast > Scorch > Scorch > Scorch > Scorch > Scorch > Combustion > Fire Blast > Arcane Blast > Fireball")
look(4); press("Fire Blast"); check("two Fire Blasts: not yet", ring() ~= "Pyroblast", ring())
look(5); press("Fire Blast"); check("three Fire Blasts: Pyroblast", ring() == "Pyroblast", ring())
press("Pyroblast"); look(5); press("Fire Blast"); check("one Fire Blast after it: not again", ring() ~= "Pyroblast", ring()); check("Scorch again before the five run out", ring() == "Scorch" and why():find("Refresh", 1, true) ~= nil, ring() .. " " .. why())
M.P.group = nil; over()
check("many enemies: no tip about Scorch or Fire Blast", tip({ castCount = { Flamestrike = 2, ["Arcane Explosion"] = 5, ["Frost Nova"] = 1 }, elite = true, targets = 3, duration = 40 }) == "")
login("Fire", 60, { build = 4 })
fresh({ elite = true }); for _ = 1, 6 do press("Scorch") end; press("Fire Blast")
check("the build with Frost: Frostfire Bolt instead of Fireball", ring() == "Frostfire Bolt" and why():find("Fingers of Frost on you? Then press Ice Lance", 1, true) ~= nil, ring() .. " " .. why())
local none = function() end
local onBar = false
for _, entry in ipairs(ns.Engine.bars(ns.C.profile, ns.C.lastState, { macro = none, book = none, item = none }).fight) do onBar = onBar or entry.label == "Ice Lance" end
check("...and its Ice Lance is on the bar", onBar)
over()
login("Fire", 50)
M.P.group = true; foe = fresh(); press("Pyroblast"); M.P.plates = {}
for i = 1, 3 do M.P.plates["nameplate" .. i] = { name = "Rat", level = 50, hostile = true, guid = "Bat-" .. i, fighting = true }; M.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
look(); round("a group against many: Flamestrike, Blast Wave, Cone of Cold, Arcane Explosion", 4, "Flamestrike > Blast Wave > Cone of Cold > Arcane Explosion")
M.P.plates, M.P.group = nil, nil; for i = 1, 3 do M.fire("NAME_PLATE_UNIT_REMOVED", "nameplate" .. i) end
over()
foe = fresh(); look()
check("a normal enemy: Frostfire Bolt, no slow Pyroblast", ring() == "Frostfire Bolt", ring())
round("50: Frostfire Bolt, two Arcane Blasts, Arcane Missiles, Fire Blast, then Scorch when it is close", 5,
  "Frostfire Bolt > Arcane Blast > Arcane Blast > Arcane Missiles > Fire Blast")
foe.inMelee = true; press("Frost Nova"); M.P.cooldowns[id["Cone of Cold"]] = M.now + 60; look()
check("close: Scorch", ring() == "Scorch", ring())
foe.inMelee = false; look(); check("far away: Fireball", ring() == "Fireball", ring())
over()

---------------------------------------------------------------------------
-- All three
---------------------------------------------------------------------------
for _, spec in ipairs({ "Frost", "Arcane", "Fire" }) do
  login(spec, 60)
  fresh(); press("Fireball")
  local s = setmetatable({ targetCasting = true }, { __index = ns.C.lastState })
  check(spec .. ": an enemy that casts: Counterspell", ns.Engine.next(ns.C.profile, s).key == "Counterspell")
  over()
end
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
check("no tick error", ns.C.lastError == nil, ns.C.lastError)
