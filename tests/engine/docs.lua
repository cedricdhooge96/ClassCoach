-- The documents tell the truth: what they name is there, and what is there is named. A document that nobody
-- checks goes on describing the addon of three versions ago. (The pictures: tools/shots/gallery.sh --check.)
local T = ...
local check = T.check

local function read(path)
  local file = io.open(T.ROOT .. "/" .. path, "rb")
  if not file then return nil end
  local text = file:read("*a")
  file:close()
  return text
end
local function plain(text, words) return text:find(words, 1, true) ~= nil end

local source, files = {}, {}
for file in read("ClassCoach/ClassCoach.toc"):gmatch("[^\r\n]+") do
  if file:find("%.lua$") then
    file = file:gsub("\\", "/")
    files[#files + 1] = file
    source[#source + 1] = read("ClassCoach/" .. file)
  end
end
source = table.concat(source, "\n")
local guide, claude, gallery = read("ClassCoach/README.md"), read("CLAUDE.md"), read("tools/shots/gallery.sh")

-- 1. A link or a picture goes to a file that exists
for _, doc in ipairs({ "README.md", "ClassCoach/README.md", "CONTRIBUTING.md", "docs/EXTENDING.md", "docs/CURSEFORGE.md" }) do
  local text = read(doc)
  for target in text:gmatch("%]%(([^)#%s]+)") do
    local own = target:match("^https://raw%.githubusercontent%.com/cedricdhooge96/ClassCoach/main/(.+)") or target:match("^https://github%.com/cedricdhooge96/ClassCoach/blob/main/(.+)")
    if own or not target:find("^%a+:") then
      local path = own or (doc:match("^(.*/)") or "") .. target
      if path ~= "docs/images" then check(doc .. " links to a file that exists: " .. target, read(path) ~= nil) end
    end
  end
end

-- 2. The commands of the guide are those of /coach help
local told = {}
for command in guide:gmatch("\n| `(/coach[^`]*)` |") do told[command] = true end
for command in (source:gsub("more = ", "help = ")):gmatch('help = "(/coach[ %a]*) %- ') do
  check("the guide names " .. command, told[command])
  told[command] = nil
end
told["/coach help"] = nil
check("the guide names no command that /coach help does not", next(told) == nil, next(told))

-- 3. The pages of the window, and every button or setting that the guide writes in italics
local ns = T.load()
local words = {}
for _, page in ipairs(ns.Window.PAGES) do
  words[page.name] = true
  check("the guide has the page " .. page.name, guide:find("\n| [^|]*" .. page.name .. "[^|]* |") ~= nil)
end
for name in (guide:gsub("%*%*", "")):gmatch("%*([^*\n]+)%*") do
  check("the guide's \"" .. name .. "\" is in the addon", words[name] or plain(source, name))
end

-- 4. CLAUDE.md, the map for who changes the addon: every file and every scenario is on it
for _, file in ipairs(files) do
  local name = file:match("([^/]+)%.lua$")
  if not file:find("^Profiles/") then check("CLAUDE.md names " .. file, claude:find("%f[%w]" .. name .. "%f[%W]") ~= nil) end
end
local function listing(folder, ending)
  local out = {}
  for name in io.popen(("cd '%s' && ls %s"):format(T.ROOT, folder)):lines() do
    if name:sub(-#ending) == ending then out[#out + 1] = name:sub(1, -#ending - 1) end
  end
  return out
end
local scenarios = read(".claude/rules/tests.md")
for _, name in ipairs(listing("tests/engine", ".lua")) do check(".claude/rules/tests.md names the scenario " .. name, plain(scenarios, "`" .. name .. "`")) end

-- The council: a seat that is named has its file, and a rule is about files that exist (else it never loads, and nobody notices)
local skill, council = read(".claude/skills/council/SKILL.md"), read(".claude/workflows/council.js")
for _, name in ipairs(listing(".claude/agents", ".md")) do
  local seat = read(".claude/agents/" .. name .. ".md")
  local runsOn = (seat:match("\nmodel: (%w+)") or "?") .. " " .. (seat:match("\neffort: (%w+)") or "?")
  check(name .. " runs on no more than Opus with medium effort (Cedric's hard rule)", ({ ["opus low"] = 1, ["opus medium"] = 1, ["sonnet low"] = 1, ["sonnet medium"] = 1, ["sonnet high"] = 1 })[runsOn] ~= nil, runsOn)
  check("the workflow's fallback runs " .. name .. " as its file says", plain(council, ("'%s': '%s'"):format(name, runsOn)), runsOn)
  check("the council's skill and its workflow name " .. name, plain(skill, "`" .. name .. "`") and plain(council, "'" .. name .. "'"))
end
for name in skill:gmatch("\n| `([%a-]+)` |") do check("the seat " .. name .. " has its file", read(".claude/agents/" .. name .. ".md") ~= nil) end
for _, name in ipairs(listing(".claude/rules", ".md")) do
  check("CLAUDE.md names the rule " .. name, plain(claude, "`" .. name .. ".md`"))
  for path in read(".claude/rules/" .. name .. ".md"):match("^%-%-%-\n(.-)\n%-%-%-"):gmatch('"([^"]+)"') do
    local folder, files = path:match("^(.*/){([^}]+)}")
    for file in (files or path):gmatch("[^,]+") do
      local whole = (folder or "") .. file .. (files and path:match("}(.*)$") or "")
      if not whole:find("*", 1, true) then check(name .. ".md is about a file that exists: " .. whole, read(whole) ~= nil) end
    end
  end
end

-- 5. Every picture is one that gallery.sh makes, and is used
local pictures = listing("docs/images", ".png")
check("there are pictures", #pictures > 0)
for _, name in ipairs(pictures) do
  check("gallery.sh makes docs/images/" .. name .. ".png", plain(gallery, "\n" .. name .. " "))
end
check("no errors logged", T.errors() == 0)
