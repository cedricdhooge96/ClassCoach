-- Legacy points: which goal, the order of perks for it, the next one, and the challenges that are
-- the least work. Part of the engine: the same rules as Core/Engine.lua. The perks are in Data/Legacy.lua.
local _, ns = ...
local Engine = ns.Engine

-- Can Well Rested and Talented both be filled with the points this character has? Points already in
-- them count, so the answer does not change while you buy them. An unknown number is no: the list
-- that starts with Thrill of Adventure is right with any number of points.
local function pairFits(data, have)
  local rested, talented = have.perks.rested, have.perks.talented
  if not have.free or not (rested and rested.rank and talented and talented.rank) then return false end
  return have.free + rested.rank + talented.rank >= data.perks.rested.max + data.perks.talented.max
end

-- Nothing left to train: a perk that only brings skill points is wasted then. No profession known is no.
local function allTrained(professions, top)
  for _, p in ipairs(professions or {}) do if p.skill < top then return false end end
  return #(professions or {}) > 0
end

-- data   ns.LegacyData
-- who    { level, class, professions }
-- have   API.legacy(data): what the game says; a part it does not say is nil
-- choice the goal the player picked, or "auto"
-- Returns {
--   goal, goalName, reason (why this goal; nil when the player picked it), about (why this order),
--   readable  the game says which perks you have. When it does not, nothing is said about what is bought or next
--   rows      { { id, name, icon, tree, from, to, max, count, have, taken, why } }, in the order to buy
--   next      the row to buy from now, with `rank` (the rank that comes)
--   none      the account has no point yet (nil when the game does not say)
--   full      this character can spend no more, so `next` is only what the list still misses
--   earned, spent, free, cap, clicked (perks that wait for Apply), waiting (the game says you cannot buy `next`, though a point is free)
--   outside   points in perks that are not on the list: { { name, ranks } }
--   short     how many points of the list no longer fit under the cap
--   faded     names of perks you have that do nothing at your level }
function Engine.legacy(data, who, have, choice)
  have = have or { perks = {} }
  local goal, reason
  for _, g in ipairs(data.goals) do if g.id == choice then goal = g end end
  if not goal then
    local id
    id, reason = data.auto(who)
    for _, g in ipairs(data.goals) do if g.id == id then goal = g end end
  end
  local ranks = {}
  for id in pairs(data.perks) do ranks[id] = have.perks[id] and have.perks[id].rank or 0 end
  local order = data.orders[goal.order({ level = who.level, class = who.class, pair = pairFits(data, have), ranks = ranks,
    trained = allTrained(who.professions, data.topSkill) })]
  local plan = { goal = goal.id, goalName = goal.name, reason = reason, about = order.about, rows = {}, readable = true,
    earned = have.earned, spent = have.spent, free = have.free, cap = have.cap, clicked = have.clicked, outside = {}, faded = {}, short = 0 }
  if have.earned then plan.none = have.earned == 0 and (have.spent or 0) == 0 and (have.free or 0) == 0 end
  plan.full = have.cap ~= nil and have.spent ~= nil and have.spent >= have.cap
  local wanted, left = {}, 0
  for i, entry in ipairs(order) do
    local id, count = entry[1], entry[2]
    local perk, got = data.perks[id], have.perks[entry[1]] or {}
    local before = wanted[id] or 0
    wanted[id] = before + count
    local row = { id = id, name = got.name or perk.name, icon = got.icon, tree = data.treeNames[perk.tree], from = before + 1, to = before + count,
      max = perk.max, count = count, why = perk.forClass and perk.forClass[who.class] or perk.does }
    if got.rank then
      row.have = math.max(0, math.min(count, got.rank - before))
      row.taken = row.have == count
      left = left + count - row.have
    else
      plan.readable = false
    end
    plan.rows[i] = row
  end
  if not plan.readable then return plan end
  for _, row in ipairs(plan.rows) do
    if not row.taken then
      row.rank = row.from + row.have
      plan.next = row
      break
    end
  end
  plan.waiting = plan.next ~= nil and (plan.free or 0) > 0 and have.perks[plan.next.id].can == false
  if plan.cap and plan.spent then plan.short = math.max(0, left - math.max(0, plan.cap - plan.spent)) end
  for id, perk in pairs(data.perks) do
    local got = have.perks[id] or {}
    local extra = (got.rank or 0) - (wanted[id] or 0)
    if extra > 0 then plan.outside[#plan.outside + 1] = { name = got.name or perk.name, ranks = extra } end
  end
  table.sort(plan.outside, function(a, b) return a.name < b.name end)
  for _, id in ipairs(who.level >= data.fadeAt and data.fades or {}) do
    local got = have.perks[id] or {}
    if (got.rank or 0) > 0 then plan.faded[#plan.faded + 1] = got.name or data.perks[id].name end
  end
  return plan
end

-- "Thrill of Adventure, rank 3 of 5" for the next point of a plan; nil when there is none, or unknown.
function Engine.nextLegacy(plan)
  local row = plan and plan.next
  if not row then return nil end
  return row.max == 1 and row.name or ("%s, rank %d of %d"):format(row.name, row.rank, row.max)
end

-- The next lines of a plan, for the card beside the Legacy window:
--   { id, name, icon, max, fromRank, toRank, due (how many of these ranks you can take now), first }
-- Empty when there is nothing to buy, or when the game does not say what you have. Ranks past the most this
-- character may spend are left out: a line would promise what never comes.
function Engine.legacySchedule(plan, count)
  local rows = {}
  if not plan.readable or plan.full or not plan.next then return rows end
  local free = plan.free or 0
  local left = plan.cap and plan.spent and plan.cap - plan.spent or math.huge
  for _, row in ipairs(plan.rows) do
    if left <= 0 or #rows >= count then break end
    if not row.taken then
      local ranks = math.min(row.count - row.have, left)
      local now = math.min(ranks, free)
      free, left = free - now, left - ranks
      rows[#rows + 1] = { id = row.id, name = row.name, icon = row.icon, max = row.max, fromRank = row.from + row.have,
        toRank = row.from + row.have + ranks - 1, due = now > 0 and now or nil, first = #rows == 0 }
    end
  end
  return rows
end

-- One of those lines in words, short enough for the card: "Rank 1 of 5: now", "Ranks 2 to 5: 2 now", "Ranks 1 to 2 of 5".
function Engine.describeLegacyRow(r)
  local ranks = r.fromRank == r.toRank and ("Rank %d of %d"):format(r.fromRank, r.max)
    or ("Ranks %d to %d"):format(r.fromRank, r.toRank) .. (r.toRank < r.max and (" of %d"):format(r.max) or "")
  if r.due then return ranks .. (r.due > r.toRank - r.fromRank and ": now" or (": %d now"):format(r.due)) end
  return ranks .. (r.first and ": with your next point" or "")
end

-- What a character of this level and class can do for the next points, the least work first:
-- { "Raise Tailoring to 150 you have 98." }. Only challenges the game says are still open.
function Engine.legacyChallenges(data, who, have, most)
  local done, skill, now, later = have and have.done or {}, {}, {}, {}
  for _, p in ipairs(who.professions or {}) do skill[p.name] = p.skill end
  local function open(c, line)
    local list = who.level >= c.from and now or later
    list[#list + 1] = { from = c.from, at = #list, text = line }
  end
  local challenges = {}
  for _, c in ipairs(data.challenges) do if not (c.pvp and who.hardcore == true) then challenges[#challenges + 1] = c end end   -- no battlegrounds in Hardcore
  for _, c in ipairs(challenges) do
    local words = c.side and c.text:format(c.side[who.faction] or c.side.Alliance .. " or " .. c.side.Horde) or c.text
    if c.craft then
      local names = {}
      for name, first in pairs(data.crafts) do
        if skill[name] and skill[name] < c.craft and done[first + c.tier - 1] == false then names[#names + 1] = name end
      end
      table.sort(names, function(a, b) if skill[a] ~= skill[b] then return skill[a] > skill[b] end return a < b end)
      -- one line for a profession: 225 only counts after 150
      for _, name in ipairs(names) do
        if c.tier == 1 or skill[name] >= c.craft - 75 then open(c, ("Raise %s to %d: you have %d."):format(name, c.craft, skill[name])) end
      end
    elseif c.reach then
      local mine = data.classes[who.class]
      if mine and who.level < c.reach and done[mine[c.tier]] == false then open(c, ("Reach level %d: with this character."):format(c.reach)) end
    elseif c.other then
      for class, list in pairs(data.classes) do
        if class ~= who.class and done[list[1]] == false then open(c, words) break end
      end
    elseif c.any then
      for _, id in ipairs(c.any) do if done[id] == false then open(c, words) break end end
    elseif done[c.id] == false then
      open(c, words)
    end
  end
  table.sort(later, function(a, b) if a.from ~= b.from then return a.from < b.from end return a.at < b.at end)
  local out = {}
  for _, list in ipairs({ now, later }) do
    for _, c in ipairs(list) do if #out < (most or 3) then out[#out + 1] = c.text end end
  end
  return out
end
