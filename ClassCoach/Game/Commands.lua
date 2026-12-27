-- /coach, what /coach check prints, and the minimap's addon menu.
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
  add("main hand %s%s, off hand %s, ranged %s; buff on them: %s, %s", tostring(s.mainHand), s.twoHand and " (both hands)" or "", tostring(s.offHand),
    tostring(s.ranged), tostring(s.mainHandImbue or s.mainHandBuff), tostring(s.offHandImbue or s.offHandBuff))
  for _, f in ipairs(Engine.choices(C.profile, s)) do add("%s: on %s, best now %s, right %s", f.name, tostring(f.now), f.pick, tostring(f.ok)) end
end

-- quiet = true: only into the trace (no chat), for the snapshot after login
local function check(quiet)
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
  -- everything above also goes into the debug trace, so /coach trace export carries it
  for _, l in ipairs(out) do ns.Trace.add("check", "%s", l) end
  for _, l in ipairs(ns.Style.layoutCheck()) do ns.Trace.add("layout", "%s", l) end
  if quiet then return end
  for _, l in ipairs(out) do print("|cff9aa0a8" .. l .. "|r") end
  ClassCoachDB.report = out
end
C.check = check

-- The settings are ClassCoach's own window (UI/Window.lua). The addon never
-- opens the game's Settings window itself: an addon showing one of the game's
-- panels is a known way to make protected frames (action bars, the pet bar)
-- misbehave in combat. The game's page (Esc > Options > AddOns) is there too.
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

-- Every command once: its names, its lines in /coach help (without `help` it is left out there) and what it does.
local COMMANDS
local function printHelp()
  for _, c in ipairs(COMMANDS) do
    for _, line in ipairs(type(c.help) == "table" and c.help or { c.help }) do print("  " .. line) end
  end
end
local function unknown()
  say("Coach for " .. C.profile.spec .. ". Commands:")
  printHelp()
end

COMMANDS = {
  { "", "options", "config", "settings",
    help = "/coach — the settings window (/coach setup: the first-time setup; /coach share: your settings as one line)",
    run = function() openSettings() end },
  { "set",
    help = "/coach set — change a setting from chat",
    run = function(arg)
      -- /coach set compact on     /coach set opacity 40     /coach set (lists them)
      local key, value = arg:match("^(%S+)%s*(.*)$")
      local option = key and ns.Options.find(key)
      if not option then
        say("Options: " .. table.concat(ns.Options.keys(), ", ") .. ". Example: /coach set compact on")
      else
        local store = option.perChar and ClassCoachCharDB or ClassCoachDB
        local v = value:lower()
        if option.kind == "check" then
          if v == "" then store[option.key] = not store[option.key] else store[option.key] = (v == "on" or v == "1" or v == "true" or v == "yes") end
        elseif option.kind == "slider" then
          local n = tonumber(v)
          if n then store[option.key] = math.max(option.min, math.min(option.max, n)) end
        elseif value ~= "" then
          -- a setting with a list: take the value or its name, whatever the capitals
          local picked, names = nil, {}
          for _, choice in ipairs(option.choices()) do
            names[#names + 1] = choice[1]
            if choice[1]:lower() == v or choice[2]:lower() == v then picked = choice[1] end
          end
          if picked then store[option.key] = picked else say("Choose one of: " .. table.concat(names, ", ") .. ".") end
        end
        say(("%s = %s"):format(option.name, tostring(store[option.key])))
        safely("settings window", ns.Window.refresh)
      end
    end },
  { "pages",
    help = "/coach pages — stop Shift+number from switching your main bar to an empty page",
    run = function()
      if API.inCombat() then say("Key bindings can only be changed out of combat.") return end
      local freed = API.freePageKeys()
      if #freed > 0 then say("Shift+number no longer switches bar pages (" .. table.concat(freed, ", ") .. "), and your main bar is back on page 1.")
      else say("Shift+number was not switching pages (or you already changed those keys). Main bar set to page 1.") end
    end },
  { "macros",
    help = "/coach macros — create or refresh this class's helper macros (out of combat)",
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
  { "bar",
    help = {
      "/coach bar — lay out three bars by purpose: fight (main bar), react (Action Bar 2), prepare (Action Bar 3). Empty buttons only; \"preview\" just lists, \"replace\" overwrites",
      "/coach bar reset — make those three bars exactly the coach's layout: what you can use, side by side without gaps, and every other button emptied. /coach bar undo puts back what was there" },
    run = function(arg)
      local mode = arg:lower()
      if mode == "reset" then C.resetBars()
      elseif mode == "undo" then C.undoBars()
      else C.setupBar((mode == "replace" or mode == "preview") and mode or nil) end
    end },
  { "bars",
    help = "/coach bars — what ClassCoach can see of the game's action bars, for when they vanish",
    run = function()
      say("The game's action bars, as ClassCoach sees them (it only looks, it never changes them):")
      for _, line in ipairs(C.barLines(API.barState())) do print("  " .. line) end
      print(("  seen to leave the screen this session: %d time%s"):format(C.barsLost or 0, (C.barsLost or 0) == 1 and "" or "s"))
      if C.barsGone then for _, line in ipairs(C.barLines(C.barsGone)) do print("  when they went: " .. line) end end
    end },
  { "tips",
    help = "/coach tips — ten preparation habits from Forever guides",
    run = function()
      say("Habits that Forever guides agree on:")
      for i, tip in ipairs(ns.JourneyData.tips or {}) do print(("  %d. %s"):format(i, tip)) end
    end },
  { "build",
    help = "/coach build — the talent build you follow; paste an Icy Veins or Warcraft Tavern calculator link after it to follow that one",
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
        ClassCoachCharDB.build = tonumber(wanted)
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
      print("  Open your talents (N): the next talent has a gold frame.")
    end },
  { "professions", "profession", "prof",
    help = "/coach professions — which two professions suit your class and goal, and what to do next in each",
    run = function()
      local who = C.profile.class == "ANY" and (C.class or "character") or (C.profile.spec .. " " .. C.profile.class:sub(1, 1) .. C.profile.class:sub(2):lower())
      local lines = Engine.professionReport(API.professions(), who, C.professionOptions())
      say(lines[1])
      for i = 2, #lines do print(lines[i]) end
    end },
  { "fonts",
    help = "/coach fonts — a test card for ClassCoach's own typefaces: which sizes and uses this client draws",
    run = function()
      local lines = ns.Style.probe()
      if #lines > 0 then say("Font test card shown at the top of the screen. Its results:") end
      for _, line in ipairs(lines) do print("  " .. line) end
    end },
  { "demo",
    help = "/coach demo — play the coach's states with your own spells, out of combat, to see and place it",
    run = function() C.toggleDemo() end },
  { "smart",
    help = "/coach smart — the smart key: one key that walks the coach's plan (shows its steps and keys)",
    run = function(arg)
      local what, key = arg:match("^(%S+)%s+(%S+)$")
      if not what and arg:match("^%S+$") then what, key = "next", arg end   -- /coach smart 1
      if API.inCombat() then say("The smart key can only be set up out of combat.") return end
      C.smartWanted = true
      C.syncMacros(false)   -- it uses a few CC macros (wand, demon, attack)
      if not C.syncSmart() then say("The smart key could not be set up on this client. /coach check shows why.") return end
      if what then
        -- a key can do one thing: say what it did before, so a bar button losing its key is no surprise
        local before = API.plain(API.try(GetBindingAction, key:upper()))
        if ns.Smart.bind(what:lower(), key:upper()) then
          say(("Smart key: %s is now on %s."):format(what:lower(), key:upper()))
          if type(before) == "string" and before ~= "" and not before:find("ClassCoachSmartButton", 1, true) then
            say(("%s used to be \"%s\". That no longer has this key; give it another under Esc > Options > Keybindings."):format(key:upper(), before))
          end
        else say("Use: /coach smart 1   (the key you want)") end
      end
      local st = ns.Smart.status()
      local steps = ns.Smart.describe()
      if #steps == 0 then
        say("There is no plan to put on the smart key yet for this class and level.")
        return
      end
      say("Smart key steps: " .. table.concat(steps, ", ") .. ".")
      say("It only moves on when a spell really went off: out of range or not ready, press it again. It starts over on a new target and after a fight.")
      say(("Key: %s."):format(st.keys.next or "not bound"))
      if not st.keys.next then
        say("Bind it in Esc > Options > Keybindings > AddOns > ClassCoach, or type /coach smart 1.")
      end
    end },
  { "last",
    help = "/coach last — repeat the last fight report",
    run = function()
      local r = C.lastReport
      if not r then say("No fight yet.") return end
      say(r.headline)
      if r.casts then say(r.casts) end
      for _, tip in ipairs(r.tips) do say("• " .. tip) end
    end },
  { "reset",
    help = "/coach reset — put both panels back where they started",
    run = function() ns.Panel.resetPosition(); ns.Journey.reset(); say("Both panels are back where they started.") end },
  { "hide",
    help = "/coach hide | show — the coach panel",
    run = function() ClassCoachDB.showCoach = false end },
  { "errors",
    help = "/coach errors — problems the addon caught itself (for bug reports)",
    run = function(arg)
      -- "/coach errors on": let the game show Lua errors, with the addon's name on each
      if arg:lower() == "on" or arg:lower() == "off" then
        local shown = arg:lower() == "on"
        local now = API.showErrors(shown)
        if now ~= shown then
          say("The game did not accept that. Type this instead: /console scriptErrors " .. (shown and "1" or "0"))
        elseif shown then
          say("The game will now show errors as they happen. The window names the addon and the line: a screenshot of the first one is all I need.")
        else
          say("The game no longer shows error windows.")
        end
        return
      end
      -- what the addon itself caught, for a screenshot
      local list = ClassCoachDB.log or {}
      say(("%d problem(s) recorded by the addon%s."):format(#list, #list > 0 and "; the latest" or ""))
      for i = math.max(1, #list - 7), #list do print("  " .. tostring(list[i])) end
      if C.lastError then print("  last refresh error: " .. tostring(C.lastError)) end
      if C.refused and #C.refused > 0 then print("  events the game refused: " .. table.concat(C.refused, ", ")) end
      if C.blocked then print("  blocked actions: " .. table.concat(C.blocked, " | ")) end
      if ns.Smart.error then print("  smart key: " .. tostring(ns.Smart.error)) end
      if C.macrosPaused then print("  automatic macro updates are paused until /reload") end
      if C.barPaused then print("  automatic bar filling is paused until /reload") end
      print("  To see errors from any addon as they happen: /coach errors on")
    end },
  { "check",
    help = "/coach check — what the addon can read on this client (for bug reports)",
    run = function() check() end },
  { "trace",
    help = "/coach trace — the debug trace kept on this computer, if you allowed it (export, clear, consent)",
    run = function(arg) ns.Trace.command(arg) end },
  { "layout",
    help = "/coach layout — asks the game which ClassCoach texts on screen do not fit (cut short, not drawn, over each other)",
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
  { "help", "?", run = function() printHelp() end },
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
  { "lock", run = function() ClassCoachDB.locked = true; say("Panels locked.") end },
  { "unlock", run = function() ClassCoachDB.locked = false; say("Panels unlocked: drag each where you like.") end },
  { "scale",
    run = function(arg)
      if not tonumber(arg) then return unknown() end
      ClassCoachDB.scale = math.max(0.6, math.min(1.6, tonumber(arg)))
    end },
  { "show", run = function() ClassCoachDB.showCoach = true end },
  { "journey", run = function(arg) if arg == "reset" then ns.Journey.reset() else ClassCoachDB.journey = arg ~= "off" end end },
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
  if known then known.run(arg or "") else unknown() end
end

-- A command can never raise an error into the game either. The settings window's
-- buttons run the same commands through C.run, so a button and its /coach command
-- can never do two different things.
function C.run(msg)
  if not API.forever then print(API.NOT_FOREVER) return end
  local ok = safely("command /coach " .. tostring(msg), command, msg)
  if not ok then say("That command hit a problem. Type /coach errors to see it.") end
end
SlashCmdList.CLASSCOACH = C.run
