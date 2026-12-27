-- Every level 1-60: only suggest what the character has at that level.
local T = ...
local M = T.M
local check, load, tick, cast, target, missing, journeyNow, journey, errors, nextText = T.check, T.load, T.tick, T.cast, T.target, T.missing, T.journeyNow, T.journey, T.errors, T.nextText

local CLASSES = {
  WARLOCK = { name = "Warlock", wand = true, pet = true, learn = {
    ["Shadow Bolt"] = 1, ["Demon Skin"] = 1, ["Immolate"] = 1, ["Summon Imp"] = 1, ["Shoot"] = 1, ["Corruption"] = 4,
    ["Life Tap"] = 6, ["Bane of Agony"] = 8, ["Fear"] = 8, ["Drain Soul"] = 10, ["Summon Voidwalker"] = 10,
    ["Drain Life"] = 14, ["Demon Armor"] = 20, ["Curse of the Elements"] = 20, ["Summon Succubus"] = 20,
    ["Summon Felhunter"] = 30, ["Siphon Life"] = 37, ["Wrack"] = 47 } },
  SHAMAN = { name = "Shaman", learn = {
    ["Lightning Bolt"] = 1, ["Rockbiter Weapon"] = 1, ["Healing Wave"] = 1, ["Earth Shock"] = 4, ["Stoneskin Totem"] = 4,
    ["Lightning Shield"] = 8, ["Flame Shock"] = 10, ["Searing Totem"] = 10, ["Flametongue Weapon"] = 10,
    ["Strength of Earth Totem"] = 10, ["Frost Shock"] = 20, ["Lesser Healing Wave"] = 20, ["Healing Stream Totem"] = 20,
    ["Stormstrike"] = 25, ["Mana Spring Totem"] = 26, ["Windfury Weapon"] = 30, ["Reincarnation"] = 30,
    ["Windfury Totem"] = 32, ["Chain Heal"] = 40, ["Rage of the Farseer"] = 40,
    ["Earthbind Totem"] = 6, ["Stoneclaw Totem"] = 8, ["Fire Nova"] = 12, ["Frostbrand Weapon"] = 20, ["Ghost Wolf"] = 20,
    ["Totemic Recall"] = 20, ["Call of the Elements"] = 20, ["Magma Totem"] = 26, ["Flametongue Totem"] = 28,
    ["Grounding Totem"] = 30, ["Chain Lightning"] = 32, ["Grace of Air Totem"] = 42,
    ["Water Shield"] = 46 } },   -- Water Shield: the Enhancement build's talent at 46
  MAGE = { name = "Mage", wand = true, learn = {
    ["Fireball"] = 1, ["Frost Armor"] = 1, ["Arcane Intellect"] = 1, ["Shoot"] = 1, ["Frostbolt"] = 4, ["Conjure Water"] = 4,
    ["Fire Blast"] = 6, ["Conjure Food"] = 6, ["Arcane Missiles"] = 8, ["Frost Nova"] = 10, ["Arcane Blast"] = 20,
    ["Evocation"] = 20, ["Arcane Wrath"] = 27, ["Mana Gems"] = 28, ["Conjure Mana Agate"] = 28, ["Ice Armor"] = 30,
    ["Mage Armor"] = 34, ["Conjure Mana Jade"] = 38, ["Arcane Power"] = 42, ["Conjure Mana Citrine"] = 48,
    ["Pyroblast"] = 57, ["Conjure Mana Ruby"] = 58 } },   -- talent spells at the level the build's link takes them
  PALADIN = { name = "Paladin", melee = true, learn = {
    ["Seal of Righteousness"] = 1, ["Devotion Aura"] = 1, ["Holy Light"] = 1, ["Judgement"] = 4, ["Blessing of Might"] = 4,
    ["Seal of the Crusader"] = 6, ["Holy Strike"] = 6, ["Divine Protection"] = 6, ["Hammer of Justice"] = 8,
    ["Lay on Hands"] = 10, ["Blessing of Protection"] = 10, ["Blessing of Wisdom"] = 14, ["Retribution Aura"] = 16,
    ["Blessing of Freedom"] = 18, ["Consecration"] = 20, ["Exorcism"] = 20, ["Flash of Light"] = 20,
    ["Blessing of Kings"] = 20, ["Seal of Command"] = 22, ["Repentance"] = 33, ["Divine Shield"] = 34,
    ["Seal of Wisdom"] = 38, ["Hammer of Wrath"] = 44, ["Holy Wrath"] = 50 } },   -- talent spells at the level the build's link takes them
  PRIEST = { name = "Priest", wand = true, learn = {
    ["Smite"] = 1, ["Lesser Heal"] = 1, ["Power Word: Fortitude"] = 1, ["Shoot"] = 1, ["Shadow Word: Pain"] = 4,
    ["Power Word: Shield"] = 6, ["Renew"] = 8, ["Mind Blast"] = 10, ["Inner Fire"] = 12, ["Flash Heal"] = 20,
    ["Holy Fire"] = 20, ["Penance"] = 30 } },
}
local WANT = T.sweep
local def = CLASSES[WANT]
M.player({ class = WANT, className = def.name, level = 1, spells = {}, book = {} })
local ns = load()
local profile = ns.C.profile
check(WANT .. " has a profile", profile.class == WANT, profile.class)
for key in pairs(def.learn) do check(WANT .. " test knows " .. key, profile.spells[key] ~= nil) end
for key in pairs(profile.spells) do
  -- Restoration's talent spells: never in the Enhancement book this sweep uses
  local otherSpec = { ["Summon Incubus"] = true, ["Riptide"] = true, ["Nature's Swiftness"] = true, ["Mana Tide Totem"] = true,
    ["Holy Shock"] = true }   -- the Shockadin build's talent
  if not otherSpec[key] and not profile.spells[key].racial then check(WANT .. " learn level for " .. key, def.learn[key] ~= nil) end
end
local idOf, fake = {}, 90000
for key, meta in pairs(profile.spells) do
  fake = fake + 1
  idOf[key] = meta.ids and meta.ids[1] or fake
end

local samples = {}
local ringNamed   -- what look() saw the ring name, for the bar coverage check
local function setup(level, opts)
  local spells, book = {}, {}
  for key, at in pairs(def.learn) do
    if level >= at and not (opts.noImp and key == "Summon Imp") and key ~= opts.skip then
      spells[idOf[key]] = { name = key, cost = (key == "Shoot" or key == "Life Tap") and 0 or 20 }
      book[#book + 1] = idOf[key]
    end
  end
  M.player({ class = WANT, className = def.name, level = level, mana = opts.mana, maxMana = 300, spells = spells, book = book,
    equipped = opts.wand and { [18] = 5240 } or {}, pet = opts.pet and {} or nil })
  M.P.buffs = { ["Well Fed"] = true }
  M.fire("PLAYER_LEVEL_UP", level); M.fire("SPELLS_CHANGED"); M.fire("PLAYER_EQUIPMENT_CHANGED"); M.advance(1)
  ns.Panel.msgUntil = nil
  return spells
end
local function look(level, opts, spells, where)
  local f = tick(ns)
  local tag = ("%s L%d %s wand=%s pet=%s mana=%d"):format(WANT, level, where, tostring(opts.wand), tostring(opts.pet), opts.mana)
  local shown = { f.name.text, f.why.text, f.status.text, nextText(f), f.dots.text, journeyNow(ns), missing(ns) }
  for _, s in ipairs(f.missing) do if s.shown and rawget(s, "spell") then shown[#shown + 1] = rawget(s, "spell") end end
  for key in pairs(profile.spells) do
    if not spells[idOf[key]] then
      for _, t in ipairs(shown) do
        if type(t) ~= "string" then error(tag .. ": a shown value is a " .. type(t)) end
        if t:find(key, 1, true) then check(tag .. ": mentions " .. key .. " before it is learned", false, t) end
      end
    end
  end
  if not opts.pet and def.pet then
    check(tag .. ": no demon talk without one", not (f.why.text:find("demon") or nextText(f):find("demon")), f.why.text)
  end
  if not opts.wand then
    check(tag .. ": no Shoot without a wand", f.name.text ~= "Shoot" and not nextText(f):find("Shoot"), f.name.text)
  end
  check(tag .. ": no error", ns.C.lastError == nil, ns.C.lastError)
  if ringNamed then
    ringNamed[f.name.text] = true
    for _, u in ipairs(f.upcoming) do if u.shown and rawget(u, "title") then ringNamed[rawget(u, "title")] = true end end
    for _, m in ipairs(f.missing) do if m.shown and rawget(m, "spell") then ringNamed[rawget(m, "spell")] = true end end
  end
  return f
end

-- The smart key at every level: one /castsequence of spells you know, in the coach's
-- order, that fits one macro; it never ends on a spell you should not keep casting.
local smartSeen = {}
local function smartKey(level, opts, spells)
  local s = ns.C.lastState
  local made = {}
  for _, m in ipairs(ns.Engine.macros(profile, s)) do made[m.name] = true end
  -- a melee class with its Seal still up and nothing to open with (a Paladin before Judgement) just walks in
  local walksIn = def.melee and level < 4
  check(("%s L%d: the pull macro fits the game's 255 characters"):format(WANT, level), made["CC Pull"] == true or walksIn)
  for _, shoot in ipairs({ "!Shoot", "Shoot" }) do   -- as this client writes a wand that keeps firing, or not
    local built = ns.Engine.smartSteps(profile, s, { shoot = shoot })
    local steps = built.entries
    local tag = ("%s L%d smart key, %s, wand=%s pet=%s"):format(WANT, level, shoot, tostring(opts.wand), tostring(opts.pet))
    local names = {}
    for i, st in ipairs(steps) do
      names[i] = st.text
      local known = false
      for _, sp in pairs(spells) do if sp.name == st.label then known = true end end
      check(tag .. ": step " .. i .. " is a spell you know", known, st.label)
    end
    local line = table.concat(names, " > ")
    if built.macrotext then
      check(tag .. ": it fits one macro", #built.macrotext <= 255, #built.macrotext .. " " .. built.macrotext)
      check(tag .. ": the coach reads the same sequence the key runs", built.macrotext:find("/castsequence " .. built.sequence, 1, true) ~= nil
        or built.macrotext:find("/castsequence [nocombat] " .. built.sequence, 1, true) ~= nil, built.macrotext)
      if built.combat then
        -- a key that only walks the pull out of a fight: in a fight one spell, never a totem or a buff
        local meta = profile.spells[built.combat.key]
        check(tag .. ": in a fight the key casts one spell that is not a totem or a buff", not (meta and (meta.totem or meta.self))
          and built.macrotext:find("/cast [combat] " .. built.combat.text, 1, true) ~= nil, built.macrotext)
      end
    end
    local last = steps[#steps]
    if last and #steps > 1 then
      local meta = profile.spells[last.key]
      check(tag .. ": it does not end on a damage-over-time spell", not (meta and meta.debuff), line)
      if opts.wand then
        -- a class that keeps casting at full mana (the Priest's Smite) ends on that spell
        check(tag .. ": with a wand it ends on the wand, or on the spell the coach casts at full mana",
          last.key == "Shoot" or not (meta and meta.debuff), line)
      end
    end
    if next(spells) and opts.wand then check(tag .. ": it has steps", #steps >= 1, line) end
    smartSeen[line] = smartSeen[line] or level
  end
end

-- The bars at every level: what you know sits side by side from button 1, and
-- the fixed-buttons setting shows the same entries in the same order, each on its own button.
local function barLayout(level, spells)
  local s = ns.C.lastState
  local has = { macro = function() return true end, book = function() return nil end, item = function() return nil end }
  local packed, fixed = ns.Engine.bars(profile, s, has), ns.Engine.bars(profile, s, has, true)
  for _, group in ipairs(ns.Engine.BAR_GROUPS) do
    local tag = ("%s L%d %s bar"):format(WANT, level, group)
    local gapless, same, rising, known = #packed[group] <= 12, #packed[group] == #fixed[group], true, true
    for i, e in ipairs(packed[group]) do
      if e.index ~= i then gapless = false end
      local other = fixed[group][i]
      if not other or other.label ~= e.label then same = false end
      if other and (not other.index or other.index < i or (i > 1 and other.index <= (fixed[group][i - 1].index or 0))) then rising = false end
      if e.spell and not spells[e.spell] then known = false end
    end
    check(tag .. ": no gaps", gapless)
    check(tag .. ": fixed buttons hold the same entries in the same order", same and rising)
    check(tag .. ": only spells you know", known)
  end
end

-- The macros the player gets: no modifier clause (a key bound with Shift would
-- always cast it), and a CC Pull that is one fixed press, whatever the mana or group.
local pullBody = {}
local function macroRules(level, opts, variant)
  local s = ns.C.lastState
  local tag = ("%s L%d wand=%s pet=%s mana=%d %s"):format(WANT, level, tostring(opts.wand), tostring(opts.pet), opts.mana, variant)
  local pull
  for _, m in ipairs(ns.Engine.macros(profile, s)) do
    check(tag .. ": " .. m.name .. " has no modifier clause", not m.body:find("[mod", 1, true) and not m.body:find("[nomod", 1, true), m.body)
    if m.name == "CC Pull" then pull = m.body end
  end
  if pull then check(tag .. ": CC Pull is no cast sequence", not pull:find("/castsequence", 1, true), pull) end
  if WANT == "SHAMAN" and level >= 20 then
    local heal
    for _, m in ipairs(ns.Engine.macros(profile, s)) do if m.name == "CC Heal" then heal = m.body end end
    check(tag .. ": CC Heal is the one plain heal on yourself", heal == "#showtooltip\n/cast [@player] Lesser Healing Wave", tostring(heal))
  end
  -- a retired macro (keepOnly) is only ever rewritten where the player still has one
  if variant == "solo" and opts.mana == 300 then
    SlashCmdList.CLASSCOACH("macros")
    for _, m in ipairs(ns.Engine.macros(profile, s)) do
      if m.keepOnly then check(tag .. ": /coach macros does not make the retired " .. m.name, GetMacroIndexByName(m.name) == 0) end
    end
  end
  local key = ("%d %s %s"):format(level, tostring(opts.wand), tostring(opts.pet))
  if pullBody[key] == nil then pullBody[key] = pull or false
  else check(tag .. ": CC Pull is the same at full mana, low mana and in a group", pullBody[key] == (pull or false), tostring(pull) .. " / " .. tostring(pullBody[key])) end
  -- the pull part: never a cooldown spell, and in a group nothing on the enemy
  for _, st in ipairs(ns.Engine.pullPart(profile, ns.Engine.plan(profile, s), s)) do
    local meta = profile.spells[st.key]
    check(tag .. ": the pull part holds no cooldown spell", not (meta and meta.cd), st.key)
    if s.inGroup then check(tag .. ": in a group the pull part holds no step on the enemy", meta ~= nil and (meta.totem or meta.self), st.key) end
  end
  -- the smart key's /castsequence: a cooldown spell would stall it until ready
  local built = ns.Engine.smartSteps(profile, s, { shoot = "!Shoot" })
  -- Only the key that walks the pull (profile.smart.pull) is held to this. Its last
  -- step may be the fight spell: [nocombat] never casts it, it parks the sequence
  -- so a second press while the bolt flies does not start over at the totems.
  -- The fight-long key (the other profiles) still holds Mind Blast, Judgement,
  -- Fire Blast and the like: dropping them left the Paladin's key swapping Seals
  -- on every press, so that needs a design decision, not a filter.
  if s.inGroup and built.macrotext then
    for line in built.macrotext:gmatch("[^\n]+") do
      if line:find("^/startattack") then
        check(tag .. ": in a group the smart key starts no auto attack before the fight", line:find("[combat,", 1, true) ~= nil, line)
      end
    end
  end
  local walksPull = (profile.smart or {}).pull
  for i, e in ipairs(walksPull and built.entries or {}) do
    local meta = profile.spells[e.key]
    local parks = i == #built.entries and built.combat and e.key == built.combat.key
    check(tag .. ": the pull key's sequence holds no cooldown spell", parks or not (meta and meta.cd), e.key .. " in " .. tostring(built.sequence))
    if s.inGroup and (profile.smart or {}).pull then
      check(tag .. ": in a group the smart key casts nothing on the enemy before the fight", meta ~= nil and (meta.totem or meta.self), e.key)
    end
  end
end

-- What the ring names must be somewhere you can press it: on the bar plan, or cast by
-- a macro on it (by the same rule that lends that macro's key).
local RING_ALLOW = {
  Melee = "auto attack: no spell, the coach shows it as walking in and swinging",
  Ready = "the ring's idle word, not a spell",
}
-- noMacros: the automatic bar fill makes no macro, so every ring spell needs a plain entry too
local function ringOnBars(level, opts, noMacros)
  local s = ns.C.lastState
  local tag = ("%s L%d wand=%s pet=%s mana=%d%s"):format(WANT, level, tostring(opts.wand), tostring(opts.pet), opts.mana, noMacros and " no macros" or "")
  local bodies = {}
  for _, m in ipairs(noMacros and {} or ns.Engine.macros(profile, s)) do if not m.keepOnly then bodies[m.name] = m.body end end
  local byName = {}
  for _, sp in pairs(s.spells) do if type(sp) == "table" and sp.name then byName[sp.name] = sp.id end end
  local has = { macro = function(name) return bodies[name] ~= nil end, item = function() return nil end,
    book = function(name) return byName[name] end }
  local covered = {}
  for _, group in ipairs(ns.Engine.BAR_GROUPS) do
    for _, e in ipairs(ns.Engine.bars(profile, s, has)[group]) do
      if e.index then
        if e.spell then covered[e.label] = true end
        if e.macro then for name in pairs(ns.Engine.macroCasts(bodies[e.macro])) do covered[name] = true end end
      end
    end
  end
  for name in pairs(ringNamed) do
    if name ~= "" and not RING_ALLOW[name] and byName[name] then
      check(tag .. ": the ring names " .. name .. ", and it has a button on the coach's bars", covered[name] == true, name)
    end
  end
end

for level = 1, 60 do
  for _, wand in ipairs(def.wand and { false, true } or { false }) do
    for _, pet in ipairs(def.pet and { false, true } or { false }) do
      for _, mana in ipairs({ 300, 120, 30 }) do
        local opts = { wand = wand and level >= 5, pet = pet, mana = mana, noImp = def.pet and not pet and level < 10 }
        local spells = setup(level, opts)
        ringNamed = {}
        local f = look(level, opts, spells, "idle")
        if mana == 300 then smartKey(level, opts, spells); barLayout(level, spells) end
        macroRules(level, opts, "solo")
        if mana == 300 then
          M.P.group = true; tick(ns)
          macroRules(level, opts, "in a group")
          M.P.group = nil; tick(ns)
        end
        check(("%s L%d: a pull plan is shown"):format(WANT, level), ns.C.lastView.planning == true and f.name.text ~= "" and f.name.text ~= "Ready"
          and (f.chainLabel.text == "your pull plan" or not f.upcoming[1].shown), f.name.text)
        if opts.noImp then
          check(("%s L%d: points at the Imp quest, not at a missing demon"):format(WANT, level),
            journey(ns):find("No Imp yet") ~= nil and not missing(ns):find("No demon"), journey(ns) .. " / " .. missing(ns))
        end
        target({ name = "Boar", level = level, hostile = true, guid = ("Creature-%d-%s-%s-%d"):format(level, tostring(wand), tostring(pet), mana) })
        f = look(level, opts, spells, "pull")
        if mana == 300 then
          check(("%s L%d: pulls with a spell, not melee"):format(WANT, level), f.name.text ~= "Melee" or (def.melee and level < 4), f.name.text)
        end
        local line = { f.name.text }
        M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
        local reachedFiller = false
        for _ = 1, 5 do
          local id
          for key in pairs(profile.spells) do if key == f.name.text then id = idOf[key] end end
          if id then cast(id) end
          M.advance(1.5)
          f = look(level, opts, spells, "fight")
          line[#line + 1] = f.name.text
          if f.name.text == "Melee" or f.name.text == "Shoot" then reachedFiller = true break end
          if not id then break end
        end
        M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
        target(nil)
        ringOnBars(level, opts)
        ringOnBars(level, opts, true)
        ringNamed = nil
        if mana == 300 then samples[#samples + 1] = ("L%-2d wand=%-5s pet=%-5s  %s"):format(level, tostring(opts.wand), tostring(pet), table.concat(line, " > ")) end
      end
    end
  end
end
if WANT == "WARLOCK" then
  setup(4, { mana = 300, pet = true, skip = "Corruption" })
  local f = tick(ns)
  check("trainer reminder for an unlearned spell", journey(ns):find("Not trained: Corruption") ~= nil, journey(ns))
  check("and it is not suggested", not nextText(f):find("Corruption"), nextText(f))
  setup(12, { mana = 60, pet = true })
  f = tick(ns)
  check("low mana out of combat: Life Tap icon and hint", missing(ns):find("Mana 20%%") ~= nil and f.missing[2].spell == "Life Tap" and f.missing[2].badgeText.text == "20" and f.missing[2].hint:find("Life Tap") ~= nil, missing(ns) .. " / " .. tostring(f.missing[2].spell))
end
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
if os.getenv("SWEEP_PRINT") == "yes" then
  local lines = {}
  for line, level in pairs(smartSeen) do lines[#lines + 1] = ("%s smart L%02d+  %s"):format(WANT, level, line) end
  table.sort(lines)
  for _, l in ipairs(lines) do print_real(l) end
  local last = {}
  for _, l in ipairs(samples) do
    local variant, body = l:sub(5, 26), l:sub(27)
    if last[variant] ~= body then print_real(WANT .. " " .. l) end
    last[variant] = body
  end
end
