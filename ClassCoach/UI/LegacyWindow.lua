-- Guides you through your Legacy points inside the game's own Legacy window (Y), as UI/Talents.lua does in
-- the talent window. The marks and the card come from UI/Guide.lua, what to take from Engine.legacy.
--
-- The window is LegacySystemFrame; its page with the perks holds one panel for the three trees and shows one tree
-- at a time. Perks are known by their node, because names are translated. Nothing here spends a point.
local _, ns = ...

local function page()
  local frame = _G.LegacySystemFrame
  local tree = type(frame) == "table" and frame.TreePage
  local panel = type(tree) == "table" and tree.LegacyTreeTraitPanel
  if type(panel) ~= "table" or type(panel.EnumerateAllTalentButtons) ~= "function" then return nil end
  return panel, frame
end

local Legacy = ns.Guide.new({
  name = "Legacy", label = "Legacy window", saved = "legacyCardPos",
  window = function() return (page()) end,
  -- the window's three tabs hang outside its right edge
  beside = function()
    local _, frame = page()
    local tab = frame.LegacyTreeTab
    return frame, 10 + (type(tab) == "table" and ns.Guide.read(tab, "GetWidth") or 55)
  end,
  corner = { "BOTTOMRIGHT", -18, 44 },   -- the bottom left holds the buttons that choose a tree
})
ns.LegacyWindow = Legacy

-- One thing to know, the most urgent first.
local function warning(plan)
  if plan.clicked then return "Not yours yet: press Apply Changes to keep the perks you clicked." end
  if #plan.faded > 0 then
    return ("%s %s nothing at level 60. Type /coach legacy to see what to do."):format(table.concat(plan.faded, " and "), #plan.faded == 1 and "does" or "do")
  end
  if plan.waiting and not plan.full then return "The game does not let you take the next one right now." end
  local outside = 0
  for _, o in ipairs(plan.outside) do outside = outside + o.ranks end
  if outside > 0 then
    return (outside == 1 and "1 of your points is" or outside .. " of your points are") .. " not on this list. That is fine: taking points back costs gold."
  end
end

-- Under the rows: what the card has instead of rows, or where to find the next perk.
local function remark(plan, rows, shownTree)
  if not plan.readable then return "The game did not give your perks, so nothing is marked." end
  if plan.full then return "All your points are spent." end
  if not plan.next then return "You have everything on this list." end
  if shownTree and rows[1] and rows[1].tree ~= shownTree then
    return ("Next is in the %s tree: click its picture on the left."):format(ns.LegacyData.treeNames[rows[1].tree])
  end
end

local function shownTree(panel)
  local id = ns.Guide.read(panel, "GetTalentTreeID")
  for name, tree in pairs(ns.LegacyData.trees) do if tree == id then return name end end
end

local function progress(plan)
  if not (plan.spent and plan.cap) then return "" end
  return ("%d of %d points spent"):format(plan.spent, plan.cap) .. ((plan.free or 0) > 0 and (", %d to spend now"):format(plan.free) or "")
end

-- plan: Engine.legacy. Returns true while the card is up.
function Legacy.update(plan, db)
  if not Legacy.open() or not plan or db.talentMarks == false then
    Legacy.hide()
    return false
  end
  Legacy.start(db)
  local perks, wanted, marked, rows = ns.LegacyData.perks, {}, {}, {}
  local schedule = ns.Engine.legacySchedule(plan, ns.Guide.ROWS)
  for i, e in ipairs(schedule) do
    local node = perks[e.id].node
    rows[i] = { icon = e.icon, name = e.name, detail = ns.Engine.describeLegacyRow(e), due = e.due, tree = perks[e.id].tree }
    -- a disc carries the number of its line on the card; a perk that comes back later keeps its first
    if not marked[node] then
      marked[node] = true
      wanted[#wanted + 1] = { node = node, role = i == 1 and "next" or "later", text = i == 1 and "Next" or tostring(i) }
    end
  end
  local first = schedule[1]
  Legacy.nextStep = first and { name = first.name, node = perks[first.id].node, known = true } or nil
  Legacy.mark(wanted, (plan.free or 0) > 0 and not plan.waiting)
  local warn, line = warning(plan), remark(plan, rows, shownTree(Legacy.window()))
  Legacy.show({ title = plan.goalName, about = plan.reason and "Your Legacy points, picked for you" or "Your Legacy points",
    taken = plan.spent or 0, total = plan.cap or 1, progress = progress(plan), rows = rows,
    line = line and warn and line .. "\n\n" .. warn or line or warn, warn = warn ~= nil })
  return true
end
