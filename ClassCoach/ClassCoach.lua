-- Start-up, events and the update loop. The bars, the demo and /coach are in Game/.
-- This file glues the game (API) to the engine and the panel.
local ADDON, ns = ...
local API, Mana, Tracker, Engine, Profiles = ns.API, ns.Mana, ns.Tracker, ns.Engine, ns.Profiles

-- Every option and its default lives in UI/Options.lua.
local KILL_SAMPLES = 5   -- fights needed before the "enemy nearly dead" guess is used
local KILL_KEEP = 7      -- the usual kill time is the middle one of your last this many

local C = { totemTimes = {} }   -- runtime state
ns.C = C

local function say(text) print("|cff8fc7ffClassCoach:|r " .. text) end
ns.say = say

-- Notes a problem in the saved log (see /coach debug). The same problem
-- repeating is counted, not stored again, so the log can never flood.
local lastLogged, repeats = nil, 0
local function keep(db, line)
  db.log[#db.log + 1] = line
  while #db.log > 100 do table.remove(db.log, 1) end
end
local function log(fmt, ...)
  local db = ClassCoachDB
  if type(db) ~= "table" then return end
  if type(db.log) ~= "table" then db.log = {} end
  local ok, line = pcall(string.format, fmt, ...)
  line = ok and line or tostring(fmt)
  if #line > 400 then line = line:sub(1, 400) .. "..." end
  if line == lastLogged then
    repeats = repeats + 1
    if repeats == 10 or repeats == 100 or repeats == 1000 then
      keep(db, ("  (the line above has now happened %d times)"):format(repeats))
    end
    return
  end
  lastLogged, repeats = line, 1
  if ns.Trace then pcall(ns.Trace.add, "log", "%s", line) end
  local timed, stamp = pcall(date, "%H:%M:%S")
  keep(db, ((timed and type(stamp) == "string") and stamp or "") .. " " .. line)
end
API.log = log

-- Runs something of ours so that it can never raise an error in the game.
local function safely(what, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then log("%s: %s", what, tostring(err)) end
  return ok, err
end
ns.safely = safely

---------------------------------------------------------------------------
-- Profile and spell scanning
---------------------------------------------------------------------------

local buildsFor   -- below, with the talents

local function chooseProfile()
  local class = API.classToken() or "ANY"
  C.class = class
  local choice = ClassCoachCharDB.specChoice
  C.specSeen = choice
  local have = API.talents()
  for _, t in ipairs(have and have.list or {}) do t.rank = t.bought end   -- not a point you clicked and may undo
  -- After a respec every spec ties, and the old one would win it at the moment you pick your new points.
  if have and have.spent == 0 then ClassCoachCharDB.specUsed = nil end
  local profile, why = Profiles.choose(class, choice ~= "auto" and choice or nil,
    have and function(p) return Engine.pointsOutside(buildsFor(p), have) end, ClassCoachCharDB.specUsed)
  if profile ~= C.profile then C.manaLevel = nil end
  C.profile, C.profileWhy = profile, why
  C.weaponSpells = {}   -- the spells of the choices about your weapons
  for _, family in ipairs(profile.choices) do
    if family.kind == "weapon" or family.kind == "offhand" then
      for _, key in ipairs(family.of) do C.weaponSpells[key] = true end
    end
  end
  C.talentsUnread = have == nil and #Profiles.forClass(class) > 1
  if why == "talents" then ClassCoachCharDB.specUsed = profile.spec end
end

-- Shows each spell with the picture the game shows for it (see API.iconFor).
local function refreshIcons()
  for _, sp in pairs(C.spells or {}) do
    sp.icon = API.iconFor(sp.name, sp.id) or sp.icon
  end
end

local function rescan()
  if API.inCombat() and C.spells then C.rescanDue = true return end   -- the first scan only reads: also after a /reload in a fight
  C.rescanDue = false
  local profile = C.profile
  local book = API.scanSpellbook()
  local spells, idToKey, costById = {}, {}, {}
  local before = C.costById or {}   -- a scan while a cast is free sees no cost at all
  for key, spec in pairs(profile.spells) do
    for _, id in ipairs(spec.ids or {}) do idToKey[id] = key end
    local sp = API.resolveSpell(spec, book)
    if sp then
      sp.cost, sp.lowestCost = sp.cost or before[sp.id] or nil, sp.lowestCost or before[sp.lowest] or nil
      if type(spec.debuff) == "number" then sp.duration = API.dotDuration(sp.id) or spec.debuff end
      spells[key] = sp
      idToKey[sp.id] = key
      idToKey[sp.lowest] = key
      costById[sp.id] = sp.cost
      costById[sp.lowest] = sp.lowestCost
      for _, id in ipairs(spec.ids or {}) do
        if costById[id] == nil then costById[id] = API.cost(id) end
      end
    end
  end
  -- Mana probes: every known spell with a different mana cost.
  local probes, seen = {}, {}
  for _, entry in pairs(book) do
    local cost = API.cost(entry.id) or before[entry.id] or nil
    if cost and not seen[cost] then seen[cost] = true; probes[#probes + 1] = { id = entry.id, cost = cost } end
    costById[entry.id] = costById[entry.id] or cost
  end
  table.sort(probes, function(a, b) return a.cost < b.cost end)
  C.spells, C.idToKey, C.costById, C.probes, C.book = spells, idToKey, costById, probes, book
  C.totemTimes = {}   -- the longest a totem of each element stands, of those you know
  for key in pairs(spells) do
    local meta = profile.spells[key]
    if meta.totem and meta.totem ~= "all" then C.totemTimes[meta.totem] = math.max(C.totemTimes[meta.totem] or 0, meta.lasts or 60) end
  end
  C.keys = API.scanKeys()
  C.slots = API.barSlots or {}
  C.lendMacroKeys()   -- also when the macros are not rewritten now (just done, or paused)
  refreshIcons()
  safely("talents", C.refreshTalents)
  C.talentsStale = false
  local main, twoHand = API.weapon(16)
  local off, ranged = API.weapon(17), API.weapon(18)
  C.weapons = { mainHand = main, twoHand = twoHand, offHand = off == "shield" and off or off and "weapon", offHandType = off, ranged = ranged }
  C.hasWand = ranged == "wand" or ranged == nil and API.equipped(18)
  -- The weapon's own speed: the slowest reading for this weapon. A haste buff (a Paladin's
  -- Seal of the Crusader: 40% faster) only makes a reading faster, never slower.
  local speed, weapon = API.weaponSpeed()
  if speed then
    if weapon ~= C.swingWeapon then C.swingWeapon, C.swingSpeed = weapon, nil end
    C.swingSpeed = math.max(C.swingSpeed or 0, speed)
  end
  C.usesMana = API.usesMana()
  C.macrosDue = true   -- on the next refresh: it knows the spells that were just read
  if C.entered then C.inWorld = true end   -- from here on C.keys is what your buttons really hold (see tick)
  C.barPending = true   -- newly learned spells may want their place on your bars (see tick)
end

-- Only the keys on your bars changed: no need to read the spellbook again.
local function rescanKeys()
  if API.inCombat() then C.rescanDue = true return end
  C.keys = API.scanKeys()
  C.slots = API.barSlots or {}
  refreshIcons()
  C.lendMacroKeys()
end

-- Events ask for a rescan here. However many ask, and however fast, the work
-- runs at most once every two seconds: an event storm cannot slow the game.
C.rescanGap = 2
local rescanQueued, rescanWant, lastRescan = nil, nil, -100
local function clockNow()
  local now = API.plain(GetTime())
  return type(now) == "number" and now == now and now or 0
end
local function rescanSoon(keysOnly)
  if keysOnly ~= true then rescanWant = "full" elseif not rescanWant then rescanWant = "keys" end
  local now = clockNow()
  -- A queued rescan that never ran (its timer was lost) is forgotten after ten seconds.
  if rescanQueued and now >= rescanQueued and now - rescanQueued < 10 then return end
  local wait = (C.rescanGap or 2) - (now - lastRescan)
  if wait ~= wait or wait < 0.5 then wait = 0.5 elseif wait > 5 then wait = 5 end
  local queued = pcall(C_Timer.After, wait, function()
    rescanQueued = nil
    local want = rescanWant
    rescanWant = nil
    lastRescan = clockNow()
    safely("the smart key's key", C.returnSmartKey)   -- first, so that the scan finds the key where it belongs
    safely("rescan", want == "keys" and rescanKeys or rescan)
  end)
  rescanQueued = queued and now or nil
end
local function rescanKeysSoon() rescanSoon(true) end
C.chooseProfile, C.rescanSoon, C.rescanKeysSoon = chooseProfile, rescanSoon, rescanKeysSoon

---------------------------------------------------------------------------
-- Talents: the build you follow and where you are in it
---------------------------------------------------------------------------

-- The builds of a profile, read once. The first is the one a new character follows.
local buildLists = {}
function buildsFor(profile)
  if buildLists[profile] then return buildLists[profile] end
  local list = {}
  for _, b in ipairs(profile.builds) do
    local order, problem
    if b.points then order = Engine.talentOrder(b.points)
    else order, problem = Engine.decodeBuild(b.link, profile.class, ns.TalentLinks) end
    if order then
      list[#list + 1] = { name = b.name, link = b.link, order = order }
    else
      log("build %s: %s", tostring(b.name), tostring(problem))
    end
  end
  buildLists[profile] = list
  return list
end
-- The build from a link you pasted with /coach build <link>, or nil.
local function customBuild()
  local link = ClassCoachCharDB.buildLink
  if type(link) ~= "string" or link == "" then return nil end
  if C.customBuild and C.customBuild.link == link then return C.customBuild end
  local order, site = Engine.decodeBuild(link, C.class, ns.TalentLinks)
  if not order then return nil end
  C.customBuild = { name = "Your " .. site .. " link", link = link, order = order }
  return C.customBuild
end

C.buildsFor, C.pastedBuild = buildsFor, customBuild

-- Reads your talents and works out the next point of your build. Cheap enough
-- to run while the talent window is open; otherwise it runs when talents change.
function C.refreshTalents()
  local profile = C.profile
  if not profile then return end
  local have = API.talents()
  C.talents = have
  local build, how = Engine.pickBuild(buildsFor(profile), customBuild(), have, ClassCoachCharDB.build)
  if not build then C.talentState = nil return end
  local unspent = API.unspentTalents()
  C.talentState = { build = build, how = how, have = have, plan = Engine.talentPlan(build.order, have),
    unspent = unspent == true and 1 or unspent }
  return C.talentState
end

---------------------------------------------------------------------------
-- Target, demon and macros
---------------------------------------------------------------------------

-- The current target, with a key that keeps enemies apart (see API.targetKey).
local function currentTarget()
  local t = API.target()
  if t.exists then
    if not C.targetKey then
      C.targetKey, C.targetMode = API.targetKey()
      C.targetKind, C.targetName, C.targetLevel = nil, nil, nil   -- a new enemy
    end
    t.key = C.targetKey
    -- the enemy's type (Undead, Demon...) may be hidden in a fight: keep what was read before it
    if t.kind then C.targetKind = t.kind else t.kind = C.targetKind end
    -- The same for who it is, for the report. Never a player: his name is not ours to keep.
    if t.hostile and not t.player then C.targetName, C.targetLevel = t.name or C.targetName, t.level or C.targetLevel end
  end
  return t
end

local DEMON_FAMILIES = { Imp = true, Voidwalker = true, Succubus = true, Incubus = true, Felhunter = true }

-- Which pet is out: what the game says, else the last one you summoned.
local function currentDemon(hasPet)
  if hasPet == false then return nil end
  local family = API.petFamily()
  if family and DEMON_FAMILIES[family] then
    ClassCoachCharDB.demon = family
    return family
  end
  if hasPet then return ClassCoachCharDB.demon end
  return nil
end

-- The text we last wrote in each macro, kept over a logout: a macro that holds another text is the
-- player's own work, and an update once threw that away.
local function wrote()
  local texts = ClassCoachCharDB.macros
  if type(texts) ~= "table" then texts = {} ClassCoachCharDB.macros = texts end
  return texts
end

-- A macro on your bar lends its key and its button to the spells it casts on a
-- plain press (Engine.macroCasts): any macro on your bars, the coach's own or one
-- you wrote, read from the game. Only those: the ring showing the CC Heal key for
-- Lesser Healing Wave while that key casts Healing Wave sends the player's press to the wrong spell.
function C.lendMacroKeys()
  local onBars = {}
  for k in pairs(C.keys or {}) do
    local name = type(k) == "string" and k:match("^macro:(.+)$")
    if name then onBars[name] = true end
  end
  for k in pairs(C.slots or {}) do
    local name = type(k) == "string" and k:match("^macro:(.+)$")
    if name then onBars[name] = true end
  end
  local macros = {}
  for name in pairs(onBars) do
    local body = API.macroBody(name) or wrote()[name]
    local key = C.keys and C.keys["macro:" .. name]
    local slot = C.slots and C.slots["macro:" .. name]
    if body and (key or slot) then
      macros[#macros + 1] = { name = name, key = key, slot = slot, casts = Engine.macroCasts(body),
        tip = body:match("#showtooltip[ \t]+([^\r\n]+)"), mouse = body:find("mouseover", 1, true) ~= nil }
    end
  end
  -- kept per scan of the keys, so /coach bar still gives a spell with a lent key its own button
  if #macros > 0 and C.lentFor ~= C.keys then C.lent, C.lentFor = {}, C.keys end
  for _, sp in pairs(C.spells or {}) do
    -- More than one macro may cast it. The key of the plainest: a Paladin's pull was lit on the taunt,
    -- which goes to the enemy under the mouse first.
    local function costs(m)
      return (m.casts[sp.name] == 1 and 4 or 0) + (m.mouse and 2 or 0) + (m.tip == sp.name and 0 or 1), tonumber(m.slot) or math.huge
    end
    table.sort(macros, function(a, b)
      local x, atX = costs(a)
      local y, atY = costs(b)
      if x ~= y then return x < y end
      if atX ~= atY then return atX < atY end
      return a.name < b.name
    end)
    for _, m in ipairs(macros) do
      local how = m.casts[sp.name]
      -- a macro at rank 1 is the button for a step at rank 1 (Engine.step), and for the spell itself the last choice
      for _, as in ipairs(how == 1 and { sp.name .. "(Rank 1)", sp.name } or how and { sp.name } or {}) do
        if m.key and C.keys[as] == nil then C.keys[as], C.lent[as] = m.key, true end
        if m.slot and C.slots[as] == nil then C.slots[as] = m.slot end
      end
    end
  end
end

-- The game may hand a text back with other line ends than it got: that is no change by the player.
local function tidy(body) return (tostring(body):gsub("[ \t\r]*\n", "\n"):gsub("%s+$", "")) end

-- What a macro of Engine.macros is on this character: "none", "same" (holds our text of today), "ours"
-- (still holds what we wrote before), "yours", or nil when the game does not say what it holds.
function C.macroState(m)
  if not API.macroExists(m.name) then return "none" end
  local now, before = API.macroBody(m.name), wrote()[m.name]
  if not now then return nil end
  now = tidy(now)
  if now == tidy(m.body) then return "same" end
  if before then return now == tidy(before) and "ours" or "yours" end
  -- Before 1.2 nothing was written down: only a text that nobody else would write counts as ours.
  -- Not from who had switched "Keep my CC macros up to date" off (until 1.6): "/use item:159" can be the drink he picked himself.
  return m.was and ClassCoachDB.autoMacros ~= false and m.was(now) and "ours" or "yours"
end

-- how: "refresh" only follows up a macro you have, "renew" also replaces a text of the player's own (he
-- asked for that by name). Returns the answer of API.saveMacro, "same", "yours", or nil when nothing was done.
function C.saveMacro(m, how)
  local state = C.macroState(m)
  local result = state
  if state == "ours" or state == "none" and how ~= "refresh" or state == "yours" and how == "renew" then result = API.saveMacro(m.name, m.body) end
  if state == "none" and result == "none" then result = nil end
  if result == "created" or result == "updated" or result == "same" then wrote()[m.name] = m.body end
  return result
end

-- One macro for the player to read: what it does, why it is no plain button, and where it is now.
-- m = { name, about, why }, how = an answer of C.saveMacro or C.macroState
local WHERE = { none = "not made yet", yours = "not the coach's text", full = "not made: your list of macros is full", combat = "not made: you are in a fight" }
function C.macroLine(m, how)
  local where = WHERE[how] or how and (API.macroOnBar(m.name) and "on your bar" or "not on a bar") or "the game does not say what it holds"
  return ("%s (%s): %s %s"):format(m.name, where, m.about, m.why)
end
-- All of them, for the settings window.
function C.macroList()
  local lines = {}
  for _, m in ipairs(C.lastState and Engine.macros(C.profile, C.lastState) or {}) do lines[#lines + 1] = C.macroLine(m, C.macroState(m)) end
  return lines
end
-- The ones you could have and never had, for the journey list.
local function newMacros()
  local out = {}
  if not C.lastState or not C.profile.bars or API.macroRoom() == 0 then return out end
  for _, m in ipairs(Engine.macros(C.profile, C.lastState)) do
    if not wrote()[m.name] and not API.macroExists(m.name) then out[#out + 1] = m end
  end
  return out
end

-- 1.2, or a version before it, stopped making these. What the player still has works on and is his: the addon never deletes a macro.
-- Said once to who played before. Not in the upgrade step: the game may not have his macros yet then.
local RETIRED = { "CC Agony", "CC Armor", "CC Attack", "CC Burst", "CC Crit", "CC Demon", "CC Drop Bubble", "CC Flash", "CC Heal", "CC Innervate", "CC Kick", "CC Open",
  "CC Pull", "CC Repent", "CC Self Heal", "CC Shield", "CC Shock", "CC Taunt", "CC Tea", "CC Totems" }
function C.retiredMacros()
  if not ClassCoachCharDB.retiredMacros or not C.entered or (API.ownMacros() or 0) == 0 then return end
  local offered, have = {}, {}
  for _, p in ipairs(Profiles.forClass(C.class)) do
    for _, m in ipairs(p.macros or {}) do offered[m.name] = true end
  end
  for _, name in ipairs(RETIRED) do if not offered[name] and API.macroExists(name) then have[#have + 1] = name end end
  ClassCoachCharDB.retiredMacros = nil
  if #have == 0 then return end
  say(("ClassCoach no longer needs your %s %s. %s. To clean up, delete %s in /macro."):format(#have == 1 and "macro" or "macros",
    table.concat(have, ", ", 1, #have - 1) .. (#have > 1 and " and " or "") .. have[#have],
    #have == 1 and "It still works and is yours" or "They still work and are yours", #have == 1 and "it" or "them"))
end

-- Automatic macro rewrites are rationed. If something ever made the addon
-- want to rewrite macros again and again, it stops doing so by itself for the
-- rest of the session rather than hammer the game. /coach macros still works.
local AUTO_EDITS_PER_MINUTE = 12
local autoEdits, autoEditsSince = 0, 0

-- Builds the profile's macros from the spells you know. With onlyExisting it
-- only refreshes macros you already made (after training new spells).
-- renew: the name of one the player wants to have as the coach writes it.
function C.syncMacros(onlyExisting, renew)
  local s = C.lastState
  if not s or API.inCombat() then return {} end
  if onlyExisting and C.macrosPaused then return {} end
  local now = GetTime()
  if onlyExisting then
    if now - autoEditsSince > 60 then autoEdits, autoEditsSince = 0, now end
  end
  C.macrosAt = now
  local results = {}
  for _, m in ipairs(Engine.macros(C.profile, s)) do
    if not renew or m.name:lower() == renew:lower() then
      local result = C.saveMacro(m, onlyExisting and "refresh" or renew and "renew" or nil)
      results[#results + 1] = { name = m.name, about = m.about, why = m.why, result = result }
      if onlyExisting and result == "updated" then
        autoEdits = autoEdits + 1
        if autoEdits > AUTO_EDITS_PER_MINUTE then
          C.macrosPaused = true
          log("macros were being rewritten too often: automatic updates paused until /reload")
          break
        end
      end
    end
  end
  C.lendMacroKeys()
  return results
end

---------------------------------------------------------------------------
-- Mana
---------------------------------------------------------------------------

-- Exact when the game lets us read it; otherwise ClassCoach's own count (Core/Mana.lua).
-- Returns a percentage (or nil) and whether it is exact.
local DRINKS = { ["Drink"] = true, ["Refreshment"] = true, ["Food & Drink"] = true }
local function readMana(now, inCombat, channelling)
  local L = C.ledger
  local cur, max = API.mana()
  if max then C.manaMax = max end
  if cur and C.manaMax and C.manaMax > 0 then
    Mana.set(L, now, cur, C.manaMax)
    return math.max(0, math.min(100, cur / C.manaMax * 100)), true
  end
  local pct = API.manaPct()
  if pct then
    if C.manaMax then Mana.set(L, now, pct / 100 * C.manaMax, C.manaMax) end
    return pct, true
  end
  if C.manaAt and now - C.manaAt < 0.25 then return C.manaPct, false end
  C.manaAt = now
  L.max = C.manaMax or L.max
  local drink
  if not inCombat and C.buffs then
    for name in pairs(DRINKS) do
      local b = C.buffs[name]
      if b then drink = API.drinkRate(b.id) or true end
    end
    local b = not drink and C.buffs[API.spellName(430) or ""]   -- "Drink" in the client's language
    if b then drink = API.drinkRate(b.id) or true end
  end
  -- The game hides your regen in a fight: go on with the last rate it gave. Not one read while
  -- you drink: it may hold the drink, and would fill the count in ten seconds of the next fight.
  local idle, casting = API.manaRegen()
  if idle and C.buffs and not drink then C.regen = { idle = idle, casting = casting } end
  local known = C.regen or (not drink and { idle = idle, casting = casting }) or {}
  Mana.tick(L, now, { idle = known.idle, casting = known.casting, drink = drink, channelling = channelling })
  local probes, paid, list = {}, 0, C.probes or {}
  for i = #list, 1, -1 do   -- from the dearest down: the first one you can pay for settles it, and the others need no question
    local p = list[i]
    if p.cost <= paid then break end
    -- "No, and not for lack of mana" (a resurrection in a fight, no reagent) says nothing about your
    -- mana: read as "you can pay for it", it kept the count high to the end of a long fight.
    local can, short = API.usable(p.id)
    if short == true then probes[#probes + 1] = { cost = p.cost, affordable = false }
    elseif can == true then
      -- "You can cast it" while it is free says nothing about 400 mana: its cost of this moment does
      local cost = API.cost(p.id)
      if cost then paid = math.max(paid, cost); probes[#probes + 1] = { cost = cost, affordable = true } end
    end
  end
  Mana.fence(L, Mana.bracket(probes))
  -- in a form the bar is energy or rage, and nothing says that the game still tells of your mana
  if not inCombat and not select(3, API.power()) then Mana.quiet(L, now) end
  C.manaPct = Mana.pct(L)
  return C.manaPct, false
end

---------------------------------------------------------------------------
-- The update loop
---------------------------------------------------------------------------

-- Your Legacy points, as the game says them. They change a few times in a character's life and an event says so:
-- between those the last reading stands, for half a minute in case an event was missed. After a login the
-- game may not have them yet; then they are asked for again sooner. Never read in a fight.
function C.legacyNow(now)
  local l = C.legacy
  if API.inCombat() then return l end
  if l and not C.legacyStale and now - C.legacyAt < (C.legacyWhole and 30 or 10) then return l end
  l = API.legacy(ns.LegacyData)
  C.legacyWhole = l.free ~= nil
  for _, perk in pairs(l.perks) do if not perk.rank then C.legacyWhole = false end end
  C.legacy, C.legacyAt, C.legacyStale = l, now, false
  return l
end

-- What to do with them. In a fight the professions of the last journey list still hold.
function C.legacyPlan(now)
  local who = { level = C.level or 1, class = C.class, professions = C.journey and C.journey.professions or API.professions() }
  return Engine.legacy(ns.LegacyData, who, C.legacyNow(now), ClassCoachCharDB.legacyGoal)
end

-- Your bags, read again while the game cannot name everything in them: after a cold start of the
-- client that comes later, and the first reading stayed ("No healing potion" with five in the bag).
-- Not for ever: an item can stay without a name.
local BAG_TRIES = 15
local function readSupplies()
  local before = C.suppliesCache
  local sup = API.supplies(C.level or API.level(), C.knownSupplies)
  C.suppliesCache, C.suppliesStale = sup, false
  if not sup or sup.unnamed == 0 then
    if before and before.unnamed > 0 then C.bagsChanged = true end   -- CC Rest and the item buttons follow
    return
  end
  C.suppliesTries = (C.suppliesTries or 0) + 1
  if C.suppliesTries < BAG_TRIES then C.suppliesStale = true else sup.unnamed = 0 end
end

-- How often you were in a dungeon in each role. Running back after everybody died, or a /reload, is the same visit: a new
-- one is half an hour after you were last seen in one. Two dungeons in a row can count as one; that only keeps the line longer.
local NEW_VISIT = 1800
local function countDungeon()
  local seen, now = ClassCoachCharDB.dungeons, time()
  if API.place() ~= "party" or not API.inGroup() then return end
  if now - (seen.at or 0) > NEW_VISIT then
    local job = Engine.job(C.profile, { givenRole = API.role() })
    seen[job] = (seen[job] or 0) + 1
  end
  seen.at = now
end

-- Slow-changing things for the journey panel: read every couple of seconds, never in combat.
function C.journeyData(now)
  local j = C.journey
  if j and now - j.at < 2 then return j end
  -- Reading every bag slot is the costly part: only when the bags changed.
  if not C.suppliesCache or C.suppliesStale then
    if not C.knownSupplies then
      local k = { drinks = {}, foods = {} }
      for _, row in ipairs(ns.JourneyData and ns.JourneyData.drinks or {}) do k.drinks[row[2]] = true end
      for _, row in ipairs(ns.JourneyData and ns.JourneyData.foods or {}) do k.foods[row[2]] = true end
      C.knownSupplies = k
    end
    readSupplies()
  end
  countDungeon()
  C.faction = API.faction() or C.faction
  local talents = C.talentState
  j = { at = now, dungeons = ClassCoachCharDB.dungeons, xp = API.xp(), talentPoints = API.unspentTalents(), durability = API.durability(), worn = API.worn(), refused = API.pawnRefuses, gearQuest = API.hasGearQuest(),
    talentsSpent = talents and talents.have and talents.have.spent or nil, professions = API.professions(),
    race = API.race(), riding = API.riding(), fastRiding = API.fastRiding(), questMarkers = API.questMarkers(), twoSets = API.twoTalentSets(), freeSlots = API.freeBagSlots(), emptyBagSlots = API.emptyBagSlots(), hasItem = API.hasItem, supplies = C.suppliesCache,
    legacy = C.legacyNow(now), oldRanks = C.oldRanks(), noHearth = C.noHearth(),
    healsFirst = not API.gamepad() and C.orderNow() == "group", macros = newMacros(),
    selfCast = API.castKey("SELFCAST"), mouseoverKey = API.castKey("MOUSEOVERCAST"), mouseoverCast = API.mouseoverCast(), atVendor = C.atVendor == true, canRepair = C.atVendor and API.canRepair() or false,
    junk = C.atVendor and API.junk() or nil, gold = API.gold(), home = API.home(), flightPoint = API.place() == "none" and API.newFlightPoint() or nil }
  C.journey = j
  return j
end

local castKey   -- below, with the events of your casts

-- The plan asks about the same spell in every step it looks ahead: the game is asked once a refresh.
local function once(ask)
  local answers = {}
  return function(id)
    local a = answers[id]
    if not a then a = { ask(id) } answers[id] = a end
    return a[1], a[2]
  end
end

-- The form a spell brings, for API.form. Not stealth: that is asked for by itself, and a Rogue's
-- sits among the forms.
local function formOf(id)
  local meta = C.profile.spells[castKey(id)]
  return meta and meta.isForm ~= "stealth" and meta.isForm or nil
end

-- The player of your side you target, and your group: for the buffs you give (Core/Choices.lua).
local function currentFriend(target, inCombat)
  if not (target.exists and target.friend) or target.dead then return nil end
  local who = API.person("target", not inCombat and API.aurasReadable(false))
  if who and not who.you then who.key = target.key return who end
end
local function currentParty(now, inCombat)
  if inCombat or not API.inGroup() then return nil end
  if not C.party or now - C.partyAt > 2 then C.party, C.partyAt = API.party(), now end
  return C.party
end

local function currentGroup(now)
  if not API.inGroup() then C.group = nil return nil end
  if not C.group or now - C.groupAt > 2 then C.group, C.groupAt = API.groupKinds(), now end
  return C.group
end

-- What is on your weapons, main hand (0) and off hand (1). The game gives an enchant a number, not a
-- spell: which spell that is, is learned from your own casts, and kept.
C.enchants = { [0] = {}, [1] = {} }
function C.readWeapons()
  for hand = 0, 1 do
    local on, id, left = API.weaponBuff(hand)
    local was = C.enchants[hand]
    left = tonumber(left) or 0
    if id and was.left and (id ~= was.id or left > was.left) then C.newEnchant = { id = id, at = GetTime() } end
    C.enchants[hand] = { on = on, id = id, left = left }
  end
  C.learnImbue()
end
-- The cast and the enchant come as two events, in an order nobody wrote down.
function C.learnImbue()
  local cast, new = C.imbueCast, C.newEnchant
  if not (cast and new) or math.abs(cast.at - new.at) > 0.7 then return end
  ClassCoachCharDB.imbues = ClassCoachCharDB.imbues or {}
  ClassCoachCharDB.imbues[new.id] = cast.key
  C.imbueCast, C.newEnchant = nil, nil
end

local function buildState(now)
  local profile = C.profile
  local casting = API.casting(now)
  if casting then
    casting.key = castKey(casting.id) or casting.name
    if C.castStart and C.castStart.id == casting.id then casting.target = C.castStart.key end
  end
  local inCombat = API.inCombat() or C.tracker.fight ~= nil
  if not inCombat and (not C.buffsAt or now - C.buffsAt > 1 or C.aurasDirty) then
    C.buffsAt, C.aurasDirty = now, false
    C.buffs = API.aurasReadable(false) and API.buffs("player") or nil
    C.readWeapons()
    for element in pairs(API.TOTEM_SLOT) do
      local up, left = API.totemUp(element)
      C.tracker:setTotem(element, up, now, left, C.totemTimes[element])
    end
  end
  local manaPct, exact = readMana(now, inCombat, casting ~= nil and casting.channel == true)   -- after the buffs: a drink counts from its first second
  local manaPad = inCombat and not exact and Mana.FIGHT_PAD or Mana.PAD
  C.manaLevel = Mana.level(manaPct, profile.mana, C.manaLevel, manaPad)
  local hasPet = API.hasPet()
  local demon
  if inCombat then demon = C.demonAtPull else demon = currentDemon(hasPet) end
  local kill = ClassCoachCharDB.kill
  local target, inGroup, group = currentTarget(), API.inGroup(), currentGroup(now)
  local enemy = target.exists and target.hostile
  local points, targetCasting, tanking
  if enemy then points, targetCasting, tanking = API.comboPoints(), API.targetCasting(), API.tanking() end
  if not tanking then C.onYou = nil elseif not C.onYou or C.onYou.key ~= target.key then C.onYou = { key = target.key, since = now } end
  local power, maxPower, powerKind = API.power(profile.power)
  local weapons, imbues = C.weapons or {}, ClassCoachCharDB.imbues or {}
  local onMain, onOff = C.enchants[0], C.enchants[1]
  local form, stealthed = API.form(formOf, profile.forms), API.stealthed()
  local _, swapped = API.mainBar()
  local lists = profile.bars and profile.bars.forms or {}
  return Engine.newState({
    meta = profile.spells, forms = profile.forms, role = profile.role, demon = demon,
    killTime = kill and kill.n >= KILL_SAMPLES and kill.avg or nil,
    now = now, level = C.level or API.level(), inCombat = inCombat, inGroup = inGroup,
    -- a Druid who fights as a bear or a cat has mana, but only thinks of it between fights
    usesMana = C.usesMana and (profile.power == "mana" or not inCombat), manaPct = manaPct, manaExact = exact, manaLevel = C.manaLevel, manaMax = C.manaMax,
    manaPad = manaPad, manaRegen = C.regen and C.regen.idle,
    power = power, maxPower = maxPower, powerKind = powerKind, points = points,
    form = form, stealthed = stealthed, barForm = swapped and (stealthed and lists.stealth and "stealth" or form) or nil,
    atVendor = C.atVendor == true, hardcore = API.hardcore(), dead = API.dead(), ghost = API.ghost(), selfRes = API.selfRes(), place = API.place(), flying = API.flying(),
    healthPct = (not inCombat) and API.healthPct() or nil, pet = API.pet(), hasPet = hasPet,
    casting = casting, target = target, targetCasting = targetCasting, tanking = tanking, onYouFor = C.onYou and now - C.onYou.since or 0,
    fighting = inCombat and API.enemiesFighting() or 0, friend = currentFriend(target, inCombat), party = currentParty(now, inCombat),
    group = group, groupTank = group and group.tank, givenRole = API.role(),
    hasWand = C.hasWand, mainHand = weapons.mainHand, twoHand = weapons.twoHand, offHand = weapons.offHand, offHandType = weapons.offHandType, ranged = weapons.ranged,
    swingSpeed = C.swingSpeed, lastFight = C.tracker.last,
    inMelee = API.inMeleeRange(), buffs = C.buffs, buffsAt = C.buffsAt, buffsNow = not inCombat, mainHandBuff = onMain.on, offHandBuff = onOff.on,
    mainHandImbue = onMain.id and imbues[onMain.id], offHandImbue = onOff.id and imbues[onOff.id],
    keys = C.keys, spells = C.spells, bookReady = next(C.spells) ~= nil, tracker = C.tracker, fightTime = C.tracker:fightTime(now),
    check = { ready = once(API.ready), usable = once(API.usable), lockedOut = once(API.lockedOut), inRange = API.inRange, repeating = API.repeating,
      queued = API.queued, lit = API.lit, instant = API.instant, texture = API.texture }, barPage = API.barPage(),
    itemCount = API.itemCount, equipped = API.equipped, faction = C.faction, journey = (not inCombat) and C.journeyData(now) or nil,
    talentState = C.talentState, talents = C.talents,
  })
end

-- What the engine needs to know for the journey list and the professions: the data, your class, and your settings.
function C.journeyOptions()
  return { data = ns.JourneyData, professionData = ns.ProfessionData, professionPicks = ns.ProfessionPicks, class = C.class, faction = C.faction, goal = ClassCoachDB.professionGoal,
    first = ClassCoachCharDB.professionA, second = ClassCoachCharDB.professionB, putAway = ClassCoachCharDB.putAway,
    readable = API.professionsReadable, legacyData = ns.LegacyData, legacyGoal = ClassCoachCharDB.legacyGoal }
end

-- After a /reload in a fight no event says that a fight is on: start it when the game has been
-- locked for a full second without one. (The other combat flag can stay on for a moment after
-- a fight; starting on that one made a fight that never ended.)
local handlers = {}
local function unseenFight(now)
  if C.tracker.fight or not API.locked() then C.lockedSince = nil return end
  C.lockedSince = C.lockedSince or now
  if now - C.lockedSince >= 1 then handlers.PLAYER_REGEN_DISABLED() end
end

-- One that dies to your damage over time while you look at another. Only an enemy you cast at: in a group others kill as
-- well, and that is not your kill.
local function plateDied(token)
  local f = C.tracker.fight
  if not f then return end
  for _, key in pairs({ API.deadPlate(token) }) do
    if f.enemies[key] then C.tracker:enemyDied(key, GetTime()) end
  end
end
handlers.NAME_PLATE_UNIT_REMOVED = plateDied   -- a plate may go between two refreshes

local function tick()
  local now = GetTime()
  unseenFight(now)
  if C.tracker.fight then API.eachPlate(plateDied) end   -- before the picture of the moment, which counts your enemies
  -- The profile was changed on the settings screen, or your talents can be read at last: after a
  -- login that takes a while, and no event says so.
  local look = C.talentsUnread and now >= (C.talentsLookAt or 0) and not API.inCombat()
  if look then C.talentsLookAt = now + 2 end
  if look or C.specSeen ~= ClassCoachCharDB.specChoice then
    local before = C.profile
    chooseProfile()
    if C.profile ~= before then rescanSoon() end
  end
  local profile = C.profile
  local s = buildState(now)
  C.lastState = s
  if s.inCombat then
    C.tracker:crowd(s:enemies())
    if Engine.chased(profile, s) then C.tracker:chased(now) end
  end
  if s.target.dead and not Engine.fallenFriend(s.target) then C.tracker:enemyDied(s.target.key, now) end
  local view = {
    usesMana = s.usesMana, manaPct = s.manaPct, manaExact = s.manaExact, manaLevel = s.manaLevel,
    inCombat = s.inCombat,
  }
  if C.bagsChanged and not s.inCombat then
    C.bagsChanged = false
    C.journey = nil
    s.journey = C.journeyData(now)
    C.macrosDue, C.barPending = true, true
  end
  -- Not twice at once; it stays due until then: a spell or food that came right after a rewrite was missed.
  if C.macrosDue and not s.inCombat and now - (C.macrosAt or -100) >= (C.macroGap or 1.5) then
    C.macrosDue = false
    safely("macros", C.syncMacros, true)
    safely("retired macros", C.retiredMacros)
  end
  -- The automatic fill waits for a scan made in the world: while the addon loads, the game may not
  -- tell yet what is on your buttons, and everything would be put on them a second time. It also
  -- waits while you drag something: that would fall off your mouse.
  if C.barPending and not s.inCombat and not (ClassCoachDB.autoBar and (not C.inWorld or API.cursorBusy())) then
    C.barPending = false
    if ClassCoachDB.autoBar then safely("automatic bar fill", C.setupBar, nil, true) end
  end
  local away = s.dead or not s.inCombat and s.flying   -- no key does anything now
  view.next = not away and Engine.next(profile, s) or nil
  local before, after = ns.Panel.steps(ClassCoachDB)
  view.planning = view.next == nil and not s.dead   -- who is dead has to read the way back, not a spell
  view.chain = s.dead and {} or view.planning and Engine.plan(profile, s, 1 + after) or Engine.chain(profile, s, 1 + after, view.next)
  view.drawMana = API.drawMana
  view.drawHurt = not s.inCombat and not away and s.healthPct == nil and API.drawHurt or nil   -- with a number the list says it
  -- What you already did to this enemy, and what is still ticking on it.
  local key = s.target and s.target.key
  view.done, view.dots = {}, {}
  if key and not s.target.dead then
    local recent = before > 0 and C.tracker:recent(key, before + 1, now, 30) or {}
    -- a wand that is still firing is not done yet: it moves to the left once you cast something else
    local last = recent[#recent]
    if last and Tracker.REPEATS[last.name] then table.remove(recent) end
    if #recent > before then table.remove(recent, 1) end
    for _, c in ipairs(recent) do
      local sp = s.spells[c.name]
      view.done[#view.done + 1] = { label = sp and sp.name or c.name, icon = sp and sp.icon, missed = c.missed,
        left = profile.spells[c.name] and profile.spells[c.name].debuff and C.tracker:debuffLeft(key, c.name, now) or nil }
    end
    for _, d in ipairs(C.tracker:dotsOn(key, now)) do
      local sp = s.spells[d.name]
      view.dots[#view.dots + 1] = { label = sp and sp.name or d.name, icon = sp and sp.icon, left = d.left,
        duration = d.duration, start = now + d.left - d.duration }
    end
    -- in the order you cast them, as the game lines up an enemy's debuffs: an icon keeps its place
    table.sort(view.dots, function(a, b) return a.start < b.start end)
  end
  view.otherDotted = C.tracker:otherDotted(key or "none", now)
  if s.inCombat and not s.dead then
    view.status = Engine.advice(profile, s)
    view.chased = Engine.chased(profile, s)
    view.statusKind = (s.manaLevel == "low" or (s.barPage and s.barPage ~= 1) or view.chased) and "warn" or nil
  else
    local missing = Engine.checklist(profile, s, { drinkAt = ClassCoachDB.drinkAt, putAway = ClassCoachCharDB.putAway })
    view.missing = missing
    if s.dead then
      view.status = Engine.wayBack(s)
    elseif s.flying then
      view.status, view.statusKind = "Ready to pull.", "ok"
    elseif s.target.tapped and s.target.hostile and not s.target.dead then
      view.status, view.statusKind = "Somebody else hit this one first: you get nothing for it. Pick another.", "warn"
    elseif #missing > 0 then
      view.status = Engine.firstThing(missing[1], view.chain and view.chain[1])
      view.statusKind = not missing[1].soft and "warn" or nil   -- the soft ones come last
    elseif s.usesMana and not s.manaPct then
      view.status = "Is your mana bar full? I can't read it yet. Then pull."
    else
      view.status = "Ready to pull."
      view.statusKind = "ok"
    end
    -- the ring is about a friend: a line about your own Blessing right under it reads as his
    if view.next and view.next.friend then view.status, view.statusKind = nil, nil end
    -- The journey panel is a separate thing: if it ever fails, the coach panel still draws.
    -- Its list is only built when its data was read again (every two seconds, or at once after
    -- C.journey = nil): the same list, five times over, was a quarter of the garbage of a refresh.
    if not s.inCombat and s.journey ~= C.journeyDrawn then safely("journey panel", function()
      C.journeyDrawn = s.journey
      local journey = Engine.journey(profile, s, C.journeyOptions())
      journey.title, journey.level = ("Level %d"):format(s.level), s.level
      for _, line in ipairs(journey.lines) do
        if type(line.icon) == "table" then   -- { spell = key }: that spell's own icon, learned or not
          local sp, meta = s.spells[line.icon.spell], profile.spells[line.icon.spell]
          line.icon = (sp and sp.icon) or (meta and meta.ids and API.texture(meta.ids[1])) or nil
        end
      end
      C.lastJourney = journey
      ns.Journey.render(journey)
    end) end
  end
  if s.inCombat then
    C.journeyDrawn = nil   -- draw it again after the fight
    safely("journey panel", ns.Journey.render, { inCombat = true })
  end
  -- A step that is on none of your bars: say where to get it, once nothing more pressing is being said.
  -- (On a bar without a key is fine: its button is lit and can be clicked.)
  local now1 = view.chain[1]
  local slot = now1 and C.slots and C.slots[now1.text or now1.label] or nil
  local missingSpell = now1 and not now1.keybind and not slot and not now1.melee and now1.label or nil
  if missingSpell and now1.rank and C.slots and C.slots[missingSpell] then missingSpell = nil end   -- only its rank 1 has no button
  if missingSpell and C.keyElsewhere[missingSpell] then missingSpell = nil end
  -- ...and it lights up in your spellbook when that is open, ready to drag onto a bar
  local _, book = safely("spellbook", ns.Spellbook.update, ClassCoachDB.showCoach ~= false and missingSpell or nil, ClassCoachDB, s.inCombat)
  if missingSpell and not view.planning and (view.status == nil or view.statusKind == "ok") then
    if book == "lit" then
      view.status = "Drag the lit " .. missingSpell .. " from your spellbook onto an action bar."
    elseif book == "elsewhere" then
      view.status = missingSpell .. " is on another page of your spellbook: turn the pages until it lights up."
    else
      view.status = missingSpell .. " is not on your action bars. Open your spellbook (it lights up there), or type /coach bar."
    end
    view.statusKind = "warn"
  end
  if not s.inCombat then view.restMacro = API.macroExists("CC Rest") and "CC Rest" or nil end
  if C.trouble then view.status, view.statusKind = C.trouble, "warn" end
  safely("bar watch", C.watchBars, now)
  C.lastView = view
  if ns.Trace.recording() then safely("trace", C.traceView, view, s) end   -- here: the line under the ring is part of it
  if C.demo then
    C.playDemo(now, view)
  else
    local shown = ClassCoachDB.showCoach ~= false
    ns.Panel.render(view)
    -- Before a fight the icons can be clicked; the buttons for that are only touched out of combat.
    safely("click to cast", ns.Click.update, ns.Panel.frame, shown and ns.Panel.clicks or {}, ClassCoachDB,
      not s.inCombat and ClassCoachDB.clickable ~= false and ns.Journey.click() or nil)
    -- The button to press now, lit up on your action bars. Not for a wand or a channel that is
    -- running, or while the tank has yet to pull: there is nothing to press then. While it is only
    -- a plan, the spell to cast before you pull.
    local lit = slot and not now1.running and not now1.wait and slot or nil
    if view.planning then
      lit = nil
      for _, item in ipairs(view.missing or {}) do lit = lit or item.spell and C.slots[item.spell] end
    end
    safely("bar highlight", ns.BarGlow.update, shown and lit or nil, ClassCoachDB)
  end
  -- The game's talent window: while it is open, keep the mark on the next talent of your build.
  safely("talent marks", function()
    if ClassCoachDB.talentMarks == false or not ns.Talents.open() then ns.Talents.hide() return end
    if C.talentsStale or not C.talentState or now - (C.talentsRead or 0) >= 0.5 then
      C.refreshTalents()
      C.talentsRead, C.talentsStale = now, false
    end
    ns.Talents.update(C.talentState, ClassCoachDB, C.level)
    if ns.Trace.recording() then ns.Trace.change("talents", "%s", ns.Talents.describe()) end
  end)
  -- The game's Legacy window, the same way. While it is open the points are read again each second: no event is
  -- known for sure to come when you click a perk and have not applied it.
  safely("legacy marks", function()
    if ClassCoachDB.talentMarks == false or not ns.LegacyWindow.open() then ns.LegacyWindow.hide() return end
    if now - (C.legacyAt or 0) >= 1 then C.legacyStale = true end
    ns.LegacyWindow.update(C.legacyPlan(now), ClassCoachDB)
    if ns.Trace.recording() then ns.Trace.change("legacy", "%s", ns.LegacyWindow.describe()) end
  end)
end

-- The update loop protects the game from the addon:
--   * a refresh that fails is caught; after ten in a row the addon slows
--     itself to one try every five seconds until it works again
--   * a refresh that takes long makes the addon refresh less often
--   * nothing here can raise an error into the game
local elapsed, failures, slowRuns, fastRuns, stretch = 0, 0, 0, 0, 1
local clock = debugprofilestop
local function onUpdate(_, dt)
  if type(dt) ~= "number" then return end
  elapsed = elapsed + dt
  local fast = (C.tracker and C.tracker.fight ~= nil) or C.demo ~= nil
  local wait = (fast and 0.1 or 0.4) * stretch
  if failures >= 10 then wait = 5 end
  if elapsed < wait then return end
  elapsed = 0
  local began = clock and clock() or nil
  local ok, err = pcall(tick)
  if ok then
    if failures >= 10 then log("refresh works again") end
    failures, C.trouble = 0, nil
  else
    failures = failures + 1
    err = tostring(err)
    if err ~= C.lastError then C.lastError = err end
    log("refresh error: %s", err)
    if failures == 10 then
      C.trouble = "ClassCoach hit a problem and slowed itself down. Type /coach debug."
      pcall(ns.Panel.render, { status = C.trouble, statusKind = "warn", chain = {} })
    end
  end
  -- more than 20 ms for one refresh is too much: halve the pace, up to four times slower.
  -- Twenty quick ones in a row (under 5 ms) double it again, back to the normal pace.
  if began and clock then
    local took = clock() - began
    if took > 20 then
      slowRuns, fastRuns = slowRuns + 1, 0
      if slowRuns >= 5 and stretch < 4 then
        stretch, slowRuns = stretch * 2, 0
        log("a refresh took %d ms: refreshing %dx less often", took, stretch)
      end
    elseif took < 5 then
      if slowRuns > 0 then slowRuns = slowRuns - 1 end
      fastRuns = fastRuns + 1
      if fastRuns >= 20 and stretch > 1 then
        stretch, fastRuns = stretch / 2, 0
        log(stretch > 1 and "refreshes are quick again: %dx less often" or "refreshes are quick again: back to the normal pace", stretch)
      end
    end
  end
  C.refreshStretch = stretch
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

function castKey(id)
  local key = C.idToKey[id]
  if key then return key end
  local name = API.spellName(id)
  if not name then return nil end
  for k, sp in pairs(C.spells) do
    if sp.name == name then C.idToKey[id] = k return k end
  end
  return name
end

-- Whom a cast on your target is booked under: a friend, or nobody, is not an enemy.
local function castOn(t) return t.exists and not t.friend and t.key or Tracker.SELF end

-- What this cast takes, asked before it takes it: Clearcasting or Inner Focus makes a cast free, and the cost of the last scan
-- then pulled the count of your mana down for nothing (a Shaman with a full bar read "Mana 53%"). Not while another cast runs:
-- this press waits behind it, and the buff that is still up is for the first one. A channel was paid when it began.
function handlers.UNIT_SPELLCAST_SENT(unit, target, guid, spellID)
  local id = API.plain(spellID)
  guid = API.plain(guid)
  if API.plain(unit) ~= "player" or not (id and guid) then return end
  local c = API.casting(GetTime())
  C.sent = { guid = guid, cost = (not c or c.channel) and (API.cost(id) or 0) or nil, on = API.unitNamed(target) }
end

-- A spell with a cast time lands on the enemy it was started on, also when you
-- pick another one before it lands: remember who that was. And what it costs and whom it is for:
-- the next press, sent while this one runs, takes the place of C.sent.
function handlers.UNIT_SPELLCAST_START(unit, guid, spellID)
  if API.plain(unit) ~= "player" then return end
  local id = API.plain(spellID)
  if not id then return end
  local sent = C.sent
  C.castStart = { id = id, guid = API.plain(guid), key = castOn(currentTarget()), at = GetTime(), cost = API.cost(id) or 0,
    on = sent and sent.guid == API.plain(guid) and sent.on or nil }
  API.noteCast(GetTime())
  ns.Trace.add("start", "%s on %s", tostring(castKey(id)), ns.Trace.unit("target"))
end

function handlers.UNIT_SPELLCAST_SUCCEEDED(unit, guid, spellID)
  if API.plain(unit) ~= "player" then return end
  local id = API.plain(spellID)
  if not id then return end
  API.noteCast(GetTime())
  local key = castKey(id)
  if not key then return end
  local started, sent = C.castStart, C.sent
  C.castStart = nil
  if sent and sent.guid ~= API.plain(guid) then sent = nil else C.sent = nil end   -- another one's: that press still waits
  -- The same spell can have been started, broken off and then cast at once (Nature's Swiftness): that start is not this cast's
  if started and (started.id ~= id or GetTime() - started.at >= 10 or sent and started.guid ~= sent.guid) then started = nil end
  local cost = started and started.cost or sent and sent.cost
  if not cost then
    cost = C.costById[id]
    if cost == nil then cost = API.cost(id); C.costById[id] = cost or false end
  end
  local meta = C.profile.spells[key]
  if meta and meta.summons then ClassCoachCharDB.demon = meta.summons end
  local t = currentTarget()
  local onKey = castOn(t)
  if started then onKey = started.key end
  -- A buff, a heal, a totem or a demon is not cast on the enemy, also with one targeted
  -- (seen in game: Lightning Shield under "already cast" with "You cast it on this enemy").
  if meta and (meta.self or meta.totem or meta.summons or meta.restores or meta.hot) then onKey = Tracker.SELF end
  local sp = C.spells[key]
  -- Cast in a fight and on no bar: he has a key for it in another addon (OPie, BindPad, Clique). Not one cast
  -- before the fight: that can be a click on the ring, and then he still needs a button.
  if sp and API.inCombat() and not C.slots[sp.name] then C.keyElsewhere[sp.name] = true end
  local gives = meta and meta.restores and C.manaMax and meta.restores * C.manaMax
  if gives and meta.channel then
    Mana.pour(C.ledger, GetTime(), gives, meta.channel)
    gives = 0
  end
  Mana.spend(C.ledger, GetTime(), cost or 0, gives or API.manaGift(id) or 0)
  C.manaAt = nil   -- count again at the next refresh: on the old number the ring went back a step for a moment
  -- With yourself targeted a heal is on you, which is where State:hotLeft looks for it.
  local friend = t.exists and t.friend and not t.you and t.key or nil
  -- Healed under your mouse or with the self-cast key, it did not go to your target.
  local on = started and started.on or sent and sent.on
  if on then friend = on ~= "you" and on or nil end
  local given = friend ~= nil and C.profile.gives[key] == true
  if C.weaponSpells[key] then
    C.imbueCast = { key = key, at = GetTime() }
    C.learnImbue()
  end
  local o = { friend = friend, given = given, enemy = castOn(t), totems = C.totemTimes }
  -- as the last picture has it: this cast may have spent the points that decide how long it lasts
  local s = C.lastState
  if s and meta then
    o.lasts, o.builds = s:duration(key), s:builds(key)
    o.shortens, o.seconds = s:shortens(key)
  end
  C.tracker:cast(GetTime(), key, cost or 0, meta, onKey, o)
  C.party = nil   -- it may have been for somebody of your group
  -- In a fight nobody reads your buffs again: a recast starts the time read before it anew.
  local buff = C.buffs and C.buffs[sp and sp.name or key]
  if buff and buff.lasts and not given then buff.ends = GetTime() + buff.lasts end
  ns.Trace.add("cast", "%s on %s%s, cost %s, recorded on %s", key, ns.Trace.unit("target"), onKey ~= t.key and onKey ~= Tracker.SELF and " (started on the one before)" or "",
    tostring(cost), onKey == Tracker.SELF and "not an enemy (a buff, heal, totem, demon or friend)" or onKey == t.key and "this enemy" or "the enemy it started on")
end

-- The game reports "something was resisted on your target" without saying
-- what. Right after one of your harmful casts it is that cast: undo it, so the
-- coach asks for it again (or skips it on an immune enemy).
local SPELL_FAILS = { RESIST = "resist", IMMUNE = "immune", EVADE = "resist", REFLECT = "resist", DEFLECT = "resist" }
-- A swing misses as well, and the game does not say whose attack it was, or which. So only alone,
-- without a pet, and when no swing of yours came with it. In doubt the timer stays: it is right
-- far more often.
local STRIKE_FAILS = { MISS = "missed", DODGE = "was dodged", PARRY = "was parried" }
local function strikeMissed(how)
  if API.inGroup() or API.hasPet() ~= false then return end
  local at, key = GetTime(), currentTarget().key
  C_Timer.After(0.1, function()   -- the swing may be told after the miss
    if C.swungAt and math.abs(C.swungAt - at) <= 0.1 then return end
    local ok, c = safely("a missed strike", C.tracker.castMissed, C.tracker, at, false, key, how)
    if ok and c then ns.Trace.add("miss", "%s %s", c.name, how) end
  end)
end
function handlers.UNIT_POWER_UPDATE(unit, kind)
  if API.plain(unit) == "player" and API.plain(kind) == "MANA" then Mana.changed(C.ledger, GetTime()) end
end

function handlers.UNIT_COMBAT(unit, action)
  if API.plain(unit) ~= "target" then return end
  action = API.plain(action) or ""
  if STRIKE_FAILS[action] then return strikeMissed(STRIKE_FAILS[action]) end
  local kind = SPELL_FAILS[action]
  -- The game does not say whose spell it was. In a group it is mostly somebody else's: there the
  -- timer stays. With only a pet it is mostly yours (see Tracker:castMissed).
  if not kind or API.inGroup() then return end
  local c = C.tracker:castMissed(GetTime(), kind == "immune", currentTarget().key, nil, API.hasPet() ~= false)
  ns.Trace.add("miss", "%s: %s", kind, c and c.name or "no cast of yours matched")
  C.stats = C.stats or { resists = 0, unmatched = 0 }
  if c then C.stats.resists = C.stats.resists + 1 else C.stats.unmatched = C.stats.unmatched + 1 end
end

function handlers.PLAYER_TOTEM_UPDATE(slot)
  slot = API.plain(slot)
  for element, its in pairs(API.TOTEM_SLOT) do
    if its == slot then C.tracker:totemChanged(element, GetTime()) end
  end
end

function handlers.PLAYER_TARGET_CHANGED()
  API.targetChanged()
  C.targetKey = nil
  ns.Trace.add("target", "%s", ns.Trace.unit("target"))
end
-- Enemies told apart by nameplate: keep your target's key while it stays your
-- target, so a plate that hides and comes back never forgets its timers. Only a
-- key from the fallback count is looked at again: the plate that appears may be your
-- target's. The target did not change then, so it is the same enemy under a better key.
function handlers.NAME_PLATE_UNIT_ADDED(token)
  API.plateAdded(token)
  if C.targetMode ~= "count" or not C.targetKey then return end
  local key, mode = API.targetKey()
  if mode == "count" then return end
  C.tracker:rename(C.targetKey, key)
  if C.castStart and C.castStart.key == C.targetKey then C.castStart.key = key end
  C.targetKey, C.targetMode = key, mode
end

-- Forever's swing timer: (seconds to the next swing, which hand). Only main-hand
-- melee swings are timed (an unreadable hand is not); every swing counts for the fight report.
function handlers.PLAYER_SWING(duration, swingType)
  C.swungAt = GetTime()
  local hand = API.plain(swingType)
  local main = Enum and Enum.PlayerSwingType and Enum.PlayerSwingType.MainHand or 0
  if hand == main then
    C.tracker:swing(GetTime())
  else
    C.tracker:swing()
  end
end

function handlers.PLAYER_REGEN_DISABLED()
  local t = currentTarget()
  C.levelNoteUntil = nil   -- the ring clears its messages for a fight, so the next report has the place
  C.petAtPull = C.lastState and C.lastState.hasPet
  C.demonAtPull = C.lastState and C.lastState.demon
  C.tracker:startFight(GetTime(), {
    target = t.hostile and (t.name or C.targetName) or nil, player = t.hostile and t.player, targetLevel = t.hostile and (t.level or C.targetLevel) or nil, elite = t.elite,
    manaStart = C.ledger.known and C.ledger.mana or nil, manaMax = C.manaMax, hasPet = C.petAtPull, demon = C.demonAtPull,
  })
  local pct = C.lastState and tonumber(C.lastState.manaPct)
  ns.Trace.add("fight", "started on %s, mana %s, demon %s", ns.Trace.unit("target"), pct and ("%.0f%%"):format(pct) or "?", tostring(C.demonAtPull))
end

-- Texts that do not fit, noted once each per session (the saved log and the trace).
local layoutNoted = {}
function C.noteLayout(where)
  for _, line in ipairs(ns.Style.layoutCheck()) do
    if not layoutNoted[line] then
      layoutNoted[line] = true
      log("layout (%s): %s", where, line)
    end
  end
end

-- One line for the trace when what the coach shows changed: the ring, what comes
-- next, mana and the timers on this enemy.
function C.traceView(view, s)
  local function step(st)
    if not st then return "-" end
    if st.friend then return "a spell for a friend" end   -- nothing about other players is written down
    return st.label .. (st.inSeconds and (" in %.0fs"):format(st.inSeconds) or "") .. (st.running and " (firing)" or "")
  end
  local nexts = {}
  for i = 2, #(view.chain or {}) do nexts[#nexts + 1] = step(view.chain[i]) end
  local dots = {}
  for _, d in ipairs(view.dots or {}) do dots[#dots + 1] = ("%s %.0fs"):format(d.label, d.left) end
  ns.Trace.change("ring", "%s %s | next %s | mana %s %s | on enemy: %s | %s",
    view.inCombat and "fight" or (view.planning and "plan" or "pull"), step(view.chain and view.chain[1]), table.concat(nexts, " > "),
    s.manaPct and ("%.0f%%"):format(s.manaPct) or "?", tostring(s.manaLevel), #dots > 0 and table.concat(dots, ", ") or "nothing",
    view.missing and view.missing[1] and view.missing[1].group and "a line about your group" or tostring(view.status or ""))
end

local LONG_FIGHT = 30   -- in a group a shorter fight without advice says nothing: a dungeon has one every minute
local function finishFight(summary)
  local cur, max = API.mana()   -- the true number, if the game shows it now and it is still the end of this fight
  if summary and cur and not C.tracker.fight then summary.manaEnd, summary.endPct = cur, cur / max * 100 end
  ns.Trace.add("fight", "ended%s", summary and (", %.0fs, %d casts"):format(tonumber(summary.duration) or 0, type(summary.casts) == "table" and #summary.casts or 0) or "")
  if not summary then return end
  -- The game tells the end of the fight and your death as two events, in an order nobody wrote down.
  summary.died = C.wasDead == true or API.dead() == true
  summary.unsure = C.targetMode == "count"   -- then the same enemy, targeted again, was counted as another one
  if summary.duration < 3 and not summary.died then return end
  -- Learn how long your kills take: it decides when a new damage-over-time spell is wasted.
  -- Only fights against one enemy: with more, the time per enemy comes out far too short.
  if summary.killed and not summary.died and not summary.elite and not API.inGroup() and summary.duration < 120 and summary.targets == 1 and summary.most == 1 then
    local kill = ClassCoachCharDB.kill or { avg = 0, n = 0, v = 2 }
    -- the middle one of your last few kills: one odd fight (a runner, a mob someone
    -- else hit first) moves it little
    local recent = type(kill.recent) == "table" and kill.recent or {}
    recent[#recent + 1] = summary.duration
    while #recent > KILL_KEEP do table.remove(recent, 1) end
    local sorted = {}
    for i, d in ipairs(recent) do sorted[i] = d end
    table.sort(sorted)
    kill.recent, kill.v = recent, 2
    kill.avg = sorted[math.floor((#sorted + 1) / 2)]
    kill.n = (kill.n or 0) + 1
    ClassCoachCharDB.kill = kill
  end
  local s = buildState(GetTime())   -- not the last picture of the fight: the next plan would start from it
  C.lastState = s
  C.syncMacros(true)
  local report = Engine.report(C.profile, summary, s)
  C.lastReport = report
  -- one goal for the next fight; the rest waits in /coach last
  local lines = { report.headline }
  local head = report.cause and "You died" or report.goal and "Next fight"
  if report.cause then lines = { report.cause, report.headline }
  else
    if report.goal then lines = { report.goal, report.headline } end
    if report.note then lines[#lines + 1] = report.note end
  end
  local more = #report.tips - (#lines - 1)
  if more > 0 then lines[#lines + 1] = ("(%d more: /coach last)"):format(more) end
  -- Most levels come from a kill: the report, a moment later, took the place of what to train and
  -- which talent to take. It waits in /coach last instead.
  local news = #lines > 1 or not s.inGroup or summary.elite and summary.duration >= LONG_FIGHT
  if news and GetTime() >= (C.levelNoteUntil or 0) then ns.Panel.flash(lines, report.cause and 25 or 15, head) end
end

function handlers.SPELL_UPDATE_COOLDOWN()
  if not C.profile then return end
  local ids = {}
  for key, sp in pairs(C.spells or {}) do
    local meta = C.profile.spells[key]   -- nil: the profile just changed, and its spells are read soon
    if meta and meta.cd then ids[#ids + 1] = sp.id end
  end
  API.noteCooldowns(ids)
end

-- The fight is closed here, not with the report: what you cast from now on belongs to the next
-- one. (It was closed 0.3 seconds later, and took the timers of a quick pull with it.)
function handlers.PLAYER_REGEN_ENABLED()
  safely("settings window", ns.Window.fightOver)
  local t = currentTarget()
  if t.dead and not Engine.fallenFriend(t) then C.tracker:enemyDied(t.key, GetTime()) end   -- it died since the last refresh: a kill all the same
  API.eachPlate(plateDied)
  local summary = C.tracker:endFight(GetTime(), C.ledger.known and C.ledger.mana or nil, C.manaMax)
  C_Timer.After(0.3, function()   -- by then the game shows its numbers again
    safely("fight report", finishFight, summary)
    if C.rescanDue then rescanSoon() end
  end)
end

-- The game blocked something and blames an addon. If it blames us, keep the
-- details: this is how a "my bars vanished" report gets a cause.
local function blocked(kind, addon, func)
  addon, func = tostring(API.plain(addon)), tostring(API.plain(func))
  C.blocked = C.blocked or {}
  local line = ("%s: %s -> %s"):format(kind, addon, func)
  if #C.blocked < 20 then C.blocked[#C.blocked + 1] = line end
  if addon == ADDON then
    log("%s", line)
    if not C.blockedSaid then
      C.blockedSaid = true
      say("The game blocked an action and blames this addon (" .. func .. "). Type /coach debug: it makes a report and says where to send it.")
    end
  end
end
function handlers.ADDON_ACTION_BLOCKED(addon, func) blocked("blocked", addon, func) end
function handlers.ADDON_ACTION_FORBIDDEN(addon, func) blocked("forbidden", addon, func) end

-- Bags changed (bought water, used the last bandage): the rest macro and the
-- item buttons follow on the next refresh out of combat.
function handlers.BAG_UPDATE_DELAYED() C.bagsChanged = true; C.suppliesStale = true; C.suppliesTries = 0 end

-- At a vendor the journey panel checks your supplies.
function handlers.MERCHANT_SHOW() C.atVendor = true; C.journey = nil end
function handlers.MERCHANT_CLOSED() C.atVendor = false; C.journey = nil end

-- What you cast, in real time: a power that lasts two hours (Demonic Sacrifice) was forgotten at a
-- /reload, and the coach asked for the demon that was given up for it.
local CASTS_KEEP = 7200
local function saveCasts()
  local casts = {}
  for key, at in pairs(C.tracker.lastCast) do casts[key] = time() - (GetTime() - at) end
  ClassCoachCharDB.casts = casts
end
local function savedCasts()
  for key, at in pairs(type(ClassCoachCharDB.casts) == "table" and ClassCoachCharDB.casts or {}) do
    local ago = type(at) == "number" and time() - at or math.huge
    if ago > -2 and ago <= CASTS_KEEP then C.tracker.lastCast[key] = GetTime() - math.max(0, ago) end   -- time() has whole seconds
  end
end
-- Also at /reload: the count of your mana goes on there. Later than that it says nothing any more.
local MANA_KEEPS = 600
function handlers.PLAYER_LOGOUT()
  ClassCoachCharDB.mana = C.ledger.known and { mana = C.ledger.mana, at = time() } or nil
  saveCasts()
end
local function savedMana()
  local saved = ClassCoachCharDB.mana
  if type(saved) ~= "table" or type(saved.mana) ~= "number" or type(saved.at) ~= "number" then return end
  if math.abs(time() - saved.at) <= MANA_KEEPS then Mana.set(C.ledger, GetTime(), saved.mana) end
end

-- Back to life. PLAYER_ALIVE only counts after a death that was seen: other versions of the game also
-- send it at login, where it would throw away the count kept over a /reload.
local function backToLife()
  C.wasDead = nil
  Mana.forget(C.ledger, GetTime())
  C.manaLevel = nil
end
function handlers.PLAYER_DEAD() C.wasDead = true end
function handlers.PLAYER_ALIVE() if C.wasDead then backToLife() end end
handlers.PLAYER_UNGHOST = backToLife

local LEVEL_NOTE = 25
function handlers.PLAYER_LEVEL_UP(level)
  level = API.plain(level)
  if type(level) ~= "number" then return end
  C.level = level
  if C.usesMana then Mana.fill(C.ledger, GetTime()) end
  C.suppliesStale = true   -- what you can use changes with your level
  safely("talents", C.refreshTalents)
  local state = C.talentState
  local plan = state and state.plan
  local legacy = C.legacyNow(GetTime())
  local early = legacy and legacy.perks.talented and legacy.perks.talented.rank or 0
  local lines = Engine.levelUp(C.profile, level, plan and plan.readable and Engine.nextTalent(plan) or Engine.talentFor(plan, level + early), early)
  ns.Panel.flash({ unpack(lines, 2) }, LEVEL_NOTE, lines[1])
  C.levelNoteUntil = GetTime() + LEVEL_NOTE
  for _, l in ipairs(lines) do say(l) end
  -- the talent to take, as a card at the top of the screen
  if state and state.plan.readable and Engine.bringsTalent(level, early) then
    -- the point may not be counted yet when the level-up arrives
    local unspent = API.unspentTalents()
    unspent = math.max(type(unspent) == "number" and unspent or 1, 1)
    safely("talent toast", ns.Talents.toast, Engine.talentSchedule(state.plan, level, 1, unspent)[1], ClassCoachDB, level)
  end
  rescanSoon()
end

-- "Learn now" on the talent card or the toast: say how it went; the marks move on by themselves.
ns.Talents.onLearn = function(result, why)
  if result == "learned" then
    say("Talent learned. The talent window now marks the next one.")
  elseif why then
    say(why)
  end
  C.talentsStale = true
end

-- In a fight this event says nothing: the game hides who and what (its documentation, and why
-- "a buff fell off" was taken out again). Out of a fight it means: read them now.
function handlers.UNIT_AURA() C.aurasDirty = true end

-- Your stance, form or stealth changed: the ring answers at once, and the main bar holds other spells.
function C.refreshNow() elapsed = 10 end
handlers.UPDATE_SHAPESHIFT_FORM, handlers.UPDATE_STEALTH = C.refreshNow, C.refreshNow
local function mainBarChanged()
  C.keys = API.keysNow()
  C.slots = API.barSlots
  refreshIcons()
  C.lendMacroKeys()
  C.barPending = C.barPending or C.barRefused   -- the game may take a button only while its bar is on screen
  C.refreshNow()
end
handlers.UPDATE_BONUS_ACTIONBAR, handlers.ACTIONBAR_PAGE_CHANGED = mainBarChanged, mainBarChanged
function handlers.GROUP_ROSTER_UPDATE()
  C.party, C.group = nil, nil
  ns.Journey.makeRoom()
end

-- A weapon buff ran out or went on. Readable in a fight too, so this keeps it right there.
handlers.WEAPON_ENCHANT_CHANGED = C.readWeapons

local function legacyChanged()
  C.legacyStale = true
  C.journey = nil
end
handlers.TRAIT_TREE_CURRENCY_INFO_UPDATED = legacyChanged
-- the game counts an account's Legacy points as the level of a faction
function handlers.MAJOR_FACTION_RENOWN_LEVEL_CHANGED(faction)
  if API.plain(faction) == ns.LegacyData.account then legacyChanged() end
end

local function talentsChanged()
  C.legacyStale = true   -- TRAIT_CONFIG_UPDATED is also how applied Legacy points are told
  chooseProfile()
  C.talentsStale = true
  C.journey = nil
  rescanSoon()
end

for _, e in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_EQUIPMENT_CHANGED" }) do
  handlers[e] = function() rescanSoon() end
end
function handlers.PLAYER_ENTERING_WORLD()
  C.entered = true
  ns.Journey.makeRoom()
  rescanSoon()
end
-- These fire in bursts (every step of a sequence macro changes a button): keys only.
for _, e in ipairs({ "ACTIONBAR_SLOT_CHANGED", "UPDATE_BINDINGS", "UPDATE_MACROS", "INPUT_DEVICE_INTERFACE_TRANSITION" }) do
  handlers[e] = rescanKeysSoon
end
for _, e in ipairs({ "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "TRAIT_CONFIG_UPDATED" }) do
  handlers[e] = talentsChanged
end

-- Saved settings of older versions, brought up to date in order. Each table
-- remembers how far it got (`schema`), so a step runs once. A change to the
-- saved settings adds a step at the end; a step is never changed or removed.
-- What a step has to tell the player goes into `news`, and is said once, a few seconds after login.
local news = {}
local UPGRADES = {   -- ClassCoachDB, for every character
  function(db)   -- before 0.19: the steps that start() used to run every login
    if db.hidden ~= nil then db.showCoach = not db.hidden; db.hidden = nil end
    if not db.ringLook then   -- the ring replaced the wide panel: its plate is lighter, and it has no border or colour line
      if db.opacity == 75 then db.opacity = 60 end
      db.border, db.accent = nil, nil
    end
    db.ringLook = nil
    if db.showDone ~= nil then   -- "show what you already cast" became a number of steps
      if db.showDone == false and db.stepsBefore == nil then db.stepsBefore = 0 end
      db.showDone = nil
    end
    db.gameFont = nil   -- 0.13.0's setting; the game's font is now the default
  end,
  function(db)   -- 1.0: settings with one good answer are gone; what they switched is always on now
    if next(db) ~= nil then   -- not for somebody who never had them
      news[#news + 1] = "ClassCoach is simpler now. The mana bar, the soft light, the talent card and the reminders are always on: they have no switch any more, also if you had one off."
      news[#news + 1] = "/coach shows what you can still change. \"Guide me in the talent window\" and \"Show the journey list\" switch off the most."
    end
    for _, key in ipairs({ "showMana", "readyAlpha", "lantern", "threat", "smartDots", "spellbookGlow", "chat",
      "talentGlow", "talentDim", "talentList", "talentToast",
      "food", "remindRested", "remindTrain", "remindGear", "remindSupplies", "remindProfessions", "roadmap",
      "welcomed" }) do db[key] = nil end   -- welcomed: the setup is per character now (below)
  end,
  function(db) db.smartKey = nil end,   -- 1.1: the smart key is gone; its key is given back by C.returnSmartKey
  function(db)   -- 1.6: typefaces of its own, and four settings that are now always on or part of another
    -- "Pulse the ring" and "Sound with the pulse" are one setting
    if db.cue == false then db.cue = "off"
    elseif db.cue ~= nil or db.cueSound ~= nil then db.cue = db.cueSound == "off" and "pulse" or "sound" end
    for _, key in ipairs({ "ownFonts", "cueSound", "journeyInCombat" }) do db[key] = nil end
    -- Off is remembered, without a switch: C.macroState trusts no old text of such a player.
    if db.autoMacros ~= false then db.autoMacros = nil end
  end,
  function(db) if db.opacity == 60 then db.opacity = 90 end end,   -- 1.7: boards instead of a see-through plate; 60 was the default, so nobody chose it
}
local CHAR_UPGRADES = {   -- ClassCoachCharDB, for this character
  function(char)   -- before 0.19
    -- Kill times learned before 0.15.3 counted a fight against three enemies as three
    -- quick kills (and kept them in a running average): far too short, so the coach
    -- dropped Immolate from the pull. Start over.
    if type(char.kill) == "table" and char.kill.v ~= 2 then char.kill = nil end
    if char.spec ~= nil then char.specChoice = char.spec; char.spec = nil end
  end,
  function(char)   -- 1.0: the setup page opens once per character. One that played before has seen it, or done without.
    -- A brand new character runs these steps too, with an empty table: that one must see it.
    if next(char) ~= nil then char.welcomed = true end
    -- A build was kept as its place in a list, and the lists are others now: the same number would
    -- lead a leveling Shaman through a build for level 60. Which list it meant was never kept.
    if type(char.build) == "number" then
      char.build = "auto"
      news[#news + 1] = "Your talent build is picked automatically again, from the talents you have. /coach build shows the list, to pick one yourself."
    end
  end,
  function(char)   -- 1.0: places are saved in the units of the screen, the ring's by its middle (UI/Style.lua, Style.put)
    local HALF = 42   -- of the ring then
    local function corner(point, low, high) return point:find(low) and HALF or point:find(high) and -HALF or 0 end
    local ring, list = char.focusPos, char.journeyPos
    local size, listSize = tonumber(ClassCoachDB.scale) or 1, tonumber(ClassCoachDB.journeyScale) or 1
    if type(ring) == "table" then
      char.focusPos = { "CENTER", ring[2], (ring[3] + corner(ring[1], "LEFT", "RIGHT")) * size, (ring[4] + corner(ring[1], "BOTTOM", "TOP")) * size }
    end
    if type(list) == "table" then char.journeyPos = { list[1], list[2], list[3] * listSize, list[4] * listSize } end
  end,
  function(char) if next(char) ~= nil then char.retiredMacros = true end end,   -- 1.2: which ones he still has, says C.retiredMacros
  function(char)   -- 1.4: every line of the journey list can be put away, in one way
    local putAway = {}
    -- "Suggest First Aid, Cooking and Fishing" was the account's setting, and stays saved: a character that logs in next month, or is made then, may need it.
    if ClassCoachDB.remindSecondary == false then putAway.free = true end
    -- 1.2 and 1.3 had a list of their own, for what you did not want to see again.
    local WAS = { selfcast = "cast self", mouseover = "cast mouseover" }
    for name in pairs(type(char.quiet) == "table" and char.quiet or {}) do
      putAway[WAS[name] or tostring(name):gsub("^(%l+):", "%1 ")] = true
    end
    char.putAway, char.quiet = putAway, nil
  end,
}
local function upgrade(saved, steps, what)
  local from = tonumber(saved.schema) or 0
  for i = from + 1, #steps do
    local ok, err = pcall(steps[i], saved)
    if not ok then log("upgrading %s to %d: %s", what, i, tostring(err)) end
  end
  saved.schema = #steps
end
C.UPGRADES, C.CHAR_UPGRADES, C.upgrade = UPGRADES, CHAR_UPGRADES, upgrade

-- Before 1.1 the smart key took a key, and the game still holds that binding. No upgrade step: those
-- run while the addon loads, when the bindings may not be there yet, and once, while the account and
-- each character can have bindings of their own. What a key did before (smartKeyTook) stays saved for
-- the same reason: a character that logs in next month may need it.
function C.returnSmartKey()
  -- Set 1 holds the account's bindings, set 2 this character's own. The notes of the set in use go over the
  -- others; those still count, because a character's own set starts as a copy of the account's.
  local notes = { ClassCoachDB, ClassCoachCharDB }
  if API.plain(API.try(GetCurrentBindingSet)) == 1 then notes = { ClassCoachCharDB, ClassCoachDB } end
  local took = {}
  for _, db in ipairs(notes) do
    for key, did in pairs(type(db.smartKeyTook) == "table" and db.smartKeyTook or {}) do took[key] = did end
  end
  local function tell(keys, one, more)
    if #keys == 0 then return end
    local names = {}
    for i, key in ipairs(keys) do   -- "SHIFT-2" as a player says it: "Shift+2"
      names[i] = key:gsub("(%u+)%-", function(held) return held:sub(1, 1) .. held:sub(2):lower() .. "+" end)
    end
    say("The smart key is gone" .. (#keys == 1 and one or more):format(table.concat(names, " and ")))
  end
  local freed, unused, dead = API.giveBackKeys("ClassCoachSmartButton", took)
  local again = ". What %s did before works again."
  tell(freed, again, again)
  tell(unused, ". %s did nothing before, so that key is free now.", ". %s did nothing before, so those keys are free now.")
  tell(dead, ", and %s does nothing now: what it did before was not remembered. Pick a use in the game's Keybindings screen (Esc, Options).",
    ", and %s do nothing now: what they did before was not remembered. Pick a use in the game's Keybindings screen (Esc, Options).")
end

-- What the addon knows of the other eight classes was a third of its memory. Not at the top of each class file: whether the
-- client tells your class while the files load, nobody confirmed. While it does not ("ANY"), everything stays.
local function ownClassOnly(class)
  if class == "ANY" or #Profiles.forClass(class) == 0 then return end
  Profiles.keep(class)
  ns.SpellData = { [class] = ns.SpellData[class] }
  for site, classes in pairs(ns.TalentLinks) do ns.TalentLinks[site] = { [class] = classes[class] } end
end

local function start()
  ClassCoachDB = type(ClassCoachDB) == "table" and ClassCoachDB or {}
  ClassCoachCharDB = type(ClassCoachCharDB) == "table" and ClassCoachCharDB or {}
  local db = ClassCoachDB
  upgrade(db, UPGRADES, "the settings")
  upgrade(ClassCoachCharDB, CHAR_UPGRADES, "this character's settings")
  if ClassCoachCharDB.specChoice == nil then ClassCoachCharDB.specChoice = "auto" end
  for k, v in pairs(ns.Options.defaults()) do if db[k] == nil then db[k] = v end end
  ns.Options.sanitize(db, ClassCoachCharDB)
  for _, problem in ipairs(Profiles.problems or {}) do log("%s", problem) end
  C.tracker = Tracker.new()
  C.ledger = Mana.ledger()
  C.level = API.level()
  C.faction = API.faction()
  chooseProfile()
  ownClassOnly(C.class)
  local ok, err = pcall(rescan)
  if not ok then log("first scan error: %s", tostring(err)) end
  savedMana()
  savedCasts()
  ns.Panel.create(ClassCoachCharDB, ClassCoachDB)
  ns.Journey.create(ClassCoachCharDB, ClassCoachDB)
  ns.Options.register(function() safely("settings window", ns.Window.show, "Coach") end)
  -- The debug trace records on this computer if you said yes to it (UI/Trace.lua).
  -- Ten seconds in it notes what /coach check says, and the
  -- texts on screen that do not fit; then every minute the texts again (each problem once).
  C_Timer.After(4, function()
    safely("trace", ns.Trace.onLogin, { version = API.addonVersion(),
      who = ("%s %s level %s"):format(C.profile and C.profile.spec or "?", C.class or "?", tostring(C.level)) })
  end)
  C_Timer.After(10, function() if ns.Trace.recording() and C.check then safely("trace", C.check, true) end end)
  C_Timer.NewTicker(60, function() if ns.Trace.recording() then safely("trace", C.noteLayout, "on screen") end end)
  if #news > 0 then
    C_Timer.After(5, function() for _, line in ipairs(news) do say(line) end end)
  end
  -- A character's first time: the setup page of the settings window, once, out of combat.
  local char = ClassCoachCharDB
  if not char.welcomed then
    C_Timer.After(6, function()
      if char.welcomed or API.inCombat() or ns.Window.isOpen() then return end   -- never over a page you opened yourself: next time then
      char.welcomed = true
      safely("settings window", ns.Window.show, "start")
    end)
  end
end

local frame = CreateFrame("Frame")
C.refused = {}
C.keyElsewhere = {}   -- [spell name] = true: see UNIT_SPELLCAST_SUCCEEDED
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, ...)
  if event == "ADDON_LOADED" then
    if ... ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    if not API.forever then   -- any other version of the game: say so once and stay off
      self:SetScript("OnEvent", nil)
      print(API.NOT_FOREVER)
      return
    end
    local ok, err = pcall(start)
    if not ok then print("ClassCoach failed to start: " .. tostring(err)) return end
    -- The update loop runs on this always-shown frame, so hiding a panel never stops the coach.
    C.driver = self
    self:SetScript("OnUpdate", onUpdate)
    for e in pairs(handlers) do
      local fine
      if e == "UNIT_SPELLCAST_SUCCEEDED" or e == "UNIT_SPELLCAST_START" or e == "UNIT_SPELLCAST_SENT" or e == "UNIT_AURA" then
        fine = pcall(self.RegisterUnitEvent, self, e, "player")
      elseif e == "UNIT_COMBAT" then
        -- only your target: this event fires for every unit around you otherwise
        fine = pcall(self.RegisterUnitEvent, self, e, "target")
      else
        fine = pcall(self.RegisterEvent, self, e)
      end
      if not fine then C.refused[#C.refused + 1] = e end
    end
    return
  end
  local h = handlers[event]
  if not h or not C.profile then return end
  safely(event, h, ...)
end)
