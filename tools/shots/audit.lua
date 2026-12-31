-- Every screen of one class with the game's real fonts: names each text that is cut short or drawn over another, and
-- what a reset of the action bars could not place. Run for all classes by tools/shots/audit.sh.
local found = {}
local function say(...) found[#found + 1] = table.concat({ ... }, " ") end
local function look(what) for _, issue in ipairs(CCNS.Style.layoutCheck()) do say(what .. ": " .. issue) end end
local function try(what, fn) local ok, err = pcall(fn); if not ok then say(what .. " FAILED: " .. tostring(err)) end look(what) end

look("after the login")
for _, page in ipairs(CCNS.Window.PAGES) do
  try("page " .. page.name, function() CCNS.Window.show(page.id) end)
end
CCNS.Window.close()
try("the whole list", function() CCNS.Journey.open = true; CCNS.C.journey = nil; CCNS.C.refreshNow() end)
try("the folded list", function() ClassCoachCharDB.folded = true; CCNS.C.journey = nil; CCNS.C.refreshNow() end)
ClassCoachCharDB.folded, CCNS.Journey.open = nil, nil
CCNS.C.journey = nil; CCNS.C.refreshNow()
CCNS.C.toggleDemo()
for i = 1, 7 do
  try("demo " .. i, function() CCNS.C.demo.untilTime = 0; CCNS.C.playDemo(GetTime(), CCNS.C.lastView) end)
end
CCNS.C.toggleDemo()
SetActionBarToggles(true, true, true, true, true)
try("bar reset", function() SlashCmdList.CLASSCOACH("bar reset") end)
local empty, filled = {}, 0
for _, bar in ipairs({ 1, 2, 3, 4 }) do
  local info, here = CCNS.API.barInfo(bar), 0
  for slot = info.first, info.first + info.size - 1 do if not CCNS.API.slotEmpty(slot) then here = here + 1 end end
  empty[#empty + 1] = info.name .. " " .. here
end
say("BARS " .. table.concat(empty, ", ") .. "; hearthstone missing: " .. tostring(CCNS.C.noHearth()))
for _, line in ipairs(ClassCoachDB.log or {}) do say("LOGGED " .. tostring(line)) end
-- drawn, because the simulator keeps what is printed inside its chat window
local board = CreateFrame("Frame", nil, UIParent)
board:SetFrameStrata("TOOLTIP"); board:SetPoint("TOP", 0, -5); board:SetSize(900, 26 + 13 * #found)
local bg = board:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 1)
local words = board:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
words:SetPoint("TOPLEFT", 6, -6); words:SetWidth(888); words:SetJustifyH("LEFT")
words:SetText((CCNS.C.class or "?") .. ": looked at everything\n" .. table.concat(found, "\n"))
