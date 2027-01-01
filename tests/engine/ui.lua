-- The settings window and its setup page, "What to use", the spellbook, the quiet coach, the
-- plate above the ring, the commands, sharing settings, and a plan that follows your mana on
-- a client that hides it.
local T = ...
local M = T.M
M.readable.mana = "rest"   -- this test sets your mana and looks at the advice that follows
local check, load, tick, cast, target, missing, errors, nextText = T.check, T.frozen, T.tick, T.cast, T.target, T.missing, T.errors, T.nextText

M.player({ class = "WARLOCK", className = "Warlock", level = 13, mana = 300, maxMana = 300,
  spells = {
    [686] = { name = "Shadow Bolt", cost = 25 }, [348] = { name = "Immolate", cost = 25 },
    [172] = { name = "Corruption", cost = 35 }, [980] = { name = "Bane of Agony", cost = 25 }, [1454] = { name = "Life Tap", cost = 0 },
    [687] = { name = "Demon Skin", cost = 50 }, [688] = { name = "Summon Imp", cost = 60 }, [5019] = { name = "Shoot", cost = 0 },
  },
  book = { 686, 348, 172, 980, 1454, 687, 688, 5019 }, equipped = { [18] = 11287 },
  pet = { family = "Imp" },
  actions = { [8] = 172, [62] = 5019 }, bindings = { ACTIONBUTTON8 = "8", MULTIACTIONBAR1BUTTON2 = "SHIFT-2" },
})
M.P.buffs = { ["Demon Skin"] = true, ["Well Fed"] = true }
local ns = load()
local f = tick(ns)
local G, W = ns.Glow, ns.Window

-- 0. Rule 3 of CLAUDE.md, kept by the source: a script handler in UI/ goes on with Style.on, or in a guard
local bare = {}
for _, path in ipairs(T.tocFiles()) do
  local source = path:find("/UI/", 1, true) and io.open(path):read("*a") or ""
  for at, call in source:gmatch("()SetScript(%b())") do
    if not call:find("guard(", 1, true) and not call:find(", nil)", 1, true) then
      bare[#bare + 1] = path .. ":" .. select(2, source:sub(1, at):gsub("\n", "")) + 1
    end
  end
end
check("every script handler in UI/ runs in a guard", #bare == 0, table.concat(bare, ", "))

-- 1. The shared glow
local g = G.new()
local spot = CreateFrame("Frame")
spot:SetSize(40, 40)
check("a glow lies over its target and takes no clicks", G.show(g, spot, "ants", "blue") and g.shown and g.target == spot and rawget(g, "mouse") == false)
check("marching ants: dashes in the colour you picked, and they move", g.dashes[1].shown and not g.halo.shown and g.colorKey == "blue" and g.scripts.OnUpdate ~= nil)
g.width, g.height = 40, 40
g.scripts.OnUpdate(g, 0.1)
local p1 = g.dashes[1].point[4]; M.advance(0.5); g.scripts.OnUpdate(g, 0.1)
check("...along the edge", g.dashes[1].point[4] ~= p1)
local _, _, flat = G.around(0.1, 40, 40)
local _, _, upright = G.around(0.35, 40, 40)
check("a dash lies flat on the top edge and upright on the sides", flat == true and upright == false)
check("a style that does not exist becomes the glow", G.style("rainbow") == "glow" and G.style("off") == "off")
G.show(g, spot, "off", "gold")
check("off hides it", not g.shown and rawget(g, "target") == nil)

-- 2. A step that is on no bar lights up in the spellbook
target({ name = "Boar", level = 12, hostile = true, guid = "Creature-1" })
M.advance(1); f = tick(ns)
check("the opener is on no bar: the coach says the spellbook lights it", f.name.text == "Bane of Agony" and f.status.text:find("Open your spellbook (it lights up there)", 1, true) ~= nil,
  f.name.text .. " / " .. f.status.text)
M.spellbook(true, { "Shadow Bolt", "Corruption" })
M.advance(1); f = tick(ns)
check("the book is open on another page: turn the pages", f.status.text:find("on another page of your spellbook", 1, true) ~= nil, f.status.text)
M.spellbook(true, { "Shadow Bolt", "Bane of Agony", "Corruption" })
M.advance(1); f = tick(ns)
local book = ns.Spellbook
check("on this page: it is lit, ready to drag", book.lit == "Bane of Agony" and book.holder.shown and book.holder.target == _G.MockSpellButton2
  and f.status.text:find("Drag the lit Bane of Agony", 1, true) ~= nil, f.status.text)
ClassCoachDB.barGlow = "off"; M.advance(1); f = tick(ns)
check("the bars' own light turned off: the spellbook's stays, in the glow", book.lit == "Bane of Agony" and book.holder.style == "glow")
ClassCoachDB.barGlow = "glow"
M.P.actions[7] = 980; M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); f = tick(ns)
check("once it is on a bar the spellbook goes dark", book.lit == nil and not f.status.text:find("spellbook", 1, true), f.status.text)
M.spellbook(false, {})

-- 3. Quiet when ready, loud when there is something to do
target(nil)
for _ = 1, 12 do M.advance(0.3); f = tick(ns) end
check("nothing targeted and nothing to prepare: the coach steps back", ns.Panel.quiet and math.abs(rawget(f, "alpha") - 0.5) < 0.01, tostring(rawget(f, "alpha")))
M.P.buffs["Demon Skin"] = nil; M.fire("UNIT_AURA", "player")
for _ = 1, 4 do M.advance(0.3); f = tick(ns) end
check("something to do before the pull: full again at once", not ns.Panel.quiet and rawget(f, "alpha") == 1, tostring(rawget(f, "alpha")))
M.P.buffs["Demon Skin"] = true; M.fire("UNIT_AURA", "player")
for _ = 1, 12 do M.advance(0.3); f = tick(ns) end
target({ name = "Boar", level = 12, hostile = true, guid = "Creature-2" })
for _ = 1, 3 do M.advance(0.3); f = tick(ns) end
check("an enemy targeted: full again", not ns.Panel.quiet and rawget(f, "alpha") == 1, tostring(rawget(f, "alpha")))
target(nil)

-- 4. The settings window, and the setup page a new character starts with
local function press(b) b.scripts.OnClick(b) end
local function key(k) W.frame.scripts.OnKeyDown(W.frame, k); M.advance(0) end
local function button(label)   -- the ClassCoach button with this text on it
  for _, b in ipairs(M.frames) do if rawget(b, "label") and b.label.text == label then return b end end
end
local function said() return table.concat(M.printed, " ") end
check("the first time, the setup page opens by itself, once", W.isOpen() and W.current == "start" and ClassCoachCharDB.welcomed == true, tostring(W.current))
check("no other question on top of it", ns.Trace.exportFrame == nil and ns.Trace.consent() == nil)
check("the window hangs from the top of the screen and ends above the ring", W.frame.point[1] == "TOP" and 768 + W.frame.point[3] - W.frame.height > 276 + 42)
local start = W.frame.pages.start
check("setup: the build you follow and its next talent", start.buildLine.text:find("You follow", 1, true) ~= nil, start.buildLine.text)
check("setup: the fight spells are not on the bars yet", start.steps[1].line.text == "Not every fight spell is on your bars yet.", start.steps[1].line.text)
M.P.bars = { false, true }; W.refresh()
check("setup: a bar that is switched off is named, with where to turn it on", start.steps[1].line.text == "Turn on Action Bar 2 (emergencies): Esc > Options > Action Bars.", start.steps[1].line.text)
M.P.bars = nil
press(button("Fill empty buttons")); M.advance(3); tick(ns); start.scripts.OnUpdate(start, 0.6)
check("setup: filled, and the step is done", start.steps[1].line.text == "Your fight spells are on your bars.", start.steps[1].line.text)

-- the keys pressed while the window is open are for the game, but in a fight nothing about them may change
local passes = {}
W.frame.SetPropagateKeyboardInput = function(_, on) passes[#passes + 1] = on end
key("W")
check("a key goes through to the game", W.isOpen() and passes[#passes] == true)
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
passes = {}
W.frame.scripts.OnKeyDown(W.frame, "ESCAPE")
check("in a fight the window leaves the keyboard alone", W.isOpen() and #passes == 0)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); tick(ns)

-- the demo from the window: the window steps aside, and the coach has the way back
press(button("Play the demo")); M.advance(0.5); f = tick(ns)
check("the demo closes the window that would cover it", ns.C.demo ~= nil and not W.isOpen())
check("...and the coach has a button that leads back", f.demoEnd.shown and f.demoEnd.label.text == "Done, back to settings" and f.note.shown)
press(f.demoEnd); f = tick(ns)
check("back on the same page, the demo over", ns.C.demo == nil and W.isOpen() and W.current == "start" and not f.demoEnd.shown)
SlashCmdList.CLASSCOACH("demo"); f = tick(ns); SlashCmdList.CLASSCOACH("demo"); W.close()
SlashCmdList.CLASSCOACH("demo"); f = tick(ns)
check("a demo that did not come from the window only stops", f.demoEnd.label.text == "Stop the demo")
press(f.demoEnd); f = tick(ns)
check("...without opening it", ns.C.demo == nil and not W.isOpen())

-- where /coach opens
SlashCmdList.CLASSCOACH("setup")
passes = {}
W.frame.scripts.OnKeyDown(W.frame, "ESCAPE")
check("Esc closes it, and is not for the game", not W.isOpen() and passes[1] == false and passes[#passes] == false)
M.advance(0)
check("...the next key is, from the next frame on", passes[#passes] == true)
SlashCmdList.CLASSCOACH("")
check("/coach, with the setup done: How you fight", W.isOpen() and W.current == "learn", tostring(W.current))
W.show("Talents"); W.close()
SlashCmdList.CLASSCOACH("")
check("/coach opens it again where you were", W.isOpen() and W.current == "Talents" and ClassCoachCharDB.page == "Talents")
ClassCoach_OnAddonCompartmentClick()
check("the minimap's addon menu closes it", not W.isOpen())
check("the game's own Settings window is never opened by the addon", M.settings.opened == nil)
local options = M.settings.buttons
check("the game's options page holds one button, which opens this window", M.settings.category.name == "ClassCoach" and #options == 1)
options[1].click()
check("...it does", W.isOpen() and W.current == "Coach")

local page = W.show("Action bars")
check("a section page lists its options", page.byKey.barGlow ~= nil and page.byKey.glowColor ~= nil and page.byKey.barFixed ~= nil and page.byKey.scale == nil)
local tile = page.previews[1]
W.scrollBy(tile.down - W.offset)
check("the preview wears the glow you picked", tile.glow.shown and tile.glow.style == "glow" and tile.glow.target == tile.button)
page.byKey.barGlow.step(1)
check("a list steps through its choices and the preview follows", ClassCoachDB.barGlow == "sparkles" and tile.glow.style == "sparkles", tostring(ClassCoachDB.barGlow))
page.byKey.glowColor.step(1)
check("the colour too", ClassCoachDB.glowColor == "blue" and tile.glow.colorKey == "blue")
local sw = page.byKey.barFixed
press(sw)
check("a switch turns a setting on, and shows it", ClassCoachDB.barFixed == true and sw.on == true)
press(sw)
page = W.show("Coach")
local sl = page.byKey.drinkAt
sl.slider.scripts.OnValueChanged(sl.slider, 73)
check("a slider snaps to its step", ClassCoachDB.drinkAt == 75 and sl.text.text == "75%", tostring(ClassCoachDB.drinkAt))
check("only the page you look at has a lit preview", not tile.glow.shown)
SlashCmdList.CLASSCOACH("set drinkAt 40")
check("/coach set: the open page catches up", sl.text.text == "40%", sl.text.text)
page = W.show("Talents")
check("the talent page: its preview has the look of the bars", page.byKey.learnNow ~= nil and page.previews[1].glow.style == "sparkles")
for _ = 1, 30 do W.scrollBy(48) end
check("the page scrolls, and stops at its end", (W.offset or 0) >= 0 and W.offset <= math.max(0, page:GetHeight()))

-- 4b. Commands
M.printed = {}; SlashCmdList.CLASSCOACH("help")
check("/coach help is short", #M.printed <= 11 and said():find("/coach use", 1, true) ~= nil and said():find("/coach debug", 1, true) ~= nil and not said():find("/coach check", 1, true), #M.printed)
M.printed = {}; SlashCmdList.CLASSCOACH("halp")
check("a word it does not know: one line", #M.printed == 1 and M.printed[1]:find("I don't know that one. Type /coach help.", 1, true) ~= nil, said())
for _, gone in ipairs({ "smart", "tips", "fonts", "share", "hide", "show", "talents", "layout", "errors", "bars" }) do
  M.printed = {}; SlashCmdList.CLASSCOACH(gone)
  check("/coach " .. gone .. " is gone", #M.printed == 1 and M.printed[1]:find("I don't know that one", 1, true) ~= nil and ClassCoachDB.showCoach == true, said())
end
M.printed = {}; SlashCmdList.CLASSCOACH("set compact yse")
check("/coach set refuses a word that is not on or off", ClassCoachDB.compact == false and said():find('"yse" does not fit', 1, true) ~= nil, said())
SlashCmdList.CLASSCOACH("set compact yes")
check("...takes the ones that are", ClassCoachDB.compact == true)
M.printed = {}; SlashCmdList.CLASSCOACH("set compact no"); SlashCmdList.CLASSCOACH("set drinkAt lots")
check("...and wants a number for a number", ClassCoachDB.compact == false and ClassCoachDB.drinkAt == 40 and said():find("Use a number from 20 to 90", 1, true) ~= nil, said())
ns.C.blocked = { "blocked: Other -> Something()" }
ns.API.log("Marida broke something")
SlashCmdList.CLASSCOACH("debug")
local report = ns.Trace.exportFrame
local text = report.box.text
check("/coach debug: one text with the problems, what it reads, the bars", report.shown and text:find("client build", 1, true) ~= nil and text:find("bars: ", 1, true) ~= nil
  and text:find("blocked actions: blocked: Other", 1, true) ~= nil and text:find("== texts on screen", 1, true) ~= nil, text:sub(1, 300))
check("...how to see the next mistake as it happens", report.help.text:find("/console scriptErrors 1", 1, true) ~= nil)
check("...and the address to send it to, to copy", report.address.shown and report.address.text == "https://github.com/cedricdhooge96/ClassCoach/issues" and not report.save.shown)
check("...without your character's name", text:find("<you> broke something", 1, true) ~= nil and not text:find("Marida", 1, true))
report.box.text = "x"; report.box.scripts.OnTextChanged(report.box, true)
check("...that typing does not damage", report.box.text == text)
press(report.close)
ClassCoachDB.log, ns.C.blocked = nil, nil
page = W.show("report")
press(button("Make a report"))
check("the same from the window", report.shown)
press(report.close)

-- 4c. What to use (with families to choose from: the scenario `choices`)
SlashCmdList.CLASSCOACH("use")
page = W.frame.pages.use
check("/coach use with nothing to choose says so", W.current == "use" and page.about.text:find("nothing to choose between yet", 1, true) ~= nil and page.sources.words == "", page.about.text)
local real = ns.Engine.choices
ns.Engine.choices = function() error("a mistake in a profile") end
page.signature = nil; page.scripts.OnUpdate(page, 0.6)
check("a mistake in a profile leaves the page empty", page.about.text:find("nothing to choose between yet", 1, true) ~= nil and errors() == 0)
ns.Engine.choices = real

-- 5. Every setting stands on a page, and a page of an older version leads somewhere
local placed = 0
for _, info in ipairs(W.PAGES) do if info.section then for _ in pairs(W.show(info.id).byKey) do placed = placed + 1 end end end
check("each setting has its place in the window", placed + 1 == #ns.Options.keys() and W.show("legacy").byKey.legacyGoal ~= nil, placed .. " of " .. #ns.Options.keys())
for _, gone in ipairs({ "Look", "Professions", "share" }) do
  W.close(); ClassCoachCharDB.page = gone; SlashCmdList.CLASSCOACH("")
  check("the page \"" .. gone .. "\" is gone: /coach opens How you fight", W.isOpen() and W.current == "learn", tostring(W.current))
end
ClassCoachDB.drinkAt = 60
W.close()

-- 6. The plan follows your mana, also when the game hides it
local Mana = ns.Mana
local L = Mana.ledger()
Mana.set(L, 0, 300, 300)
Mana.spend(L, 0, 100, 0)
Mana.tick(L, 4, { idle = 10 })
check("ledger: nothing comes back inside the five-second rule", L.mana == 200, L.mana)
Mana.tick(L, 9, { idle = 10 })
check("ledger: then the regen the game gives", math.abs(L.mana - 240) < 0.01, L.mana)
Mana.tick(L, 14, { idle = 10, drink = true })
check("ledger: drinking fills you up fast", L.mana == 300, L.mana)
Mana.spend(L, 20, 0, 45)
check("ledger: Life Tap gives, never above your maximum", L.mana == 300)
Mana.spend(L, 21, 280, 0); Mana.fence(L, 25, nil)
check("ledger: what you can still afford sets a floor", L.mana == 25, L.mana)
Mana.fence(L, 0, 20)
check("ledger: and what you cannot, a ceiling", L.mana == 19, L.mana)

M.readable.mana = nil
target(nil)
M.advance(3); f = tick(ns)
check("mana hidden out of combat too: the coach keeps its own count", ns.C.lastState.manaExact == false and ns.C.lastState.manaPct ~= nil, tostring(ns.C.lastState.manaPct))
local function planText()
  local names = {}
  for _, st in ipairs(ns.Engine.plan(ns.C.profile, ns.C.lastState)) do names[#names + 1] = st.label end
  return table.concat(names, " > ")
end
local full = planText()
check("at full mana the plan starts with the damage over time", full:find("^Bane of Agony > Corruption > Immolate") ~= nil, full)
for _ = 1, 4 do cast(688) end   -- summoning eats mana; the count follows your casts
M.advance(1); f = tick(ns)
local low = planText()
check("after spending mana between fights the plan taps first, from your own count", ns.C.lastState.manaPct < 30 and low:find("^Shadow Bolt > Life Tap > ") ~= nil, low .. " @ " .. tostring(ns.C.lastState.manaPct))
check("and the coach asks you to drink before the pull", missing(ns):find("Mana", 1, true) ~= nil, missing(ns))
M.P.buffs["Drink"] = true; M.fire("UNIT_AURA", "player")
M.P.mana = 300   -- the game's own count, which only the probes see
for _ = 1, 10 do M.advance(3); f = tick(ns) end
M.P.buffs["Drink"] = nil; M.fire("UNIT_AURA", "player"); M.advance(1); f = tick(ns)
check("drinking: the count fills up and the full plan is back", ns.C.lastState.manaPct > 95 and planText() == full, tostring(ns.C.lastState.manaPct) .. " " .. planText())
M.readable.mana = "rest"

-- 7. A wand reports every shot as a cast: the shots in a row count once
M.P.mana = 300; ClassCoachDB.stepsBefore = 4
target({ name = "Wolf", level = 12, hostile = true, guid = "Creature-77" })
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
cast(172); M.advance(1.5); f = tick(ns)
cast(5019); M.advance(0.5); f = tick(ns)
local function doneText()
  local parts = {}
  for i = #f.done, 1, -1 do if f.done[i].shown and rawget(f.done[i], "title") then parts[#parts + 1] = rawget(f.done[i], "title") end end
  return table.concat(parts, ", ")
end
local afterOne, nowAfterOne, nextAfterOne = doneText(), f.name.text, nextText(f)
for _ = 1, 3 do cast(5019); M.advance(1.5); f = tick(ns) end   -- not longer: Corruption lasts 12 seconds at its first rank, and is due again after that
check("a wand that is still firing is not on the done side at all", doneText() == "Corruption" and afterOne == "Corruption", doneText())
check("...the recent casts hold its shots as one", #ns.C.tracker:recent("g:Creature-77", 10, M.now) == 2)
check("...and the coach's steps stay put while the wand fires", f.name.text == nowAfterOne and nextText(f) == nextAfterOne, f.name.text .. " | " .. nextText(f))
cast(348); M.advance(1.5); f = tick(ns)
cast(5019); M.advance(0.5); f = tick(ns)
cast(5019); M.advance(1.5); f = tick(ns)
check("another spell cast: the wand moves to the done side then, once; the new wand run is not done yet", doneText() == "Corruption, Shoot, Immolate", doneText())
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); target(nil)
ClassCoachDB.stepsBefore = 2

-- 8. The fight report stands above the ring, and goes when the next fight starts
local function report3()
  target({ name = "Wolf", level = 12, hostile = true, guid = "Creature-88" }); M.advance(1); tick(ns)
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  for _ = 1, 6 do cast(172); M.advance(1.5); tick(ns) end
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5); return tick(ns)
end
M.printed = {}
f = report3()
check("the report is on a plate above the ring, over the debuff icons", f.note.shown and T.note(f):find("Wolf", 1, true) ~= nil and f.note.point[1] == "BOTTOM" and f.note.point[3] == "TOP"
  and f.note.point[5] >= 44, T.note(f))
check("...and not in chat too: /coach last repeats it", #M.printed == 0, said())
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(0.1); f = tick(ns)
check("the next fight starts: it is gone", not f.note.shown and T.note(f) == "")
ns.Panel.flash({ "Level 14!" }); f = tick(ns); M.advance(1); f = tick(ns)
check("what is said during a fight stays", T.note(f) == "Level 14!")
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); target(nil); tick(ns)

-- 9. The journey list is only built when its data was read again
local built, make = 0, ns.Engine.journey
ns.Engine.journey = function(...) built = built + 1; return make(...) end
M.advance(3); for _ = 1, 5 do M.advance(0.3); tick(ns) end
check("standing still: once in two seconds", built == 1, built)
SlashCmdList.CLASSCOACH("set journey off"); tick(ns)
check("a setting shows at once", not ns.Journey.frame.shown and built == 2, built)
SlashCmdList.CLASSCOACH("set journey on"); tick(ns)
check("...and back", ns.Journey.frame.shown)
SlashCmdList.CLASSCOACH("set scale 0.8"); tick(ns)
check("each panel has its own size: the coach is smaller now, the journey list is not", rawget(f, "scale") == 0.8 and rawget(ns.Journey.frame, "scale") == 1, tostring(rawget(ns.Journey.frame, "scale")))
SlashCmdList.CLASSCOACH("set scale 1"); tick(ns)
ns.Engine.journey = make

-- 10. Who sees the setup: every new character, nobody twice
local function login(char)
  ClassCoachCharDB = char
  local again = T.frozen()
  M.advance(7)
  return again.Window.isOpen()
end
ClassCoachDB.welcomed, ClassCoachDB.schema, ClassCoachDB.lantern, ClassCoachDB.journeyScale = true, 1, false, 0.7
check("a second character on the account gets the setup too", login(nil) == true and ClassCoachCharDB.welcomed == true)
check("...the settings that are gone are cleared, and the size of the journey list is kept", ClassCoachDB.welcomed == nil and ClassCoachDB.lantern == nil and ClassCoachDB.journeyScale == 0.7)
check("its next login is quiet", login(ClassCoachCharDB) == false)
check("a character that played an older version is not asked", login({ schema = 1, specChoice = "auto" }) == false and ClassCoachCharDB.welcomed == true)
ClassCoachCharDB = nil
ns = T.frozen(); ns.Window.show("use"); M.advance(7)
check("a page you opened yourself is not taken away; the setup comes at the next login", ns.Window.current == "use" and not ClassCoachCharDB.welcomed, ns.Window.current)
check("no errors logged", errors() == 0, table.concat(ClassCoachDB.log or {}, " | "))

-- The corner of the window: more room for the page, and never another size of letters
W.show("learn")
local win, g = W.frame, W.frame.grip
local function drag(x, y)
  win.GetLeft, win.GetTop = function() return 100 end, function() return 700 end
  M.mouse = { 100 + win:GetWidth() - 9, 700 - win:GetHeight() + 9 }; g.scripts.OnMouseDown(g, "LeftButton"); M.mouse = { x - 9, y + 9 }; g.scripts.OnUpdate(g, 0.1); g.scripts.OnMouseUp(g, "LeftButton")
end
local function size() return win:GetWidth(), win:GetHeight() end
local function is(w, h) local a, b = size() return a == w and b == h end
check("it starts at its first size", is(660, 440), win:GetWidth())
drag(100 + 660, 700 - 440)
check("a click on the corner without a move changes nothing", is(660, 440), win:GetWidth() .. " " .. win:GetHeight())
drag(100 + 1000, 700 - 600)
check("dragged: as wide and as high as you pull it", is(1000, 600) and g.scripts.OnUpdate == nil, win:GetWidth() .. " " .. win:GetHeight())
check("...the letters keep their size", win:GetScale() == 1)
check("...and the page has the new room", W.frame.pages.learn.laid == 1000 - 660 + 456 and W.frame.pages.learn.columns == 2, W.frame.pages.learn.laid)
check("the size is kept", ClassCoachDB.window.width == 1000 and ClassCoachDB.window.height == 600)
W.show("Coach")
check("another page opens in that room too", W.frame.pages.Coach.laid == 796 and W.frame.pages.Coach.columns == 2)
drag(5000, -5000)
check("never bigger than the screen", win:GetWidth() <= 1366 and win:GetHeight() <= 768 and W.frame.pages.Coach.columns == 3, win:GetWidth() .. " " .. win:GetHeight())
W.show("learn")
win.scripts.OnHide(win)
check("Alt+Z hides the interface, and the window still knows its page", W.current == "learn")
drag(110, 690)
check("never too narrow for its buttons", is(560, 400) and W.frame.pages.learn.columns == 1, win:GetWidth())
g.scripts.OnMouseUp(g, "RightButton")
check("a right-click: the first size", is(660, 440) and ClassCoachDB.window == nil and W.frame.pages.learn.laid == 456)
g.scripts.OnMouseDown(g, "LeftButton")
local pulled = g.scripts.OnUpdate ~= nil
g.scripts.OnHide(g)
check("Esc during a drag ends it", pulled and g.scripts.OnUpdate == nil)
UIParent.width, UIParent.height = 2560, 1440
drag(100 + 1700, 700 - 1200)
local kept = ClassCoachDB.window
check("a large screen gives more", is(1700, 1200))
W.close(); UIParent.width, UIParent.height = 1365, 768; W.show("learn")
check("a smaller screen at the next opening: the window fits on it", win:GetHeight() <= 768 and win:GetWidth() <= 1365, win:GetWidth())
W.close(); UIParent.width, UIParent.height = 2560, 1440; W.show("learn")
check("...and the size you chose comes back with the screen", ClassCoachDB.window == kept and is(1700, 1200), win:GetWidth())
W.close(); ClassCoachDB.window = { scale = 1.5, height = 480 }; W.show("learn")
check("what 1.9 and 1.10 kept, a size of letters, is not taken for a width", is(660, 480) and win:GetScale() == 1, win:GetWidth())
UIParent.width, UIParent.height, ClassCoachDB.window = nil, 768, nil
W.close()
for _, saved in ipairs({ { { width = 1000, height = 600 }, 1000, 600 }, { { width = "wide" }, 660, 440 }, { { width = 0 / 0 }, 660, 440 }, { 7, 660, 440 } }) do
  ClassCoachDB.window = saved[1]
  local again = T.frozen()
  again.Window.show("learn")
  check("after a login the window has the size you gave it, and a broken one is forgotten", again.Window.frame:GetWidth() == saved[2] and again.Window.frame:GetHeight() == saved[3], again.Window.frame:GetWidth())
end
ClassCoachDB.window = nil
ns = T.frozen(); W = ns.Window

-- One place for the ring and the list: the client's own copy of it is not wanted
for name, part in pairs({ ring = ns.Panel, list = ns.Journey }) do
  local told
  rawset(part.frame, "SetDontSavePosition", function(_, on) told = on end)
  part.place()
  check("the client does not keep the place of the " .. name, told == true)
  rawset(part.frame, "SetDontSavePosition", function() error("not here") end)
  part.frame:ClearAllPoints(); part.place()
  check("...and when it refuses, the " .. name .. " still gets its place", part.frame:GetPoint() ~= nil)
  rawset(part.frame, "SetDontSavePosition", nil)
end
