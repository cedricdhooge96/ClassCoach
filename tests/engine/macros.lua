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
check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
