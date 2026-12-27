-- Shaman: the pull, one shock an enemy, Stormstrike, totems, macros, the smart key, and
-- Restoration in a group. Also what no class owns yet: bars, supplies, enemy levels, the
-- journey list and saved settings.
local T = ...
local M = T.M
M.readable.mana = "rest"   -- this test sets your mana and looks at the advice that follows
local check, load, tick, cast, target, missing, journey, errors, nextText, keyOn, barRow = T.check, T.load, T.tick, T.cast, T.target, T.missing, T.journey, T.errors, T.nextText, T.keyOn, T.barRow

M.player({
  class = "SHAMAN", className = "Shaman", level = 12, mana = 300, maxMana = 300,
  spells = {
    [403] = { name = "Lightning Bolt", cost = 15 }, [529] = { name = "Lightning Bolt", cost = 30 },
    [8042] = { name = "Earth Shock", cost = 30 }, [8044] = { name = "Earth Shock", cost = 50 },
    [8050] = { name = "Flame Shock", cost = 55 }, [324] = { name = "Lightning Shield", cost = 45 },
    [8017] = { name = "Rockbiter Weapon", cost = 40 }, [3599] = { name = "Searing Totem", cost = 25 },
    [8075] = { name = "Strength of Earth Totem", cost = 32 }, [331] = { name = "Healing Wave", cost = 25 },
  },
  book = { 403, 529, 8042, 8044, 8050, 324, 8017, 3599, 8075, 331 },
  actions = { [1] = 529, [2] = 8044, [3] = 8050 },
  bindings = { ACTIONBUTTON1 = "1", ACTIONBUTTON2 = "2", ACTIONBUTTON3 = "SHIFT-3" },
})
local ns = load()
check("shaman profile chosen", ns.C.profile.spec == "Enhancement", ns.C.profile.spec)
check("rank 1 Earth Shock found", ns.C.spells["Earth Shock"] and ns.C.spells["Earth Shock"].lowest == 8042)
check("highest Lightning Bolt", ns.C.spells["Lightning Bolt"].id == 529)
check("keybind found", ns.C.keys["Flame Shock"] == "S3", tostring(ns.C.keys["Flame Shock"]))

local f = tick(ns)
check("missing shown as icons: shield and weapon buff", missing(ns) == "No shield | No weapon buff", missing(ns))
local slot1, slot2 = f.missing[1], f.missing[2]
check("the icon is the spell that fixes it", slot1.spell == "Lightning Shield" and slot1.icon.texture == ns.C.spells["Lightning Shield"].icon, tostring(slot1.spell))
check("with its key, when it is on your bar", keyOn(slot1) == (ns.C.keys["Lightning Shield"] or ""), keyOn(slot1))
check("weapon buff: the best one you know", slot2.spell == "Rockbiter Weapon", tostring(slot2.spell))
check("one line explains the first", f.status.text == "Cast Lightning Shield before the pull.", f.status.text)
local C = ns.Style.COLORS
check("the lantern light under the coach turns amber with something to do before the pull", f.wash.color and f.wash.color[1] == C.warn[1]
  and f.wash.alpha and f.wash.alpha > 0 and f.wash.alpha <= 0.35, tostring(f.wash.alpha))
local firstRow = ns.Journey.frame.rows[1]
check("the first thing to do now carries the gold stripe, the others not", firstRow.stripe.shown == true and ns.Journey.frame.rows[2].stripe.shown ~= true)
check("no missing list in words", not f.status.text:find("No shield"), f.status.text)
check("food is a journey to-do, not a pull blocker", journey(ns):find("No food buff") ~= nil and not f.status.text:find("food"), journey(ns))
check("journey: xp and rested", journey(ns):find("0%% · not rested") ~= nil and journey(ns):find("No rested XP") ~= nil, journey(ns))
local foodRow
for _, r in ipairs(ns.Journey.frame.rows) do if r.shown and r.label.text:find("No food buff") then foodRow = r end end
check("journey rows carry icons", foodRow and foodRow.icon.texture == "Interface\\Icons\\INV_Misc_Food_15", journey(ns))
check("journey: next trainer level", journey(ns):find("New spells at level 16") ~= nil, journey(ns))
M.P.xp, M.P.rested, M.P.talentPoints, M.P.durability, M.P.freeSlots = 430, 180, 1, 12, 1
M.P.buffs["Well Fed XP Boost"] = true; M.fire("UNIT_AURA", "player")
M.advance(3); f = tick(ns)
check("journey: rested amount", journey(ns):find("43%% · rested 18%%") ~= nil, journey(ns))
local band = ns.Journey.frame.restedBand
check("rested XP shows as a band on the XP bar, from where you are", band.shown and math.abs((rawget(band, "width") or 0) - 224 * 0.18) < 1,
  tostring(rawget(band, "width")))
check("journey: talent point with the suggested talent", journey(ns):find("1 talent point to spend") ~= nil and journey(ns):find("Thundering Strikes") ~= nil, journey(ns))
check("journey: repair and bags", journey(ns):find("Gear at 12%% durability") ~= nil and journey(ns):find("Bags nearly full %(1 free%)") ~= nil, journey(ns))
check("journey: any Well Fed buff counts", not journey(ns):find("No food buff"), journey(ns))
M.P.talentPoints, M.P.durability, M.P.freeSlots = 0, nil, 10
M.P.items["Cozy Sleeping Bag"] = 1; M.P.items["Camp Tent"] = 1; M.P.rested = 20
M.advance(3); f = tick(ns)
check("journey: sleeping bag reminder when you own one", journey(ns):find("Sleeping bag buff missing") ~= nil, journey(ns))
check("journey: tent reminder when rested is low", journey(ns):find("Rested XP low %(2%% of a level%)") ~= nil, journey(ns))
M.P.buffs["Well-Rested"] = true; M.fire("UNIT_AURA", "player"); M.advance(3); f = tick(ns)
check("journey: Forever's Well-Rested buff is the sleeping bag's", not journey(ns):find("Sleeping bag buff missing"), journey(ns))
M.P.items["Cozy Sleeping Bag"] = nil; M.P.items["Camp Tent"] = nil
-- talent points the game reports without a count
M.P.talentPoints, M.P.noTalentCount = 2, true; ns.C.journey = nil; M.advance(3); f = tick(ns)
check("journey: talent points without a count", journey(ns):find("Talent points to spend") ~= nil, journey(ns))
M.P.talentPoints, M.P.noTalentCount = 0, nil; ns.C.journey = nil

M.P.buffs = { ["Lightning Shield"] = true, ["Well Fed"] = true }
M.P.permanentEnchant = true
M.fire("UNIT_AURA", "player")
f = tick(ns)
check("a permanent weapon enchant is not a weapon buff", missing(ns):find("No weapon buff") ~= nil, missing(ns))
M.P.mainHand = true
M.fire("UNIT_AURA", "player")
f = tick(ns)
check("ready to pull: nothing missing, and the coach stays quiet about it", ns.C.lastView.status == "Ready to pull." and missing(ns) == "" and f.status.text == "", f.status.text .. " / " .. missing(ns))

target({ name = "Rockjaw Trogg", level = 11, hostile = true, guid = "Creature-1" })
f = tick(ns)
-- Icy Veins: drop totems before engaging, then pull with Lightning Bolt
check("pull plan starts with the Earth totem", f.name.text == "Strength of Earth Totem", f.name.text)
check("then the Fire totem, then the pull", nextText(f) == "Searing Totem > Lightning Bolt", nextText(f))
check("chain label", f.chainLabel.text == "next", f.chainLabel.text)
check("mana bar exact out of combat", f.bar.value == 300 and f.barText.text == "100%", f.barText.text)
cast(8075); M.P.totems[2] = true; M.advance(1.5); f = tick(ns)
check("Earth totem down: the Fire totem", f.name.text == "Searing Totem" and nextText(f) == "Lightning Bolt > Earth Shock", f.name.text .. " / " .. nextText(f))
cast(3599); M.P.totems[1] = true; M.advance(1.5); f = tick(ns)
check("totems down: pull with Lightning Bolt", f.name.text == "Lightning Bolt", f.name.text)
check("opener keybind", f.key.text == "1", f.key.text)
-- before level 20: one Earth Shock per enemy, then melee (Flame Shock only in a group)
check("chain after the pull: one shock, then melee", nextText(f) == "Earth Shock > Melee", nextText(f))

-- Fight (the game already hides the enemy's name when combat starts)
local beforePull = journey(ns)
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
cast(529)
M.advance(1.5); f = tick(ns)
check("in combat: the one shock next", f.name.text == "Earth Shock", f.name.text)
check("journey panel stays up in combat, as it was before the pull", journey(ns) ~= "(hidden)" and journey(ns) == beforePull, journey(ns))
ClassCoachDB.journeyInCombat = false; tick(ns)
check("unless you turn that off", journey(ns) == "(hidden)", journey(ns))
ClassCoachDB.journeyInCombat = true; tick(ns)
check("turned back on mid-fight it comes back", journey(ns) == beforePull, journey(ns))
check("mana bar is handed the real hidden value", f.bar.value == M.SECRET)
check("mana text written by the game", f.barText.secretText == true and f.barText.text == "%.0f%%", f.barText.text)
-- the shock cast, during the global cooldown (every spell reads "active", times hidden):
-- melee from here, and the ring holds still (before 20 one shock per enemy)
cast(8044); M.P.cooldowns[8044] = M.now + 6; M.P.cooldowns[8042] = M.now + 6
M.gcdUntil = M.now + 1.5
M.advance(0.3); f = tick(ns)
check("right after the shock, in the global cooldown: melee", f.name.text == "Melee", f.name.text)
local seen = {}
for _ = 1, 12 do M.advance(0.5); f = tick(ns); seen[#seen + 1] = f.name.text end
check("one shock per enemy before 20: melee for the rest of the fight, the ring holds still", table.concat(seen, ","):gsub("Melee,?", "") == "",
  table.concat(seen, ","))
M.gcdUntil = nil
M.advance(6); cast(8044); M.advance(4); cast(8044); M.advance(2)
f = tick(ns)
check("mana now medium or low", ns.C.lastState.manaPct < 55 and ns.C.lastState.manaLevel ~= "high", ns.C.lastState.manaPct)
check("advice shown in combat", f.status.text ~= "" , f.status.text)
M.P.mana = 20
M.advance(2); f = tick(ns)
check("low mana: probes pull the level down", ns.C.lastState.manaLevel == "low", ns.C.lastState.manaPct)
M.readable.mana = true; M.P.mana = 240; M.advance(1); f = tick(ns)
check("readable percent wins over the guess", ns.C.lastState.manaExact == true and ns.C.lastState.manaPct == 80, ns.C.lastState.manaPct)
M.readable.mana = "rest"; M.P.mana = 20; M.advance(1); f = tick(ns)
check("low mana advice", f.status.text:find("melee only") ~= nil, f.status.text)
check("low mana: melee", f.name.text == "Melee", f.name.text)

M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
local r = ns.C.lastReport
check("fight report made", r ~= nil)
check("report headline without the hidden name", r and r.headline:find("^Fight: ") ~= nil, r and r.headline)
local tips = r and table.concat(r.tips, " | ") or ""
check("too many shocks before 20: tip", tips:find("3 shocks on one enemy") ~= nil, tips)
check("report casts line", r and r.casts and r.casts:find("Earth Shock ×3") ~= nil, r and r.casts)

M.fire("PLAYER_LEVEL_UP", 16)
local flashed = ns.Panel.frame.msg.text
check("level-up trainer tip", flashed:find("Cure Poison") ~= nil, flashed)
check("level-up talent tip", flashed:find("Mental Dexterity") ~= nil, flashed)

-- Should I fight this?
local function facing(level, elite)
  target({ name = "Ogre", level = level, hostile = true, elite = elite, guid = "Creature-30-" .. level .. tostring(elite) })
  M.advance(1); return tick(ns)
end
M.P.mana = 300; M.P.buffs = { ["Lightning Shield"] = true, ["Well Fed"] = true }; M.P.mainHandBuff = true
M.fire("UNIT_AURA", "player")
M.P.level = 12; M.fire("PLAYER_LEVEL_UP", 12); M.advance(1)
f = facing(13)
check("fair fight: no warning", missing(ns) == "", missing(ns))
f = facing(15)
check("3 levels above: warned, with the gap on the icon", missing(ns) == "3 levels above you" and f.missing[1].badgeText.text == "+3", missing(ns))
f = facing(17)
check("5 levels above: walk away", missing(ns) == "5 levels above you" and f.missing[1].hint:find("Walk away") ~= nil, missing(ns))
f = facing(-1)
check("skull enemy", missing(ns) == "Far above your level" and f.missing[1].badgeText.text == "??", missing(ns))
f = facing(12, true)
check("elite when alone", missing(ns) == "Elite enemy", missing(ns))
f = facing(6)
check("grey enemy gives no XP", missing(ns) == "Grey to you: no XP", missing(ns))
f = facing(7)
check("green enemy is fine", missing(ns) == "", missing(ns))
ClassCoachDB.threat = false; f = facing(17)
check("enemy warning can be switched off", missing(ns) == "", missing(ns))
ClassCoachDB.threat = true
target(nil)

-- The roadmap on the journey panel
M.advance(3); tick(ns)
check("journey: where to quest", journey(ns):find("Quest in: Loch Modan, Westfall or Darkshore", 1, true) ~= nil, journey(ns))
check("journey: next milestone", journey(ns):find("At level 14: Cozy Sleeping Bag quest chain") ~= nil, journey(ns))
M.P.level = 20; M.fire("PLAYER_LEVEL_UP", 20); M.advance(3); tick(ns)
check("journey: class milestone due now", journey(ns):find("Water totem quest and Ghost Wolf") ~= nil, journey(ns))
check("journey: dungeon in range (Forever's levels: Hall of Thanes ends at 18)", journey(ns):find("Dungeon: The Deadmines", 1, true) ~= nil, journey(ns))
ClassCoachDB.roadmap = false; M.advance(3); tick(ns)
check("roadmap can be switched off", not journey(ns):find("Quest in:"), journey(ns))
ClassCoachDB.roadmap = true
M.P.level = 12; M.fire("PLAYER_LEVEL_UP", 12); M.advance(3); tick(ns)

-- Supplies: quiet on the road unless you are out, loud at a vendor
M.P.bag = { { id = 159, count = 2, class = 0, sub = 5, use = "Drink" }, { id = 2318, count = 20, class = 7, sub = 6 } }
M.P.durability = 54
M.advance(3); tick(ns)
check("out of food is always said", journey(ns):find("Out of food") ~= nil and not journey(ns):find("water"), journey(ns))
M.P.vendorRepairs = true; M.fire("MERCHANT_SHOW"); tick(ns)
check("at a vendor: low water and repairs", journey(ns):find("Buy water: 2 left") ~= nil and journey(ns):find("Repair here %(gear at 54%%%)") ~= nil, journey(ns))
M.fire("MERCHANT_CLOSED"); tick(ns)
check("away from the vendor it goes quiet again", not journey(ns):find("Buy water"), journey(ns))
M.P.bag, M.P.durability = nil, nil

-- /coach bar: three bars by purpose
M.P.actions = { [1] = 529, [2] = 8044, [4] = 8017 }
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(1); tick(ns)
local before = M.P.actions
SlashCmdList.CLASSCOACH("bar preview")
check("bar preview changes nothing", M.P.actions[5] == nil and M.P.actions[49] == nil and M.P.actions[61] == nil)
SlashCmdList.CLASSCOACH("bar")
check("bar: taken buttons are left alone", M.P.actions[1] == 529 and M.P.actions[2] == 8044 and M.P.actions[4] == 8017)
check("fight bar: what is new takes the free buttons in the layout's order, so no gap is left", barRow(1) == "529 8044 CC Pull 8017 8050 3599 8075", barRow(1))
local bolts = 0
for slot = 1, 12 do if M.P.actions[slot] == 529 then bolts = bolts + 1 end end
check("fight bar: what is already on a bar is not doubled", bolts == 1, bolts)
check("react bar (Action Bar 2): the heal macro that keeps your target", type(M.P.actions[61]) == "table" and M.P.actions[61].macro == "CC Heal", barRow(61))
check("prepare bar (Action Bar 3): shield first", M.P.actions[49] == 324, tostring(M.P.actions[49]))
check("prepare bar: a spell already on a bar is not doubled, and leaves no gap either", barRow(49) == "324 CC Rest", barRow(49))
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(1); tick(ns)
-- a bar that is switched off is not filled blindly
M.P.actions = { [1] = 529 }; M.P.bars = { false, true }
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(1); tick(ns)
SlashCmdList.CLASSCOACH("bar")
check("a switched-off bar is skipped", M.P.actions[61] == nil and M.P.actions[49] == 324, tostring(M.P.actions[61]))
M.P.bars = nil
SlashCmdList.CLASSCOACH("bar replace")
check("bar replace: the pull macro takes button 1", type(M.P.actions[1]) == "table" and M.P.actions[1].macro == "CC Pull", tostring(M.P.actions[1]))
check("bar replace: what you know, side by side in the layout's order", barRow(1) == "CC Pull 8044 8050 3599 529 8075" and barRow(49) == "324 8017 CC Rest"
  and barRow(61) == "CC Heal 331 CC Interrupt", barRow(1) .. " / " .. barRow(49) .. " / " .. barRow(61))
M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(1); tick(ns)
-- Food, water, bandage and Hearthstone
M.P.bag = {
  { id = 159, count = 4, class = 0, sub = 5, use = "Drink", name = "Refreshing Spring Water", min = 1 },
  { id = 1179, count = 10, class = 0, sub = 5, use = "Drink", name = "Ice Cold Milk", min = 5 },
  { id = 1645, count = 5, class = 0, sub = 5, use = "Drink", name = "Moonberry Juice", min = 35 },
  { id = 4540, count = 8, class = 0, sub = 5, use = "Food", name = "Tough Hunk of Bread", min = 1 },
  { id = 1251, count = 6, class = 0, sub = 7, name = "Linen Bandage", min = 1 },
  { id = 6948, count = 1, class = 15, sub = 0, name = "Hearthstone", min = 0 },
}
M.fire("BAG_UPDATE_DELAYED"); M.advance(1); tick(ns); M.advance(1); tick(ns)
SlashCmdList.CLASSCOACH("bar")
local rest = M.macros[GetMacroIndexByName("CC Rest")]
check("rest macro: the best water you can use, then food", rest and rest.body == "#showtooltip\n/use item:1179\n/use item:4540", rest and rest.body)
check("rest macro, bandage and Hearthstone on the prepare bar, right after the buffs", barRow(49) == "324 8017 CC Rest item:1251 item:6948", barRow(49))
-- bags change: the macro follows, and a used-up or weaker item button is refreshed
M.P.bag[2].count = 0; table.remove(M.P.bag, 2)
M.P.bag[#M.P.bag + 1] = { id = 3530, count = 6, class = 0, sub = 7, name = "Wool Bandage", min = 1.5 }
M.P.items[1251] = 6
ClassCoachDB.autoBar = true
M.fire("BAG_UPDATE_DELAYED"); M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(1); tick(ns); M.advance(1); tick(ns)
rest = M.macros[GetMacroIndexByName("CC Rest")]
check("rest macro rewrites itself when your bags change", rest.body == "#showtooltip\n/use item:159\n/use item:4540", rest.body)
check("a better bandage replaces the old one on its button", barRow(49) == "324 8017 CC Rest item:3530 item:6948", barRow(49))
ClassCoachDB.autoBar = false
M.P.bag = { { id = 159, count = 2, class = 0, sub = 5, use = "Drink", name = "Refreshing Spring Water", min = 1 } }
M.P.level = 16; M.fire("PLAYER_LEVEL_UP", 16); M.fire("MERCHANT_SHOW"); M.fire("BAG_UPDATE_DELAYED"); M.advance(3); tick(ns)
check("vendor proposal: what to buy for your level", ns.C.lastJourney.lines and (function()
  for _, l in ipairs(ns.C.lastJourney.lines) do
    if l.text == "Buy water: 2 left" and l.hint:find("For your level: Melon Juice") then return true end
  end end)() == true)
check("proposal: better water exists", journey(ns):find("Better water exists for your level") ~= nil, journey(ns))
-- Seen in game: carrying only cooked food (Blood Sausage) while the game did not name its use "Food",
-- the coach called it water and said "Better water exists: you carry Blood Sausage".
for _, use in ipairs({ "nil", "Well Fed" }) do
  M.P.bag = { { id = 3220, count = 5, class = 0, sub = 5, use = use ~= "nil" and use or nil, name = "Blood Sausage", min = 5 } }
  M.fire("BAG_UPDATE_DELAYED"); M.advance(3); tick(ns)
  check(("food whose use the game names %s is never called water"):format(use), not journey(ns):find("Better water", 1, true), journey(ns))
end
M.P.bag = { { id = 1179, count = 5, class = 0, sub = 5, name = "Ice Cold Milk", min = 5 } }
M.fire("BAG_UPDATE_DELAYED"); M.advance(3); tick(ns)
local better
for _, l in ipairs(ns.C.lastJourney.lines or {}) do if l.text == "Better water exists for your level" then better = l.hint end end
check("a drink the game does not name is still known by its name (vendor water of the coach's list)", better ~= nil and better:find("You carry Ice Cold Milk", 1, true) ~= nil, tostring(better))
M.fire("MERCHANT_CLOSED"); M.P.bag = nil; M.P.level = 12; M.fire("PLAYER_LEVEL_UP", 12); M.advance(3); tick(ns)

-- The panels must never grow over the action bars
local pf, jf = ns.Panel.frame, ns.Journey.frame
check("panels draw below the action bars", pf.strata == "LOW" and jf.strata == "LOW", tostring(pf.strata))
check("the coach's frame is only the ring, so it never takes a click meant for the game", rawget(pf, "width") == 84 and rawget(pf.words, "mouse") == nil)
check("the old wide panel's saved place is dropped: the ring starts from its own", ClassCoachCharDB.pos == nil and pf.point[1] == "CENTER" and pf.point[3] == "BOTTOM")
pf.scripts.OnDragStop(pf)
check("dragging the ring saves where you left it", ClassCoachCharDB.focusPos ~= nil and ClassCoachCharDB.focusPos[1] == "CENTER", tostring(ClassCoachCharDB.focusPos))
ClassCoachDB.locked = true; tick(ns)
check("locked: the ring lets clicks through", rawget(pf, "mouse") == false)
ClassCoachDB.locked = false; tick(ns)
check("unlocked: the ring can be dragged again", rawget(pf, "mouse") == true)
SlashCmdList.CLASSCOACH("reset")
check("/coach reset puts the ring back", ClassCoachCharDB.focusPos == nil and pf.point[3] == "BOTTOM")
jf.left, jf.bottom, jf.top = 500, 120, 300
jf.scripts.OnDragStop(jf)
check("journey in the lower half of the screen: held by its bottom edge, so it grows upward", ClassCoachCharDB.journeyPos[1] == "BOTTOMLEFT"
  and ClassCoachCharDB.journeyPos[4] == 120 and jf.point[1] == "BOTTOMLEFT", ClassCoachCharDB.journeyPos[1])
jf.left, jf.bottom, jf.top = 500, 500, 700
jf.scripts.OnDragStop(jf)
check("journey in the upper half: held by its top edge, so it grows downward", ClassCoachCharDB.journeyPos[1] == "TOPLEFT" and ClassCoachCharDB.journeyPos[4] == 700,
  ClassCoachCharDB.journeyPos[1])
SlashCmdList.CLASSCOACH("reset")

-- The main bar on another page looks like "my bars are gone"
M.P.keyActions = { ["SHIFT-2"] = "ACTIONPAGE2", ["SHIFT-3"] = "ACTIONPAGE3" }
M.P.page = 2; M.advance(1); f = tick(ns)
check("bar page: flagged before a pull", missing(ns):find("Main bar is on page 2") ~= nil, missing(ns))
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; f = tick(ns)
check("bar page: said in a fight too", f.status.text:find("page 2") ~= nil and f.status.text:find("Shift%+1") ~= nil, f.status.text)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
SlashCmdList.CLASSCOACH("pages")
check("/coach pages: Shift+number freed and back on page 1", M.P.page == 1 and M.P.keyActions["SHIFT-2"] == nil and M.P.keyActions["SHIFT-3"] == nil)
-- the game blaming the addon is recorded
M.fire("ADDON_ACTION_BLOCKED", "ClassCoach", "MultiBarBottomLeft:SetShown()")
check("a blocked action blamed on us is kept for the report", ns.C.blocked[1] == "blocked: ClassCoach -> MultiBarBottomLeft:SetShown()", ns.C.blocked and ns.C.blocked[1])
ClassCoachDB.log = nil

-- new spells find their button by themselves when you ask for that
ClassCoachDB.autoBar = true
local prepBefore = barRow(49)
M.P.spells[8024] = { name = "Flametongue Weapon", cost = 30 }; M.P.book[#M.P.book + 1] = 8024; M.P.knownIds[8024] = true
M.fire("SPELLS_CHANGED"); M.advance(1); tick(ns); M.advance(1); tick(ns)
check("a newly learned spell takes the first free button of its bar, and nothing else moves", not prepBefore:find("-", 1, true) and barRow(49) == prepBefore .. " 8024",
  prepBefore .. " -> " .. barRow(49))
ClassCoachDB.autoBar = false

-- The settings screen
local S = M.settings
check("settings page registered with the game", S.category ~= nil and S.category.name == "ClassCoach")
local count = 0
for _ in pairs(S.list) do count = count + 1 end
check("every option made it onto the page", count == 47 and #ns.Options.registered == 47 and #ns.Options.keys() == 47, count)
check("sections and action buttons", #S.headers == 7 and #S.buttons == 5, #S.headers .. "/" .. #S.buttons)
check("options write to the saved settings", S.list.compact.tbl == ClassCoachDB and S.list.specChoice.tbl == ClassCoachCharDB)
check("slider shows its unit", S.list.opacity.opts.format(60) == "60%" and S.list.scale.opts.format(1.1) == "1.10x")
local specs = S.list.specChoice.getOptions()
check("profile choices for this class", #specs == 3 and specs[1].value == "auto" and specs[2].value == "Enhancement" and specs[3].value == "Restoration", #specs)
SlashCmdList.CLASSCOACH("")
ClassCoach_OnAddonCompartmentClick()
check("the addon never opens the game's settings panel itself", S.opened == nil, tostring(S.opened))
SlashCmdList.CLASSCOACH("set compact on")
check("/coach set: a switch", ClassCoachDB.compact == true)
SlashCmdList.CLASSCOACH("set compact off"); SlashCmdList.CLASSCOACH("set opacity 400")
check("/coach set: a number, kept in range", ClassCoachDB.compact == false and ClassCoachDB.opacity == 100, tostring(ClassCoachDB.opacity))
SlashCmdList.CLASSCOACH("set opacity 75"); SlashCmdList.CLASSCOACH("set")
-- Changing an option shows on the next refresh, with no reload.
target({ name = "Trogg", level = 11, hostile = true, guid = "Creature-20" })
M.P.mana = 300; M.advance(1); f = tick(ns)
check("explanation shown by default", f.why.text ~= "" and f.why.shown, f.why.text)
ClassCoachDB.compact = true; f = tick(ns)
check("compact hides the explanation and keeps the icons", f.why.text == "" and nextText(f) ~= "", nextText(f))
ClassCoachDB.compact = false
ClassCoachDB.showMana = false; f = tick(ns)
check("mana bar can be switched off", f.bar.shown == false)
ClassCoachDB.showMana = true
ClassCoachDB.showCoach = false; f = tick(ns)
check("coach panel can be hidden", f.shown == false)
check("hidden coach panel does not stop the journey panel", journey(ns) ~= "(hidden)", journey(ns))
ClassCoachDB.showCoach = true; f = tick(ns)
check("and shown again", f.shown == true)
ClassCoachDB.journey = false; tick(ns)
check("journey panel can be switched off", journey(ns) == "(hidden)")
ClassCoachDB.journey = true
ClassCoachDB.food = false; M.P.buffs = {}; M.fire("UNIT_AURA", "player"); M.advance(2); tick(ns)
check("food reminder can be switched off", not journey(ns):find("No food buff"), journey(ns))
ClassCoachDB.food = true
ClassCoachCharDB.specChoice = "Enhancement"; tick(ns)
check("profile picked on the settings screen", ns.C.profileWhy == "chosen", tostring(ns.C.profileWhy))
ClassCoachCharDB.specChoice = "auto"; tick(ns)
target(nil)

M.printed = {}
SlashCmdList.CLASSCOACH("check")
check("/coach check says what the game says about hiding mana", table.concat(M.printed, " "):find("the game hides values: true; hidden: mana always", 1, true) ~= nil)
SlashCmdList.CLASSCOACH("spec")
SlashCmdList.CLASSCOACH("last")
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
check("no tick error", ns.C.lastError == nil, ns.C.lastError)

---------------------------------------------------------------------------
-- Seen in game: Lightning Shield cast with an enemy targeted showed under "already cast",
-- "You cast it on this enemy". A buff, heal or totem is never on the enemy.
target({ name = "Rockjaw Trogg", level = 11, hostile = true, guid = "Creature-99" })
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
cast(324); cast(8075); M.advance(0.5); local fs = tick(ns)
local shown = {}
for _, d in ipairs(ns.C.lastView.done or {}) do shown[#shown + 1] = d.label end
check("a buff and a totem cast with an enemy targeted are not 'already cast' on it", #shown == 0, table.concat(shown, ", "))
check("...nor counted as an enemy of the fight", ns.C.tracker.fight and not ns.C.tracker.fight.enemies[ns.Tracker.SELF] and ns.C.tracker.fight.targets == 0)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1)

-- No shield before a pull: the plan, the pull macro and the smart key start with it
-- (built out of combat; in a fight a macro cannot check buffs or mana).
M.P.buffs = { ["Well Fed"] = true }; M.P.totems = { [1] = true, [2] = true }
M.fire("UNIT_AURA", "player")
target({ name = "Rockjaw Trogg", level = 11, hostile = true, guid = "Creature-77" })
M.advance(1); f = tick(ns)
check("no shield: the pull plan starts with Lightning Shield", f.name.text == "Lightning Shield" and nextText(f) == "Lightning Bolt > Earth Shock",
  f.name.text .. " / " .. nextText(f))
SlashCmdList.CLASSCOACH("macros")
local pullMacro = M.macros[GetMacroIndexByName("CC Pull")]
check("no shield: CC Pull is still only the rank 1 bolt (the shield is on the plan and the smart key)",
  pullMacro and pullMacro.body == "#showtooltip\n/cast Lightning Bolt(Rank 1)", pullMacro and pullMacro.body)
M.P.buffs["Lightning Shield"] = true; M.fire("UNIT_AURA", "player"); M.advance(1); f = tick(ns)
SlashCmdList.CLASSCOACH("macros")
pullMacro = M.macros[GetMacroIndexByName("CC Pull")]
check("shield up: it drops out of the plan; the macro stays the bolt", f.name.text == "Lightning Bolt"
  and pullMacro and pullMacro.body == "#showtooltip\n/cast Lightning Bolt(Rank 1)", pullMacro and pullMacro.body)
M.P.mana = 50; M.P.buffs["Lightning Shield"] = nil; M.fire("UNIT_AURA", "player"); M.advance(1); f = tick(ns)
check("no shield but little mana: no shield on the plan", f.name.text ~= "Lightning Shield", f.name.text)
M.P.mana = 300; M.P.buffs["Lightning Shield"] = true; M.fire("UNIT_AURA", "player")
-- An old CC Shock (Shift and Ctrl clauses) still on a bar becomes the plain shock;
-- a player without one never gets it.
check("the retired CC Shock is not made", GetMacroIndexByName("CC Shock") == 0)
CreateMacro("CC Shock", "INV_MISC_QUESTIONMARK", "/startattack [harm,nodead]\n/cast [mod:shift] Flame Shock; [mod:ctrl] Frost Shock; Earth Shock")
ns.C.macrosAt = nil; ns.C.syncMacros(true)
local shock = M.macros[GetMacroIndexByName("CC Shock")]
check("an old CC Shock is rewritten to the plain Earth Shock", shock and shock.body == "#showtooltip\n/cast Earth Shock", shock and shock.body)
-- In a group CC Pull is the same bolt: it is one fixed press, not the plan
M.P.group = true; M.advance(1); tick(ns)
ns.C.macrosAt = nil; ns.C.syncMacros(true)
pullMacro = M.macros[GetMacroIndexByName("CC Pull")]
check("in a group CC Pull is still the same one bolt", pullMacro and pullMacro.body == "#showtooltip\n/cast Lightning Bolt(Rank 1)", pullMacro and pullMacro.body)

-- Restoration in a group: the healer does not open on the enemy
ClassCoachCharDB.specChoice = "Restoration"; M.advance(1); f = tick(ns)
check("Restoration in a group: no Lightning Bolt to open", f.name.text ~= "Lightning Bolt" and not nextText(f):find("Lightning Bolt", 1, true),
  f.name.text .. " / " .. nextText(f))
M.P.group = nil; M.advance(1); tick(ns)

-- Restoration (a dual spec): alone it levels with Icy Veins' damage plan
ClassCoachCharDB.specChoice = "Restoration"; M.advance(1); f = tick(ns)
check("Restoration profile picked", ns.C.profile.spec == "Restoration", ns.C.profile.spec)
check("Restoration alone: pull with Lightning Bolt", f.name.text == "Lightning Bolt", f.name.text)
check("Restoration talents: Icy Veins' order", (ns.Engine.talentFor(ns.C.profile, 12) or ""):find("Tidal Focus") ~= nil,
  tostring(ns.Engine.talentFor(ns.C.profile, 12)))
ClassCoachCharDB.specChoice = "auto"; M.advance(1); tick(ns)
target(nil)
check("no errors after the shield and Restoration checks", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))

---------------------------------------------------------------------------
-- Enhancement at 25, mana as it really is (spells cost a share of a small bar):
-- Stormstrike and one Earth Shock after it, the steady loop the guides give;
-- the smart key walks the pull plan out of a fight and is Stormstrike in it.
M.player({
  class = "SHAMAN", className = "Shaman", level = 25, mana = 900, maxMana = 900,
  spells = {
    [403] = { name = "Lightning Bolt", cost = 15 }, [915] = { name = "Lightning Bolt", cost = 75 }, [8046] = { name = "Earth Shock", cost = 45 },
    [8052] = { name = "Flame Shock", cost = 55 }, [8056] = { name = "Frost Shock", cost = 60 },
    [905] = { name = "Lightning Shield", cost = 40 }, [8019] = { name = "Rockbiter Weapon", cost = 80 },
    [6363] = { name = "Searing Totem", cost = 60 }, [8160] = { name = "Strength of Earth Totem", cost = 120 },
    [408342] = { name = "Fire Nova", cost = 150 }, [17364] = { name = "Stormstrike", cost = 30 },
    [939] = { name = "Healing Wave", cost = 110 }, [8004] = { name = "Lesser Healing Wave", cost = 100 },
  },
  book = { 403, 915, 8046, 8052, 8056, 905, 8019, 6363, 8160, 408342, 17364, 939, 8004 },
  actions = { [1] = 17364, [2] = 8046 },
  bindings = { ACTIONBUTTON1 = "1", ACTIONBUTTON2 = "2" },
})
M.P.buffs = { ["Lightning Shield"] = true, ["Well Fed"] = true }; M.P.mainHand = true; M.P.mainHandBuff = true
M.fire("PLAYER_LEVEL_UP", 25); M.fire("SPELLS_CHANGED"); M.fire("UNIT_AURA", "player"); M.advance(3)
ClassCoachCharDB.specChoice = "Enhancement"
target({ name = "Murloc", level = 24, hostile = true, guid = "Creature-250" })
M.advance(1); f = tick(ns)
check("25: the pull plan: totems, the bolt, then Stormstrike", f.name.text == "Strength of Earth Totem"
  and nextText(f) == "Searing Totem > Lightning Bolt", f.name.text .. " / " .. nextText(f))
SlashCmdList.CLASSCOACH("smart")
local key = ns.Smart.button
local ktext = key and key:GetAttribute("cc-text") or ""
check("25: the smart key walks the pull only out of a fight, and is Stormstrike in one", ktext ==
  "/startattack [@target,harm,nodead]\n/castsequence [nocombat] reset=target/combat Strength of Earth Totem, Searing Totem, Lightning Bolt(Rank 1), Stormstrike\n/cast [combat] Stormstrike", ktext)
local _, what = M.press(key)
check("25: first press out of a fight: the Earth totem", what == "Strength of Earth Totem", tostring(what))
cast(8160); M.P.totems[2] = true; _, what = M.press(key)
cast(6363); M.P.totems[1] = true; _, what = M.press(key)
check("25: then the bolt, at rank 1", what == "Lightning Bolt(Rank 1)", tostring(what))
cast(403); _, what = M.press(key)
check("25: pressed again while the bolt flies: Stormstrike, not the totems over again", what == "Stormstrike", tostring(what))
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); M.advance(1.5); f = tick(ns)
check("25: in the fight: Stormstrike first", f.name.text == "Stormstrike", f.name.text)
check("25: the ring shows the smart key on Stormstrike", f.key.text ~= "" , f.key.text)
-- the steady loop, with the global cooldown hiding every spell's state right after a cast
local function press(id)
  cast(id); M.P.cooldowns[id] = M.now + (id == 17364 and 8 or 6)
  if id == 8046 or id == 8052 or id == 8056 then for _, sh in ipairs({ 8046, 8052, 8056 }) do M.P.cooldowns[sh] = M.now + 6 end end
  M.gcdUntil = M.now + 1.5
end
local seen, pressed = {}, {}
for _ = 1, 48 do   -- 24 seconds, a tick every half second; press what the ring shows
  M.advance(0.5); f = tick(ns)
  seen[#seen + 1] = f.name.text
  local id = ({ Stormstrike = 17364, ["Earth Shock"] = 8046 })[f.name.text]
  if id and (not M.gcdUntil or M.now >= M.gcdUntil) and not (M.P.cooldowns[id] and M.now < M.P.cooldowns[id]) then
    press(id); pressed[#pressed + 1] = f.name.text
  end
end
local changes = 0
for i = 2, #seen do if seen[i] ~= seen[i - 1] then changes = changes + 1 end end
check("25: the loop is Stormstrike, Earth Shock, melee", table.concat(pressed, ","):find("^Stormstrike,Earth Shock,Stormstrike,Earth Shock,Stormstrike,Earth Shock") ~= nil,
  table.concat(pressed, ","))
check("25: the ring changes only when a press changes the plan (no flicker in the global cooldown)", changes <= #pressed * 2 + 1,
  changes .. " changes for " .. #pressed .. " presses: " .. table.concat(seen, ","))
check("25: Fire Nova not on one enemy", not table.concat(seen, ","):find("Fire Nova"), table.concat(seen, ","))
check("25: in the fight the key is Stormstrike, never a totem", select(2, M.press(key)) == "Stormstrike")
-- a second enemy in the fight: the key does not start over at the totems
target({ name = "Murloc", level = 24, hostile = true, guid = "Creature-251" })
check("25: an add: the key is still Stormstrike, no totems again", select(2, M.press(key)) == "Stormstrike")
cast(915)
M.P.cooldowns[17364] = M.now + 8; M.gcdUntil = nil; M.advance(1); f = tick(ns)
check("25: two enemies and a Fire totem up, spare mana: Fire Nova can come up", ns.C.lastState:enemies() >= 2, ns.C.lastState:enemies())
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1)
-- after the fight with half a bar: no 5-minute totems on the pull plan
M.P.totems = {}; M.P.mana = 400; M.readable.mana = true; M.fire("UNIT_POWER_UPDATE", "player"); M.advance(3); f = tick(ns)
local plan = f.name.text .. " > " .. nextText(f)
check("25: under half mana the pull plan drops no 5-minute totem", not plan:find("Strength of Earth"), plan)
M.readable.mana = "rest"; M.P.mana = 900; M.gcdUntil = nil
target(nil); M.advance(1); tick(ns)
ClassCoachCharDB.specChoice = "auto"
check("25: no errors", errors() == 0 and ns.C.lastError == nil, (ClassCoachDB.log and table.concat(ClassCoachDB.log, " || ") or "") .. tostring(ns.C.lastError))

---------------------------------------------------------------------------
-- Enhancement at 40 in a group: the tank pulls. Before combat the pull part and
-- the smart key hold only the shield and totems: no shock, no Stormstrike, no
-- Rage of the Farseer (a cooldown spent before the fight, and a pull).
M.player({
  class = "SHAMAN", className = "Shaman", level = 40, mana = 1800, maxMana = 1800,
  spells = {
    [403] = { name = "Lightning Bolt", cost = 15 }, [6041] = { name = "Lightning Bolt", cost = 160 }, [10412] = { name = "Earth Shock", cost = 200 },
    [10447] = { name = "Flame Shock", cost = 250 }, [10472] = { name = "Frost Shock", cost = 250 },
    [8134] = { name = "Lightning Shield", cost = 120 }, [10399] = { name = "Rockbiter Weapon", cost = 150 },
    [10437] = { name = "Searing Totem", cost = 170 }, [8161] = { name = "Strength of Earth Totem", cost = 225 },
    [17364] = { name = "Stormstrike", cost = 30 }, [425336] = { name = "Rage of the Farseer", cost = 0 },
    [10395] = { name = "Healing Wave", cost = 400 }, [10466] = { name = "Lesser Healing Wave", cost = 300 },
  },
  book = { 403, 6041, 10412, 10447, 10472, 8134, 10399, 10437, 8161, 17364, 425336, 10395, 10466 },
  actions = { [1] = 17364, [2] = 10412 },
  bindings = { ACTIONBUTTON1 = "1", ACTIONBUTTON2 = "2" },
})
M.P.buffs = { ["Well Fed"] = true }; M.P.mainHand = true; M.P.mainHandBuff = true; M.P.totems = {}
M.fire("PLAYER_LEVEL_UP", 40); M.fire("SPELLS_CHANGED"); M.fire("UNIT_AURA", "player"); M.advance(3)
ClassCoachCharDB.specChoice = "Enhancement"
target({ name = "Ogre", level = 40, hostile = true, guid = "Creature-400" })
M.advance(1); tick(ns)
SlashCmdList.CLASSCOACH("smart 9")
local key40 = ns.Smart.button
check("40 alone: the smart key pulls with the bolt", (key40:GetAttribute("cc-text") or ""):find("Lightning Bolt", 1, true) ~= nil, key40:GetAttribute("cc-text"))
-- joining a group between fights: the key on the bar changes by itself, out of combat
M.P.group = true
for _ = 1, 3 do M.advance(2.5); tick(ns) end
local loaded = key40:GetAttribute("cc-text") or ""
check("40 joins a group: the loaded key no longer casts at the enemy before combat",
  not (loaded:match("/castsequence %[nocombat%][^\n]*") or ""):find("Lightning Bolt", 1, true)
  and not (loaded:match("/castsequence %[nocombat%][^\n]*") or ""):find("Stormstrike", 1, true), loaded)
local s40 = ns.C.lastState
local names = {}
for _, st in ipairs(ns.Engine.pullPart(ns.C.profile, ns.Engine.plan(ns.C.profile, s40), s40)) do names[#names + 1] = st.key end
local pullLine = table.concat(names, ", ")
local function onEnemy(text)
  return text:find("Flame Shock", 1, true) or text:find("Stormstrike", 1, true) or text:find("Rage of the Farseer", 1, true)
    or text:find("Lightning Bolt", 1, true) or text:find("Earth Shock", 1, true)
end
check("40 in a group: the pull part is the shield and totems only", pullLine ~= "" and not onEnemy(pullLine), pullLine)
local built = ns.Engine.smartSteps(ns.C.profile, s40, {})
local before = (built.macrotext or ""):match("/castsequence %[nocombat%][^\n]*") or ""
check("40 in a group: the smart key casts nothing on the enemy before combat", not onEnemy(before), tostring(built.macrotext))
check("40 in a group: no auto attack before combat either", not (built.macrotext or ""):find("/startattack %[@target"), tostring(built.macrotext))
check("40 in a group: in the fight the key is still Stormstrike", (built.macrotext or ""):find("/cast [combat] Stormstrike", 1, true) ~= nil, tostring(built.macrotext))
M.P.buffs["Lightning Shield"] = true; M.P.totems = { true, true }; M.fire("UNIT_AURA", "player"); M.advance(1); tick(ns)
built = ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {})
check("40 in a group, everything up: the key is Stormstrike in the fight and nothing before it", built.macrotext ~= nil
  and not onEnemy(built.macrotext:match("/castsequence %[nocombat%][^\n]*") or "") and built.macrotext:find("/cast [combat] Stormstrike", 1, true) ~= nil,
  tostring(built.macrotext))
for _ = 1, 3 do M.advance(2.5); tick(ns) end
ns.C.syncSmart()
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); M.advance(1.5); local f40 = tick(ns)
check("40 in a group, nothing before the pull: in the fight the key casts Stormstrike", select(2, M.press(key40)) == "Stormstrike")
cast(425336); M.P.cooldowns[425336] = M.now + 60; M.advance(1.5); f40 = tick(ns)
check("...and the ring shows the key's binding on Stormstrike", f40.name.text == "Stormstrike" and f40.key.text == "9", f40.name.text .. " / " .. f40.key.text)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); tick(ns)
M.P.group = nil
-- alone the pull part ends on its spell on the enemy, but never on a cooldown: it would stall the sequence
M.P.buffs["Lightning Shield"] = nil; M.fire("UNIT_AURA", "player"); M.advance(1); tick(ns)
names = {}
local cdSeen = {}
for _, st in ipairs(ns.Engine.pullPart(ns.C.profile, ns.Engine.plan(ns.C.profile, ns.C.lastState), ns.C.lastState)) do
  names[#names + 1] = st.key
  if (ns.C.profile.spells[st.key] or {}).cd then cdSeen[#cdSeen + 1] = st.key end
end
check("40 alone: the pull part has no cooldown spell", #cdSeen == 0, table.concat(names, ", "))
local heal
for _, m in ipairs(ns.Engine.macros(ns.C.profile, ns.C.lastState)) do if m.name == "CC Heal" then heal = m.body end end
check("40: CC Heal is the one plain heal on yourself", heal == "#showtooltip\n/cast [@player] Lesser Healing Wave", tostring(heal))
target(nil); M.advance(1); tick(ns)
ClassCoachCharDB.specChoice = "auto"
check("40: no errors", errors() == 0 and ns.C.lastError == nil, (ClassCoachDB.log and table.concat(ClassCoachDB.log, " || ") or "") .. tostring(ns.C.lastError))
