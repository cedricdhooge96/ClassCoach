-- What goes on buttons and keys: the three bars, the smart key's steps and the ring that
-- follows it, and the macros. Part of the engine: the same rules as Core/Engine.lua.
local _, ns = ...
local Engine = ns.Engine
local text = Engine.text

---------------------------------------------------------------------------
-- The action bar a profile suggests
---------------------------------------------------------------------------

-- Three bars, each with one job, so a key always means the same kind of thing:
--   fight  the main bar: what you press during a fight, in the order you use it
--   react  Action Bar 2: emergencies, heals, interrupts, crowd control
--   prep   Action Bar 3: buffs, summons and other things for between fights
-- profile.bars = { fight = {...}, react = {...}, prep = {...} }: up to 12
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
Engine.BAR_GROUPS = { "fight", "react", "prep" }

-- Returns { fight = { { index, label, macro = name } | { index, label, spell = id } }, react = ..., prep = ... }.
-- index is the button on that bar (1-12). Nothing appears twice. An entry past
-- the twelfth has no index: a bar has 12 buttons, and button 13 would be the
-- first button of another bar (C.setupBar finds it a free button, or says no room).
function Engine.bars(profile, s, has, fixed)
  local layout = profile.bars or {}
  local out, seen = {}, {}
  for _, group in ipairs(Engine.BAR_GROUPS) do
    local list = {}
    for place, candidates in ipairs(group == "fight" and layout.forms and layout.forms[s.barForm] or layout[group] or {}) do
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
    out[group] = list
  end
  return out
end

---------------------------------------------------------------------------
-- The smart key's steps (see UI/Smart.lua)
---------------------------------------------------------------------------

-- The smart key is one /castsequence (see UI/Smart.lua). The game moves a cast
-- sequence on only when its spell really went off, so a cast that fails (out of
-- range, not ready, still casting) is simply pressed again: no step is skipped.
-- It is built from the fight plan: with a wand a whole fight (the pull, the wand,
-- each damage over time again as it runs out, the wand between); without one,
-- the pull and then your filler spell a few times. After the last entry the game
-- starts it over; the coach then shows when that first spell is due again.
-- profile.smart may adjust it:
--   pet    = true      every press also sends your demon at your target
--   attack = true      every press also starts your auto attack (melee classes); "Auto Shot": your shots
--   skip   = { ["Power Word: Shield"] = true }   spells that keep their own key
-- It may be a function(s): asked each time the key is loaded, so never in a fight.
-- has.shoot is how the wand is written in a sequence ("!Shoot" keeps it firing
-- when the game accepts that).
-- Returns { entries = { { key, label, text } }, sequence, macrotext, waits = does nothing before the fight }.
Engine.SMART_LIMIT = 255     -- what one macro may hold
Engine.SMART_RESET = "reset=target/combat"
-- The pull part of a plan: its buffs and totems, up to and with the first step on the enemy.
-- Where somebody else pulls (Engine.pullsHere) there is no step on the enemy: a
-- shock or a strike from you before that takes the enemy off the tank.
-- A spell with a cooldown (meta.cd) is never part of it: a /castsequence waits
-- on a step that is not ready, and a cooldown spent before the pull is lost to the fight.
-- Nor a change of form or stealth, here or on the smart key: in that form already the sequence would wait
-- on it for ever, or take you out of it.
local function pullPart(profile, plan, s)
  local part = {}
  for _, st in ipairs(plan) do
    if st.filler then break end
    local meta = profile.spells[st.key]
    local onEnemy = not Engine.quiet(profile, st.key)
    if onEnemy and s and not Engine.pullsHere(profile, s) then break end
    if not (meta and (meta.cd or meta.isForm)) then part[#part + 1] = st end
    if onEnemy then break end
  end
  return part
end
Engine.pullPart = pullPart

local function smartOf(profile, s)
  local smart = text(profile.smart, s)
  return type(smart) == "table" and smart or {}
end
Engine.smartOf = smartOf
-- A race's ability has a long cooldown, and a /castsequence would stand still on it.
local function ownKey(profile, smart, key)
  return smart.skip and smart.skip[key] or (profile.spells[key] or {}).racial
end

-- The line that starts your swings. A swing from hiding shows you to the enemy, and the strike that
-- needs stealth is lost.
local function swings(profile, s, when)
  for _, key in ipairs(profile.forms and profile.forms.stealth or {}) do
    if s:known(key) then when = when .. "nostealth," break end
  end
  return "/startattack [" .. when .. "@target,harm,nodead]"
end
-- What every press does besides its cast. In a group only in a fight: a swing or a pet would pull as
-- surely as a spell.
local function besides(profile, s, smart)
  local gate, lines = Engine.pullsHere(profile, s) and "" or "combat,", {}
  if smart.pet then lines[#lines + 1] = "/petattack [" .. gate .. "pet,@target,harm,nodead]" end
  if smart.attack == true then lines[#lines + 1] = swings(profile, s, gate) end
  return lines
end

-- `smart.pull` (a melee spec whose fight has more choices than one list can hold):
-- out of a fight the key walks the pull plan (shield, totems, the pull spell);
-- in a fight it only casts `smart.combat`, a spell that is always right to press
-- when it is ready (Stormstrike), never a totem and never a step that could
-- block the rest. The coach shows the other spells with their own keys. Of a list the first one you
-- know: with one name the key was empty for every level before that spell. `smart.with` goes off with the
-- same press: a line of its own, since a spell that takes no time does not hold up the next line.
--   /startattack [@target,harm,nodead]
--   /castsequence [nocombat] reset=target/combat Lightning Shield, Searing Totem, Lightning Bolt, Stormstrike
--   /cast [combat] Stormstrike
-- The sequence ends on the fight spell (or the pull spell again), so a second
-- press while the bolt flies does not start over at the totems.
local function pullSmartSteps(profile, s, smart)
  local entries = {}
  for _, st in ipairs(pullPart(profile, Engine.plan(profile, s), s)) do
    if s.spells[st.key] and not st.melee and not ownKey(profile, smart, st.key) then
      entries[#entries + 1] = { key = st.key, label = st.label, text = st.text or st.label }
    end
  end
  local combat
  local wanted = text(smart.combat, s)
  for _, key in ipairs(type(wanted) == "table" and wanted or { wanted }) do combat = combat or s.spells[key] and key end
  -- In a group the sequence ends on the last buff or totem: a fight spell as its
  -- last step would be cast at the enemy before the tank has it.
  local alone = Engine.pullsHere(profile, s)
  local tail = alone and (combat or (entries[#entries]
    and not Engine.quiet(profile, entries[#entries].key) and entries[#entries].key))
  if tail and s.spells[tail] then
    local last = entries[#entries]
    local text = (not combat and last and last.key == tail) and last.text or s.spells[tail].name
    entries[#entries + 1] = { key = tail, label = s.spells[tail].name, text = text }
  end
  if #entries == 0 and not combat then return { entries = {} } end
  local lines = besides(profile, s, smart)
  local sequence
  if #entries > 0 then
    local texts = {}
    for i, e in ipairs(entries) do texts[i] = e.text end
    sequence = Engine.SMART_RESET .. " " .. table.concat(texts, ", ")
    lines[#lines + 1] = "/castsequence [nocombat] " .. sequence
  end
  local fight
  if combat then
    fight = { key = combat, label = s.spells[combat].name, text = s.spells[combat].name }
    local with = text(smart.with, s)
    if with and with ~= combat and s.spells[with] then
      fight.with = s.spells[with].name
      lines[#lines + 1] = "/cast [combat] " .. fight.with
    end
    lines[#lines + 1] = "/cast [combat] " .. fight.text
  end
  local macrotext = table.concat(lines, "\n")
  if #macrotext > Engine.SMART_LIMIT then return { entries = {} } end
  -- With nothing to do before the pull the key still holds the fight spell; with no
  -- sequence the coach does not follow the key and shows each spell's own key.
  return { entries = entries, sequence = sequence, macrotext = macrotext, combat = fight }
end

function Engine.smartSteps(profile, s, has)
  local smart = smartOf(profile, s)
  if smart.pull then return pullSmartSteps(profile, s, smart) end
  local entries, filler = {}, nil
  local function entry(key, label)
    local text = label
    if key == "Shoot" and has.shoot then text = has.shoot end
    return { key = key, label = label, text = text }
  end
  for i, st in ipairs(Engine.timeline(profile, s)) do
    local meta = profile.spells[st.key]
    -- Life Tap and the like are for when the fight needs them: the coach says so, with their own key
    -- A form, or a strike from stealth: the list starts over in the fight, and would stand still on it.
    local own = meta and (meta.isForm or meta.stealth or i > 1 and meta.restores)
    if not st.melee and s.spells[st.key] and st.key ~= smart.attack and not ownKey(profile, smart, st.key) and not own then
      local prev = entries[#entries]
      if not (prev and prev.key == st.key and st.filler) then entries[#entries + 1] = entry(st.key, st.label) end
      if st.filler then filler = st.key end
    end
  end
  -- a spell you cast again and again at the end (no wand): a few times, so the key keeps casting it
  local finish = filler and not (profile.spells[filler] and profile.spells[filler].auto) and filler
  if finish then
    if entries[#entries] and entries[#entries].key == finish then entries[#entries] = nil end
    for _ = 1, 4 do entries[#entries + 1] = entry(finish, s.spells[finish].name) end
  end
  -- In a group a key that attacks does nothing before you are in the fight: it would pull, and a
  -- macro cannot see whether the tank already has the enemy. You start with the spell's own
  -- key, as the ring says; from then on this key walks the fight.
  local grouped, waits = not Engine.pullsHere(profile, s), false
  for _, e in ipairs(grouped and entries or {}) do waits = waits or not Engine.quiet(profile, e.key) end
  local lines = besides(profile, s, smart)
  -- Your shots go on beside your casts, so they are a line and no step: with the "!" a second press does not
  -- stop them, but the game does not move a sequence on for it either. Last, so that it holds up nothing;
  -- and not before a pull with something better (the pet needs its head start).
  local shot, shots = s.spells[smart.attack], nil
  if shot then
    local pulls = false
    for _, e in ipairs(entries) do pulls = pulls or not Engine.quiet(profile, e.key) end
    shots = "/cast [" .. ((pulls or grouped) and "combat," or "") .. "@target,harm,nodead] !" .. shot.name
  end
  if #entries == 0 and shots then
    lines[#lines + 1] = shots
    return { entries = {}, macrotext = table.concat(lines, "\n"), combat = { key = smart.attack, label = shot.name, text = "!" .. shot.name } }
  end
  local function build()
    local texts = {}
    for i, e in ipairs(entries) do texts[i] = e.text end
    local sequence = Engine.SMART_RESET .. " " .. table.concat(texts, ", ")
    local all = {}
    for _, l in ipairs(lines) do all[#all + 1] = l end
    all[#all + 1] = "/castsequence " .. (waits and "[combat] " or "") .. sequence
    all[#all + 1] = shots
    return sequence, table.concat(all, "\n")
  end
  local sequence, macrotext = build()
  -- Cut short, by the length of a macro or of the plan. Then not in the middle of a round: after
  -- its last step the key starts over, on spells that are still ticking.
  local function cut() entries[#entries] = nil; sequence, macrotext = build() end
  while #macrotext > Engine.SMART_LIMIT and #entries > 1 do cut() end
  local lasting = false   -- a step to end on: the wand, or a spell you can cast again and again
  for _, e in ipairs(entries) do lasting = lasting or not (profile.spells[e.key] or {}).debuff end
  while lasting and profile.spells[entries[#entries].key] and profile.spells[entries[#entries].key].debuff do cut() end
  if #entries == 0 then return { entries = {} } end
  return { entries = entries, sequence = sequence, macrotext = macrotext, waits = waits }
end

---------------------------------------------------------------------------
-- The stepper follows the smart key
---------------------------------------------------------------------------

-- The coach and the smart key must say the same thing. The key walks a fixed
-- list (the game lets nothing change it during a fight), so while you use it
-- the coach shows the key's own steps, in the key's order, with the real
-- timers of this enemy. The coach only takes over, with another key, when the
-- key's step cannot be right: the last cast was resisted, this is an enemy you
-- have not touched while the key stands further on in its list, the spell is not
-- usable now (mana, cooldown, immune), or a spell that is not on the key is
-- needed (Life Tap on low mana).
--   chain  the coach's own steps (1 = now)
--   keySteps, at  the key's steps (Smart.steps) and the step its next press casts
--   fresh  true when nothing of yours is on this enemy yet
-- Returns the chain to show (the coach's own when it takes over) and whether it follows the key.
function Engine.followKey(profile, s, chain, keySteps, at, fresh, max)
  local now = chain[1]
  -- What you are casting now is done with: the key moves on when it goes off.
  local c = s.casting
  if keySteps and at and c and not c.channel and keySteps[at] and keySteps[at].key == c.key then
    at, fresh = at % #keySteps + 1, false
  end
  local K = keySteps and at and keySteps[at]
  if not now or not K or not K.key or now.retry or now.stop or now.channel or now.interrupt then return chain, false end
  if fresh and at > 1 then return chain, false end      -- a new enemy: its first spell comes first, with its own key
  local onKey = {}
  for _, st in ipairs(keySteps) do if st.key then onKey[st.key] = true end end
  local function asStep(st, inSeconds)
    local sp = s.spells[st.key]
    if not sp then return nil end
    local meta = profile.spells[st.key]
    local low = st.text and st.text:find("(Rank 1)", 1, true) and st.text or nil
    return { key = st.key, label = sp.name, icon = sp.icon, keybind = s.keys and s.keys[low or sp.name], rank = low and 1, text = low,
      filler = meta and meta.auto or nil, inSeconds = inSeconds }
  end
  local function leftOn(key)
    local meta = profile.spells[key]
    if not (meta and (meta.debuff or meta.mark)) or not s.target or not s.target.exists then return 0 end
    return s:debuffLeft(key) or 0
  end
  local function canCast(key)
    if not s.spells[key] or s:immune(key) then return false end
    if key ~= now.key and s:inRange(key) == false then return false end   -- the coach has one that reaches
    local meta = profile.spells[key]
    if meta and meta.auto then return true end
    return s:ready(key) ~= false and s:usable(key) ~= false
  end
  local kMeta = profile.spells[K.key]
  local kFiller = kMeta and kMeta.auto
  local first, from
  if kFiller then
    -- The key is on the wand. When the coach wants the spell right after it
    -- on the key, the wand step comes first (one press), then that spell.
    local after = keySteps[at + 1]
    if not now.filler and not (after and after.key == now.key) then return chain, false end
    if now.filler then
      first = now
    else
      first = asStep(K)
      if not first then return chain, false end
      first.why = "Next on your smart key: the wand, then " .. now.label .. "."
    end
    from = at + 1
  else
    if not canCast(K.key) then return chain, false end
    local left = leftOn(K.key)
    if left > 0.5 then
      -- the key's next spell is still ticking: wait (the coach's filler), it is next. Unless another one
      -- runs out before it: then you cast with the spells' own keys, and this one stayed behind.
      if not now.filler or chain[2] and chain[2].key ~= K.key then return chain, false end
      first, from = now, at
    else
      -- the key's spell is due. The coach only overrides with a spell the key does not hold.
      if not now.filler and not onKey[now.key] then return chain, false end
      -- a spell that does not tick (a pull spell the sequence came back round to) that
      -- the coach does not want now: don't press the key, keep on with the filler. The same for
      -- a buff or totem that is up because you cast it with its own key: the key does not know.
      if (now.filler or Engine.quiet(profile, K.key)) and not (kMeta and kMeta.debuff) then
        local wanted = false
        for _, st in ipairs(chain) do if st.key == K.key then wanted = true end end
        if not wanted then return chain, false end
      end
      first = asStep(K)
      if not first then return chain, false end
      if now.key == K.key then first.why, first.tooFar = now.why, now.tooFar else first.why = first.label .. ": next on your smart key." end
      from = at + 1
    end
  end
  local out, seen = { first }, {}
  for i = from, #keySteps do
    if #out >= (max or 3) then break end
    local st = keySteps[i]
    if st.key and not (i == from and first.key == st.key and first.filler) then
      local wait = not seen[st.key] and leftOn(st.key) or 0
      seen[st.key] = true
      local step = asStep(st, wait > 0.5 and wait or nil)
      if step then out[#out + 1] = step end
    end
  end
  return out, true
end

---------------------------------------------------------------------------
-- Macros a profile offers (built from the spells you know)
---------------------------------------------------------------------------

-- The spells a macro surely casts when its key is pressed with no modifier held:
-- a "/cast" clause without a [mod...] condition, and the #showtooltip spell.
-- A /castsequence step is left out, since which step comes next depends on the
-- presses before it. A modifier clause is left out because a key bound with Shift
-- (Shift+1, freed by /coach pages) would always cast that clause instead.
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
  { name = "CC Rest", about = "Drinks and eats the best you carry, in one press.",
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
      out[#out + 1] = { name = def.name, body = body, about = build(def.about), keepOnly = def.keepOnly }
    end
  end
  return out
end
