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
  weapon = "Interface\\Icons\\INV_Sword_04", bare = "Interface\\Icons\\INV_Chest_Cloth_17",
  camp = "Interface\\Icons\\Spell_Fire_Fire", group = "Interface\\Icons\\INV_Misc_GroupLooking",
  key = "Interface\\Icons\\INV_Misc_Key_03", heal = "Interface\\Icons\\Spell_Holy_FlashHeal",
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

local OLD_FROM = 12
-- An item is made for the level five below its own number: true for 81% of the items up to level 55 (GearQuest's list, 30 December 2026).
-- Some quest rewards ask for more than that (a Mage's level 40 wand has number 40): then what it asks for counts, or the line contradicts its tooltip.
local MADE = 5
-- A weapon made for less than this part of your level does about a quarter less damage, and a quest or a vendor has a better
-- one at every level (measured in the same list; no guide gives a number). A fixed number of levels is much at 15 and little at 50.
local OLD = 0.75
local HEIRLOOM = 7

-- What you hold as your main weapon (API.worn). Who shoots all day needs a better wand or bow, not a better staff.
local function mainWeapon(profile, s)
  local slot = 16
  for key, spell in pairs(profile.spells or {}) do if spell.auto and s:known(key) then slot = 18 end end
  return s.journey and s.journey.worn and s.journey.worn[slot] or nil
end

-- Your main weapon when it is old for your level, and the level it was made for. nil: it is not, or nobody knows.
local function oldWeapon(profile, s)
  local worn = mainWeapon(profile, s)
  local weapon = worn and worn.weapon
  if not weapon or s.level < OLD_FROM or weapon.quality == HEIRLOOM or weapon.kind == "fishing pole" then return nil end
  local made = math.max(1, weapon.level - MADE, weapon.minLevel)
  if made < OLD * s.level then return weapon, made end
end

-- Your gear as a part of why an enemy is hard, for the end of a sentence about that enemy.
-- Who put the line about this weapon away does not want to hear it at every enemy either.
local function gearToo(profile, s, putAway)
  for _, item in pairs(s.journey and s.journey.worn or {}) do
    if item and item.broken then return " Some of your gear is also broken." end
  end
  local weapon = oldWeapon(profile, s)
  return weapon and not (putAway or {})["weapon " .. weapon.id] and " Your weapon is also old for your level." or ""
end

-- "Should I fight this?": the targeted enemy against your level.
-- Returns one checklist item, or nil when it is a fair fight (or unknown).
function Engine.threat(s, profile, putAway)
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
      hint = "Red: it hits very hard and you miss more. Walk away." .. gearToo(profile, s, putAway) }
  end
  if t.elite and not s.inGroup and diff >= -3 then
    return { kind = "danger", text = "Elite enemy", badge = diff > 0 and ("+" .. diff) or nil, icon = ICON.elite,
      hint = "Elites are far tougher than a normal enemy of the same level. Skip it or bring a friend." .. gearToo(profile, s, putAway) }
  end
  if diff >= 3 then
    return { text = diff .. " levels above you", badge = "+" .. diff, icon = ICON.skull,
      hint = "Orange: you will miss more and it hits harder. Go in at full health and mana, or pick something closer to your level." .. gearToo(profile, s, putAway) }
  end
  if s.level < 60 and t.grey then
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
      hint = "Your spells are on page 1. Press the small arrow beside the bar until it says 1." }
  end
  local threat = Engine.threat(s, profile, options.putAway)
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
    missing[#missing + 1] = { text = (s.manaExact == false and "Mana about %d%%" or "Mana %d%%"):format(math.floor(s.manaPct)), hint = text(profile.restHint, s) or "Drink before the next pull.",
      icon = sp and sp.icon or ICON.drink, spell = sp and sp.name or nil, keybind = sp and s.keys and s.keys[sp.name] or nil,
      badge = ("%d"):format(math.floor(s.manaPct)), use = not sp and "rest" or nil }
  end
  for _, item in ipairs(better) do missing[#missing + 1] = item end   -- last: you can pull without these
  if threat and threat.soft then missing[#missing + 1] = threat end
  return missing
end

-- The line under the ring about the first of them. It stands under the name of another spell, so it says which one it
-- is about; and nothing when the ring asks for that same spell already, with its own why.
function Engine.firstThing(item, step)
  if not item.spell or item.soft or not item.hint then return item.hint end
  if step and step.label == item.spell then return nil end
  if item.hint:find(item.spell, 1, true) then return item.hint end
  return ("First %s. %s"):format(item.spell, item.hint)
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
local function few(names) return #names <= 2 and sentence(names) or ("%s and %d more"):format(names[1], #names - 1) end

-- The two primary professions to suggest for a class.
--   picks   ns.ProfessionPicks (see Data/Professions.lua)
--   goal    "gear", "balanced", "gold" or "endgame"
--   first, second   a profession you chose yourself. Settings until 1.4: who used them keeps his choice
-- Returns { name, name }, why. A profession you chose always comes first; the
-- goal's pair fills what is left.
function Engine.professionPair(class, picks, goal, first, second)
  picks = picks or {}
  local byGoal = (picks.byClass and picks.byClass[class]) or picks.any or {}
  local suggested = byGoal[goal] or byGoal.gear or {}
  local pair, chosen = {}, 0
  for _, own in ipairs({ first, second }) do
    if type(own) == "string" and listed(picks.primary, own) and not listed(pair, own) then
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

-- The stretch of a guide your skill is in: from, to, what (nil past the last one), and who sells the recipe when no trainer teaches it.
function Engine.professionStep(guide, skill, faction)
  for _, step in ipairs(guide and guide.steps or {}) do
    if skill >= step[1] and skill < step[2] then return step[1], step[2], forSide(step[3], faction), forSide(step[4], faction) end
  end
end

-- The whole plan in words, for /coach professions.
--   mine   what you have learned (as for professionLines); who = "Affliction Warlock"
function Engine.professionReport(mine, who, options)
  local picks, guides = options.professionPicks, options.professionData or {}
  local goal, goalName = options.goal or "gear", nil
  for _, g in ipairs(picks.goals or {}) do if g[1] == goal then goalName = g[2] end end
  local pair, why = Engine.professionPair(options.class, picks, goal, options.first, options.second)
  local out = { ("Professions for your %s. Goal: %s."):format(who, goalName or "Make my own gear"),
    ("  Suggested: %s. %s"):format(table.concat(pair, " and "), why) }
  for _, name in ipairs(pair) do if guides[name] then out[#out + 1] = ("  %s: %s"):format(name, guides[name].about) end end
  out[#out + 1] = "  Another goal: type /coach and open Journey list."
  if #mine == 0 then out[#out + 1] = "  You have not learned a profession yet. Trainers are in every capital city: ask a guard." end
  local has = {}
  for _, p in ipairs(mine) do
    has[p.name] = true
    local guide = guides[p.name]
    local _, to, what, seller = Engine.professionStep(guide, p.skill, options.faction)
    out[#out + 1] = ("  %s %d%s%s%s"):format(p.name, p.skill, p.max and (" of " .. p.max) or "",
      what and (": %s %s (to %d)"):format(guide.verb, what, to) or (p.skill >= 300 and ": finished" or ""),
      seller and (". Buy the recipe from %s"):format(seller) or "")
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
--   options       professionData, professionPicks, class, faction, goal, first, second, putAway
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
        lines[#lines + 1] = { what = "learn", which = options.goal, kind = "do", text = "Learn " .. sentence(wanted),
          hint = why .. " The trainers are in every capital city: ask a guard." }
      end
    end
    local missing = {}
    for _, name in ipairs(picks.secondary or {}) do if not have[name] then missing[#missing + 1] = name end end
    if #missing > 0 then
      lines[#lines + 1] = { what = "free", kind = "info", text = "Also learn " .. sentence(missing),
        hint = "They use no profession slot. First Aid makes bandages and healing potions, Cooking gives " .. ((level or 1) < 60 and "food with bonus XP" or "food") .. " and campfires." }
    end
  end

  -- At the cap: a trainer visit. Then what to do next, main professions first.
  local nextLines = 0
  local function consider(p)
    local guide = guides[p.name]
    if p.max and p.max < 300 and p.skill >= p.max - 5 then
      local tier
      for _, t in ipairs(guide and guide.tiers or {}) do if t.cap == p.max then tier = t end end
      lines[#lines + 1] = { what = "cap", which = p.name .. " " .. p.max, kind = "do", text = ("%s %d of %d: train the next rank"):format(p.name, p.skill, p.max), icon = p.icon,
        hint = tier and ("%s. You need %s."):format(forSide(tier.how, options.faction), tier.needs) or ("A %s trainer teaches it."):format(p.name) }
    elseif guide and nextLines < 2 then
      local from, to, what, seller = Engine.professionStep(guide, p.skill, options.faction)
      if what then
        if not (options.putAway or {})["step " .. p.name] then nextLines = nextLines + 1 end   -- the next profession takes its place
        lines[#lines + 1] = { what = "step", which = p.name, kind = "info", text = ("%s %d: %s %s"):format(p.name, p.skill, guide.verb, what), icon = p.icon,
          hint = (seller and ("No trainer teaches it: buy the recipe from %s. "):format(seller) or "")
            .. ("From skill %d to %d. Recipes, materials and maps: the Forever guide on wow-professions.com."):format(from, to) }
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

-- By number: in another language the English words are never found. The bonus XP of food is a buff of its own.
local BUFF = { fed = { 19705, 1243969 }, rested = { 429959 }, camp = { 1229741 } }

-- Is a buff on whose name holds these words, or the client's own name of one of these spells? Names differ a little
-- between ranks and foods. nil when buffs can't be read, or a name is not loaded yet: it may be on.
local function buffWith(s, words, ids)
  if not s.buffs then return nil end
  local names, unknown = { words }, false
  for _, id in ipairs(ids or {}) do
    local name = ns.API.spellName(id)
    if name then names[#names + 1] = name else unknown = true end
  end
  for on in pairs(s.buffs) do
    for _, name in ipairs(names) do if on:find(name, 1, true) then return true end end
  end
  if unknown then return nil end
  return false
end

-- The order of the lines, by what they are about: first what is quick and helps
-- most, last what can wait for the whole game. The list shows few lines, so the
-- old order of the code hid "Quest in" behind "Also learn First Aid".
local ORDER = {}
for i, what in ipairs({
  "vendor", "talents", "legacy", "gear", "bags", "empty", "train", "order", "ranks", "hearth", "rank", "weapon", "bare", "macro", "tip", "noxp", "markers", "milestone", "flight", "cap", "bed", "tent", "food", "learn",
  "soon", "cast", "camp", "slots", "potion", "rest", "step", "rested", "supply", "later", "free",
}) do ORDER[what] = i end

-- What needs you every time it is true again: these lines cannot be put away.
local STAYS = { talents = true, train = true, gear = true, bags = true, vendor = true }
-- Three levels before a milestone its line only moves up: under another name it would come back to who put it away.
local SAME = { soon = "later" }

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

-- The dungeons for your level: the ones that start last of those you are high enough
-- for (the first that fits is one you outgrew), then up to three before them, and every row that fits.
-- From 58 on they are one step: Upper Blackrock Spire, open a level later, would push the other three aside.
local function step(row) return math.min(row[1], 58) end
local function dungeonsFor(rows, level)
  local fits, best, others = {}, {}, {}
  for _, row in ipairs(rows or {}) do if level >= row[1] and level <= row[2] then fits[#fits + 1] = row end end
  table.sort(fits, function(a, b) if step(a) ~= step(b) then return step(a) > step(b) end return a[3] < b[3] end)
  for _, row in ipairs(fits) do
    local list = step(row) == step(fits[1]) and best or others
    if #others < 3 then list[#list + 1] = row[3] end
  end
  return best, others, fits
end
local function dungeonLine(rows, level, faction)
  local best, others, fits = dungeonsFor(rows, level)
  if #fits == 0 then return nil end
  local out = ("With a group: %s.%s"):format(sentence(best, "or"), #others > 0 and ("\nAlso in range: %s."):format(sentence(others)) or "")
  for _, row in ipairs(fits) do
    local first = step(row) == step(fits[1]) and row[4] and row[4][faction]
    if first then out = ("%s\n%s: %s."):format(out, row[3]:gsub(" %(.*", ""), first) end
  end
  return out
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
    local covered = buffWith(s, c.twin, { c.twinId }) ~= false or (c.from == options.class and not oneTwin)
    if (skill[c.profession] or 0) >= 20 and not covered and (not c.only or c.only[options.class]) then return c end
  end
end

-- The journey list in parts, one for each subject. Each adds its own lines: add(what, kind, text, hint, icon, which),
-- the icon a texture path or { spell = key } for that spell's own icon. `j` is s.journey, or empty.
-- `which` tells lines of one kind apart when the player puts one away. It is saved, so no counts that change.

local function pointLines(add, s, j, options)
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
    local line = add("legacy", "do", (legacy.free == 1 and "Legacy point: " or legacy.free .. " Legacy points: ") .. legacy.next.name,
      legacy.next.why .. " Press Y to take it. More: /coach legacy.", legacy.next.icon or options.legacyData.icon, legacy.next.id)
    line.run, line.does = "legacy", "Show me why"
  end
end

-- Of your spells, the ranks above yours that the trainer sells at your level: their names, and the first and last level they came at.
local function newRanks(profile, s)
  local names, first, last = {}, nil, nil
  for key, meta in pairs(profile.spells) do
    local sp, mine, due = s.spells[key], nil, false
    for i, id in ipairs(sp and meta.rankLevels and meta.ids or {}) do
      local level = mine and meta.rankLevels[i - 1] or 0
      if level > 0 and level <= s.level then due, first, last = true, math.min(first or level, level), math.max(last or level, level) end
      if id == sp.id then mine = i end
    end
    if due then names[#names + 1] = sp.name end
  end
  table.sort(names)
  return names, first, last
end

local function trainerLines(add, profile, s, j, options)
  if s.bookReady then
    local ranks, first, last = newRanks(profile, s)
    local untrained = {}
    for key, meta in pairs(profile.spells) do
      if meta.learn and s.level >= meta.learn and not s:known(key) then untrained[#untrained + 1] = key end
    end
    if #untrained > 0 then
      table.sort(untrained)
      add("train", "do", "Not trained: " .. few(untrained),
        "Your class trainer can teach you now: " .. sentence(untrained) .. "." .. (#ranks > 0 and " Also new ranks: " .. few(ranks) .. "." or ""), { spell = untrained[1] })
    elseif #ranks > 0 then
      -- Some class has a new rank at nearly every even level: for the first two it is no reason to walk back to town.
      add("ranks", first <= s.level - 2 and "do" or "info", "New ranks to train: " .. few(ranks), "Your class trainer sells them: a higher rank does more.", ICON.trainer, tostring(last))
    end
  end

  -- One old rank and one macro at a time: each is put away by itself, and a visit to the trainer can bring five.
  local putAway = options.putAway or {}
  if j.noHearth then
    local line = add("hearth", "do", "Your Hearthstone is on no bar", "It brings you home. Put it on a free button.", "Interface\\Icons\\INV_Misc_Rune_01")
    line.run, line.does = "bar", "Put it on a bar"
  end
  for i, name in ipairs(j.oldRanks or {}) do
    local rest = {}
    for k = i + 1, #j.oldRanks do if not putAway["rank " .. j.oldRanks[k]] then rest[#rest + 1] = j.oldRanks[k] end end
    add("rank", "do", ("Your %s button casts an old rank"):format(name), ("Drag %s from your spellbook onto your bar: the new rank does more.%s"):format(name,
      #rest > 0 and (" After that: %s."):format(sentence(rest)) or ""), ICON.trainer, name)
    if not putAway["rank " .. name] then break end
  end
  for _, m in ipairs(j.macros or {}) do
    local line = add("macro", "do", "New key: " .. m.name, ("%s %s /coach bar puts it on a free button. None free? Type /coach macros and drag it from /macro."):format(m.about, m.why), ICON.key, m.name)
    line.run, line.does = "bar", "Put it on a bar"
    if not putAway["macro " .. m.name] then break end
  end

  -- Two options of the game that work on every button. The key and the switch are read, because a line that
  -- names the wrong key, or asks for what is on already, is worse than none.
  local heals, taunts = false, false
  for key, meta in pairs(profile.spells) do
    if s:known(key) then heals, taunts = heals or meta.heal == true, taunts or meta.taunt == true end
  end
  local held, helper = j.mouseoverKey, s.inGroup and (s.role == "heal" and heals or s.role == "tank" and taunts)
  if heals and j.selfCast ~= nil then
    add("cast", "info", j.selfCast and ("Hold %s and press a heal: it goes to you"):format(j.selfCast) or "Pick a key that sends a heal to you",
      (j.selfCast and "" or "In Esc > Options > Combat > Self Cast. Hold that key and press a heal: it goes to you. ")
        .. "Your enemy stays targeted. It works for every spell that helps, on every button.", ICON.heal, "self")
  end
  if helper and j.mouseoverCast == false and held ~= nil then
    local tank = s.role == "tank"
    add("cast", "info", tank and "Point at an enemy to pull it to you" or "Point at a friend's frame to heal him",
      ("Turn on Mouseover Cast in Esc > Options > Combat. Then %s at %s and press %s: your target stays the same.%s"):format(
        held and ("hold %s, point"):format(held) or "point", tank and "the enemy" or "your friend", tank and "the spell that makes it attack you" or "the heal",
        held and "" or " Every spell then goes to who is under your mouse."), ICON.heal, "mouseover")
  end

  for _, entry in ipairs(profile.checklist) do
    if entry.tip then
      local item = evaluate(entry, s)
      if item then add("tip", "do", item.text, item.hint, item.icon, item.text) end
    end
  end
end

-- XP: food, rested XP, the sleeping bag and the camp. Returns what the XP bar shows.
local function xpLines(add, s, j, options)
  if s.level >= 5 and s.level < 60 and buffWith(s, "Well Fed", BUFF.fed) == false then
    add("food", "do", "No food buff", "Eat cooked food (it says Nutritious) for 10 seconds: 5% more XP from kills for 15 minutes.", ICON.food)
  end

  local xp = j.xp
  local tent = j.hasItem and j.hasItem("Camp Tent")
  local bar, tentNow = nil, false
  if xp and xp.max and xp.max > 0 and s.level < 60 then
    bar = { pct = (xp.cur or 0) / xp.max * 100, resting = xp.resting == true }
    local rested = xp.rested or 0
    bar.restedPct = rested / xp.max * 100
    tentNow = tent and not xp.resting and bar.restedPct < 5
    if xp.resting then
      add("rest", "info", "In a rest area", "Log out here: rested XP builds while you are away, and doubles XP from kills.", ICON.rest)
    elseif rested <= 0 and tent then
      add("tent", "do", "No rested XP", "Pitch your Camp Tent at a campfire (once an hour), or log out in an inn or city.", ICON.rest)
    elseif rested <= 0 then
      add("rested", "info", "No rested XP", "Log out in an inn or city: rested XP doubles XP from kills. A Camp Tent (Leatherworking 20) tops it up on the road.", ICON.rest)
    elseif tentNow then
      add("rested", "info", ("Rested XP low (%d%% of a level)"):format(math.floor(bar.restedPct)),
        "Your Camp Tent tops it up to 5% at a campfire, once an hour.", ICON.rest)
    end
  end

  -- Forever calls the sleeping bag's buff "Well-Rested"
  if j.hasItem and j.hasItem("Cozy Sleeping Bag") and buffWith(s, "Well-Rested", BUFF.rested) == false and s.level < 60 then
    add("bed", "do", "Sleeping bag buff missing", "Lie on your Cozy Sleeping Bag for 3 minutes: 3% more XP for two hours.", ICON.sleep)
  end

  -- You add one camp item an hour, so with a tent to pitch no other is named.
  local camp = not tentNow and not (xp and xp.resting) and buffWith(s, "Camp Benefits", BUFF.camp) == false
    and campItem(s, j.professions, options)
  if camp then
    add("camp", "info", ("Camp: %s for an hour"):format(camp.gives),
      ("Make a Basic Campfire Kit with Cooking and the %s with %s. Place both and type /sit: you have it after a minute."):format(camp.item, camp.profession),
      ICON.camp, camp.item)
  end
  return bar
end

local BARE_FROM = 12
local SLOTS = { { 1, "head" }, { 3, "shoulders" }, { 5, "chest", true }, { 6, "waist", true }, { 7, "legs", true }, { 8, "feet", true }, { 9, "wrists", true },
  { 10, "hands", true }, { 15, "back", true }, { 16, "main hand" }, { 17, "off hand" }, { 18, "ranged weapon" } }   -- true: a piece exists for everybody at BARE_FROM

-- The best of the same kind in your bags: another kind can take a hand or a skill you do not have.
local function carriedWeapon(weapon, s, j)
  local best
  for _, w in ipairs(j.supplies and j.supplies.weapons or {}) do
    if w.sub == weapon.sub and w.minLevel <= s.level and w.level >= (best and best.level + 1 or weapon.level + 5) and not (j.refused and j.refused(w.link)) then best = w end
  end
  return best
end

local function weaponHint(weapon, made, s, j, data)
  local carried = carriedWeapon(weapon, s, j)
  if carried then return ("You carry a better one: %s. In your bags, right-click it to put it on, but close any shop first: there a right-click sells it."):format(carried.name) end
  local list = j.gearQuest and "Type /gq log: GearQuest lists the best ones for you."
  if weapon.kind == "wand" then
    local where = list or "An enchanter makes them; look in the auction house too."
    for _, row in ipairs(data.wands or {}) do
      if row[1] <= s.level and row[1] > made and row[1] >= OLD * s.level then where = row[2] end
    end
    return "It is your free damage. " .. where
  end
  if list then return "A new one helps more than any other item. " .. list end
  local dungeon = dungeonsFor(data.dungeons and data.dungeons[s.faction or ""], s.level)[1]
  return "A new one helps more than any other item: from a quest, a weapon vendor in a city, "
    .. (dungeon and ("the auction house, or the dungeon %s."):format(dungeon:gsub("[,(].*", ""):gsub("%s+$", "")) or "or the auction house.")
end

local WORD = { wand = "Wand", bow = "Bow", gun = "Gun", crossbow = "Crossbow" }

-- One line about gear at most: what helps soonest.
local function gearLines(add, profile, s, j, options)
  local worn, broken, bare = j.worn or {}, {}, {}
  for _, slot in ipairs(SLOTS) do
    local item = worn[slot[1]]
    if item and item.broken then broken[#broken + 1] = slot[2] end
    if item == false and slot[3] then bare[#bare + 1] = slot[2] end
  end
  local mine = mainWeapon(profile, s)
  if j.canRepair and (#broken > 0 or j.durability and j.durability < 90) then
    add("vendor", "do", "Repair here" .. (j.durability and (" (gear at %d%%)"):format(math.floor(j.durability)) or ""), "This vendor repairs: click the anvil button.", ICON.repair)
  elseif mine and mine.broken then
    add("gear", "do", "Your weapon is broken", "It does not help you until you repair it, at any vendor with an anvil icon.", ICON.repair)
  elseif #broken > 0 then
    add("gear", "do", "Broken: " .. few(broken), ("Repair at any vendor with an anvil icon. Until then it does not help you: %s."):format(sentence(broken)), ICON.repair)
  elseif j.durability and j.durability < 25 then
    add("gear", "do", ("Gear at %d%% durability"):format(math.floor(j.durability)), "Repair at any vendor with an anvil icon before it breaks.", ICON.repair)
  else
    local weapon, made = oldWeapon(profile, s)
    if weapon then
      add("weapon", "do", ("%s made for level %d: you are %d"):format(WORD[weapon.kind] or "Weapon", made, s.level), weaponHint(weapon, made, s, j, options.data or {}),
        ICON.weapon, tostring(weapon.id))
      if not (options.putAway or {})["weapon " .. weapon.id] then return end
    end
    if #bare > 0 and s.level >= BARE_FROM then
      add("bare", "do", "Nothing on: " .. few(bare), ("Any piece helps, and vendors sell plain ones. Empty: %s."):format(sentence(bare)), ICON.bare)
    end
  end
end

local function hasJunk(j) return j.atVendor and (j.junk or 0) > 0 end
local function bagLines(add, j)
  if not hasJunk(j) and j.freeSlots and j.freeSlots <= 2 then
    add("bags", "do", j.freeSlots == 0 and "Bags full" or ("Bags nearly full (%d free)"):format(j.freeSlots), "Sell grey items at a vendor. The bank keeps what you gather.", ICON.bags)
  end
end

-- No count: whether the game counts items or stacks, nobody confirmed.
local function junkLine(add, j)
  if not hasJunk(j) then return end
  add("vendor", "do", "Sell your grey items", ("Click the button \"%s\" at the bottom of the shop: point at it to read its name. Grey items are only good for their money."):format(ns.API.word("sellJunk")), ICON.bags)
end

-- Food and water: shout at a vendor, stay quiet elsewhere unless you are out.
local function foodLines(add, profile, s, j, options)
  local sup, data = j.supplies, options.data or {}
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
      if count == 0 then add("empty", "do", "Out of " .. what, ("Cast %s: it makes them for free."):format(sp.name), sp.icon or icon, what).spell = sp.name end
      return
    end
    local buy = suggestion and (" For your level: " .. suggestion .. ".") or ""
    if j.atVendor and count < low then
      add("vendor", "do", ("Buy %s: %d left"):format(what, count), "You are at a vendor. If this one doesn't sell it, an innkeeper does." .. buy, icon)
    elseif count == 0 then
      add("empty", "do", "Out of " .. what, "Buy some at the next innkeeper or general goods vendor." .. buy, icon, what)
    end
  end
  local water, bread = forLevel(data.drinks), forLevel(data.foods)
  local conjure = profile.conjure or {}
  if s.usesMana then stock(sup.drink, "water", ICON.drink, 5, water and water[2], conjure.drink) end
  stock(sup.food, "food", ICON.food, 5, bread and (bread[2] .. " fills you up" .. (s.level < 60 and "; cooked food also gives the XP buff" or "")), conjure.food)
  -- carrying water far below your level: say what would be better
  local best = sup.best and sup.best.drink
  if s.usesMana and best and water and sup.drink > 0 and best.level < water[1] and water[1] - best.level >= 10 then
    add(j.atVendor and "vendor" or "supply", j.atVendor and "do" or "info", "Better water exists for your level",
      ("You carry %s. %s restores much more."):format(best.name or "low-level water", water[2]), ICON.drink, water[2])
  end
end

-- What your class needs from a shop (profile.supplies).
local function reagentLines(add, profile, s, j)
  for _, want in ipairs(profile.supplies or {}) do
    local count = needsMet(want, s) and (not want.when or text(want.when, s)) and carried(s, want) or nil
    local name, from, why = text(want.name, s), want.from or "a reagent vendor", want.hint and " " .. want.hint or ""
    if name and count and j.atVendor and count < (want.low or 2) then
      add("vendor", "do", ("Buy %s: %d left"):format(name, count), ("You are at a vendor. If this one doesn't sell it, %s does.%s"):format(from, why), want.icon)
    elseif name and count == 0 then
      add("empty", "do", "Out of " .. name, ("Buy some from %s.%s"):format(from, why), want.icon, name)
    end
  end
end

local function emergencyLines(add, profile, s, j, options)
  local sup = j.supplies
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
        ICON.manaPotion, "mana potion")
    end
    if firstAid and not sup.best.bandage then
      add("supply", "info", "No bandages", "Make some from cloth with First Aid. They heal you between fights at no mana cost.", ICON.bandage, "bandage")
    end
  end
end

local BAG_QUEST_UNTIL = 10
local function bagSlotLines(add, s, j, data)
  if j.emptyBagSlots and j.emptyBagSlots > 0 then
    -- all four empty: with one bag on you the quest may be done, and the game is not asked which quests are
    local quest = j.emptyBagSlots == 4 and s.level <= BAG_QUEST_UNTIL and data.bagQuests and data.bagQuests[j.race]
    add(j.atVendor and "vendor" or "slots", j.atVendor and "do" or "info",
      j.emptyBagSlots == 1 and "A bag slot is empty" or (j.emptyBagSlots .. " bag slots are empty"),
      quest and ("The quest %s in %s gives you a free bag."):format(quest, data.startZones[j.race])
        or "Your backpack fills fast. The auction house sells small bags for less than a vendor.", ICON.bags)
  end
end

-- What stands in the way of what the list says to do.
local MARKERS_UNTIL, FAR_ABOVE = 20, 13
local function settingLines(add, s, j)
  if j.questMarkers == false and s.level <= MARKERS_UNTIL then
    local word = ns.API.word
    add("markers", "info", "Quest markers are off", ("Your map can show where your quests are: Esc > %s > %s, %s."):format(word("options"), word("preset"), word("questMarkers")), ICON.map)
  end
  if j.healsFirst and not s.inGroup and s.place == "none" then
    local line = add("order", "do", "You play alone: put your attacks first", "Your heals stand on your first keys now, and alone you attack far more than you heal. One click turns the order of your main bar round; nothing leaves it. In a group you turn it back: /coach, page Action bars.", ICON.key)
    line.run, line.does = "bar attacks", "Attacks first"
  end
  if j.flightPoint and s.level >= 6 then
    add("flight", "info", "New flight point: " .. j.flightPoint, "Talk to the flight master there once. From then on you can fly to this place. It is on your map (M).", ICON.map, j.flightPoint)
  end
  -- Blizzard's hotfix of 14 November 2026, softer than the one of the day before: nobody gets XP from an enemy more than 12 levels below somebody in the group.
  if s.place == "party" and s.level < 60 and s.group and (s.group.top or 0) - s.level >= FAR_ABOVE then
    add("noxp", "info", "Enemies here can give no XP", "Somebody in your group is far above them. Your quests still count.", ICON.grey)
  end
end

-- Most milestones are a spell of yours ("Counterspell", "Fingers of Frost (talent)"): its own picture says more than a letter.
local function milestoneIcon(m, s)
  local name = (text(m.text, s) or ""):gsub("%s*%(.-%)$", "")
  return m.icon or Engine.iconOf(s, name) or text(m.text, s):find("talent", 1, true) and ICON.talent or ICON.quest
end

-- Done before its level came: whoever has been in a dungeon at 12 needs no "your first group" at 13.
local function already(m, s)
  if not m.done then return false end
  local fine, done = pcall(m.done, s)
  return fine and done == true
end

-- The roadmap: milestones due now and the next one coming. Your class's own come first.
local function milestoneLines(add, profile, s, options)
  local upcoming, nearest = {}, 61
  -- A text that is a function changes with what you know, so there the level has to do. "Before" is another line:
  -- who puts away what comes at level 40 did not say that he does not want to hear it at 40.
  local function which(m) return m.level .. (type(m.text) == "string" and " " .. m.text or "") end
  local function consider(m)
    if m.skip and m.skip[options.class] then return end
    if s.level < m.level then
      if already(m, s) then return end
      if m.level < nearest then upcoming, nearest = {}, m.level end
      if m.level == nearest then upcoming[#upcoming + 1] = m end
      return
    end
    local show, finished = s.level - m.level <= 1, nil
    if m.done then finished = select(2, pcall(m.done, s)) end   -- after an error that is its message, which counts as done: no line
    if finished ~= nil then show = not finished and s.level - m.level <= 10 end
    local gold = s.journey and s.journey.gold
    local cost = m.cost
    if type(cost) == "function" then cost = cost(s) end
    local short = cost and gold and gold < cost
    if show then add(m.done and "milestone" or "soon", m.done and not short and "do" or "info", text(m.text, s) .. (short and (": you have %d gold"):format(gold) or ""), text(m.hint, s), milestoneIcon(m, s), which(m)) end
  end
  for _, m in ipairs(profile.milestones or {}) do consider(m) end
  for _, m in ipairs((options.data or {}).milestones or {}) do consider(m) end
  for _, m in ipairs(upcoming) do
    local line = add(m.level - s.level <= 3 and "soon" or "later", "info", ("At level %d: %s"):format(m.level, text(m.text, s)), text(m.hint, s), milestoneIcon(m, s), "before " .. which(m))
    line.level, line.short = m.level, text(m.text, s)
  end
end

-- What comes at the next levels, nearest first, at most n: { level, text, hint, icon }.
function Engine.road(profile, s, options, n)
  local out = {}
  for _, list in ipairs({ profile.milestones or {}, (options.data or {}).milestones or {} }) do
    for _, m in ipairs(list) do
      if m.level > s.level and not (m.skip and m.skip[options.class]) and not already(m, s) then
        out[#out + 1] = { level = m.level, text = text(m.text, s), hint = text(m.hint, s), icon = milestoneIcon(m, s), order = m.level * 100 + #out }
      end
    end
  end
  table.sort(out, function(a, b) return a.order < b.order end)
  while #out > n do out[#out] = nil end
  return out
end

-- What matters most at your level, and why (data.focus).
local function focus(rows, s, class, putAway)
  for _, row in ipairs(rows or {}) do
    if s.level >= row[1] and s.level <= row[2] and not (row.skip and row.skip[class]) and (not row.when or row.when(s, putAway)) then return row[3] end
  end
end

-- At 60: what is left to do, the first one first (data.at60). The coach cannot see most of it done, so the
-- player puts a line away and the next one takes its place.
local function topLines(s, j, data, class)
  local out = {}
  local dungeons = dungeonLine(data.dungeons and data.dungeons[s.faction or ""], s.level, s.faction)
  for _, goal in ipairs(data.at60 or {}) do
    local done = goal.item and j.hasItem and j.hasItem(goal.item) or goal.done and goal.done(s) or goal.skip and goal.skip[class]
    if not done then
      local how = text(goal.hint, s)
      out[#out + 1] = { kind = "where", key = "at 60 " .. goal.id, text = "At 60: " .. goal.text, why = goal.why, icon = ICON.map,
        hint = (how and how .. "\n" or "") .. "Done, or not for you? Put this away and you see the next thing.\n" .. (dungeons and dungeons .. "\n" or "") .. text(data.week, s) }
    end
  end
  return out
end

-- Where to be: the zone on the list, the dungeon and the next spells in its tooltip.
local function whereLine(add, profile, s, j, options)
  local data, race = options.data or {}, j.race or ""
  local zone
  local stay = data.startUntil and data.startUntil[race] or 9
  if s.level <= stay and data.startZones then
    zone = data.startZones[race] or "your starting zone"
  elseif s.level < 18 and data.nextZones then
    zone = data.nextZones[race] or data.nextZones[s.faction or ""]
  end
  for _, row in ipairs(data.zones and data.zones[s.faction or ""] or {}) do
    if s.level >= row[1] and s.level <= row[2] then zone = row[3] end
  end
  local nextLevel = Engine.nextTraining(profile, s.level)
  local spells = nextLevel and profile.trainer[nextLevel]
  if zone then
    local more = {}
    more[1] = s.level <= stay and ("Stay here until about level %d."):format(stay + 1)
      or "Move on when most quests in your log are green or grey: they give little XP."
    more[#more + 1] = dungeonLine(data.dungeons and data.dungeons[s.faction or ""], s.level, s.faction)
    if spells then more[#more + 1] = ("New spells at level %d: %s."):format(nextLevel, spells) end
    return { kind = "where", key = "where " .. zone, text = "Quest in: " .. zone, why = focus(data.focus, s, options.class, options.putAway or {}), hint = table.concat(more, "\n"), icon = ICON.map }
  elseif spells then
    add("later", "info", ("New spells at level %d"):format(nextLevel), "Your trainer will teach: " .. spells .. ".", ICON.trainer, "spells " .. nextLevel)
  end
end

-- What you do in a group, for the list and for the page "How you fight": { job, name, why, lines }.
function Engine.groupCard(profile, s, jobs)
  local job, lines, stops = Engine.job(profile, s), {}, false
  for _, key in ipairs(profile.interrupts) do stops = stops or s:known(key) end
  local closeUp = text(profile.closeUp, s)
  for _, row in ipairs(jobs[job]) do if (stops or not row.stops) and (closeUp or not row.closeUp) then lines[#lines + 1] = row[1] end end
  local own = text(profile.group, s)
  if own then lines[#lines + 1] = "Your class: " .. own end
  if job == "heal" and profile.bars and profile.bars.group then lines[#lines + 1] = "Your keys: to have your healing on the first ones, open /coach, page Action bars." end
  for _, row in ipairs(jobs.all) do lines[#lines + 1] = row[1] end
  return { job = job, name = jobs[job].name, why = jobs[job].why, lines = lines }
end

-- In a dungeon with others it is not the zone that matters. Outside one only when the group gave you a role: two
-- friends on a quest have none. After five dungeons in that role you know it.
local LEARNED = 5
local function jobLine(profile, s, j, data)
  local small = s.group and s.group.whole ~= nil   -- nil: a raid, or nobody could be read yet
  if not data.jobs or not s.inGroup or not (s.place == "party" or s.place == "none" and small and s.givenRole) then return nil end
  local card = Engine.groupCard(profile, s, data.jobs)
  if ((j.dungeons or {})[card.job] or 0) > LEARNED then return nil end
  return { kind = "where", key = "job " .. card.job, text = "Your job: " .. card.name, why = card.why, hint = table.concat(card.lines, "\n"), icon = ICON.group }
end

-- s.journey = { xp = { cur, max, rested, resting }, talentPoints, durability (lowest %), worn (API.worn), refused(link), gearQuest,
--   freeSlots, gold, home (where the Hearthstone brings you), junk (grey items the open shop takes), flightPoint (one you do not have here), hasItem(name), race, riding (you can ride), twoSets (you have a second set of talents),
--   dungeons = { damage = n, tank = n, heal = n } (visits in that role) }. Every field may be nil when the game won't say.
-- options.putAway = { [key of a line] = true }: what the player does not want to see any more.
-- Returns { xp = { pct, restedPct, resting }, shown = n, lines = { { kind, text, hint, icon, why, key } }, away = { key } }:
-- the first n lines matter most (UI/Journey.lua decides what it shows). goals: what comes after `where`, as lines of the same form; aside: the lines behind `away`.
-- A line may also have level and short (it is something that comes at a level), spell (a cast does it), run and does (a /coach command does it, and the words for its button). A line without a key cannot be put away; `away` are those that would show now.
-- kind: "where" (always the first: where to be, at 60 what to do, in a dungeon your job; its `why` says what matters most now), "do" (worth acting on now), "info" (good to know).
function Engine.journey(profile, s, options)
  options = options or {}
  local j, lines = s.journey or {}, {}
  local function add(what, kind, line, hint, icon, which)
    local new = { what = what, which = which, kind = kind, text = line, hint = hint, icon = icon }
    lines[#lines + 1] = new
    return new
  end
  pointLines(add, s, j, options)
  trainerLines(add, profile, s, j, options)
  local xp = xpLines(add, s, j, options)
  gearLines(add, profile, s, j, options)
  bagLines(add, j)
  if j.supplies and s.level >= 5 then
    foodLines(add, profile, s, j, options)
    reagentLines(add, profile, s, j)
    emergencyLines(add, profile, s, j, options)
  end
  junkLine(add, j)   -- after what to buy: water matters more
  bagSlotLines(add, s, j, options.data or {})
  settingLines(add, s, j)
  for _, line in ipairs(Engine.professionLines(j.professions, s.level, options)) do
    line.icon = line.icon or ICON.trainer
    lines[#lines + 1] = line
  end
  milestoneLines(add, profile, s, options)
  local first = s.level >= 60 and topLines(s, j, options.data or {}, options.class) or { whereLine(add, profile, s, j, options) }
  local job = jobLine(profile, s, j, options.data or {})
  if job then table.insert(first, 1, job) end
  local where, away, aside, left, goals = nil, {}, {}, {}, {}
  local function put(line) away[#away + 1] = line.key; aside[#aside + 1] = line end
  local putAway = options.putAway or {}
  for _, line in ipairs(first) do
    if putAway[line.key] then put(line)
    elseif not where then where = line
    else goals[#goals + 1] = line end
  end
  for _, line in ipairs(lines) do
    if not STAYS[line.what] then line.key = (SAME[line.what] or line.what) .. (line.which and " " .. line.which or "") end
    if line.key and putAway[line.key] then put(line) else left[#left + 1] = line end
  end
  local shown
  lines, shown = arrange(left, where)
  return { xp = xp, lines = lines, shown = shown, away = away, aside = aside, goals = goals }
end
