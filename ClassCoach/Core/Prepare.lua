-- Everything between fights: the checklist before a pull, professions and the journey list.
-- Part of the engine: the same rules as Core/Engine.lua.
local _, ns = ...
local Engine = ns.Engine
local text = Engine.text

---------------------------------------------------------------------------
-- Before the pull: what is missing
---------------------------------------------------------------------------

local function needsMet(entry, s)
  if entry.minLevel and s.level < entry.minLevel then return false end
  if entry.needs then
    if type(entry.needs) == "table" then
      for _, k in ipairs(entry.needs) do if s:known(k) then return true end end
      return false
    end
    return s:known(entry.needs)
  end
  return true
end

local function anyBuff(s, list)
  if type(list) ~= "table" then list = { list } end
  local unknown = false
  for _, k in ipairs(list) do
    local has = s:buff(k)
    if has == true then return true end
    if has == nil then unknown = true end
  end
  if unknown then return nil end
  return false
end

-- Icons for things that are not spells.
local ICON = {
  talent = "Interface\\Icons\\Ability_Marksmanship", food = "Interface\\Icons\\INV_Misc_Food_15",
  rest = "Interface\\Icons\\Spell_Nature_Sleep", sleep = "Interface\\Icons\\INV_Misc_Bag_10",
  repair = "Interface\\Icons\\Trade_BlackSmithing", bags = "Interface\\Icons\\INV_Misc_Bag_08",
  trainer = "Interface\\Icons\\INV_Misc_Book_09", drink = "Interface\\Icons\\INV_Drink_07",
  skull = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull", elite = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
  grey = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", map = "Interface\\Icons\\INV_Misc_Map_01",
  potion = "Interface\\Icons\\INV_Potion_51", manaPotion = "Interface\\Icons\\INV_Potion_72", bandage = "Interface\\Icons\\INV_Misc_Bandage_15",
  page = "Interface\\Icons\\INV_Misc_Book_11", dungeon = "Interface\\Icons\\INV_Misc_Key_03", quest = "Interface\\Icons\\INV_Misc_Note_01",
}

-- The spell that fixes a checklist entry: `fix` on the entry (a key, or a
-- function(s) returning one), else the first spell of its list that you know.
local function fixFor(entry, s)
  local fix = entry.fix
  if type(fix) == "function" then
    local fine, result = pcall(fix, s)
    fix = fine and result or nil
  end
  if fix then return s.spells[fix] end
  local list = entry.buff or entry.weapon or (entry.pet and entry.needs) or nil
  if type(list) == "string" then list = { list } end
  for _, key in ipairs(list or {}) do
    if s.spells[key] then return s.spells[key] end
  end
end

-- One checklist entry: { text, hint, icon, keybind, spell } when it needs fixing, else nil.
-- The icon is the spell that fixes it, so the panel can show what to press.
local function evaluate(entry, s)
  if not needsMet(entry, s) then return nil end
  local isMissing = false
  if entry.buff then
    -- only nag about buffs you actually know
    local list = type(entry.buff) == "table" and entry.buff or { entry.buff }
    local knowsOne = false
    for _, k in ipairs(list) do if s:known(k) then knowsOne = true end end
    if knowsOne then isMissing = anyBuff(s, list) == false end
  elseif entry.weapon then
    local knowsOne = false
    for _, k in ipairs(entry.weapon) do if s:known(k) then knowsOne = true end end
    if knowsOne then isMissing = s.mainHandBuff == false or s.offHandBuff == false end
  elseif entry.item then
    local count = s.itemCount and s.itemCount(entry.item)
    isMissing = count ~= nil and count < (entry.min or 1)
  elseif entry.slot then
    local has = s.equipped and s.equipped(entry.slot)
    isMissing = has == false
  elseif entry.pet then
    isMissing = s.hasPet == false
  elseif entry.check then
    local fine, result = pcall(entry.check, s)
    isMissing = fine and result == true
  end
  if isMissing then
    local sp = fixFor(entry, s)
    local offHandOnly = entry.weapon and s.mainHandBuff ~= false
    return { text = text(entry.label, s) .. (offHandOnly and " (off hand)" or ""), hint = text(entry.hint, s), icon = entry.icon or (sp and sp.icon),
      spell = sp and sp.name, keybind = sp and s.keys and s.keys[sp.name] or nil }
  end
end

-- The highest enemy level that gives you no XP ("grey").
local function greyLevel(level)
  if level <= 5 then return 0 end
  if level <= 39 then return level - math.floor(level / 10) - 5 end
  if level <= 59 then return level - math.floor(level / 5) - 1 end
  return 51
end

-- "Should I fight this?": the targeted enemy against your level.
-- Returns one checklist item, or nil when it is a fair fight (or unknown).
function Engine.threat(s)
  local t = s.target
  if not t or not t.exists or not t.hostile or t.dead or type(t.level) ~= "number" then return nil end
  local diff = t.level - s.level
  if t.level < 0 or diff >= 5 then
    return { kind = "danger", text = t.level < 0 and "Far above your level" or (diff .. " levels above you"),
      badge = t.level < 0 and "??" or ("+" .. diff), icon = ICON.skull,
      hint = "Red: most of your attacks will miss or be resisted. Walk away." }
  end
  if t.elite and not s.inGroup and diff >= -3 then
    return { kind = "danger", text = "Elite enemy", badge = diff > 0 and ("+" .. diff) or nil, icon = ICON.elite,
      hint = "Elites are far tougher than a normal enemy of the same level. Skip it or bring a friend." }
  end
  if diff >= 3 then
    return { text = diff .. " levels above you", badge = "+" .. diff, icon = ICON.skull,
      hint = "Orange: you will miss more and it hits harder. Go in at full health and mana, or pick something closer to your level." }
  end
  if t.level <= greyLevel(s.level) then
    return { kind = "info", text = "Grey to you: no XP", icon = ICON.grey,
      hint = "Too low to give any XP. Only worth it for a quest or for its skin." }
  end
end

-- Before the pull: only what matters for the next fight. Entries marked
-- `tip = true` are advice for the journey panel instead (Engine.journey).
-- Returns a list of { text, hint, icon, spell, keybind, badge, kind, use, soft }: `soft` is good to know, you can pull all the same.
function Engine.checklist(profile, s, options)
  options = options or {}
  local missing = {}
  if s.inCombat then return missing end
  if s.barPage and s.barPage ~= 1 then
    missing[#missing + 1] = { kind = "danger", text = "Main bar is on page " .. s.barPage, badge = "P" .. s.barPage, icon = ICON.page,
      hint = "Your spells are on page 1. Press Shift+1 to go back. /coach pages stops Shift+number from switching pages." }
  end
  if options.threat ~= false then
    local threat = Engine.threat(s)
    if threat then missing[#missing + 1] = threat end
  end
  for _, entry in ipairs(profile.checklist) do
    if not entry.tip then
      local item = evaluate(entry, s)
      if item then missing[#missing + 1] = item end
    end
  end
  local without, better = Engine.choiceItems(profile, s)
  for _, item in ipairs(without) do missing[#missing + 1] = item end
  if s.healthPct and s.healthPct < 50 then
    missing[#missing + 1] = { text = ("Health %d%%"):format(math.floor(s.healthPct)), hint = "Eat or bandage before the next pull.",
      icon = ICON.food, badge = ("%d"):format(math.floor(s.healthPct)), use = "rest" }
  end
  if s.usesMana and s.manaPct and s.manaPct < (options.drinkAt or 60) then
    -- restFix: a spell that gets mana back without drinking (Life Tap)
    local sp = profile.restFix and s.spells[profile.restFix]
    missing[#missing + 1] = { text = ("Mana %d%%"):format(math.floor(s.manaPct)), hint = text(profile.restHint, s) or "Drink before the next pull.",
      icon = sp and sp.icon or ICON.drink, spell = sp and sp.name, keybind = sp and s.keys and s.keys[sp.name] or nil,
      badge = ("%d"):format(math.floor(s.manaPct)), use = not sp and "rest" or nil }
  end
  for _, item in ipairs(better) do missing[#missing + 1] = item end   -- last: you can pull without these
  return missing
end

---------------------------------------------------------------------------
-- Professions: which two to take, and what to do next in each
---------------------------------------------------------------------------

local function listed(list, name)
  for _, v in ipairs(list or {}) do if v == name then return true end end
  return false
end

local function sentence(names)
  if #names <= 1 then return names[1] or "" end
  return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

-- The two primary professions to suggest for a class.
--   picks   ns.ProfessionPicks (see Data/Professions.lua)
--   goal    "gear", "balanced", "gold" or "endgame"
--   first, second   a profession you chose yourself, or "auto"
-- Returns { name, name }, why. A profession you chose always comes first; the
-- goal's pair fills what is left.
function Engine.professionPair(class, picks, goal, first, second)
  picks = picks or {}
  local byGoal = (picks.byClass and picks.byClass[class]) or picks.any or {}
  local suggested = byGoal[goal] or byGoal.gear or {}
  local pair, chosen = {}, 0
  for _, own in ipairs({ first, second }) do
    if type(own) == "string" and own ~= "auto" and listed(picks.primary, own) and not listed(pair, own) then
      pair[#pair + 1] = own
      chosen = chosen + 1
    end
  end
  for _, name in ipairs(suggested) do
    if #pair < 2 and not listed(pair, name) then pair[#pair + 1] = name end
  end
  local why = (picks.why and picks.why[byGoal[goal] and goal or "gear"]) or ""
  if chosen == 2 then why = "Your own choice." elseif chosen == 1 then why = "Your own choice, plus one that fits your goal." end
  return pair, why
end

-- The stretch of a guide your skill is in: { from, to, what }, or nil.
function Engine.professionStep(guide, skill)
  for _, step in ipairs(guide and guide.steps or {}) do
    if skill >= step[1] and skill < step[2] then return step end
  end
end

-- The whole plan in words, for /coach professions.
--   mine   what you have learned (as for professionLines); who = "Affliction Warlock"
function Engine.professionReport(mine, who, options)
  local picks, guides = options.professionPicks, options.professionData or {}
  local goal, goalName = options.goal or "gear", nil
  for _, g in ipairs(picks.goals or {}) do if g[1] == goal then goalName = g[2] end end
  local pair, why = Engine.professionPair(options.class, picks, goal, options.first, options.second)
  local out = { ("Professions for your %s. Goal: %s."):format(who, goalName or "Make my own gear while leveling"),
    ("  Suggested: %s. %s"):format(table.concat(pair, " and "), why) }
  for _, name in ipairs(pair) do if guides[name] then out[#out + 1] = ("  %s: %s"):format(name, guides[name].about) end end
  out[#out + 1] = "  Change the goal or pick your own two: Esc > Options > AddOns > ClassCoach > Professions."
  if #mine == 0 then out[#out + 1] = "  You have not learned a profession yet. Trainers are in every capital city: ask a guard." end
  local has = {}
  for _, p in ipairs(mine) do
    has[p.name] = true
    local guide = guides[p.name]
    local step = guide and Engine.professionStep(guide, p.skill)
    out[#out + 1] = ("  %s %d%s%s"):format(p.name, p.skill, p.max and (" of " .. p.max) or "",
      step and (": %s %s (to %d)"):format(guide.verb, step[3], step[2]) or (p.skill >= 300 and ": finished" or ""))
    for _, st in ipairs(guide and guide.steps or {}) do
      if st[1] > p.skill and st[1] < p.skill + 60 then out[#out + 1] = ("    from %d: %s %s"):format(st[1], guide.verb, st[3]) end
    end
  end
  local free = {}
  for _, name in ipairs(picks.secondary or {}) do if not has[name] then free[#free + 1] = name end end
  if #free > 0 then out[#out + 1] = "  Free to learn, they use no profession slot: " .. table.concat(free, ", ") .. "." end
  out[#out + 1] = "  Steps follow the Forever guides on wow-professions.com (based on the beta)."
  return out
end

-- Lines for the journey panel.
--   professions   what you have learned: { { name, skill, max, icon, primary } }, or nil when unreadable
--   options       professionData, professionPicks, class, goal, first, second, secondary (false = don't suggest them)
-- At most: one line on what to learn, one on the secondary professions, a line
-- for each profession at its cap, and two "what next" lines (your two main
-- professions before the secondary ones).
function Engine.professionLines(professions, level, options)
  local lines = {}
  local guides, picks = options.professionData or {}, options.professionPicks
  if not professions and not picks then return lines end
  professions = professions or {}
  local have, primaries = {}, 0
  for _, p in ipairs(professions) do
    have[p.name] = true
    if p.primary then primaries = primaries + 1 end
  end

  -- What to learn. Only for a slot that is still free: a profession you already took is your choice.
  if picks and options.readable ~= false and (level or 1) >= 5 then
    if primaries < 2 then
      local pair, why = Engine.professionPair(options.class, picks, options.goal or "gear", options.first, options.second)
      local wanted = {}
      for _, name in ipairs(pair) do
        if not have[name] and #wanted < 2 - primaries then wanted[#wanted + 1] = name end
      end
      if #wanted > 0 then
        local about = {}
        for _, name in ipairs(wanted) do if guides[name] and guides[name].about then about[#about + 1] = name .. ": " .. guides[name].about end end
        lines[#lines + 1] = { kind = "do", text = "Learn " .. sentence(wanted),
          hint = ("%s %s Trainers are in every capital city: ask a guard. /coach professions shows the plan."):format(why, table.concat(about, " ")) }
      end
    end
    if options.secondary ~= false then
      local missing = {}
      for _, name in ipairs(picks.secondary or {}) do if not have[name] then missing[#missing + 1] = name end end
      if #missing > 0 then
        lines[#lines + 1] = { kind = "info", text = "Also learn " .. sentence(missing),
          hint = "These use no profession slot, so every character can have all three. First Aid also makes healing potions in Forever, and cooked food gives the Well Fed buff." }
      end
    end
  end

  -- At the cap: a trainer visit. Then what to do next, main professions first.
  local nextLines = 0
  local function consider(p)
    local guide = guides[p.name]
    if p.max and p.max < 300 and p.skill >= p.max - 5 then
      local tier
      for _, t in ipairs(guide and guide.tiers or {}) do if t.cap == p.max then tier = t end end
      lines[#lines + 1] = { kind = "do", text = ("%s %d of %d: train the next rank"):format(p.name, p.skill, p.max), icon = p.icon,
        hint = tier and ("%s %s needs %s. At %d you stop gaining skill until you have it."):format(tier.name, p.name, tier.needs, p.max)
          or ("At %d you stop gaining skill. A %s trainer teaches the next rank."):format(p.max, p.name) }
    elseif guide and nextLines < 2 and p.skill < 300 then
      local step = Engine.professionStep(guide, p.skill)
      if step then
        nextLines = nextLines + 1
        lines[#lines + 1] = { kind = "info", text = ("%s %d: %s %s"):format(p.name, p.skill, guide.verb or "craft", step[3]), icon = p.icon,
          hint = ("That takes you from %d to %d. From the Forever guide on %s; materials and amounts are there."):format(step[1], step[2], guide.source or "the web") }
      end
    end
  end
  for _, p in ipairs(professions) do if p.primary then consider(p) end end
  for _, p in ipairs(professions) do if not p.primary then consider(p) end end
  return lines
end

---------------------------------------------------------------------------
-- The journey: everything outside the fight that makes leveling smoother
---------------------------------------------------------------------------


-- A buff whose name starts with `prefix` (names differ a little between
-- foods and clients). nil when buffs can't be read.
local function buffStarting(s, prefix)
  if not s.buffs then return nil end
  for name in pairs(s.buffs) do
    if name:sub(1, #prefix) == prefix then return true end
  end
  return false
end

-- s.journey = { xp = { cur, max, rested, resting }, talentPoints, durability (lowest %),
--   freeSlots, hasItem(name) }. Every field may be nil when the game won't say.
-- Returns { xp = { pct, restedPct, resting }, lines = { { kind, text, hint } } }
-- kind: "do" (worth acting on now), "info" (good to know).
function Engine.journey(profile, s, options)
  options = options or {}
  local j = s.journey or {}
  local out = { lines = {} }
  -- icon: a texture path, or { spell = key } for that spell's own icon
  local function add(kind, line, hint, icon) out.lines[#out.lines + 1] = { kind = kind, text = line, hint = hint, icon = icon } end

  local train, restedOn, gear = options.train ~= false, options.rested ~= false, options.gear ~= false
  -- a number, or true when the game says "some" without a count
  local unspent = j.talentPoints
  if train and (unspent == true or (type(unspent) == "number" and unspent > 0)) then
    -- from the build you follow and the talents you already have; by level only when the game hides them
    local plan = s.talentState and s.talentState.plan
    local pick = plan and plan.readable and Engine.nextTalent(plan) or Engine.talentFor(plan, s.level)
    add("do", unspent == true and "Talent points to spend" or unspent == 1 and "1 talent point to spend" or (unspent .. " talent points to spend"),
      pick and ("Suggested: " .. pick .. ".") or "Open your talents (N) and spend it.", ICON.talent)
  end

  if train and s.bookReady then
    local untrained = {}
    for key, meta in pairs(profile.spells) do
      if meta.learn and s.level >= meta.learn and not s:known(key) then untrained[#untrained + 1] = key end
    end
    if #untrained > 0 then
      table.sort(untrained)
      add("do", "Not trained: " .. table.concat(untrained, ", "), "Visit your class trainer: you can learn it now.", { spell = untrained[1] })
    end
  end

  for _, entry in ipairs(profile.checklist) do
    if entry.tip then
      local item = evaluate(entry, s)
      if item then add("do", item.text, item.hint, item.icon) end
    end
  end

  if options.food and s.level >= 5 and buffStarting(s, "Well Fed") == false then
    add("do", "No food buff", "Eat cooked food (marked Nutritious) for 10 seconds: Well Fed gives +5% XP from kills for 15 minutes.", ICON.food)
  end

  local xp = j.xp
  if xp and xp.max and xp.max > 0 and s.level < 60 then
    out.xp = { pct = (xp.cur or 0) / xp.max * 100, resting = xp.resting == true }
    local rested = xp.rested or 0
    out.xp.restedPct = rested / xp.max * 100
    if not restedOn then  -- luacheck: ignore 542
      -- the bar still shows it; just no reminders
    elseif xp.resting then
      add("info", "In a rest area", "Log out here: rested XP builds while you are away, and doubles XP from kills.", ICON.rest)
    elseif rested <= 0 then
      add("do", "No rested XP", j.hasItem and j.hasItem("Camp Tent")
        and "Pitch your Camp Tent at a campfire (once an hour), or log out in an inn or city."
        or "Log out in an inn or city: rested XP doubles XP from kills. A Camp Tent (Leatherworking 20) tops it up on the road.", ICON.rest)
    elseif out.xp.restedPct < 5 and j.hasItem and j.hasItem("Camp Tent") then
      add("info", ("Rested XP low (%d%% of a level)"):format(math.floor(out.xp.restedPct)),
        "Your Camp Tent tops it up to 5% at a campfire, once an hour.", ICON.rest)
    end
  end

  -- Forever calls the sleeping bag's buff "Well-Rested"
  if restedOn and j.hasItem and j.hasItem("Cozy Sleeping Bag") and buffStarting(s, "Well-Rested") == false and s.level < 60 then
    add("do", "Sleeping bag buff missing", "Lie on your Cozy Sleeping Bag: +1% XP per minute, up to 3% after 3 minutes. Once an hour.", ICON.sleep)
  end

  if gear and j.durability and j.durability < 25 then
    add("do", ("Gear at %d%% durability"):format(math.floor(j.durability)), "Repair at any vendor with an anvil icon before it breaks.", ICON.repair)
  end
  if gear and j.freeSlots and j.freeSlots <= 2 then
    add("do", j.freeSlots == 0 and "Bags full" or ("Bags nearly full (%d free)"):format(j.freeSlots), "Sell grey items at a vendor.", ICON.bags)
  end

  -- Supplies: shout at a vendor, stay quiet elsewhere unless you are out.
  local sup = options.supplies ~= false and j.supplies
  if sup and s.level >= 5 then
    -- what vendors usually sell for your level: { level, name }
    local function forLevel(list)
      local pick
      for _, row in ipairs(list or {}) do if s.level >= row[1] then pick = row end end
      return pick
    end
    local data = options.data or {}
    -- `make`: a spell of yours that conjures it (profile.conjure), so the line says "cast" instead of "buy"
    local function stock(count, what, icon, low, suggestion, make)
      if count == nil then return end
      local sp = make and s.spells[make]
      if sp then
        if count == 0 then add("do", "Out of " .. what, ("Cast %s: it makes them for free."):format(sp.name), sp.icon or icon) end
        return
      end
      local buy = suggestion and (" For your level: " .. suggestion .. ".") or ""
      if j.atVendor and count < low then
        add("do", ("Buy %s: %d left"):format(what, count), "You are at a vendor. If this one doesn't sell it, an innkeeper does." .. buy, icon)
      elseif count == 0 then
        add("do", "Out of " .. what, "Buy some at the next innkeeper or general goods vendor." .. buy, icon)
      end
    end
    local water, bread = forLevel(data.drinks), forLevel(data.foods)
    local conjure = profile.conjure or {}
    if s.usesMana then stock(sup.drink, "water", ICON.drink, 5, water and water[2], conjure.drink) end
    stock(sup.food, "food", ICON.food, 5, bread and (bread[2] .. " fills you up; cooked food also gives the XP buff"), conjure.food)
    -- carrying water far below your level: say what would be better
    local best = sup.best and sup.best.drink
    if s.usesMana and best and water and sup.drink > 0 and best.level < water[1] and water[1] - best.level >= 10 then
      add(j.atVendor and "do" or "info", "Better water exists for your level",
        ("You carry %s. %s restores much more."):format(best.name or "low-level water", water[2]), ICON.drink)
    end
    for _, want in ipairs(profile.supplies or {}) do
      if (not want.needs or s:known(want.needs)) and s.itemCount then
        local count = s.itemCount(want.item)
        if type(count) == "number" then stock(count, want.name, want.icon, want.low or 2) end
      end
    end
    -- For emergencies: a healing potion (instant, works in a fight), a mana potion, bandages.
    -- In Forever healing potions are First Aid recipes: Minor at skill 55, Lesser at 85, Healing at 135.
    if s.level >= 10 and sup.best then
      local firstAid
      for _, p in ipairs(j.professions or {}) do if p.name == "First Aid" then firstAid = p end end
      if not sup.best.healingpotion then
        local how = not firstAid and "First Aid makes them in Forever (from skill 55), or buy a few on the auction house."
          or firstAid.skill >= 55 and "You can make them yourself with First Aid: Minor Healing Potion from skill 55, Lesser from 85, Healing from 135."
          or ("First Aid makes them in Forever from skill 55 (yours is %d)."):format(firstAid.skill)
        add("info", "No healing potion", "Instant, and it works in a fight: your emergency button. " .. how
          .. " Use them: don't save potions for a perfect moment. /coach bar puts yours on the react bar.", ICON.potion)
      end
      if s.usesMana and s.level >= 15 and profile.manaPotion ~= false and not sup.best.manapotion then
        add("info", "No mana potion", "For a long fight or a bad pull. Alchemists make them: buy a few on the auction house. /coach bar puts yours on the react bar.",
          ICON.manaPotion)
      end
      if firstAid and not sup.best.bandage then
        add("info", "No bandages", "Make some from cloth with First Aid. They heal you between fights at no mana cost.", ICON.bandage)
      end
    end
    if j.emptyBagSlots and j.emptyBagSlots > 0 then
      add(j.atVendor and "do" or "info", j.emptyBagSlots == 1 and "A bag slot is empty" or (j.emptyBagSlots .. " bag slots are empty"),
        "Buy bags early: your backpack fills fast. Trade vendors and the auction house sell small bags for a few silver.", ICON.bags)
    end
    if j.atVendor and j.canRepair and j.durability and j.durability < 90 then
      add("do", ("Repair here (gear at %d%%)"):format(math.floor(j.durability)), "This vendor repairs: click the anvil button.", ICON.repair)
    end
  end

  -- Professions: which to learn, a trainer visit at the skill cap, and what to do next in each.
  if options.professions ~= false then
    for _, line in ipairs(Engine.professionLines(j.professions, s.level, options)) do
      add(line.kind, line.text, line.hint, line.icon or ICON.trainer)
    end
  end

  -- The roadmap: milestones due now, the next one coming, and where to be.
  if options.roadmap ~= false then
    local data = options.data or {}
    local due, upcoming = 0, nil
    local function consider(m)
      if s.level >= m.level then
        local show
        if m.done then
          local fine, finished = pcall(m.done, s)
          show = fine and not finished and s.level - m.level <= 10
        else
          show = s.level - m.level <= 1
        end
        if show and due < 2 then
          due = due + 1
          add(m.done and "do" or "info", text(m.text, s), text(m.hint, s), m.icon or ICON.quest)
        end
      elseif not upcoming or m.level < upcoming.level then
        upcoming = m
      end
    end
    for _, m in ipairs(data.milestones or {}) do consider(m) end
    for _, m in ipairs(profile.milestones or {}) do consider(m) end
    if upcoming then
      add("info", ("At level %d: %s"):format(upcoming.level, text(upcoming.text, s)), text(upcoming.hint, s), upcoming.icon or ICON.quest)
    end
    local function fitting(list)
      local names = {}
      for _, row in ipairs(list or {}) do
        if s.level >= row[1] and s.level <= row[2] then names[#names + 1] = row[3] end
      end
      return names
    end
    local faction = s.faction or "none"
    local zones = fitting(data.zones and data.zones[faction])
    if #zones > 0 then
      add("info", "Quest in: " .. zones[#zones], #zones > 1 and ("Also fine at your level: " .. table.concat(zones, "; ", 1, #zones - 1) .. ".") or nil, ICON.map)
    end
    local dungeons = fitting(data.dungeons and data.dungeons[faction])
    if #dungeons > 0 then
      add("info", "Dungeon: " .. dungeons[1], #dungeons > 1 and ("Also in range: " .. table.concat(dungeons, ", ", 2) .. ".") or "In range for your level. Bring friends.", ICON.dungeon)
    end
  end

  local nextLevel = Engine.nextTraining(profile, s.level)
  if train and nextLevel then
    add("info", ("New spells at level %d"):format(nextLevel), profile.trainer[nextLevel] and ("Your trainer will teach: " .. profile.trainer[nextLevel] .. ".") or nil, ICON.trainer)
  end
  return out
end
