-- The ring: its texts, the cue, the lit bar button, click to cast, the demo
local T = ...
local M = T.M
M.readable.mana = "rest"   -- this test sets your mana and looks at the advice that follows
local check, load, tick, cast, target, missing, errors = T.check, T.frozen, T.tick, T.cast, T.target, T.missing, T.errors

local function warlock()
  M.player({ class = "WARLOCK", className = "Warlock", level = 12, mana = 300, maxMana = 300,
    spells = {
      [686] = { name = "Shadow Bolt", cost = 25 }, [348] = { name = "Immolate", cost = 25 },
      [172] = { name = "Corruption", cost = 35, text = "Corrupts the target, causing 40 Shadow damage over 12 sec." },
      [980] = { name = "Bane of Agony", cost = 25 }, [1454] = { name = "Life Tap", cost = 0 },
      [687] = { name = "Demon Skin", cost = 50 }, [688] = { name = "Summon Imp", cost = 60 }, [5019] = { name = "Shoot", cost = 0 },
    },
    book = { 686, 348, 172, 980, 1454, 687, 688, 5019 }, equipped = { [18] = 11287 },
    pet = { family = "Imp" },
    actions = { [7] = 980, [8] = 172, [62] = 5019 }, bindings = { ACTIONBUTTON7 = "7", ACTIONBUTTON8 = "8", MULTIACTIONBAR1BUTTON2 = "SHIFT-2" },
  })
  M.P.buffs = { ["Demon Skin"] = true, ["Well Fed"] = true }
end
warlock()
local ns = load()
local f = tick(ns)
local C = ns.Style.COLORS

-- Text: always the game's own fonts, picked by size
check("every text is one of the game's own fonts, picked by size", f.name.template == "GameFontHighlightLarge" and f.why.template == "GameFontHighlight"
  and f.barText.template == "GameFontHighlightSmallOutline", tostring(f.name.template) .. " / " .. tostring(f.barText.template))
check("a size the game has no font for takes the next one down, and never a font that does not exist",
  f.key.template == "GameFontHighlight" and f.dots.template == "GameFontHighlightSmall" and _G.GameFontHighlightMedium == nil, tostring(f.key.template))
local S = ns.Style
check("one text in words, for /coach check", S.describe(f.name):find("^FRIZQT__%.TTF 12, %d+ letters, width %?, shown$") ~= nil, S.describe(f.name))
local barsPage = ns.Window.show("Action bars")
local tile = barsPage.previews[1]
ns.Window.scrollBy(tile.down - ns.Window.offset)
check("the preview shows its highlight while in view", tile.glow.shown)
ns.Window.scrollBy(-9999)
check("scrolled out of view, the preview's highlight goes too (it is drawn above the window)", not tile.glow.shown, tostring(ns.Window.offset))
ns.Window.scrollBy(tile.down - ns.Window.offset)
check("scrolled back, it is there again", tile.glow.shown)
ns.Window.close()
-- The game itself says which texts do not fit
local a, b, cut = S.text(UIParent, 12), S.text(UIParent, 12), S.text(UIParent, 12)
for _, t in ipairs({ a, b, cut }) do t:SetText("Show my build beside the talent window"); t.IsVisible = function() return true end end
a.GetLeft, a.GetRight, a.GetTop, a.GetBottom = function() return 0 end, function() return 200 end, function() return 100 end, function() return 70 end
b.GetLeft, b.GetRight, b.GetTop, b.GetBottom = function() return 0 end, function() return 200 end, function() return 80 end, function() return 60 end
cut.IsTruncated = function() return true end
local issues = table.concat(S.layoutCheck(), " | ")
check("two texts drawn over each other, and a text cut short, are named", issues:find("are drawn over each other", 1, true) ~= nil
  and issues:find("is cut short", 1, true) ~= nil, issues)
SlashCmdList.CLASSCOACH("debug")
check("...in the report of /coach debug", ns.Trace.exportFrame.box.text:find("is cut short", 1, true) ~= nil)
ns.Trace.exportFrame:Hide()
for _, t in ipairs({ a, b, cut }) do t:SetText("") end
check("and nothing when everything fits", #S.layoutCheck() == 0, table.concat(S.layoutCheck(), " | "))
f = tick(ns)
check("icons are cut round with the game's mask", rawget(f.icon, "mask") ~= nil and rawget(f.done[1].icon, "mask") ~= nil)
check("the ring is gold and the mana bar is the game's status bar, 100 by 5", f.ring.color[1] == C.accent[1] and rawget(f.bar, "width") == 100 and rawget(f.bar, "height") == 5)

-- Before a fight: the drink reminder, spelled out
M.P.mana = 90; M.advance(3); f = tick(ns)
check("low mana before a pull: an amber mark and the reason in words", missing(ns):find("Mana 30%%") ~= nil and f.todo.shown
  and f.status.text:find("Life Tap") ~= nil and f.status.shown, missing(ns) .. " / " .. f.status.text)
check("the mana bar turns amber as the advice changes", f.bar.barColor[1] == C.warn[1] and f.barText.text == "30%", tostring(f.bar.barColor[1]) .. " " .. f.barText.text)
M.P.mana = 300; M.advance(3); f = tick(ns)
check("nothing missing: no mark, no caption, no line", missing(ns) == "" and f.status.text == "" and not f.todo.shown)

-- The step to press, lit on the action bar
target({ name = "Boar", level = 11, hostile = true, guid = "Creature-70" })
M.advance(1); f = tick(ns)
local glow = ns.BarGlow
check("with an enemy targeted the opener's bar button is lit", f.name.text == "Bane of Agony" and glow.slot == 7 and glow.holder.shown and glow.button == ActionButton7, tostring(glow.slot))
check("the highlight lies over the button and takes no clicks", rawget(glow.holder, "mouse") == false and glow.holder.name == "ClassCoachBarGlow")
check("the default look is the glow", glow.holder.style == "glow" and glow.holder.halo.shown and not glow.holder.sparks[1].shown and rawget(glow.holder.halo, "width") == 90)
ClassCoachDB.barGlow = "sparkles"; tick(ns)
glow.holder.width, glow.holder.height = 45, 45
glow.holder.scripts.OnUpdate(glow.holder, 0.1)
local sx, sy = glow.holder.sparks[1].point[4], glow.holder.sparks[1].point[5]
check("sparkles: points run along the button's edge", glow.holder.style == "sparkles" and glow.holder.sparks[1].shown and not glow.holder.halo.shown
  and (sx == 0 or sx == 45 or sy == 0 or sy == -45), tostring(sx) .. "," .. tostring(sy))
local x1, y1 = ns.Glow.around(0, 40, 20)
local x2, y2 = ns.Glow.around(0.5, 40, 20)
local x3, y3 = ns.Glow.around(7.25, 40, 20)
check("a trip around the button: start at the top left, halfway at the bottom right, any number of laps", x1 == 0 and y1 == 0 and x2 == 40 and y2 == -20 and x3 == 30 and y3 == 0,
  x3 .. "," .. y3)
ClassCoachDB.barGlow = "frame"; tick(ns)
check("frame: steady, no animation running", glow.holder.style == "frame" and glow.holder.scripts.OnUpdate == nil and glow.holder.edges[1].shown)
ClassCoachDB.barGlow = "off"; tick(ns)
check("off: nothing lit", glow.slot == nil and not glow.holder.shown)
ClassCoachDB.barGlow = "glow"; tick(ns)
M.gameFrames.ActionButton7.shown = false; tick(ns)
check("a button that is not on screen is not lit", glow.slot == nil and not glow.holder.shown)
M.gameFrames.ActionButton7.shown = true; tick(ns)
M.P.page = 2; M.advance(1); tick(ns)
check("main bar on another page: its buttons show other spells, so none is lit", glow.slot == nil)
M.P.page = 1; M.advance(1); tick(ns)
check("back on page one it is lit again", glow.slot == 7)
M.gameFrames.ActionButton7.action = 79; tick(ns)
check("in a stance or form the main bar's buttons hold other spells: the wrong button is never lit", glow.slot == nil)
M.gameFrames.ActionButton7.action = 7; tick(ns)
check("a button that says it shows this slot is lit", glow.slot == 7)
ClassCoachDB.showCoach = false; tick(ns)
check("coach hidden: nothing lit, nothing clickable", glow.slot == nil and ns.Click.holder == nil or #ns.Click.describe() == 0)
ClassCoachDB.showCoach = true; tick(ns)
SlashCmdList.CLASSCOACH("set barGlow Sparkles")
check("/coach set takes a choice by its name, whatever the capitals", ClassCoachDB.barGlow == "sparkles", tostring(ClassCoachDB.barGlow))
SlashCmdList.CLASSCOACH("set barGlow rainbows")
check("and refuses one that is not on the list", ClassCoachDB.barGlow == "sparkles")
ClassCoachDB.barGlow = "glow"; tick(ns)

-- Click to cast, before a fight
local click = ns.Click
check("the click buttons are the game's secure buttons, hidden by the game in a fight", click.holder ~= nil and click.holder.secure and click.buttons[1].secure
  and M.drivers.visibility.frame == click.holder and M.drivers.visibility.conditions == "[combat] hide; show")
check("they are not anchored to the coach, so dragging it in a fight is never blocked", click.holder.point[2] == UIParent and click.buttons[7].point[2] == click.holder)
local ring = click.buttons[7]
check("the ring casts the opener", ring.on and ring:GetAttribute("type") == "spell" and ring:GetAttribute("spell") == "Bane of Agony" and rawget(ring, "width") == 84,
  tostring(ring:GetAttribute("spell")))
check("the next steps cast themselves", click.buttons[8].on and click.buttons[8]:GetAttribute("spell") == "Corruption" and click.buttons[8].point[4] == 78,
  tostring(click.buttons[8]:GetAttribute("spell")))
M.P.mana = 90; M.advance(3); tick(ns)
check("an amber mark casts what fixes it", click.buttons[1].on and click.buttons[1]:GetAttribute("spell") == "Life Tap" and click.buttons[1].point[4] < -56 and rawget(click.buttons[1], "width") > 150,
  table.concat(click.describe(), ", "))
click.buttons[1].scripts.OnEnter(click.buttons[1])
M.P.mana = 300; M.advance(3); tick(ns)
check("fixed: its button is gone again", not click.buttons[1].on and not click.buttons[1].shown)
target(nil); M.advance(1); tick(ns)
check("nothing targeted: the plan is a picture, not a button (no pulling by accident)", not ring.on and not click.buttons[8].on)
target({ name = "Boar", level = 11, hostile = true, guid = "Creature-70" }); M.advance(1); tick(ns)
ClassCoachDB.clickable = false; tick(ns)
check("switched off in the settings: no buttons", #click.describe() == 0)
ClassCoachDB.clickable = true; tick(ns)
check("and back on", ring.on and #click.describe() >= 2, #click.describe())
-- the mouse on such a button: only a left click that is let go in the same place casts
for _, setting in ipairs({ "0", "1" }) do
  M.cvars.ActionButtonUseKeyDown = setting
  local left, right = M.click(ring, "LeftButton"), M.click(ring, "RightButton")
  check("cast on key down = " .. setting .. ": a left click casts once, turning the camera over it casts nothing", #left == 1 and left[1] == "Bane of Agony" and #right == 0,
    #left .. "/" .. #right)
  check("...and dragging the coach casts nothing, also when it refreshes on the way", #M.click(ring, "LeftButton", function() M.advance(0.5); tick(ns) end) == 0)
  tick(ns)
  check("...after which the icon casts again", M.click(ring, "LeftButton")[1] == "Bane of Agony")
end
M.cvars.ActionButtonUseKeyDown = nil
ring.scripts.OnDragStart(ring); tick(ns)
check("a drag whose end was never told does not switch the icons off for good", M.click(ring, "LeftButton")[1] == "Bane of Agony")
cast(980); M.advance(0.4); M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
local escaped = 0
for _ = 1, 20 do
  local ok = pcall(tick, ns)
  if not ok then escaped = escaped + 1 end
  M.advance(0.5)
end
check("in a fight the addon never touches a click button (the fake client raises an error if it does)", escaped == 0 and errors() == 0 and ns.C.lastError == nil,
  tostring(ns.C.lastError) .. " " .. tostring(ClassCoachDB.log and ClassCoachDB.log[1]))
check("and what a click casts did not change with the coach's advice", ring:GetAttribute("spell") == "Bane of Agony" and ns.Panel.frame.name.text ~= "Bane of Agony",
  ns.Panel.frame.name.text)
check("the lit button follows the coach during the fight", glow.slot == (ns.C.slots[ns.Panel.frame.name.text]), tostring(glow.slot))

-- The cue: quiet while the fight is steady, a pulse and a sound when a new key is needed
f = tick(ns)
cast(172); M.advance(1.5); f = tick(ns); cast(348); M.advance(1.5); f = tick(ns)
check("the steady part of the fight: the wand, no pulse", f.name.text == "Shoot" and (ns.Panel.cues or 0) == 0 and #M.sounds == 0, f.name.text .. " " .. tostring(ns.Panel.cues))
check("the wand's own button is lit to start it", glow.slot == 62 and glow.button == MultiBarBottomLeftButton2, tostring(glow.slot))
M.P.repeating = 5019; M.advance(0.5); f = tick(ns)
check("a wand that is firing is not lit: there is nothing to press", f.name.text == "Shoot" and glow.slot == nil, tostring(glow.slot))
M.P.repeating = nil
for _ = 1, 30 do M.advance(0.5); f = tick(ns); if f.name.text ~= "Shoot" then break end end
check("a spell ran out: the ring pulses once and a soft click plays", f.name.text ~= "Shoot" and ns.Panel.cues == 1 and #M.sounds == 1 and M.sounds[1] == 856
  and f.scripts.OnUpdate ~= nil, f.name.text .. " cues " .. tostring(ns.Panel.cues) .. " sounds " .. #M.sounds)
M.advance(0.3); f.scripts.OnUpdate(f, 0.3)
check("the pulse grows out of the ring", rawget(f.pulseFrame, "width") > 84 * 0.95 and (rawget(f.pulse, "alpha") or 0) > 0)
tick(ns); tick(ns)
check("the same step does not pulse twice", ns.Panel.cues == 1)
M.advance(2); f.scripts.OnUpdate(f, 0.1)
check("the pulse ends and stops running", f.scripts.OnUpdate == nil and rawget(f.pulse, "alpha") == 0)
ClassCoachDB.cue = "pulse"; ns.Panel.cue()
check("without the click: only the pulse", ns.Panel.cues == 2 and #M.sounds == 1)
ClassCoachDB.cue = "off"
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.6); target(nil); M.advance(1); tick(ns)

-- A step with no key
local function fightTo(guid)
  target({ name = "Wolf", level = 11, hostile = true, guid = guid }); M.advance(1); tick(ns)
  cast(980); M.advance(0.4); M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(1.2)
  return tick(ns)
end
local function leave()
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.6); target(nil); M.advance(1); tick(ns)
end
M.P.bindings.ACTIONBUTTON8 = nil; M.fire("UPDATE_BINDINGS"); M.fire("ACTIONBAR_SLOT_CHANGED", 8); M.advance(3)
f = fightTo("Creature-73")
check("on a bar but without a key: its button is lit and nobody is nagged", f.name.text == "Corruption" and glow.slot == 8 and not f.keyBadge.shown
  and not f.status.text:find("not on your action bars"), f.name.text .. " / " .. f.status.text .. " / " .. tostring(glow.slot))
leave()
M.P.actions[8] = nil; M.P.bindings.ACTIONBUTTON8 = "8"; M.fire("ACTIONBAR_SLOT_CHANGED", 8); M.advance(3)
f = fightTo("Creature-71")
check("a step that is on no bar: the coach says where to get it", f.name.text == "Corruption" and f.status.text:find("Corruption is not on your action bars") ~= nil
  and not f.keyBadge.shown and glow.slot == nil, f.name.text .. " / " .. f.status.text)
leave()

-- The demo
SlashCmdList.CLASSCOACH("demo")
local seen, cuesBefore = {}, ns.Panel.cues
ClassCoachDB.cue = "sound"
for _ = 1, 80 do
  M.advance(0.5); f = tick(ns)
  seen[T.note(f)] = true
  check("demo: nothing real is lit or clickable", glow.slot == nil and #click.describe() == 0)
  if T.note(f):find("Demo 7 of 7") then break end
end
local states = 0
for text in pairs(seen) do if text:find("^Demo %d of 7") then states = states + 1 end end
check("/coach demo plays seven states with your own spells", states == 7 and ns.C.demo ~= nil, states)
check("while it plays, the coach says how to move it", f.hint.shown and f.hint.text == "Drag the ring to move the coach")
check("the demo shows the pulse too", ns.Panel.cues > cuesBefore)
target({ name = "Wolf", level = 11, hostile = true, guid = "Creature-72" }); M.advance(1)
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(0.5); f = tick(ns)
check("a real fight ends the demo at once", ns.C.demo == nil and f.name.text ~= "")
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.6)
SlashCmdList.CLASSCOACH("demo"); SlashCmdList.CLASSCOACH("demo")
f = tick(ns)
check("/coach demo again stops it, and all it said goes", ns.C.demo == nil and not f.note.shown)
-- ...also for a player who hid the coach
ClassCoachDB.showCoach = false; f = tick(ns)
ns.Window.show("Coach"); ns.C.toggleDemo(); M.advance(0.5); f = tick(ns)
check("coach hidden: the demo shows it, with the button that ends it", f.shown and f.demoEnd.shown and not ns.Window.isOpen())
f.demoEnd.scripts.OnClick(f.demoEnd); f = tick(ns)
check("and it hides again with the demo, and the window is back", not f.shown and ns.Window.isOpen())
ns.Window.close(); ClassCoachDB.showCoach = true; f = tick(ns)

-- Your health, which nobody here may read: the game draws the word about it, or not
do
  local function at(share)   -- what the curve says at this share of your health
    local points = M.healthCurve.points
    for i = 2, #points do
      local a, b = points[i - 1], points[i]
      if share <= b[1] then return a[2] + (b[2] - a[2]) * (share - a[1]) / (b[1] - a[1]) end
    end
  end
  target(nil); M.P.mana = 300; M.advance(6); f = tick(ns)
  check("nothing missing: the word about your health is there, and only the game knows whether you see it", missing(ns) == "" and f.hurt.shown and issecretvalue(f.hurt.alpha))
  check("...under half", at(0) == 1 and at(0.4) == 1 and at(0.5) == 0 and at(0.6) == 0 and at(1) == 0)
  M.P.mana = 90; M.advance(3); f = tick(ns)
  check("the list has its place", missing(ns) ~= "" and not f.hurt.shown, missing(ns)); M.P.mana = 300; M.advance(3)
  M.P.dead = true; f = tick(ns); check("not for the dead", not f.hurt.shown); M.P.dead = nil
  M.P.taxi = true; f = tick(ns); check("nor on a flight path", not f.hurt.shown); M.P.taxi = nil
  M.healthRefused = true; f = tick(ns); check("nor when the game refuses", not f.hurt.shown); M.healthRefused = nil
  M.readable.health, M.P.health = true, 80; f = tick(ns)
  check("a client that shows the number: the line of the list says it", missing(ns) == "Health 40%" and not f.hurt.shown, missing(ns))
  M.readable.health = nil; f = tick(ns); check("(back)", f.hurt.shown)
  f = fightTo("Creature-76"); check("never in a fight", not f.hurt.shown); leave()
end

-- An enemy that somebody else hit first
do
  local TAPPED = "Somebody else hit this one first"
  local function facing(more)
    local t = { name = "Boar", level = 11, hostile = true, guid = "Creature-77" }
    for k, v in pairs(more) do t[k] = v end
    target(t); M.advance(6); f = tick(ns)
    return f.status.text:find(TAPPED, 1, true) ~= nil
  end
  check("it is his: the coach says so, shows only the plan, and lights nothing", facing({ tapped = true }) and ns.C.lastView.planning and glow.slot == nil and f.status.shown, f.status.text)
  check("yours, or nobody's yet: as always", not facing({}) and not ns.C.lastView.planning and glow.slot ~= nil, f.status.text)
  check("a player is nobody's", not facing({ tapped = true, player = true }))
  check("a corpse: no word", not facing({ tapped = true, dead = true }))
  f = fightTo("Creature-78"); local usual = f.name.text
  M.P.target.tapped = true; f = tick(ns)
  check("in a fight it may be hitting you: nothing changes", f.name.text == usual and not f.status.text:find(TAPPED, 1, true) and not ns.C.lastView.planning, f.name.text .. " / " .. f.status.text)
  leave()
end

-- The icons beside the ring take a click only to drag the coach by: never in a fight, nor when told not to
local function takes()
  tick(ns)
  local n, all = 0, 0
  for _, l in ipairs({ f.done, f.upcoming, f.missing }) do
    for _, s in ipairs(l) do all = all + 1; if s.mouseClicks then n = n + 1 end; if not s.mouse then return "no hover" end end
  end
  return n == all and "all" or n == 0 and "none" or n
end
target(nil); M.advance(6)
check("before a fight they do", takes() == "all", takes())
ClassCoachDB.clickable = false; check("\"Off: the icons let your mouse through\"", takes() == "none", takes()); ClassCoachDB.clickable = true
ClassCoachDB.locked = true; check("nor with the panels locked", takes() == "none", takes()); ClassCoachDB.locked = false
check("and back", takes() == "all", takes())
f = fightTo("Creature-75"); check("nor in a fight, where a right-drag turns the camera", takes() == "none", takes()); leave()
check("after it they do again", takes() == "all", takes())
SlashCmdList.CLASSCOACH("check")
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
check("no tick error", ns.C.lastError == nil, ns.C.lastError)
