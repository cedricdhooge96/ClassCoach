-- The CC macros: whose text is it, which are offered, and what the player reads about them.
local T = ...
local M = T.M
local check, tick = T.check, T.tick

local ns
local BOOK = { [686] = { name = "Shadow Bolt", cost = 25 }, [172] = { name = "Corruption", cost = 35 }, [980] = { name = "Bane of Agony", cost = 25 },
  [5019] = { name = "Shoot", cost = 0 } }
local function wait(seconds) for _ = 1, (seconds or 8) * 2 do M.advance(0.5); tick(ns) end end
local function login(char, load, more, db)
  local player = { class = "WARLOCK", className = "Warlock", level = 30, mana = 900, maxMana = 900, spells = BOOK, book = { 686, 172, 5019 }, equipped = { [18] = 1 } }
  for k, v in pairs(more or {}) do player[k] = v end
  M.player(player)
  M.printed = {}
  ClassCoachDB, ClassCoachCharDB = db or {}, char
  ns = (load or T.frozen)()
  wait()
  return table.concat(M.printed, " | ")
end
local function run(command) M.printed = {}; SlashCmdList.CLASSCOACH(command); return table.concat(M.printed, " | ") end
local function text(name) local i = GetMacroIndexByName(name); return i > 0 and GetMacroBody(i) or nil end
local function edit(name, body) M.macros[GetMacroIndexByName(name)].body = body end
local function own(name, body) CreateMacro(name, "INV_MISC_QUESTIONMARK", body) end
local function learn(id) M.P.book[#M.P.book + 1] = id; M.P.knownIds[id] = true; M.fire("SPELLS_CHANGED"); wait() end
local OURS = "#showtooltip\n/cast Corruption"

-- 1. A text the player changed is his, also at the next login
M.macros = {}
login({ schema = 99, welcomed = true })
run("macros")
check("the coach made its pull", text("CC Pull") == OURS, text("CC Pull"))
local better = OURS .. "\n/say Pulling!"
edit("CC Pull", better)
login(ClassCoachCharDB)
check("a macro the player changed survives the next login", text("CC Pull") == better, text("CC Pull"))
learn(980)
check("...and a new spell", text("CC Pull") == better, text("CC Pull"))
local said = run("macros")
check("/coach macros leaves it too, and says how to get the coach's again", text("CC Pull") == better and said:find("/coach macros CC Pull", 1, true) ~= nil, said)
run("macros cc pull")
check("asked for by its name, it is the coach's again", text("CC Pull") == "#showtooltip\n/cast Bane of Agony", text("CC Pull"))

-- 2. The coach's own text follows your spells, over a logout too
M.macros = {}
login({ schema = 99, welcomed = true }); run("macros")
login(ClassCoachCharDB, nil, { book = { 686, 172, 980, 5019 } })
check("a spell learned since the last login: the coach's own text follows", text("CC Pull") == "#showtooltip\n/cast Bane of Agony", text("CC Pull"))
edit("CC Pull", text("CC Pull") .. "\n")
M.P.knownIds[980] = nil; M.P.book = { 686, 172, 5019 }; M.fire("SPELLS_CHANGED"); wait()
check("a line end the game adds by itself makes it nobody's change", text("CC Pull") == OURS, text("CC Pull"))

-- 3. Macros from before the coach remembered its texts
M.macros = {}
own("CC Pull", "#showtooltip\n/cast [mod:shift] Fear; Corruption"); own("CC Wand", "#showtooltip Shoot\n/cast !Shoot")
login({ schema = 3, welcomed = true })
check("a text nobody can be sure of stays", text("CC Pull"):find("mod:shift", 1, true) ~= nil, text("CC Pull"))
check("...and the coach's own of today is known again", ClassCoachCharDB.macros["CC Wand"] ~= nil and ClassCoachCharDB.macros["CC Pull"] == nil)
local WATER = { { id = 1179, count = 9, class = 0, sub = 5, use = "Drink", name = "Ice Cold Milk", min = 5 } }
local function rest(before, auto)
  M.macros = {}; own("CC Rest", before)
  login({ schema = 3, welcomed = true }, nil, nil, { schema = 3, autoMacros = auto })
  M.P.bag = WATER; M.fire("BAG_UPDATE_DELAYED"); wait()
  return text("CC Rest")
end
check("CC Rest with only the coach's own lines is the coach's", rest("#showtooltip\n/use item:159\n/use item:4540") == "#showtooltip\n/use item:1179", text("CC Rest"))
local mine = "#showtooltip\n/use item:159\n/sit"
check("a CC Rest the player made is his", rest(mine) == mine, text("CC Rest"))
local picked = "#showtooltip\n/use item:159"
check("the drink picked by who had the updates off, up to 1.5: it looks like the coach's, and stays", rest(picked, false) == picked, text("CC Rest"))
run("macros"); check("...also when he types /coach macros", text("CC Rest") == picked, text("CC Rest"))
run("macros CC Rest"); check("...until he asks for that one", text("CC Rest") == "#showtooltip\n/use item:1179", text("CC Rest"))
M.P.bag = { { id = 1205, count = 9, class = 0, sub = 5, use = "Drink", name = "Melon Juice", min = 15 } }; M.fire("BAG_UPDATE_DELAYED"); wait()
check("...and from then on it follows", text("CC Rest") == "#showtooltip\n/use item:1205", text("CC Rest"))

-- 4. A button that still casts an old rank
local T1, T2, T3 = 686, 695, 705   -- Shadow Bolt, ranks 1 to 3
local function ranks(actions, book)
  M.macros = {}
  local spells = {}
  for id, spell in pairs(BOOK) do spells[id] = spell end
  spells[T2], spells[T3], spells[1120], spells[8288] = { name = "Shadow Bolt", cost = 40 }, { name = "Shadow Bolt", cost = 70 }, { name = "Drain Soul", cost = 20 }, { name = "Drain Soul", cost = 60 }
  login({ schema = 99, welcomed = true }, T.load, { spells = spells, book = book or { T1, T2, T3, 172, 5019 }, actions = actions })
  return T.journey(ns)
end
local OLD = "Your Shadow Bolt button casts an old rank"
local list = ranks({ [1] = T2, [2] = 172 })
check("an old rank on a button is said", list:find(OLD, 1, true) ~= nil, list)
local row
for _, r in ipairs(ns.Journey.frame.rows) do if r.shown and r.label.text == OLD then row = r end end
check("its tooltip says what to do, and how to put it away", row ~= nil and row.hint:find("Drag Shadow Bolt from your spellbook", 1, true) ~= nil and row.rightClick ~= nil)
row.scripts.OnClick(row, "RightButton"); wait(1)
check("a right-click puts it away", not T.journey(ns):find(OLD, 1, true), T.journey(ns))
login(ClassCoachCharDB, T.load, { spells = M.P.spells, book = { T1, T2, T3 }, actions = { [1] = T2 } })
check("...for good", not T.journey(ns):find(OLD, 1, true), T.journey(ns))
local AGONY = "Your Bane of Agony button casts an old rank"
BOOK[1014] = { name = "Bane of Agony", cost = 50 }
list = ranks({ [1] = T2, [2] = 980 }, { T1, T2, T3, 980, 1014 })
local afterThat = false
for _, l in ipairs(ns.C.lastJourney.lines) do afterThat = afterThat or l.text == AGONY and l.hint:find("After that: Shadow Bolt.", 1, true) ~= nil end
check("two old ranks: one line at a time, which names the other", list:find(AGONY, 1, true) ~= nil and not list:find(OLD, 1, true) and afterThat, list)
ClassCoachCharDB.putAway["rank Bane of Agony"] = true; ns.C.journey = nil; wait(1)
check("...put away, the other takes its place", T.journey(ns):find(OLD, 1, true) ~= nil and not T.journey(ns):find("Agony", 1, true) and #ns.C.lastJourney.away == 1, T.journey(ns))
BOOK[1014] = nil
check("the newest rank: nothing to say", not ranks({ [1] = T3 }):find("old rank", 1, true))
check("the newest is also on a button: the low one is there on purpose", not ranks({ [1] = T1, [2] = T3 }):find("old rank", 1, true))
check("on a bar nobody sees: nothing", not ranks({ [100] = T1 }):find("old rank", 1, true))
check("the cheapest Drain Soul is for the Soul Shard", not ranks({ [1] = 1120 }, { 686, 1120, 8288 }):find("old rank", 1, true))
-- The game itself puts a new rank on a Warrior's button, and Vanguard changes the numbers of Charge: a line would never go away.
M.macros = {}
login({ schema = 99, welcomed = true, specChoice = "Protection" }, T.load, { class = "WARRIOR", className = "Warrior", powerType = 1, power = { [1] = 0 },
  spells = { [100] = { name = "Charge" }, [1240287] = { name = "Charge" } }, book = { 100, 1240287 }, actions = { [1] = 100 } })
check("a class without mana hears nothing about ranks", not T.journey(ns):find("old rank", 1, true), T.journey(ns))

-- 5. The macros that went away: said once to who has them, and left alone
M.macros = {}
own("CC Shield", "#showtooltip\n/cast [@player] Power Word: Shield"); own("CC Pull", "#showtooltip\n/cast Smite"); own("Mine", "/dance")
local SMITE = { spells = { [585] = { name = "Smite", cost = 20 }, [2050] = { name = "Lesser Heal", cost = 30 } }, book = { 585, 2050 }, class = "PRIEST", className = "Priest",
  actions = { [3] = { macro = "CC Shield" } } }
said = login({ schema = 3, welcomed = true }, T.load, SMITE)
check("the player hears which macros the coach stopped making", said:find("no longer needs your macros CC Pull and CC Shield. They still work and are yours. To clean up, delete them in /macro.", 1, true) ~= nil, said)
check("...they keep their text and their button", text("CC Shield"):find("[@player] Power Word: Shield", 1, true) ~= nil and text("CC Pull"):find("Smite", 1, true) ~= nil and M.P.actions[3].macro == "CC Shield")
said = login(ClassCoachCharDB, T.load, SMITE)
check("...once", not said:find("no longer needs", 1, true), said)
M.macros = {}; own("CC Pull", "#showtooltip\n/cast Lightning Bolt(Rank 1)"); own("CC Attack", "/startattack")
said = login({ schema = 3, welcomed = true }, T.load, { class = "SHAMAN", className = "Shaman", spells = { [403] = { name = "Lightning Bolt", cost = 20 } }, book = { 403 } })
check("one that another spec of your class still gets is not called gone; one of 0.24 is", said:find("no longer needs your macro CC Attack. It still works", 1, true) ~= nil, said)
M.macros = {}; own("CC Kick", "/cast Kick")
said = login(nil, T.load, SMITE)
check("a new character made it himself: nothing to say", not said:find("no longer needs", 1, true), said)

-- 6. The two options of the game that took their place
local function lines(held, on, group, spec, hero)
  M.macros = {}; M.held.SELFCAST, M.held.MOUSEOVERCAST, M.cvars.enableMouseoverCast = held[1], held[2], on
  login({ schema = 99, welcomed = true, specChoice = spec }, T.load, hero or SMITE)
  M.P.group = group; wait(4)
  return T.journey(ns)
end
local function hintOf(name)
  for _, l in ipairs(ns.C.lastJourney.lines) do if l.text:find(name, 1, true) then return l.hint end end
  return ""
end
list = lines({ "ALT", "NONE" }, "0", nil, "Holy")
check("a healer hears how to heal himself", list:find("Hold Alt and press a heal: it goes to you", 1, true) ~= nil, list)
check("...alone no word about friends", not list:find("Point at a friend", 1, true), list)
ClassCoachCharDB.putAway["cast self"] = true; ns.C.journey = nil; wait(1)
check("...until he puts that away", not T.journey(ns):find("Hold Alt", 1, true), T.journey(ns))
check("the key he chose himself", lines({ "CTRL", "NONE" }, "0", nil, "Holy"):find("Hold Ctrl and press a heal", 1, true) ~= nil)
list = lines({ "NONE", "NONE" }, "0", nil, "Holy")
check("no key: where to pick one", list:find("Pick a key that sends a heal to you", 1, true) ~= nil and not list:find("Hold ", 1, true)
  and hintOf("Pick a key"):find("Esc > Options > Combat > Self Cast", 1, true) ~= nil, list)
check("a key the coach cannot read: no word", not lines({ "HYPER", "NONE" }, "0", nil, "Holy"):find("a heal", 1, true))
list = lines({ "ALT", "NONE" }, "0", true, "Holy")
check("in a group: Mouseover Cast, with its price", list:find("Point at a friend's frame to heal him", 1, true) ~= nil
  and hintOf("Point at"):find("Every spell then goes to who is under your mouse", 1, true) ~= nil, list)
lines({ "ALT", "SHIFT" }, "0", true, "Holy")
check("...with a key it only works while that is held", hintOf("Point at"):find("hold Shift, point at your friend", 1, true) ~= nil and not hintOf("Point at"):find("Every spell", 1, true), hintOf("Point at"))
check("it is on: nothing to say", not lines({ "ALT", "NONE" }, "1", true, "Holy"):find("Point at", 1, true))
check("the game does not say whether it is on: nothing", not lines({ "ALT", "NONE" }, nil, true, "Holy"):find("Point at", 1, true))
local FIGHTER = { class = "WARRIOR", className = "Warrior", spells = { [78] = { name = "Heroic Strike" } }, book = { 78 } }
check("a tank who has no taunt yet: nothing", not lines({ "ALT", "NONE" }, "0", true, "Protection", FIGHTER):find("Point at", 1, true))
FIGHTER.spells[355], FIGHTER.book[2] = { name = "Taunt" }, 355
list = lines({ "ALT", "NONE" }, "0", true, "Protection", FIGHTER)
check("a tank: for the enemy he wants, and no word about heals", list:find("Point at an enemy to pull it to you", 1, true) ~= nil and not list:find("a heal", 1, true), list)
check("a fighter who does damage: neither", not lines({ "ALT", "NONE" }, "0", true, "Fury", FIGHTER):find("Point at", 1, true))
M.held.SELFCAST, M.held.MOUSEOVERCAST, M.cvars.enableMouseoverCast = "ALT", "NONE", "0"

-- 7. A macro of 1.1 whose text is better now: replaced where it is still the coach's, kept where it is not
local function since(old, name, hero, bag)
  M.macros = {}; own(name, old)
  login({ schema = 3, welcomed = true, specChoice = hero.spec }, T.load, hero)
  M.P.bag = bag or {}; M.P.items = {}
  for _, it in ipairs(M.P.bag) do M.P.items[it.id] = it.count end
  M.fire("BAG_UPDATE_DELAYED"); wait()
  return text(name)
end
-- The addon keeps the spells of its own class only.
local DATA = {}
assert(loadfile(T.ROOT .. "/ClassCoach/Data/Spells.lua"))("ClassCoach", DATA)
local function known(class, spec, level, names)
  local spells, book = {}, {}
  for _, spell in ipairs(names) do
    local id = DATA.SpellData[class][spell].ids[1]
    spells[id], book[#book + 1] = { name = spell, cost = 10 }, id
  end
  return { class = class, className = class, spec = spec, level = level, spells = spells, book = book }
end
local ROGUE = known("ROGUE", "Combat", 30, { "Sinister Strike", "Stealth", "Deadly Poison" })
local VIAL = { { id = 2892, count = 3, class = 0, sub = 0, name = "Deadly Poison", min = 0 } }
local function poison(id) return "#showtooltip Deadly Poison\n/use item:" .. id end
check("a poison of 1.1 now also goes on the weapon", since(poison(2892), "CC Deadly", ROGUE, VIAL) == poison(2892) .. "\n/use 17", text("CC Deadly"))
local thrown = poison(2892) .. "\n/use 13"
check("...not one with a line of the player's", since(thrown, "CC Deadly", ROGUE, VIAL) == thrown, text("CC Deadly"))
local DRUID = known("DRUID", "Feral", 32, { "Cat Form", "Aquatic Form", "Travel Form", "Wrath" })
check("CC Travel of 1.1 now works indoors", since("#showtooltip\n/cast [swimming] Aquatic Form; Travel Form", "CC Travel", DRUID)
  == "#showtooltip\n/cast [swimming] Aquatic Form; [outdoors] Travel Form; Cat Form", text("CC Travel"))
local SHAMAN = known("SHAMAN", "Restoration", 40, { "Healing Wave", "Nature's Swiftness", "Lightning Bolt" })
check("CC Swift Heal of 1.1 now stops your own cast", since("#showtooltip Nature's Swiftness\n/cast Nature's Swiftness\n/cast Healing Wave", "CC Swift Heal", SHAMAN):find("/stopcasting", 1, true) ~= nil, text("CC Swift Heal"))
local WARLOCK = known("WARLOCK", "Affliction", 30, { "Shadow Bolt", "Bane of Agony", "Amplify Curse", "Summon Imp" })
check("CC Pull of an Affliction Warlock now amplifies", since("#showtooltip\n/petattack [harm,nodead]\n/cast Bane of Agony", "CC Pull", WARLOCK):find("/cast Amplify Curse\n/cast Bane of Agony", 1, true) ~= nil, text("CC Pull"))
-- 1.1 wrote another CC Pull with Vanguard. The talent goes (or the other talent set is on), and the macro is of use again.
local GUARD = known("WARRIOR", "Protection", 30, { "Charge", "Battle Stance", "Defensive Stance" })
local vanguard = "#showtooltip Charge\n/startattack [harm,nodead]\n/cast [nocombat,stance:3] Defensive Stance\n/cast Charge"
M.macros = {}; own("CC Pull", vanguard)
login({ schema = 3, welcomed = true, specChoice = "Arms" }, T.load, GUARD)
check("CC Pull of 1.1 with Vanguard is the coach's, and follows", text("CC Pull"):find("stance:2/3] Battle Stance", 1, true) ~= nil, text("CC Pull"))

-- Two changes close together: the second one must not be forgotten.
M.macros = {}
login({ schema = 99, welcomed = true })
ns.C.macroGap = 3   -- the tests switch it off, the game has one
run("macros"); learn(980)
check("a spell learned right after a rewrite still reaches the macro", text("CC Pull") == "#showtooltip\n/cast Bane of Agony", text("CC Pull"))

-- 8. Charge: only for a Warrior who has a stance to leave
local function charge(level, names, talents)
  local hero = known("WARRIOR", "Protection", level, names)
  M.macros = {}
  login({ schema = 99, welcomed = true, specChoice = "Protection" }, T.load, hero)
  local s = setmetatable({ talent = function() return talents end }, { __index = ns.C.lastState })
  for _, m in ipairs(ns.Engine.macros(ns.C.profile, s)) do if m.name == "CC Pull" then return m.body end end
end
check("one stance: the plain button does it", charge(8, { "Charge", "Battle Stance" }, 0) == nil)
check("two: the macro goes to Battle Stance first", charge(20, { "Charge", "Battle Stance", "Defensive Stance" }, 0)
  == "#showtooltip Charge\n/startattack [harm,nodead]\n/cast [nocombat,stance:2/3] Battle Stance\n/cast Charge")
check("Vanguard: no macro", charge(30, { "Charge", "Battle Stance", "Defensive Stance" }, 1) == nil)
check("...nor while the talents cannot be read", charge(30, { "Charge", "Battle Stance", "Defensive Stance" }, nil) == nil)

-- 9. Offered one at a time, made when it gets a button, and explained in three places
local MAGE = known("MAGE", "Frost", 30, { "Frostbolt", "Fireball", "Counterspell", "Ice Block" })
MAGE.spells[5019], MAGE.book[#MAGE.book + 1], MAGE.equipped = { name = "Shoot", cost = 0 }, 5019, { [18] = 1 }
local function newKeys() return select(2, T.journey(ns):gsub("New key: ", "")) end
M.macros = {}
login({ schema = 99, welcomed = true }, T.load, MAGE)
check("a macro that became possible is on the journey list, one at a time", newKeys() == 1 and T.journey(ns):find("New key: CC Wand", 1, true) ~= nil, T.journey(ns))
check("...with what it does, why, and how to get it", hintOf("New key"):find("Starts your wand. On the plain button a second press stops the wand. /coach bar puts it on a free button. None free? Type /coach macros", 1, true) ~= nil, hintOf("New key"))
check("nothing is made by itself", #M.macros == 0, #M.macros)
ClassCoachCharDB.putAway["macro CC Wand"] = true; ns.C.journey = nil; wait(1)
check("put away, the next one takes its place", newKeys() == 1 and not T.journey(ns):find("CC Wand", 1, true), T.journey(ns))
ClassCoachCharDB.putAway = {}; ns.C.journey = nil; wait(1)
local page = ns.Window.show("Action bars")
check("the settings window lists them", page.macros.text:find("CC Stop (not made yet): Stops your own cast, then the enemy's. Counterspell cannot wait", 1, true) ~= nil, page.macros.text)
for i = 1, 12 do M.P.actions[i] = { item = 1 } end   -- no room on the main bar, where the wand belongs, nor on the others but for one
for i = 49, 72 do M.P.actions[i] = { item = 1 } end
M.P.actions[64] = nil; M.fire("ACTIONBAR_SLOT_CHANGED"); wait(3)
run("bar")
check("/coach bar makes only the macro that gets a button", #M.macros == 1 and M.P.actions[64].macro == M.macros[1].name, #M.macros)
for i = 1, 72 do M.P.actions[i] = nil end
M.fire("ACTIONBAR_SLOT_CHANGED"); wait(3); run("bar"); wait(3)
page.scripts.OnUpdate(page, 0.6)
check("the open page follows", page.macros.text:find("CC Stop (on your bar)", 1, true) ~= nil, page.macros.text)
check("...with room, all of them", text("CC Wand") and text("CC Stop") and text("CC Block") and #M.macros == 3, #M.macros)
check("then the list has no more to say", newKeys() == 0, T.journey(ns))
edit("CC Stop", "/dance")
M.P.actions[64] = nil
for slot, a in pairs(M.P.actions) do if type(a) == "table" and a.macro == "CC Block" then M.P.actions[slot] = nil end end
M.fire("ACTIONBAR_SLOT_CHANGED"); wait(3)
said = run("macros")
check("/coach macros says where each one is", said:find("CC Wand (on your bar)", 1, true) and said:find("CC Stop (not the coach's text)", 1, true) and said:find("CC Block (not on a bar)", 1, true), said)
table.remove(M.macros, GetMacroIndexByName("CC Wand")); wait(3)
check("a macro the player deleted is not offered again", newKeys() == 0, T.journey(ns))

M.macros = {}
for i = 1, 29 do own("Mine " .. i, "/dance") end
login({ schema = 99, welcomed = true }, T.load, MAGE)
said = run("bar")
check("room for one more: one macro, plain spells for the rest, and a line that says so", #M.macros == 30 and said:find("Your list of macros is full", 1, true) ~= nil
  and T.barRow(61):find("2139", 1, true) ~= nil, said .. " / " .. T.barRow(61))
wait(3); check("...and nothing new is offered then", newKeys() == 0)

-- 10. The whole list
login({ schema = 99, welcomed = true }, T.load, { class = "TINKER", className = "Tinker" })   -- no class of ours: every profile stays loaded
local kinds, names = 0, {}
for _, p in ipairs(ns.Profiles.list) do
  for _, m in ipairs(p.macros or {}) do if not names[m.name] then names[m.name], kinds = true, kinds + 1 end end
end
check("eighteen names in the classes, and CC Rest", kinds == 18, kinds)
check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
