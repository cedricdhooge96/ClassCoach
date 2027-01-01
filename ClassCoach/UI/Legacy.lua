-- "Legacy points": the page of the settings window (and /coach legacy) that says which perk to take
-- next, why, and in what order the rest comes. It only advises: a point you applied can only be taken
-- back at a trainer for gold, so the click stays yours, in the game's own window.
-- What to say comes from Engine.legacy and Data/Legacy.lua.
local _, ns = ...

local Legacy = {}
ns.Legacy = Legacy

local C = ns.Style.COLORS

local function points(n) return n == 1 and "1 point" or n .. " points" end

-- Only what the three numbers above it cannot say.
local function yourPoints(plan)
  if plan.none then
    return "You have no Legacy points yet. The first one opens the Legacy window: for most players at level 25, or when a crafting profession reaches 150."
  end
  local parts = {}
  if not (plan.spent and plan.free) then parts[1] = "The game does not say what this character has spent." end
  if plan.clicked then parts[#parts + 1] = "Perks you clicked still wait: press Apply in the Legacy window (Y) to keep them." end
  return table.concat(parts, " ")
end

-- Earned, spent, free: three numbers beside each other, where a sentence hid them.
local function newNumbers(page)
  local f = CreateFrame("Frame", nil, page)
  f.cells, f.words = {}, ""
  for i, name in ipairs({ "earned by your account", "spent here", "free" }) do
    local cell = { number = ns.Style.text(f, 17, C.accent), name = ns.Style.text(f, 11, C.muted) }
    cell.name:SetPoint("TOPLEFT", cell.number, "BOTTOMLEFT", 0, -2)
    cell.name:SetText(name)
    cell.name:SetWordWrap(true)
    f.cells[i] = cell
  end
  function f.fit(width)
    local each, high = math.min(150, width / #f.cells), 0
    for i, cell in ipairs(f.cells) do
      cell.number:SetPoint("TOPLEFT", (i - 1) * each, 0)
      high = math.max(high, ns.Flow.wrap(cell.number, each - 10) + 2 + ns.Flow.wrap(cell.name, each - 10))
    end
    f:SetSize(width, high)
  end
  function f.set(...)
    local all = {}
    for i, cell in ipairs(f.cells) do
      local n = select(i, ...)
      all[i] = n
      cell.number:SetText(n and tostring(n) or "-")
    end
    f.words = all[2] and all[3] and table.concat({ all[1] or "-", all[2], all[3] }, " ") or ""
  end
  return f
end

-- The line in gold, and the one under it.
local function nextStep(plan)
  local name = ns.Engine.nextLegacy(plan)
  if plan.none then
    return "With your first point: " .. plan.rows[1].name, plan.rows[1].why
  elseif not plan.readable then
    return "", "I cannot see which perks you have. Take the first one on this list that you do not have yet."
  elseif not name then
    return "You have everything on this list", (plan.free or 0) > 0 and "You have a point left: pick another goal above, or take what you like." or ""
  elseif plan.waiting then
    return "Next: " .. name, "The game does not let you take it right now. Look in the Legacy window (Y)."
  elseif plan.full then
    return "All your points are spent", "The rest of this list needs points that you have in other perks."
  end
  return ((plan.free or 0) > 0 and "Take now: " or "With your next point: ") .. name, plan.next.why
end

-- What to know about points that are not where this list wants them, and about taking points back.
local function warnings(plan, have, level)
  local lines = {}
  if #plan.faded > 0 then
    lines[1] = ("%s %s nothing at level 60: your class trainer can take your Legacy points back, all at once. Then follow this list."):format(
      table.concat(plan.faded, " and "), #plan.faded == 1 and "does" or "do")
  elseif #plan.outside > 0 then
    local names = {}
    for _, o in ipairs(plan.outside) do names[#names + 1] = ("%s (%d)"):format(o.name, o.ranks) end
    lines[1] = ("You also have: %s. Not on this list, but keep them: taking points back costs gold.%s"):format(table.concat(names, ", "),
      plan.short > 0 and (" The last %s of the list will not fit."):format(points(plan.short)) or "")
  end
  lines[#lines + 1] = "Choose with care: only your class trainer can take a point back. Players pay about 10 gold for the first time."
  if level < 60 and have and have.perks.talented and (have.perks.talented.rank or 0) > 0 then
    lines[#lines + 1] = "Keep Talented until level 60: take it back sooner and the game may ask you to unlearn your class talents too."
  end
  if plan.cap and plan.earned and plan.cap > plan.earned then
    lines[#lines + 1] = ("One character can spend %d: every other character can spend the same points again."):format(plan.cap)
  end
  return table.concat(lines, "\n")
end

local function looks(plan)
  local out = {}
  for i, row in ipairs(plan.rows) do
    local isNext = row == plan.next and not plan.full
    local name = row.name
    if row.from > 1 then name = ("%s, ranks %d to %d"):format(name, row.from, row.to) end
    out[i] = { name = isNext and ns.Engine.nextLegacy(plan) or name, icon = row.icon, text = row.why .. " (" .. row.tree .. ")",
      picked = isNext and ((plan.free or 0) > 0 and not plan.waiting and "now" or "next") or nil,
      right = not isNext and (row.have == nil and points(row.count) or row.taken and "done" or ("%d of %d"):format(row.have, row.count)) or nil }
  end
  return out
end

-- Everything that decides what the page shows: it is only laid out again when that changes.
local function signature(plan, who, challenges)
  local out = { plan.goal, plan.about, tostring(plan.reason), tostring(plan.earned), tostring(plan.spent), tostring(plan.free), tostring(plan.cap),
    tostring(plan.waiting), tostring(plan.clicked), tostring(plan.none), tostring(plan.readable), tostring(who.hardcore), who.level, tostring(plan.short), table.concat(plan.faded, ",") }
  for _, row in ipairs(plan.rows) do out[#out + 1] = row.name .. tostring(row.have) .. tostring(row.icon) end
  for _, o in ipairs(plan.outside) do out[#out + 1] = o.name .. o.ranks end
  return table.concat(out, ";") .. table.concat(challenges, ";")
end

local function update(page)
  local data = ns.LegacyData
  local have = ns.C.legacyNow(GetTime())
  -- in a fight the professions of the last journey list still hold
  local who = { level = ns.C.level or 1, class = ns.C.class, professions = ns.C.journey and ns.C.journey.professions or ns.API.professions(),
    faction = ns.C.faction, hardcore = ns.API.hardcore() }
  local plan = ns.Engine.legacy(data, who, have, ClassCoachCharDB.legacyGoal)
  local challenges = ns.Engine.legacyChallenges(data, who, have, 3)
  local sig = signature(plan, who, challenges)
  if sig == page.signature then return end
  page.signature = sig
  page.numbers.set(not plan.none and plan.earned or nil, not plan.none and plan.spent or nil, not plan.none and plan.free or nil)
  page.points:SetText(yourPoints(plan))
  page.reason:SetText((plan.reason and plan.reason .. " So this is the list for " .. plan.goalName:lower() .. ". " or "") .. plan.about)
  local head, why = nextStep(plan)
  page.nextHead:SetText(head)
  page.nextWhy:SetText(why)
  ns.Choices.fillBox(page.box, page.rows, looks(plan))
  page.warning.set(warnings(plan, have, who.level))
  page.earnHead:SetText(#challenges > 0 and "The easiest points for you now" or "How to earn points")
  local lines = #challenges > 0 and table.concat(challenges, "\n") or not who.hardcore and data.earn or ""
  page.earn.set((who.hardcore and data.hardcore .. (lines ~= "" and "\n" or "") or "") .. lines)
  ns.Flow.arrange(page)
end

function Legacy.page(content)
  local Window = ns.Window
  local text = ns.Flow.text
  local page = Window.newPage(content)
  page.rows = {}
  page.title = text(page, "Legacy points", 17, C.accent)
  page.numbers = newNumbers(page)
  page.points = text(page, "", 12, C.muted)
  page.goal = Window.option(page, ns.Options.find("legacyGoal"), true)
  page.reason = text(page, "", 12, C.muted)
  page.nextHead = text(page, "", 13, C.accent)
  page.nextWhy = text(page, "", 12, C.ink)
  page.box = ns.Choices.newBox(page)
  page.warnHead = text(page, "Good to know", 13, C.ink)
  page.warning = ns.Style.list(page)
  page.earnHead = text(page, "", 13, C.ink)
  page.earn = ns.Style.list(page)
  page.sources = ns.Choices.newSources(page)
  page.sources.set(ns.LegacyData.sources)
  page.flow = {
    { page.title, 0, 10, wide = true }, { page.numbers, 0, 14, wide = true }, { page.points, 0, 16, wide = true },
    { page.goal, 0, 0, start = true }, { page.reason, 0, 16 }, { page.nextHead, 0, 4 }, { page.nextWhy, 0, 12 }, { page.box, 0, 22 },
    { page.earnHead, 0, 8, start = true }, { page.earn, 0, 22 },
    { page.warnHead, 0, 8, start = true }, { page.warning, 0, 22 },
    { page.sources, 0, 0, wide = true },
  }
  page.update = update
  return Window.live(page)
end
