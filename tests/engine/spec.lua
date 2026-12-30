-- Which profile of your class is used: the one whose builds hold your talent points. Forever has one
-- talent tree per class, so counting points per tree says nothing.
local T = ...
local M = T.M
local check = T.check
local D = T.duel

local function talents(ranks)
  local tree = {}
  for _, name in ipairs({ "Common Ground", "Sharp Edge", "Long Reach", "Soft Hands" }) do tree[#tree + 1] = { name = name, max = 5, rank = ranks[name] or 0 } end
  M.P.tree = tree
end
local function spec(ns) return ns.C.profile.spec end

-- 1. The talents become readable a while after login, and no event says so
ClassCoachDB, ClassCoachCharDB = nil, nil
local ns = D.login("auto")
check("nothing readable: the default", spec(ns) == "Blade" and ns.C.profileWhy == "default", spec(ns) .. " " .. ns.C.profileWhy)
talents({ ["Common Ground"] = 5, ["Long Reach"] = 2 }); D.look(ns, 3)
check("your points are in the Archer's builds", spec(ns) == "Archer" and ns.C.profileWhy == "talents", spec(ns) .. " " .. ns.C.profileWhy)
D.look(ns, 3)
check("and his spells are read", ns.C.spells.Volley ~= nil and ns.C.lastState.meta == ns.C.profile.spells)

-- 2. A tie changes nothing; other points do
talents({ ["Common Ground"] = 5 }); M.fire("PLAYER_TALENT_UPDATE"); D.look(ns, 3)
check("points that fit every build: the profile in use stays", spec(ns) == "Archer", spec(ns))
local char = ClassCoachCharDB
ns = T.frozen("tests/fixtures/duelist.lua"); D.look(ns, 3)
check("also after a /reload", ClassCoachCharDB == char and spec(ns) == "Archer", spec(ns))
talents({ ["Common Ground"] = 5, ["Soft Hands"] = 1 }); M.fire("PLAYER_TALENT_UPDATE"); D.look(ns, 3)
check("one point tells them apart", spec(ns) == "Mender", spec(ns))
M.P.tree[2].staged = 3; M.fire("TRAIT_CONFIG_UPDATED"); D.look(ns, 3)
check("points you clicked but did not apply do not count", spec(ns) == "Mender", spec(ns))
M.P.tree[2].staged = nil

-- 3. Your own choice wins
ClassCoachCharDB.specChoice = "Blade"; D.look(ns, 3)
check("the profile you chose yourself", spec(ns) == "Blade" and ns.C.profileWhy == "chosen", spec(ns))
ClassCoachCharDB.specChoice = "auto"; D.look(ns, 3)
check("and back to what your talents say", spec(ns) == "Mender", spec(ns))
check("no errors logged", ns.C.lastError == nil and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))

-- A respec: with every point taken back the old spec must not hold on (a Mage going from Arcane to Frost)
local before = spec(ns)
talents({ ["Common Ground"] = 0, ["Soft Hands"] = 0 }); M.fire("PLAYER_TALENT_UPDATE"); D.look(ns, 3)
check("a respec: the default profile until your points say more", before == "Mender" and spec(ns) ~= "Mender", spec(ns))
talents({ ["Common Ground"] = 2, ["Soft Hands"] = 0 }); M.fire("PLAYER_TALENT_UPDATE"); D.look(ns, 3)
check("also with the first shared points", spec(ns) ~= "Mender", spec(ns))

-- 4. Every class of the addon: walked point by point, each build leads to its own profile, and on the way
-- the coach never goes back to one it left. The Mage's Fire build holds only points of the finished Arcane
-- build until level 45: he was coached as Arcane all that time.
ns = T.load()
local at = {}   -- "MAGE Fire 1" -> the level from which its profile is used
for _, p in ipairs(ns.Profiles.list) do
  local mine = ns.Profiles.forClass(p.class)
  ns.C.class = p.class
  local builds = #mine > 1 and ns.C.buildsFor(p) or {}
  for i, build in ipairs(builds) do
    local have, last, left, back = { list = {}, byName = {}, spent = 0 }, nil, {}, nil
    for _, q in ipairs(mine) do if q.default then last = q.spec end end
    local fits = {}   -- the same points are judged twice: with a profile in use, and without
    local function outside(q)
      if not fits[q] then fits[q] = { ns.Engine.pointsOutside(ns.C.buildsFor(q), have) } end
      return fits[q][1], fits[q][2]
    end
    local strays
    for k, step in ipairs(build.order) do
      local key = ns.API.talentKey(step.name)
      if not have.byName[key] then have.byName[key] = { name = step.name, rank = 0, max = 5 }; table.insert(have.list, have.byName[key]) end
      have.byName[key].rank, have.spent, fits = have.byName[key].rank + 1, k, {}
      local now = ns.Profiles.choose(p.class, nil, outside, last).spec
      if now ~= last then
        if left[now] then back = k + 9 end
        left[last], last = true, now
        at[p.class .. " " .. p.spec .. " " .. i] = k + 9
      end
      -- a login without a profile in use: only one that these points fit as well
      local fresh = ns.Profiles.choose(p.class, nil, outside)
      local extra, ahead = outside(fresh)
      if extra + ahead > 0 then strays = k + 9 end
    end
    local name = ("%s %s, %s"):format(p.class, p.spec, build.name)
    -- Feral Tank also offers the build of Feral: who tanks with that one says so himself
    local shared = p.spec == "Feral Tank" and i > 1
    check(name .. ": its own points pick its profile", last == p.spec or shared, last)
    check(name .. ": no profile comes back that was left", back == nil, back)
    check(name .. ": after a login too", strays == nil, strays)
  end
end
check("the Mage's Fire build: soon after its first own point, at level 27", (at["MAGE Fire 1"] or 60) <= 30, at["MAGE Fire 1"])
check("an Elemental Shaman does not swing until level 15", (at["SHAMAN Elemental 1"] or 60) <= 12, at["SHAMAN Elemental 1"])

-- 5. After the login only your own class is kept: the other eight were most of the addon's memory
local function login(class)
  M.player({ class = class, className = class, level = 20, spells = { [172] = { name = "Corruption", cost = 35 } }, book = { 172 } })
  ClassCoachDB, ClassCoachCharDB, ns = nil, nil, nil
  collectgarbage(); collectgarbage()
  local before = collectgarbage("count")
  ns = T.load()
  collectgarbage(); collectgarbage()
  return collectgarbage("count") - before
end
login("TINKER")   -- the first login also reads the files
local all, own = login("TINKER"), login("WARLOCK")
local classes, known, links = {}, {}, 0
for _, p in ipairs(ns.Profiles.list) do classes[p.class] = true end
for class in pairs(ns.SpellData) do known[#known + 1] = class end
for _, site in pairs(ns.TalentLinks) do for class in pairs(site) do links = links + (class == "WARLOCK" and 1 or 100) end end
check("a Warlock keeps the Warlock's guides, spells and talents, and the guide for a class without one", classes.WARLOCK and classes.ANY and not classes.MAGE
  and #ns.Profiles.forClass("WARLOCK") == 3 and table.concat(known) == "WARLOCK" and links == 2, table.concat(known, " ") .. " " .. links)
check("the rest is really gone from memory: more than a megabyte", all - own > 1024, ("%d and %d KB"):format(all, own))
SlashCmdList.CLASSCOACH("spec Destruction"); D.look(ns, 1)
check("another spec of your class still works", spec(ns) == "Destruction", spec(ns))
M.printed = {}
SlashCmdList.CLASSCOACH("build https://www.icy-veins.com/wow-forever/frost-mage-talent-calculator#tc-abc")
SlashCmdList.CLASSCOACH("build https://www.icy-veins.com/wow-forever/mage-talent-calculator#tc-abc")
check("a link for another class is still told apart", M.printed[2]:find("That link is a mage build; your character is a warlock.", 1, true) ~= nil, table.concat(M.printed, " | "))
-- a client that says your class only later
local real = UnitClass
UnitClass = function() end
login("WARLOCK")
check("your class is not known yet: nothing is thrown away", #ns.Profiles.forClass("MAGE") == 3 and ns.C.profile.class == "ANY")
UnitClass = real
M.fire("PLAYER_TALENT_UPDATE"); D.look(ns, 3)
check("...and your guide is found once it is", ns.C.profile.class == "WARLOCK", ns.C.profile.class)
