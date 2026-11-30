-- Prints every profile spell as "CLASS|key|learn|id,id,...", for tools/forever_spells.py.
-- Loads the data and profile files the way the .toc does, with no game around them.
-- Run from the repository root: lua5.1 tools/profile_spells.lua
local ns = { Engine = {} }
local function load(path) assert(loadfile(path))("ClassCoach", ns) end
load("ClassCoach/Core/Profiles.lua")
for line in io.lines("ClassCoach/ClassCoach.toc") do
  local file = line:match("^(Data\\Racials%.lua)$") or line:match("^(Profiles\\.+%.lua)$")
  if file then load("ClassCoach/" .. file:gsub("\\", "/")) end
end
local rows = {}
for _, p in ipairs(ns.Profiles.list) do
  if p.class ~= "ANY" then
    for key, meta in pairs(p.spells) do
      if not meta.racial then
        rows[#rows + 1] = ("%s|%s|%s|%s"):format(p.class, key, meta.learn or "", table.concat(meta.ids or {}, ","))
      end
    end
  end
end
table.sort(rows)
local seen = {}
for _, r in ipairs(rows) do if not seen[r] then seen[r] = true; print(r) end end
