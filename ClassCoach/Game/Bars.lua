-- The three coach bars: laying them out, reset and undo; and the watch on the game's own bars.
local _, ns = ...
local C, API, Engine, say, log = ns.C, ns.API, ns.Engine, ns.say, ns.API.log
-- Which bar each group of spells is on, by the number of the game's menu, and why: the settings page shows it.
C.PLACES = {
  fight = { bar = 1, title = "Fight", holds = "the fight", why = "What you press all the time, so it has the keys your fingers rest on." },
  react = { bar = 2, title = "React", holds = "emergencies",
    why = "What stops a cast, protects you, gets you away or heals you. Right above the fight, so Shift with the same number can reach it." },
  prep = { bar = 3, title = "Prepare", holds = "buffs", why = "Buffs, pets and stances. You use them before a fight, so they need no good key." },
  bag = { bar = 4, title = "Travel", holds = "travel and supplies",
    why = "Food, your hearthstone, travel: click them when you have time. You can do without this bar: then they stand behind the buffs." },
}
local PLACES = C.PLACES
-- Action Bar 4 was the player's own first and is often full. What finds no room there goes to a bar that is only
-- used when the player has it on, and else beside the buffs: a reset once left the Hearthstone on no bar at all.
local SPARE = 5

-- The order you chose for your main bar: "group" for the heals first. Kept for each talent set.
local function chosenOrder() return (ClassCoachCharDB.barOrder or {})[API.talentSet()] end

-- What the coach would put on your bars right now. making: a macro that is not there yet counts too,
-- as long as there is room for one: `place` makes it. Second answer: there was no room for them all.
function C.barPlan(s, making)
  local supplies = s.journey and s.journey.supplies
  local offered, room, full, given = {}, making and API.macroRoom() or 0, false, {}
  for _, m in ipairs(Engine.macros(C.profile, s)) do offered[m.name] = true end
  local _, fourth = API.barTrouble(PLACES.bag.bar)
  local plan = Engine.bars(C.profile, s, {
    bag = fourth,
    macro = function(name)
      if not offered[name] then return false end
      if API.macroExists(name) then return true end
      if given[name] == nil then   -- the bar of each form asks for it
        full = full or making and room < 1
        room = room - 1
        given[name] = room >= 0
      end
      return given[name]
    end,
    book = function(name) local entry = C.book and C.book[name]; return entry and entry.ids[#entry.ids] or nil end,
    item = function(kind) return supplies and supplies.best[kind] end,
  }, ClassCoachDB.barFixed, chosenOrder())
  return plan, full
end
local GO_THERE = "The game did not take everything for a bar you do not see now. Change to that stance or form and do this again."
local FULL = "Your list of macros is full, so you get the plain spell where a CC macro would be. Delete one in /macro and do this again."

local function sameAction(a, b)
  return a ~= nil and b ~= nil and ((a.spell ~= nil and a.spell == b.spell) or (a.macro ~= nil and a.macro == b.macro) or (a.item ~= nil and a.item == b.item))
end

-- The spells of which a button you see casts an old rank, while the rank you know now is on no button.
-- Two Forever sites say that a class with mana has to drag a new rank to its bar; the game does it for
-- the others, and there a line would be about a rank that a talent changed. A rank 1 that a CC macro casts too is low on purpose.
function C.oldRanks()
  local on, cheap, names = API.spellsOnBars(), {}, {}
  if not (C.lastState and C.usesMana) then return names end
  for _, m in ipairs(Engine.macros(C.profile, C.lastState)) do
    for name, how in pairs(Engine.macroCasts(m.body)) do if how == 1 then cheap[name] = true end end
  end
  for key, sp in pairs(C.spells or {}) do
    local ids = (C.profile.spells[key] or {}).ids or {}   -- just after another spec was chosen the spells are still those of the last
    local best
    for i, id in ipairs(ids) do if id == sp.id then best = i end end
    if best and not on[sp.id] then
      for i = cheap[sp.name] and 2 or 1, best - 1 do if on[ids[i]] then names[#names + 1] = sp.name break end end
    end
  end
  table.sort(names)
  return names
end

-- You carry a Hearthstone and no button holds it. Only said to who lets the coach lay out bars: others may use it from the bags on purpose.
function C.noHearth()
  local best = C.suppliesCache and C.suppliesCache.best
  local hearth = best and best.hearth
  return hearth ~= nil and ClassCoachCharDB.barBackup ~= nil and not API.namesOn()["item:" .. hearth.id] and not API.namesOn((API.mainBar()))["item:" .. hearth.id]
end

-- Your own buttons, for /coach bar undo: ClassCoachCharDB.barBackup[talent set, 1 or 2] = {
--   slots  = { [slot] = what was there before the coach, or false for an empty button },
--   placed = { [slot] = what the coach left there, or false } }
-- Kept per button until you undo. A reset over an earlier reset would otherwise remember the
-- coach's own layout as yours, and the only copy of your buttons was gone.
-- Per talent set, because nobody could say yet whether Forever gives each set its own buttons. If it
-- does, an undo in the other set would write the wrong bars; if not, this does no harm.
local function memory(set)
  local all = ClassCoachCharDB.barBackup
  -- One of 0.25, from before there were sets. It gets its set here and not when the addon loads:
  -- then the game may not tell yet which set is on, and an undo in set 1 would write the bars of set 2.
  if type(all) == "table" and all.slots then
    all = { [API.talentSet()] = all }
    ClassCoachCharDB.barBackup = all
  end
  local m = type(all) == "table" and all[set or API.talentSet()]
  if type(m) ~= "table" or type(m.slots) ~= "table" then return nil end
  if type(m.placed) ~= "table" then m.placed = {} end
  return m
end
local function remember(m)
  local all = ClassCoachCharDB.barBackup
  if type(all) ~= "table" then all = {} ClassCoachCharDB.barBackup = all end
  all[API.talentSet()] = m
  if not next(all) then ClassCoachCharDB.barBackup = nil end
end
local function notePlaced(slot)
  local m = memory()
  if m then m.placed[slot] = API.slotContent(slot) or false end
end
-- Puts an entry of the layout on a button. An item is remembered with its kind: once it is used up
-- your bags no longer say what it was, and only the coach's own may be replaced by a better one.
local function place(slot, e)
  if e.macro and not API.macroExists(e.macro) then C.syncMacros(false, e.macro) end
  if not API.placeAction(slot, e) then return false end
  if e.item then
    ClassCoachCharDB.coachItems = ClassCoachCharDB.coachItems or {}
    ClassCoachCharDB.coachItems[e.item] = e.kindOfItem
  end
  return true
end
-- Said before the player's own command, never by the automatic pass: that one waits (tick).
local function handsFull()
  if not API.cursorBusy() then return false end
  say("Put down what is on your mouse first, then do this again.")
  return true
end
-- Does the button still hold what the coach left there? A new rank may be on it since, put there by
-- you or by the game, so a spell counts by its name. A CC macro you also have a second one of is read as
-- "one of two macros": not yours either, or a second reset would forget your real button.
local function untouched(had, placed)
  if not had or not placed then return not had and not placed end
  return sameAction(had, placed) or (had.other ~= nil and had.other == placed.other) or (had.spell and placed.spell and API.spellName(had.spell) == API.spellName(placed.spell)) or false
end

-- Lays out the profile's suggested bars: the fight on your main bar (that of each stance or form too), reactions
-- on Action Bar 2, preparation on Action Bar 3. mode:
--   nil        fill only empty buttons; a taken spot sends the entry to the
--              next free button of the same bar, so nothing you use moves,
--              and a full bar to the first free button of another shown coach bar
--   "preview"  only say what would go where
-- To overwrite what is there: C.resetBars, which remembers it.

-- What the player must do in the game's own menus before these groups have a bar he can see, or nil.
-- Only words: on Forever an addon that switches a bar on makes the main bar vanish in every fight
-- until /reload (WoWUIBugs 888).
function C.barsMissing(groups)
  if not groups and API.gamepad() then return nil end   -- the game hides these bars for a controller: nobody has to turn them on unasked
  local names = { off = {}, hidden = {} }
  for _, group in ipairs(groups or { "react", "prep" }) do
    local trouble = API.barTrouble(PLACES[group].bar)
    if trouble then table.insert(names[trouble], ("%s (%s)"):format(API.barInfo(PLACES[group].bar).name, PLACES[group].holds)) end
  end
  local out = {}
  if #names.off > 0 then out[1] = ("Turn on %s: Esc > %s > %s."):format(table.concat(names.off, " and "), API.word("options"), API.word("bars")) end
  if #names.hidden > 0 then
    out[#out + 1] = ("%s: on, but hidden. Esc > %s, click the bar, %s: %s."):format(table.concat(names.hidden, " and "), API.word("editMode"), API.word("visible"), API.word("always"))
  end
  return #out > 0 and table.concat(out, " ") or nil
end
-- Every bar the plan fills: { group, title, info = its place (API.barInfo), entries, other = true for the main bar of a
-- form you are not in }. Those can be filled as well: the game has a slot number for each of their buttons.
local function targets(plan, s)
  local out, main, taken = {}, API.barInfo(1), {}
  local function add(group, info, other)
    if taken[info.first] then return end   -- two forms that share a bar: the one you are in
    taken[info.first] = true
    out[#out + 1] = { group = group, title = PLACES[group].title, info = info, entries = other or plan[group] or {}, other = other ~= nil }
  end
  add("fight", main)
  local forms = {}
  for form in pairs(plan.forms or {}) do forms[#forms + 1] = form end
  table.sort(forms)
  for _, form in ipairs(forms) do
    local name
    for _, key in ipairs(C.profile.forms[form] or {}) do name = name or s.spells[key] and s.spells[key].name end
    local first = API.formBar(form)
    if first then add("fight", { first = first, size = main.size, name = name and "your main bar in " .. name or "your normal main bar" }, plan.forms[form]) end
  end
  for _, group in ipairs(Engine.BAR_GROUPS) do if group ~= "fight" then add(group, API.barInfo(PLACES[group].bar)) end end
  return out
end
-- Action Bar 4 was the player's own before the coach had a use for it, and mounts stand there: undo cannot put a
-- mount back. So a reset takes only what is free there, or the coach's: the entries for those buttons, by button.
local function aroundYours(entries, info)
  local wanted, yours, left = {}, {}, {}
  for i, e in ipairs(entries) do left[i] = e end
  for i = 1, info.size do
    local had = API.slotContent(info.first + i - 1)
    local own = had ~= nil and not (had.item and (ClassCoachCharDB.coachItems or {})[had.item])
    for _, e in ipairs(entries) do
      if had and (sameAction(had, e) or had.spell and e.spell and API.spellName(had.spell) == API.spellName(e.spell)) then own = false end
    end
    if own then yours[i] = true elseif left[1] then wanted[i] = table.remove(left, 1) end
  end
  return wanted, yours, left
end
local function spareBar()
  local _, on = API.barTrouble(SPARE)
  return on and API.barInfo(SPARE) or nil
end
-- What a reset puts where, for every target: wanted, yours (by button) and left (no room). Decided for all bars
-- before the first button changes, because what finds no room on Action Bar 4 takes a free place on another.
local function resetPlan(all)
  local homeless, buffs, travel = {}, nil, nil
  for _, t in ipairs(all) do
    t.wanted, t.yours, t.left = {}, {}, {}
    t.off = #t.entries > 0 and t.group ~= "fight" and API.barTrouble(PLACES[t.group].bar) ~= nil
    if t.group == "bag" then
      t.wanted, t.yours, t.left = aroundYours(t.entries, t.info)
      if not t.off then homeless, travel = t.left, t end
    else
      for _, e in ipairs(t.entries) do if e.index and e.index <= t.info.size then t.wanted[e.index] = e else t.left[#t.left + 1] = e end end
    end
    if t.group == "prep" and not t.off and #t.entries > 0 then buffs = t end
  end
  local spare = #homeless > 0 and spareBar()
  if spare then
    local t = { group = "bag", title = PLACES.bag.title, info = spare, entries = homeless }
    t.wanted, t.yours, homeless = aroundYours(homeless, spare)
    t.left = {}
    all[#all + 1] = t
  end
  for i = 1, buffs and buffs.info.size or 0 do
    if not buffs.wanted[i] and homeless[1] then buffs.wanted[i] = table.remove(homeless, 1) end
  end
  if travel then travel.left = homeless end
end
-- Which bars such an addon shows cannot be told for sure (an empty button may be hidden), so this only asks.
local function addonLine()
  local addon = API.barAddon()
  return addon and ("%s draws your bars. Do you miss the emergencies or the buffs on your screen? Turn on one more bar in %s for each."):format(addon, addon)
end
local function fewButtons(info)
  return info.size < 12 and ("%s shows %d buttons. For more: Esc > %s, click the bar, %s."):format(info.name:gsub("^%l", string.upper), info.size, API.word("editMode"), API.word("icons")) or nil
end
-- The automatic pass (quiet) may put something on a button so often a minute, then it stops for the
-- session: something else empties them again and again. A pass that finds nothing to do is free: one
-- runs after every loot and every change of stance.
local AUTO_FILLS_PER_MINUTE = 6
local autoFills, autoFillsSince = 0, 0
local function mayFill()
  if C.barPaused or API.gamepad() then return false end
  local now = GetTime()
  if now - autoFillsSince > 60 then autoFills, autoFillsSince = 0, now end
  if autoFills < AUTO_FILLS_PER_MINUTE then return true end
  C.barPaused = true
  log("the action bars were being filled too often: automatic filling paused until /reload")
  return false
end
-- The automatic pass says nothing in chat, but what it left out must be findable (/coach debug): once.
local noted = {}
local function noteOnce(line)
  if not noted[line] then noted[line] = true; log("%s", line) end
end
function C.setupBar(mode, quiet)
  if quiet and not mayFill() then return 0 end
  local s = C.lastState
  local report = quiet and function() end or say
  if not C.profile.bars then report("No bar layout for " .. C.profile.spec .. " yet.") return end
  if not s then report("Still loading: try again in a moment.") return end
  if API.inCombat() then report("The action bars can only be changed out of combat.") return end
  if mode ~= "preview" and not quiet then
    if handsFull() then return end
  end
  local supplies = s.journey and s.journey.supplies
  local fixed = ClassCoachDB.barFixed
  -- The button of an item entry that may be refreshed: one on this bar holding a weaker item of the
  -- same kind (old water, a smaller bandage). Any other item stays, also when you have none left:
  -- it may be your elixir, and nothing here could put it back.
  local function weaker(info, e)
    if not e.item then return nil end
    local kinds, used = supplies and supplies.kindOf or {}, ClassCoachCharDB.coachItems or {}
    for i = 1, info.size do
      local old = API.slotItem(info.first + i - 1)
      if old and old ~= e.item and (kinds[old] or used[old]) == e.kindOfItem then return i end
    end
  end
  local plan, full = C.barPlan(s, not quiet)
  local total, off, few, unsorted = 0, {}, {}, false
  local shown, open = {}, {}   -- open: a bar you see, also for what has no room on its own
  local function put(info, e, button, list)
    if not place(info.first + button - 1, e) then return false end
    notePlaced(info.first + button - 1)
    list[#list + 1] = ("%d %s"):format(button, e.label)
    unsorted = unsorted or button ~= e.index
    return true
  end
  local function firstFree(info)
    for i = 1, info.size do
      if API.slotEmpty(info.first + i - 1) then return i end
    end
  end
  -- Read before anything is placed: what this fill puts on the bar of one form says nothing about the others.
  local all, beside, on = targets(plan, s), API.namesOn(), {}
  for _, t in ipairs(all) do if t.group == "fight" then on[t] = API.namesOn(t.info.first) end end
  local function already(t, name)
    if beside[name] or on[t] and on[t][name] then return true end
    for _, names in pairs(not on[t] and on or {}) do if names[name] then return true end end
    return false
  end
  for _, t in ipairs(all) do
    local entries, info = t.entries, t.info
    local unseen = t.group ~= "fight" and API.barTrouble(PLACES[t.group].bar)
    if not (unseen or t.other) then open[#open + 1] = t end
    if #entries > 0 and unseen then
      off[#off + 1] = t.group
    elseif #entries > 0 then
      shown[#shown + 1] = t
      t.placed, t.moved, t.already, t.full, t.spilled, t.refused, t.homeless = {}, {}, {}, {}, {}, {}, {}
      if mode == "preview" then
        for _, e in ipairs(entries) do
          if e.index and e.index <= info.size then t.placed[#t.placed + 1] = ("%d %s"):format(e.index, e.label) else t.full[#t.full + 1] = e.label end
        end
      else
        local waiting = {}
        for _, e in ipairs(entries) do
          if already(t, e.item and "item:" .. e.item or e.macro and "macro:" .. e.macro or e.label) then
            t.already[#t.already + 1] = e.label
          else
            -- with fixed buttons an entry goes to its own button when that is free
            local button = weaker(info, e) or (fixed and e.index and e.index <= info.size and API.slotEmpty(info.first + e.index - 1) and e.index)
            if not (button and put(info, e, button, t.placed)) then waiting[#waiting + 1] = e end
          end
        end
        -- the rest, in the layout's order: the first free button of the bar, so
        -- a gap is filled first and nothing you already use has to move
        for _, e in ipairs(waiting) do
          local free = firstFree(info)
          if not (free and put(info, e, free, fixed and t.moved or t.placed)) then
            -- nobody has seen yet that Forever takes a button of a bar that is not on screen
            local list = t.other and (free and t.refused or t.full)
            if list == t.refused then C.barRefused = true end
            if list then list[#list + 1] = e.label else t.homeless[#t.homeless + 1] = e end
          end
        end
      end
    end
  end
  -- Only after every bar has its own entries: a spell with no room on its own bar
  -- takes a free button on another coach bar (fight, react, prep order) rather
  -- than not being on any bar. The key then means a different kind of thing,
  -- which is the lesser harm; /coach bar reset sorts it out.
  local spare, byGroup = spareBar(), {}
  for _, t in ipairs(open) do byGroup[t.group] = t end
  -- travel never goes to the fight bar while another has room: there it takes a key that a fight needs
  local roomForTravel = { spare and { info = spare }, byGroup.prep, byGroup.react, byGroup.fight }
  if not spare then roomForTravel = { byGroup.prep, byGroup.react, byGroup.fight } end
  for _, t in ipairs(shown) do
    for _, e in ipairs(t.homeless) do
      local done = false
      for _, other in ipairs(t.group == "bag" and roomForTravel or open) do
        local info = other.info
        -- an item that spilled before is upgraded where it is, or each upgrade
        -- would take one more button
        local free = other ~= t and (weaker(info, e) or firstFree(info))
        if free and place(info.first + free - 1, e) then
          notePlaced(info.first + free - 1)
          t.spilled[#t.spilled + 1] = ("moved to a free button on %s: %s"):format(info.name, e.label)
          unsorted, done = true, true
          break
        end
      end
      if not done then t.full[#t.full + 1] = e.label end
    end
  end
  local unseen = false
  for _, t in ipairs(shown) do
    local parts = {}
    if #t.placed > 0 then parts[#parts + 1] = table.concat(t.placed, ", ") end
    if #t.moved > 0 then parts[#parts + 1] = "moved to a free button: " .. table.concat(t.moved, ", ") end
    for _, line in ipairs(t.spilled) do parts[#parts + 1] = line end
    if #t.already > 0 then parts[#parts + 1] = "already on your bars: " .. table.concat(t.already, ", ") end
    if #t.refused > 0 then parts[#parts + 1] = "only while you see that bar: " .. table.concat(t.refused, ", "); unseen = true end
    if #t.full > 0 then parts[#parts + 1] = "no room for: " .. table.concat(t.full, ", "); few[#few + 1] = fewButtons(t.info) end
    if mode ~= "preview" then total = total + #t.placed + #t.moved + #t.spilled end
    if #parts > 0 then report(("%s, %s: %s."):format(t.title, t.info.name, table.concat(parts, "; "))) end
    if quiet and #t.full > 0 then noteOnce(("automatic bar fill: %s, %s: no room for %s"):format(t.title, t.info.name, table.concat(t.full, ", "))) end
  end
  if unseen then report(GO_THERE) end
  if total > 0 and addonLine() then report(addonLine()) end
  if #off > 0 then
    report(C.barsMissing(off) .. " Then do this again.")
    if quiet then noteOnce("automatic bar fill: not on screen, so left out: " .. table.concat(off, ", ")) end
  end
  for _, line in ipairs(few) do report(line) end
  if full then report(FULL) end
  if mode == "preview" then report("That is the plan. /coach bar fills empty buttons; /coach bar reset makes your bars exactly this.")
  elseif total == 0 and #off == 0 then report("Your bars already have everything.")
  elseif unsorted then report("Nothing you already use was moved, so the order is not the coach's. /coach bar reset sorts your bars.") end
  if quiet and total > 0 then autoFills = autoFills + 1 end
  if mode ~= "preview" and total > 0 then C.rescanKeysSoon() end
  return total
end

-- /coach bar reset: makes the bars exactly the coach's layout: what you
-- can use right now, side by side from button 1 (or each on its fixed button,
-- with the "fixed buttons" setting). Every other button of those bars is emptied. What the bars
-- held before is remembered, so /coach bar undo puts it back. Nothing is lost
-- for good either way: a spell stays in your spellbook, a macro in /macro, an
-- item in your bags.
function C.resetBars()
  local s = C.lastState
  if not C.profile.bars then say("No bar layout for " .. C.profile.spec .. " yet.") return false end
  if not s then say("Still loading: try again in a moment.") return false end
  if API.inCombat() then say("The action bars can only be changed out of combat.") return false end
  if handsFull() then return false end
  local plan, full = C.barPlan(s, true)
  local backup = memory() or { slots = {}, placed = {} }
  local off, few, lost, failed, unseen = {}, {}, 0, {}, false
  local all = targets(plan, s)
  resetPlan(all)
  for _, t in ipairs(all) do
    local entries, info, wanted, yours = t.entries, t.info, t.wanted, t.yours
    if t.off then
      off[#off + 1] = t.group
    elseif #entries > 0 then
      local function fail(e) failed[#failed + 1] = t.other and ("%s (%s)"):format(e.label, info.name) or e.label end
      for _, e in ipairs(t.left) do fail(e); few[1] = few[1] or fewButtons(info) end
      local set, kept, cleared = 0, 0, 0
      for i = 1, info.size do if not yours[i] then
        local slot = info.first + i - 1
        local had = API.slotContent(slot)
        local e = wanted[i]
        local placed, coachs = backup.placed[slot]
        if placed ~= nil then coachs = untouched(had, placed)
        else
          -- A memory of an older version does not say what the coach put there, and today's layout
          -- is another one. What only you can have put there (your macro, a mount) is yours now;
          -- for the rest the remembered button is the better guess.
          coachs = not had or had.item ~= nil or had.spell ~= nil and C.book[API.spellName(had.spell)] ~= nil
            or had.macro ~= nil and had.macro:find("^CC ") ~= nil
        end
        if backup.slots[slot] == nil or not coachs then backup.slots[slot] = had or false end
        if e and sameAction(had, e) then
          kept = kept + 1
        elseif e then
          if had and had.other then lost = lost + 1 end
          if place(slot, e) then set = set + 1 else fail(e); unseen = unseen or t.other end
        elseif had then
          if had.other then lost = lost + 1 end
          if API.clearAction(slot) then cleared = cleared + 1 end
        end
        backup.placed[slot] = API.slotContent(slot) or false
      end end
      say(("%s, %s: %d set, %d already right, %d emptied."):format(t.title, info.name, set, kept, cleared))
    end
  end
  if next(backup.slots) then remember(backup) end
  if #failed > 0 then say("Could not be placed: " .. table.concat(failed, ", ") .. ".") end
  if unseen then say(GO_THERE) end
  if few[1] then say(few[1]) end
  if addonLine() then say(addonLine()) end
  if #off > 0 then say(C.barsMissing(off) .. " Then do this again.") end
  if lost > 0 then
    say(("%d button%s held something undo cannot put back (for example a mount, or one of two macros with the same name): drag %s onto a bar again yourself."):format(lost,
      lost == 1 and "" or "s", lost == 1 and "it" or "those"))
  end
  if full then say(FULL) end
  say("Your bars are now the coach's layout. Changed your mind? /coach bar undo puts your own buttons back.")
  C.rescanKeysSoon()
  return true
end

-- The buttons of your main bar without a form, for Engine.sortBar.
local function mainNames()
  local names = {}
  for i = 1, 12 do
    local had = API.slotContent(i)
    names[i] = had and (had.spell and API.spellName(had.spell) or had.macro and "macro:" .. had.macro) or false
  end
  return names
end
-- Is there a choice for your spec, and which order does your bar have now: "fight", "group", or nil for neither.
function C.orders() return C.profile and C.profile.bars and C.profile.bars.group ~= nil end
function C.orderNow()
  if not (C.orders() and C.lastState) then return nil end
  local names = mainNames()
  local fight, group = Engine.sortBar(C.profile, C.lastState, names, "fight"), Engine.sortBar(C.profile, C.lastState, names, "group")
  return not fight and group and "fight" or not group and fight and "group" or nil
end
-- Puts your attacks or your heals on the first keys: what stands on your main bar changes places, and nothing leaves it. On a click only:
-- a key that gets another meaning by itself, in front of a dungeon group, is the worst a beginner can meet.
local ORDERS = { fight = { says = "attacks", other = "heals" }, group = { says = "heals", other = "attacks" } }
function C.orderBar(order)
  local s, words = C.lastState, ORDERS[order]
  if not C.orders() then say(("Your keys as %s are the same alone and in a group: there is only one order."):format(C.profile.spec)) return false end
  if not s then say("Still loading: try again in a moment.") return false end
  if API.inCombat() then say("The action bars can only be changed out of combat.") return false end
  if handsFull() then return false end
  if select(2, API.mainBar()) then say("Leave your form first, then do this again: it has a main bar of its own.") return false end
  ClassCoachCharDB.barOrder = ClassCoachCharDB.barOrder or {}
  ClassCoachCharDB.barOrder[API.talentSet()] = order == "group" and "group" or nil
  C.journey = nil
  local wanted = Engine.sortBar(C.profile, s, mainNames(), order)
  if not wanted and C.orderNow() == order then say(("Your %s already stand first on your main bar."):format(words.says)) return true end
  if not wanted then
    say(("Your main bar does not hold both attacks and heals, so there is nothing to turn round. /coach bar reset lays out your bars with your %s first."):format(words.says))
    return false
  end
  local at = {}   -- where what stood on a button is now
  for i = 1, 12 do at[i] = i end
  for i = 1, 12 do
    local from = wanted[i] and at[wanted[i]]
    if from and from ~= i then
      if not API.swapActions(i, from) then
        notePlaced(i); notePlaced(from)   -- what the game left there is not your doing: undo must not take it for yours
        say("The game did not let me move a button. Look at your main bar: /coach bar undo or your spellbook (P) puts back what you miss.")
        C.rescanKeysSoon()
        return false
      end
      -- what the coach left on a button goes with it: a button of your own must not pass for the coach's, or an undo forgets it
      local placed = (memory() or {}).placed
      if placed then placed[i], placed[from] = placed[from], placed[i] end
      for was, now in pairs(at) do if now == i then at[was] = from break end end
      at[wanted[i]] = i
    end
  end
  local now = {}
  for i, name in ipairs(mainNames()) do if name and #now < 5 then now[#now + 1] = ("%d %s"):format(i, (name:gsub("^macro:", ""))) end end
  say(("Your %s stand first now: %s. The other way round: /coach bar %s"):format(words.says, table.concat(now, ", "), words.other))
  C.rescanKeysSoon()
  return true
end

function C.undoBars()
  local backup = memory()
  if not backup or not next(backup.slots) then
    local other = memory(3 - API.talentSet())
    say(other and next(other.slots) and "Your bars were reset with your other talent set. Switch to it and type this again." or "There is no bar reset to undo.")
    return false
  end
  if API.inCombat() then say("The action bars can only be changed out of combat.") return false end
  if handsFull() then return false end
  local restored, failed = 0, 0
  for slot, had in pairs(backup.slots) do
    local done = true
    if type(slot) == "number" and slot >= 1 and slot <= 180 then
      local now = API.slotContent(slot)
      if had == false then
        if now then done = API.clearAction(slot); restored = restored + (done and 1 or 0) end
      elseif type(had) == "table" and not had.other and not sameAction(now, had) then
        done = API.placeAction(slot, had)
        restored = restored + (done and 1 or 0)
      end
    end
    -- what could not be put back stays remembered: this is the only copy
    if done then backup.slots[slot], backup.placed[slot] = nil, nil else failed = failed + 1 end
  end
  if not next(backup.slots) then remember(nil) end
  say(("Put back: %d button%s as before the reset.%s"):format(restored, restored == 1 and "" or "s", failed > 0
    and (" %d could not be put back now (a spell you do not have, a deleted macro, an item you do not carry, or a bar of a stance or form you are not in). Type /coach bar undo again when that has changed."):format(failed) or ""))
  C.rescanKeysSoon()
  return true
end

-- What the Shift keys did before is kept with the bindings themselves: one set for the account, or one for this character.
local function shiftNote() return API.ownBindings() and ClassCoachCharDB or ClassCoachDB end
function C.shifted()
  local took = shiftNote().shiftTook
  return type(took) == "table" and API.shiftKeysOn(took)
end
-- Shift+1 to 6 for the emergencies on Action Bar 2, or (undo) what they did before.
function C.shiftKeys(undo)
  if API.inCombat() then say("Key bindings can only be changed out of combat.") return end
  local note = shiftNote()
  if undo then
    if not C.shifted() then say("Shift+1 to 6 were not changed by the coach.") return end
    API.unshiftKeys(note.shiftTook)
    note.shiftTook = nil
    say("Shift+1 to 6 do again what they did before.")
    return
  end
  if API.otherPage() then say("Your main bar shows another page. Press the small arrow beside it until it says 1, then do this again.") return end
  local missing = C.barsMissing({ "react" })
  if missing then say(missing .. " Then do this again.") return end
  local took, busy = API.shiftKeys()
  for i, key in ipairs(busy) do busy[i] = key:gsub("SHIFT%-", "Shift+") end
  local left = #busy > 0 and (" Left alone, because you use them for something else: %s."):format(table.concat(busy, ", ")) or ""
  if not next(took) then
    say("Nothing changed." .. (API.barHasKeys(2) and (" The buttons of %s have keys already."):format(API.barInfo(2).name) or "") .. left)
    return
  end
  note.shiftTook = C.shifted() and note.shiftTook or {}
  for key, did in pairs(took) do note.shiftTook[key] = did end
  say(("Shift with a number now presses the button of %s with that number.%s Changed your mind? /coach pages undo"):format(API.barInfo(2).name, left))
end

---------------------------------------------------------------------------
-- The game's action bars: watched, never touched
---------------------------------------------------------------------------
-- ClassCoach does not hide, move or resize the game's bars. When they vanish
-- anyway (another addon, or the game blocking its own interface after an
-- addon interfered), this notices the moment, keeps what it could see, and
-- says so once, with what the game blamed.
function C.barLines(state)
  local lines = {}
  for _, b in ipairs(state.bars) do
    lines[#lines + 1] = ("%s: %s"):format(b.name, not b.there and "not found on this client" or b.visible and "on screen" or ("NOT on screen: " .. b.why))
  end
  lines[#lines + 1] = ("in combat %s; main bar page %s; special bar: %s"):format(tostring(state.combat), tostring(state.page),
    #state.flags > 0 and table.concat(state.flags, ", ") or "none")
  if API.barAddon() then lines[#lines + 1] = "drawn by " .. API.barAddon() .. ", which hides the game's own" end
  if API.gamepad() then lines[#lines + 1] = "the game's gamepad interface is on: it hides these bars" end
  local blocked = C.blocked or {}
  lines[#lines + 1] = "the game blocked: " .. (#blocked > 0 and table.concat(blocked, "; ") or "nothing this session")
  return lines
end

function C.watchBars(now)
  if now < (C.nextBarLook or 0) then return end
  C.nextBarLook = now + 1
  if API.barAddon() or API.gamepad() then return end   -- hidden on purpose: by the addon a moment after the login, by the game for a controller
  if API.plain(API.try(UIParent.IsShown, UIParent)) == false then return end   -- you hid the whole interface yourself (Alt+Z)
  local state = API.barState()
  local main = state.bars[1]
  if not main.there then return end
  if main.visible then
    C.barsSeen = true
    if C.barsGone then
      C.barsGone = nil
      log("action bars back on screen")
    end
  elseif C.barsSeen and not C.barsGone and #state.flags == 0 then
    -- they were there and now are not, and the game shows no special bar (vehicle and the like) in their place
    C.barsGone = state
    C.barsLost = (C.barsLost or 0) + 1
    for _, line in ipairs(C.barLines(state)) do log("bars gone: %s", line) end
    if not C.barsSaid then
      C.barsSaid = true
      local blamed = C.blocked and C.blocked[#C.blocked]
      say(("Your action bars left the screen (%s). ClassCoach did not do that: it never hides or moves them. %s /reload brings them back. Type /coach debug: it makes a report and says where to send it."):format(
        main.why, blamed and ("The game last blocked: " .. blamed .. ".") or "The game has not blamed any addon yet."))
    end
  end
end
