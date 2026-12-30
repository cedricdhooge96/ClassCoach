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

-- 4. Every class of the addon: a finished build picks its own profile
ns = T.load()
for _, p in ipairs(ns.Profiles.list) do
  local mine = ns.Profiles.forClass(p.class)
  ns.C.class = p.class
  local build = #mine > 1 and ns.C.buildsFor(p)[1]
  if build then
    local have, spent = { list = {}, byName = {} }, 0
    for _, step in ipairs(build.order) do
      local key = ns.API.talentKey(step.name)
      if not have.byName[key] then have.byName[key] = { name = step.name, rank = 0, max = 5 }; table.insert(have.list, have.byName[key]) end
      have.byName[key].rank, spent = have.byName[key].rank + 1, spent + 1
    end
    local chosen = ns.Profiles.choose(p.class, nil, function(other) return ns.Engine.pointsOutside(ns.C.buildsFor(other), have) end)
    check(("%s %s: its own build of %d points picks it"):format(p.class, p.spec, spent), chosen == p, chosen.spec)
  end
end
