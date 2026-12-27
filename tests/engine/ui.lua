-- The settings window, the spellbook, the quiet coach, sharing settings, and
-- a plan that follows your mana on a client that hides it.
local T = ...
local M = T.M
local check, load, tick, cast, target, missing, errors, nextText = T.check, T.frozen, T.tick, T.cast, T.target, T.missing, T.errors, T.nextText

M.player({ class = "WARLOCK", className = "Warlock", level = 13, mana = 300, maxMana = 300,
  spells = {
    [686] = { name = "Shadow Bolt", cost = 25 }, [348] = { name = "Immolate", cost = 25 },
    [172] = { name = "Corruption", cost = 35 }, [980] = { name = "Bane of Agony", cost = 25 }, [1454] = { name = "Life Tap", cost = 0 },
    [687] = { name = "Demon Skin", cost = 50 }, [688] = { name = "Summon Imp", cost = 60 }, [5019] = { name = "Shoot", cost = 0 },
  },
  book = { 686, 348, 172, 980, 1454, 687, 688, 5019 }, equipped = { [18] = 11287 }, talents = { 3, 0, 0 },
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
ClassCoachDB.spellbookGlow = false; M.advance(1); f = tick(ns)
check("the spellbook light can be turned off", book.lit == nil and not book.holder.shown)
ClassCoachDB.spellbookGlow = true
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
ClassCoachDB.readyAlpha = 100; target(nil)
for _ = 1, 12 do M.advance(0.3); f = tick(ns) end
check("at 100% it never fades", rawget(f, "alpha") == 1, tostring(rawget(f, "alpha")))
ClassCoachDB.readyAlpha = 50

-- 4. The settings window
check("the first time, the setup page opens by itself, once", W.isOpen() and W.current == "start" and ClassCoachDB.welcomed == true, tostring(W.current))
local start = W.frame.pages.start
check("setup: the smart key is not bound yet, and it says so", start.smartLine.text == "Not bound yet.")
check("setup: the build you follow and its next talent", start.buildLine.text:find("You follow", 1, true) ~= nil, start.buildLine.text)
W.frame.scripts.OnKeyDown(W.frame, "ESCAPE")
check("Esc closes it", not W.isOpen())
SlashCmdList.CLASSCOACH("")
check("/coach opens it again where you were", W.isOpen() and W.current == "start")
ClassCoach_OnAddonCompartmentClick()
check("the minimap's addon menu closes it", not W.isOpen())
check("the game's own Settings window is never opened by the addon", M.settings.opened == nil)
local page = W.show("Action bars")
check("a section page lists its options", page.byKey.barGlow ~= nil and page.byKey.glowColor ~= nil and page.byKey.spellbookGlow ~= nil and page.byKey.scale == nil)
local tile = page.previews[1]
check("the preview wears the glow you picked", tile.glow.shown and tile.glow.style == "glow" and tile.glow.target == tile.button)
page.byKey.barGlow.step(1)
check("a list steps through its choices and the preview follows", ClassCoachDB.barGlow == "sparkles" and tile.glow.style == "sparkles", tostring(ClassCoachDB.barGlow))
page.byKey.glowColor.step(1)
check("the colour too", ClassCoachDB.glowColor == "blue" and tile.glow.colorKey == "blue")
local sw = page.byKey.spellbookGlow
sw.scripts.OnClick(sw)
check("a switch turns a setting off, and shows it", ClassCoachDB.spellbookGlow == false and sw.on == false)
sw.scripts.OnClick(sw)
page = W.show("Coach")
local sl = page.byKey.readyAlpha
sl.slider.scripts.OnValueChanged(sl.slider, 73)
check("a slider snaps to its step", ClassCoachDB.readyAlpha == 75 and sl.text.text == "75%", tostring(ClassCoachDB.readyAlpha))
check("only the page you look at has a lit preview", not tile.glow.shown)
SlashCmdList.CLASSCOACH("set readyAlpha 40")
check("/coach set: the open page catches up", sl.text.text == "40%", sl.text.text)
page = W.show("Talents")
check("the talent page", page.byKey.learnNow ~= nil and page.byKey.talentDim ~= nil and page.previews[1] ~= nil)
for _ = 1, 30 do W.scrollBy(48) end
check("the page scrolls, and stops at its end", (W.offset or 0) >= 0 and W.offset <= math.max(0, page:GetHeight()))
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
W.frame.scripts.OnKeyDown(W.frame, "ESCAPE")
check("in a fight the window leaves the keyboard alone", W.isOpen())
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)

-- 5. Sharing settings as one line
page = W.show("share")
local line = page.out:GetText()
check("your settings as one line: only what you changed", line:find("^ClassCoach1 ") ~= nil and line:find("barGlow=sparkles", 1, true) ~= nil
  and line:find("glowColor=blue", 1, true) ~= nil and line:find("readyAlpha=40", 1, true) ~= nil and not line:find("showCoach", 1, true), line)
page.out.scripts.OnTextChanged(page.out, true)
check("the line cannot be typed over by accident", page.out:GetText() == line)
page.inBox:SetText("ClassCoach1 scale=1.3 cue=off bogus=1 glowColor=pink professionA=Mining readyAlpha=999")
local use
for _, child in ipairs(M.frames) do if rawget(child, "label") and child.label.text == "Use these settings" then use = child end end
use.scripts.OnClick(use)
check("a shared line: what fits is used, the rest is named", ClassCoachDB.scale == 1.3 and ClassCoachDB.cue == false and ClassCoachDB.glowColor == "blue"
  and ClassCoachDB.readyAlpha == 40 and page.result.text == "2 settings used. Not used: bogus, glowColor, professionA, readyAlpha.", page.result.text)
page.inBox:SetText("hello there"); use.scripts.OnClick(use)
check("anything else is refused", page.result.text == "That is not a ClassCoach settings line.")
local now = ns.Options.export(ClassCoachDB)
local copy = {}
local taken = ns.Options.import(now, copy, {})
check("a line read back gives the same settings", taken == select(2, now:gsub("=", "")) and copy.scale == 1.3 and copy.cue == false and ns.Options.export(copy) == now, now)
ClassCoachDB.scale, ClassCoachDB.cue = 1, true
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
Mana.tick(L, 14, { idle = 10, drinking = true })
check("ledger: drinking fills you up fast", L.mana == 300, L.mana)
Mana.spend(L, 20, 0, 45)
check("ledger: Life Tap gives, never above your maximum", L.mana == 300)
Mana.spend(L, 21, 280, 0); Mana.fence(L, 25, nil)
check("ledger: what you can still afford sets a floor", L.mana == 25, L.mana)
Mana.fence(L, 0, 20)
check("ledger: and what you cannot, a ceiling", L.mana == 19, L.mana)

M.manaSecret = true
target(nil)
M.advance(3); f = tick(ns)
check("mana hidden out of combat too: the coach keeps its own count", ns.C.lastState.manaExact == false and ns.C.lastState.manaPct ~= nil, tostring(ns.C.lastState.manaPct))
local function planText()
  local names = {}
  for _, st in ipairs(ns.Engine.plan(ns.C.profile, ns.C.lastState)) do names[#names + 1] = st.label end
  return table.concat(names, " > ")
end
local full = planText()
check("at full mana the plan has room for Immolate", full:find("Immolate", 1, true) ~= nil, full)
for _ = 1, 4 do cast(688) end   -- summoning eats mana; the count follows your casts
M.advance(1); f = tick(ns)
local low = planText()
check("after spending mana between fights the plan is shorter, from your own count", ns.C.lastState.manaPct < 30 and not low:find("Immolate", 1, true), low .. " @ " .. tostring(ns.C.lastState.manaPct))
check("and the coach asks you to drink before the pull", missing(ns):find("Mana", 1, true) ~= nil, missing(ns))
M.P.buffs["Drink"] = true; M.fire("UNIT_AURA", "player")
M.P.mana = 300   -- the game's own count, which only the probes see
for _ = 1, 10 do M.advance(3); f = tick(ns) end
M.P.buffs["Drink"] = nil; M.fire("UNIT_AURA", "player"); M.advance(1); f = tick(ns)
check("drinking: the count fills up and the full plan is back", ns.C.lastState.manaPct > 95 and planText() == full, tostring(ns.C.lastState.manaPct) .. " " .. planText())
M.manaSecret = false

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
for _ = 1, 5 do cast(5019); M.advance(1.5); f = tick(ns) end
check("a wand that is still firing is not on the done side at all", doneText() == "Corruption" and afterOne == "Corruption", doneText())
check("...the recent casts hold its shots as one", #ns.C.tracker:recent("g:Creature-77", 10, M.now) == 2)
check("...and the coach's steps stay put while the wand fires", f.name.text == nowAfterOne and nextText(f) == nextAfterOne, f.name.text .. " | " .. nextText(f))
cast(348); M.advance(1.5); f = tick(ns)
cast(5019); M.advance(0.5); f = tick(ns)
cast(5019); M.advance(1.5); f = tick(ns)
check("another spell cast: the wand moves to the done side then, once; the new wand run is not done yet", doneText() == "Corruption, Shoot, Immolate", doneText())
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); target(nil)
ClassCoachDB.stepsBefore = 2
check("no errors logged", errors() == 0, table.concat(ClassCoachDB.log or {}, " | "))
