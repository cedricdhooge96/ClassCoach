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
  page = "Interface\\Icons\\INV_Misc_Book_11", quest = "Interface\\Icons\\INV_Misc_Note_01",
  camp = "Interface\\Icons\\Spell_Fire_Fire", key = "Interface\\Icons\\INV_Misc_Key_03", heal = "Interface\\Icons\\Spell_Holy_FlashHeal",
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
  -- A skull is any enemy more than ten levels above you, and every boss. The game does not say which.
  if t.level < 0 and s.inGroup then
    return { kind = "info", soft = true, text = "A boss, or far above you", badge = "??", icon = ICON.skull,
      hint = "A skull: a boss, or an enemy far above your level. Only start when your whole group is ready." }
  end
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
  if s.inCombat or s.dead or s.flying then return missing end   -- dead or on a flight path: none of it can be cast
  if s.barPage and s.barPage ~= 1 then
    missing[#missing + 1] = { kind = "danger", text = "Main bar is on page " .. s.barPage, badge = "P" .. s.barPage, icon = ICON.page,
      hint = "Your spells are on page 1. Press Shift+1 to go back. /coach pages stops Shift+number from switching pages." }
  end
  local threat = Engine.threat(s)
  if threat and not threat.soft then missing[#missing + 1] = threat end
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
    -- restFix: a spell that gets mana back without drinking (Life Tap). Not while it is on cooldown: Evocation is
    -- that for 8 minutes, and a lit button that does nothing hides the drink.
    local sp = profile.restFix and s:ready(profile.restFix) ~= false and s.spells[profile.restFix]
    missing[#missing + 1] = { text = ("Mana %d%%"):format(math.floor(s.manaPct)), hint = text(profile.restHint, s) or "Drink before the next pull.",
      icon = sp and sp.icon or ICON.drink, spell = sp and sp.name or nil, keybind = sp and s.keys and s.keys[sp.name] or nil,
      badge = ("%d"):format(math.floor(s.manaPct)), use = not sp and "rest" or nil }
  end
  for _, item in ipairs(better) do missing[#missing + 1] = item end   -- last: you can pull without these
  if threat and threat.soft then missing[#missing + 1] = threat end
  return missing
end

---------------------------------------------------------------------------
-- Professions: which two to take, and what to do next in each
---------------------------------------------------------------------------

local function listed(list, name)
  for _, v in ipairs(list or {}) do if v == name then return true end end
  return false
end

local function sentence(names, word)
  if #names <= 1 then return names[1] or "" end
  return ("%s %s %s"):format(table.concat(names, ", ", 1, #names - 1), word or "and", names[#names])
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

-- A text of the profession data that may differ by side: a string, or { Alliance = ..., Horde = ... }.
local function forSide(v, faction)
  if type(v) == "table" then return v[faction] or v.Alliance end
  return v
end

-- The stretch of a guide your skill is in: from, to, what (nil past the last one).
function Engine.professionStep(guide, skill, faction)
  for _, step in ipairs(guide and guide.steps or {}) do
    if skill >= step[1] and skill < step[2] then return step[1], step[2], forSide(step[3], faction) end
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
  out[#out + 1] = "  Change the goal or pick your own two: type /coach and open Professions."
  if #mine == 0 then out[#out + 1] = "  You have not learned a profession yet. Trainers are in every capital city: ask a guard." end
  local has = {}
  for _, p in ipairs(mine) do
    has[p.name] = true
    local guide = guides[p.name]
    local _, to, what = Engine.professionStep(guide, p.skill, options.faction)
    out[#out + 1] = ("  %s %d%s%s"):format(p.name, p.skill, p.max and (" of " .. p.max) or "",
      what and (": %s %s (to %d)"):format(guide.verb, what, to) or (p.skill >= 300 and ": finished" or ""))
    for _, st in ipairs(guide and guide.steps or {}) do
      if st[1] > p.skill and st[1] < p.skill + 60 then out[#out + 1] = ("    from %d: %s %s"):format(st[1], guide.verb, forSide(st[3], options.faction)) end
    end
  end
  local free = {}
  for _, name in ipairs(picks.secondary or {}) do if not has[name] then free[#free + 1] = name end end
  if #free > 0 then out[#out + 1] = "  Free to learn, they use no profession slot: " .. table.concat(free, ", ") .. "." end
  out[#out + 1] = ("  Steps follow the Forever guides on wow-professions.com, read on %s."):format(picks.read)
  return out
end

-- Lines for the journey list, each { what = its place in ORDER below, kind, text, hint, icon }.
--   professions   what you have learned: { { name, skill, max, icon, primary } }, or nil when unreadable
--   options       professionData, professionPicks, class, faction, goal, first, second, secondary (false = don't suggest them)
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
        lines[#lines + 1] = { what = "learn", kind = "do", text = "Learn " .. sentence(wanted),
          hint = why .. " The trainers are in every capital city: ask a guard." }
      end
    end
    if options.secondary ~= false then
      local missing = {}
      for _, name in ipairs(picks.secondary or {}) do if not have[name] then missing[#missing + 1] = name end end
      if #missing > 0 then
        lines[#lines + 1] = { what = "free", kind = "info", text = "Also learn " .. sentence(missing),
          hint = "They use no profession slot. First Aid makes bandages and healing potions, Cooking gives food with bonus XP and campfires." }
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
      lines[#lines + 1] = { what = "cap", kind = "do", text = ("%s %d of %d: train the next rank"):format(p.name, p.skill, p.max), icon = p.icon,
        hint = tier and ("%s. You need %s."):format(forSide(tier.how, options.faction), tier.needs) or ("A %s trainer teaches it."):format(p.name) }
    elseif guide and nextLines < 2 then
      local from, to, what = Engine.professionStep(guide, p.skill, options.faction)
      if what then
        nextLines = nextLines + 1
        lines[#lines + 1] = { what = "step", kind = "info", text = ("%s %d: %s %s"):format(p.name, p.skill, guide.verb, what), icon = p.icon,
          hint = ("From skill %d to %d. Recipes, materials and maps: the Forever guide on wow-professions.com."):format(from, to) }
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

-- How many you carry of what a `supplies` entry names, all its items together. nil when one cannot be counted.
local function carried(s, want)
  local ids, total = text(want.items or want.item, s), 0
  if not (ids and s.itemCount) then return nil end
  for _, id in ipairs(type(ids) == "table" and ids or { ids }) do
    local count = s.itemCount(id)
    if type(count) ~= "number" then return nil end
    total = total + count
  end
  return total
end

-- Is a buff on whose name holds these words? Names differ a little between ranks,
-- foods and clients. nil when buffs can't be read.
local function buffWith(s, words)
  if not s.buffs then return nil end
  for name in pairs(s.buffs) do
    if name:find(words, 1, true) then return true end
  end
  return false
end

-- The order of the lines, by what they are about: first what is quick and helps
-- most, last what can wait for the whole game. The list shows few lines, so the
-- old order of the code hid "Quest in" behind "Also learn First Aid".
local ORDER = {}
for i, what in ipairs({
  "vendor", "talents", "legacy", "gear", "bags", "empty", "train", "rank", "macro", "tip", "milestone", "cap", "bed", "tent", "food", "learn",
  "cast", "soon", "camp", "slots", "potion", "rest", "step", "rested", "supply", "later", "free",
}) do ORDER[what] = i end

local MOST, MOST_DO = 5, 3   -- lines on the list, and how many of them are for now

-- Puts the lines in the order they are shown; returns them and how many to show.
-- `where` has the first line for itself. The rest stays behind "+N more".
local function arrange(lines, where)
  local now, later, out = {}, {}, { where }
  for i, line in ipairs(lines) do line.order = ORDER[line.what] * 100 + i end
  table.sort(lines, function(a, b) return a.order < b.order end)
  for _, line in ipairs(lines) do
    local list = line.kind == "do" and now or later
    list[#list + 1] = line
  end
  local room = MOST - #out
  local doing = math.min(#now, math.max(MOST_DO, room - #later))
  local coming = math.min(#later, room - doing)
  local shown = #out + doing + coming
  for i = 1, doing do out[#out + 1] = now[i] end
  for i = 1, coming do out[#out + 1] = later[i] end
  for i = doing + 1, #now do out[#out + 1] = now[i] end
  for i = coming + 1, #later do out[#out + 1] = later[i] end
  return out, shown
end

-- The dungeon for your level: the one that starts last of those you are high enough
-- for (the first that fits is one you outgrew), then up to three before it.
local function dungeonLine(rows, level)
  local fits, best, others = {}, {}, {}
  for _, row in ipairs(rows or {}) do if level >= row[1] and level <= row[2] then fits[#fits + 1] = row end end
  if #fits == 0 then return nil end
  table.sort(fits, function(a, b) if a[1] ~= b[1] then return a[1] > b[1] end return a[3] < b[3] end)
  for _, row in ipairs(fits) do
    local list = row[1] == fits[1][1] and best or others
    if #others < 3 then list[#list + 1] = row[3] end
  end
  return ("With a group: %s.%s"):format(sentence(best, "or"), #others > 0 and (" Also in range: %s."):format(sentence(others)) or "")
end

-- What to add to a campfire: the most useful item your professions make that your
-- own buffs do not already cover (ns.ProfessionPicks.camp). nil: nothing, or unknown.
local function campItem(s, professions, options)
  local picks, skill = options.professionPicks or {}, {}
  for _, p in ipairs(professions or {}) do skill[p.name] = p.skill end
  if not skill.Cooking or not s.buffs then return nil end
  local oneTwin = picks.oneTwin and picks.oneTwin[options.class]
  if oneTwin and not buffWith(s, oneTwin) then return nil end
  for _, c in ipairs(picks.camp or {}) do
    local covered = buffWith(s, c.twin) or (c.from == options.class and not oneTwin)
    if (skill[c.profession] or 0) >= 20 and not covered and (not c.only or c.only[options.class]) then return c end
  end
end

-- s.journey = { xp = { cur, max, rested, resting }, talentPoints, durability (lowest %),
--   freeSlots, hasItem(name), race }. Every field may be nil when the game won't say.
-- Returns { xp = { pct, restedPct, resting }, shown = n, lines = { { kind, text, hint, icon } } }:
-- show the first n lines, and offer the others.
-- A line with `quiet` = { names } is put away for good by a right-click: the names go to options.quiet.
-- kind: "where" (always the first: where to be), "do" (worth acting on now), "info" (good to know).
function Engine.journey(profile, s, options)
  options = options or {}
  local j = s.journey or {}
  local data, out, lines = options.data or {}, {}, {}
  -- icon: a texture path, or { spell = key } for that spell's own icon
  local function add(what, kind, line, hint, icon, quiet)
    lines[#lines + 1] = { what = what, kind = kind, text = line, hint = hint, icon = icon, quiet = quiet }
  end
  local hushed = type(options.quiet) == "table" and options.quiet or {}

  -- a number, or true when the game says "some" without a count
  local unspent = j.talentPoints
  if unspent == true or (type(unspent) == "number" and unspent > 0) then
    -- from the build you follow and the talents you already have; by level only when the game hides them
    local plan = s.talentState and s.talentState.plan
    local pick = plan and plan.readable and Engine.nextTalent(plan) or Engine.talentFor(plan, s.level)
    add("talents", "do", unspent == true and "Talent points to spend" or unspent == 1 and "1 talent point to spend" or (unspent .. " talent points to spend"),
      pick and ("Suggested: " .. pick .. ".") or "Open your talents (N) and spend it.", ICON.talent)
  end

  -- Only while a point can be spent, and only when the game says on what: a Legacy point is hard to take back.
  local legacy = j.legacy and options.legacyData and Engine.legacy(options.legacyData,
    { level = s.level, class = options.class, professions = j.professions }, j.legacy, options.legacyGoal)
  if legacy and legacy.next and not legacy.waiting and (legacy.free or 0) > 0 then
    add("legacy", "do", (legacy.free == 1 and "Legacy point: " or legacy.free .. " Legacy points: ") .. legacy.next.name,
      legacy.next.why .. " Press Y to take it. More: /coach legacy.", legacy.next.icon or options.legacyData.icon)
  end

  if s.bookReady then
    local untrained = {}
    for key, meta in pairs(profile.spells) do
      if meta.learn and s.level >= meta.learn and not s:known(key) then untrained[#untrained + 1] = key end
    end
    if #untrained > 0 then
      table.sort(untrained)
      add("train", "do", "Not trained: " .. (#untrained <= 2 and sentence(untrained) or ("%s and %d more"):format(untrained[1], #untrained - 1)),
        "Your class trainer can teach you now: " .. sentence(untrained) .. ".", { spell = untrained[1] })
    end
  end

  local old, quiet = {}, {}
  for _, name in ipairs(j.oldRanks or {}) do
    if not hushed["rank:" .. name] then old[#old + 1], quiet[#quiet + 1] = name, "rank:" .. name end
  end
  if #old > 0 then
    add("rank", "do", #old == 1 and ("Your %s button casts an old rank"):format(old[1]) or "Old ranks on your bars: " .. sentence(old),
      ("Drag %s from your spellbook onto your bar: the new rank does more."):format(sentence(old)), ICON.trainer, quiet)
  end

  for _, m in ipairs(j.macros or {}) do   -- one at a time: a beginner learns one key at a time
    if not hushed["macro:" .. m.name] then
      add("macro", "do", "New key: " .. m.name, ("%s %s /coach bar puts it on a free button. None free? Type /coach macros and drag it from /macro."):format(m.about, m.why), ICON.key, { "macro:" .. m.name })
      break
    end
  end

  -- Two options of the game that work on every button. The key and the switch are read, because a line that
  -- names the wrong key, or asks for what is on already, is worse than none.
  local heals, taunts = false, false
  for key, meta in pairs(profile.spells) do
    if s:known(key) then heals, taunts = heals or meta.heal == true, taunts or meta.taunt == true end
  end
  local held, helper = j.mouseoverKey, s.inGroup and (s.role == "heal" and heals or s.role == "tank" and taunts)
  if heals and not hushed.selfcast and j.selfCast ~= nil then
    add("cast", "info", j.selfCast and ("Hold %s and press a heal: it goes to you"):format(j.selfCast) or "Pick a key that sends a heal to you",
      (j.selfCast and "" or "In Esc > Options > Combat > Self Cast. Hold that key and press a heal: it goes to you. ")
        .. "Your enemy stays targeted. It works for every spell that helps, on every button.", ICON.heal, { "selfcast" })
  end
  if helper and j.mouseoverCast == false and held ~= nil and not hushed.mouseover then
    local tank = s.role == "tank"
    add("cast", "info", tank and "Point at an enemy to pull it to you" or "Point at a friend's frame to heal him",
      ("Turn on Mouseover Cast in Esc > Options > Combat. Then %s at %s and press %s: your target stays the same.%s"):format(
        held and ("hold %s, point"):format(held) or "point", tank and "the enemy" or "your friend", tank and "the spell that makes it attack you" or "the heal",
        held and "" or " Every spell then goes to who is under your mouse."), ICON.heal, { "mouseover" })
  end

  for _, entry in ipairs(profile.checklist) do
    if entry.tip then
      local item = evaluate(entry, s)
      if item then add("tip", "do", item.text, item.hint, item.icon) end
    end
  end

  if s.level >= 5 and buffWith(s, "Well Fed") == false then
    add("food", "do", "No food buff", "Eat cooked food (it says Nutritious) for 10 seconds: 5% more XP from kills for 15 minutes.", ICON.food)
  end

  local xp = j.xp
  local tent = j.hasItem and j.hasItem("Camp Tent")
  local tentNow = false
  if xp and xp.max and xp.max > 0 and s.level < 60 then
    out.xp = { pct = (xp.cur or 0) / xp.max * 100, resting = xp.resting == true }
    local rested = xp.rested or 0
    out.xp.restedPct = rested / xp.max * 100
    tentNow = tent and not xp.resting and out.xp.restedPct < 5
    if xp.resting then
      add("rest", "info", "In a rest area", "Log out here: rested XP builds while you are away, and doubles XP from kills.", ICON.rest)
    elseif rested <= 0 and tent then
      add("tent", "do", "No rested XP", "Pitch your Camp Tent at a campfire (once an hour), or log out in an inn or city.", ICON.rest)
    elseif rested <= 0 then
      add("rested", "info", "No rested XP", "Log out in an inn or city: rested XP doubles XP from kills. A Camp Tent (Leatherworking 20) tops it up on the road.", ICON.rest)
    elseif tentNow then
      add("rested", "info", ("Rested XP low (%d%% of a level)"):format(math.floor(out.xp.restedPct)),
        "Your Camp Tent tops it up to 5% at a campfire, once an hour.", ICON.rest)
    end
  end

  -- Forever calls the sleeping bag's buff "Well-Rested"
  if j.hasItem and j.hasItem("Cozy Sleeping Bag") and buffWith(s, "Well-Rested") == false and s.level < 60 then
    add("bed", "do", "Sleeping bag buff missing", "Lie on your Cozy Sleeping Bag for 3 minutes: 3% more XP for two hours.", ICON.sleep)
  end

  -- You add one camp item an hour, so with a tent to pitch no other is named.
  local camp = not tentNow and not (xp and xp.resting) and buffWith(s, "Camp Benefits") == false
    and campItem(s, j.professions, options)
  if camp then
    add("camp", "info", ("Camp: %s for an hour"):format(camp.gives),
      ("Make a Basic Campfire Kit with Cooking and the %s with %s. Place both and type /sit: you have it after a minute."):format(camp.item, camp.profession),
      ICON.camp)
  end

  if j.durability and j.durability < 25 then
    add("gear", "do", ("Gear at %d%% durability"):format(math.floor(j.durability)), "Repair at any vendor with an anvil icon before it breaks.", ICON.repair)
  end
  if j.freeSlots and j.freeSlots <= 2 then
    add("bags", "do", j.freeSlots == 0 and "Bags full" or ("Bags nearly full (%d free)"):format(j.freeSlots), "Sell grey items at a vendor.", ICON.bags)
  end

  -- Supplies: shout at a vendor, stay quiet elsewhere unless you are out.
  local sup = j.supplies
  if sup and s.level >= 5 then
    -- what vendors usually sell for your level: { level, name }
    local function forLevel(list)
      local pick
      for _, row in ipairs(list or {}) do if s.level >= row[1] then pick = row end end
      return pick
    end
    -- `make`: a spell of yours that conjures it (profile.conjure), so the line says "cast" instead of "buy"
    local function stock(count, what, icon, low, suggestion, make)
      if count == nil then return end
      local sp = make and s.spells[make]
      if sp then
        if count == 0 then add("empty", "do", "Out of " .. what, ("Cast %s: it makes them for free."):format(sp.name), sp.icon or icon) end
        return
      end
      local buy = suggestion and (" For your level: " .. suggestion .. ".") or ""
      if j.atVendor and count < low then
        add("vendor", "do", ("Buy %s: %d left"):format(what, count), "You are at a vendor. If this one doesn't sell it, an innkeeper does." .. buy, icon)
      elseif count == 0 then
        add("empty", "do", "Out of " .. what, "Buy some at the next innkeeper or general goods vendor." .. buy, icon)
      end
    end
    local water, bread = forLevel(data.drinks), forLevel(data.foods)
    local conjure = profile.conjure or {}
    if s.usesMana then stock(sup.drink, "water", ICON.drink, 5, water and water[2], conjure.drink) end
    stock(sup.food, "food", ICON.food, 5, bread and (bread[2] .. " fills you up; cooked food also gives the XP buff"), conjure.food)
    -- carrying water far below your level: say what would be better
    local best = sup.best and sup.best.drink
    if s.usesMana and best and water and sup.drink > 0 and best.level < water[1] and water[1] - best.level >= 10 then
      add(j.atVendor and "vendor" or "supply", j.atVendor and "do" or "info", "Better water exists for your level",
        ("You carry %s. %s restores much more."):format(best.name or "low-level water", water[2]), ICON.drink)
    end
    for _, want in ipairs(profile.supplies or {}) do
      local count = needsMet(want, s) and (not want.when or text(want.when, s)) and carried(s, want) or nil
      local name, from, why = text(want.name, s), want.from or "a reagent vendor", want.hint and " " .. want.hint or ""
      if name and count and j.atVendor and count < (want.low or 2) then
        add("vendor", "do", ("Buy %s: %d left"):format(name, count), ("You are at a vendor. If this one doesn't sell it, %s does.%s"):format(from, why), want.icon)
      elseif name and count == 0 then
        add("empty", "do", "Out of " .. name, ("Buy some from %s.%s"):format(from, why), want.icon)
      end
    end
    -- For emergencies: a healing potion (instant, works in a fight), a mana potion, bandages.
    if s.level >= 10 and sup.best and (sup.unnamed or 0) == 0 then
      local firstAid
      for _, p in ipairs(j.professions or {}) do if p.name == "First Aid" then firstAid = p end end
      if not sup.best.healingpotion then
        local guide, potion = (options.professionData or {})["First Aid"], nil
        for _, row in ipairs(firstAid and guide and guide.potions or {}) do
          if firstAid.skill >= row[1] then potion = row[2] end
        end
        add("potion", "info", "No healing potion", "It heals at once, and it works in a fight. "
          .. (potion and ("Your First Aid can make %s: its trainer has the recipe."):format(potion)
            or "Learn First Aid to make them, or buy a few on the auction house."), ICON.potion)
      end
      if s.usesMana and s.level >= 15 and profile.manaPotion ~= false and not sup.best.manapotion then
        add("supply", "info", "No mana potion", "For a long fight or a bad pull. Alchemists make them: buy a few on the auction house. /coach bar puts yours on the react bar.",
          ICON.manaPotion)
      end
      if firstAid and not sup.best.bandage then
        add("supply", "info", "No bandages", "Make some from cloth with First Aid. They heal you between fights at no mana cost.", ICON.bandage)
      end
    end
    if j.emptyBagSlots and j.emptyBagSlots > 0 then
      add(j.atVendor and "vendor" or "slots", j.atVendor and "do" or "info",
        j.emptyBagSlots == 1 and "A bag slot is empty" or (j.emptyBagSlots .. " bag slots are empty"),
        "Buy bags early: your backpack fills fast. Trade vendors and the auction house sell small bags for a few silver.", ICON.bags)
    end
    if j.atVendor and j.canRepair and j.durability and j.durability < 90 then
      add("vendor", "do", ("Repair here (gear at %d%%)"):format(math.floor(j.durability)), "This vendor repairs: click the anvil button.", ICON.repair)
    end
  end

  -- Professions: which to learn, a trainer visit at the skill cap, and what to do next in each.
  for _, line in ipairs(Engine.professionLines(j.professions, s.level, options)) do
    line.icon = line.icon or ICON.trainer
    lines[#lines + 1] = line
  end

  -- The roadmap: milestones due now and the next one coming. Your class's own come first.
  local upcoming, nearest = {}, 61
  local function consider(m)
    if m.skip and m.skip[options.class] then return end
    if s.level < m.level then
      if m.level < nearest then upcoming, nearest = {}, m.level end
      if m.level == nearest then upcoming[#upcoming + 1] = m end
      return
    end
    local show = s.level - m.level <= 1
    if m.done then
      local fine, finished = pcall(m.done, s)
      show = fine and not finished and s.level - m.level <= 10
    end
    if show then add(m.done and "milestone" or "soon", m.done and "do" or "info", text(m.text, s), text(m.hint, s), m.icon or ICON.quest) end
  end
  for _, m in ipairs(profile.milestones or {}) do consider(m) end
  for _, m in ipairs(data.milestones or {}) do consider(m) end
  for _, m in ipairs(upcoming) do
    add(m.level - s.level <= 3 and "soon" or "later", "info", ("At level %d: %s"):format(m.level, text(m.text, s)), text(m.hint, s), m.icon or ICON.quest)
  end

  -- Where to be: the zone on the list, the dungeon and the next spells in its tooltip.
  local zone
  if s.level < 10 and data.startZones then
    zone = data.startZones[j.race or ""] or "your starting zone"
  end
  for _, row in ipairs(data.zones and data.zones[s.faction or ""] or {}) do
    if s.level >= row[1] and s.level <= row[2] then zone = row[3] end
  end
  local nextLevel = Engine.nextTraining(profile, s.level)
  local spells = nextLevel and profile.trainer[nextLevel]
  local where
  if zone then
    local more = { s.level < 10 and "Stay here until about level 10." or "The quests and enemies there fit your level." }
    more[#more + 1] = dungeonLine(data.dungeons and data.dungeons[s.faction or ""], s.level)
    if spells then more[#more + 1] = ("New spells at level %d: %s."):format(nextLevel, spells) end
    where = { kind = "where", text = "Quest in: " .. zone, hint = table.concat(more, "\n"), icon = ICON.map }
  elseif spells then
    add("later", "info", ("New spells at level %d"):format(nextLevel), "Your trainer will teach: " .. spells .. ".", ICON.trainer)
  end
  out.lines, out.shown = arrange(lines, where)
  return out
end
