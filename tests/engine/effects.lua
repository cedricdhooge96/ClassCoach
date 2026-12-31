-- What a cast leaves behind, and what a spell needs: a form with mana, energy or rage; heals over
-- time; one of a group per enemy; shared cooldowns; a pet; a buff on each weapon.
local T = ...
local M, check, tick, target, hero, look = T.M, T.check, T.tick, T.target, T.hero, T.duel.look
local pull, leave, enemy = T.duel.pull, T.duel.leave, T.duel.enemy
local ns, id
local function s() return ns.C.lastState end
local function ring() return tick(ns).name.text end
local function chain() local out = {} for _, st in ipairs(ns.C.lastView.chain) do out[#out + 1] = st.label end return table.concat(out, " > ") end
local function noErrors(who) check(who .. ": no errors logged", T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || ")) end

-- A Druid: mana, rage and energy
local function druid(spec)
  local a, b = hero("DRUID", spec, 44, { ["Bear Form"] = { cost = 50 }, ["Dire Bear Form"] = { cost = 50 }, ["Cat Form"] = { cost = 50 }, ["Prowl"] = { form = { 2 } },
    ["Wrath"] = { cost = 30, range = 30 }, ["Moonfire"] = { cost = 40, range = 30 }, ["Rejuvenation"] = { cost = 40, range = 40 },
    ["Maul"] = { rage = 15, form = { 1 }, range = 5 }, ["Pounce"] = { energy = 50, form = { 2 }, stealth = true, range = 5 },
    ["Claw"] = { energy = 45, form = { 2 }, range = 5 }, ["Rip"] = { energy = 30, form = { 2 }, points = true, range = 5 } },
    { mana = 1000, maxMana = 1000, manaToo = true, power = { [1] = 0, [3] = 100 } })
  ns, id = a, b
  M.forms({ { id = id["Dire Bear Form"], bar = 3, power = 1 }, { id = id["Cat Form"], bar = 1, power = 3 } })
  M.shape(nil); look(ns)
end
druid("Feral")
check("no mistakes in the small profiles", #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, " | "))
check("no form is a form too: none", s().form == "none" and s().powerKind == "energy", tostring(s().form))
check("he has mana, and drinks", s().usesMana == true)
target(enemy()); look(ns)
local f = tick(ns)
check("the form first, and what for", f.name.text == "Cat Form" and f.why.text:find("Then Prowl: Sneak up on it.", 1, true) ~= nil, f.name.text .. " " .. f.why.text)
check("...and the plan from there", chain() == "Cat Form > Prowl > Pounce", chain())
M.shape(2); look(ns)
check("in the form", s().form == "cat" and ring() == "Prowl", ring())
M.stealth(true, 2); look(ns)
check("hidden", ring() == "Pounce", ring())
T.cast(id["Pounce"]); M.stealth(false); M.shape(2); pull(); look(ns)
check("in a fight he fights with energy: no word about mana", s().usesMana == false and ring() == "Claw", ring())
M.shape(1); look(ns)
check("as a bear: the best bear, and rage", s().form == "bear" and s().powerKind == "rage", tostring(s().form) .. " " .. tostring(s().powerKind))
check("...the cat's strike asks for the cat", ring() == "Cat Form", ring())
M.readable.forms = false; look(ns)
check("the game does not say which form: rage tells the bear", s().form == "bear", tostring(s().form))
M.shape(2); look(ns)
check("...and energy the cat", s().form == "cat", tostring(s().form))
M.readable.forms = nil
leave()
M.printed = {}; SlashCmdList.CLASSCOACH("bar")
check("/coach bar as a cat: the cat's list, not the one of stealth, which has the same buttons", M.P.actions[73] == id["Claw"] and M.P.actions[74] == id["Rip"], T.barRow(73))
check("...the bear's on its own bar", M.P.actions[97] == id["Maul"], T.barRow(97))
M.shape(nil); look(ns, 3)
check("...and what you see without a form", M.P.actions[1] == id["Wrath"] and M.P.actions[2] == id["Moonfire"], T.barRow(1))
noErrors("the Druid")

druid("Restoration")
local friend = { name = "F", player = true, hostile = false, class = "WARRIOR", level = 40, guid = "Player-9", buffs = {} }
M.P.group = true
target(friend); pull(); look(ns)
check("a friend in a fight: a heal over time", ring() == "Rejuvenation", ring())
T.cast(id["Rejuvenation"]); look(ns)
check("...running: not again", s():hotLeft("Rejuvenation") > 11 and ring() == "Heal", ring())
target({ name = "G", player = true, hostile = false, class = "PRIEST", level = 40, guid = "Player-10", buffs = {} }); look(ns)
check("...another one has none", s():hotLeft("Rejuvenation") == 0 and ring() == "Rejuvenation", ring())
target(friend); look(ns)
check("...and it was not forgotten on the first", s():hotLeft("Rejuvenation") > 10)
-- A heal that takes seconds off another timer on the same friend
ns.C.profile.spells["Wrath"].shortens = { spell = "Rejuvenation", by = function(st) return st.level >= 40 and 3 or 0 end }
local left = s():hotLeft("Rejuvenation")
T.cast(id["Wrath"]); look(ns)
check("a heal shortens the wait on the friend it goes to", math.abs(left - s():hotLeft("Rejuvenation") - 3.1) < 0.01, left .. " -> " .. s():hotLeft("Rejuvenation"))
ns.C.tracker.dots[s().friend.key .. "|Rejuvenation"].expires = M.now + 4; look(ns)
check("(four seconds left: not yet)", ring() == "Heal", ring())
M.P.cast = { id = id["Wrath"], from = M.now, ends = M.now + 1 }; look(ns)
check("...while it is being cast the ring counts on that", ring() == "Rejuvenation", ring())
M.P.cast = nil
for _ = 1, 4 do T.cast(id["Wrath"]) end
look(ns)
check("...never below nothing", s():hotLeft("Rejuvenation") == 0, s():hotLeft("Rejuvenation"))
ns.C.profile.spells["Wrath"].shortens = nil; T.cast(id["Rejuvenation"]); look(ns)
M.shape(1); target({ name = "G", player = true, hostile = false, class = "PRIEST", level = 40, guid = "Player-10", buffs = {} }); look(ns)
check("a heal takes you out of your form by itself", ring() == "Rejuvenation", ring())
target(M.P); look(ns)   -- yourself (F1)
T.cast(id["Rejuvenation"]); look(ns)
check("a heal over time on yourself, with yourself targeted: the coach knows it runs", s():hotLeft("Rejuvenation") > 11, s():hotLeft("Rejuvenation"))
target(friend); look(ns)
check("a heal over time is no enemy", s():enemies() == 0 and ns.C.tracker:otherDotted("x", M.now) == 0)
-- Whom a heal went to when that is not your target: under your mouse, or with the self-cast key
do
  local trace = {}
  local add = ns.Trace.add; ns.Trace.add = function(kind, line, ...) trace[#trace + 1] = line:format(...); return add(kind, line, ...) end
  local casts = 0
  local function castAt(name, spell)
    casts = casts + 1
    M.fire("UNIT_SPELLCAST_SENT", "player", name, "guid-" .. casts, id[spell])
    M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid-" .. casts, id[spell]); look(ns)
  end
  local function wipe() ns.C.tracker.dots, ns.C.tracker.buffs = {}, {} end
  local anna = { name = "Anna", class = "WARRIOR", level = 40, guid = "Player-20", hostile = false, player = true, buffs = {} }
  local bert = { name = "Bert", realm = "Far", class = "MAGE", level = 40, guid = "Player-21", hostile = false, player = true, buffs = {} }
  M.P.party = { anna, bert }
  wipe()   -- what the lines above left on you
  local boar = enemy(); target(boar); look(ns)
  castAt("Anna", "Rejuvenation")
  check("under your mouse, with an enemy targeted: not on you", s():hotLeft("Rejuvenation") == 0, s():hotLeft("Rejuvenation"))
  target(anna); look(ns)
  check("...but on her", s():hotLeft("Rejuvenation") > 11, s():hotLeft("Rejuvenation"))
  wipe(); target(boar); castAt("Bert-Far", "Rejuvenation"); target(bert); look(ns)
  check("somebody of another realm", s():hotLeft("Rejuvenation") > 11, s():hotLeft("Rejuvenation"))
  wipe(); target(anna); castAt("Marida", "Rejuvenation")
  check("the self-cast key with a friend targeted: not on her", s():hotLeft("Rejuvenation") == 0, s():hotLeft("Rejuvenation"))
  target(boar); look(ns)
  check("...but on you", s():hotLeft("Rejuvenation") > 11, s():hotLeft("Rejuvenation"))
  -- a heal with a cast time, and the next press before it lands
  wipe(); M.fire("UNIT_SPELLCAST_SENT", "player", "Anna", "slow", id["Rejuvenation"]); M.fire("UNIT_SPELLCAST_START", "player", "slow", id["Rejuvenation"])
  M.fire("UNIT_SPELLCAST_SENT", "player", "Marida", "next", id["Moonfire"]); M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "slow", id["Rejuvenation"]); look(ns)
  check("the next press before it lands changes nothing", s():hotLeft("Rejuvenation") == 0, s():hotLeft("Rejuvenation"))
  wipe(); M.fire("UNIT_SPELLCAST_SENT", "player", "Anna", "z", id["Rejuvenation"]); M.fire("UNIT_SPELLCAST_START", "player", "z", id["Rejuvenation"]); M.advance(1)
  castAt("Marida", "Rejuvenation"); look(ns)
  check("broken off on her, then at once on you: on you", s():hotLeft("Rejuvenation") > 11, s():hotLeft("Rejuvenation"))
  local p = ns.C.profile
  local gives, buff = p.gives, p.spells["Wrath"].buff
  p.gives, p.spells["Wrath"].buff = { Wrath = true }, 600
  wipe(); castAt("Anna", "Wrath")
  check("a buff that you give: not on you either", ns.C.tracker.buffs["Wrath"] == nil)
  castAt("", "Wrath")
  check("...without a name it is on you, as before", ns.C.tracker.buffs["Wrath"] ~= nil)
  p.gives, p.spells["Wrath"].buff = gives, buff
  for what, name in pairs({ ["a hidden name"] = M.SECRETS.string, ["no name"] = "", ["a stranger"] = "Zed" }) do
    wipe(); castAt(name, "Rejuvenation")
    check(what .. ": by your target, as before", s():hotLeft("Rejuvenation") > 11, s():hotLeft("Rejuvenation"))
  end
  bert.name = "Anna"; wipe(); castAt("Anna", "Rejuvenation")
  check("two with one name: by your target too", s():hotLeft("Rejuvenation") > 11, s():hotLeft("Rejuvenation"))
  check("no name in the trace", #trace > 5 and not table.concat(trace, " "):find("Anna", 1, true) and not table.concat(trace, " "):find("Bert", 1, true), table.concat(trace, " | "))
  ns.Trace.add, M.P.party = add, nil
end
leave(); noErrors("the healer")

-- A Hunter: a mark that starts no fight, stings, traps, the pet
ns, id = hero("HUNTER", "Beast Mastery", 30, { ["Auto Shot"] = { range = 35 }, ["Hunter's Mark"] = { cost = 20, range = 100 }, ["Serpent Sting"] = { cost = 20, range = 35 },
  ["Scorpid Sting"] = { cost = 20, range = 35 }, ["Immolation Trap"] = { cost = 50 }, ["Freezing Trap"] = { cost = 50 }, ["Mend Pet"] = { cost = 50 },
  ["Raptor Strike"] = { cost = 20, range = 5 } }, { mana = 1000, maxMana = 1000, equipped = { [18] = 1 }, pet = { happy = 3 } })
M.P.itemClass = { [1] = { 2, 2 } }; ns.C.rescanSoon(); M.advance(3)
target(enemy({ distance = 20 })); look(ns)
check("a bow is no wand", s().ranged == "bow" and not s().hasWand)
check("a mark first", ring() == "Hunter's Mark" and chain():find("Hunter's Mark > Serpent Sting", 1, true) == 1, chain())
T.cast(id["Hunter's Mark"]); look(ns)
check("...it starts no fight: the pull goes on", ring() == "Serpent Sting" and not s().inCombat, ring())
M.P.group = true; target(enemy({ distance = 20 })); look(ns)
check("...in a group it may go before the tank", ring() == "Hunter's Mark" and not ns.C.lastView.next.wait)
M.P.group = nil
T.cast(id["Serpent Sting"]); pull(); look(ns)
check("the sting runs", s():debuffUp("Serpent Sting"))
T.cast(id["Scorpid Sting"]); look(ns)
check("one sting per enemy: the other one ends", not s():debuffUp("Serpent Sting") and s():debuffLeft("Scorpid Sting") > 19 and ring() == "Serpent Sting", ring())
M.fire("UNIT_COMBAT", "target", "RESIST"); look(ns)
check("...resisted: the first still runs", s():debuffUp("Serpent Sting") and not s():debuffUp("Scorpid Sting"))
T.cast(id["Freezing Trap"]); look(ns, 5)
check("a shared cooldown is as long as the trap you laid", math.abs(s():cooldownLeft("Immolation Trap") - 15) < 0.3 and math.abs(s():cooldownLeft("Freezing Trap") - 15) < 0.3,
  s():cooldownLeft("Immolation Trap"))
M.P.pet.happy = 1; look(ns)
check("the pet: how it feels", s().pet.out == true and s().pet.happy == 1 and ring() == "Mend Pet", ring())
M.P.pet.dead = true; look(ns)
check("...dead: nothing that needs it", s().pet.dead == true and s().hasPet == false and ring() ~= "Mend Pet", ring())
M.P.lit = { [id["Raptor Strike"]] = true }; look(ns)
check("a button the game lights up", s():lit("Raptor Strike") == true and s():lit("Mend Pet") == false and s():lit("Kill Command") == nil)
M.P.spells[id["Raptor Strike"]].cast = nil
check("instant: only said of a spell that takes time to cast", s():instant("Raptor Strike") == nil)
leave(); noErrors("the Hunter")

-- A Shaman: which buff is on which weapon. The game only gives it a number.
ns, id = hero("SHAMAN", "Enhancement", 40, { ["Rockbiter Weapon"] = { cost = 20 }, ["Flametongue Weapon"] = { cost = 20 }, ["Windfury Weapon"] = { cost = 20 },
  ["Earth Shock"] = { cost = 20 } }, { mana = 1000, maxMana = 1000, equipped = { [16] = 1, [17] = 2 } })
M.P.itemClass = { [1] = { 2, 0 }, [2] = { 2, 0 } }
M.P.mainHand, M.P.offHand = false, false
look(ns, 1.1)
local function missing() local out = {} for _, item in ipairs(ns.C.lastView.missing) do out[#out + 1] = item.text end return table.concat(out, " | ") end
local function family(want) for _, x in ipairs(ns.Engine.choices(ns.C.profile, s())) do if x.id == want then return x end end end
check("nothing on either weapon", missing() == "No weapon buff | No off-hand buff", missing())
M.P.mainHand = 283; look(ns, 1.1); look(ns, 1.1)
check("something is on it, nobody knows what: no word", missing() == "No off-hand buff" and family("main").ok == nil and family("main").now == nil, missing())
T.cast(id["Flametongue Weapon"]); M.P.offHand = 5; M.fire("WEAPON_ENCHANT_CHANGED"); look(ns)
check("the one you cast is known from then on", missing() == "" and family("off").ok == true and family("off").now == "Flametongue Weapon", missing())
M.P.mainHand = 5; M.fire("WEAPON_ENCHANT_CHANGED"); look(ns)
check("...also on the other weapon", missing() == "Better: Windfury Weapon" and family("main").now == "Flametongue Weapon", missing())
check("...and after a /reload", ClassCoachCharDB.imbues[5] == "Flametongue Weapon")
M.P.itemClass[2] = { 4, 6 }; M.fire("WEAPON_ENCHANT_CHANGED"); look(ns)
check("a shield needs none", missing() == "Better: Windfury Weapon" and family("off").ok == nil, missing())
noErrors("the Shaman")
