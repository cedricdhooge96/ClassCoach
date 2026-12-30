-- The CC macros: whose text is it, which are offered, and what the player reads about them.
local T = ...
local M = T.M
local check, tick = T.check, T.tick

local ns
local BOOK = { [686] = { name = "Shadow Bolt", cost = 25 }, [172] = { name = "Corruption", cost = 35 }, [980] = { name = "Bane of Agony", cost = 25 },
  [5019] = { name = "Shoot", cost = 0 } }
local function wait(seconds) for _ = 1, (seconds or 8) * 2 do M.advance(0.5); tick(ns) end end
local function login(char, load, more)
  local player = { class = "WARLOCK", className = "Warlock", level = 30, mana = 900, maxMana = 900, spells = BOOK, book = { 686, 172, 5019 }, equipped = { [18] = 1 } }
  for k, v in pairs(more or {}) do player[k] = v end
  M.player(player)
  M.printed = {}
  ClassCoachDB, ClassCoachCharDB = {}, char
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
local function rest(before)
  M.macros = {}; own("CC Rest", before)
  login({ schema = 3, welcomed = true })
  M.P.bag = WATER; M.fire("BAG_UPDATE_DELAYED"); wait()
  return text("CC Rest")
end
check("CC Rest with only the coach's own lines is the coach's", rest("#showtooltip\n/use item:159\n/use item:4540") == "#showtooltip\n/use item:1179", text("CC Rest"))
local mine = "#showtooltip\n/use item:159\n/sit"
check("a CC Rest the player made is his", rest(mine) == mine, text("CC Rest"))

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
check("its tooltip says what to do, and how to put it away", row ~= nil and row.hint:find("Drag Shadow Bolt from your spellbook", 1, true) ~= nil and row.hint:find("Right-click", 1, true) ~= nil)
row.scripts.OnMouseUp(row, "LeftButton"); wait(3)
check("a left click does nothing", T.journey(ns):find(OLD, 1, true) ~= nil)
row.scripts.OnMouseUp(row, "RightButton"); wait(1)
check("a right-click puts it away", not T.journey(ns):find(OLD, 1, true), T.journey(ns))
login(ClassCoachCharDB, T.load, { spells = M.P.spells, book = { T1, T2, T3 }, actions = { [1] = T2 } })
check("...for good", not T.journey(ns):find(OLD, 1, true), T.journey(ns))
check("the newest rank: nothing to say", not ranks({ [1] = T3 }):find("old rank", 1, true))
check("the newest is also on a button: the low one is there on purpose", not ranks({ [1] = T1, [2] = T3 }):find("old rank", 1, true))
check("on a bar nobody sees: nothing", not ranks({ [100] = T1 }):find("old rank", 1, true))
check("the cheapest Drain Soul is for the Soul Shard", not ranks({ [1] = 1120 }, { 686, 1120, 8288 }):find("old rank", 1, true))
check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
