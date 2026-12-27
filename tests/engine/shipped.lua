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

M.player({ class = "TINKER", className = "Tinker", level = 1 })
local ns = T.load()
check("no profile is left out", #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, "; "))
for _, p in ipairs(ns.Profiles.list) do
  for key, spell in pairs(p.spells) do
    -- a misspelled name has no ids: the coach would never suggest it, and say nothing
    check(p.class .. " " .. key .. " is a spell of Forever (Data/Spells.lua), or names its own ids", spell.racial or type(spell.ids) == "table" and #spell.ids > 0)
  end
  for _, b in ipairs(p.builds or {}) do
    local built, why = ns.Engine.decodeBuild(b.link, p.class, ns.TalentLinks)
    check(p.class .. " build link: " .. b.name, built ~= nil and #built == 51, tostring(why) .. " " .. (built and #built or 0))
  end
end
