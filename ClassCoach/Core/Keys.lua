-- What goes on buttons: the bars and the macros. Part of the engine: the same rules as
-- Core/Engine.lua.
local _, ns = ...
local Engine = ns.Engine

---------------------------------------------------------------------------
-- The action bar a profile suggests
---------------------------------------------------------------------------

-- Each bar has one job, so a key always means the same kind of thing:
--   fight  the main bar: what you press during a fight, in the order you use it
--   react  Action Bar 2: emergencies, heals, interrupts, crowd control. The first six have Shift+1 to 6, so
--          they are the urgent ones, the same job in the same place for every class: 1 stop a cast, 2 your
--          defence, 3 hold or scare the enemy, 4 get away or save the pet, 5 the strongest save or heal, 6 the
--          healing potion. A class without one of them moves up.
--   prep   Action Bar 3: buffs, summons, stances: what you do before a fight
--   bag    Action Bar 4, only for who has it on: travel, rest and supplies. Without it they stand behind prep.
--          Not more bars than that: 48 buttons hold every profile, and a beginner cannot learn more.
-- profile.bars = { fight = {...}, react = {...}, prep = {...}, bag = {...} }: up to 12
-- entries each, in the order they belong on the bar. An entry is a list of
-- candidates, best first: a spell key, "macro:CC Pull", "book:Ghost Wolf" for
-- a spell that is not part of the rotation, or "item:bandage" /
-- "item:healthstone" / "item:hearth" for the best such item in your bags.
-- An entry you cannot use yet (spell not learned, nothing of that kind in
-- your bags) takes no button: what you have sits side by side from button 1,
-- in the profile's order. With fixed = true every entry keeps the button of
-- its place in the list instead, so nothing ever moves and gaps fill in as
-- you learn spells.
-- profile.bars.forms = { bear = {...}, stealth = {...} }: the main bar of a stance or a form is
-- another set of twelve buttons (s.barForm says which one shows now); its list stands in for `fight`.
-- profile.bars.group = the entries of `fight` in another order: the heals first. `fight` is the order for who plays alone.
Engine.BAR_GROUPS = { "fight", "react", "prep", "bag" }

-- The place of what a button holds in such a list, whichever of an entry's candidates it is: an old Lesser Heal stands where Heal
-- would. name: of a spell, or "macro:CC Wand".
local function placeIn(list, name, s)
  for place, candidates in ipairs(list) do
    for _, c in ipairs(type(candidates) == "table" and candidates or { candidates }) do
      local racial = c:match("^racial:(.+)$")
      for _, r in ipairs(racial and ns.Racials and ns.Racials[racial] or {}) do if r == name then return place end end
      if c == name or c == "book:" .. name or s.spells[c] and s.spells[c].name == name then return place end
    end
  end
end

-- The twelve buttons of the main bar in the order of `fight`, or of `group` (order = "group").
-- names: { [button] = name or false }. Returns { [button] = the button whose content belongs there }, or nil when nothing has to move.
-- Only what stands in the list changes places, among the buttons it has: nothing can be lost, and nothing of the player's own moves.
function Engine.sortBar(profile, s, names, order)
  local bars = profile.bars or {}
  local list = order == "group" and bars.group or bars.fight or {}
  local buttons, wanted, moves = {}, {}, false
  for i = 1, 12 do
    local place = names[i] and placeIn(list, names[i], s)
    if place then buttons[#buttons + 1] = i; wanted[#wanted + 1] = { from = i, place = place } end
  end
  table.sort(wanted, function(a, b)
    if a.place ~= b.place then return a.place < b.place end
    return a.from < b.from
  end)
  local out = {}
  for n, i in ipairs(buttons) do
    out[i] = wanted[n].from
    moves = moves or out[i] ~= i
  end
  return moves and out or nil
end

-- The main bars this character has: { [form, or "none"] = the profile's list }. Of a form you have not learned: no bar.
local function mainBars(layout, forms, s, order)
  local fight = order == "group" and layout.group or layout.fight
  local out = { none = fight }
  for form, list in pairs(layout.forms or {}) do
    for _, key in ipairs(forms and forms[form] or {}) do if s.spells[key] then out[form] = list end end
  end
  local now = s.barForm or "none"
  out[now] = layout.forms and layout.forms[now] or fight
  return out, now
end

-- Returns { fight = { { index, label, macro = name } | { index, label, spell = id } }, react = ..., prep = ..., bag = ...,
-- forms = { [form] = the main bar of a form you are not in now, "none" for no form } }.
-- index is the button on that bar (1-12). Nothing appears twice where you see it: what every main bar has
-- is on no other bar. An entry past
-- the twelfth has no index: a bar has 12 buttons, and button 13 would be the
-- first button of another bar (C.setupBar finds it a free button, or says no room).
function Engine.bars(profile, s, has, fixed, order)
  local layout = profile.bars or {}
  local prep, bag = layout.prep, layout.bag
  if bag and not has.bag then
    prep, bag = {}, nil
    for _, list in ipairs({ layout.prep or {}, layout.bag }) do for _, entry in ipairs(list) do prep[#prep + 1] = entry end end
  end
  local function lay(wanted, seen)
    local list = {}
    for place, candidates in ipairs(wanted or {}) do
      for _, c in ipairs(type(candidates) == "table" and candidates or { candidates }) do
        local macro, book, item = c:match("^macro:(.+)$"), c:match("^book:(.+)$"), c:match("^item:(.+)$")
        local racial = c:match("^racial:(.+)$")
        local entry
        if racial then
          -- "racial:react": the first racial of that kind in your spellbook (Data/Racials.lua) not placed yet
          for _, name in ipairs(ns.Racials and ns.Racials[racial] or {}) do
            local id = not seen[name] and has.book(name)
            if id then entry = { label = name, spell = id } break end
          end
        elseif item then
          -- "item:bandage": the best one of that kind in your bags
          local found = has.item and has.item(item)
          if found then entry = { label = found.name or item, item = found.id, kindOfItem = item } end
        elseif macro then
          if has.macro(macro) then entry = { label = macro, macro = macro } end
        elseif book then
          local id = has.book(book)
          if id then entry = { label = book, spell = id } end
        elseif s.spells[c] then
          entry = { label = s.spells[c].name, spell = s.spells[c].id }
        end
        if entry and not seen[entry.label] then
          seen[entry.label] = true
          local index = fixed and place or #list + 1
          entry.index = index <= 12 and index or nil
          list[#list + 1] = entry
          break
        end
      end
    end
    return list
  end
  local mains, now = mainBars(layout, profile.forms, s, order)
  local names, out, everywhere = {}, { forms = {} }, nil
  for form in pairs(mains) do if form ~= now then names[#names + 1] = form end end
  table.sort(names)
  table.insert(names, 1, now)   -- first: with room for one more macro it goes to the bar you see
  for _, form in ipairs(names) do
    local seen = {}
    local list = lay(mains[form], seen)
    if form == now then out.fight = list else out.forms[form] = list end
    for label in pairs(everywhere or {}) do if not seen[label] then everywhere[label] = nil end end
    everywhere = everywhere or seen
  end
  out.react, out.prep, out.bag = lay(layout.react, everywhere), lay(prep, everywhere), lay(bag, everywhere)
  return out
end

---------------------------------------------------------------------------
-- Macros a profile offers (built from the spells you know)
---------------------------------------------------------------------------

-- The spells a macro surely casts when its key is pressed with no modifier held:
-- a "/cast" clause without a [mod...] condition, and the #showtooltip spell.
-- A /castsequence step is left out, since which step comes next depends on the
-- presses before it. A modifier clause is left out because a key bound with Shift
-- (Shift+1, see C.shiftKeys) would always cast that clause instead.
-- Returns { [spell name] = true, or 1 when it is only cast at rank 1 }, names exactly as written (case and all).
function Engine.macroCasts(body)
  local casts = {}
  if type(body) ~= "string" then return casts end
  local function add(text)
    local low = text:find("(Rank 1)", 1, true) ~= nil
    text = text:gsub("%b[]", ""):gsub("%(Rank %d+%)", ""):gsub("^%s*!?", ""):gsub("%s+$", "")
    if text ~= "" and casts[text] ~= true then casts[text] = low and 1 or true end
  end
  local tips = {}   -- the picture of the button: only counts for what no line casts
  for line in body:gmatch("[^\r\n]+") do
    local tip = line:match("^%s*#showtooltip%s+(.+)$")
    local cast = line:match("^%s*/[cC][aA][sS][tT]%s+(.+)$")
    if tip and not tip:find("[", 1, true) and not tip:find(";", 1, true) then tips[#tips + 1] = tip:gsub("%s+$", "") end
    if cast then
      for clause in (cast .. ";"):gmatch("([^;]*);") do
        local held = false
        for cond in clause:gmatch("%b[]") do
          for token in cond:sub(2, -2):gmatch("[^,]+") do
            if token:match("^%s*mod") then held = true end
          end
        end
        if not held then add(clause) end
      end
    end
  end
  for _, tip in ipairs(tips) do if casts[tip] == nil then add(tip) end end
  return casts
end

-- Macros every class gets.
Engine.GENERIC_MACROS = {
  -- One key to rest: drinks and eats the best you carry. It rewrites itself
  -- when your bags change, so the button on your bar is always current.
  { name = "CC Rest", about = "Drinks and eats the best you carry.",
    why = "Two buttons in one, and it changes by itself when you carry something better.",
    body = function(s)
      local sup = s.journey and s.journey.supplies
      local best = sup and sup.best
      if not best then return nil end
      local lines = { "#showtooltip" }
      if s.usesMana and best.drink then lines[#lines + 1] = "/use item:" .. best.drink.id end
      if best.food and not (best.drink and best.food.id == best.drink.id and s.usesMana) then
        lines[#lines + 1] = "/use item:" .. best.food.id
      end
      if #lines == 1 then return nil end
      return table.concat(lines, "\n")
    end,
    was = function(_, now)
      now = now:gsub("%d+", "0")
      return now == "#showtooltip\n/use item:0" or now == "#showtooltip\n/use item:0\n/use item:0"
    end },
}

function Engine.macros(profile, s)
  local out = {}
  local function build(v)
    if type(v) ~= "function" then return v end
    local fine, result = pcall(v, s)
    return fine and result or nil
  end
  local defs = {}
  for _, def in ipairs(profile.macros or {}) do defs[#defs + 1] = def end
  for _, def in ipairs(Engine.GENERIC_MACROS) do defs[#defs + 1] = def end
  for _, def in ipairs(defs) do
    local body = build(def.body)
    if type(body) == "string" and body ~= "" and #body <= 255 then
      out[#out + 1] = { name = def.name, body = body, about = build(def.about) or "", why = build(def.why) or "",
        was = def.was and function(now)
          local fine, ours = pcall(def.was, s, now)
          return fine and ours == true
        end }
    end
  end
  return out
end
