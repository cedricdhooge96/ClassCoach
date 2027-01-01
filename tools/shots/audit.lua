-- Every screen of one class with the game's real fonts, for every spec at four levels, with all the spells of that level.
-- Names each text that is cut short, drawn over another or outside the screen, and what a reset of the action bars could
-- not place. Run for all classes by tools/shots/audit.sh.
local ns = CCNS
local C, API = ns.C, ns.API
local found, times = {}, {}
local function say(text)
  if not times[text] then found[#found + 1] = text end
  times[text] = (times[text] or 0) + 1
end
local where = ""
local function look(what)
  for _, issue in ipairs(ns.Style.layoutCheck()) do say(what .. ": " .. issue .. " (" .. where .. ")") end
  for name, f in pairs({ list = ns.Journey.frame, ring = ns.Panel.frame, window = ns.Window.frame, checklist = ns.Panel.frame.todo, words = ns.Panel.frame.words, note = ns.Panel.frame.note }) do
    local l, b, r, t = f:GetLeft(), f:GetBottom(), f:GetRight(), f:GetTop()
    if f:IsVisible() and l and (l < -1 or b < -1 or r * f:GetEffectiveScale() > UIParent:GetRight() * UIParent:GetEffectiveScale() + 1 or t * f:GetEffectiveScale() > UIParent:GetTop() * UIParent:GetEffectiveScale() + 1) then
      say(what .. ": the " .. name .. " leaves the screen (" .. where .. ")")
    end
  end
end
local function try(what, fn)
  local ok, err = pcall(fn)
  if not ok then say(what .. " FAILED: " .. tostring(err) .. " (" .. where .. ")") end
  look(what)
end

-- The simulator's character is always level 20. The level and the spells are ours; timers would only run after the picture.
C_Timer.After = function(_, fn) fn() end
C.rescanGap = 0
local level = 20
API.level = function() return level end
local resolve = API.resolveSpell
API.resolveSpell = function(spec, book)
  if (spec.learn or 1) > level or not spec.ids or not spec.ids[1] then return nil end
  local own = resolve(spec, book)
  if own then return own end
  local name = API.spellName(spec.ids[1])
  if not name then say("no such spell in the client: " .. tostring(spec.name or spec.ids[1])) return nil end
  return resolve(spec, setmetatable({}, { __index = function() return { ids = { spec.ids[1] } } end }))
end
local function fresh() C.journey = nil; C.refreshNow() end

local specs = {}
for _, p in ipairs(ns.Profiles.forClass(C.class)) do specs[#specs + 1] = p.spec end
SetActionBarToggles(true, true, true, true, true)
for _, spec in ipairs(specs) do
  for i, at in ipairs({ 5, 20, 40, 60 }) do
    ClassCoachDB.window = { width = ({ 660, 560, 1000, 2400 })[i] }   -- each level in another width: one, two and three columns
    level, where = at, spec .. " " .. at
    C.level = at
    SlashCmdList.CLASSCOACH("spec " .. spec)
    try("after the login", fresh)
    if C.profile.spec ~= spec then say("the profile is not " .. spec) end
    for _, page in ipairs(ns.Window.PAGES) do try("page " .. page.name, function() ns.Window.show(page.id) end) end
    ns.Window.close()
    try("the whole list", function() ns.Journey.open = true; fresh() end)
    try("the folded list", function() ClassCoachCharDB.folded = true; fresh() end)
    ClassCoachCharDB.folded, ns.Journey.open = nil, nil
    for i, r in ipairs(ns.Journey.frame.rows) do if i <= 3 and r.opens then try("line " .. i .. " opened", function() ns.Journey.opened = r.opens; fresh() end) end end
    ns.Journey.opened = nil
    try("the list again", fresh)
    local v = C.lastView
    if v and v.status and v.chain and v.chain[1] and v.chain[1].why and #v.status > 12 and v.status:sub(1, 12) == v.chain[1].why:sub(1, 12) then
      say("says it twice: " .. v.chain[1].why .. " / " .. v.status)
    end
    C.toggleDemo()
    for i = 1, 7 do try("demo " .. i, function() C.demo.untilTime = 0; C.playDemo(GetTime(), C.lastView) end) end
    C.toggleDemo()
    try("bar reset", function() SlashCmdList.CLASSCOACH("bar reset") end)
    if C.noHearth() then say("no Hearthstone on a bar (" .. where .. ")") end
  end
end
-- What lies over the game's own windows: a tooltip of each kind, the talent window and the spellbook
local function tooltip(what, f)
  try("tooltip of " .. what, function()
    f:GetScript("OnEnter")(f)
    if not GameTooltip:IsShown() or GameTooltip:GetHeight() < 10 then say("no tooltip on " .. what) end
    if GameTooltip:GetTop() > UIParent:GetTop() + 1 or GameTooltip:GetBottom() < -1 or GameTooltip:GetWidth() > 420 then say("the tooltip of " .. what .. " does not fit") end
    GameTooltip:Hide()
  end)
end
tooltip("the list", ns.Journey.frame.more)
for i, r in ipairs(ns.Journey.frame.rows) do if i <= 3 and r:IsShown() and r:GetScript("OnEnter") then tooltip("line " .. i, r) end end
try("the talent window", function()
  PlayerSpellsUtil.OpenToClassTalentsTab()
  C.refreshTalents(); C.refreshNow()
  ns.Talents.update(C.talentState, ClassCoachDB, level)
end)
try("the spellbook", function() PlayerSpellsUtil.OpenToSpellBookTab(); C.refreshNow() end)
HideUIPanel(PlayerSpellsFrame)

for _, line in ipairs(ClassCoachDB.log or {}) do say("LOGGED " .. tostring(line)) end

-- drawn, because the simulator keeps what is printed inside its chat window
local board = CreateFrame("Frame", nil, UIParent)
board:SetFrameStrata("TOOLTIP"); board:SetPoint("TOPLEFT", 5, -5); board:SetSize(1250, 40 + 13 * math.min(#found, 60))
local bg = board:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 1)
local lines = {}
for i, text in ipairs(found) do if i <= 60 then lines[i] = (times[text] > 1 and times[text] .. "x " or "") .. text end end
local words = board:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
words:SetPoint("TOPLEFT", 6, -6); words:SetWidth(1238); words:SetJustifyH("LEFT")
words:SetText(("%s: looked at %s, levels 5, 20, 40 and 60; %d things found\n"):format(C.class, table.concat(specs, ", "), #found) .. table.concat(lines, "\n"))
