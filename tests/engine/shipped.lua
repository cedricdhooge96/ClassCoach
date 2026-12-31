-- What ships: every file on disk is loaded, every profile is accepted as written, and
-- every talent build can be followed.
local T = ...
local M, ROOT = T.M, T.ROOT
local check = T.check

local inToc = {}
for _, path in ipairs(T.tocFiles()) do
  local file = io.open(ROOT .. "/" .. path)
  check(path .. " is in the .toc, and on disk", file ~= nil)
  if file then file:close() end
  inToc[path] = true
end
-- a class file left out of the .toc gives a player of that class the generic coach, and nothing says so
for path in io.popen("cd " .. ROOT .. " && find ClassCoach -name '*.lua'"):lines() do
  check(path .. " is on disk, and in the .toc", inToc[path] == true)
end

-- What a player reads: his class in the README, and a changelog that is not the list of commits
local function read(path) local file = io.open(ROOT .. "/" .. path); local s = file and file:read("*a") or ""; if file then file:close() end return s end
local readme, changelog = read("ClassCoach/README.md"), read("CHANGELOG.md")
check("the packager publishes CHANGELOG.md", read(".pkgmeta"):find("\nmanual%-changelog:\n%s+filename: CHANGELOG%.md\n%s+markup%-type: markdown\n") ~= nil)
check("it has a version, and nothing meant for developers", changelog:find("\n## %d+%.%d+%.%d+\n") ~= nil and not changelog:find("Co-Authored-By", 1, true) and not changelog:find("tests/", 1, true))
check("the table of classes in the README is filled in (every class and spec)", not readme:find("CLASS TABLE", 1, true))

M.player({ class = "TINKER", className = "Tinker", level = 1 })
local ns = T.load()
check("no profile is left out", #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, "; "))
for _, p in ipairs(ns.Profiles.list) do
  for key, spell in pairs(p.spells) do
    -- a misspelled name has no ids: the coach would never suggest it, and say nothing
    check(p.class .. " " .. key .. " is a spell of Forever (Data/Spells.lua), or names its own ids", spell.racial or type(spell.ids) == "table" and #spell.ids > 0)
  end
  local talents = {}
  for _, name in pairs(p.class ~= "ANY" and ns.TalentLinks.iv[p.class] or {}) do talents[ns.API.talentKey(name)] = true end
  for _, b in ipairs(p.builds) do
    local built, why
    if b.points then built = ns.Engine.talentOrder(b.points) else built, why = ns.Engine.decodeBuild(b.link, p.class, ns.TalentLinks) end
    check(p.class .. " build, 51 points: " .. b.name, built ~= nil and #built == 51, tostring(why) .. " " .. (built and #built or 0))
    for _, step in ipairs(built or {}) do
      if not talents[ns.API.talentKey(step.name)] then check(p.class .. " " .. b.name .. ": a talent of Forever", false, step.name) end
    end
  end
  if p.group then   -- a line that asks for a spell under a name the profile does not have never shows
    local s = ns.Engine.newState({ level = 60, spells = setmetatable({}, { __index = function(_, key) return p.spells[key] end }), meta = p.spells, check = {} })
    local said = type(p.group) == "function" and p.group(s) or type(p.group) == "string" and p.group
    check(p.class .. "/" .. p.spec .. ": its line for a dungeon group shows at 60", type(said) == "string" and #said > 0, tostring(said))
  end
  local sites = {}
  for _, src in ipairs(p.sources) do if src.url and src.read then sites[src.site] = true end end
  local first = next(sites)
  local who = p.class .. "/" .. p.spec
  if p.class ~= "ANY" then
    -- "| Shaman | Enhancement | ...": the class and the spec in one row
    local named, class = false, p.class:sub(1, 1) .. p.class:sub(2):lower()
    for row in readme:gmatch("\n(|[^\n]*)") do named = named or row:find(class, 1, true) ~= nil and row:find(p.spec, 1, true) ~= nil end
    check(who .. " is in the README's table of classes (every class and spec)", named)
    check(who .. " names two different sites that were read, with the date", first ~= nil and next(sites, first) ~= nil)
  end
end
-- The same job on the same button for every class (Core/Keys.lua): what stops a cast is the first
-- emergency, and the healing potion is among the six that Shift with a number presses.
local STOPS = { ["macro:CC Stop"] = true, ["macro:CC Interrupt"] = true }
for _, p in ipairs(ns.Profiles.list) do
  local stop, potion
  for i, candidates in ipairs(p.bars and p.bars.react or {}) do
    for _, c in ipairs(candidates) do
      if STOPS[c] or p.spells[c] and p.spells[c].interrupt then stop = stop or i end
      if c == "item:healingpotion" then potion = i end
    end
  end
  if p.bars then
    check(p.class .. "/" .. p.spec .. ": what stops a cast is the first emergency", stop == nil or stop == 1, stop)
    check(p.class .. "/" .. p.spec .. ": the healing potion is among the first six", potion ~= nil and potion <= 6, potion)
  end
end

-- Without Action Bar 4 its group stands behind prep, on twelve buttons. Demonology has one more than fits.
local OVER = { ["WARLOCK/Demonology"] = 13 }
for _, p in ipairs(ns.Profiles.list) do
  local who = p.class .. "/" .. p.spec
  if p.bars then
    local n, hearth = #p.bars.prep + #(p.bars.bag or {}), false
    for _, candidates in ipairs(p.bars.bag or {}) do hearth = hearth or candidates[1] == "item:hearth" and candidates == p.bars.bag[1] end
    check(who .. ": prep and bag fit on one bar", n <= (OVER[who] or 12), n)
    check(who .. ": the way home has the first button of its bar", hearth)
  end
end
for _, p in ipairs(ns.Profiles.list) do
  for _, m in ipairs(p.milestones or {}) do
    if m.level == 40 and type(m.text) == "string" and m.text:find("second ", 1, true) then check(p.class .. ": the second set of talents has one line, the shared one", false, m.text) end
  end
end

-- Each side reads its own cities, in every milestone of every class
local OTHERS = { Horde = { "Stormwind", "Ironforge", "Darnassus" }, Alliance = { "Orgrimmar", "Thunder Bluff", "Undercity" } }
for side, cities in pairs(OTHERS) do
  local wrong = {}
  local function look(owner, list)
    for _, m in ipairs(list or {}) do
      local s = ns.Engine.newState({ level = m.level, faction = side, spells = {}, keys = {}, buffs = {}, check = {}, journey = {} })
      local words = ns.Engine.text(m.hint, s) or ""
      for _, city in ipairs(cities) do if words:find(city, 1, true) then wrong[#wrong + 1] = owner .. " " .. m.level .. ": " .. city end end
    end
  end
  for _, p in ipairs(ns.Profiles.list) do look(p.class .. "/" .. tostring(p.spec), p.milestones) end
  look("everybody", ns.JourneyData.milestones)
  check(side .. " reads no city of the other side", #wrong == 0, table.concat(wrong, "; "))
end
