-- Shaman: the pull, one shock an enemy, Stormstrike, totems, macros and the smart key; at the end the round
-- of each spec, played by pressing what the ring says. Also what no class owns yet: bars, supplies, enemy levels, the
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
check("one line explains the first", f.status.text == "It hits back at whoever hits you, for 10 minutes.", f.status.text)
local C = ns.Style.COLORS
check("the lantern light under the coach turns amber with something to do before the pull", f.wash.color and f.wash.color[1] == C.warn[1]
  and f.wash.alpha and f.wash.alpha > 0 and f.wash.alpha <= 0.35, tostring(f.wash.alpha))
M.advance(2); f = tick(ns)   -- the journey list is read every two seconds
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
check("Earth totem down: the Fire totem", f.name.text == "Searing Totem" and nextText(f) == "Lightning Bolt > Flame Shock", f.name.text .. " / " .. nextText(f))
cast(3599); M.P.totems[1] = true; M.advance(1.5); f = tick(ns)
check("totems down: pull with Lightning Bolt", f.name.text == "Lightning Bolt, rank 1", f.name.text)
check("no button casts it at rank 1 yet: not the key of the dear one", f.key.text == "", f.key.text)
-- before level 20: one shock per enemy, then melee (a fight of unknown length: the one that burns)
check("chain after the pull: one shock, then melee", nextText(f) == "Flame Shock > Melee", nextText(f))

-- Fight (the game already hides the enemy's name when combat starts)
local beforePull = journey(ns)
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
cast(529)
M.advance(1.5); f = tick(ns)
check("in combat: the one shock next", f.name.text == "Flame Shock", f.name.text)
check("journey panel stays up in combat, as it was before the pull", journey(ns) ~= "(hidden)" and journey(ns) == beforePull, journey(ns))
ClassCoachDB.journeyInCombat = false; tick(ns)
check("unless you turn that off", journey(ns) == "(hidden)", journey(ns))
ClassCoachDB.journeyInCombat = true; tick(ns)
check("turned back on mid-fight it comes back", journey(ns) == beforePull, journey(ns))
check("mana bar is handed the real hidden value", rawequal(f.bar.value, M.SECRET))
check("mana text written by the game", f.barText.secretText == true and f.barText.text == "%.0f%%", f.barText.text)
-- the shock cast, during the global cooldown (every spell reads "active", times hidden):
-- melee from here, and the ring holds still (before 20 one shock per enemy)
cast(8050); for _, shock in ipairs({ 8042, 8044, 8050 }) do M.P.cooldowns[shock] = M.now + 6 end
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
check("low mana advice", f.status.text:find("only swings", 1, true) ~= nil, f.status.text)
check("low mana: melee", f.name.text == "Melee", f.name.text)

M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
local r = ns.C.lastReport
check("fight report made", r ~= nil)
check("the report names the enemy: read before the fight, which hides it", r and r.headline:find("^Rockjaw Trogg %(11%): ") ~= nil, r and r.headline)
local tips = r and table.concat(r.tips, " | ") or ""
check("too many shocks before 20: tip", tips:find("3 shocks on one enemy") ~= nil, tips)
check("report casts line", r and r.casts and r.casts:find("Earth Shock ×2") ~= nil, r and r.casts)

M.fire("PLAYER_LEVEL_UP", 16); tick(ns)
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
target(nil)

-- The roadmap on the journey panel
M.advance(3); tick(ns)
check("journey: next milestone", journey(ns):find("At level 14: Cozy Sleeping Bag quest chain") ~= nil, journey(ns))
M.P.level = 20; M.fire("PLAYER_LEVEL_UP", 20); M.advance(3); tick(ns)
check("journey: class milestone due now", journey(ns):find("Ghost Wolf and Totemic Recall") ~= nil, journey(ns))
check("journey: a dungeon for your level", journey(ns):find("With a group: The Deadmines", 1, true) ~= nil, journey(ns))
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
check("bar replace: what you know, side by side in the layout's order", barRow(1) == "CC Pull 8044 8050 529 3599 8075" and barRow(49) == "324 8017 CC Rest"
  and barRow(61) == "CC Heal CC Interrupt 331", barRow(1) .. " / " .. barRow(49) .. " / " .. barRow(61))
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
SetBinding("SHIFT-2", "ACTIONPAGE2"); SetBinding("SHIFT-3", "ACTIONPAGE3")
M.P.page = 2; M.advance(1); f = tick(ns)
check("bar page: flagged before a pull", missing(ns):find("Main bar is on page 2") ~= nil, missing(ns))
M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; f = tick(ns)
check("bar page: said in a fight too", f.status.text:find("page 2") ~= nil and f.status.text:find("Shift%+1") ~= nil, f.status.text)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
SlashCmdList.CLASSCOACH("pages")
check("/coach pages: Shift+number freed and back on page 1", M.P.page == 1 and GetBindingAction("SHIFT-2") == "" and GetBindingAction("SHIFT-3") == "")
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

-- Settings
local specs = ns.Options.find("specChoice").choices()
check("profile choices for this class", #specs == 4 and specs[1][1] == "auto" and specs[2][1] == "Enhancement" and specs[3][1] == "Elemental" and specs[4][1] == "Restoration", #specs)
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
ClassCoachDB.showCoach = false; f = tick(ns)
check("coach panel can be hidden", f.shown == false)
check("hidden coach panel does not stop the journey panel", journey(ns) ~= "(hidden)", journey(ns))
ClassCoachDB.showCoach = true; f = tick(ns)
check("and shown again", f.shown == true)
SlashCmdList.CLASSCOACH("set journey off"); tick(ns)
check("journey panel can be switched off", journey(ns) == "(hidden)")
SlashCmdList.CLASSCOACH("set journey on"); tick(ns)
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
check("no shield: the pull plan starts with Lightning Shield", f.name.text == "Lightning Shield" and nextText(f) == "Lightning Bolt > Flame Shock",
  f.name.text .. " / " .. nextText(f))
SlashCmdList.CLASSCOACH("macros")
local pullMacro = M.macros[GetMacroIndexByName("CC Pull")]
check("no shield: CC Pull is still only the rank 1 bolt (the shield is on the plan and the smart key)",
  pullMacro and pullMacro.body == "#showtooltip\n/cast Lightning Bolt(Rank 1)", pullMacro and pullMacro.body)
M.P.buffs["Lightning Shield"] = true; M.fire("UNIT_AURA", "player"); M.advance(1); f = tick(ns)
SlashCmdList.CLASSCOACH("macros")
pullMacro = M.macros[GetMacroIndexByName("CC Pull")]
check("shield up: it drops out of the plan; the macro stays the bolt", f.name.text == "Lightning Bolt, rank 1"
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
check("Restoration talents: Icy Veins' order", ns.Engine.talentFor(ns.C.talentState.plan, 12) == "Tidal Focus",
  tostring(ns.Engine.talentFor(ns.C.talentState.plan, 12)))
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
check("25: in the fight: the shock that burns, while it walks to you", f.name.text == "Flame Shock", f.name.text)
-- the steady loop, with the global cooldown hiding every spell's state right after a cast
local function press(id)
  cast(id); M.P.cooldowns[id] = M.now + (id == 17364 and 8 or 6)
  if id == 8046 or id == 8052 or id == 8056 then for _, sh in ipairs({ 8046, 8052, 8056 }) do M.P.cooldowns[sh] = M.now + 6 end end
  M.gcdUntil = M.now + 1.5
end
local seen, pressed, keyShown = {}, {}, nil
for _ = 1, 48 do   -- 24 seconds, a tick every half second; press what the ring shows
  M.advance(0.5); f = tick(ns)
  seen[#seen + 1] = f.name.text
  local id = ({ Stormstrike = 17364, ["Earth Shock"] = 8046, ["Flame Shock"] = 8052 })[f.name.text]
  if id == 17364 then keyShown = f.key.text ~= "" end
  if id and (not M.gcdUntil or M.now >= M.gcdUntil) and not (M.P.cooldowns[id] and M.now < M.P.cooldowns[id]) then
    press(id); pressed[#pressed + 1] = f.name.text
  end
end
local changes = 0
for i = 2, #seen do if seen[i] ~= seen[i - 1] then changes = changes + 1 end end
check("25: the ring shows the smart key on Stormstrike", keyShown == true)
check("25: Flame Shock once, then the loop is Stormstrike, Earth Shock, melee", table.concat(pressed, ","):find("^Flame Shock,Stormstrike,Earth Shock,Stormstrike,Earth Shock,Stormstrike,Earth Shock") ~= nil,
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
cast(425336); M.P.cooldowns[425336] = M.now + 180; cast(10447); M.advance(1.5); f40 = tick(ns)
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

---------------------------------------------------------------------------
-- A Shaman who presses what the ring says
---------------------------------------------------------------------------
local DATA = {}
assert(loadfile(T.ROOT .. "/ClassCoach/Data/Spells.lua"))("ClassCoach", DATA)
local SPELL = DATA.SpellData.SHAMAN
-- What a spell costs of a full bar in percent, roughly as the client's costs are at each level.
local COST = { ["Lightning Bolt"] = 5, ["Chain Lightning"] = 11, ["Earth Shock"] = 7, ["Flame Shock"] = 7, ["Frost Shock"] = 7, ["Fire Nova"] = 9,
  ["Magma Totem"] = 14, ["Strength of Earth Totem"] = 6, ["Windfury Totem"] = 6, ["Lightning Shield"] = 6, ["Healing Wave"] = 12, ["Lesser Healing Wave"] = 11, ["Chain Heal"] = 12 }
local FREE = { ["Water Shield"] = true, ["Lightning Mastery"] = true, ["Rage of the Farseer"] = true, ["Nature's Swiftness"] = true, ["Call of the Elements"] = true }
local RANGE = { ["Lightning Bolt"] = 30, ["Chain Lightning"] = 30, ["Earth Shock"] = 20, ["Flame Shock"] = 20, ["Frost Shock"] = 20, ["Fire Nova"] = 30,
  ["Stormstrike"] = 5, ["Healing Wave"] = 40, ["Lesser Healing Wave"] = 40, ["Chain Heal"] = 40, ["Riptide"] = 40 }
local CAST = { ["Lightning Bolt"] = 2.5, ["Chain Lightning"] = 2.5, ["Healing Wave"] = 2.5, ["Chain Heal"] = 2.5 }
local SHOCK = { ["Earth Shock"] = true, ["Flame Shock"] = true, ["Frost Shock"] = true }
local TOTEM = { ["Searing Totem"] = 1, ["Magma Totem"] = 1, ["Strength of Earth Totem"] = 2, ["Stoneskin Totem"] = 2, ["Stoneclaw Totem"] = 2,
  ["Mana Spring Totem"] = 3, ["Healing Stream Totem"] = 3, ["Mana Tide Totem"] = 3, ["Windfury Totem"] = 4 }
local id, serial = {}, 0
for name, spell in pairs(SPELL) do id[name] = spell.ids[1] end

-- o: talents = { [name] = points }; a talent that is a spell is known when it is in there
local function shaman(spec, level, o)
  o = o or {}
  M.readable.mana = "rest"
  ClassCoachDB, ClassCoachCharDB = nil, { specChoice = spec }
  local spells, book, tree = {}, {}, {}
  for name, points in pairs(o.talents or {}) do tree[#tree + 1] = { name = name, rank = points, max = 5 } end
  for name, spell in pairs(SPELL) do
    if spell.talent and (o.talents or {})[name] or not spell.talent and level >= spell.level then
      local cost = math.floor(level * 60 * (FREE[name] and 0 or COST[name] or 3) / 100)
      spells[id[name]] = { name = name, cost = cost, range = RANGE[name], cast = CAST[name] }
      book[#book + 1] = id[name]
      if name == "Lightning Bolt" or name == "Earth Shock" then   -- a second rank, so that rank 1 is another one
        spells[id[name]].cost = math.floor(cost / 5)
        spells[spell.ids[2]] = { name = name, cost = cost, range = RANGE[name], cast = CAST[name] }
        book[#book + 1] = spell.ids[2]
      end
    end
  end
  table.sort(book)
  M.player({ class = "SHAMAN", className = "Shaman", level = level, mana = level * 60, maxMana = level * 60, spells = spells, book = book })
  M.P.tree, M.P.group = tree, o.group
  M.P.regenIdle, M.P.regenCasting = level * 0.6, 0
  M.P.buffs = { ["Well Fed"] = true }
  M.P.mainHand, M.P.mainHandBuff, M.gcdUntil, M.P.plates = true, true, nil, nil
  local ns = load()
  M.fire("SPELLS_CHANGED"); M.fire("UNIT_AURA", "player"); M.advance(2); tick(ns)
  return ns
end
local function enemy(o)
  serial = serial + 1
  local t = { name = "Boar", level = M.P.level, hostile = true, guid = "Creature-" .. serial, yards = 28, inMelee = false }
  for k, v in pairs(o or {}) do t[k] = v end
  return t
end
-- Presses what the ring shows for so many seconds; returns the presses, with "Melee" where it said to swing.
local function play(ns, seconds, o)
  o = o or {}
  local out, waits, mastery = {}, M.now, -math.huge
  local ends = M.now + seconds
  while M.now < ends do
    local f = tick(ns)
    local name = f.name.text:gsub(", rank 1", "")
    if name ~= out[#out] and not id[name] then out[#out + 1] = name end
    if id[name] and M.now >= waits and (M.P.cooldowns[id[name]] or 0) <= M.now and not (f.why.text:find("^Step closer") or f.why.text:find("^It is coming")) and not f.why.text:find("let the tank") then
      local meta = ns.C.profile.spells[name]
      out[#out + 1] = name
      local casting = CAST[name] or 0
      if casting > 0 then M.advance(casting) end
      cast(id[name])
      local cd = not (name == "Chain Lightning" and M.now - mastery < 15) and SPELL[name].cooldown
      for other in pairs(SHOCK[name] and SHOCK or { [name] = true }) do if cd then M.P.cooldowns[id[other]] = M.now + cd; M.P.cooldowns[SPELL[other].ids[2] or 0] = M.now + cd end end
      if name == "Lightning Mastery" then mastery = M.now; M.P.cooldowns[id["Chain Lightning"]] = nil end
      if name == "Call of the Elements" then M.P.totems = { true, true, true, true } end
      if TOTEM[name] then M.P.totems[TOTEM[name]] = true end
      if name:find("Shield") then M.P.buffs[name] = { left = 600, lasts = 600 }; M.fire("UNIT_AURA", "player") end
      if meta.harm and not M.P.combat then M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED") end
      waits = M.now + math.max(0.1, (TOTEM[name] and 1 or 1.5) - casting)
    end
    M.advance(0.25)
    local t = M.P.target
    if M.P.combat and t and t.yards and t.yards > 3 and not o.stays then t.yards = math.max(3, t.yards - 2); t.inMelee = t.yards <= 5 end
  end
  return table.concat(out, " > ")
end
local function group(ns, ids)
  M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
  for i = 1, ids do M.plate("nameplate" .. i, enemy({ fighting = true, threat = 0 })) end
  return ns
end
local function over()
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); target(nil)
  for token in pairs(M.P.plates or {}) do M.plate(token, nil) end
  M.advance(3)
end
local function starts(what, line, expected) check(what, line:sub(1, #expected) == expected, line) end
local function has(line, what) return (" > " .. line .. " > "):find(" > " .. what .. " > ", 1, true) ~= nil end
local function noErrors(what) check(what .. ": no errors", errors() == 0 and ns.C.lastError == nil, (ClassCoachDB.log and table.concat(ClassCoachDB.log, " || ") or "") .. tostring(ns.C.lastError)) end
-- the family `family` as the coach sees it now: the pick
local function use(family)
  for _, c in ipairs(ns.Engine.choices(ns.C.profile, ns.C.lastState)) do if c.id == family then return c.pick, c.why, c.ok end end
end
local line

-- Enhancement alone -----------------------------------------------------
ns = shaman("Enhancement", 4); target(enemy())
line = play(ns, 20)
starts("4: a bolt to pull, one shock, a bolt while it walks, then swings", line, "Stoneskin Totem > Lightning Bolt > Earth Shock > Lightning Bolt > Melee")
check("4: only one shock", select(2, line:gsub("Earth Shock", "")) == 1, line)
check("4: before level 10 Stoneskin is the Earth totem", use("earth") == "Stoneskin Totem", use("earth"))
check("4: the weapon buff is Rockbiter", use("weapon") == "Rockbiter Weapon", use("weapon"))
over(); noErrors("Enhancement 4")

ns = shaman("Enhancement", 16)
ClassCoachCharDB.kill = { avg = 9, n = 9, v = 2 }   -- your enemies die in 9 seconds
target(enemy()); line = play(ns, 11)
check("16, short fights: Earth Shock, and no totem or burn that has no time to pay off", has(line, "Earth Shock") and not has(line, "Flame Shock") and not has(line, "Searing Totem"), line)
over(); ClassCoachCharDB.kill = nil
target(enemy()); line = play(ns, 20)
check("16, a fight of unknown length: the burn, and no second shock", has(line, "Searing Totem") and has(line, "Flame Shock") and not has(line, "Earth Shock"), line)
over()
check("16 alone: Rockbiter on the weapon", use("weapon") == "Rockbiter Weapon")
M.P.group = true; M.advance(1); tick(ns)
check("16 in a group: Flametongue, which makes no extra threat", use("weapon") == "Flametongue Weapon", use("weapon"))
M.P.group = nil; noErrors("Enhancement 16")

local TALENTS = { ["Thundering Strikes"] = 5, ["Shamanistic Focus"] = 1, ["Stormstrike"] = 1 }
ns = shaman("Enhancement", 40, { talents = TALENTS })
check("40: Windfury on the weapon and as Air totem, also alone", use("weapon") == "Windfury Weapon" and use("air") == "Windfury Totem")
check("40: Strength of Earth, Searing and Mana Spring", use("earth") == "Strength of Earth Totem" and use("fire") == "Searing Totem" and use("water") == "Mana Spring Totem")
target(enemy()); line = play(ns, 24)
starts("40: shield, totems one by one, the bolt, then the round", line, "Lightning Shield > Strength of Earth Totem > Windfury Totem > Mana Spring Totem > Searing Totem > "
  .. "Lightning Bolt > Flame Shock > Stormstrike > Melee > Earth Shock > Melee > Stormstrike > Melee > Earth Shock")
check("40, one enemy: no Fire Nova, no Magma Totem, no Stoneclaw", not (has(line, "Fire Nova") or has(line, "Magma Totem") or has(line, "Stoneclaw Totem")), line)
over()
M.P.totems, M.P.mana = {}, M.P.maxMana; M.advance(3); tick(ns)
target(enemy({ yards = 3, inMelee = true })); group(ns, 4); line = play(ns, 12)
starts("40 alone, several enemies: Magma Totem, Fire Nova from it", line, "Magma Totem > Fire Nova")
check("...and Stoneclaw once to draw them off", select(2, line:gsub("Stoneclaw", "")) == 1, line)
M.P.mana = 150; for _ = 1, 4 do M.advance(1); tick(ns) end
check("40, mana low: nothing on the ring that costs more than Stormstrike", ({ Melee = true, Stormstrike = true })[ns.Panel.frame.name.text] == true, ns.Panel.frame.name.text)
over(); noErrors("Enhancement 40")

-- an enemy that casts: the shock is kept for that, before everything else
M.P.mana, M.P.cooldowns = M.P.maxMana, {}
target(enemy({ yards = 3, inMelee = true, casts = "cast" })); M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); M.advance(1); local fc = tick(ns)
check("an enemy that casts: Earth Shock stops it", fc.name.text == "Earth Shock" and fc.why.text:find("stops it", 1, true) ~= nil, fc.name.text .. " / " .. fc.why.text)
over()

-- Enhancement in a group, level 60 --------------------------------------
TALENTS["Maelstrom Weapon"], TALENTS["Rage of the Farseer"], TALENTS["Call of Flame"], TALENTS["Trial by Fire"] = 5, 1, 3, 2
ns = shaman("Enhancement", 60, { talents = TALENTS, group = true })
target(enemy({ elite = true })); line = play(ns, 8)
check("60 in a group, before the pull: shield and all totems in one cast, nothing on the enemy", line:find("^Lightning Shield > Call of the Elements") ~= nil and not has(line, "Lightning Bolt"), line)
check("60: Magma Totem is the Fire totem for a boss", use("fire") == "Magma Totem", use("fire"))
target(enemy({ elite = true, yards = 3, inMelee = true })); M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); M.advance(1); local after = tick(ns).name.text
check("...in the fight also over the totem that Call of the Elements put down", after == "Magma Totem", after)
M.P.mana = M.P.maxMana * 0.4; M.readable.mana = true; M.advance(1); after = tick(ns).name.text
check("...at half mana neither the ring nor the page asks for it", after ~= "Magma Totem" and use("fire") == "Searing Totem", after .. " / " .. use("fire"))
M.readable.mana, M.P.mana = "rest", M.P.maxMana; over()
M.P.totems = {}; M.advance(6); tick(ns)
target(enemy({ elite = true, yards = 3, inMelee = true })); M.P.combat = true; M.P.mana = M.P.maxMana; M.fire("PLAYER_REGEN_DISABLED")
line = play(ns, 12)
starts("60, a boss: Fire totem, the burn, Rage of the Farseer, Stormstrike", line, "Magma Totem > Flame Shock > Rage of the Farseer > Stormstrike")
local s60 = ns.C.lastState
check("60: Flame Shock burns 21 seconds with Call of Flame, Fire Nova is back in 6", s60:duration("Flame Shock") == 21 and s60:cooldown("Fire Nova") == 6,
  tostring(s60:duration("Flame Shock")) .. " " .. tostring(s60:cooldown("Fire Nova")))
check("60: the filler says where to look for Maelstrom Weapon", ns.C.profile.filler[1].why(s60):find("Maelstrom Weapon shows 5", 1, true) ~= nil)
M.P.cooldowns[id["Stormstrike"]] = M.now + 5; M.P.lit = { [SPELL["Lightning Bolt"].ids[2]] = true }; M.advance(1); fc = tick(ns)
check("60: the button of Lightning Bolt lights up: the free bolt", fc.name.text == "Lightning Bolt", fc.name.text)
M.P.lit, M.P.cooldowns = nil, { [id["Stormstrike"]] = M.now + 8, [id["Fire Nova"]] = M.now + 6 }
cast(id["Stormstrike"]); M.P.target.threat = 3; M.advance(1); fc = tick(ns)
check("in a group, the enemy turns to you: Frost Shock, not Earth Shock", fc.name.text == "Frost Shock", fc.name.text)
over(); noErrors("Enhancement 60")

-- Elemental ---------------------------------------------------------------
ns = shaman("Elemental", 20, { talents = { ["Call of Flame"] = 2 } })
target(enemy()); line = play(ns, 20)
starts("Elemental 20: Searing Totem, a bolt from far away, the burn, bolts", line,
  "Lightning Shield > Stoneskin Totem > Searing Totem > Lightning Bolt > Flame Shock > Lightning Bolt > Lightning Bolt")
check("...and no Earth Shock: that is for an enemy that casts", not has(line, "Earth Shock"), line)
M.P.mana = 100; for _ = 1, 4 do M.advance(1); tick(ns) end
check("Elemental, mana low: swings", ns.Panel.frame.name.text == "Melee", ns.Panel.frame.name.text)
over()
SlashCmdList.CLASSCOACH("smart 9"); M.P.mana = M.P.maxMana; M.advance(3); tick(ns); ns.C.syncSmart()
check("Elemental: the smart key is Lightning Bolt in a fight, so it never stands still", (ns.Smart.button:GetAttribute("cc-text") or ""):find("/cast [combat] Lightning Bolt", 1, true) ~= nil,
  ns.Smart.button:GetAttribute("cc-text"))
noErrors("Elemental 20")
ns = shaman("Elemental", 5)
local early = ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).macrotext or ""
check("Elemental 5: the smart key pulls with the bolt, and then only swings", early:find("Lightning Bolt", 1, true) ~= nil and early:find("/startattack", 1, true) ~= nil
  and not early:find("/cast [combat]", 1, true), early)

ns = shaman("Elemental", 60, { talents = { ["Call of Flame"] = 3, ["Trial by Fire"] = 2, ["Call of Thunder"] = 1, ["Lightning Mastery"] = 1, ["Water Shield"] = 1 } })
check("Elemental alone: Stoneskin, since you do not live off swings", use("earth") == "Stoneskin Totem" and use("shield") == "Water Shield")
target(enemy()); line = play(ns, 20)
starts("Elemental 60, one enemy: the burn, Lightning Mastery, bolts", line, "Water Shield > Stoneskin Totem > Mana Spring Totem > Searing Totem > "
  .. "Lightning Bolt > Flame Shock > Lightning Mastery > Lightning Bolt > Lightning Bolt")
check("...never Chain Lightning on one enemy", not has(line, "Chain Lightning"), line)
M.P.lit = { [id["Chain Lightning"]] = true }; M.P.cooldowns = { [id["Lightning Mastery"]] = M.now + 60 }; M.advance(6); fc = tick(ns)
check("...unless its button lights up: then it is free", fc.name.text == "Chain Lightning" and fc.why.text:find("free", 1, true) ~= nil, fc.name.text)
M.P.lit = nil; over()
M.P.totems, M.P.cooldowns, M.P.mana, M.P.group = {}, {}, M.P.maxMana, true; M.advance(130); tick(ns)
target(enemy({ yards = 18, elite = true })); group(ns, 4); line = play(ns, 9, { stays = true })
starts("Elemental 60, a pack far away: Lightning Mastery, Chain Lightning again and again", line,
  "Searing Totem > Lightning Mastery > Chain Lightning > Chain Lightning > Chain Lightning")
line = line .. " > " .. play(ns, 25, { stays = true })
check("...and no Magma Totem or Fire Nova, which would hit nothing", not has(line, "Magma Totem") and not has(line, "Fire Nova") and use("fire") == "Searing Totem", line)
M.P.target.yards, M.P.target.inMelee, M.P.mana, M.readable.mana = 3, true, M.P.maxMana, true; M.advance(1); fc = tick(ns)
check("...next to them: Magma Totem, also over the Searing Totem", fc.name.text == "Magma Totem" and use("fire") == "Magma Totem", fc.name.text)
M.P.cooldowns[id["Chain Lightning"]], M.P.cooldowns[id["Fire Nova"]] = nil, M.now + 20
cast(id["Magma Totem"]); M.P.mana = M.P.maxMana * 0.4; M.advance(1); fc = tick(ns)
check("...at half mana no Chain Lightning outside Lightning Mastery", fc.name.text ~= "Chain Lightning" and fc.name.text ~= "Magma Totem", fc.name.text)
M.P.mana = M.P.maxMana * 0.15; M.P.target.yards, M.P.target.inMelee = 18, false; M.advance(3); fc = tick(ns)
check("...at low mana the bolt his key casts, not a walk into the pack", fc.name.text == "Lightning Bolt" and ns.C.lastView.chain[1].rank == nil, fc.name.text)
M.P.unusable = { [id["Lightning Bolt"]] = true, [SPELL["Lightning Bolt"].ids[2]] = true }; M.advance(1); fc = tick(ns)
check("...no mana for a bolt: he waits where he stands", fc.name.text == "Wait" and fc.why.text:find("Stay here", 1, true) ~= nil, fc.name.text .. ": " .. fc.why.text)
M.P.unusable = nil; M.advance(1); tick(ns)
check("...and the line below says the same", ns.C.profile.advice.low(ns.C.lastState):find("only Lightning Bolt", 1, true) ~= nil)
M.readable.mana = "rest"
check("Elemental in a group: Strength of Earth and Windfury for the others", use("earth") == "Strength of Earth Totem" and use("air") == "Windfury Totem")
over(); noErrors("Elemental 60")

-- Restoration -------------------------------------------------------------
ns = shaman("Restoration", 12)
-- it named Chain Lightning from level 1
check("Restoration 12: no text about a spell of later", not (tick(ns).why.text .. nextText(ns.Panel.frame)):find("Chain", 1, true))
target(enemy()); line = play(ns, 25)
starts("Restoration 12 alone: a few bolts and the burn, then swings", line, "Lightning Shield > Stoneskin Totem > Searing Totem > Lightning Bolt > Flame Shock > Lightning Bolt > Lightning Bolt > Melee")
over()
-- it asked for a weapon buff that was not on its bars
for _, level in ipairs({ 5, 12, 35 }) do
  ns = shaman("Restoration", level)
  local pick = use("weapon")
  local buttons = {}
  for _, bar in pairs(ns.Engine.bars(ns.C.profile, ns.C.lastState, { macro = function() return false end, book = function() end, item = function() end })) do
    for _, b in ipairs(bar) do buttons[b.label] = true end
  end
  check(("Restoration %d: the weapon buff it asks for has a button"):format(level), buttons[pick] == true, tostring(pick))
end

-- alone before 10 the shock is an attack; the macro for stopping a cast has its weakest rank
ns = shaman("Restoration", 8)
local best
for _, b in ipairs(ns.Engine.bars(ns.C.profile, ns.C.lastState, { macro = function() return true end, book = function() end, item = function() end }).fight) do
  if b.label == "Earth Shock" then best = b.spell end
end
check("Restoration 8: Earth Shock has a button of its own, at its best rank", best == SPELL["Earth Shock"].ids[2], tostring(best))

-- Elemental before 30: the end of an enemy is for the weapon, once the coach knows how long they take
for level, wanted in pairs({ [14] = "Melee", [32] = "Lightning Bolt" }) do
  ns = shaman("Elemental", level); ClassCoachCharDB.kill = { n = 10, avg = 20, v = 2 }
  M.P.mana = math.floor(M.P.maxMana * 0.6); M.advance(3); tick(ns)
  target(enemy({ inMelee = true, yards = 3 })); cast(id["Lightning Bolt"]); M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); tick(ns)
  cast(id["Searing Totem"]); cast(id["Flame Shock"]); M.advance(6); tick(ns)
  local early = tick(ns).name.text
  M.advance(12)
  check(("Elemental %d, half the mana: bolts, and at the end %s"):format(level, wanted), early == "Lightning Bolt" and tick(ns).name.text == wanted, early .. " > " .. ns.Panel.frame.name.text)
  over()
end

local HEALER = { ["Water Shield"] = 1, ["Mana Tide Totem"] = 1, ["Nature's Swiftness"] = 1, ["Riptide"] = 1 }
local tank = { name = "Tank", class = "WARRIOR", level = 45, friend = true, role = "TANK", guid = "Player-1", buffs = {} }
ns = shaman("Restoration", 45, { talents = HEALER })
M.P.party = { tank }; M.advance(1); tick(ns)
target(enemy({ yards = 20 })); line = play(ns, 8, { stays = true })
check("Restoration in a group, before the pull: shield and totems, nothing on the enemy", line:find("^Water Shield > Call of the Elements") ~= nil and not has(line, "Lightning Bolt"), line)
M.P.target.fighting = true; M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); line = play(ns, 10, { stays = true })
starts("...in the fight: Riptide every 8 seconds, else heal", line, "Riptide > Heal > Riptide > Heal")
check("...and never a spell on the enemy", not (has(line, "Flame Shock") or has(line, "Lightning Bolt") or has(line, "Earth Shock")), line)
check("...the healing order names what you know", ns.C.profile.filler[1].why(ns.C.lastState):find("Chain Heal, first on the one with Riptide", 1, true) ~= nil)
M.P.mana = M.P.maxMana * 0.7; M.readable.mana = true; M.P.cooldowns = { [id["Riptide"]] = M.now + 8 }; M.advance(1); fc = tick(ns)
check("...less than four fifths of your mana left: Mana Tide Totem", fc.name.text == "Mana Tide Totem", fc.name.text)
target(tank); M.advance(1); fc = tick(ns)
check("...also with the tank targeted, where a heal always fits", fc.name.text == "Mana Tide Totem", fc.name.text)
target(nil); M.advance(1); tick(ns)
cast(id["Mana Tide Totem"]); M.P.cooldowns[id["Mana Tide Totem"]] = M.now + 300; M.advance(13); M.P.cooldowns[id["Riptide"]] = M.now + 8; fc = tick(ns)
check("...and when it is gone, Mana Spring Totem again", fc.name.text == "Mana Spring Totem", fc.name.text)
M.readable.mana = "rest"; cast(id["Mana Spring Totem"])
M.P.cooldowns[id["Riptide"]] = nil; target(tank); M.advance(1); fc = tick(ns)
check("the tank targeted: Riptide on him", fc.name.text == "Riptide", fc.name.text)
cast(id["Riptide"]); M.P.cooldowns[id["Riptide"]] = M.now + 8; M.advance(1); fc = tick(ns)
check("...then Healing Wave, with the others for when they fit better", fc.name.text == "Healing Wave" and fc.why.text:find("Lesser Healing Wave", 1, true) ~= nil, fc.name.text .. " / " .. fc.why.text)
local swift
for _, m in ipairs(ns.Engine.macros(ns.C.profile, ns.C.lastState)) do if m.name == "CC Swift Heal" then swift = m.body end end
check("CC Swift Heal: Nature's Swiftness, then Healing Wave", swift == "#showtooltip Nature's Swiftness\n/cast Nature's Swiftness\n/cast Healing Wave", tostring(swift))
ns.C.tracker.buffs["Water Shield"], ns.C.buffs["Water Shield"] = nil, nil; M.advance(1); fc = tick(ns)
check("your own shield is gone while the tank is targeted: put it back", fc.name.text == "Water Shield", fc.name.text)
cast(id["Water Shield"]); M.advance(1); fc = tick(ns)
check("...once: it is on you, not on him", fc.name.text ~= "Water Shield" and ns.C.lastState:buffLeft("Water Shield") > 500, fc.name.text)
over(); target(tank); M.advance(2); fc = tick(ns)
check("the tank targeted before the pull: no Riptide, and the heal only when he is hurt", fc.name.text == "Healing Wave" and fc.why.text:find("^When he is hurt") ~= nil, fc.name.text .. " / " .. fc.why.text)
M.P.party, M.P.group = nil, nil; M.advance(2); fc = tick(ns)
check("alone, somebody walks by: no heal", fc.name.text ~= "Healing Wave" and fc.name.text ~= "Riptide", fc.name.text)
check("the Fire totem of a healer is Searing Totem, as on the ring", use("fire") == "Searing Totem")
target(nil); noErrors("Restoration 45")

-- The four at once are in the plan before an enemy is targeted, and then no single ones
ns = shaman("Enhancement", 22, { group = true })
local function planned() local out = {} for _, st in ipairs(ns.Engine.plan(ns.C.profile, ns.C.lastState)) do out[#out + 1] = st.key end return table.concat(out, " > ") end
check("a group, nobody targeted: one cast for all totems", has(planned(), "Call of the Elements") and not has(planned(), "Strength of Earth Totem") and not has(planned(), "Searing Totem"), planned())
local smart = ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).macrotext or ""
check("...the smart key casts it too, before the fight", smart:find("[nocombat]", 1, true) ~= nil and smart:find("Call of the Elements", 1, true) ~= nil and not smart:find("Earth Totem", 1, true), smart)
cast(id["Call of the Elements"]); M.P.totems = { true, true, true, true }; M.advance(5); tick(ns)
check("...they stand: no totem in the plan", not planned():find("Totem", 1, true) and not has(planned(), "Call of the Elements"), planned())
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); target(enemy({ fighting = true })); M.advance(58); tick(ns)
check("...and the coach knows how long, also in a fight", ns.C.lastState:totemUp("earth") and not ns.C.lastState:totemUp("fire"))
over()
-- An empty totem bar: it plants nothing, and was asked for for ever
ns = shaman("Enhancement", 22, { group = true }); target(enemy({ elite = true })); M.advance(1)
local calls = 0
for _ = 1, 20 do 
  local name = tick(ns).name.text
  if name == "Call of the Elements" then calls = calls + 1; cast(id[name]) elseif name == "Lightning Shield" then cast(id[name]); M.P.buffs[name] = true; M.fire("UNIT_AURA", "player") end
  M.advance(2)
end
check("an empty totem bar: Call of the Elements is not asked for again and again", calls == 1, tostring(calls))

-- Alone a set of 5-minute totems is for a full bar
ns = shaman("Enhancement", 40, { talents = TALENTS })
M.P.mana = M.P.maxMana * 0.62; M.advance(3); target(enemy()); line = play(ns, 6)
check("alone, not enough mana for a new set at every enemy: only Searing Totem", has(line, "Searing Totem") and not has(line, "Strength of Earth Totem") and not has(line, "Windfury Totem"), line)
over()

-- The totem quests stay on the list until they are done
ns = shaman("Enhancement", 13)
check("13, the Fire totem is there: no word about its quest", not journey(ns):find("Fire Totem quest", 1, true), journey(ns))
SPELL["Searing Totem"].level = 61; ns = shaman("Enhancement", 13); SPELL["Searing Totem"].level = 10
check("13, without it: still on the list", journey(ns):find("Fire Totem quest", 1, true) ~= nil, journey(ns))

-- What the coach says after a fight ----------------------------------------
local function tip(spec, level, f, state)
  for _, p in ipairs(ns.Profiles.forClass("SHAMAN")) do
    if p.spec == spec then
      f.castCount, f.targets = f.castCount or {}, f.targets or 1
      f.most = f.most or f.targets
      local s = setmetatable(state or {}, { __index = { level = level, known = function() return true end, talent = function() return 0 end, cooldownLeft = function() return 0 end,
        sinceCast = function() return math.huge end } })
      for _, rule in ipairs(p.tips) do local said = rule(f, s); if said then return said end end
    end
  end
end
local function says(what, said, word) check("tip: " .. what, word and said ~= nil and said:find(word, 1, true) ~= nil or not word and said == nil, tostring(said)) end
says("Stormstrike forgotten", tip("Enhancement", 40, { duration = 30, castCount = { Stormstrike = 1 } }), "Stormstrike")
says("nothing after a good fight", tip("Enhancement", 40, { duration = 30, castCount = { Stormstrike = 4, ["Earth Shock"] = 3, ["Fire Nova"] = 2 } }))
says("bolts up close", tip("Enhancement", 40, { duration = 30, castCount = { Stormstrike = 4, ["Lightning Bolt"] = 4 } }), "swing")
says("a burn in a short fight", tip("Enhancement", 16, { duration = 6, castCount = { ["Flame Shock"] = 1 } }, { killTime = 9 }), "Flame Shock needs time")
says("...but not while the ring itself does not know how long your fights last", tip("Enhancement", 16, { duration = 6, castCount = { ["Flame Shock"] = 1 } }))
says("three enemies, one of them targeted", tip("Elemental", 40, { duration = 30, endPct = 80, most = 3, castCount = { ["Lightning Bolt"] = 6 } }), "Fire Nova")
says("no burn in a long fight", tip("Elemental", 40, { duration = 30, castCount = { ["Lightning Mastery"] = 1 } }), "Flame Shock early")
says("the burn cast too early", tip("Elemental", 40, { duration = 30, castCount = { ["Flame Shock"] = 5 } }), "too early")
says("Lightning Mastery left unused", tip("Elemental", 40, { duration = 50, castCount = { ["Flame Shock"] = 3 } }), "Lightning Mastery")
says("...which came back just as the fight ended", tip("Elemental", 40, { duration = 50, castCount = { ["Flame Shock"] = 3 } }, { sinceCast = function() return 125 end }))
says("ran dry, though the ring had asked for swings", tip("Elemental", 14, { duration = 20, endPct = 6, manaMax = 600, casts = { { name = "Lightning Bolt", count = 6, mana = 360 } },
  castCount = { ["Lightning Bolt"] = 6, ["Flame Shock"] = 1 } }), "ran dry")
says("...not for the one dear bolt the ring asked for", tip("Elemental", 14, { duration = 20, endPct = 17, manaMax = 600, casts = { { name = "Lightning Bolt", count = 6, mana = 360 } },
  castCount = { ["Lightning Bolt"] = 6, ["Flame Shock"] = 1 } }))
says("four bolts on one enemy", tip("Restoration", 24, { duration = 20, endPct = 25, castCount = { ["Lightning Bolt"] = 4 } }), "4 bolts")
says("...on two enemies the ring asks for that many", tip("Restoration", 24, { duration = 20, endPct = 25, targets = 2, castCount = { ["Lightning Bolt"] = 6 } }))
says("Riptide too rarely", tip("Restoration", 45, { duration = 60, castCount = { Riptide = 1 } }, { inGroup = true }), "Riptide more often")
says("ran dry without Mana Tide", tip("Restoration", 45, { duration = 60, endPct = 10, castCount = { Riptide = 6 } }, { inGroup = true }), "Mana Tide Totem")
says("the dear heal too often", tip("Restoration", 45, { duration = 60, endPct = 30, castCount = { Riptide = 6, ["Lesser Healing Wave"] = 5, ["Healing Wave"] = 1, ["Mana Tide Totem"] = 1 } },
  { inGroup = true }), "Lesser Healing Wave costs")

-- Your race's ability with the big one, for the races that have one
local orc = { ["Blood Fury"] = { name = "Blood Fury" }, ["Lightning Mastery"] = { name = "Lightning Mastery" } }
for _, p in ipairs(ns.Profiles.forClass("SHAMAN")) do
  local burst
  local s = { spells = orc, known = function(_, key) return orc[key] ~= nil end }
  for _, m in ipairs(p.macros) do if m.name == "CC Burst" then burst = m.body(s) end end
  if p.spec == "Elemental" then
    check("CC Burst: Blood Fury and Lightning Mastery", burst == "#showtooltip Lightning Mastery\n/cast Blood Fury\n/cast Lightning Mastery", tostring(burst))
    orc["Blood Fury"] = nil
    for _, m in ipairs(p.macros) do if m.name == "CC Burst" then burst = m.body(s) end end
    check("...and no macro for a Dwarf, whose race has nothing to add", burst == nil, tostring(burst))
  end
end
