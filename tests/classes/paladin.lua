-- What the Paladin guide promises: the round of each specialization, and which Blessing, Aura and
-- Seal in each situation, for you and for each kind of friend.
local T = ...
local M, check, tick, target, cast = T.M, T.check, T.tick, T.target, T.cast
local DATA = {}
assert(loadfile("ClassCoach/Data/Spells.lua"))("ClassCoach", DATA)
local SPELLS = DATA.SpellData.PALADIN
local ID = {}
for name, spell in pairs(SPELLS) do ID[name] = spell.ids[1] end
local MIGHT, KINGS, WIS = "Blessing of Might", "Blessing of Kings", "Blessing of Wisdom"
local DEVOTION, THORNS, CONCENTRATION = "Devotion Aura", "Retribution Aura", "Concentration Aura"

-- A Paladin who knows what the trainer teaches up to his level.
--   o: talents = { [name] = points }, spells = { the spells of those talents }, buffs, group, mana (%), speed, hands ("two", "shield"), kills
local game
local function login(spec, level, o)
  o = o or {}
  local spells, book = {}, {}
  local function learn(name) spells[ID[name]] = { name = name, cost = 20 }; book[#book + 1] = ID[name] end
  for name, spell in pairs(SPELLS) do if not spell.talent and (spell.level or 99) <= level then learn(name) end end
  for _, name in ipairs(o.spells or {}) do learn(name) end
  local hands = o.hands == "two" and { [16] = 1 } or o.hands == "shield" and { [16] = 2, [17] = 3 } or {}
  M.player({ class = "PALADIN", className = "Paladin", level = level, mana = (o.mana or 100) * 100, maxMana = 10000, spells = spells, book = book, equipped = hands })
  M.P.itemClass = { [1] = { 2, 5 }, [2] = { 2, 4 }, [3] = { 4, 6 } }
  M.readable.mana = true
  M.P.swingSpeed, M.P.buffs, M.P.group = o.speed or 3.6, o.buffs or {}, o.group
  M.P.unusable = { [ID["Hammer of Wrath"]] = true }   -- the enemy is healthy
  M.P.tree = {}
  for _, name in ipairs({ "Improved Judgement", "Unsealed Wrath", "Shieldsworn", "Improved Righteous Fury", "Purifying Power" }) do
    table.insert(M.P.tree, { name = name, max = 3, rank = o.talents and o.talents[name] or 0 })
  end
  M.P.actions, M.P.bindings = {}, {}
  for i, name in ipairs({ MIGHT, KINGS, WIS, DEVOTION, THORNS }) do M.P.actions[i] = ID[name] end
  if not game then ClassCoachDB, ClassCoachCharDB = nil, {}; game = T.load(nil, "ClassCoach/Profiles/Paladin.lua") end
  local ns = game
  -- one addon for all of them: a new one for each would leave the old ones running beside it. So this one forgets.
  local tracker = ns.C.tracker
  for field, value in pairs(ns.Tracker.new()) do if type(value) == "table" then tracker[field] = value end end
  tracker.fight, tracker.last, tracker.lastMiss = nil, nil, nil
  ns.C.swingSpeed, ns.C.swingWeapon = nil, nil
  target(nil)
  SlashCmdList.CLASSCOACH("spec " .. spec)
  M.fire("PLAYER_LEVEL_UP", level); M.fire("SPELLS_CHANGED"); M.fire("PLAYER_EQUIPMENT_CHANGED"); M.fire("GROUP_ROSTER_UPDATE")
  M.fire("PLAYER_TALENT_UPDATE"); M.fire("UNIT_AURA", "player"); M.advance(2); tick(ns)
  return ns
end
local function look(ns, seconds) M.advance(seconds or 0.1); return tick(ns) end
local function family(ns, id)
  for _, f in ipairs(ns.Engine.choices(ns.C.profile, ns.C.lastState)) do if f.id == id then return f end end
  return {}
end
local function missing(ns) local out = {} for _, item in ipairs(ns.C.lastView.missing) do out[#out + 1] = item.text end return table.concat(out, " | ") end
local function wear(ns, buffs) M.P.buffs = buffs; M.fire("UNIT_AURA", "player"); look(ns) end
local function lit(ns) return ns.BarGlow.slot and M.P.actions[ns.BarGlow.slot] end
local function set(...) local out = {} for _, name in ipairs({ ... }) do out[name] = { left = 1800, lasts = 3600 } end return out end

---------------------------------------------------------------------------
-- The Blessing on yourself: every row of the table
---------------------------------------------------------------------------
-- spec, level, situation, the pick, what is as good, what is not
local ON_YOU = {
  { "Retribution", 4, {}, MIGHT }, { "Protection", 13, {}, MIGHT }, { "Holy", 13, {}, MIGHT }, { "Holy", 13, { group = true }, MIGHT },
  { "Retribution", 14, {}, MIGHT, { WIS } }, { "Retribution", 20, {}, MIGHT, { KINGS, WIS } }, { "Retribution", 39, {}, MIGHT, { KINGS, WIS } },
  { "Retribution", 40, {}, KINGS, { MIGHT, WIS } }, { "Retribution", 60, {}, KINGS, { MIGHT, WIS } },
  { "Retribution", 30, { dry = 10 }, WIS, { MIGHT, KINGS } }, { "Retribution", 45, { dry = 10 }, WIS, { MIGHT, KINGS } }, { "Retribution", 13, { dry = 10 }, MIGHT },
  { "Retribution", 18, { group = true }, MIGHT, { WIS } }, { "Retribution", 20, { group = true }, KINGS, { MIGHT, WIS } }, { "Retribution", 50, { group = true, dry = 10 }, KINGS },
  { "Protection", 19, {}, MIGHT, { WIS } }, { "Protection", 19, { group = true }, MIGHT, { WIS } }, { "Protection", 20, {}, KINGS, { WIS }, { MIGHT } },
  { "Protection", 45, { group = true, dry = 10 }, KINGS, { WIS }, { MIGHT } }, { "Protection", 45, { dry = 80 }, KINGS, {}, { MIGHT, WIS } },
  { "Holy", 14, { group = true }, WIS, {}, { MIGHT } }, { "Holy", 25, { group = true }, WIS, { KINGS }, { MIGHT } }, { "Holy", 60, { group = true }, WIS, { KINGS } },
  { "Holy", 16, {}, MIGHT, { WIS } }, { "Holy", 20, {}, KINGS, { WIS }, { MIGHT } }, { "Holy", 60, {}, KINGS, { WIS } },
}
for _, row in ipairs(ON_YOU) do
  local spec, level, o, pick, fine, wrong = unpack(row)
  local tag = ("%s %d%s%s: "):format(spec, level, o.group and " in a group" or " alone", o.dry and ", last fight ended at " .. o.dry .. "% mana" or "")
  local ns = login(spec, level, { group = o.group, buffs = set(DEVOTION) })
  ns.C.tracker.last = o.dry and { endPct = o.dry } or nil
  look(ns)
  local f = family(ns, "blessing")
  check(tag .. pick, f.pick == pick and f.ok == false and missing(ns):find("No Blessing", 1, true) ~= nil, tostring(f.pick) .. " " .. missing(ns))
  for _, key in ipairs({ pick, unpack(fine or {}) }) do
    wear(ns, set(DEVOTION, key))
    check(tag .. key .. " on is right", family(ns, "blessing").ok == true and not missing(ns):find("Blessing", 1, true), missing(ns))
  end
  for _, key in ipairs(wrong or {}) do
    wear(ns, set(DEVOTION, key))
    check(tag .. key .. " on: a better one", missing(ns):find("Better: " .. pick, 1, true) ~= nil, missing(ns))
  end
end

-- The checklist, the lit button and the page say the same
local ns = login("Protection", 24, { buffs = set(DEVOTION) })
local item
for _, one in ipairs(ns.C.lastView.missing) do if one.text == "No Blessing" then item = one end end
check("the checklist: which one and why", item and item.spell == KINGS and item.hint:find("stats 10% higher", 1, true) ~= nil, item and item.hint)
check("its button is lit", lit(ns) == ID[KINGS], tostring(lit(ns)))
SlashCmdList.CLASSCOACH("use")
local page = ns.Window.frame.pages.use
page.scripts.OnUpdate(page, 0.6)
local shown = page.families[1]
check("the page: the row for now", shown.rows[1].name.text == KINGS and shown.rows[1].now.text == "now" and shown.rows[2].now.text == "", shown.rows[1].now.text)
check("the page: what replaces it", shown.note.text:find("Freedom, Protection and Sacrifice replace it", 1, true) ~= nil, shown.note.text)
check("the page: Aura and Seal too", page.families[2].head.text == "Aura" and page.families[3].head.text == "Seal")
ns.Window.close()

-- Another Paladin's Blessing on you: the best one that is still missing
local function given(...) local out = set(DEVOTION) for _, name in ipairs({ ... }) do out[name] = { left = 1800, from = "party1" } end return out end
for _, row in ipairs({
  { "Retribution", 45, {}, { KINGS }, MIGHT }, { "Retribution", 30, {}, { MIGHT }, KINGS }, { "Retribution", 45, { group = true }, { KINGS, MIGHT }, WIS },
  { "Protection", 45, { group = true }, { KINGS }, MIGHT }, { "Protection", 45, { group = true, dry = 10 }, { KINGS }, WIS },
  { "Holy", 45, { group = true }, { WIS }, KINGS }, { "Holy", 45, { group = true }, { WIS, KINGS }, MIGHT },
  { "Protection", 60, { group = true }, { "Greater " .. KINGS }, MIGHT },
}) do
  local spec, level, o, from, pick = unpack(row)
  ns = login(spec, level, { group = o.group, buffs = given(unpack(from)) })
  ns.C.tracker.last = o.dry and { endPct = o.dry } or nil
  look(ns)
  check(("%s %d, %s from another Paladin: %s"):format(spec, level, table.concat(from, " and "), pick), family(ns, "blessing").pick == pick and missing(ns):find("No Blessing", 1, true) ~= nil,
    tostring(family(ns, "blessing").pick) .. " " .. missing(ns))
end
ns = login("Protection", 60, { buffs = set(DEVOTION, "Greater " .. KINGS) })
check("your own Greater Blessing of Kings is Kings", family(ns, "blessing").ok == true, missing(ns))
ns = login("Protection", 60, { buffs = set(DEVOTION) })
check("nobody is sent to the trainer for the Greater Blessings", not T.journey(ns):find("Greater", 1, true), T.journey(ns))

---------------------------------------------------------------------------
-- The Blessing for a friend
---------------------------------------------------------------------------
-- class, role, the choice at level 12, 16, 30, 50; a second table: when that one is taken (at 50)
local FRIENDS = {
  { "WARRIOR", "TANK", MIGHT, MIGHT, KINGS, KINGS, MIGHT }, { "WARRIOR", nil, MIGHT, MIGHT, KINGS, KINGS, MIGHT }, { "DRUID", "TANK", MIGHT, MIGHT, KINGS, KINGS, MIGHT },
  { "PRIEST", "HEALER", nil, WIS, WIS, WIS, KINGS }, { "PRIEST", nil, nil, WIS, WIS, WIS, KINGS }, { "SHAMAN", "HEALER", nil, WIS, WIS, WIS, KINGS },
  { "ROGUE", nil, MIGHT, MIGHT, MIGHT, KINGS, MIGHT }, { "WARRIOR", "DAMAGER", MIGHT, MIGHT, MIGHT, KINGS, MIGHT },
  { "HUNTER", nil, nil, WIS, KINGS, KINGS, WIS }, { "HUNTER", "DAMAGER", nil, WIS, KINGS, KINGS, WIS },
  { "MAGE", nil, nil, WIS, WIS, WIS, KINGS }, { "WARLOCK", "DAMAGER", nil, WIS, WIS, WIS, KINGS },
  { "SHAMAN", nil, MIGHT, MIGHT, KINGS, KINGS, MIGHT }, { "DRUID", "DAMAGER", MIGHT, MIGHT, KINGS, KINGS, MIGHT }, { "PALADIN", nil, MIGHT, MIGHT, KINGS, KINGS, MIGHT },
}
for _, spec in ipairs({ "Retribution", "Protection", "Holy" }) do
  for i, level in ipairs({ 12, 16, 30, 50 }) do
    ns = login(spec, level, { buffs = set(DEVOTION, MIGHT) })
    for _, row in ipairs(FRIENDS) do
      local want = row[2 + i]
      local who = { name = "Secret", player = true, hostile = false, class = row[1], role = row[2], level = level, guid = "Player-1", buffs = {} }
      local tag = ("%s %d, a %s (%s): "):format(spec, level, row[1], tostring(row[2]))
      target(who); look(ns)
      local name = tick(ns).name.text
      check(tag .. tostring(want), want == nil and not name:find("Blessing", 1, true) or name == want, name)
      if level == 50 then
        who.buffs[want] = { left = 900, from = "party2" }; look(ns)
        check(tag .. "that one taken: " .. row[7], tick(ns).name.text == row[7], tick(ns).name.text)
      end
      if row[1] == "HUNTER" then
        who.buffs = {}
        for _, key in ipairs({ KINGS, WIS }) do who.buffs[key] = { left = 900, from = "party2" } end
        look(ns)
        check(tag .. "never Might", tick(ns).name.text ~= MIGHT, tick(ns).name.text)
      end
    end
    target(nil)
  end
end
ns = login("Retribution", 30, { group = true, buffs = set(THORNS, KINGS) })
M.P.party = { { name = "A", class = "MAGE", level = 30, guid = "Player-2", buffs = {} }, { name = "B", class = "ROGUE", level = 30, guid = "Player-3", buffs = {} } }
M.fire("GROUP_ROSTER_UPDATE"); look(ns, 3)
check("your group: how many have none", missing(ns) == "Group: 2 without Blessing", missing(ns))
M.P.party = nil

---------------------------------------------------------------------------
-- The Aura
---------------------------------------------------------------------------
for _, row in ipairs({
  { "Retribution", 10, {}, DEVOTION }, { "Protection", 15, {}, DEVOTION }, { "Holy", 15, { group = true }, DEVOTION },
  { "Retribution", 16, {}, THORNS, { DEVOTION } }, { "Retribution", 40, { group = true }, THORNS, { DEVOTION, "Fire Resistance Aura" }, { CONCENTRATION } },
  { "Protection", 16, {}, THORNS, { DEVOTION } }, { "Protection", 60, { group = true }, THORNS, { DEVOTION, "Shadow Resistance Aura" } },
  { "Retribution", 30, { elite = true }, DEVOTION, { THORNS } }, { "Protection", 30, { elite = true }, DEVOTION, { THORNS } }, { "Retribution", 30, { elite = true, group = true }, THORNS },
  { "Holy", 20, { group = true }, DEVOTION, {}, { THORNS } }, { "Holy", 30, { group = true }, DEVOTION, { CONCENTRATION }, { THORNS } },
  { "Holy", 40, { group = true }, DEVOTION, { "Frost Resistance Aura", "Fire Resistance Aura", "Shadow Resistance Aura" } }, { "Holy", 30, {}, THORNS, { DEVOTION } },
}) do
  local spec, level, o, pick, fine, wrong = unpack(row)
  local tag = ("%s %d%s%s, Aura: "):format(spec, level, o.group and " in a group" or " alone", o.elite and ", an elite" or "")
  ns = login(spec, level, { group = o.group })
  if o.elite then target({ name = "Ogre", level = level, hostile = true, elite = true, guid = "Creature-1" }); look(ns) end
  check(tag .. pick, family(ns, "aura").pick == pick and family(ns, "aura").ok == false, tostring(family(ns, "aura").pick))
  if not o.elite then check(tag .. "the checklist says so", missing(ns):find("No Aura", 1, true) ~= nil, missing(ns)) end
  for _, key in ipairs({ pick, unpack(fine or {}) }) do wear(ns, { [key] = true }); check(tag .. key .. " on is right", family(ns, "aura").ok == true, missing(ns)) end
  for _, key in ipairs(wrong or {}) do wear(ns, { [key] = true }); check(tag .. key .. " on: a better one", family(ns, "aura").ok == false and missing(ns):find("Better: " .. pick, 1, true) ~= nil, missing(ns)) end
  target(nil)
end
ns = login("Retribution", 30, { group = true, buffs = { [THORNS] = { from = "party1" } } })
check("another Paladin has that Aura: yours is the other", family(ns, "aura").pick == DEVOTION, tostring(family(ns, "aura").pick))
wear(ns, { [THORNS] = { from = "party1" }, [DEVOTION] = true })
check("...and then all is well", family(ns, "aura").ok == true, missing(ns))

---------------------------------------------------------------------------
-- A fight, with the cooldowns the game would start
---------------------------------------------------------------------------
local enemies = 0
local function enemy(more)
  enemies = enemies + 1
  local e = { name = "Ogre", level = 40, hostile = true, guid = "Creature-9" .. enemies, kind = "Giant", threat = 3 }
  for k, v in pairs(more or {}) do e[k] = v end
  target(e)
  return e
end
local function go(name, seconds)
  local id = ID[name]
  cast(id)
  if name:find("^Seal") and not M.P.combat then
    for key in pairs(M.P.buffs) do if key:find("^Seal") then M.P.buffs[key] = nil end end
    M.P.buffs[name] = { left = 30, lasts = 30 }; M.fire("UNIT_AURA", "player")
  end
  local cooldown = ns.C.lastState:cooldown(name)
  if cooldown and cooldown > 0 then M.P.cooldowns[id] = M.now + cooldown end
  return look(ns, seconds or 1.5)
end
local function fight() M.P.combat = true; if M.P.target then M.P.target.inMelee = true end M.fire("PLAYER_REGEN_DISABLED"); look(ns) end
local function peace() M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); target(nil); look(ns, 1) end
local function ring() return tick(ns).name.text end
local function why() return tick(ns).why.text end
local function rings(what, want) check(what .. ": " .. want, ring() == want, ring() .. " / " .. why()) end
local function swing(times) for _ = 1, times do M.advance(M.P.swingSpeed); M.fire("PLAYER_SWING", M.P.swingSpeed, 0); look(ns) end end
-- presses what the ring says until it says `last`, and gives back the line
local function round(last)
  local line = {}
  for _ = 1, 12 do
    local name = ring()
    line[#line + 1] = name
    if name == last or not ID[name] then break end
    go(name, name:find("Judgement") and 0.1 or 1.5)
  end
  return table.concat(line, " > ")
end
local function plays(what, want) local line = round("Melee"); check(what, line == want, line) end

-- Retribution, a normal enemy
ns = login("Retribution", 3); enemy()
rings("level 3, the pull", "Seal of Righteousness")
go("Seal of Righteousness"); check("...then walk in and hit it", ring() == "Melee")
ns = login("Retribution", 12); enemy()
rings("level 12, the pull", "Seal of Righteousness")
go("Seal of Righteousness"); rings("the Seal is on", "Judgement"); fight()
plays("level 12: the round", "Judgement > Holy Strike > Melee")
M.advance(8.5); rings("Judgement is back, and nobody asks for the Seal again", "Judgement")
go("Judgement", 0.1); go("Holy Strike", 18); rings("the Seal runs out after 30 seconds", "Seal of Righteousness")
check("...and the ring says so", why():find("runs out", 1, true) ~= nil, why())
peace()

ns = login("Retribution", 30, { spells = { "Seal of Command" }, talents = { ["Improved Judgement"] = 2 } })
enemy(); go("Seal of Command"); fight()
check("Judgement and Holy Strike go together", why():find("together with Holy Strike", 1, true) ~= nil, why())
plays("level 30, a normal enemy: no Consecration", "Judgement > Holy Strike > Melee")
M.advance(7); rings("Improved Judgement: back after 8 seconds", "Judgement")
peace()
-- The game may call Judgement "not usable" while no Seal is on: the plan puts one on first
ns = login("Retribution", 30); M.P.unusable[ID["Judgement"]] = true; enemy(); look(ns)
local follows = {}
for k, st in ipairs(ns.C.lastView.chain) do follows[k] = st.label end
check("no Seal yet: Judgement is still in the plan", table.concat(follows, " > "):find("^Seal of Righteousness > Judgement") ~= nil, table.concat(follows, " > "))
ns = login("Retribution", 30, { mana = 60 }); enemy(); go("Seal of Righteousness"); fight()
plays("60% mana: no Consecration on one enemy", "Judgement > Holy Strike > Melee")
peace()
ns = login("Retribution", 30, { mana = 60 }); enemy(); go("Seal of Righteousness"); fight()
M.P.plates = { nameplate1 = M.P.target, nameplate2 = { name = "Ogre", hostile = true, guid = "Creature-2", threat = 3, level = 30 } }
M.fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); M.fire("NAME_PLATE_UNIT_ADDED", "nameplate2"); look(ns)
plays("two enemies: Consecration first", "Consecration > Judgement > Holy Strike > Melee")
M.P.plates = nil; peace()

-- Consecration on one enemy: spec, level, talents, mana (nil: the game hides it), elite, wanted
for _, row in ipairs({
  { "Retribution", 30, {}, 80, true, true }, { "Retribution", 30, {}, 60, true, false }, { "Retribution", 30, {}, 80, false, false }, { "Retribution", 30, {}, nil, true, false },
  { "Retribution", 60, { "Holy Shock" }, 60, true, true }, { "Retribution", 60, { "Holy Shock" }, 45, true, false },
  { "Protection", 45, {}, 60, true, true }, { "Protection", 45, {}, 45, true, false }, { "Protection", 45, {}, 80, false, false }, { "Protection", 45, {}, nil, true, false },
}) do
  local spec, level, spells, mana, elite, want = unpack(row)
  ns = login(spec, level, { spells = spells, hands = spec == "Protection" and "shield" or nil })
  enemy({ elite = elite }); fight()
  ns.C.lastState.manaPct = mana
  local seen
  for _, entry in ipairs(ns.C.profile.priority) do
    if entry.spell == "Consecration" and not entry.enemies then seen = entry.when(ns.C.lastState) and true or false end
  end
  check(("%s %d, %s%% mana, %s: Consecration %s"):format(spec, level, tostring(mana), elite and "an elite" or "a normal enemy", tostring(want)), seen == want, tostring(seen))
  peace()
end

-- which Seal: by weapon speed
ns = login("Retribution", 30, { spells = { "Seal of Command" }, speed = 2.9 }); enemy()
rings("a fast weapon", "Seal of Righteousness")
ns = login("Retribution", 30, { spells = { "Seal of Command" }, speed = 3.0 }); enemy()
rings("a slow weapon", "Seal of Command")
ns = login("Retribution", 60, { spells = { "Seal of Command", "Holy Shock" } }); enemy()
rings("the build with Holy Shock", "Seal of Righteousness")

-- the Crusader mark: only on a hard enemy, once
ns = login("Retribution", 30, { spells = { "Seal of Command" } }); enemy({ elite = true })
rings("an elite", "Seal of the Crusader")
go("Seal of the Crusader"); rings("...then", "Judgement"); fight()
check("...in the fight: it marks the enemy", why():find("marks", 1, true) ~= nil, why())
go("Judgement", 0.1); rings("marked: the damage Seal", "Seal of Command")
go("Seal of Command"); M.advance(12); look(ns)
check("the mark goes on once", ring() ~= "Seal of the Crusader" and not T.nextText(tick(ns)):find("Crusader", 1, true), ring() .. " > " .. T.nextText(tick(ns)))
peace()

-- undead and demons
ns = login("Retribution", 30); enemy({ kind = "Undead" })
rings("an undead: from far away", "Exorcism")
go("Exorcism"); fight(); check("...and again when it is ready", (function() round("Melee"); M.advance(14); look(ns); return round("Exorcism"):find("Exorcism", 1, true) ~= nil end)())
peace()
ns = login("Retribution", 30, { group = true }); enemy({ kind = "Demon" })
check("in a group no Exorcism before the tank", ring() ~= "Exorcism", ring())
ns = login("Retribution", 30); enemy({ kind = "Beast" })
check("never on a beast", not (ring() .. T.nextText(tick(ns))):find("Exorcism", 1, true))
ns = login("Retribution", 52); enemy({ kind = "Undead" }); go("Seal of Righteousness"); fight()
M.P.plates = { nameplate1 = M.P.target, nameplate2 = { name = "Ghoul", hostile = true, guid = "Creature-3", threat = 3, level = 50 } }
M.fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); M.fire("NAME_PLATE_UNIT_ADDED", "nameplate2"); look(ns)
rings("several undead", "Holy Wrath")
M.P.plates = nil; peace()

-- Unsealed Wrath, by real swings; Hammer of Wrath; low mana
local WRATH = { spells = { "Seal of Command" }, talents = { ["Unsealed Wrath"] = 1 } }
ns = login("Retribution", 45, WRATH); enemy(); go("Seal of Command"); fight()
round("Melee"); swing(2)
check("two swings: the Seal stays", ring() ~= "Seal of Righteousness", ring())
M.fire("PLAYER_SWING", 3.6, 2); look(ns); check("a ranged swing does not count", ring() ~= "Seal of Righteousness", ring())
swing(1); rings("three swings", "Seal of Righteousness"); check("...and why", why():find("Switch", 1, true) ~= nil, why())
go("Seal of Righteousness"); swing(1); rings("one swing with it: back", "Seal of Command")
M.P.unusable = nil; look(ns); rings("almost dead", "Hammer of Wrath")
peace()
ns = login("Retribution", 45, { spells = WRATH.spells, talents = WRATH.talents, speed = 2.4 }); enemy()
rings("a fast weapon: the other way round", "Seal of Righteousness")
ns = login("Retribution", 45, { spells = WRATH.spells }); enemy(); go("Seal of Command"); fight(); round("Melee"); swing(4)
check("without the talent: one Seal", ring() ~= "Seal of Righteousness", ring())
peace()
ns = login("Retribution", 45, WRATH); enemy(); go("Seal of Command"); fight(); round("Melee"); swing(3); peace(); M.advance(16); look(ns)
check("after a fight: the next pull starts with your damage Seal", ring() == "Seal of Command", ring())
enemy(); go("Seal of Command"); fight()
check("hits of the last fight do not count", ring() ~= "Seal of Righteousness", ring())
peace()
ns = login("Retribution", 45, { spells = WRATH.spells, talents = WRATH.talents, mana = 35 }); enemy(); go("Seal of Command"); fight(); round("Melee"); swing(3)
check("mana for one Seal only: no switch", ring() ~= "Seal of Righteousness", ring())
peace()
ns = login("Retribution", 45, { spells = WRATH.spells, talents = WRATH.talents, mana = 15 }); enemy({ elite = true }); go("Seal of Righteousness"); fight()
check("little mana: the Seal that is on runs out first", not ring():find("^Seal"), ring())
peace()
-- a hard enemy while the switch waits for its hit
ns = login("Retribution", 45, WRATH); enemy({ elite = true }); go("Seal of Command"); fight()
M.P.cooldowns[ID["Judgement"]] = M.now + 12; round("Melee"); swing(3); rings("before the mark: the switch", "Seal of Righteousness")
go("Seal of Righteousness", 0.5); M.P.cooldowns[ID["Judgement"]] = nil; look(ns)
check("the mark waits for that hit", ring() ~= "Seal of the Crusader", ring())
swing(1); rings("...and comes after it", "Seal of the Crusader")
peace()
ns = login("Retribution", 45, WRATH); enemy({ elite = true }); go("Seal of Command"); fight()
M.P.cooldowns[ID["Judgement"]] = M.now + 5; round("Melee"); swing(1); M.P.cooldowns[ID["Judgement"]] = nil; look(ns)
rings("one hit stored: the mark goes first", "Seal of the Crusader")
peace()
ns = login("Retribution", 45, { spells = WRATH.spells, talents = WRATH.talents, mana = 15 }); enemy()
rings("little mana, a normal enemy: your damage Seal", "Seal of Command")
enemy({ elite = true }); rings("little mana, a hard enemy", "Seal of Wisdom")
peace()
ns = login("Retribution", 45); M.P.swingSpeed = 3.6 * 0.6; M.fire("SPELLS_CHANGED"); M.advance(2)
check("Seal of the Crusader does not make a slow weapon fast", ns.C.swingSpeed == 3.6, tostring(ns.C.swingSpeed))

-- Protection
ns = login("Protection", 45, { group = true, hands = "shield", spells = { "Holy Shield", "Swift Judgement" }, talents = { ["Improved Judgement"] = 2, Shieldsworn = 1 } })
local e = enemy()
rings("a tank's pull", "Seal of Fury")
go("Seal of Fury"); rings("he pulls himself", "Judgement")
check("...when the healer is ready", why():find("healer has mana", 1, true) ~= nil, why()); fight()
plays("a tank's round", "Holy Shield > Judgement > Holy Strike > Consecration > Melee")
M.advance(3); check("Shieldsworn: Holy Strike after 6 seconds", ring() == "Holy Strike" or T.nextText(tick(ns)):find("^Holy Strike") ~= nil, ring())
e.threat = 0; M.P.cooldowns[ID["Judgement"]] = M.now + 5; look(ns)
rings("it runs to a friend and Judgement is not ready", "Swift Judgement")
M.P.cooldowns[ID["Judgement"]] = nil; look(ns); rings("...ready", "Judgement")
check("...and what it does", why():find("attacks a friend", 1, true) ~= nil, why())
peace()
ns = login("Protection", 30, { hands = "two" }); enemy(); rings("alone without a shield", "Seal of Righteousness")
ns = login("Protection", 30, { hands = "shield" }); enemy(); rings("alone with a shield", "Seal of Fury")
ns = login("Protection", 45, { hands = "shield", mana = 15 }); enemy({ elite = true }); rings("alone, little mana, a hard enemy", "Seal of Wisdom")
ns = login("Protection", 45, { hands = "shield", mana = 15, group = true }); enemy({ elite = true, threat = false }); rings("a group's pull has to hold the enemy", "Seal of Fury")
ns = login("Protection", 45, { hands = "two", group = true, buffs = set(DEVOTION, KINGS) })
check("a tank without Righteous Fury and a shield", missing(ns) == "No Righteous Fury | No shield", missing(ns))
wear(ns, { [DEVOTION] = true, [KINGS] = true, ["Righteous Fury"] = { left = 100, lasts = 1800 } })
check("...it ends soon", missing(ns):find("Righteous Fury ends soon", 1, true) ~= nil, missing(ns))
ns = login("Protection", 45, { hands = "shield", buffs = set(DEVOTION, KINGS) })
check("alone: no word about it", missing(ns) == "", missing(ns))
ns = login("Protection", 45, { hands = "shield", buffs = set(DEVOTION, KINGS), talents = { ["Improved Righteous Fury"] = 1 } })
check("...but with the talent it protects you", missing(ns) == "No Righteous Fury" and ns.C.lastView.missing[1].hint:find("less damage", 1, true) ~= nil, missing(ns))

-- Holy
ns = login("Holy", 45, { spells = { "Holy Shock" } }); enemy(); go("Seal of Righteousness")
rings("a healer alone: pulls with", "Holy Shock"); fight()
plays("a healer's round alone", "Holy Shock > Judgement > Holy Strike > Melee")
peace()
for _, row in ipairs({ { 12, "Seal of Righteousness" }, { 32, "Seal of Light" }, { 45, "Seal of Wisdom" } }) do
  ns = login("Holy", row[1], { group = true }); enemy(); rings(("in a group at %d"):format(row[1]), row[2])
end
go("Seal of Wisdom"); rings("...one Judgement", "Judgement"); check("...after the tank", why():find("let the tank hit it first", 1, true) ~= nil, why()); fight()
go("Judgement", 11); rings("then he watches his friends", "Heal")
swing(3); check("his hits keep it on", ring() == "Heal", ring())
M.advance(42); go("Seal of Wisdom", 0.1); rings("40 seconds without his hits: again", "Judgement")
go("Judgement", 1.5)
for _ = 1, 20 do swing(1) end
check("who stays close is not asked again", ring() ~= "Judgement", ring())
target(nil); look(ns); rings("nobody targeted", "Heal")
peace()
for _, row in ipairs({ { 16, 21, "Heal" }, { 16, 80, "Seal of Righteousness" }, { 32, 20, "Heal" }, { 32, 40, "Seal of Light" }, { 45, 20, "Seal of Wisdom" } }) do
  ns = login("Holy", row[1], { group = true, mana = row[2] }); enemy()
  check(("a healer of level %d with %d%% mana, before the pull: %s"):format(unpack(row)), ring() == row[3], ring())
  fight(); rings("...and in the fight", row[3]); peace()
end
local tank = { name = "Secret", player = true, hostile = false, class = "WARRIOR", role = "TANK", level = 45, guid = "Player-1", buffs = {} }
ns = login("Holy", 45, { group = true, spells = { "Holy Shock", "Oath of Light", "Light's Vigil" }, buffs = set(DEVOTION, WIS) })
target(tank); look(ns); rings("the tank: a Blessing", KINGS)
tank.buffs[KINGS] = { left = 1800 }; look(ns); rings("...and the Oath", "Oath of Light")
tank.buffs["Oath of Light"] = { left = 1800 }; look(ns)
check("your own Oath never nags", missing(ns) == "", missing(ns))
target({ name = "Rogue", player = true, hostile = false, class = "ROGUE", level = 45, guid = "Player-2", buffs = { [MIGHT] = { left = 900 } } }); look(ns)
check("the Oath is for the tank", ring() ~= "Oath of Light", ring())
target(tank); M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); look(ns)
rings("a friend in a fight", "Holy Shock"); go("Holy Shock"); rings("...then", "Flash of Light")
cast(ID["Light's Vigil"]); M.P.cooldowns[ID["Holy Shock"]] = nil; look(ns, 1.5)
check("after Light's Vigil: the whole group", ring() == "Holy Shock" and why():find("whole group", 1, true) ~= nil, ring() .. " / " .. why())
peace()
ns = login("Holy", 12, { group = true }); target(tank); M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); look(ns)
rings("the only heal at level 12", "Holy Light")
peace()

---------------------------------------------------------------------------
-- Macros, builds, the report
---------------------------------------------------------------------------
ns = login("Retribution", 45, { spells = { "Repentance", "Seal of Command" } })
local function macro(name) for _, m in ipairs(ns.Engine.macros(ns.C.profile, ns.C.lastState)) do if m.name == name then return m.body end end return "" end
check("CC Pull: swings and Judgement", macro("CC Pull") == "#showtooltip Judgement\n/startattack [harm,nodead]\n/cast [harm,nodead] Judgement", macro("CC Pull"))
SlashCmdList.CLASSCOACH("bar"); look(ns, 3); enemy({ kind = "Humanoid" }); go("Seal of Command")
check("Judgement lights its own button, no macro", ring() == "Judgement" and lit(ns) == ID["Judgement"], ring() .. " " .. tostring(type(lit(ns)) == "table" and lit(ns).macro or lit(ns)))
target(nil); look(ns)
check("CC Repent: both at once", macro("CC Repent"):find("/cast Repentance\n/cast Judgement", 1, true) ~= nil)
check("the smart key holds nothing with a cooldown before the fight", not ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).sequence:find("Judgement", 1, true))
check("...and in it one press is Judgement and Holy Strike", ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).macrotext:find("/cast [combat] Judgement\n/cast [combat] Holy Strike", 1, true) ~= nil)
local function taken(index)
  local at = {}
  for i, t in ipairs(ns.Engine.decodeBuild(ns.C.profile.builds[index].link, "PALADIN", ns.TalentLinks) or {}) do at[t.name] = at[t.name] or i + 9 end
  return at
end
check("the leveling build", taken(1)["Benediction"] == 10 and taken(1)["Seal of Command"] == 23 and taken(1)["Repentance"] == 34 and taken(1)["Unsealed Wrath"] == 40)
for name, talent in pairs({ ["Seal of Command"] = "Seal of Command", ["Switch between two Seals"] = "Unsealed Wrath" }) do
  local level
  for _, m in ipairs(ns.C.profile.milestones) do if m.text == name then level = m.level end end
  check("the list and the build agree: " .. name, level == taken(1)[talent], tostring(level))
end
check("the build with Holy Shock", taken(4)["Holy Shock"] == 60)
local function report(more)
  local f = { duration = 20, casts = {}, castCount = {}, spent = 0, spentBy = {}, missedBy = {}, targets = 1, endPct = 80 }
  for k, v in pairs(more) do f[k] = v end
  f.most = f.most or f.targets
  return ns.Engine.report(ns.C.profile, f, ns.C.lastState).goal or ""
end
check("no Judgement", report({ castCount = { ["Holy Strike"] = 2 } }):find("Judgement", 1, true) ~= nil)
check("no Holy Strike", report({ castCount = { Judgement = 2 } }):find("Holy Strike", 1, true) ~= nil)
local good = { Judgement = 2, ["Holy Strike"] = 2, ["Seal of Command"] = 1 }
check("nothing wrong, nothing said", report({ castCount = good }) == "", report({ castCount = good }))
check("Consecration is never blamed: the report does not know how many enemies there were", report({ castCount = { Judgement = 2, ["Holy Strike"] = 2, Consecration = 3 },
  casts = { { name = "Consecration", count = 3, mana = 90 } }, spent = 100, endPct = 35 }) == "")
ns = login("Retribution", 45, { spells = WRATH.spells, talents = WRATH.talents, mana = 20 })
check("the switches the ring asked for are no mistake", report({ castCount = { Judgement = 2, ["Holy Strike"] = 2, ["Seal of Command"] = 2, ["Seal of Righteousness"] = 1 }, duration = 18, endPct = 35 }) == "")
ns = login("Retribution", 60, { spells = { "Holy Shock" } })
check("the Holy Shock build wants a fast weapon", not T.journey(ns):find("two-handed", 1, true), T.journey(ns))
ns = login("Protection", 30, { hands = "shield" })
check("a tank with several enemies", report({ castCount = good, targets = 3 }):find("Consecration", 1, true) ~= nil)
for key, what in pairs({ ["Holy Shield"] = "every time it is ready", ["Exorcism"] = "against undead" }) do
  local said = report({ castCount = { Judgement = 3, ["Holy Strike"] = 2, [key] = 2 }, casts = { { name = key, count = 2, mana = 90 } }, spent = 130, endPct = 35 })
  check(key .. ", " .. what .. ": never too much", not said:find("Use it less", 1, true), said)
end
ns = login("Holy", 45, { group = true, spells = { "Holy Shock", "Light's Vigil" } })
check("Light's Vigil wants Holy Shock", report({ castCount = { ["Light's Vigil"] = 2 } }):find("same player", 1, true) ~= nil)

check("no mistakes in the profiles", #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, " | "))
check("no errors logged", T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
check("no tick error", ns.C.lastError == nil, ns.C.lastError)
