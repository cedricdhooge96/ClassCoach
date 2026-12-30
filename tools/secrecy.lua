-- Writes tests/fixtures/widgets.lua: which methods every kind of frame, texture and text has. And
-- tests/fixtures/secrecy.lua: what Blizzard's documentation says the client hides, for every
-- game function in NEEDS (Core/API.lua) and every event the addon listens to. The tests run
-- offline, so they compare the fake client with this copy. Run it again after a client build:
--   lua5.1 tools/secrecy.lua <wow-ui-source, branch "forever">     (github.com/Gethe/wow-ui-source)
local SOURCE = assert(arg[1], "usage: lua5.1 tools/secrecy.lua <folder of wow-ui-source>")
local DOCS = SOURCE .. "/Interface/AddOns/Blizzard_APIDocumentationGenerated/"

local function read(path) local f = assert(io.open(path)); local s = f:read("*a"); f:close(); return s end

-- "SecretWhenInCombat", or the names of the values that are hidden by themselves
local function hides(entry)
  local flags = {}
  for flag, on in pairs(entry) do
    if on == true and type(flag) == "string" and (flag:find("^SecretWhen") or flag == "SecretReturns") then flags[#flags + 1] = flag end
  end
  for _, list in ipairs({ entry.Returns or {}, entry.Payload or {} }) do
    for _, value in ipairs(list) do if value.SecretValue then flags[#flags + 1] = "value:" .. value.Name end end
  end
  table.sort(flags)
  return table.concat(flags, " ")
end

local documented, widgets = {}, {}   -- widgets: { [part of an object] = its methods }
local anything = setmetatable({}, { __index = function() return setmetatable({}, { __index = function() return 0 end }) end })
local env = setmetatable({ Enum = anything, Constants = anything, APIDocumentation = { AddDocumentationTable = function(_, t)
  if t.Type == "ScriptObject" then
    local list = {}
    for _, f in ipairs(t.Functions or {}) do list[#list + 1] = f.Name end
    table.sort(list)
    widgets[t.Name] = table.concat(list, " ")
    return
  end
  for _, f in ipairs(t.Functions or {}) do
    local space = f.Namespace or t.Namespace
    documented[(space and space ~= "" and space .. "." or "") .. f.Name] = hides(f)
  end
  for _, e in ipairs(t.Events or {}) do documented[e.LiteralName] = hides(e) end
end } }, { __index = _G })
for file in io.popen('ls "' .. DOCS .. '"'):lines() do
  if file:find("%.lua$") then pcall(setfenv(assert(loadstring(read(DOCS .. file), file)), env)) end
end

-- The methods of frames, textures and texts, for the fake client. All of them, not only those the addon calls
-- today: a new call that the client knows should not need this tool. Written first: the fake client reads it.
local parts, kinds = { "-- The methods each part of a frame, texture or text has, from Blizzard's own documentation. Written by tools/secrecy.lua; do not edit.", "return {" }, {}
for name in pairs(widgets) do if name:find("^Simple") and not name:find("Anim[A-Z]") or name == "SimpleAnimatableObjectAPI" or name == "FrameAPITooltip" or name == "FrameAPICooldown" then kinds[#kinds + 1] = name end end
table.sort(kinds)
for _, name in ipairs(kinds) do parts[#parts + 1] = ("  %s = %q,"):format(name, widgets[name]) end
parts[#parts + 1] = "}\n"
local w = assert(io.open("tests/fixtures/widgets.lua", "w"))
w:write(table.concat(parts, "\n")); w:close()
print(#kinds .. " kinds of object written to tests/fixtures/widgets.lua")

local names, seen = {}, {}
local function add(name) if not seen[name] then seen[name] = true; names[#names + 1] = name end end
for name in read("ClassCoach/Core/API.lua"):match("local NEEDS = (%b{})"):gmatch('"([%w_%.]+)"') do add(name) end
print_real = print
local T = dofile("tests/lib.lua")
T.load()
for _, frame in ipairs(T.M.frames) do for event in pairs(frame.events or {}) do add(event) end end
table.sort(names)

local out = { "-- What the client hides, from Blizzard's own documentation. Written by tools/secrecy.lua; do not edit.",
  "-- \"\" = never hidden; false = not in the documentation, so unknown.",
  ("return { build = %q, flags = {"):format((read(SOURCE .. "/version.txt"):gsub("%s+$", ""))) }
for _, name in ipairs(names) do
  out[#out + 1] = ("  [%q] = %s,"):format(name, documented[name] and ("%q"):format(documented[name]) or "false")
end
out[#out + 1] = "} }\n"
local f = assert(io.open("tests/fixtures/secrecy.lua", "w"))
f:write(table.concat(out, "\n")); f:close()
print_real(#names .. " names written to tests/fixtures/secrecy.lua")
