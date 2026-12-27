-- The three coach bars: laying them out, reset and undo; and the watch on the game's own bars.
local _, ns = ...
local C, API, Engine, say, log = ns.C, ns.API, ns.Engine, ns.say, ns.API.log

-- What the coach would put on your three bars right now.
function C.barPlan(s)
  local supplies = s.journey and s.journey.supplies
  return Engine.bars(C.profile, s, {
    macro = API.macroExists,
    book = function(name) local entry = C.book and C.book[name]; return entry and entry.ids[#entry.ids] or nil end,
    item = function(kind) return supplies and supplies.best[kind] end,
  }, ClassCoachDB.barFixed)
end

local function sameAction(a, b)
  return a ~= nil and b ~= nil and ((a.spell ~= nil and a.spell == b.spell) or (a.macro ~= nil and a.macro == b.macro) or (a.item ~= nil and a.item == b.item))
end

-- Your own buttons, for /coach bar undo: ClassCoachCharDB.barBackup = {
--   slots  = { [slot] = what was there before the coach, or false for an empty button },
--   placed = { [slot] = what the coach left there, or false } }
-- Kept per button until you undo. A reset over an earlier reset would otherwise remember the
-- coach's own layout as yours, and the only copy of your buttons was gone.
local function memory()
  local m = ClassCoachCharDB.barBackup
  if type(m) ~= "table" or type(m.slots) ~= "table" then return nil end
  if type(m.placed) ~= "table" then m.placed = {} end
  return m
end
local function notePlaced(slot)
  local m = memory()
  if m then m.placed[slot] = API.slotContent(slot) or false end
end
-- Does the button still hold what the coach left there? The game puts a new rank on the button
-- by itself, so a spell counts by its name.
local function untouched(had, placed)
  if not had or not placed then return not had and not placed end
  return sameAction(had, placed) or (had.spell and placed.spell and API.spellName(had.spell) == API.spellName(placed.spell)) or false
end

-- In a stance or a form your main bar is another set of twelve buttons, and only the one you see can
-- be filled. How to get to the others, or nil.
local function otherBars(s)
  local names = {}
  for form in pairs(C.profile.bars.forms or {}) do
    for _, key in ipairs(form ~= s.barForm and C.profile.forms[form] or {}) do
      if s.spells[key] then names[#names + 1] = s.spells[key].name break end
    end
  end
  table.sort(names)
  if #names > 0 then names = { "change to " .. table.concat(names, " or ") } end
  if s.barForm and next(C.profile.bars.fight or {}) then names[#names + 1] = s.barForm == "stealth" and "leave stealth" or "leave your form" end
  return #names > 0 and ("Your main bar is another one in each form or stance: %s, and type it again for that bar."):format(table.concat(names, " or ")) or nil
end

-- Lays out the profile's suggested bars: the fight on your main bar, reactions
-- on Action Bar 2, preparation on Action Bar 3. mode:
--   nil        fill only empty buttons; a taken spot sends the entry to the
--              next free button of the same bar, so nothing you use moves,
--              and a full bar to the first free button of another shown coach bar
--   "replace"  put every entry on its own button, overwriting what is there,
--              and take away the copy it leaves on another button of that bar
--   "preview"  only say what would go where
local BAR_OF = { fight = 1, react = 2, prep = 3 }
local BAR_TITLE = { fight = "Fight", react = "React", prep = "Prepare" }
-- The automatic pass (quiet) may put something on a button so often a minute, then it stops for the
-- session: something else empties them again and again. A pass that finds nothing to do is free: one
-- runs after every loot and every change of stance.
local AUTO_FILLS_PER_MINUTE = 6
local autoFills, autoFillsSince = 0, 0
local function mayFill()
  if C.barPaused then return false end
  local now = GetTime()
  if now - autoFillsSince > 60 then autoFills, autoFillsSince = 0, now end
  if autoFills < AUTO_FILLS_PER_MINUTE then return true end
  C.barPaused = true
  log("the action bars were being filled too often: automatic filling paused until /reload")
  return false
end
-- The automatic pass says nothing in chat, but what it left out must be findable (/coach errors): once.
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
  if mode ~= "preview" and not quiet then C.syncMacros(false) end   -- the layout uses the CC macros
  local supplies = s.journey and s.journey.supplies
  local fixed = ClassCoachDB.barFixed
  -- The button of an item entry that may be refreshed: one on this bar holding
  -- a weaker item of the same kind (old water, a smaller bandage), or the
  -- entry's own button when what is on it is used up.
  local function weaker(info, e)
    if not e.item then return nil end
    for i = 1, 12 do
      local old = API.slotItem(info.first + i - 1)
      if old and old ~= e.item and supplies and supplies.kindOf[old] == e.kindOfItem then return i end
    end
  end
  local function stale(info, e)
    if not e.item then return nil end
    local button = weaker(info, e)
    if button then return button end
    if not e.index then return nil end
    local old = API.slotItem(info.first + e.index - 1)
    return old and old ~= e.item and API.itemCount(old) == 0 and e.index or nil
  end
  local plan = C.barPlan(s)
  local total, off, unsorted = 0, {}, false
  local shown, results, homeless, filled = {}, {}, {}, {}
  local function put(info, e, button, list)
    if not API.placeAction(info.first + button - 1, e) then return false end
    notePlaced(info.first + button - 1)
    filled[info.first + button - 1] = true
    list[#list + 1] = ("%d %s"):format(button, e.label)
    unsorted = unsorted or button ~= e.index
    return true
  end
  local function firstFree(info)
    for i = 1, 12 do
      if API.slotEmpty(info.first + i - 1) then return i end
    end
  end
  for _, group in ipairs(Engine.BAR_GROUPS) do
    local entries, bar = plan[group], BAR_OF[group]
    local info = API.barInfo(bar)
    shown[group] = API.barShown(bar) ~= false
    if #entries > 0 and not shown[group] then
      off[#off + 1] = ("%s (%d buttons for %s)"):format(info.name, #entries, BAR_TITLE[group]:lower())
    elseif #entries > 0 then
      local r = { info = info, placed = {}, moved = {}, already = {}, full = {}, spilled = {} }
      results[group], homeless[group] = r, {}
      if mode == "preview" then
        for _, e in ipairs(entries) do
          if e.index then r.placed[#r.placed + 1] = ("%d %s"):format(e.index, e.label) else r.full[#r.full + 1] = e.label end
        end
      else
        local waiting = {}
        for _, e in ipairs(entries) do
          local keyName = e.item and ("item:" .. e.item) or e.macro and ("macro:" .. e.macro) or e.label
          local onBar = C.keys and C.keys[keyName] ~= nil and not (C.lentFor == C.keys and C.lent[keyName])
          if mode == "replace" and e.index then
            put(info, e, e.index, r.placed)
          elseif onBar then
            r.already[#r.already + 1] = e.label
          else
            -- with fixed buttons an entry goes to its own button when that is free
            local button = stale(info, e) or (fixed and e.index and API.slotEmpty(info.first + e.index - 1) and e.index)
            if button then put(info, e, button, r.placed) else waiting[#waiting + 1] = e end
          end
        end
        -- the rest, in the layout's order: the first free button of the bar, so
        -- a gap is filled first and nothing you already use has to move
        for _, e in ipairs(waiting) do
          local free = firstFree(info)
          if not (free and put(info, e, free, fixed and r.moved or r.placed)) then homeless[group][#homeless[group] + 1] = e end
        end
        if mode == "replace" then
          -- an entry that came from another button of this bar would now be on it twice;
          -- a button this run filled (an entry past the twelfth has no own button) stays
          local own = {}
          for _, e in ipairs(entries) do if e.index then own[e.index] = true end end
          for i = 1, 12 do
            local had = not own[i] and not filled[info.first + i - 1] and API.slotContent(info.first + i - 1)
            for _, e in ipairs(had and entries or {}) do
              if sameAction(had, e) then API.clearAction(info.first + i - 1) break end
            end
          end
        end
      end
    end
  end
  -- Only after every bar has its own entries: a spell with no room on its own bar
  -- takes a free button on another coach bar (fight, react, prep order) rather
  -- than not being on any bar. The key then means a different kind of thing,
  -- which is the lesser harm; /coach bar reset sorts it out. Replace mode keeps
  -- its own bars exact and does not spill.
  for _, group in ipairs(Engine.BAR_GROUPS) do
    local r = results[group]
    for _, e in ipairs(homeless[group] or {}) do
      local done = false
      if mode == nil then
        for _, other in ipairs(Engine.BAR_GROUPS) do
          local info = API.barInfo(BAR_OF[other])
          -- an item that spilled before is upgraded where it is, or each upgrade
          -- would take one more button
          local free = other ~= group and shown[other] and (weaker(info, e) or firstFree(info))
          if free and API.placeAction(info.first + free - 1, e) then
            notePlaced(info.first + free - 1)
            r.spilled[info.name] = r.spilled[info.name] or {}
            table.insert(r.spilled[info.name], e.label)
            unsorted, done = true, true
            break
          end
        end
      end
      if not done then r.full[#r.full + 1] = e.label end
    end
  end
  for _, group in ipairs(Engine.BAR_GROUPS) do
    local r = results[group]
    if r then
      local spilled = 0
      local parts = {}
      if #r.placed > 0 then parts[#parts + 1] = table.concat(r.placed, ", ") end
      if #r.moved > 0 then parts[#parts + 1] = "moved to a free button: " .. table.concat(r.moved, ", ") end
      for _, other in ipairs(Engine.BAR_GROUPS) do
        local name = API.barInfo(BAR_OF[other]).name
        local labels = r.spilled[name]
        if labels then
          spilled = spilled + #labels
          parts[#parts + 1] = ("moved to a free button on %s: %s"):format(name, table.concat(labels, ", "))
        end
      end
      if #r.already > 0 then parts[#parts + 1] = "already on your bars: " .. table.concat(r.already, ", ") end
      if #r.full > 0 then parts[#parts + 1] = "no room for: " .. table.concat(r.full, ", ") end
      if mode ~= "preview" then total = total + #r.placed + #r.moved + spilled end
      if #parts > 0 then report(("%s, %s: %s."):format(BAR_TITLE[group], r.info.name, table.concat(parts, "; "))) end
      if quiet and #r.full > 0 then noteOnce(("automatic bar fill: %s, %s: no room for %s"):format(BAR_TITLE[group], r.info.name, table.concat(r.full, ", "))) end
    end
  end
  if #off > 0 then
    report("Switched off: " .. table.concat(off, "; ") .. ". Turn it on in Esc > Options > Action Bars, then run /coach bar again.")
    if quiet then noteOnce("automatic bar fill: switched off, so left out: " .. table.concat(off, "; ")) end
  end
  local others = otherBars(s)
  if others then report(others) end
  if mode == "preview" then report("That is the plan. /coach bar fills empty buttons; /coach bar reset makes your bars exactly this.")
  elseif total == 0 and #off == 0 then report("Your bars already have everything.")
  elseif unsorted then report("Nothing you already use was moved, so the order is not the coach's. /coach bar reset sorts all three bars.") end
  if quiet and total > 0 then autoFills = autoFills + 1 end
  if mode ~= "preview" and total > 0 then C.rescanKeysSoon() end
  return total
end

-- /coach bar reset: makes the three bars exactly the coach's layout: what you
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
  C.syncMacros(false)   -- the layout uses the CC macros
  local plan = C.barPlan(s)
  local backup = memory() or { slots = {}, placed = {} }
  local off, lost, failed = {}, 0, {}
  for _, group in ipairs(Engine.BAR_GROUPS) do
    local entries, bar = plan[group], BAR_OF[group]
    local info = API.barInfo(bar)
    if #entries > 0 and API.barShown(bar) == false then
      off[#off + 1] = info.name
    elseif #entries > 0 then
      local wanted = {}
      for _, e in ipairs(entries) do
        if e.index then wanted[e.index] = e else failed[#failed + 1] = e.label end
      end
      local set, kept, cleared = 0, 0, 0
      for i = 1, 12 do
        local slot = info.first + i - 1
        local had = API.slotContent(slot)
        local e = wanted[i]
        local placed = backup.placed[slot]
        if placed == nil then placed = e or false end   -- a memory of an older version: what the coach would put there
        if backup.slots[slot] == nil or not untouched(had, placed) then backup.slots[slot] = had or false end
        if e and sameAction(had, e) then
          kept = kept + 1
        elseif e then
          if had and had.other then lost = lost + 1 end
          if API.placeAction(slot, e) then set = set + 1 else failed[#failed + 1] = e.label end
        elseif had then
          if had.other then lost = lost + 1 end
          if API.clearAction(slot) then cleared = cleared + 1 end
        end
        backup.placed[slot] = API.slotContent(slot) or false
      end
      say(("%s, %s: %d set, %d already right, %d emptied."):format(BAR_TITLE[group], info.name, set, kept, cleared))
    end
  end
  if next(backup.slots) then ClassCoachCharDB.barBackup = backup end
  if #failed > 0 then say("Could not be placed: " .. table.concat(failed, ", ") .. ".") end
  if #off > 0 then say("Switched off, so left alone: " .. table.concat(off, ", ") .. ". Turn it on in Esc > Options > Action Bars, then run this again.") end
  if lost > 0 then
    say(("%d button%s held something undo cannot put back (for example a mount): drag %s onto a bar again yourself."):format(lost,
      lost == 1 and "" or "s", lost == 1 and "it" or "those"))
  end
  local others = otherBars(s)
  if others then say(others) end
  say("Your bars are now the coach's layout. Changed your mind? /coach bar undo puts your own buttons back.")
  C.rescanKeysSoon()
  return true
end

function C.undoBars()
  local backup = memory()
  if not backup or not next(backup.slots) then say("There is no bar reset to undo.") return false end
  if API.inCombat() then say("The action bars can only be changed out of combat.") return false end
  local restored, failed = 0, 0
  for slot, had in pairs(backup.slots) do
    if type(slot) == "number" and slot >= 1 and slot <= 180 then
      local now = API.slotContent(slot)
      if had == false then
        if now and API.clearAction(slot) then restored = restored + 1 end
      elseif type(had) == "table" and not had.other and not sameAction(now, had) then
        if API.placeAction(slot, had) then restored = restored + 1 else failed = failed + 1 end
      end
    end
  end
  ClassCoachCharDB.barBackup = nil
  say(("Put back: %d button%s as before the reset.%s"):format(restored, restored == 1 and "" or "s",
    failed > 0 and (" %d could not be put back (a deleted macro, or an item you no longer carry)."):format(failed) or ""))
  C.rescanKeysSoon()
  return true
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
  local blocked = C.blocked or {}
  lines[#lines + 1] = "the game blocked: " .. (#blocked > 0 and table.concat(blocked, "; ") or "nothing this session")
  return lines
end

function C.watchBars(now)
  if now < (C.nextBarLook or 0) then return end
  C.nextBarLook = now + 1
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
