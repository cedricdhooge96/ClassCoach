-- /coach, the reports for a mistake in the addon, the smart key's binding, and the minimap's addon menu.
local _, ns = ...
local C, API, Engine, Profiles, say, safely = ns.C, ns.API, ns.Engine, ns.Profiles, ns.say, ns.safely

local function describe(v)
  if issecretvalue and issecretvalue(v) then return "SECRET" end
  return tostring(v)
end

-- What the game hides, asked of the game: one answer for all nine classes. The chat gets the spells
-- it never hides (a chance for a new feature); the trace gets every answer, as three figures per
-- spell: its buff or debuff, its cast, its cooldown (0 never, 1 always, 2 it depends, ? no answer).
local LEVEL = { [0] = "never", "always", "it depends" }
local POWERS = { [0] = "mana", "rage", "focus", "energy", "combo points" }
local PARTS = { "buff", "cast", "cooldown" }
local function secrets(add, quiet)
  local powers = {}
  for kind = 0, #POWERS do powers[#powers + 1] = POWERS[kind] .. " " .. (LEVEL[API.powerSecrecy(kind)] or "unknown") end
  add("the game hides values: %s; hidden: %s", tostring(API.hidesValues()), table.concat(powers, ", "))
  local never, classes = {}, {}
  for class in pairs(ns.SpellData) do if not quiet or class == C.class then classes[#classes + 1] = class end end
  table.sort(classes)
  for _, class in ipairs(classes) do
    local all = {}
    for name, data in pairs(ns.SpellData[class]) do
      local answers, open = { API.spellSecrecy(data.ids[#data.ids]) }, {}
      for i, part in ipairs(PARTS) do
        if answers[i] == 0 then open[#open + 1] = part end
        answers[i] = tostring(answers[i] or "?")
      end
      all[#all + 1] = name .. " " .. table.concat(answers, "", 1, #PARTS)
      if open[1] then never[#never + 1] = ("%s (%s)"):format(name, table.concat(open, ", ")) end
    end
    table.sort(all)
    for from = 1, #all, 10 do   -- a line of the trace is cut off at 300 letters
      ns.Trace.add("check", "secrets %s: %s", class, table.concat(all, ", ", from, math.min(from + 9, #all)))
    end
  end
  table.sort(never)
  add("spells never hidden: %s", #never > 0 and table.concat(never, ", ") or "none")
end

-- Whether a value comes through, never the value: a target's name may be a player's.
local function seen(fn, unit)
  local v = API.try(fn, unit)
  if v == nil then return "nothing" end
  return API.plain(v) == nil and "hidden" or "readable"
end

-- What the coach makes of this moment, for the reads that no test can settle. "nil" is "unknown".
local function reads(add)
  local s = C.lastState
  if not s then return end
  local sources = {}
  for _, page in ipairs(C.profile.sources) do sources[#sources + 1] = ("%s, %s (read %s)"):format(tostring(page.site), tostring(page.for_), tostring(page.read)) end
  add("sources of the profile: %s", #sources > 0 and table.concat(sources, "; ") or "none noted")
  local first, swapped = API.mainBar()
  add("form %s, stealth %s; main bar starts at button %d (%s)", tostring(s.form), tostring(s.stealthed), first, swapped and "another bar stands in for it" or "your own")
  add("%s %s of %s, combo points %s, counted %s", tostring(s.powerKind or "mana"), tostring(s.power), tostring(s.maxPower), tostring(s.points), tostring(s:comboPoints()))
  add("target casts %s, attacks you %s; enemies in the fight %d; pet out %s, dead %s, mood %s", tostring(s.targetCasting), tostring(s.tanking), s:enemies(),
    tostring(s.pet.out), tostring(s.pet.dead), tostring(s.pet.happy))
  add("main hand %s%s, off hand %s, ranged %s; buff on them: %s, %s", tostring(s.mainHand), s.twoHand and " (both hands)" or "", tostring(s.offHandType),
    tostring(s.ranged), tostring(s.mainHandImbue or s.mainHandBuff), tostring(s.offHandImbue or s.offHandBuff))
  for _, f in ipairs(Engine.choices(C.profile, s)) do add("%s: on %s, best now %s, right %s", f.name, tostring(f.now), f.pick or "none", tostring(f.ok)) end
end

local ISSUES = "https://github.com/cedricdhooge96/ClassCoach/issues"

-- What the addon can read on this client, line by line. quiet = true: of what the game hides, only
-- your own class goes into the trace.
local function checkLines(quiet)
  local out = {}
  local function add(fmt, ...) out[#out + 1] = fmt:format(...) end
  local _, build, _, interface = API.try(GetBuildInfo)
  add("client build %s interface %s, project %s; WoW Forever: %s", describe(build), describe(interface), describe(WOW_PROJECT_ID),
    API.forever and "yes" or "NO")
  local gone = API.missing()
  add("Forever functions missing on this client: %s", #gone > 0 and table.concat(gone, ", ") or "none")
  add("class %s, level %s, profile %s %s (%s)", tostring(C.class), tostring(C.level), C.profile.class, C.profile.spec, tostring(C.profileWhy))
  add("%s", ns.Talents.describe())
  local have = API.talents()
  for _, p in ipairs(have and Profiles.forClass(C.class) or {}) do
    add("%s: %d of your talent points are in none of its builds", p.spec, Engine.pointsOutside(C.buildsFor(p), have))
  end
  add("talents read by name: %s; talent window found: %s; build: %s", have and (#have.list .. " (" .. have.spent .. " points spent)") or "none",
    tostring(ns.Talents.window() ~= nil), C.talentState and C.talentState.build.name or "none")
  local legacy = Engine.legacy(ns.LegacyData, { level = C.level or 1, class = C.class, professions = API.professions() }, C.legacyNow(GetTime()), ClassCoachCharDB.legacyGoal)
  add("Legacy points: earned %s, spent %s, free %s, most %s; perks readable %s; list %s, next %s", tostring(legacy.earned), tostring(legacy.spent), tostring(legacy.free),
    tostring(legacy.cap), tostring(legacy.readable), legacy.goal, tostring(Engine.nextLegacy(legacy)))
  local profs = {}
  for _, p in ipairs(API.professions() or {}) do profs[#profs + 1] = ("%s %s/%s"):format(p.name, tostring(p.skill), tostring(p.max)) end
  add("professions: %s", #profs > 0 and table.concat(profs, ", ") or "none read")
  add("mana now %s / %s (combat %s)", describe(API.try(UnitPower, "player", 0)), describe(API.try(UnitPowerMax, "player", 0)), tostring(API.inCombat()))
  secrets(add, quiet)
  reads(add)
  add("right now: your health %s; your target's name %s, type %s, id %s, health %s", seen(UnitHealth, "player"), seen(UnitName, "target"),
    seen(UnitCreatureType, "target"), seen(UnitGUID, "target"), seen(UnitHealth, "target"))
  local names = {}
  for key, sp in pairs(C.spells) do
    local usable, short = API.usable(sp.id)
    names[#names + 1] = ("%s id %s cost %s ready %s usable %s short %s key %s"):format(key, tostring(sp.id), sp.power and sp.power .. " " .. sp.powerKind or tostring(sp.cost),
      tostring(API.ready(sp.id)), tostring(usable), tostring(short), tostring(C.keys[sp.name]))
    local own, book, bar = API.texture(sp.id), API.bookIcons[sp.name], API.barIcons[sp.name]
    if (book and book ~= own) or (bar and bar ~= own) then
      names[#names] = names[#names] .. (" | icon: id %s, spellbook %s, bar %s"):format(tostring(own), tostring(book), tostring(bar))
    end
  end
  table.sort(names)
  for _, l in ipairs(names) do add("%s", l) end
  local costs = {}
  for _, p in ipairs(C.probes) do costs[#costs + 1] = p.cost end
  add("mana probes: %s", table.concat(costs, " "))
  local _, mode = API.targetKey()
  add("enemies told apart by: %s; pet family %s; saved demon %s", tostring(mode), tostring(API.petFamily()), tostring(ClassCoachCharDB.demon))
  local kill = ClassCoachCharDB.kill
  add("average kill time: %s (%s fights)", kill and ("%.1fs"):format(kill.avg) or "-", kill and kill.n or 0)
  local durations = {}
  for key, sp in pairs(C.spells or {}) do if sp.duration then durations[#durations + 1] = key .. " " .. sp.duration .. "s" end end
  table.sort(durations)
  add("damage over time: %s", table.concat(durations, ", "))
  add("built-in rotation assistant on this client: %s", tostring(C_AssistedCombat ~= nil))
  local st = ns.Smart.status()
  add("smart key: button %s, %s steps, at step %s (%s), key %s, wand written as %s", tostring(ns.Smart.button ~= nil), st.count,
    tostring(st.step), tostring(st.nextLabel), tostring(st.keys.next), tostring(API.shootText()))
  add("global cooldown readable: %s", tostring(API.gcdReadable()))
  for _, line in ipairs(C.barLines(API.barState())) do add("bars: %s", line) end
  add("bars seen to leave the screen this session: %d", C.barsLost or 0)
  local clicks = ns.Click.describe()
  add("click to cast: buttons made %s%s; clickable now: %s", tostring(ns.Click.holder ~= nil), ns.Click.error and (" (" .. ns.Click.error .. ")") or "",
    #clicks > 0 and table.concat(clicks, ", ") or "nothing")
  add("bar highlight: style %s, on slot %s; cues played %s", tostring(ClassCoachDB.barGlow), tostring(ns.BarGlow.slot), tostring(ns.Panel.cues or 0))
  add("fonts: %s", not ns.Style.ownFonts and "the game's own (ClassCoach's typefaces are off: /coach set ownFonts on)"
    or ("ClassCoach's own on %d texts, the game's on %d; last refused: %s; put back because they drew nothing: %d"):format(ns.Style.dressed or 0,
      ns.Style.plain or 0, tostring(ns.Style.fontMissing or "none"), ns.Style.healed or 0))
  local pf, jf = ns.Panel.frame, ns.Journey.frame
  if pf and jf then
    for _, t in ipairs({ { "name", pf.name }, { "why", pf.why }, { "next key", pf.upcoming[1].key.text }, { "list line", jf.rows[1].label }, { "list hint", jf.hint } }) do
      add("  text %s: %s", t[1], ns.Style.describe(t[2]))
    end
  end
  add("main bar page %s; Shift+1..6 switch pages: %s", tostring(API.barPage()),
    tostring(API.plain(API.try(GetBindingAction, "SHIFT-2")) == "ACTIONPAGE2"))
  add("actions the game blocked this session: %s", C.blocked and table.concat(C.blocked, " | ") or "none")
  add("resists seen: %s matched to a cast, %s not", C.stats and C.stats.resists or 0, C.stats and C.stats.unmatched or 0)
  add("mana bar drawn by the game: %s; percent function %s, readable %s", tostring(not ns.Panel.manaRefused),
    tostring(UnitPowerPercent ~= nil), tostring(API.manaPct() ~= nil))
  add("buffs readable %s, weapon buff %s, wand %s", tostring(C.buffs ~= nil), tostring(API.weaponBuff(0)), tostring(C.hasWand))
  -- the two Forever reads a melee profile leans on: are they there in a real fight?
  local swings = C.tracker.swingTimes
  add("swings timed %d (last %s s apart), in melee range %s", #swings,
    swings[2] and ("%.1f"):format(swings[#swings] - swings[#swings - 1]) or "?", tostring(API.inMeleeRange()))
  add("events refused: %s", #C.refused > 0 and table.concat(C.refused, " ") or "none")
  add("errors logged: %d (see ClassCoachDB.log after /reload)", ClassCoachDB.log and #ClassCoachDB.log or 0)
  return out
end

-- Notes them in the debug trace, so /coach trace export carries them, and prints them.
-- quiet = true: no chat, for the snapshot after login.
function C.check(quiet)
  local out = checkLines(quiet)
  for _, l in ipairs(out) do ns.Trace.add("check", "%s", l) end
  for _, l in ipairs(ns.Style.layoutCheck()) do ns.Trace.add("layout", "%s", l) end
  if quiet then return end
  for _, l in ipairs(out) do print("|cff9aa0a8" .. l .. "|r") end
  ClassCoachDB.report = out
end

-- What the addon caught in itself: the last `most` lines of its log, and what is paused or blocked.
local function errorLines(most)
  local list, out = ClassCoachDB.log or {}, {}
  local function add(...) out[#out + 1] = table.concat({ ... }) end
  add(#list, " problem(s) recorded by the addon", #list > 0 and "; the latest:" or ".")
  for i = math.max(1, #list - most + 1), #list do add(tostring(list[i])) end
  if C.lastError then add("last refresh error: ", tostring(C.lastError)) end
  if C.refused and #C.refused > 0 then add("events the game refused: ", table.concat(C.refused, ", ")) end
  if C.blocked then add("blocked actions: ", table.concat(C.blocked, " | ")) end
  if ns.Smart.error then add("smart key: ", tostring(ns.Smart.error)) end
  if C.macrosPaused then add("automatic macro updates are paused until /reload") end
  if C.barPaused then add("automatic bar filling is paused until /reload") end
  return out
end

-- Everything a report of a mistake needs, in one text. Player names are taken out: it is meant for a public page.
local function reportText()
  local out = { "ClassCoach " .. tostring(API.addonVersion()) .. ". What went wrong (please write it here):", "", "" }
  local function part(title, lines)
    out[#out + 1] = "== " .. title
    for _, l in ipairs(lines) do out[#out + 1] = ns.Trace.anonymous(l) end
    out[#out + 1] = ""
  end
  part("problems", errorLines(25))
  part("what the addon reads", checkLines(true))
  part("texts on screen that do not fit", ns.Style.layoutCheck())
  part("when the bars went", C.barsGone and C.barLines(C.barsGone) or { "they did not" })
  part("debug trace", { ns.Trace.status() })
  return table.concat(out, "\n")
end

-- Puts the smart key on a key. Returns whether the game took it, and what to tell the player: also
-- what the key did before, so a button that lost its key is no surprise. Without a plan no key is
-- taken from the player: it would do nothing.
local NO_PLAN = "There is no plan to put on the smart key yet for this class and level."
function C.bindSmartKey(key)
  if API.inCombat() then return false, "The smart key can only be set up out of combat." end
  local name, before = ns.Smart.pretty(key), API.plain(API.try(GetBindingAction, key))
  local does = type(before) == "string" and before ~= "" and tostring(API.plain(API.try(GetBindingName, before)) or before)
  if does and not ns.Smart.mayTake(before) then return false, ("%s is your key for \"%s\", which you cannot do without. Pick another one."):format(name, does) end
  ClassCoachDB.smartKey, C.smartWanted = true, true
  C.syncMacros(false)   -- it uses a few CC macros (wand, demon, attack)
  if not C.syncSmart() then return false, "The smart key could not be set up on this client. /coach debug makes a report." end
  if #ns.Smart.describe() == 0 then return false, NO_PLAN end
  local bound, dead = ns.Smart.bind(key)
  if not bound then return false, "The game does not take " .. name .. " as a key. Pick another one." end
  local said = name .. " is your smart key now."
  if does and not before:find(ns.Smart.NAME, 1, true) then
    said = ("%s It used to be \"%s\", which no longer has this key."):format(said, does)
  end
  return true, said .. ns.Smart.deadKeys(dead)
end

-- The settings are ClassCoach's own window (UI/Window.lua). The addon never
-- opens the game's Settings window itself: an addon showing one of the game's
-- panels is a known way to make protected frames (action bars, the pet bar)
-- misbehave in combat.
local function openSettings(page)
  safely("settings window", ns.Window.toggle, page)
end

-- The minimap's addon menu (the client looks these up by name)
function ClassCoach_OnAddonCompartmentClick() safely("addon menu", openSettings) end
function ClassCoach_OnAddonCompartmentEnter(_, button)
  safely("addon menu", function()
    if not GameTooltip or not button then return end
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText("ClassCoach", 1, 0.82, 0.2)
    GameTooltip:AddLine("Click for the settings. /coach help lists the commands.", 0.9, 0.9, 0.9)
    GameTooltip:Show()
  end)
end
function ClassCoach_OnAddonCompartmentLeave() safely("addon menu", function() if GameTooltip then GameTooltip:Hide() end end) end

SLASH_CLASSCOACH1, SLASH_CLASSCOACH2 = "/coach", "/classcoach"

-- Every command once: its names and what it does. The ones with a `help` line are for every
-- player; the rest are buttons in the settings window, or for finding a mistake in the addon,
-- and are left out of /coach help: twenty lines helped nobody.
local COMMANDS
local function printHelp()
  say("Coach for " .. C.profile.spec .. ". Commands:")
  for _, c in ipairs(COMMANDS) do if c.help then print("  " .. c.help) end end
end

COMMANDS = {
  { "", "options", "config", "settings",
    help = "/coach - the settings window: first setup, your bars, your talents",
    run = function() openSettings() end },
  { "use",
    help = "/coach use - which buff, armor or stance to use now, and why",
    run = function() ns.Window.show("use") end },
  { "legacy",
    help = "/coach legacy - your Legacy points: which perk to take next, and why",
    run = function() ns.Window.show("legacy") end },
  { "smart",
    help = "/coach smart 1 - one key for the whole fight, here on 1. Any key works",
    run = function(arg)
      local key = arg:match("^next%s+(%S+)$") or arg:match("^%S+$")   -- "next": how it was written while there were two keys
      if API.inCombat() then say("The smart key can only be set up out of combat.") return end
      if key then
        local taken, said = C.bindSmartKey(key:upper())
        say(said)
        if not taken then return end
      else
        C.smartWanted = true
        C.syncMacros(false)
        C.syncSmart()
      end
      local steps = ns.Smart.describe()
      if #steps == 0 then say(NO_PLAN) return end
      say("Smart key steps: " .. table.concat(steps, ", ") .. ".")
      say("It only moves on when a spell really went off: out of range or not ready, press it again. It starts over on a new target and after a fight.")
      say(ns.Smart.key() and ("Key: %s."):format(ns.Smart.key()) or "No key yet: type /coach smart 1, or any other key.")
    end },
  { "bar",
    help = "/coach bar - puts your spells on empty buttons of your action bars",
    run = function(arg)
      local mode = arg:lower()
      if mode == "reset" or mode == "replace" then C.resetBars()   -- "replace" (0.25) overwrote without a way back
      elseif mode == "undo" then C.undoBars()
      else C.setupBar(mode == "preview" and mode or nil) end
    end },
  { "build",
    help = "/coach build - your talent build. Put a link of Icy Veins' or Warcraft Tavern's talent calculator behind it to follow that one",
    run = function(arg)
      -- which talent build to follow: a number from the list, "auto", or a calculator link
      local list = C.buildsFor(C.profile)
      local wanted = arg:lower()
      if arg:find("://", 1, true) or arg:find("talent%-calculator") then
        local order, site = Engine.decodeBuild(arg, C.class, ns.TalentLinks)
        if not order then say(site) return end
        ClassCoachCharDB.buildLink, ClassCoachCharDB.build = arg, "custom"
        C.customBuild = nil
        say(("Following your %s link: %d talent points."):format(site, #order))
      elseif wanted == "auto" then
        ClassCoachCharDB.build = "auto"
      elseif wanted == "mine" or wanted == "custom" then
        if not C.pastedBuild() then say("You have not pasted a link yet. Type /coach build and the link.") return end
        ClassCoachCharDB.build = "custom"
      elseif tonumber(wanted) then
        if not list[tonumber(wanted)] then say("There is no build number " .. wanted .. ". Type /coach build to see the list.") return end
        ClassCoachCharDB.build = Engine.buildId(list[tonumber(wanted)])
      elseif wanted ~= "" then
        say("Type /coach build to see the list, /coach build 2 to pick one, /coach build auto, or /coach build and a calculator link.")
        return
      end
      C.journey = nil
      local state = C.refreshTalents()
      if not state then
        say("No talent build for this class yet. Paste one: /coach build and an Icy Veins or Warcraft Tavern talent calculator link.")
        return
      end
      for i, b in ipairs(list) do
        print(("  %d. %s%s"):format(i, b.name, b == state.build and "   <- you follow this one" or ""))
      end
      local mine = C.pastedBuild()
      if mine then print(("  mine. %s%s"):format(mine.name, mine == state.build and "   <- you follow this one" or "")) end
      local plan = state.plan
      if state.how == "auto" then print("  Picked automatically: the build that fits the talents you already have.") end
      if not plan.readable then
        print("  The game did not give your talents, so I cannot tell where you are in it.")
      else
        local nextUp = Engine.nextTalent(plan)
        print(("  %d of %d points taken. %s"):format(plan.taken, #plan.steps, nextUp and ("Next: " .. nextUp .. ".") or "The build is complete."))
        if plan.extra > 0 then
          local names = {}
          for _, off in ipairs(plan.offPlan) do names[#names + 1] = ("%s x%d"):format(off.name, off.extra) end
          print(("  Outside this build: %s."):format(table.concat(names, ", ")))
        end
        if plan.ahead > 0 then print(("  %d point%s you took earlier than this build does."):format(plan.ahead, plan.ahead == 1 and "" or "s")) end
        if #plan.unknown > 0 then print("  Not in your talent window: " .. table.concat(plan.unknown, ", ") .. ".") end
      end
      print("  Open your talents (N): the next talent is lit there.")
    end },
  { "demo",
    help = "/coach demo - see everything the coach can show, and drag it where you like",
    run = function() C.toggleDemo() end },
  { "last",
    help = "/coach last - the report of your last fight again",
    run = function()
      local r = C.lastReport
      if not r then say("No fight yet.") return end
      say(r.headline)
      if r.casts then say(r.casts) end
      for _, tip in ipairs(r.tips) do say("• " .. tip) end
    end },
  { "debug",
    help = "/coach debug - something wrong? This makes a report, and says where to send it",
    run = function()
      ns.Trace.window({ title = "Report a mistake", address = ISSUES, text = reportText(),
        help = "1. Open this address in your browser and make a new issue.  2. Press Ctrl+C here and paste it there, with a line on what went wrong. Player names are not in it." })
    end },
  { "help", "?", run = printHelp },

  { "set",
    run = function(arg)
      -- /coach set compact on     /coach set opacity 40     /coach set (lists them)
      local key, value = arg:match("^(%S+)%s*(.*)$")
      local option = key and ns.Options.find(key)
      if not option then
        say("Settings: " .. table.concat(ns.Options.keys(), ", ") .. ". Example: /coach set compact on")
        return
      end
      local store = option.perChar and ClassCoachCharDB or ClassCoachDB
      local v = ns.Options.read(option, value)
      if value == "" and option.kind == "check" then v = not store[option.key] end
      if type(v) == "number" then v = math.max(option.min, math.min(option.max, v)) end
      local taken = v ~= nil and ns.Options.set(ClassCoachDB, ClassCoachCharDB, option.key, v)
      if value ~= "" and not taken then
        local names = {}
        for _, choice in ipairs(option.choices and option.choices() or {}) do names[#names + 1] = choice[1] end
        say(("\"%s\" does not fit \"%s\". Use %s."):format(value, option.name, option.kind == "check" and "on or off"
          or option.kind == "slider" and ("a number from %s to %s"):format(option.min, option.max) or "one of: " .. table.concat(names, ", ")))
      end
      say(("%s = %s"):format(option.name, tostring(store[option.key])))
      safely("settings window", ns.Window.refresh)
    end },
  { "pages",
    run = function()
      if API.inCombat() then say("Key bindings can only be changed out of combat.") return end
      local freed = API.freePageKeys()
      if #freed > 0 then say("Shift+number no longer switches bar pages (" .. table.concat(freed, ", ") .. "), and your main bar is back on page 1.")
      else say("Shift+number was not switching pages (or you already changed those keys). Main bar set to page 1.") end
    end },
  { "macros",
    run = function()
      if not C.profile.macros then say("No macros for " .. C.profile.spec .. " yet.") return end
      if API.inCombat() then say("Macros can only be made out of combat. Try again after the fight.") return end
      local results = C.syncMacros(false)
      if #results == 0 then say("Nothing to make yet: you don't know the spells for them.") return end
      local WORDS = { created = "created", updated = "updated", same = "already up to date",
        full = "not made: your character macro list is full", combat = "not made: in combat" }
      for _, r in ipairs(results) do
        say(("%s: %s.%s"):format(r.name, WORDS[r.result] or "could not be made", r.about and (" " .. r.about) or ""))
      end
      say("Open /macro, pick your character's tab and drag them onto your action bar. They update themselves when you learn new spells.")
      C.rescanSoon()
    end },
  { "bars",
    run = function()
      say("The game's action bars, as ClassCoach sees them (it only looks, it never changes them):")
      for _, line in ipairs(C.barLines(API.barState())) do print("  " .. line) end
      print(("  seen to leave the screen this session: %d time%s"):format(C.barsLost or 0, (C.barsLost or 0) == 1 and "" or "s"))
      if C.barsGone then for _, line in ipairs(C.barLines(C.barsGone)) do print("  when they went: " .. line) end end
    end },
  { "tips",
    run = function()
      say("Habits that Forever guides agree on:")
      for i, tip in ipairs(ns.JourneyData.tips or {}) do print(("  %d. %s"):format(i, tip)) end
    end },
  { "professions", "profession", "prof",
    run = function()
      local who = C.profile.class == "ANY" and (C.class or "character") or (C.profile.spec .. " " .. C.profile.class:sub(1, 1) .. C.profile.class:sub(2):lower())
      local lines = Engine.professionReport(API.professions(), who, C.journeyOptions())
      say(lines[1])
      for i = 2, #lines do print(lines[i]) end
    end },
  { "fonts",
    run = function()
      local lines = ns.Style.probe()
      if #lines > 0 then say("Font test card shown at the top of the screen. Its results:") end
      for _, line in ipairs(lines) do print("  " .. line) end
    end },
  { "reset",
    run = function() ns.Panel.resetPosition(); ns.Journey.reset(); say("Both panels are back where they started.") end },
  { "hide",
    run = function() ClassCoachDB.showCoach = false end },
  { "errors",
    run = function(arg)
      -- "/coach errors on": let the game show Lua errors, with the addon's name on each
      if arg:lower() == "on" or arg:lower() == "off" then
        local shown = arg:lower() == "on"
        local now = API.showErrors(shown)
        if now ~= shown then
          say("The game did not accept that. Type this instead: /console scriptErrors " .. (shown and "1" or "0"))
        elseif shown then
          say("The game will now show errors as they happen. The window names the addon and the line: put a screenshot of the first one in your report (/coach debug says where).")
        else
          say("The game no longer shows error windows.")
        end
        return
      end
      for i, line in ipairs(errorLines(8)) do if i == 1 then say(line) else print("  " .. line) end end
      print("  To see errors from any addon as they happen: /coach errors on")
    end },
  { "check",
    run = function() C.check() end },
  { "trace",
    run = function(arg) ns.Trace.command(arg) end },
  { "layout",
    run = function()
      -- asks the game which of ClassCoach's texts on screen do not fit
      local issues = ns.Style.layoutCheck()
      if #issues == 0 then say("Every ClassCoach text on screen fits.")
      else
        say(("%d texts on screen do not fit:"):format(#issues))
        for i = 1, math.min(#issues, 15) do print("  " .. issues[i]) end
      end
      for _, line in ipairs(issues) do ns.Trace.add("layout", "%s", line) end
    end },
  { "setup", "start", run = function() safely("settings window", ns.Window.show, "start") end },
  { "share", run = function() safely("settings window", ns.Window.show, "share") end },
  { "talents",
    run = function()
      -- what the marks on the talent window found, and anything that went wrong drawing them
      say(ns.Talents.describe())
      for _, line in ipairs(ClassCoachDB.log or {}) do
        if line:lower():find("talent", 1, true) then print("  " .. line) end
      end
    end },
  { "show", run = function() ClassCoachDB.showCoach = true end },
  { "spec",
    run = function(arg)
      local wanted = arg:lower()
      local choice = (wanted == "" or wanted == "auto") and "auto" or nil
      for _, p in ipairs(Profiles.forClass(C.class)) do
        if p.spec:lower() == wanted then choice = p.spec end
      end
      if not choice then
        local specs = {}
        for _, p in ipairs(Profiles.forClass(C.class)) do specs[#specs + 1] = p.spec end
        say("No profile called \"" .. arg .. "\". Available: auto" .. (#specs > 0 and (", " .. table.concat(specs, ", ")) or ""))
      else
        ClassCoachCharDB.specChoice = choice
        C.chooseProfile(); C.rescanSoon()
        say("Profile: " .. C.profile.spec .. " (" .. tostring(C.profileWhy) .. ")")
      end
    end },
}

local BY_NAME = {}
for _, c in ipairs(COMMANDS) do for _, name in ipairs(c) do BY_NAME[name] = c end end

local function command(msg)
  if not C.profile or type(ClassCoachDB) ~= "table" then say("Still loading: try again in a moment.") return end
  local cmd, arg = tostring(msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  local known = BY_NAME[(cmd or ""):lower()]
  if known then known.run(arg or "") else say("I don't know that one. Type /coach help.") end
end

-- A command can never raise an error into the game either. The settings window's
-- buttons run the same commands through C.run, so a button and its /coach command
-- can never do two different things.
function C.run(msg)
  if not API.forever then print(API.NOT_FOREVER) return end
  local ok = safely("command /coach " .. tostring(msg), command, msg)
  if not ok then say("That command hit a problem. Type /coach debug: it makes a report and says where to send it.") end
end
SlashCmdList.CLASSCOACH = C.run
