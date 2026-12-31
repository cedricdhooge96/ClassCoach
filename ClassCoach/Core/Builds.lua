-- Talent builds: reading one, where you are in it and what comes next; and what a level brings.
-- Part of the engine: the same rules as Core/Engine.lua.
local _, ns = ...
local Engine = ns.Engine

---------------------------------------------------------------------------
-- Talent builds: an ordered list of points, followed from what you have
---------------------------------------------------------------------------

local talentKey = ns.API.talentKey

-- A profile's talent list ({ fromLevel, toLevel, "Name (Tree): note" }) as one
-- entry per point: { name = "Name", label = the text as written }.
function Engine.talentOrder(list)
  local order = {}
  for _, t in ipairs(list or {}) do
    local label = tostring(t[3])
    local name = label:gsub("%s*%b()", ""):gsub(":.*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
    local from, to = tonumber(t[1]) or 0, tonumber(t[2]) or 0
    for _ = from, math.min(to, from + 60) do order[#order + 1] = { name = name, label = label } end
  end
  return order
end

-- Reads a build out of a talent calculator link (Icy Veins or Warcraft Tavern).
-- `tables` is ns.TalentLinks. Returns order, site name - or nil, what is wrong.
function Engine.decodeBuild(link, class, tables)
  link = tostring(link or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if link == "" then return nil, "Paste a talent calculator link from Icy Veins or Warcraft Tavern." end
  local site, slug, symbols = "Icy Veins", link:match("wow%-forever/(%a+)%-talent%-calculator#tc%-([^~%s]+)")
  local keys = {}
  if slug then
    for i = 1, math.min(#symbols, 80) do keys[i] = symbols:sub(i, i) end
    tables = tables and tables.iv
  else
    site = "Warcraft Tavern"
    slug, symbols = link:match("talent%-calculator/(%a+)#%?t=(%w+)")
    if not slug then
      return nil, "I can read Icy Veins and Warcraft Tavern talent calculator links. This is not one of those."
    end
    local tree
    for i = 1, math.min(#symbols, 120) do
      local ch = symbols:sub(i, i)
      if ch:match("[ABC]") then tree = ch elseif tree then keys[#keys + 1] = tree .. ch end
    end
    tables = tables and tables.tavern
  end
  if slug:upper() ~= tostring(class) then
    return nil, ("That link is a %s build; your character is a %s."):format(slug:lower(), tostring(class):lower())
  end
  local names = tables and tables[class]
  if not names then return nil, "I have no talent list for this class." end
  if #keys == 0 then return nil, "That link has no talent points in it. Pick talents on the site first, then copy the link." end
  if #keys > 51 then return nil, "That link has more than 51 talent points, so it is not a level 60 build for Forever." end
  local order = {}
  for i, key in ipairs(keys) do
    local name = names[key]
    if not name then return nil, ("Point %d of that link is a talent I do not know. The site may have changed its links."):format(i) end
    order[i] = { name = name, label = name }
  end
  return order, site
end

-- Do your ranks in this talent hold the point that makes it rank `want`? Not when the build asks for more ranks than exist.
local function holds(t, want) return t ~= nil and want <= t.max and t.rank >= want end

-- How your points fit a build: how many it never asks for, and how many it only asks for later (taken out of
-- its order). Apart from the plan because it runs for every build of every spec of your class, each time your
-- talents are read, and a plan makes a table for each of its points.
local function talentFit(order, have)
  local wanted, extra, ahead, open = {}, 0, 0, false
  for _, step in ipairs(order) do
    local key = talentKey(step.name)
    local want = (wanted[key] or 0) + 1
    wanted[key] = want
    if not holds(have.byName[key], want) then open = true
    elseif open then ahead = ahead + 1 end
  end
  for _, t in ipairs(have.list) do extra = extra + math.max(0, t.rank - (wanted[talentKey(t.name)] or 0)) end
  return extra, ahead
end

-- Where you are in a build. `have` is API.talents() or nil.
--   steps[k] = { name, label, want (the rank this point gives), node, max, known, taken }
--   next     = the first step you have not taken (nil when the build is done)
--   extra    = points you spent that the build never asks for; offPlan lists them
--   ahead    = points you spent that the build only asks for later (taken out of its order)
--   unknown  = talents the build names that your talent window does not have
function Engine.talentPlan(order, have)
  local plan = { steps = {}, offPlan = {}, unknown = {}, extra = 0, taken = 0, ahead = 0 }
  local wanted, missing = {}, {}
  for k, step in ipairs(order or {}) do
    local key = talentKey(step.name)
    local want = (wanted[key] or 0) + 1
    wanted[key] = want
    local t = have and have.byName[key]
    local s = { name = t and t.name or step.name, label = step.label or step.name, want = want, node = t and t.node, icon = t and t.icon,
      max = t and t.max, known = t ~= nil and want <= t.max, taken = holds(t, want) }
    plan.steps[k] = s
    if s.taken then plan.taken = plan.taken + 1 end
    if not plan.next and not s.taken then plan.next = k end
    if have and not s.known and not missing[key] then
      missing[key] = true
      plan.unknown[#plan.unknown + 1] = step.name
    end
  end
  if have then
    plan.extra, plan.ahead = talentFit(order or {}, have)
    for _, t in ipairs(have.list) do
      local extra = t.rank - (wanted[talentKey(t.name)] or 0)
      if extra > 0 then plan.offPlan[#plan.offPlan + 1] = { name = t.name, extra = extra, node = t.node } end
    end
  end
  plan.readable = have ~= nil
  return plan
end

-- "Suppression (1 of 5)" for the next point of a plan, or nil when it is done.
function Engine.nextTalent(plan)
  local s = plan and plan.next and plan.steps[plan.next]
  if not s then return nil end
  if not s.known then return s.label end
  return ("%s (%d of %d)"):format(s.name, s.want, s.max or s.want)
end

-- The points after the next one, as distinct talents in order: { { node, name, order = 2.. } }.
function Engine.upcomingTalents(plan, count)
  local out, seen = {}, {}
  if not plan or not plan.next then return out end
  local first = plan.steps[plan.next]
  if first.node then seen[first.node] = true end
  for k = plan.next + 1, #plan.steps do
    local s = plan.steps[k]
    if s.known and s.node and not s.taken and not seen[s.node] then
      seen[s.node] = true
      out[#out + 1] = { node = s.node, name = s.name, order = #out + 2 }
      if #out >= (count or 4) then break end
    end
  end
  return out
end

-- The next talents of a build, for the card beside the talent window and the
-- level-up note. Ranks of one talent that follow each other share a row:
--   { name, icon, node, known, max, fromRank, toRank, level, toLevel, due, allDue }
-- `level` is when you can take the first of those ranks, `due` that you can take
-- it now. With `unspent` (your points waiting to be spent) that is exact: the
-- first `unspent` points are due and the rest come one a level. Without it the
-- build's own schedule is used (points come one a level from 10).
Engine.FIRST_TALENT_LEVEL = 10
local LAST_LEVEL = 60
function Engine.talentSchedule(plan, level, count, unspent)
  local rows = {}
  if not plan or not plan.next then return rows end
  local point = 0
  for k = plan.next, #plan.steps do
    local s = plan.steps[k]
    if not s.taken then
      point = point + 1
      local at, due
      if type(unspent) == "number" then
        due, at = point <= unspent, level + math.max(0, point - unspent)
      else
        at = Engine.FIRST_TALENT_LEVEL - 1 + k
        due = level >= at
      end
      if at > LAST_LEVEL then break end   -- your points went elsewhere: at 60 no more come, and the card once said "levels 63 to 64"
      local last = rows[#rows]
      if last and last.name == s.name and last.node == s.node and last.toRank == s.want - 1 then
        last.toRank, last.toLevel, last.allDue = s.want, at, last.allDue and due
      else
        if #rows >= (count or 5) then break end
        rows[#rows + 1] = { name = s.name, icon = s.icon, node = s.node, known = s.known, max = s.max or s.want,
          fromRank = s.want, toRank = s.want, level = at, toLevel = at, due = due, allDue = due }
      end
    end
  end
  return rows
end

-- One row of that schedule in words, short enough for one line of the card:
-- "Rank 2 of 5: now", "Ranks 1 to 5: now to level 18", "Ranks 1 to 3, levels 26 to 28".
function Engine.describeTalentRow(r)
  if r.fromRank == r.toRank then
    local rank = ("Rank %d of %d"):format(r.fromRank, r.max)
    return r.due and (rank .. ": now") or ("%s, level %d"):format(rank, r.level)
  end
  local ranks = ("Ranks %d to %d"):format(r.fromRank, r.toRank)
  if r.toRank < r.max then ranks = ranks .. (" of %d"):format(r.max) end
  if r.allDue then return ranks .. ": now" end
  if r.due then return ("%s: now to level %d"):format(ranks, r.toLevel) end
  return ("%s, levels %d to %d"):format(ranks, r.level, r.toLevel)
end

-- Talents of the tree that are not part of the build: { [node] = true }.
function Engine.outsideBuild(plan, have)
  local inBuild, out = {}, {}
  for _, s in ipairs(plan and plan.steps or {}) do if s.node then inBuild[s.node] = true end end
  for _, t in ipairs(have and have.list or {}) do
    if not inBuild[t.node] and (t.rank or 0) == 0 then out[t.node] = true end
  end
  return out
end

-- How badly your points fit a profile, in the build that fits best: how many that build never asks for, and how
-- many it only asks for later. The second one parts a Mage's Fire build from Arcane while leveling: until level 45
-- the finished Arcane build holds all of its points too, in another order.
function Engine.pointsOutside(builds, have)
  local fewest, least
  for _, b in ipairs(builds) do
    local extra, ahead = talentFit(b.order, have)
    if not fewest or extra < fewest or extra == fewest and ahead < least then fewest, least = extra, ahead end
  end
  return fewest or have.spent or 0, least or 0
end

-- What is saved of a build you picked: never its place in the list, which changes with every update
-- of a guide and with your profile.
function Engine.buildId(build) return build.link or build.name end

-- Which build to follow. builds = { { name, link, order } }, choice = "auto", an Engine.buildId,
-- or "custom" (then `custom` is used). On "auto", and when the one you picked is gone, it is the build that fits the
-- points you already spent best: the fewest points outside it or ahead of its
-- order. The first one wins a tie, so it is the one you get with nothing spent.
function Engine.pickBuild(builds, custom, have, choice)
  if choice == "custom" and custom then return custom, "yours" end
  for _, b in ipairs(builds) do if Engine.buildId(b) == choice then return b, "chosen" end end
  local best, bestExtra
  for _, b in ipairs(builds) do
    local extra, ahead = 0, 0
    if have then extra, ahead = talentFit(b.order, have) end
    if not best or extra + ahead < bestExtra then best, bestExtra = b, extra + ahead end
  end
  if not best then return custom, custom and "yours" or nil end
  return best, "auto"
end

-- The point a build gives at a level, for while the game does not say which talents you have.
function Engine.talentFor(plan, level)
  local step = plan and plan.steps[level - Engine.FIRST_TALENT_LEVEL + 1]
  return step and step.label
end

-- Does reaching this level bring a talent point? The Legacy perk Talented (early: its ranks) moves all of
-- them forward, so the first come before level 10 and the last ones do not come.
function Engine.bringsTalent(level, early)
  local points = level - Engine.FIRST_TALENT_LEVEL + 1 + (early or 0)
  return points >= 1 and points <= 51
end

-- pick: the talent to take now (Engine.nextTalent, or Engine.talentFor)
function Engine.levelUp(profile, level, pick, early)
  local lines = { ("Level %d!"):format(level) }
  local new = profile.trainer[level]
  if new then
    lines[#lines + 1] = "Train: " .. new .. "."
  elseif level % 2 == 0 then
    lines[#lines + 1] = "Visit your trainer for new spell ranks."
  end
  if Engine.bringsTalent(level, early) then
    lines[#lines + 1] = pick and ("Talent point: " .. pick .. ".") or "Spend your new talent point."
  end
  return lines
end

-- Next level where the trainer teaches something new.
function Engine.nextTraining(profile, level)
  for l = level + 1, 60 do
    if profile.trainer[l] then return l, profile.trainer[l] end
  end
end
