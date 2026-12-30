-- The ring: fonts, the cue, the lit bar button, click to cast, the demo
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

-- Text: the game's own fonts unless you ask for ClassCoach's typefaces
check("by default every text is one of the game's own fonts, picked by size, and no font file is set on it",
  f.name.template == "GameFontHighlightLarge" and f.why.template == "GameFontHighlight" and f.barText.template == "GameFontHighlightSmallOutline"
  and rawget(f.name, "font") == nil and rawget(f.why, "font") == nil and rawget(f.key, "font") == nil, tostring(f.name.template) .. " / " .. tostring(f.barText.template))
check("a size the game has no font for takes the next one down, and never a font that does not exist",
  f.key.template == "GameFontHighlight" and f.dots.template == "GameFontHighlightSmall" and _G.GameFontHighlightMedium == nil, tostring(f.key.template))
local S = ns.Style
ClassCoachDB.ownFonts = true; tick(ns)
check("ClassCoach's typefaces are never set while the addon loads", not S.ownFonts and rawget(f.name, "font") == nil)
M.advance(4); f = tick(ns)
check("a few seconds after login they go on: the name in Marcellus, the rest in Inter", S.ownFonts and f.name.font[1]:find("Marcellus%-Regular%.ttf$") ~= nil and f.name.font[2] == 19
  and f.why.font[1]:find("Inter%-Regular%.ttf$") ~= nil and f.key.font[1]:find("Inter%-Bold%.ttf$") ~= nil and f.barText.font[3] == "OUTLINE"
  and S.dressed > 40 and S.plain == 0, tostring(S.dressed) .. "/" .. tostring(S.plain))
check("the level is not set in Marcellus, whose 1 reads as a capital I", ns.Journey.frame.title.font[1]:find("Inter%-Bold%.ttf$") ~= nil)
ClassCoachDB.ownFonts = false; f = tick(ns)
check("switched off, every text is back on its game font at once", not S.ownFonts and rawget(f.name, "font") == nil and rawget(f.name, "fontObject") == GameFontHighlightLarge
  and S.dressed == 0, tostring(S.dressed))
-- a client that refuses the files
M.refuseFonts = true
ClassCoachDB.ownFonts = true; f = tick(ns)
check("a typeface the game refuses: the text keeps its game font", rawget(f.name, "font") == nil and rawget(f.name, "fontObject") == GameFontHighlightLarge
  and S.fontMissing ~= nil and S.dressed == 0 and S.pending == true, tostring(S.fontMissing))
local sets = 0
local realSetFont = f.name.SetFont
f.name.SetFont = function(...) sets = sets + 1; return realSetFont(...) end
for _ = 1, 20 do M.advance(2.1); tick(ns) end
check("it is tried a few more times, then left alone", sets == 4 and S.pending == false, sets)
M.refuseFonts = false
ClassCoachDB.ownFonts = false; tick(ns); ClassCoachDB.ownFonts = true; f = tick(ns)
check("switching the setting off and on tries again", f.name.font ~= nil and S.plain == 0, tostring(S.plain))
-- seen in game (0.18.2): one text the game keeps secret raised an error in the middle of
-- the pass, and the journey rows, which already held their words, drew nothing
ClassCoachDB.ownFonts = false; tick(ns)
local secretText = S.text(UIParent, "body", 12)
secretText.GetText = function() error("attempt to compare local 'text' (a secret string value)") end
local row = ns.Journey.frame.rows[1].label
local history = {}
local realSetText = row.SetText
row.SetText = function(self, t) history[#history + 1] = t; return realSetText(self, t) end
ClassCoachDB.ownFonts = true; M.advance(2.1); f = tick(ns)
check("a text that cannot be read does not stop the others from taking their typeface", f.name.font ~= nil and row.font ~= nil
  and S.plain == 0, tostring(S.plain))
local relaid = false
for i = 2, #history - 1 do
  if history[i] == "" and history[i - 1] == history[i + 1] and history[i + 1] ~= "" then relaid = true end
end
check("a text that held its words is laid out again in its new typeface", relaid and history[#history] == row.text, table.concat(history, "|"))
row.SetText = nil
secretText.GetText = function() return "" end
-- what the first test in the game showed: a typeface that is set and still draws nothing
f.why.GetStringWidth = function(self) return rawget(self, "font") and 0 or 40 end
M.advance(1); f = tick(ns)
check("a text that comes out with no width is put back on the game's font, once", rawget(f.why, "fontObject") == GameFontHighlight and rawget(f.why, "font") == nil
  and f.why.text ~= "" and S.healed == 1, tostring(S.healed))
for _ = 1, 5 do M.advance(2.1); tick(ns) end
check("and is left alone after that", S.healed == 1 and rawget(f.why, "font") == nil)
check("one text in words, for /coach check", S.describe(f.name):find("^Marcellus%-Regular%.ttf 19, %d+ letters, width %?, shown$") ~= nil, S.describe(f.name))
f.why.GetStringWidth = nil
-- seen in game: the settings window measured its rows in the game's font, then they were drawn in Inter and ran out of their place
local fresh = S.text(UIParent, "body", 12)
check("once the typefaces are on, a new text wears its own at once (measured as it will be drawn)", rawget(fresh, "font") ~= nil and fresh.font[1]:find("Inter") ~= nil)
ClassCoachDB.ownFonts = false; f = tick(ns)
local plainPage = ns.Window.show("Action bars")
ClassCoachDB.ownFonts = true; M.advance(2.1); f = tick(ns)
local dressedPage = ns.Window.show("Action bars")
check("a page laid out before the typefaces changed is built again", dressedPage ~= plainPage and not plainPage.shown and dressedPage.shown)
check("...and is not built again while nothing changed", ns.Window.show("Action bars") == dressedPage)
local tile = dressedPage.previews[1]
check("the preview shows its highlight while in view", tile.glow.shown)
ns.Window.scrollBy(400)
check("scrolled out of view, the preview's highlight goes too (it is drawn above the window)", not tile.glow.shown and ns.Window.offset > 0, tostring(ns.Window.offset))
ns.Window.scrollBy(-1000)
check("scrolled back, it is there again", tile.glow.shown)
ns.Window.close()
-- /coach layout: the game itself says which texts do not fit
local a, b, cut = S.text(UIParent, "body", 12), S.text(UIParent, "body", 12), S.text(UIParent, "body", 12)
for _, t in ipairs({ a, b, cut }) do t:SetText("Show my build beside the talent window"); t.IsVisible = function() return true end end
a.GetLeft, a.GetRight, a.GetTop, a.GetBottom = function() return 0 end, function() return 200 end, function() return 100 end, function() return 70 end
b.GetLeft, b.GetRight, b.GetTop, b.GetBottom = function() return 0 end, function() return 200 end, function() return 80 end, function() return 60 end
cut.IsTruncated = function() return true end
local issues = table.concat(S.layoutCheck(), " | ")
check("/coach layout: two texts drawn over each other, and a text cut short, are named", issues:find("are drawn over each other", 1, true) ~= nil
  and issues:find("is cut short", 1, true) ~= nil, issues)
M.printed = {}
SlashCmdList.CLASSCOACH("layout")
check("...in chat", table.concat(M.printed, " "):find("do not fit", 1, true) ~= nil)
for _, t in ipairs({ a, b, cut }) do t:SetText("") end
M.printed = {}
SlashCmdList.CLASSCOACH("layout")
check("and says so when everything fits", table.concat(M.printed, " "):find("fits", 1, true) ~= nil, table.concat(M.printed, " "))
ClassCoachDB.ownFonts = false; f = tick(ns)
local card = S.probe()
check("/coach fonts: a line of results per typeface and for the game's own font, every size plain and with a width", #card == 5 and card[1]:find("^Inter%-Regular  9:") ~= nil
  and card[4]:find("^game font") ~= nil and select(2, card[3]:gsub("%d+:%u%w%p/%u%w%p", "")) == 10 and S.probeFrame.shown, card[3])
check("typing it again hides the card", #S.probe() == 0 and not S.probeFrame.shown)
SlashCmdList.CLASSCOACH("fonts"); SlashCmdList.CLASSCOACH("fonts")
check("icons are cut round with the game's mask", rawget(f.icon, "mask") ~= nil and rawget(f.done[1].icon, "mask") ~= nil)
check("the ring is gold and the mana bar is the game's status bar, 100 by 5", f.ring.color[1] == C.accent[1] and rawget(f.bar, "width") == 100 and rawget(f.bar, "height") == 5)

-- Before a fight: the drink reminder, spelled out
M.P.mana = 90; M.advance(3); f = tick(ns)
check("low mana before a pull: an amber mark and the reason in words", missing(ns):find("Mana 30%%") ~= nil and f.leftLabel.text == "before you pull"
  and f.status.text:find("Life Tap") ~= nil and f.status.shown, missing(ns) .. " / " .. f.status.text)
check("the mana bar turns amber as the advice changes", f.bar.barColor[1] == C.warn[1] and f.barText.text == "30%", tostring(f.bar.barColor[1]) .. " " .. f.barText.text)
M.P.mana = 300; M.advance(3); f = tick(ns)
check("nothing missing: no mark, no caption, no line", missing(ns) == "" and f.status.text == "" and not f.leftLabel.shown)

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
local x1, y1 = ns.BarGlow.around(0, 40, 20)
local x2, y2 = ns.BarGlow.around(0.5, 40, 20)
local x3, y3 = ns.BarGlow.around(7.25, 40, 20)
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
check("the next steps cast themselves", click.buttons[8].on and click.buttons[8]:GetAttribute("spell") == "Corruption" and click.buttons[8].point[4] == 74,
  tostring(click.buttons[8]:GetAttribute("spell")))
M.P.mana = 90; M.advance(3); tick(ns)
check("an amber mark casts what fixes it", click.buttons[1].on and click.buttons[1]:GetAttribute("spell") == "Life Tap" and click.buttons[1].point[4] == -74,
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
ClassCoachDB.cueSound = "off"; ClassCoachDB.cue = false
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
ClassCoachDB.cue = true
for _ = 1, 80 do
  M.advance(0.5); f = tick(ns)
  seen[f.msg.text] = true
  check("demo: nothing real is lit or clickable", glow.slot == nil and #click.describe() == 0)
  if f.msg.text:find("Demo 7 of 7") then break end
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
