-- Rage, stances and procs, with a small Warrior (tests/fixtures/warrior.lua); and a tank in a group.
local T = ...
local M, check, tick, target, hero, look = T.M, T.check, T.tick, T.target, T.hero, T.duel.look
local pull, leave, enemy = T.duel.pull, T.duel.leave, T.duel.enemy

local function spells()
  return { ["Battle Stance"] = {}, ["Defensive Stance"] = {}, ["Berserker Stance"] = {},
    ["Charge"] = { form = { 1 }, range = 25 }, ["Rend"] = { rage = 10, form = { 1, 2 }, range = 5 }, ["Overpower"] = { rage = 5, form = { 1 }, range = 5 },
    ["Execute"] = { rage = 15, form = { 1, 3 }, range = 5 }, ["Revenge"] = { rage = 5, form = { 2 }, range = 5 }, ["Taunt"] = { form = { 2 }, range = 5 },
    ["Sunder Armor"] = { rage = 15, range = 5 }, ["Heroic Strike"] = { rage = 15, range = 5 }, ["Thunder Clap"] = { rage = 20, form = { 1 } },
    ["Pummel"] = { rage = 10, form = { 3 }, range = 5 }, ["Shield Bash"] = { rage = 10, form = { 1, 2 }, range = 5 }, ["Bloodrage"] = {},
    ["Battle Shout"] = { rage = 10 } }
end
local function login(spec, stance)
  local ns, id = hero("WARRIOR", spec, 40, spells(), { powerType = 1, power = { [1] = 0 }, equipped = { [16] = 1, [17] = 2 } })
  M.P.unusable = { [id["Overpower"]] = true, [id["Execute"]] = true, [id["Revenge"]] = true }   -- nothing dodged, blocked or nearly dead
  M.forms({ { id = id["Battle Stance"], bar = 1 }, { id = id["Defensive Stance"], bar = 2 }, { id = id["Berserker Stance"], bar = 3 } })
  M.shape(stance or 1)
  ns.C.rescanSoon(); M.advance(3); tick(ns)
  return ns, id
end
local function rage(n) M.P.power[1] = n end
local function ring(ns) return tick(ns).name.text end
local function chain(ns) local out = {} for _, st in ipairs(ns.C.lastView.chain) do out[#out + 1] = st.label end return table.concat(out, " > ") end

local ns, id = login("Arms")
local function s() return ns.C.lastState end
check("no mistakes in the small profile", #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, " | "))
check("the stance is read", s().form == "battle", tostring(s().form))
check("rage is hidden: unknown, not zero", s().power == nil and s().powerKind == "rage")
check("no word about mana or a drink", not s().usesMana and not T.missing(ns):find("rink"), T.missing(ns))
check("what is in the hands: unknown items say nothing", s().mainHand == nil and s().offHand == nil)
M.P.itemClass = { [1] = { 2, 7 }, [2] = { 4, 6 } }
ns.C.rescanSoon(); M.advance(3); tick(ns)
check("a sword and a shield", s().mainHand == "sword" and s().twoHand == false and s().offHand == "shield", tostring(s().mainHand) .. " " .. tostring(s().offHand))
M.P.itemClass = { [1] = { 2, 7 }, [2] = { 2, 15 } }; ns.C.rescanSoon(); M.advance(3); tick(ns)
check("which weapon the other hand holds", s().offHand == "weapon" and s().offHandType == "dagger", tostring(s().offHandType))
M.P.itemClass = { [1] = { 2, 8 } }; M.P.equipped = { [16] = 1, [18] = 3 }
ns.C.rescanSoon(); M.advance(3); tick(ns)
check("a two-handed sword, nothing in the off hand", s().twoHand == true and s().offHand == nil)

-- Before the pull
target(enemy())
check("no rage, no shout: Charge", ring(ns) == "Charge", ring(ns))
check("the plan goes on with what rage will pay for", chain(ns):find("Charge > Battle Shout > Rend", 1, true) ~= nil, chain(ns))
rage(12); look(ns, 1)
check("rage left from the last fight: shout first", ring(ns) == "Battle Shout", ring(ns))
M.P.buffs["Battle Shout"] = { left = 100, lasts = 120 }; M.fire("UNIT_AURA", "player"); look(ns)
M.shape(3)
local f = look(ns)
check("in the wrong stance the ring shows the stance, and what for", f.name.text == "Battle Stance" and f.why.text:find("Then Charge: You run at it", 1, true) ~= nil, f.name.text .. " " .. f.why.text)
check("...and the plan goes on with it", chain(ns):find("Battle Stance > Charge > Rend", 1, true) ~= nil, chain(ns))
M.shape(1); look(ns)

-- In the fight
T.cast(id["Charge"]); pull(); rage(9)
check("too little rage for Rend: your swings", look(ns).name.text == "Melee", ring(ns))
check("what a spell costs tells how much rage there is", s():powerAtLeast(10) == false and s():powerAtLeast(40) == false)
rage(12); look(ns)
check("enough again", ring(ns) == "Rend" and s():powerAtLeast(10) == true and s():powerAtLeast(15) == false, ring(ns))
T.cast(id["Rend"]); rage(16); look(ns)
check("16 rage: Thunder Clap costs 20 and cannot be paid, so it is no 30 either", s():powerAtLeast(15) == true and s():powerAtLeast(30) == false,
  tostring(s():powerAtLeast(30)))
check("...no rage to spare for Heroic Strike", ring(ns) == "Melee", ring(ns))
rage(35); look(ns)
check("...with it", ring(ns) == "Heroic Strike" and s():powerAtLeast(30) == nil, ring(ns))
M.P.queued = id["Heroic Strike"]
check("...and not again while it waits for the swing", look(ns).name.text ~= "Heroic Strike", ring(ns))
M.P.queued = nil
M.P.unusable[id["Overpower"]] = nil; look(ns)
check("a proc shows when the game says so", ring(ns) == "Overpower", ring(ns))
check("...and never in what follows", not chain(ns):find("Overpower.*Overpower") and not chain(ns):find("Execute"), chain(ns))
M.P.unusable[id["Overpower"]] = true
T.cast(id["Heroic Strike"]); M.shape(2); rage(35); look(ns)
check("an entry for another stance is skipped, not changed to", ring(ns) == "Melee", ring(ns))
M.shape(1)

-- More enemies
rage(35)
M.P.plates = { nameplate1 = M.P.target, nameplate2 = enemy({ threat = 3 }), nameplate3 = enemy({ threat = 3 }), nameplate4 = enemy() }
for i = 1, 4 do M.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
M.P.target.threat = 3; look(ns)
check("three enemies fight you, the fourth only stands there", s():enemies() == 3, s():enemies())
check("...an entry for three", ring(ns) == "Thunder Clap", ring(ns))
T.cast(id["Thunder Clap"]); look(ns)
check("a mark has a timer of its own", s():debuffLeft("Thunder Clap") > 12, s():debuffLeft("Thunder Clap"))
check("...but is no damage over time on an enemy you left", ns.C.tracker:otherDotted("another", M.now) == 1, ns.C.tracker:otherDotted("another", M.now))

-- The enemy casts
M.P.target.casts = "cast"; look(ns)
f = tick(ns)
check("the enemy casts: what stops it goes first", f.name.text == "Shield Bash" and f.why.text:find("casting", 1, true) ~= nil, f.name.text .. " " .. f.why.text)
M.shape(3); look(ns)
check("...with the one of this stance", ring(ns) == "Pummel", ring(ns))
-- ...one with a condition of its own (no shield in your hand), and a change of stance you cannot use
local bash = ns.C.profile.spells["Shield Bash"]
bash.interrupt = function(st) return st.offHand == "shield" end
M.shape(1); rage(35); look(ns); f = tick(ns)
check("without a shield the other one, by way of its stance", f.name.text == "Berserker Stance" and f.why.text:find("Then Pummel", 1, true) ~= nil, f.name.text .. " " .. f.why.text)
rage(6); look(ns)
check("...not when you surely cannot pay for it there", ring(ns) ~= "Berserker Stance", ring(ns))
bash.interrupt = function() error("a mistake") end; M.shape(1); rage(12); look(ns)
check("...a mistake in it is a no", ring(ns) == "Berserker Stance" and ns.C.lastError == nil, ring(ns))
bash.interrupt = true
M.P.target.casts = nil; M.shape(1); look(ns)
check("...and it is over when the cast is", ring(ns) ~= "Shield Bash" and s().targetCasting == false, ring(ns))
leave(); look(ns)
check("the last fight is there to look back on", s().lastFight and s().lastFight.castCount["Rend"] == 1)

-- The main bar of each stance: another twelve buttons under the same keys
M.shape(1); M.P.itemClass = { [1] = { 2, 7 } }
for i = 1, 12 do M.P.bindings["ACTIONBUTTON" .. i] = tostring(i) end
M.P.bindings["SHAPESHIFTBUTTON2"] = "CTRL-F2"
M.P.actions = { [1] = id["Heroic Strike"], [74] = id["Charge"], [85] = id["Taunt"], [86] = id["Rend"] }
ns.C.rescanSoon(); M.advance(3); M.printed = {}; tick(ns)
check("in Battle Stance the keys are of its own bar", ns.C.keys["Charge"] == "2" and ns.C.keys["Heroic Strike"] == nil and ns.C.keys["Taunt"] == nil, tostring(ns.C.keys["Charge"]))
target(enemy({ distance = 20 })); rage(0); look(ns)
check("...on the ring, and the button that lights up", T.keyOn(tick(ns)) == "2" or ns.C.lastView.next.keybind == "2")
check("...is that one", ns.BarGlow.slot == 74 and ns.API.barButton(74) == _G.ActionButton2, tostring(ns.BarGlow.slot))
target(nil)
SlashCmdList.CLASSCOACH("bar"); M.advance(3); tick(ns)
check("/coach bar fills the bar you see", M.P.actions[73] == id["Rend"] and M.P.actions[74] == id["Charge"] and M.P.actions[75] == id["Overpower"] and M.P.actions[2] == nil and M.P.actions[86] == id["Rend"], T.barRow(73))
check("...and those of the other stances with it", M.P.actions[97] == id["Rend"] and M.P.actions[98] == id["Execute"] and M.P.actions[85] == id["Taunt"] and M.P.actions[87] == id["Revenge"], T.barRow(97))
pull(); M.shape(2); look(ns)
check("a stance change in a fight: the keys of the other bar at once", ns.C.keys["Taunt"] == "1" and ns.C.keys["Rend"] == "2" and ns.C.keys["Charge"] == nil, tostring(ns.C.keys["Taunt"]))
leave()
SlashCmdList.CLASSCOACH("bar"); M.advance(3); tick(ns)
check("...with its own list", M.P.actions[85] == id["Taunt"] and M.P.actions[86] == id["Rend"] and M.P.actions[87] == id["Revenge"] and M.P.actions[88] == id["Sunder Armor"], T.barRow(85))
M.shape(1); M.P.actions[74] = nil; M.P.actions[96] = id["Rend"]; ns.C.rescanSoon(); M.advance(3); look(ns)
SlashCmdList.CLASSCOACH("bar reset"); M.advance(3); tick(ns)
check("a reset sorts every stance", T.barRow(73) == table.concat({ id["Charge"], id["Rend"], id["Overpower"], id["Execute"], id["Heroic Strike"], id["Thunder Clap"], id["Sunder Armor"] }, " ")
  and T.barRow(85) == table.concat({ id["Taunt"], id["Revenge"], id["Sunder Armor"], id["Rend"] }, " "), T.barRow(73) .. " / " .. T.barRow(85))
check("a stance you only have on the game's stance bar has the key of that one", ns.C.keys["Defensive Stance"] ~= nil and ns.C.slots["Defensive Stance"] == "StanceButton2"
  and ns.API.barButton("StanceButton2") == _G.StanceButton2, tostring(ns.C.keys["Defensive Stance"]))

-- What the client says about all this, for a player's report
M.printed = {}
SlashCmdList.CLASSCOACH("check")
local said = table.concat(M.printed, " | ")
check("/coach check: the stance, its bar, rage and its costs", said:find("form battle, stealth false; main bar starts at button 73", 1, true) ~= nil
  and said:find("rage nil of 100", 1, true) ~= nil and said:find("cost 10 rage", 1, true) ~= nil and said:find("Stance: on Battle Stance, best now Battle Stance, right true", 1, true) ~= nil, said:sub(1, 900))

-- Unknown stance: the bonus bar says it
M.readable.forms = false
M.shape(2); look(ns)
check("the stance from the bar it brings", s().form == "defensive", tostring(s().form))
M.readable.forms = nil

-- A tank in a group
ns, id = login("Protection", 2)
M.P.group = true
target(enemy()); look(ns)
f = tick(ns)
check("a tank pulls, also in a group", f.name.text == "Taunt" and not ns.C.lastView.next.wait and f.why.text:find("Pull with it", 1, true) ~= nil, f.name.text .. " " .. f.why.text)
pull(); M.P.target.threat = 3; rage(50); look(ns)
check("it is on you", s().tanking == true)
check("Sunder Armor, the first", ring(ns) == "Sunder Armor" and tick(ns).why.text:find("1 of 5", 1, true) ~= nil, ring(ns))
for _ = 1, 3 do T.cast(id["Sunder Armor"]); M.advance(1.5) end
look(ns)
check("the stacks are counted", s():stacks("Sunder Armor") == 3 and tick(ns).why.text:find("4 of 5", 1, true) ~= nil, s():stacks("Sunder Armor"))
for _ = 1, 3 do T.cast(id["Sunder Armor"]); M.advance(1.5) end
look(ns)
check("five is the most", s():stacks("Sunder Armor") == 5 and ring(ns) == "Melee", s():stacks("Sunder Armor") .. " " .. ring(ns))
M.advance(24); look(ns)
check("...refreshed before they fall off", ring(ns) == "Sunder Armor", ring(ns))
M.advance(10); look(ns)
check("...and all gone at once", s():stacks("Sunder Armor") == 0, s():stacks("Sunder Armor"))
M.P.target.threat = 1; look(ns)
check("it hits somebody else: Taunt", s().tanking == false and ring(ns) == "Taunt", ring(ns))
leave()
target(nil); look(ns)
check("the plan for the next pull has no Taunt in the fight", not chain(ns):find("Taunt.*Taunt"), chain(ns))
check("no errors logged", T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))

-- Rend on what has no blood
ns, id = login("Arms")
M.P.power[1] = 30
target(enemy({ kind = "Mechanical" })); look(ns)
check("a Mechanical does not bleed: Rend is not asked for", s():immune("Rend") and not chain(ns):find("Rend", 1, true), chain(ns))
target(enemy({ kind = "Humanoid" })); look(ns)
check("...a Humanoid does", not s():immune("Rend"))
