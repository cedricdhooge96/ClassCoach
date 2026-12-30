-- What the daily Forever check must know about the profiles, for tools/forever_spells.py:
--   SHAMAN|Restoration|names|Riptide          a list, bar, build ... of the spec holds this text
--   SHAMAN|Restoration|spell|Riptide|12|40    its spells hold it; cooldown and level where the profile types them
--   SHAMAN|Restoration|source|Icy Veins|2026-12-27
-- Run from the repository: lua5.1 tools/profile_facts.lua
print_real = print
local T = dofile("tests/lib.lua")

-- Without Data/Spells.lua: RegisterProfile fills what a profile leaves out from it, and
-- what the profile types itself is the question here.
local ns = { SpellData = setmetatable({}, { __index = function() return {} end }) }
for _, path in ipairs(T.tocFiles()) do
  if path:match("/Core/") or path:match("/Data/") and not path:match("/Spells%.lua$") or path:match("/Profiles/") then
    assert(loadfile(path))("ClassCoach", ns)
  end
end

local function number(v) return type(v) == "number" and v or "" end
for _, p in ipairs(ns.Profiles.list) do
  local function say(...) io.write(table.concat({ p.class, p.spec, ... }, "|"), "\n") end
  local seen = {}
  local function walk(v)
    if type(v) == "string" then
      v = v:gsub("^book:", "")   -- a bar entry for a spell the profile does not list
      if not seen[v] and #v < 60 and not v:find("[|\n]") then seen[v] = true; say("names", v) end
    elseif type(v) == "table" and not seen[v] then
      seen[v] = true
      for k, inner in pairs(v) do walk(k); walk(inner) end
    end
  end
  for field, v in pairs(p) do if field ~= "spells" then walk(v) end end
  for name, spell in pairs(p.spells) do
    if not spell.racial then say("spell", name, number(spell.cdTime), number(spell.learn)) end
  end
  for _, s in ipairs(p.sources or {}) do say("source", s.site or s[1], s.read or "") end
end
