-- Loads ClassCoach into the fake client and plays through a few sessions.
-- Run with: tests/run.sh   (Lua 5.1, the same Lua as WoW)
local ROOT = ROOT or "."
local M = dofile(ROOT .. "/tests/mock.lua")

local passed, failed = 0, 0
local function check(name, cond, detail)
  if cond then passed = passed + 1 else failed = failed + 1; print_real("FAIL " .. name .. (detail and ("  -- " .. tostring(detail)) or "")) end
end

local function load(extra)
  local ns = {}
  local toc = io.open(ROOT .. "/ClassCoach/ClassCoach.toc"):read("*a")
  local files = {}
  for line in toc:gmatch("[^\n]+") do
    if not line:match("^#") and line:match("%.lua%s*$") then
      files[#files + 1] = ROOT .. "/ClassCoach/" .. line:gsub("\\", "/"):gsub("%s+$", "")
    end
  end
  if extra then table.insert(files, #files - 1, ROOT .. "/" .. extra) end   -- before the panel and main file
  for _, path in ipairs(files) do
    local chunk = assert(loadfile(path))
    chunk("ClassCoach", ns)
  end
  if not KEEP_LIMITS then ns.C.rescanGap, ns.C.macroGap = 0, 0 end   -- the rate limits have their own test
  M.fire("ADDON_LOADED", "ClassCoach")
  M.fire("PLAYER_ENTERING_WORLD")
  M.advance(1)
  return ns
end

local function panel() return ClassCoachPanelRef end
local function tick(ns)
  local driver = ns.C.driver
  driver.scripts.OnUpdate(driver, 1)
  return ns.Panel.frame
end
local function cast(id, cost)
  M.P.mana = M.P.mana - (cost or M.P.spells[id].cost or 0)
  M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id)
end
-- Selecting an enemy fires the game's event, like a real click does.
local function target(t)
  M.P.target = t
  M.fire("PLAYER_TARGET_CHANGED")
end
-- What the coach panel shows as missing before a pull (the icons' titles).
local function missing(ns)
  local parts = {}
  for _, s in ipairs(ns.Panel.frame.missing) do if s.shown and rawget(s, "title") then parts[#parts + 1] = rawget(s, "title") end end
  return table.concat(parts, " | ")
end
-- The same without lines about later levels ("At level 25: ..."), which name things on purpose.
local function journeyNow(ns)
  local f, parts = ns.Journey.frame, {}
  if not f.shown then return "" end
  for _, r in ipairs(f.rows) do
    if r.shown and r.label.text ~= "" and not r.label.text:find("^At level ") then parts[#parts + 1] = r.label.text end
  end
  parts[#parts + 1] = f.hint.text
  return table.concat(parts, " | ")
end
-- Everything the journey panel is showing, as one string.
local function journey(ns)
  local f, parts = ns.Journey.frame, {}
  if not f.shown then return "(hidden)" end
  parts[#parts + 1] = f.barText.text
  for _, r in ipairs(f.rows) do if r.shown and r.label.text ~= "" then parts[#parts + 1] = r.label.text end end
  parts[#parts + 1] = f.hint.text
  return table.concat(parts, " | ")
end
local function errors() return ClassCoachDB.log and #ClassCoachDB.log or 0 end
-- The steps to the right of the ring, nearest first: "Corruption > Immolate in 8s".
local function nextText(f)
  local parts = {}
  for _, s in ipairs(f.upcoming) do
    if s.shown and rawget(s, "title") then parts[#parts + 1] = rawget(s, "title") .. (s.timer.text ~= "" and (" " .. s.timer.text) or "") end
  end
  return table.concat(parts, " > ")
end
-- The debuff icons above the ring: "Bane of Agony 20s, Corruption 8s".
local function dotIcons(f)
  local parts = {}
  for _, d in ipairs(f.dotIcons) do
    if d.shown then parts[#parts + 1] = rawget(d, "label") .. " " .. d.timer.text end
  end
  return table.concat(parts, ", ")
end
-- Every timer the coach shows for this enemy: on the icons left of the ring, above it, and in the line for the rest.
local function timers(f)
  local parts = {}
  for _, s in ipairs(f.done) do
    if s.shown and rawget(s, "title") then parts[#parts + 1] = rawget(s, "title") .. " " .. s.timer.text end
  end
  parts[#parts + 1] = dotIcons(f)
  parts[#parts + 1] = f.dots.text
  return table.concat(parts, " | ")
end
-- The key shown on a slot's badge ("" when it shows none).
local function keyOn(slot) return slot.key.shown and slot.key.text.text or "" end

-- What a bar holds from its first slot on, button by button: "CC Pull 8044 - item:1251" (trailing empty buttons left out).
local function barRow(first)
  local out = {}
  for i = 0, 11 do
    local a = M.P.actions[first + i]
    out[#out + 1] = a == nil and "-" or type(a) == "table" and (a.macro or (a.item and "item:" .. a.item) or "?") or tostring(a)
  end
  return (table.concat(out, " "):gsub("[ %-]+$", ""))
end

local SCENARIO = SCENARIO

---------------------------------------------------------------------------
if SCENARIO == "shaman" then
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
    talents = { 0, 3, 0 },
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
  M.percentReadable = true; M.P.mana = 240; M.advance(1); f = tick(ns)
  check("readable percent wins over the guess", ns.C.lastState.manaExact == true and ns.C.lastState.manaPct == 80, ns.C.lastState.manaPct)
  M.percentReadable = false; M.P.mana = 20; M.advance(1); f = tick(ns)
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
  check("/coach check says what the game says about hiding mana", table.concat(M.printed, " "):find("the game hides values: true; mana secrecy level 1", 1, true) ~= nil)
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
  check("...nor counted as an enemy of the fight", ns.C.tracker.fight and not ns.C.tracker.fight.onTarget[ns.Tracker.SELF] and ns.C.tracker.fight.targets == 0)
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
    talents = { 0, 21, 0 },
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
  M.P.totems = {}; M.P.mana = 400; M.percentReadable = true; M.fire("UNIT_POWER_UPDATE", "player"); M.advance(3); f = tick(ns)
  local plan = f.name.text .. " > " .. nextText(f)
  check("25: under half mana the pull plan drops no 5-minute totem", not plan:find("Strength of Earth"), plan)
  M.percentReadable = false; M.P.mana = 900; M.gcdUntil = nil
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
    talents = { 0, 31, 0 },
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
  local built = ns.Engine.smartSteps(ns.C.profile, s40, { macro = function() return true end })
  local before = (built.macrotext or ""):match("/castsequence %[nocombat%][^\n]*") or ""
  check("40 in a group: the smart key casts nothing on the enemy before combat", not onEnemy(before), tostring(built.macrotext))
  check("40 in a group: no auto attack before combat either", not (built.macrotext or ""):find("/startattack %[@target"), tostring(built.macrotext))
  check("40 in a group: in the fight the key is still Stormstrike", (built.macrotext or ""):find("/cast [combat] Stormstrike", 1, true) ~= nil, tostring(built.macrotext))
  M.P.buffs["Lightning Shield"] = true; M.P.totems = { true, true }; M.fire("UNIT_AURA", "player"); M.advance(1); tick(ns)
  built = ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, { macro = function() return true end })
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
  target(nil); M.advance(1); tick(ns)
  ClassCoachCharDB.specChoice = "auto"
  check("40: no errors", errors() == 0 and ns.C.lastError == nil, (ClassCoachDB.log and table.concat(ClassCoachDB.log, " || ") or "") .. tostring(ns.C.lastError))

elseif SCENARIO == "priest" then
  M.player({
    class = "PRIEST", className = "Priest", level = 14, mana = 400, maxMana = 400,
    spells = {
      [585] = { name = "Smite", cost = 20 }, [591] = { name = "Smite", cost = 30 },
      [589] = { name = "Shadow Word: Pain", cost = 25 }, [17] = { name = "Power Word: Shield", cost = 45 },
      [8092] = { name = "Mind Blast", cost = 50 }, [1243] = { name = "Power Word: Fortitude", cost = 60 },
      [588] = { name = "Inner Fire", cost = 20 }, [5019] = { name = "Shoot", cost = 0 },
      [2050] = { name = "Lesser Heal", cost = 30 },
    },
    book = { 585, 591, 589, 17, 8092, 1243, 588, 5019, 2050 },
    equipped = { [18] = 5240 },
    talents = { 2, 0, 0 },
  })
  local ns = load()
  check("priest profile chosen", ns.C.profile.spec == "Discipline", ns.C.profile.spec)
  local f = tick(ns)
  check("checklist: Fortitude", missing(ns):find("No Fortitude") ~= nil and f.missing[1].spell == "Power Word: Fortitude", missing(ns))
  M.P.buffs = { ["Power Word: Fortitude"] = true, ["Inner Fire"] = true, ["Well Fed"] = true }
  M.fire("UNIT_AURA", "player")
  target({ name = "Kobold", level = 13, hostile = true, guid = "Creature-2" })
  f = tick(ns)
  check("shield before the pull", f.name.text == "Power Word: Shield", f.name.text)
  -- after the shield (no fight yet) the plan follows the pull list, as the ring will: Mind Blast from range
  check("priest chain", nextText(f) == "Mind Blast > Shadow Word: Pain", nextText(f))
  cast(17); M.advance(1.5); f = tick(ns)
  check("opener Mind Blast", f.name.text == "Mind Blast", f.name.text)
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  f = tick(ns)
  check("then Shadow Word: Pain", f.name.text == "Shadow Word: Pain", f.name.text)
  cast(589); M.advance(1.5); f = tick(ns)
  check("then Mind Blast", f.name.text == "Mind Blast", f.name.text)
  cast(8092); M.P.cooldowns[8092] = M.now + 8; M.advance(1.5); f = tick(ns)
  check("then Smite (mana high)", f.name.text == "Smite", f.name.text .. " / " .. f.barText.text)
  cast(591); cast(591); M.advance(1.5); f = tick(ns)
  check("then wand", f.name.text == "Shoot", f.name.text)
  M.P.mana = 60; M.advance(3); f = tick(ns)
  check("low mana advice: wand", f.status.text:find("wand") ~= nil, f.status.text)
  -- While the wand fires, the game reports Shoot as on cooldown. It must not flip to melee.
  M.P.cooldowns[5019] = M.now + 60; M.P.repeating = 5019
  f = tick(ns)
  check("wanding: still the wand, not melee", f.name.text == "Shoot", f.name.text)
  check("wanding: says to leave it running", f.why.text:find("Leave it running") ~= nil, f.why.text)
  M.P.cooldowns[5019] = nil; M.P.repeating = nil
  M.advance(10)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  local tips = table.concat(ns.C.lastReport.tips, " | ")
  check("wand tip", tips:find("wand") ~= nil, tips)
  check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
  check("no tick error", ns.C.lastError == nil, ns.C.lastError)

---------------------------------------------------------------------------
elseif SCENARIO == "warlock" then
  M.player({
    class = "WARLOCK", className = "Warlock", level = 12, mana = 300, maxMana = 300,
    spells = {
      [686] = { name = "Shadow Bolt", cost = 25 }, [695] = { name = "Shadow Bolt", cost = 40 },
      [348] = { name = "Immolate", cost = 25 }, [172] = { name = "Corruption", cost = 35, text = "Corrupts the target, causing 40 Shadow damage over 12 sec." },
      [980] = { name = "Bane of Agony", cost = 25 }, [1454] = { name = "Life Tap", cost = 0 },
      [1120] = { name = "Drain Soul", cost = 55 }, [5782] = { name = "Fear", cost = 40 },
      [687] = { name = "Demon Skin", cost = 50 }, [688] = { name = "Summon Imp", cost = 60 },
      [697] = { name = "Summon Voidwalker", cost = 100 }, [5019] = { name = "Shoot", cost = 0 },
    },
    book = { 686, 695, 348, 172, 980, 1454, 1120, 5782, 687, 688, 697, 5019 },
    equipped = { [18] = 11287 },
    talents = { 3, 0, 0 },
  })
  local ns = load()
  check("warlock profile chosen", ns.C.profile.spec == "Affliction", ns.C.profile.spec)
  -- Icons: the picture the game shows wins over the spell id's own picture
  local agony = function() return ns.C.spells["Bane of Agony"].icon end
  check("icon: the spell id's own when nothing better is known", agony() == "Interface\\Icons\\spell_980", tostring(agony()))
  M.P.bookIcons = { [980] = 136139 }
  M.fire("SPELLS_CHANGED"); M.advance(1)
  check("icon: the spellbook's picture comes before the id's", agony() == 136139, tostring(agony()))
  M.P.barIcons = { [980] = 237514 }
  M.P.actions[7] = 980; M.P.bindings.ACTIONBUTTON7 = "7"
  M.fire("ACTIONBAR_SLOT_CHANGED", 7); M.advance(1)
  check("icon: the action bar button's picture comes first", agony() == 237514, tostring(agony()))
  M.P.actions[7] = nil; M.P.bindings.ACTIONBUTTON7 = nil; M.P.barIcons, M.P.bookIcons = nil, nil
  M.fire("SPELLS_CHANGED"); M.advance(1)
  check("icon: back to the id's own when both are gone", agony() == "Interface\\Icons\\spell_980", tostring(agony()))
  local f = tick(ns)
  check("checklist: no demon, fixed by the Voidwalker", missing(ns):find("No demon") ~= nil and f.missing[1].spell == "Summon Voidwalker", missing(ns) .. " / " .. tostring(f.missing[1].spell))
  M.P.pet = { family = "Voidwalker" }
  M.P.buffs = { ["Demon Skin"] = true, ["Well Fed"] = true }
  M.P.items[6265] = 2
  M.fire("UNIT_AURA", "player")
  f = tick(ns)
  check("checklist clear with pet", not missing(ns):find("demon"), missing(ns))
  M.P.health = 80; f = tick(ns)
  check("low health check, with the number on the icon", missing(ns):find("Health 40%%") ~= nil and f.missing[1].badgeText.text == "40", missing(ns))
  M.P.health = 200
  target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-5" })
  f = tick(ns)
  check("opener Bane of Agony", f.name.text == "Bane of Agony", f.name.text)
  check("opener is told for the Voidwalker", f.why.text:find("Send your Voidwalker in and cast Bane of Agony at once") ~= nil, f.why.text)
  check("warlock chain", nextText(f) == "Corruption > Immolate", nextText(f))
  check("durations read from the spell text", ns.C.spells["Corruption"].duration == 12 and ns.C.spells["Bane of Agony"].duration == 24,
    tostring(ns.C.spells["Corruption"].duration))

  -- The pull lands a moment before combat starts: it still counts.
  cast(980); M.advance(0.4)
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  f = tick(ns)
  check("pull spell counted in the fight", ns.C.tracker:castsOnTarget("g:Creature-5", "Bane of Agony") == 1)
  check("mana start includes the pull spell", ns.C.tracker.fight.manaStart == 300, ns.C.tracker.fight.manaStart)
  check("then Corruption", f.name.text == "Corruption", f.name.text)
  check("the step nearest the ring shows Bane ticking", f.done[1].shown and f.done[1].timer.text == "24s" and rawget(f.done[1], "title") == "Bane of Agony", f.done[1].timer.text)
  check("no line of words for timers any more", f.dots.text == "" and f.leftLabel.text == "already cast", f.dots.text)
  check("above the ring: Bane of Agony as a debuff icon with its time left", dotIcons(f) == "Bane of Agony 24s"
    and f.dotIcons[1].icon.texture ~= nil and rawget(f.dotIcons[1], "duration") == 24, dotIcons(f))
  cast(172); M.advance(2); f = tick(ns)
  check("then Immolate (mana high)", f.name.text == "Immolate", f.name.text)
  cast(348); M.advance(2); f = tick(ns)
  check("then wand", f.name.text == "Shoot", f.name.text)
  check("chain says when Corruption comes back", nextText(f) == "Corruption in 8s", nextText(f))
  check("two done slots, the latest nearest the ring", f.done[1].timer.text == "13s" and f.done[2].timer.text == "8s", f.done[1].timer.text .. "/" .. f.done[2].timer.text)
  check("every spell ticking on the enemy as an icon above the ring, in the order you cast them", dotIcons(f) == "Bane of Agony 20s, Corruption 8s, Immolate 13s"
    and f.dots.text == "", dotIcons(f) .. " / " .. f.dots.text)
  local x1, x3 = f.dotIcons[1].point[4], f.dotIcons[3].point[4]
  check("the icons sit centred above the ring", x1 == -x3 and x1 < 0 and f.dotIcons[2].point[4] == 0 and f.dotIcons[1].point[3] == "TOP",
    tostring(x1) .. "/" .. tostring(x3))
  local startBefore = rawget(f.dotIcons[2], "start")
  M.advance(0.2); f = tick(ns)
  check("the sweep is not restarted while the spell just ticks", rawget(f.dotIcons[2], "start") == startBefore)
  ClassCoachDB.showDots = false; f = tick(ns)
  check("the setting hides them", dotIcons(f) == "", dotIcons(f))
  ClassCoachDB.showDots = nil; f = tick(ns)
  -- How many steps show on each side is a setting (0 to 4)
  check("by default two before, two after", f.done[2].shown and not f.done[3].shown and not f.upcoming[3].shown)
  ClassCoachDB.stepsBefore, ClassCoachDB.stepsAfter = 4, 4
  f = tick(ns)
  check("four before: all three casts on this enemy show, the latest nearest", f.done[1].shown and f.done[2].shown and f.done[3].shown and not f.done[4].shown
    and f.done[1].timer.text == "13s" and f.done[2].timer.text == "8s" and f.done[3].timer.text == "19s" and f.dots.text == "",
    tostring(f.done[2].timer.text) .. "/" .. tostring(f.done[3].timer.text) .. "/" .. f.dots.text)
  check("steps further from the ring are smaller and sit higher", rawget(f.done[1], "width") == 34 and rawget(f.done[4], "width") == 22
    and f.done[1].point[5] == 0 and f.done[4].point[5] == 45 and f.upcoming[4].point[4] == 218, tostring(f.done[4].point[5]))
  check("the captions sit outside the outermost step, never over the ring", f.leftLabel.point[4] < -(170 + 13) and f.chainLabel.point[4] > 74 + 17,
    tostring(f.leftLabel.point[4]) .. "/" .. tostring(f.chainLabel.point[4]))
  ClassCoachDB.stepsBefore, ClassCoachDB.stepsAfter = 0, 1
  f = tick(ns)
  check("none before", not f.done[1].shown and not f.done[2].shown and not f.done[3].shown and not f.done[4].shown)
  check("one after: the list under the icon names one step at most", not f.upcoming[2].shown and not nextText(f):find(">", 1, true), nextText(f))
  ClassCoachDB.stepsAfter = 0
  f = tick(ns)
  check("none after: only the current step", not f.upcoming[1].shown and f.name.text == "Shoot" and nextText(f) == "", nextText(f))
  ClassCoachDB.stepsBefore, ClassCoachDB.stepsAfter = "lots", -3
  f = tick(ns)
  local sane = { ns.Panel.steps(ClassCoachDB) }
  check("a damaged setting falls back to a sane count", sane[1] == 2 and sane[2] == 0 and f.done[2].shown and not f.upcoming[1].shown, sane[1] .. "/" .. sane[2])
  ClassCoachDB.stepsBefore, ClassCoachDB.stepsAfter = 2, 2
  f = tick(ns)
  M.advance(8.5); f = tick(ns)
  check("Corruption ran out: cast it again", f.name.text == "Corruption", f.name.text)
  cast(172); M.advance(1.5)

  -- A second enemy joins: its own timers, and the first one keeps ticking.
  target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-6" })
  f = tick(ns)
  check("new enemy needs its own Bane", f.name.text == "Bane of Agony", f.name.text)
  check("other enemy still ticking", f.dots.text == "1 other enemy still ticking", f.dots.text)
  check("no done slots on a fresh enemy", not f.done[1].shown and not f.done[2].shown)
  target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-5" })
  f = tick(ns)
  check("back on the first: its timers are remembered", f.name.text == "Shoot" and timers(f):find("Corruption") ~= nil, f.name.text .. " / " .. timers(f))
  -- Immolate started on this enemy, then you pick the other one before it lands: it is this enemy's
  M.fire("UNIT_SPELLCAST_START", "player", "cast-1", 348)
  M.advance(1)
  target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-6" })
  cast(348); M.advance(1); f = tick(ns)
  check("a cast lands on the enemy it was started on: the new target still needs Immolate",
    ns.C.tracker:debuffLeft("g:Creature-6", "Immolate", M.now) == 0 and ns.C.tracker:debuffLeft("g:Creature-5", "Immolate", M.now) > 0,
    tostring(ns.C.tracker:debuffLeft("g:Creature-6", "Immolate", M.now)))
  target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-5" })
  M.advance(0.5); f = tick(ns)
  -- a resist on the enemy you just switched to never undoes a spell that landed on the other one
  cast(172); M.advance(0.2)
  target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-6" })
  M.fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32); M.advance(0.1)
  check("a resist on the other enemy leaves this one's Corruption alone", ns.C.tracker:debuffLeft("g:Creature-5", "Corruption", M.now) > 10,
    tostring(ns.C.tracker:debuffLeft("g:Creature-5", "Corruption", M.now)))
  target({ name = "Gnoll", level = 11, hostile = true, guid = "Creature-5" })
  M.advance(0.5); f = tick(ns)

  M.P.mana = 50; M.advance(3); f = tick(ns)
  check("low mana: Life Tap", f.name.text == "Life Tap", f.name.text)
  check("low mana advice", f.status.text:find("Life Tap") ~= nil, f.status.text)
  M.advance(10)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  local tips = table.concat(ns.C.lastReport.tips, " | ")
  check("no tip for casting together with the Voidwalker: that is how the pull key works now", not tips:find("Voidwalker", 1, true), tips)
  check("dots forgotten after the fight", #ns.C.tracker:dotsOn("g:Creature-5", M.now) == 0)
  check("kill time learned", ClassCoachCharDB.kill and ClassCoachCharDB.kill.n == 1 and ClassCoachCharDB.kill.avg > 10, ClassCoachCharDB.kill and ClassCoachCharDB.kill.avg)
  check("kill time: the middle of your last few single-enemy kills", ClassCoachCharDB.kill.v == 2 and #ClassCoachCharDB.kill.recent == 1
    and ClassCoachCharDB.kill.recent[1] == ClassCoachCharDB.kill.avg)

  -- Enemy nearly dead (by your usual kill time): no new damage over time.
  ClassCoachCharDB.kill = { avg = 8, n = 5 }
  M.P.mana = 300; target({ name = "Wolf", level = 11, hostile = true, guid = "Creature-7" })
  M.advance(1); f = tick(ns)
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  f = tick(ns)
  check("short fights: Bane of Agony is skipped", f.name.text == "Corruption", f.name.text)
  cast(172); M.advance(6); f = tick(ns)
  check("late in the fight: no Immolate, just wand", f.name.text == "Shoot", f.name.text)
  check("and it says why", f.status.text:find("nearly dead") ~= nil, f.status.text)
  check("the step after the wand: what comes back once this enemy outlasts your usual kill", nextText(f) == "Bane of Agony in 2s", nextText(f))
  M.advance(2.5); f = tick(ns)
  check("it outlasted your usual kill: a tougher one, damage over time again", f.name.text == "Bane of Agony" and not f.status.text:find("nearly dead"), f.name.text .. " / " .. f.status.text)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  ClassCoachCharDB.kill = nil

  -- Enemy ids hidden: every target change is a new enemy, timers never leak across.
  M.secretGuid = true
  target({ name = "Boar", level = 11, hostile = true, guid = "Creature-8" })
  M.advance(1); f = tick(ns)
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  cast(980); cast(172); M.advance(1.5); f = tick(ns)
  check("hidden ids: timers on the current enemy work", timers(f):find("Bane of Agony %d+s") ~= nil, timers(f))
  target({ name = "Boar", level = 11, hostile = true, guid = "Creature-9" })
  f = tick(ns)
  check("hidden ids: the next enemy starts clean", f.name.text == "Bane of Agony", f.name.text)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  M.secretGuid = false
  target(nil)

  -- The Imp: no waiting, and a nudge towards the Voidwalker when solo.
  M.P.pet = { family = "Imp" }; M.advance(1); f = tick(ns)
  check("Imp out: nudge to the Voidwalker", missing(ns):find("Imp is out") ~= nil, missing(ns))
  target({ name = "Boar", level = 11, hostile = true, guid = "Creature-10" })
  f = tick(ns)
  check("Imp pull text", f.why.text:find("Imp out: cast Bane of Agony right away") ~= nil, f.why.text)
  target(nil)
  -- Family hidden: the last summon you cast is remembered.
  M.P.pet = {}; cast(697); M.advance(1); f = tick(ns)
  check("demon known from the summon cast", ns.C.lastState.demon == "Voidwalker", tostring(ns.C.lastState.demon))

  -- A fight without the demon
  M.P.pet = nil; M.P.mana = 300; M.advance(1); f = tick(ns)
  target({ name = "Boar", level = 11, hostile = true, guid = "Creature-11" })
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  cast(980); M.advance(10)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  tips = table.concat(ns.C.lastReport.tips, " | ")
  check("no-demon tip", tips:find("demon") ~= nil, tips)
  target(nil)

  -- Macros
  M.P.pet = { family = "Voidwalker" }; M.advance(1); tick(ns)
  SlashCmdList.CLASSCOACH("macros")
  local pull = M.macros[GetMacroIndexByName("CC Pull")]
  check("pull macro made", pull ~= nil and pull.perChar == true)
  check("pull macro: demon in and one fixed spell on the same press", pull and pull.body ==
    "#showtooltip\n/petattack [harm,nodead]\n/cast Bane of Agony",
    pull and pull.body)
  check("wand macro made; the retired demon and opener macros are not", GetMacroIndexByName("CC Wand") > 0
    and GetMacroIndexByName("CC Demon") == 0 and GetMacroIndexByName("CC Open") == 0)
  check("macros fit the game's limit", #pull.body <= 255)
  -- A client that hands macro text back changed must not make us rewrite it forever.
  local realBody, edits = GetMacroBody, 0
  local realEdit = EditMacro
  GetMacroBody = function(i) return (realBody(i) or "") .. "\n" end
  EditMacro = function(...) edits = edits + 1; return realEdit(...) end
  for _ = 1, 3 do M.fire("SPELLS_CHANGED"); M.advance(1); tick(ns) end
  check("unchanged macros are not rewritten", edits == 0, edits)
  GetMacroBody, EditMacro = realBody, realEdit
  -- Short kills change the plan, but not CC Pull: one key must cast the same spell every fight.
  ClassCoachCharDB.kill = { avg = 7, n = 5 }
  target({ name = "Boar", level = 11, hostile = true, guid = "Creature-12" })
  M.advance(1); tick(ns)
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  cast(172); M.advance(6)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  pull = M.macros[GetMacroIndexByName("CC Pull")]
  check("the pull macro does not follow the plan", pull.body == "#showtooltip\n/petattack [harm,nodead]\n/cast Bane of Agony", pull.body)
  ClassCoachCharDB.kill = nil; target(nil)
  -- No wand: no filler rides along, the pull stays one spell.
  M.P.equipped = {}; M.fire("PLAYER_EQUIPMENT_CHANGED"); M.advance(1); tick(ns); M.advance(1)
  SlashCmdList.CLASSCOACH("macros")
  pull = M.macros[GetMacroIndexByName("CC Pull")]
  check("no wand: still the one pull spell, no sequence", pull.body == "#showtooltip\n/petattack [harm,nodead]\n/cast Bane of Agony", pull.body)

  -- A resisted spell: the game only says "something was resisted on your target".
  M.P.equipped = { [18] = 11287 }; M.fire("PLAYER_EQUIPMENT_CHANGED"); M.advance(1); tick(ns)
  M.P.mana = 300
  target({ name = "Murloc", level = 12, hostile = true, guid = "Creature-40" })
  M.advance(1); tick(ns)
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  cast(980); M.fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32)
  M.advance(0.1); f = tick(ns)
  check("resisted: the coach asks for the same spell again", f.name.text == "Bane of Agony", f.name.text)
  check("and says why", f.why.text == "Bane of Agony was resisted. Cast it again.", f.why.text)
  check("the icon nearest the ring shows the miss", f.done[1].timer.text == "miss", tostring(f.done[1].timer.text))
  check("a resisted cast does not count as on the enemy", ns.C.tracker:castsOnTarget("g:Creature-40", "Bane of Agony") == 0
    and not timers(f):find("Bane of Agony %d+s"), timers(f))
  cast(980); M.advance(1.5); f = tick(ns)
  check("it landed the second time", f.name.text == "Corruption" and timers(f):find("Bane of Agony %d+s") ~= nil, f.name.text .. " / " .. timers(f))
  cast(172); M.advance(1.2)
  M.fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32); f = tick(ns)
  check("a resist long after your cast is someone else's", f.name.text ~= "Corruption" and timers(f):find("Corruption %d+s") ~= nil, f.name.text .. " / " .. timers(f))
  -- a resisted refresh keeps the old one running
  M.advance(1); local left = ns.C.tracker:debuffLeft("g:Creature-40", "Corruption", M.now)
  cast(172); M.fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32)
  check("a resisted recast leaves the running one alone", math.abs(ns.C.tracker:debuffLeft("g:Creature-40", "Corruption", M.now) - left) < 0.01)
  -- immune
  cast(348); M.fire("UNIT_COMBAT", "target", "IMMUNE", "", 0, 4)
  M.advance(0.2); f = tick(ns)
  check("immune: not suggested again on this enemy", f.name.text ~= "Immolate" and not nextText(f):find("Immolate"), f.name.text .. " / " .. nextText(f))
  check("immune: explained", f.status.text:find("immune to Immolate") ~= nil, f.status.text)
  check("immune: marked on the icon nearest the ring", f.done[1].timer.text == "immune", tostring(f.done[1].timer.text))
  M.advance(12)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  check("the report counts resists", ns.C.lastReport.headline:find("3 resisted") ~= nil, ns.C.lastReport.headline)
  check("and puts them in perspective", table.concat(ns.C.lastReport.tips, " | "):find("3 of your 5 casts were resisted") ~= nil, table.concat(ns.C.lastReport.tips, " | "))
  target(nil); M.advance(1); tick(ns)

  -- The smart key: one key walks the plan as the game's own /castsequence.
  check("no secure button until you ask for the smart key", ns.Smart.button == nil)
  SlashCmdList.CLASSCOACH("errors")
  SlashCmdList.CLASSCOACH("smart")
  local b = ns.Smart.button
  local text = b and b:GetAttribute("cc-text") or ""
  check("smart key: made and loaded with one cast sequence", b ~= nil and text:find("\n/castsequence reset=target/combat Bane of Agony, Corruption, Immolate, Shoot, ", 1, true) ~= nil, text)
  check("smart key: it fits one macro, and every press also sends the demon in", #text <= 255 and text:find("^/petattack %[pet,@target,harm,nodead%]\n") ~= nil, text)
  local steps = table.concat(ns.Smart.describe(), ", ")
  check("the key holds a whole fight: each damage over time again as it runs out, the wand between", steps:find("^1 Bane of Agony, 2 Corruption, 3 Immolate, 4 Shoot, 5 Corruption, 6 Shoot") ~= nil
    and steps:find("(then it starts over)", 1, true) ~= nil, steps)
  check("Life Tap is never on the key", not steps:find("Life Tap"), steps)
  check("the wand is written Shoot when the game would not follow !Shoot in a sequence", text:find(", Shoot,", 1, true) ~= nil and not text:find("!Shoot", 1, true), text)
  M.bangSpells = true; ns.C.syncSmart()
  check("... and !Shoot (never switches a firing wand off) when it would", b:GetAttribute("cc-text"):find(", !Shoot,", 1, true) ~= nil, b:GetAttribute("cc-text"))
  M.bangSpells = nil; ns.C.syncSmart()
  M.P.mana = 300; M.advance(2.5); tick(ns); M.advance(2.5); tick(ns)
  check("a plan that only flickers is never loaded", (function()
    local before = ns.C.planSeen
    ns.C.planNext = "flicker"; M.advance(2.1); tick(ns)
    return ns.C.planSeen == before
  end)())
  target({ name = "Crab", level = 12, hostile = true, guid = "Creature-41" })
  M.advance(1); tick(ns)
  local kind, what = M.press(b)
  check("first press: the sequence's first spell, and the demon goes in with it", what == "Bane of Agony" and M.ranText:find("/petattack", 1, true) ~= nil, tostring(what))
  kind, what = M.press(b)
  check("a cast that did not go off (out of range): the next press is the same spell, nothing skipped", what == "Bane of Agony", tostring(what))
  cast(980); M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  kind, what = M.press(b)
  check("once it went off: Corruption", what == "Corruption", tostring(what))
  cast(172); kind, what = M.press(b)
  check("then Immolate", what == "Immolate", tostring(what))
  cast(348); kind, what = M.press(b)
  check("then the wand", what == "Shoot", tostring(what))
  cast(5019); kind, what = M.press(b)
  check("after the wand: the spell that runs out first, Corruption", what == "Corruption", tostring(what))
  M.channeling = true; kind = M.press(b); M.channeling = false
  check("never cuts off a channel", kind == nil)
  kind = M.press(b, "RightButton")
  check("other mouse buttons on the key do nothing", kind == nil)
  local ok = pcall(b.SetAttribute, b, "cc-text", "/cast Fear")
  check("the addon cannot touch the key during a fight", ok == false and ns.C.syncSmart() == false)
  target({ name = "Crab", level = 12, hostile = true, guid = "Creature-42" })
  kind, what = M.press(b)
  check("a new target: the game starts the sequence over by itself", what == "Bane of Agony", tostring(what))
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  check("fight over: back at the start too", ns.Smart.status().step == 1, tostring(ns.Smart.status().step))

  -- The coach follows the smart key: the ring shows what the key's next press casts, always.
  local killKept = ClassCoachCharDB.kill
  ClassCoachCharDB.kill = nil
  M.P.bindings["CLICK ClassCoachSmartButton:LeftButton"] = "1"
  local function keyNext() return ns.Smart.status().nextLabel end
  target({ name = "Crab", level = 12, hostile = true, guid = "Creature-43" })
  M.advance(2.1); f = tick(ns)
  check("follow: before the pull the ring is the key's first step, on the key", f.name.text == keyNext() and f.name.text == "Bane of Agony" and f.key.text == "1", f.name.text .. "/" .. tostring(f.key.text))
  check("follow: what comes next is the key's own order", nextText(f) == "Corruption > Immolate", nextText(f))
  M.press(b); M.advance(1.5); f = tick(ns)   -- out of range: nothing went off
  check("follow: out of range, the ring and the key both stay on Bane of Agony", f.name.text == "Bane of Agony" and keyNext() == "Bane of Agony" and f.key.text == "1", f.name.text)
  M.press(b); cast(980); M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); M.advance(1.5); f = tick(ns)
  check("follow: Corruption, as on the key", f.name.text == "Corruption" and keyNext() == "Corruption" and f.key.text == "1", f.name.text)
  M.press(b); cast(172); M.advance(1.5); f = tick(ns)
  check("follow: Immolate, as on the key", f.name.text == "Immolate" and keyNext() == "Immolate" and f.key.text == "1", f.name.text)
  M.press(b); cast(348); M.advance(2); f = tick(ns)
  check("follow: the wand, as on the key", f.name.text == "Shoot" and keyNext() == "Shoot" and f.key.text == "1", f.name.text)
  M.press(b); cast(5019); M.advance(1); f = tick(ns)
  check("follow: wand firing; next is the key's next, Corruption, with when", f.name.text == "Shoot" and keyNext() == "Corruption"
    and nextText(f):find("^Corruption in %d+s > Shoot") ~= nil, f.name.text .. " / " .. nextText(f))
  for _ = 1, 40 do M.advance(0.5); f = tick(ns); if f.name.text ~= "Shoot" then break end end
  check("follow: Corruption ran out: the ring and the key both say Corruption", f.name.text == "Corruption" and keyNext() == "Corruption" and f.key.text == "1", f.name.text .. "/" .. tostring(keyNext()))
  M.press(b); cast(172); M.advance(1.5); f = tick(ns)
  check("follow: then the wand again", f.name.text == "Shoot" and keyNext() == "Shoot", f.name.text .. "/" .. tostring(keyNext()))
  -- the wand step skipped: Immolate runs out while the key is still on the wand step before it
  for _ = 1, 40 do M.advance(0.5); f = tick(ns); if f.name.text ~= "Shoot" or f.why.text:find("then Immolate") then break end end
  check("follow: the key's wand step comes first, then the spell after it", f.name.text == "Shoot" and keyNext() == "Shoot" and f.key.text == "1"
    and f.why.text:find("then Immolate") ~= nil and nextText(f):find("^Immolate") ~= nil, f.name.text .. " / " .. f.why.text .. " / " .. nextText(f))
  M.press(b); cast(5019); M.advance(0.2); f = tick(ns)
  check("follow: then Immolate on the key", f.name.text == "Immolate" and keyNext() == "Immolate" and f.key.text == "1", f.name.text)
  -- a resist: the cast went off, so the sequence moved on; the coach asks for it again with its own key
  M.P.mana = 300
  M.press(b); cast(348); M.fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32); M.advance(0.1); f = tick(ns)
  check("follow: resisted: the coach asks for it again, and not with the smart key", f.name.text == "Immolate" and f.key.text ~= "1"
    and f.why.text:find("resisted") ~= nil, f.name.text .. "/" .. tostring(f.key.text) .. " " .. f.why.text)
  -- low mana: Life Tap is not on the key, so the coach asks for it with its own key
  M.P.mana = 40; M.advance(0.5); f = tick(ns)
  check("follow: low mana, the coach takes over with Life Tap and not the smart key", f.name.text == "Life Tap" and f.key.text ~= "1", f.name.text .. "/" .. tostring(f.key.text))
  M.P.mana = 300
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  ClassCoachCharDB.kill = killKept
  -- pulled with the wand anyway: the time on the enemy starts with your first real spell
  local killBefore = ClassCoachCharDB.kill
  ClassCoachCharDB.kill = { n = 5, avg = 12 }   -- your enemies usually die in 12 seconds
  M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
  for _ = 1, 6 do cast(5019); M.advance(1.5) end
  f = tick(ns)
  check("nine seconds of wand on a 12-second enemy: the coach still wants your damage over time", f.name.text == "Bane of Agony", f.name.text)
  ClassCoachCharDB.kill = killBefore
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  target(nil)
  SlashCmdList.CLASSCOACH("check")
  check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
  check("no tick error", ns.C.lastError == nil, ns.C.lastError)

  -- Forever's guides: from level 20 the Succubus or Incubus is the leveling demon
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.P.target = nil; M.fire("PLAYER_TARGET_CHANGED")
  M.P.pet = nil
  M.P.spells[712] = { name = "Summon Succubus", cost = 100 }; M.P.book[#M.P.book + 1] = 712
  M.P.knownIds = M.P.knownIds or {}; M.P.knownIds[712] = true
  M.P.level = 20; M.fire("PLAYER_LEVEL_UP", 20); M.fire("SPELLS_CHANGED"); M.advance(3)
  local f20 = tick(ns)
  local shown
  for _, slot in ipairs(f20.missing) do if rawget(slot, "spell") == "Summon Succubus" then shown = true end end
  check("level 20: no demon is fixed by the Succubus", missing(ns):find("No demon") ~= nil and shown == true, missing(ns))

elseif SCENARIO == "trace" then
  -- The debug trace, the way QuestieTrace works: ask first, record on this computer, export when you choose.
  local function player()
    M.player({
      class = "WARLOCK", className = "Warlock", level = 13, mana = 300, maxMana = 300,
      spells = { [348] = { name = "Immolate", cost = 25 }, [172] = { name = "Corruption", cost = 35 },
        [980] = { name = "Bane of Agony", cost = 25 }, [697] = { name = "Summon Voidwalker", cost = 100 }, [5019] = { name = "Shoot", cost = 0 } },
      book = { 348, 172, 980, 697, 5019 }, equipped = { [18] = 11287 }, talents = { 3, 0, 0 },
    })
  end
  player()
  local ns = load()
  M.P.pet = { family = "Voidwalker" }
  local function click(b) b.scripts.OnClick(b) end
  local function sessions() return ClassCoachTrace and ClassCoachTrace.sessions or {} end
  local function all() return ns.Trace.text(true) end
  check("before you answer, nothing is recorded", #sessions() == 0 and not ns.Trace.recording())
  M.advance(5); tick(ns)
  local prompt = ns.Trace.promptFrame
  check("it asks once, with its own pop-up (not the game's shared one)", prompt ~= nil and prompt.shown and prompt.name == "ClassCoachTraceConsent")
  M.printed = {}
  click(prompt.no)
  check("No: nothing is recorded, and it says how to change your mind", ClassCoachTrace.settings.consent == false and #sessions() == 0
    and table.concat(M.printed, " "):find("/coach trace consent", 1, true) ~= nil)
  target({ name = "Defias Looter", level = 12, hostile = true, guid = "Creature-1" })
  M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); cast(980); M.advance(2); tick(ns)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1)
  check("...also not during a fight", #sessions() == 0)
  SlashCmdList.CLASSCOACH("trace consent")
  check("/coach trace consent asks again", prompt.shown)
  click(prompt.yes)
  check("Yes: a session starts, kept in ClassCoach's own saved file", ClassCoachTrace.settings.consent == true and ns.Trace.recording() and #sessions() == 1)
  -- a fight is recorded: target, fight, casts, what the coach showed
  target({ name = "Defias Pillager", level = 14, hostile = true, guid = "Creature-2" })
  M.advance(1); tick(ns)
  M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
  M.fire("UNIT_SPELLCAST_START", "player", "c1", 348); M.advance(2); cast(348); M.advance(1); tick(ns)
  cast(172); M.advance(1.5); tick(ns)
  M.fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32); M.advance(0.5); tick(ns)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); tick(ns)
  local text = all()
  check("the trace holds the target, the fight, the casts, the resist and what the ring showed",
    text:find("target  Defias Pillager (14)", 1, true) ~= nil and text:find("fight   started on Defias Pillager", 1, true) ~= nil
    and text:find("cast    Immolate on Defias Pillager", 1, true) ~= nil and text:find("miss    resist", 1, true) ~= nil and text:find("ring    ", 1, true) ~= nil, "\n" .. text)
  -- privacy: never a player's name, never your own
  target({ name = "Bobbytheplayer", level = 14, hostile = true, guid = "Player-1234-0ABC", player = true })
  M.advance(0.5); tick(ns)
  ns.Trace.add("test", "Marida and Player-1234-0ABCDEF")
  text = all()
  check("privacy: another player is 'a player', never by name; your own name and player ids are never written",
    text:find("target  a player", 1, true) ~= nil and not text:find("Bobbytheplayer", 1, true) and not text:find("Marida", 1, true)
    and not text:find("Player-1234", 1, true) and text:find("<you> and player", 1, true) ~= nil, text:sub(-300))
  -- the coach does not write a line for every refresh: only when what it shows changes
  local before = #sessions()[#sessions()].events
  for _ = 1, 20 do M.advance(0.1); tick(ns) end
  check("a coach showing the same thing adds no lines", #sessions()[#sessions()].events == before, #sessions()[#sessions()].events - before)
  -- export: a window to copy from, and a button that saves it to disk (it reloads the interface)
  SlashCmdList.CLASSCOACH("trace export")
  local ex = ns.Trace.exportFrame
  check("/coach trace export shows it, ready to copy", ex.shown and ex.box.text:find("== ClassCoach trace", 1, true) ~= nil and ex.box.text:find("cast", 1, true) ~= nil)
  click(ex.save)
  check("Save to disk reloads the interface: the game then writes the saved file", M.reloaded == 1, tostring(M.reloaded))
  -- limits: ten sessions, three thousand lines each
  for _ = 1, 12 do ns.Trace.stop(); ns.Trace.start({ version = "x", who = "y" }) end
  check("at most ten sessions are kept, the oldest go first", #sessions() == 10, #sessions())
  for i = 1, 3100 do ns.Trace.add("test", "line %d", i) end
  local last = sessions()[#sessions()]
  check("at most 3000 lines a session, the oldest go first", #last.events == 3000 and last.dropped > 0 and last.events[3000]:find("line 3100", 1, true) ~= nil)
  M.printed = {}
  SlashCmdList.CLASSCOACH("trace")
  check("/coach trace says what it is doing", table.concat(M.printed, " "):find("recording; 10 sessions", 1, true) ~= nil, table.concat(M.printed, " "))
  SlashCmdList.CLASSCOACH("trace clear")
  check("/coach trace clear forgets the kept sessions and goes on recording", #sessions() == 1 and ns.Trace.recording())
  -- the next login: already allowed, so it records again by itself and says so
  ns.Trace.stop()
  player()
  ns = load()
  M.printed = {}
  M.advance(5); tick(ns)
  check("next login: it records again by itself, and says so", ns.Trace.recording() and table.concat(M.printed, " "):find("debug trace is being recorded", 1, true) ~= nil,
    table.concat(M.printed, " "))
  M.printed = {}
  M.advance(6); tick(ns)
  check("ten seconds in, what /coach check says goes into the trace, quietly", all():find("check   client build", 1, true) ~= nil
    and all():find("check   fonts:", 1, true) ~= nil and not table.concat(M.printed, " "):find("client build", 1, true), all():sub(-400))
  SlashCmdList.CLASSCOACH("check")
  local now = ns.Trace.text()
  check("/coach check also lands in the trace", select(2, now:gsub("check   client build", "")) == 2, select(2, now:gsub("check   client build", "")))
  check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
  check("hands off the game's frames", #M.violations == 0, table.concat(M.violations, "; "))

elseif SCENARIO == "wand" then
  -- Regression (seen in game, 0.14.5): while the wand fires, the global cooldown runs.
  -- Forever then reports every spell's cooldown as active with its times hidden, and the
  -- coach read that as "not ready": the step after the wand disappeared.
  for _, noGcd in ipairs({ false, true }) do
  M.noGcdSpell = noGcd
  for _, kill in ipairs({ "none", 8, 12, 16, 25 }) do
    for _, keyed in ipairs({ false, true }) do
      M.player({
        class = "WARLOCK", className = "Warlock", level = 13, mana = 300, maxMana = 300,
        spells = {
          [686] = { name = "Shadow Bolt", cost = 25 }, [348] = { name = "Immolate", cost = 25 },
          [172] = { name = "Corruption", cost = 35, text = "Corrupts the target, causing 40 Shadow damage over 12 sec." },
          [980] = { name = "Bane of Agony", cost = 25 }, [1454] = { name = "Life Tap", cost = 0 },
          [687] = { name = "Demon Skin", cost = 50 }, [697] = { name = "Summon Voidwalker", cost = 100 }, [5019] = { name = "Shoot", cost = 0 },
        },
        book = { 686, 348, 172, 980, 1454, 687, 697, 5019 }, equipped = { [18] = 11287 }, talents = { 3, 0, 0 },
      })
      local ns = load()
      M.P.pet = { family = "Voidwalker" }; M.P.buffs = { ["Demon Skin"] = true }
      M.P.actions[2] = 5019; M.P.bindings.ACTIONBUTTON2 = "2"; M.fire("ACTIONBAR_SLOT_CHANGED", 2)
      ClassCoachCharDB.kill = kill ~= "none" and { avg = kill, n = 5 } or nil
      M.advance(3); tick(ns); M.advance(3); tick(ns)
      if keyed then
        SlashCmdList.CLASSCOACH("smart")
        M.P.bindings["CLICK ClassCoachSmartButton:LeftButton"] = "1"
        M.advance(2.5); tick(ns)
      end
      target({ name = "Defias", level = 12, hostile = true, guid = "Creature-9" .. tostring(kill) .. tostring(keyed) })
      M.advance(2.1); local f = tick(ns)
      local b = ns.Smart.button
      local function go(id) if keyed then M.press(b) end cast(id) end
      go(980); M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); M.advance(3)
      go(172); M.advance(1.5)
      go(348); M.advance(4.5)
      go(5019); M.advance(1)
      M.gcdUntil = M.now + 1   -- a wand shot just went off: the global cooldown runs
      f = tick(ns)
      local tag = ("kill time %s, smart key %s%s"):format(tostring(kill), keyed and "bound" or "unused", noGcd and ", no global-cooldown spell on this client" or "")
      check(tag .. ": wand firing during the global cooldown, the next step still shows", f.name.text == "Shoot" and nextText(f):find("^Corruption in %d+s") ~= nil,
        f.name.text .. " / " .. nextText(f))
      M.gcdUntil = nil
      M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1)
    end
  end
  end
  M.noGcdSpell = nil

  -- Regression (seen in game, 0.15.0): Shoot only in a macro on your bar ("CC Wand", or
  -- one you wrote) still got "Shoot is not on your action bars".
  M.player({
    class = "WARLOCK", className = "Warlock", level = 13, mana = 300, maxMana = 300,
    spells = { [348] = { name = "Immolate", cost = 25 }, [172] = { name = "Corruption", cost = 35 },
      [980] = { name = "Bane of Agony", cost = 25 }, [697] = { name = "Summon Voidwalker", cost = 100 }, [5019] = { name = "Shoot", cost = 0 } },
    book = { 348, 172, 980, 697, 5019 }, equipped = { [18] = 11287 }, talents = { 3, 0, 0 },
  })
  local ns2 = load()
  ClassCoachDB.autoMacros = false
  M.P.pet = { family = "Voidwalker" }
  M.macros[#M.macros + 1] = { name = "My Wand", body = "#showtooltip\n/cast !Shoot" }
  M.P.actions[2] = { macro = "My Wand" }; M.P.bindings.ACTIONBUTTON2 = "2"
  M.fire("SPELLS_CHANGED"); M.advance(3); tick(ns2)
  target({ name = "Defias", level = 12, hostile = true, guid = "Creature-77" })
  M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
  cast(980); M.advance(1.5); cast(172); M.advance(1.5); cast(348); M.advance(2); cast(5019); M.advance(1)
  local f2 = tick(ns2)
  check("Shoot in a macro on your bar: its key, and no 'not on your action bars'", f2.name.text == "Shoot" and f2.key.text == "2"
    and not f2.status.text:find("not on your action bars", 1, true), f2.name.text .. " / " .. tostring(f2.key.text) .. " / " .. f2.status.text)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED")

---------------------------------------------------------------------------
-- Every level 1-60: only suggest what the character has at that level.
elseif SCENARIO == "sweep" then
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
  local WANT = SWEEP_CLASS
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
    for _, variant in ipairs({ "with its macros", "without any macro" }) do
      local has = { macro = function(name) return variant == "with its macros" and made[name] == true end,
        shoot = variant == "with its macros" and "!Shoot" or nil }
      local built, gate = ns.Engine.smartSteps(profile, s, has)
      local steps = built.entries
      local tag = ("%s L%d smart key %s wand=%s pet=%s"):format(WANT, level, variant, tostring(opts.wand), tostring(opts.pet))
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
      if gate then check(tag .. ": the gate's macro exists", made[gate.macro] == true, tostring(gate.macro)) end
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
    local made = {}
    for _, m in ipairs(ns.Engine.macros(profile, s)) do made[m.name] = not m.keepOnly end
    local built = ns.Engine.smartSteps(profile, s, { macro = function(name) return made[name] == true end, shoot = "!Shoot" })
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
  if SWEEP_PRINT then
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

---------------------------------------------------------------------------
-- Robustness: whatever the game does, the addon must never raise an error
-- into it, never loop, and never do protected things in combat.
elseif SCENARIO == "robust" then
  KEEP_LIMITS = true
  local before = {}
  for k in pairs(_G) do before[k] = true end
  M.player({
    class = "WARLOCK", className = "Warlock", level = 12, mana = 300, maxMana = 300,
    spells = {
      [686] = { name = "Shadow Bolt", cost = 25 }, [348] = { name = "Immolate", cost = 25 },
      [172] = { name = "Corruption", cost = 35 }, [980] = { name = "Bane of Agony", cost = 25 },
      [1454] = { name = "Life Tap", cost = 0 }, [687] = { name = "Demon Skin", cost = 50 },
      [688] = { name = "Summon Imp", cost = 60 }, [5019] = { name = "Shoot", cost = 0 },
    },
    book = { 686, 348, 172, 980, 1454, 687, 688, 5019 },
    equipped = { [18] = 11287 }, pet = { family = "Imp" }, talents = { 3, 0, 0 },
    actions = { [1] = 686 }, bindings = { ACTIONBUTTON1 = "1" },
  })
  -- a broken profile file must not stop anything
  local nsProbe = {}
  local ns = load("tests/broken_profile.lua")
  check("a broken profile is skipped and noted, not an error", #ns.Profiles.problems >= 3, #ns.Profiles.problems)
  check("the real profile still loads", ns.C.profile.spec == "Affliction", ns.C.profile.spec)
  local driver = ns.C.driver
  -- slow refreshes slow the pace down, and quick ones bring it back (0.18.2 never came back)
  M.profileStep = 30
  for _ = 1, 10 do driver.scripts.OnUpdate(driver, 2) end
  check("ten slow refreshes: four times less often", ns.C.refreshStretch == 4, tostring(ns.C.refreshStretch))
  M.profileStep = 1
  for _ = 1, 19 do driver.scripts.OnUpdate(driver, 2) end
  check("...and not back after a few quick ones", ns.C.refreshStretch == 4, tostring(ns.C.refreshStretch))
  for _ = 1, 21 do driver.scripts.OnUpdate(driver, 2) end
  check("twenty quick ones in a row: twice as often again; forty: the normal pace", ns.C.refreshStretch == 1, tostring(ns.C.refreshStretch))
  check("each change of pace is logged", table.concat(ClassCoachDB.log, " "):find("back to the normal pace", 1, true) ~= nil)
  M.profileStep = nil
  for i = #ClassCoachDB.log, 1, -1 do ClassCoachDB.log[i] = nil end   -- the error-log test below counts from zero
  local escaped = 0
  local function guarded(what, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then escaped = escaped + 1; print_real("ESCAPED from " .. what .. ": " .. tostring(err)) end
  end
  local function refresh(dt) guarded("refresh", driver.scripts.OnUpdate, driver, dt or 1) end
  refresh(); M.advance(3); refresh()

  -- 1. An event storm: a sequence macro changing its button a hundred times a second
  local scans, realScan = 0, ns.API.scanKeys
  ns.API.scanKeys = function(...) scans = scans + 1; return realScan(...) end
  local spellScans, realBook = 0, ns.API.scanSpellbook
  ns.API.scanSpellbook = function(...) spellScans = spellScans + 1; return realBook(...) end
  for i = 1, 1000 do
    M.fire("ACTIONBAR_SLOT_CHANGED", (i % 12) + 1); M.fire("UPDATE_MACROS")
    if i % 100 == 0 then M.advance(1); refresh() end
  end
  check("1000 bar events in 10 seconds: keys read at most once every two seconds", scans >= 1 and scans <= 6, scans)
  check("and the spellbook not at all", spellScans == 0, spellScans)
  for i = 1, 300 do M.fire("SPELLS_CHANGED"); if i % 30 == 0 then M.advance(1); refresh() end end
  check("300 spell events in 10 seconds: at most one full rescan every two seconds", spellScans >= 1 and spellScans <= 6, spellScans)
  ns.API.scanKeys, ns.API.scanSpellbook = realScan, realBook

  -- 2. A client that keeps reporting macros as different: rewrites are rationed, then stop
  SlashCmdList.CLASSCOACH("macros")
  local edits, realEdit, realBody = 0, EditMacro, GetMacroBody
  EditMacro = function(...) edits = edits + 1; return realEdit(...) end
  for i = 1, 200 do
    -- Learning and losing a spell flips CC Pull (Bane of Agony / Corruption), so
    -- every pass has a real rewrite; the plan no longer reaches any macro body.
    M.P.book[4] = (i % 2 == 0) and 980 or 686; M.P.knownIds[980] = (i % 2 == 0) or nil
    M.fire("SPELLS_CHANGED"); M.advance(2.1); refresh()
  end
  check("automatic macro rewrites stop themselves", ns.C.macrosPaused == true and edits <= 14, edits)
  EditMacro = realEdit; ClassCoachCharDB.kill = nil

  -- 3. Nothing protected is touched in combat
  M.P.target = { name = "Wolf", level = 12, hostile = true, guid = "Creature-1" }; M.fire("PLAYER_TARGET_CHANGED")
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  local touched = 0
  for _, name in ipairs({ "EditMacro", "CreateMacro", "PlaceAction", "SetBinding", "SetBindingClick" }) do
    local real = _G[name]
    _G[name] = function(...) touched = touched + 1; return real(...) end
  end
  local realPage = C_ActionBar.SetActionBarPage
  C_ActionBar.SetActionBarPage = function(...) touched = touched + 1; return realPage(...) end
  for _, cmd in ipairs({ "macros", "bar", "bar replace", "smart", "smart next 1", "pages", "reset", "set scale 1.2", "check", "errors", "last" }) do
    guarded("/coach " .. cmd, SlashCmdList.CLASSCOACH, cmd)
  end
  for _, e in ipairs({ "SPELLS_CHANGED", "ACTIONBAR_SLOT_CHANGED", "BAG_UPDATE_DELAYED", "UPDATE_BINDINGS", "PLAYER_EQUIPMENT_CHANGED" }) do
    M.fire(e)
  end
  ClassCoachDB.autoBar = true
  for _ = 1, 20 do M.advance(0.5); refresh() end
  check("in combat: no macro, bar, binding or page call at all", touched == 0, touched)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(3); refresh()
  ClassCoachDB.autoBar = false

  -- 4. Commands with nonsense
  for _, cmd in ipairs({ "", " ", "set", "set nothing 1", "set scale banana", "set opacity -5", "spec", "spec Nope", "bar what",
    "smart next", "smart nope F1", "journey", "errors on", "errors off", "%s%d%%", string.rep("x", 5000) }) do
    guarded("/coach " .. cmd:sub(1, 20), SlashCmdList.CLASSCOACH, cmd)
  end
  guarded("/coach nil", SlashCmdList.CLASSCOACH, nil)
  guarded("/coach number", SlashCmdList.CLASSCOACH, 42)
  check("scale stayed a sane number", type(ClassCoachDB.scale) == "number" and ClassCoachDB.scale >= 0.6 and ClassCoachDB.scale <= 1.6, tostring(ClassCoachDB.scale))

  -- 5. A refresh that keeps failing: caught, slowed down, said, and it recovers
  local realNext = ns.Engine.next
  ns.Engine.next = function() error("boom") end
  local runs = 0
  local realBuild = ns.Engine.newState
  ns.Engine.newState = function(...) runs = runs + 1; return realBuild(...) end
  for _ = 1, 12 do refresh(1) end
  check("a failing refresh never reaches the game", escaped == 0, escaped)
  check("after ten failures it tells you on the panel", ns.C.trouble ~= nil and ns.Panel.frame.status.text:find("/coach errors") ~= nil, ns.Panel.frame.status.text)
  runs = 0
  for _ = 1, 20 do refresh(1) end
  check("and tries only once every five seconds", runs == 4, runs)
  ns.Engine.next = realNext
  for _ = 1, 6 do refresh(1) end
  check("it recovers by itself when the cause is gone", ns.C.trouble == nil and ns.Panel.frame.name.text ~= "", tostring(ns.C.trouble))
  ns.Engine.newState = realBuild
  check("the same error is logged once, then counted", #ClassCoachDB.log < 12, #ClassCoachDB.log)

  -- 6. Chaos: every game function returns nothing, something hidden, rubbish, or fails
  local SECRET = M.SECRET
  local names = {}
  for name, v in pairs(_G) do
    if type(v) == "function" and (name:match("^Unit") or name:match("^Get") or name:match("^Is") or name:match("^Can")
      or name:match("^Set") or name:match("^Pickup") or name:match("^Place") or name:match("^Edit") or name:match("^Create")
      or name:match("^Change") or name:match("^Save") or name:match("^Clear")) and name ~= "GetTime" and name ~= "CreateFrame" then
      names[#names + 1] = name
    end
  end
  table.sort(names)
  local tables = {}
  for _, tn in ipairs({ "C_Spell", "C_SpellBook", "C_Item", "C_Container", "C_UnitAuras", "C_Secrets", "C_NamePlate", "C_ActionBar",
    "C_ClassTalents", "C_Traits", "C_CVar" }) do
    if type(_G[tn]) == "table" then tables[#tables + 1] = tn end
  end
  local seed = 12345
  local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n end
  local junk = { function() return nil end, function() return SECRET end, function() return SECRET, SECRET, SECRET end,
    function() error("the game refused") end, function() return {} end, function() return "text" end, function() return -1 end,
    function() return 0 / 0 end, function() return true end, function() return math.huge end,
    function() return { itemID = SECRET, stackCount = SECRET, isActive = SECRET, name = SECRET } end }
  local originals = {}
  local function wreck(tbl, key)
    local real = tbl[key]
    originals[#originals + 1] = { tbl, key, real }
    tbl[key] = function(...)
      local r = rnd(100)
      if r < 55 then return real(...) end
      return junk[rnd(#junk) + 1](...)
    end
  end
  for _, name in ipairs(names) do wreck(_G, name) end
  for _, tn in ipairs(tables) do
    local keys = {}
    for k, v in pairs(_G[tn]) do if type(v) == "function" then keys[#keys + 1] = k end end
    table.sort(keys)
    for _, k in ipairs(keys) do wreck(_G[tn], k) end
  end
  local EVENTS = { "SPELLS_CHANGED", "ACTIONBAR_SLOT_CHANGED", "UPDATE_BINDINGS", "UPDATE_MACROS", "BAG_UPDATE_DELAYED", "MERCHANT_SHOW",
    "MERCHANT_CLOSED", "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_SWING", "UNIT_AURA",
    "UNIT_COMBAT", "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_TALENT_UPDATE", "PLAYER_EQUIPMENT_CHANGED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "PLAYER_ENTERING_WORLD" }
  local ARGS = { nil, SECRET, "player", "target", "RESIST", "IMMUNE", 980, 172, 5019, -1, 0 / 0, {}, true, "ClassCoach", 13, 60, 999 }
  local COMMANDS = { "macros", "bar", "bar replace", "bar preview", "smart", "smart next 1", "pages", "reset", "check", "errors", "last",
    "set compact", "set scale 1.3", "spec auto", "hide", "show" }
  local began, steps = os.clock(), 0
  for i = 1, 6000 do
    local r = rnd(100)
    if r < 45 then
      guarded("event", M.fire, EVENTS[rnd(#EVENTS) + 1], ARGS[rnd(#ARGS) + 1], ARGS[rnd(#ARGS) + 1], ARGS[rnd(#ARGS) + 1])
    elseif r < 85 then
      M.now = M.now + 0.1 + rnd(20) / 10
      refresh(0.5)
    elseif r < 90 then
      guarded("command", SlashCmdList.CLASSCOACH, COMMANDS[rnd(#COMMANDS) + 1])
    elseif r < 95 then
      guarded("timers", M.advance, rnd(30) / 10)
    else
      M.P.combat = rnd(2) == 0
      M.P.target = rnd(3) > 0 and { name = "Thing", level = rnd(70) - 2, hostile = rnd(4) > 0, elite = rnd(5) == 0, guid = "Creature-" .. rnd(6) } or nil
      M.P.mana = rnd(400); M.P.level = rnd(62) + 1; M.P.pet = rnd(2) == 0 and { family = ({ "Imp", "Voidwalker", "Cat" })[rnd(3) + 1] } or nil
      -- the panels' own handlers
      local pf, jf = ns.Panel.frame, ns.Journey.frame
      pf.left, pf.bottom, pf.top = rnd(3000) - 500, rnd(2000) - 500, rnd(2000) - 500
      guarded("drag", pf.scripts.OnDragStart, pf); guarded("drag", pf.scripts.OnDragStop, pf)
      guarded("drag", jf.scripts.OnDragStop, jf)
      for _, s in ipairs(pf.missing) do guarded("hover", s.scripts.OnEnter, s); guarded("hover", s.scripts.OnLeave, s) end
      for _, rw in ipairs(jf.rows) do guarded("hover", rw.scripts.OnEnter, rw) end
      guarded("menu", ClassCoach_OnAddonCompartmentClick); guarded("menu", ClassCoach_OnAddonCompartmentEnter, nil, pf)
    end
    steps = steps + 1
  end
  local seconds = os.clock() - began
  for _, o in ipairs(originals) do o[1][o[2]] = o[3] end
  check("chaos: 6000 hostile steps, nothing escaped into the game", escaped == 0, escaped)
  check("chaos: it finished quickly (no runaway loop)", seconds < 20, seconds)
  check("chaos: the log stayed small", #ClassCoachDB.log <= 100, #ClassCoachDB.log)
  local dots, casts = 0, #ns.C.tracker.recentCasts
  for _ in pairs(ns.C.tracker.dots) do dots = dots + 1 end
  check("chaos: the trackers stayed small", dots <= 60 and casts <= 12, dots .. "/" .. casts)

  -- 7. Back to a sane game: it works again without a reload
  M.P.combat = false; M.P.level = 12; M.P.mana = 300; M.P.pet = { family = "Imp" }; M.P.target = nil
  M.fire("PLAYER_REGEN_ENABLED"); M.fire("PLAYER_LEVEL_UP", 12); M.fire("PLAYER_TARGET_CHANGED")
  for _ = 1, 30 do M.advance(1); refresh(1) end
  check("after the chaos it runs normally again", ns.C.trouble == nil and ns.C.lastState ~= nil and ns.C.lastState.level == 12,
    tostring(ns.C.trouble))

  -- 8. Damaged saved settings are repaired
  ClassCoachDB.scale, ClassCoachDB.opacity, ClassCoachDB.compact, ClassCoachDB.drinkAt = "big", 0 / 0, "yes", 9999
  ClassCoachCharDB.focusPos, ClassCoachCharDB.journeyPos = { "CENTER", 5, "x" }, "nowhere"
  ClassCoachDB.barGlow, ClassCoachDB.cueSound = 12, {}
  ClassCoachCharDB.kill, ClassCoachCharDB.specChoice, ClassCoachDB.log = { avg = -3, n = "many" }, 77, "oops"
  ns.Options.sanitize(ClassCoachDB, ClassCoachCharDB)
  check("damaged settings go back to defaults", ClassCoachDB.scale == 1 and ClassCoachDB.opacity == 60 and ClassCoachDB.compact == false
    and ClassCoachDB.barGlow == "glow" and ClassCoachDB.cueSound == "click"
    and ClassCoachDB.drinkAt == 60 and ClassCoachCharDB.pos == nil and ClassCoachCharDB.journeyPos == nil
    and ClassCoachCharDB.kill == nil and ClassCoachCharDB.specChoice == "auto" and ClassCoachDB.log == nil)
  for _ = 1, 5 do M.advance(1); refresh(1) end
  check("and nothing escaped at any point", escaped == 0, escaped)

  -- 9. Good neighbour: no stray global names that could collide with the game or another addon
  local stray = {}
  for k in pairs(_G) do
    if not before[k] and type(k) == "string" and not (k:match("^ClassCoach") or k:match("^SLASH_CLASSCOACH")
      or k:match("^BINDING_[A-Z]+_CLASSCOACH") or k:match("^BINDING_NAME_CLICK ClassCoach")) then
      stray[#stray + 1] = k
    end
  end
  table.sort(stray)
  check("no stray global names", #stray == 0, table.concat(stray, ", "))

---------------------------------------------------------------------------
-- WoW Forever only: the addon uses Forever's own functions and nothing from
-- another version of the game, and switches itself off anywhere else.
elseif SCENARIO == "forever" then
  local function player()
    M.player({
      class = "SHAMAN", className = "Shaman", level = 20, mana = 300, maxMana = 300,
      spells = { [403] = { name = "Lightning Bolt", cost = 15 }, [8017] = { name = "Rockbiter Weapon", cost = 10 },
        [324] = { name = "Lightning Shield", cost = 45 } },
      book = { 403, 8017, 324 }, talents = { 0, 11, 0 },
      actions = { [1] = 403 }, bindings = { ACTIONBUTTON1 = "1" },
    })
  end

  -- 1. The source calls nothing that Forever does not have. These names exist in
  --    Classic Era, Season of Discovery, the Classic expansions or older retail,
  --    but not in the Forever client (Warcraft Wiki's Forever API list).
  local GONE = { "GetSpellInfo", "GetSpellTabInfo", "GetNumSpellTabs", "GetSpellBookItemInfo", "GetSpellBookItemName", "GetSpellCooldown",
    "GetSpellPowerCost", "GetSpellDescription", "GetSpellTexture", "IsUsableSpell", "IsSpellKnown", "IsPlayerSpell", "IsAutoRepeatSpell",
    "IsCurrentSpell", "PickupSpell", "PickupItem", "GetItemInfo", "GetItemCount", "GetItemSpell", "GetContainerNumFreeSlots",
    "GetContainerNumSlots", "GetContainerItemInfo", "UnitBuff", "UnitDebuff", "UnitAura", "UnitCharacterPoints", "GetTalentTabInfo",
    "GetNumTalentTabs", "GetNumTalents", "GetTalentInfo", "GetWeaponEnchantInfo", "GetActionBarPage", "ChangeActionBarPage",
    "GetActionTexture", "GetActionText", "GetActionCooldown", "IsUsableAction", "SetCVar", "GetCVar", "CombatLogGetCurrentEventInfo",
    "GetAddOnMetadata", "IsAddOnLoaded" }
  local toc = io.open(ROOT .. "/ClassCoach/ClassCoach.toc"):read("*a")
  local bad = {}
  for line in toc:gmatch("[^\n]+") do
    if not line:match("^#") and line:match("%.lua%s*$") then
      local file = line:gsub("\\", "/"):gsub("%s+$", "")
      local src = " " .. io.open(ROOT .. "/ClassCoach/" .. file):read("*a")
      src = src:gsub("%-%-[^\n]*", "")                      -- comments may name them
      for _, name in ipairs(GONE) do
        -- the bare global: not C_Something.Name and not part of a longer word
        if src:find("[^%w_%.]" .. name .. "[^%w_]") then bad[#bad + 1] = file .. ": " .. name end
      end
    end
  end
  check("no call to a function Forever lacks", #bad == 0, table.concat(bad, "; "))
  check("the TOC names Forever's interface only", toc:match("## Interface:%s*([^\n]+)") == "16001", toc:match("## Interface:%s*([^\n]+)"))
  -- Blizzard's own Forever TOCs (Gethe forever branch, e.g. Blizzard_Menu.toc) call Forever's game type "camelot"
  check("the TOC lets only Forever load it", toc:match("## AllowLoadGameType:%s*([^\r\n]+)") == "camelot", toc:match("## AllowLoadGameType:%s*([^\r\n]+)"))
  local extra = {}
  for _, f in ipairs({ "ClassCoach_Vanilla.toc", "ClassCoach_Classic.toc", "ClassCoach_Mainline.toc", "ClassCoach_TBC.toc", "ClassCoach_Wrath.toc",
    "ClassCoach_Cata.toc", "ClassCoach_Mists.toc" }) do
    local fh = io.open(ROOT .. "/ClassCoach/" .. f); if fh then fh:close(); extra[#extra + 1] = f end
  end
  check("no TOC for any other version", #extra == 0, table.concat(extra, ", "))

  -- 2. On another version of the game it does nothing at all
  local function offOn(what, setup)
    player(); setup()
    M.printed = {}
    local before = #M.frames
    ClassCoachDB, ClassCoachCharDB = nil, nil
    local ns = load()
    local said = table.concat(M.printed, " | ")
    local events = 0
    for i = before + 1, #M.frames do for _ in pairs(M.frames[i].events or {}) do events = events + 1 end end
    check(what .. ": stays off, says why once", ns.API.forever == false and ns.C.driver == nil and ns.Panel.frame == nil
      and ClassCoachDB == nil and select(2, said:gsub("Forever only", "")) == 1, said)
    check(what .. ": listens to no game events", events == 0, events)
    M.printed = {}
    local ok = pcall(SlashCmdList.CLASSCOACH, "bar replace")
    check(what .. ": /coach only explains", ok and #M.printed == 1 and M.printed[1]:find("Forever only") ~= nil and #M.macros == 0, M.printed[1])
  end
  local realBuild, realProject = GetBuildInfo, WOW_PROJECT_ID
  offOn("retail", function() WOW_PROJECT_ID = WOW_PROJECT_MAINLINE; GetBuildInfo = function() return "12.1.5", "1", "x", 120105 end end)
  offOn("Classic Era", function() WOW_PROJECT_ID = WOW_PROJECT_CLASSIC; GetBuildInfo = function() return "1.15.8", "1", "x", 11508 end end)
  -- an older client without the project list: the interface number decides
  local camelot = WOW_PROJECT_CAMELOT
  offOn("a Classic expansion", function() WOW_PROJECT_CAMELOT = nil; GetBuildInfo = function() return "5.5.3", "1", "x", 50503 end end)
  local hidden = issecretvalue
  offOn("a client without hidden values", function() WOW_PROJECT_CAMELOT = camelot; WOW_PROJECT_ID = camelot; GetBuildInfo = realBuild; issecretvalue = nil end)
  issecretvalue = hidden

  -- 3. On Forever it runs, by project id or (if the id list is missing) by interface number
  WOW_PROJECT_ID, WOW_PROJECT_CAMELOT, GetBuildInfo = nil, nil, realBuild
  player()
  local ns = load()
  check("Forever by interface number 16001", ns.API.forever == true and ns.C.driver ~= nil and ns.Panel.frame ~= nil)
  WOW_PROJECT_CAMELOT = camelot; WOW_PROJECT_ID = camelot
  GetBuildInfo = function() return "1.61.0", "1", "x", 16100 end
  player()
  ns = load()
  check("Forever by project id (and a later Forever patch)", ns.API.forever == true and ns.C.driver ~= nil)
  GetBuildInfo = realBuild
  local f = tick(ns)

  -- 4. What it reads comes from Forever's own functions
  check("talent trees read from the traits system", table.concat(ns.API.talentPoints() or {}, "/") == "0/11/0", table.concat(ns.API.talentPoints() or {}, "/"))
  check("so the spec is picked from your talents", ns.C.profile.spec == "Enhancement" and ns.C.profileWhy == "talents", tostring(ns.C.profileWhy))
  M.P.oneTree = true
  check("an unexpected tree layout is 'unknown', not a guess", ns.API.talentPoints() == nil)
  M.P.oneTree = nil
  M.P.talentPoints = 3
  check("unspent talent points", ns.API.unspentTalents() == 3, tostring(ns.API.unspentTalents()))
  M.P.talentPoints = 0
  check("none to spend", ns.API.unspentTalents() == 0, tostring(ns.API.unspentTalents()))
  check("weapon buff: none", ns.API.mainHandBuff() == false)
  M.P.mainHand = true
  check("weapon buff: Forever's imbue layer", ns.API.mainHandBuff() == true)
  M.P.combat = true
  check("weapon buff hidden in combat reads as unknown", ns.API.mainHandBuff() == nil)
  M.P.combat = false
  M.P.page = 3
  check("bar page from C_ActionBar", ns.API.barPage() == 3)
  M.P.keyActions = { ["SHIFT-2"] = "ACTIONPAGE2" }
  SlashCmdList.CLASSCOACH("pages")
  check("/coach pages goes back to page 1 through C_ActionBar", M.P.page == 1, M.P.page)
  M.printed = {}
  SlashCmdList.CLASSCOACH("errors on")
  check("/coach errors on sets the game setting through C_CVar", M.cvars.scriptErrors == "1" and table.concat(M.printed, " "):find("will now show errors") ~= nil,
    table.concat(M.printed, " "))
  local realSet = C_CVar.SetCVar
  C_CVar.SetCVar = function() end
  M.printed = {}
  SlashCmdList.CLASSCOACH("errors off")
  check("and says so when the game refuses", table.concat(M.printed, " "):find("/console scriptErrors 0", 1, true) ~= nil, table.concat(M.printed, " "))
  C_CVar.SetCVar = realSet
  M.printed = {}
  SlashCmdList.CLASSCOACH("check")
  local report = table.concat(M.printed, "\n")
  check("/coach check names the client", report:find("WoW Forever: yes", 1, true) ~= nil and report:find("missing on this client: none", 1, true) ~= nil,
    report:sub(1, 300))
  local realTex = C_ActionBar.GetActionTexture
  C_ActionBar.GetActionTexture = nil
  M.printed = {}
  SlashCmdList.CLASSCOACH("check")
  check("and lists a Forever function the client lacks", table.concat(M.printed, "\n"):find("missing on this client: C_ActionBar.GetActionTexture", 1, true) ~= nil,
    table.concat(M.printed, "\n"):sub(1, 400))
  C_ActionBar.GetActionTexture = realTex

  -- 5. The advice is Forever's
  local data = ns.JourneyData
  local function has(list, text) for _, e in ipairs(list) do if tostring(e[3] or e.text):find(text, 1, true) then return e end end end
  local thanes, krol, wet = has(data.dungeons.Alliance, "Hall of Thanes"), has(data.dungeons.Alliance, "Krol'dok Stronghold"), has(data.dungeons.Alliance, "Excavation Site")
  check("Forever's new dungeons at Blizzard's levels", thanes and thanes[1] == 13 and thanes[2] == 18 and krol and krol[1] == 40 and krol[2] == 45
    and wet and wet[1] == 24 and wet[2] == 29)
  check("Forever's new zones", has(data.zones.Alliance, "Riverglades") ~= nil and has(data.zones.Alliance, "Mount Hyjal") ~= nil)
  for _, list in ipairs({ data.zones.Alliance, data.dungeons.Alliance }) do
    for _, e in ipairs(list) do
      if not (type(e[1]) == "number" and type(e[2]) == "number" and e[1] >= 1 and e[1] <= e[2] and e[2] <= 60) then
        check("level range " .. tostring(e[3]), false, tostring(e[1]) .. "-" .. tostring(e[2]))
      end
    end
  end
  check("every level 1-60 has a zone", (function() for l = 1, 60 do local ok = false
    for _, e in ipairs(data.zones.Alliance) do if l >= e[1] and l <= e[2] then ok = true end end
    if not ok then return false end end return true end)())

---------------------------------------------------------------------------
-- Talent guidance: follow a guide's build from the talents you actually have,
-- and mark the next one in the game's own talent window.
elseif SCENARIO == "talents" then
  local links = {}
  assert(loadfile(ROOT .. "/ClassCoach/Data/TalentLinks.lua"))("ClassCoach", links)
  links = links.TalentLinks
  -- the Warlock's tree as Forever has it: one tree, every talent by name
  local MAX = { ["Improved Life Tap"] = 2, ["Siphon Life"] = 1, ["Wrack"] = 1, ["Amplify Curse"] = 1, ["Demonic Sacrifice"] = 1,
    ["Improved Bane of Agony"] = 2, ["Nightfall"] = 2, ["Demonic Energies"] = 2, ["Demonic Aegis"] = 2, ["Pandemic"] = 3,
    ["Improved Drains"] = 3, ["Soul Siphon"] = 3, ["Fel Concentration"] = 3, ["Fel Vitality"] = 3, ["Grim Reach"] = 2 }
  local tree, at, seen = {}, {}, {}
  local symbols = {}
  for sym in pairs(links.iv.WARLOCK) do symbols[#symbols + 1] = sym end
  table.sort(symbols)
  for _, sym in ipairs(symbols) do
    local name = links.iv.WARLOCK[sym]
    if not seen[name] then
      seen[name] = true
      tree[#tree + 1] = { name = name, max = MAX[name] or 5, rank = 0 }
      at[name] = #tree
    end
  end
  local function node(name) return 7000 + at[name] end
  local function spend(name, n) tree[at[name]].rank = n; M.fire("PLAYER_TALENT_UPDATE"); M.advance(3) end
  M.player({
    class = "WARLOCK", className = "Warlock", level = 11, mana = 300, maxMana = 300,
    spells = { [686] = { name = "Shadow Bolt", cost = 25 }, [172] = { name = "Corruption", cost = 35 }, [688] = { name = "Summon Imp", cost = 60 } },
    book = { 686, 172, 688 }, pet = { family = "Imp" },
    actions = { [1] = 686 }, bindings = { ACTIONBUTTON1 = "1" },
  })
  M.P.tree = tree
  ClassCoachDB = { showDone = false }   -- the old "show what you already cast" switch, turned off
  local ns = load()
  check("the old switch becomes 'no steps before'", ClassCoachDB.stepsBefore == 0 and ClassCoachDB.showDone == nil and ClassCoachDB.stepsAfter == 2,
    tostring(ClassCoachDB.stepsBefore))
  check("saved settings remember how far they were upgraded", ClassCoachDB.schema == #ns.C.UPGRADES and ClassCoachCharDB.schema == #ns.C.CHAR_UPGRADES,
    tostring(ClassCoachDB.schema))
  -- a later login does not run an upgrade again: a player's own choice after it stays
  local ran = 0
  local first = ns.C.UPGRADES[1]
  ns.C.UPGRADES[1] = function(...) ran = ran + 1; return first(...) end
  ClassCoachDB.showDone = false; ClassCoachDB.stepsBefore = 1
  ns.C.upgrade(ClassCoachDB, ns.C.UPGRADES, "test")
  check("an upgrade runs once, not at every login", ran == 0 and ClassCoachDB.stepsBefore == 1, ran)
  local old = { showDone = false, hidden = true, opacity = 75 }
  ns.C.upgrade(old, ns.C.UPGRADES, "test")
  check("settings saved before the numbering get every step", ran == 1 and old.stepsBefore == 0 and old.showCoach == false and old.opacity == 60
    and old.hidden == nil and old.schema == #ns.C.UPGRADES, ran)
  ns.C.UPGRADES[1] = first; ClassCoachDB.showDone = nil
  ClassCoachDB.stepsBefore = 2
  local function state() return ns.C.refreshTalents() end
  local function marks()
    local out = {}
    local holder = ns.Talents.holder
    if not holder or not ns.Talents.shown then return out end
    for _, m in ipairs(holder.marks) do
      if m.shown and rawget(m, "node") then out[#out + 1] = { node = rawget(m, "node"), role = rawget(m, "role"), text = rawget(m, "text") } end
    end
    return out
  end
  local function banner() return ns.Talents.shown and rawget(ns.Talents.holder.banner, "text") or "(hidden)" end

  -- 1. Reading the talents by name
  local have = ns.API.talents()
  check("every talent of the tree is read by name", have ~= nil and #have.list == #tree and have.byName[ns.API.talentKey("Improved Life Tap")].max == 2,
    have and #have.list)
  check("names compare whatever the punctuation", ns.API.talentKey("Improved  Life-Tap") == ns.API.talentKey("improved life tap"))

  -- 2. Nothing spent: the profile's own build, from its first point
  local s = state()
  check("nothing spent: the default build is Icy Veins' leveling build", s.build.name == "Icy Veins: Affliction leveling (40/11/0)" and s.how == "auto", s.build.name)
  check("its first point: Suppression, as the guide's level 10", ns.Engine.nextTalent(s.plan) == "Suppression (1 of 5)", ns.Engine.nextTalent(s.plan))
  local order = {}
  for i = 1, 9 do order[i] = s.plan.steps[i].name end
  check("levels 10 to 18 as on the guide: Suppression x4, Improved Corruption x5", table.concat(order, ",")
    == "Suppression,Suppression,Suppression,Suppression,Improved Corruption,Improved Corruption,Improved Corruption,Improved Corruption,Improved Corruption", table.concat(order, ","))
  check("level 41 Demonic Sacrifice, level 51 Wrack", s.plan.steps[32].name == "Demonic Sacrifice" and s.plan.steps[42].name == "Wrack" and #s.plan.steps == 51,
    s.plan.steps[32].name .. "/" .. s.plan.steps[42].name)
  check("every point of the default build is a talent of the tree", #s.plan.unknown == 0, table.concat(s.plan.unknown, ", "))

  -- 3. Two points already in Improved Life Tap, the way the Icy Veins build starts
  spend("Improved Life Tap", 2)
  s = state()
  check("points already spent: the build that fits them", s.build.name:find("Icy Veins", 1, true) ~= nil and s.how == "auto", s.build.name)
  check("continues where you are", ns.Engine.nextTalent(s.plan) == "Suppression (1 of 5)" and s.plan.taken == 2 and s.plan.extra == 0,
    tostring(ns.Engine.nextTalent(s.plan)))
  check("all 51 points of the link are talents of the tree", #s.plan.steps == 51 and #s.plan.unknown == 0, #s.plan.steps .. " / " .. table.concat(s.plan.unknown, ", "))
  tick(ns)
  check("the first-talent-point reminder is gone once a point is spent", not journey(ns):find("First talent point", 1, true), journey(ns))
  M.P.talentPoints = 1; ns.C.journey = nil; M.advance(3); tick(ns)
  check("a point to spend: the suggestion is your build's next talent", journey(ns):find("1 talent point to spend", 1, true) ~= nil
    and journey(ns):find("Suggested: Suppression (1 of 5)", 1, true) ~= nil, journey(ns))

  -- 4. The game's talent window
  check("window closed: nothing drawn", #marks() == 0 and banner() == "(hidden)")
  local win = M.talentWindow(true)
  M.advance(1); tick(ns)
  local m = marks()
  check("window open: NEXT on the next talent", m[1] and m[1].node == node("Suppression") and m[1].role == "next" and m[1].text == "Next",
    m[1] and (m[1].node .. " " .. tostring(m[1].text)))
  check("and 2 on the talent after it", m[2] and m[2].node == node("Improved Corruption") and m[2].text == "2" and m[2].role == "later",
    m[2] and (m[2].node .. " " .. tostring(m[2].text)))
  check("five marks at most, each on a different talent", #m == 5 and (function() local u = {} for _, x in ipairs(m) do if u[x.node] then return false end u[x.node] = true end return true end)(), #m)
  check("the line names the build and the next talent", banner() == "Next: Suppression (1 of 5)"
    and ns.Talents.holder.banner.title.text:find("Icy Veins: Wrack Build", 1, true) ~= nil, banner() .. " / " .. ns.Talents.holder.banner.title.text)
  check("the marks take no clicks and are not the game's children", (function()
    for _, mk in ipairs(ns.Talents.holder.marks) do if rawget(mk, "mouse") ~= false then return false end end
    return rawget(win.buttons[1], "children") == nil end)())
  -- a point clicked but not applied yet moves the mark on at once
  tree[at["Suppression"]].staged = 1
  M.advance(1); tick(ns)
  check("a clicked point counts before Apply", banner() == "Next: Suppression (2 of 5)", banner())
  tree[at["Suppression"]].staged = nil
  -- closing the window removes everything
  win.open = false; M.advance(1); tick(ns)
  check("closed again: marks gone", #marks() == 0 and banner() == "(hidden)")
  win.open = true; M.advance(1); tick(ns)
  ClassCoachDB.talentMarks = false; M.advance(1); tick(ns)
  check("the setting turns the marks off", #marks() == 0)
  ClassCoachDB.talentMarks = true; M.advance(1); tick(ns)

  -- 4b. The look: a glow on the next talent, a veil over talents outside the build, and the card
  local holder = ns.Talents.holder
  local nextButton = win.buttons[at["Suppression"]]
  check("the marks are drawn in the layer above the whole talent window, under the game's dialogs",
    holder:GetFrameStrata() == "DIALOG" and holder:GetFrameLevel() == 20 and holder.glow:GetFrameStrata() == "DIALOG" and holder.glow:GetFrameLevel() == 20,
    tostring(holder:GetFrameLevel()) .. " " .. tostring(holder:GetFrameStrata()) .. " " .. tostring(holder.glow:GetFrameLevel()))
  nextButton.level = 1500; M.advance(1); tick(ns)
  check("a window brought to the front changes nothing: the marks stay above it", holder.glow:GetFrameStrata() == "DIALOG" and holder.glow:GetFrameLevel() == 20, tostring(holder.glow:GetFrameLevel()))
  nextButton.level = nil; M.advance(1); tick(ns)
  -- the game keeps a second, hidden button for the same talent: the one on screen gets the glow
  local hidden = { GetNodeID = function() return nextButton.node end, IsVisible = function() return false end,
    GetFrameLevel = function() return 1001 end, GetFrameStrata = function() return "HIGH" end }
  win.buttons[#win.buttons + 1] = hidden
  M.advance(1); tick(ns)
  check("two buttons for one talent: the glow goes on the one you can see", holder.glow.target == nextButton, tostring(holder.glow.target == hidden))
  win.buttons[#win.buttons] = nil
  M.advance(1); tick(ns)
  check("the next talent wears the glow, in the default look", holder.glow.shown and holder.glow.target == nextButton and holder.glow.style == "glow",
    tostring(holder.glow.style))
  local pointsBefore = M.P.talentPoints
  M.P.talentPoints = 0; ns.C.talentsStale = true; M.advance(1); tick(ns)
  check("no point to spend: no glow, the Next tag still says which one is next", not holder.glow.shown and holder.marks[1].shown and holder.marks[1].text == "Next",
    tostring(holder.glow.shown) .. " " .. tostring(holder.marks[1].text))
  M.P.talentPoints = pointsBefore; ns.C.talentsStale = true; M.advance(1); tick(ns)
  check("a point to spend again: the glow is back", holder.glow.shown and holder.glow.target == nextButton)
  local outside, count = ns.Engine.outsideBuild(ns.C.talentState.plan, ns.C.talentState.have), 0
  for _ in pairs(outside) do count = count + 1 end
  check("talents the build never takes are veiled, and only those", count > 0 and ns.Talents.veiled == count and not outside[node("Suppression")]
    and not outside[node("Improved Life Tap")], ns.Talents.veiled .. "/" .. count)
  ClassCoachDB.talentGlow, ClassCoachDB.glowColor = "ants", "blue"; M.advance(1); tick(ns)
  check("the talent's look and colour are yours to pick", holder.glow.style == "ants" and holder.glow.dashes[1].shown and holder.glow.colorKey == "blue")
  ClassCoachDB.talentGlow, ClassCoachDB.glowColor = "glow", "gold"
  ClassCoachDB.talentDim = false; M.advance(1); tick(ns)
  check("dimming can be turned off", ns.Talents.veiled == 0)
  ClassCoachDB.talentDim = true; M.advance(1); tick(ns)
  local card = holder.card
  check("the card sits beside the window, on the side with room", card.shown and card.where == "right", tostring(card.where))
  local row1 = card.rows[1]
  check("the card: the next point first, with its rank and the level the build takes it", row1.shown and row1.name.text == "Suppression"
    and row1.detail.text == "Ranks 1 to 5: now to level 15" and row1.icon.texture ~= nil, row1.name.text .. " / " .. row1.detail.text)
  M.P.talentPoints = 0; M.fire("PLAYER_TALENT_UPDATE"); M.advance(3); tick(ns)
  check("no point to spend: nothing says now, and the levels count from your next point", row1.detail.text == "Ranks 1 to 5, levels 12 to 16", row1.detail.text)
  M.P.talentPoints = 1; M.fire("PLAYER_TALENT_UPDATE"); M.advance(3); tick(ns)
  check("five points listed, then progress", card.rows[5].shown and card.progress.text == "2 of 51 points", card.progress.text)
  check("no Learn button unless you ask for it", not card.learn.shown)
  win.left, win.right = 400, 1300; M.advance(1); tick(ns)
  check("no room on the right: the card moves to the left", card.where == "left", tostring(card.where))
  win.left, win.right = 100, 1300; M.advance(1); tick(ns)
  check("no room on either side: inside the window's corner", card.where == "inside", tostring(card.where))
  win.left, win.right = nil, nil
  card.left, card.top = 40, 600
  card.scripts.OnDragStop(card)
  M.advance(1); tick(ns)
  check("dragged: the card stays where you put it", card.where == "yours" and ClassCoachDB.talentCardPos[1] == 40 and card.point[2] == UIParent, tostring(card.where))
  ClassCoachDB.talentCardPos = nil; M.advance(1); tick(ns)
  check("put back: beside the window again", card.where == "right", tostring(card.where))
  ClassCoachDB.talentList = false; M.advance(1); tick(ns)
  check("the card can be turned off; the marks stay", not card.shown and #marks() == 5)
  ClassCoachDB.talentList = true; M.advance(1); tick(ns)

  -- 4c. A level-up: the toast names the talent, and Learn now (opt-in) learns it
  M.P.level = 12; M.P.talentPoints = 1
  M.fire("PLAYER_LEVEL_UP", 12); M.advance(1); tick(ns)
  local toast = ns.Talents.toastFrame
  check("level up: a note names the talent your build takes", toast and toast.shown and toast.name.text == "Suppression" and toast.detail.text == "Rank 1 of 5 in your build"
    and not toast.learn.shown, toast and toast.name.text)
  check("the card counts from your level now", card.rows[1].detail.text == "Ranks 1 to 5: now to level 16", card.rows[1].detail.text)
  ClassCoachDB.learnNow = true; M.advance(1); tick(ns)
  check("Learn now turned on: the card offers the talent", card.learn.shown and card.learn.label.text == "Learn Suppression", card.learn.label.text)
  -- the talent window holds a change you have not applied: Learn now waits for you
  tree[at["Nightfall"]].staged = 1
  M.printed, M.learnLog = {}, {}
  card.learn.scripts.OnClick(card.learn)
  check("changes waiting in the talent window: nothing learned, and it says why", #M.learnLog == 0 and table.concat(M.printed, " "):find("Apply or undo them first", 1, true) ~= nil,
    table.concat(M.printed, " "))
  tree[at["Nightfall"]].staged = nil
  M.refuseCommit = true; M.learnLog = {}
  card.learn.scripts.OnClick(card.learn)
  check("the game refuses: the staged point is rolled back", tree[at["Suppression"]].rank == 0 and tree[at["Suppression"]].staged == nil
    and table.concat(M.learnLog, ", ") == "stage Suppression, saved config for spec 265, commit 5, rollback", table.concat(M.learnLog, ", "))
  M.refuseCommit = nil; M.learnLog, M.printed = {}, {}
  card.learn.scripts.OnClick(card.learn)
  check("Learn now: staged and applied the way the talent window does it", tree[at["Suppression"]].rank == 1 and M.P.talentPoints == 0
    and table.concat(M.printed, " "):find("Talent learned", 1, true) ~= nil, table.concat(M.learnLog, ", "))
  M.fire("TRAIT_CONFIG_UPDATED"); M.advance(1); tick(ns)
  check("and the marks move on", banner():find("Suppression (2 of 5)", 1, true) ~= nil and not card.learn.shown, banner())
  M.P.combat = true; M.P.talentPoints = 1; M.learnLog = {}
  check("never in a fight", ns.Talents.learn(node("Suppression")) == "combat" and #M.learnLog == 0)
  M.P.combat = false
  ClassCoachDB.learnNow = false
  tree[at["Suppression"]].rank = 0; M.P.level = 11; M.fire("PLAYER_TALENT_UPDATE"); M.advance(3); tick(ns)
  toast:Hide()

  -- 5. Choosing a build by hand
  M.printed = {}
  SlashCmdList.CLASSCOACH("build")
  local said = table.concat(M.printed, "\n")
  check("/coach build lists the builds and where you are", said:find("1. Icy Veins: Affliction leveling", 1, true) ~= nil and said:find("2. Warcraft Tavern", 1, true) ~= nil and said:find("3. Icy Veins: Wrack Build", 1, true) ~= nil
    and said:find("<- you follow this one", 1, true) ~= nil and said:find("2 of 51 points taken. Next: Suppression (1 of 5).", 1, true) ~= nil, said)
  SlashCmdList.CLASSCOACH("build 2")
  M.advance(1); tick(ns)
  check("/coach build 2: that build, with your stray points named", ns.C.talentState.how == "chosen" and banner():find("Next: Improved Corruption (1 of 5)", 1, true) ~= nil
    and banner():find("2 of your points are in talents this build takes later.", 1, true) ~= nil, banner())
  local stray = ns.Engine.talentPlan({ { name = "Suppression" } }, ns.API.talents())
  check("points the build never asks for are counted as outside it", stray.extra == 2 and stray.offPlan[1].name == "Improved Life Tap")
  M.printed = {}
  SlashCmdList.CLASSCOACH("build 9")
  check("a number that is not on the list", table.concat(M.printed, " "):find("no build number 9", 1, true) ~= nil and ClassCoachCharDB.build == 2)

  -- 6. A link from a guide
  M.printed = {}
  SlashCmdList.CLASSCOACH("build https://www.icy-veins.com/wow-forever/warlock-talent-calculator#tc-0011122~70959-a8fe1dab")
  M.advance(1); tick(ns)
  check("an Icy Veins link is followed", ClassCoachCharDB.build == "custom" and table.concat(M.printed, " "):find("Following your Icy Veins link: 7 talent points", 1, true) ~= nil
    and ns.C.talentState.build.name == "Your Icy Veins link" and banner() == "Next: Suppression (1 of 5)", table.concat(M.printed, " ") .. " / " .. banner())
  check("the version at the end of the link is not a talent", #ns.C.talentState.plan.steps == 7)
  M.printed = {}
  SlashCmdList.CLASSCOACH("build https://www.warcrafttavern.com/forever/tools/talent-calculator/warlock#?t=A1111122222008")
  local order = ns.C.talentState.build.order
  check("a Warcraft Tavern link is followed", ns.C.talentState.build.name == "Your Warcraft Tavern link" and #order == 13 and order[1].name == "Suppression"
    and order[6].name == "Improved Corruption" and order[11].name == "Improved Life Tap", #order .. " " .. tostring(order[1].name))
  local kept = ClassCoachCharDB.buildLink
  for _, bad in ipairs({
    { "https://www.icy-veins.com/wow-forever/priest-talent-calculator#tc-22222", "priest build" },
    { "https://www.icy-veins.com/wow-forever/warlock-talent-calculator#tc-00!!", "do not know" },
    { "https://example.com/talents", "not one of those" },
    { "https://www.icy-veins.com/wow-forever/warlock-talent-calculator#tc-" .. string.rep("0", 60), "more than 51" },
  }) do
    M.printed = {}
    SlashCmdList.CLASSCOACH("build " .. bad[1])
    check("refused, with the reason: " .. bad[2], table.concat(M.printed, " "):find(bad[2], 1, true) ~= nil and ClassCoachCharDB.buildLink == kept,
      table.concat(M.printed, " "))
  end
  SlashCmdList.CLASSCOACH("build auto")
  check("/coach build auto goes back to the best fit", ClassCoachCharDB.build == "auto" and ns.C.talentState.build.name:find("Icy Veins: Wrack Build", 1, true) ~= nil)

  -- 7. A build that names a talent the game does not have is not guessed at
  local plan = ns.Engine.talentPlan({ { name = "Improved Life Tap" }, { name = "Improved Life Tap" }, { name = "No Such Talent", label = "No Such Talent" },
    { name = "Suppression" } }, ns.API.talents())
  check("an unknown talent stops the plan there", plan.next == 3 and plan.steps[3].known == false and plan.unknown[1] == "No Such Talent"
    and ns.Engine.nextTalent(plan) == "No Such Talent")
  plan = ns.Engine.talentPlan({ { name = "Improved Life Tap" }, { name = "Improved Life Tap" }, { name = "Improved Life Tap" } }, ns.API.talents())
  check("more ranks than the talent has is not followed", plan.next == 3 and plan.steps[3].known == false)

  -- 8. The game hides the talents: fall back to the level, mark nothing, raise nothing
  local realNodes = C_Traits.GetTreeNodes
  C_Traits.GetTreeNodes = function() error("no talents for you") end
  M.fire("PLAYER_TALENT_UPDATE"); M.advance(3); ns.C.journey = nil; tick(ns)
  check("talents unreadable: no marks, and the line says why", #marks() == 0 and banner():find("did not give your talents", 1, true) ~= nil, banner())
  check("and the suggestion goes by your level", journey(ns):find("Suggested:", 1, true) ~= nil and errors() == 0, journey(ns))
  C_Traits.GetTreeNodes = realNodes
  M.talentWindow(nil)
  M.fire("PLAYER_TALENT_UPDATE"); M.advance(3); tick(ns)
  M.printed = {}
  SlashCmdList.CLASSCOACH("talents")
  check("/coach talents says what the marks found", table.concat(M.printed, " "):find("talent window: ", 1, true) ~= nil, table.concat(M.printed, " "))
  check("no talent window at all: nothing drawn, no error", #marks() == 0 and errors() == 0 and ns.C.lastError == nil, tostring(ns.C.lastError))

  -- 9. Every build link shipped with a profile reads cleanly for its class
  for _, p in ipairs(ns.Profiles.list) do
    for _, b in ipairs(p.builds or {}) do
      local built, why = ns.Engine.decodeBuild(b.link, p.class, links)
      check(p.class .. " build link: " .. b.name, built ~= nil and #built == 51, tostring(why) .. " " .. (built and #built or 0))
    end
  end
  -- 10. Professions on the journey panel
  M.P.talentPoints = 0
  M.P.professions = { { name = "Tailoring", skill = 62, max = 75 }, { name = "Enchanting", skill = 40, max = 75 }, { name = "First Aid", skill = 75, max = 75 } }
  ns.C.journey = nil; M.advance(3); tick(ns)
  check("professions: what to craft next, from the Forever guide", journeyNow(ns):find("Tailoring 62: craft Bolt of Woolen Cloth", 1, true) ~= nil, journeyNow(ns))
  check("professions: at the cap, any profession", journeyNow(ns):find("First Aid 75 of 75: train the next rank", 1, true) ~= nil, journeyNow(ns))
  check("the second profession's next step is there too", journeyNow(ns):find("Enchanting 40: craft Enchant Chest - Inferior Stamina", 1, true) ~= nil, journeyNow(ns))
  check("both slots taken: no suggestion to learn another", not journey(ns):find("Learn T", 1, true), journey(ns))
  M.P.professions[1].skill = 73; ns.C.journey = nil; M.advance(3); tick(ns)
  check("Tailoring near its cap: train Journeyman", journeyNow(ns):find("Tailoring 73 of 75: train the next rank", 1, true) ~= nil, journeyNow(ns))
  ClassCoachDB.remindProfessions = false; ns.C.journey = nil; M.advance(3); tick(ns)
  check("the setting turns profession lines off", not journeyNow(ns):find("Tailoring", 1, true), journeyNow(ns))
  ClassCoachDB.remindProfessions = true
  M.P.professions = nil; ns.C.journey = nil; M.advance(3); tick(ns)
  check("no professions: no step lines, no error", not journeyNow(ns):find("craft", 1, true) and errors() == 0)
  -- Which two to learn, by class and goal
  local E, picks = ns.Engine, ns.ProfessionPicks
  local function pair(class, goal, a, b) return table.concat((E.professionPair(class, picks, goal, a, b)), "+") end
  check("cloth classes level with Tailoring and Enchanting", pair("WARLOCK", "gear") == "Tailoring+Enchanting" and pair("PRIEST", "gear") == "Tailoring+Enchanting", pair("WARLOCK", "gear"))
  check("a Shaman levels with Skinning and Leatherworking, a Warrior with Mining and Blacksmithing",
    pair("SHAMAN", "gear") == "Skinning+Leatherworking" and pair("WARRIOR", "gear") == "Mining+Blacksmithing", pair("SHAMAN", "gear"))
  check("gold: two gatherers", pair("WARLOCK", "gold") == "Mining+Skinning" and pair("DRUID", "gold") == "Herbalism+Skinning", pair("WARLOCK", "gold"))
  check("gear and some gold, for a cloth class: keep Tailoring, add a gatherer", pair("WARLOCK", "balanced") == "Tailoring+Herbalism", pair("WARLOCK", "balanced"))
  check("level 60 pairs differ by class", pair("SHAMAN", "endgame") == "Herbalism+Alchemy" and pair("ROGUE", "endgame") == "Mining+Engineering", pair("SHAMAN", "endgame"))
  check("your own pick comes first, the goal fills the other slot", pair("WARLOCK", "gear", "Alchemy", "auto") == "Alchemy+Tailoring", pair("WARLOCK", "gear", "Alchemy", "auto"))
  check("two picks of your own are followed as they are", pair("WARLOCK", "gear", "Mining", "Engineering") == "Mining+Engineering")
  check("a damaged pick or goal falls back to the class's leveling pair", pair("WARLOCK", "nonsense", "Juggling", 7) == "Tailoring+Enchanting", pair("WARLOCK", "nonsense", "Juggling", 7))
  check("a class with no entry still gets a pair", pair("DEATHKNIGHT", "gear") == "Mining+Skinning")
  for class, byGoal in pairs(picks.byClass) do
    for _, goal in ipairs(picks.goals) do
      local two = byGoal[goal[1]]
      check(class .. " " .. goal[1] .. ": two different professions that have a guide", two and #two == 2 and two[1] ~= two[2]
        and ns.ProfessionData[two[1]] ~= nil and ns.ProfessionData[two[2]] ~= nil and picks.why[goal[1]] ~= nil)
    end
  end
  for _, name in ipairs(picks.primary) do check(name .. " has a guide and is not secondary", ns.ProfessionData[name] ~= nil and not ns.ProfessionData[name].secondary) end
  for _, name in ipairs(picks.secondary) do check(name .. " is a secondary profession with a guide", ns.ProfessionData[name] ~= nil and ns.ProfessionData[name].secondary == true) end

  -- On the journey panel
  M.P.professions = {}; ClassCoachDB.remindProfessions = true; ns.C.journey = nil; M.advance(3); tick(ns)
  check("nothing learned: the class's pair is suggested, and the three free ones", journey(ns):find("Learn Tailoring and Enchanting", 1, true) ~= nil
    and journey(ns):find("Also learn First Aid, Cooking and Fishing", 1, true) ~= nil, journey(ns))
  ClassCoachDB.professionGoal = "gold"; ns.C.journey = nil; M.advance(3); tick(ns)
  check("the goal changes the suggestion", journey(ns):find("Learn Mining and Skinning", 1, true) ~= nil, journey(ns))
  ClassCoachCharDB.professionA = "Alchemy"; ns.C.journey = nil; M.advance(3); tick(ns)
  check("your own pick is suggested first", journey(ns):find("Learn Alchemy and Mining", 1, true) ~= nil, journey(ns))
  ClassCoachCharDB.professionA, ClassCoachDB.professionGoal = "auto", "gear"
  M.P.professions = { { name = "Herbalism", skill = 20, max = 75 } }; ns.C.journey = nil; M.advance(3); tick(ns)
  check("one slot taken by something else: one suggestion for the free slot, and no nagging about your choice",
    journey(ns):find("Learn Tailoring", 1, true) ~= nil and not journey(ns):find("Learn Tailoring and", 1, true), journey(ns))
  check("a gathering profession says what to pick and where", journey(ns):find("Herbalism 20: pick Peacebloom, Silverleaf and Earthroot in your starting zone", 1, true) ~= nil, journey(ns))
  M.P.professions = { { name = "Herbalism", skill = 20, max = 75 }, { name = "Mining", skill = 70, max = 75 }, { name = "Cooking", skill = 10, max = 75 },
    { name = "First Aid", skill = 30, max = 75 } }
  ns.C.journey = nil; M.advance(3); tick(ns)
  check("both slots taken: nothing more to learn there; the missing free one is still named", not journey(ns):find("Learn Tailoring", 1, true)
    and journey(ns):find("Also learn Fishing", 1, true) ~= nil, journey(ns))
  check("at most two what-next lines, your main professions first", journey(ns):find("Herbalism 20: pick", 1, true) ~= nil
    and journey(ns):find("Mining 70 of 75: train the next rank", 1, true) ~= nil and journey(ns):find("Cooking 10: cook Charred Wolf Meat", 1, true) ~= nil
    and not journey(ns):find("First Aid 30", 1, true), journey(ns))
  ClassCoachDB.remindSecondary = false; ns.C.journey = nil; M.advance(3); tick(ns)
  check("the free professions can be switched off", not journey(ns):find("Also learn", 1, true), journey(ns))
  ClassCoachDB.remindSecondary = true
  GetProfessionsReal, GetProfessions = GetProfessions, function() error("not now") end
  ns.C.journey = nil; M.advance(3); tick(ns)
  check("when the game will not say what you have, nothing is suggested", not journey(ns):find("Learn ", 1, true) and errors() == 0, journey(ns))
  GetProfessions = GetProfessionsReal
  SlashCmdList.CLASSCOACH("professions")
  local report = table.concat(E.professionReport(ns.API.professions(), "Affliction Warlock", ns.C.professionOptions()), "\n")
  check("/coach professions: the pair for your goal, what you have, the next steps and the free ones", report:find("Suggested: Tailoring and Enchanting", 1, true) ~= nil
    and report:find("Herbalism 20 of 75: pick Peacebloom", 1, true) ~= nil and report:find("from 70: pick Mageroyal", 1, true) ~= nil
    and report:find("Mining 70 of 75", 1, true) ~= nil and report:find("Free to learn, they use no profession slot: Fishing.", 1, true) ~= nil, report)
  M.P.professions = nil; ns.C.journey = nil; M.advance(3); tick(ns)

  for name, guide in pairs(ns.ProfessionData) do
    check(name .. " says what it is and which word goes before a step", type(guide.about) == "string" and type(guide.verb) == "string" and #guide.tiers == 3)
    local last = 1
    for _, st in ipairs(guide.steps) do
      if st[1] ~= last or st[2] <= st[1] then check(name .. " steps join up at " .. st[1], false, last) end
      last = st[2]
    end
    check(name .. " steps run from 1 to 300", last == 300, last)
  end
  check("level up: the tip is your build's next talent", ns.Engine.levelUp(ns.C.profile, 12, "Suppression (1 of 5)")[3] == "Talent point: Suppression (1 of 5).")
  check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))

---------------------------------------------------------------------------
-- Arcane Mage (Icy Veins' Forever guide): the leveling round of Arcane Blast,
-- Missiles, Frost Nova and Fire Blast; mana back; conjuring; the level 60 rotation.
elseif SCENARIO == "mage" then
  local MAGE = {
    [133] = { name = "Fireball", cost = 30 }, [8407] = { name = "Frostbolt", cost = 80 }, [8412] = { name = "Fire Blast", cost = 115 },
    [8417] = { name = "Arcane Missiles", cost = 140 }, [865] = { name = "Frost Nova", cost = 55 },
    [400574] = { name = "Arcane Blast", cost = 60 }, [1326079] = { name = "Arcane Wrath", cost = 140 },
    [12051] = { name = "Evocation", cost = 0 }, [7301] = { name = "Frost Armor", cost = 60 },
    [1461] = { name = "Arcane Intellect", cost = 100 }, [5504] = { name = "Conjure Water", cost = 60 },
    [587] = { name = "Conjure Food", cost = 60 }, [5019] = { name = "Shoot", cost = 0 },
  }
  local function book(extra)
    local spells, list = {}, {}
    for id, sp in pairs(MAGE) do spells[id] = sp; list[#list + 1] = id end
    for id, sp in pairs(extra or {}) do spells[id] = sp; list[#list + 1] = id end
    return spells, list
  end
  local spells, list = book()
  M.player({ class = "MAGE", className = "Mage", level = 27, mana = 1000, maxMana = 1000, spells = spells, book = list,
    equipped = { [18] = 5240 }, talents = { 18, 0, 0 } })
  local ns = load()
  check("mage profile chosen", ns.C.profile.spec == "Arcane", ns.C.profile.spec)
  check("Arcane Blast found by name", ns.C.spells["Arcane Blast"] and ns.C.spells["Arcane Blast"].id == 400574)

  -- the guide's talent links: one point per level, talent spells where the milestones say
  local lv = ns.Engine.decodeBuild(ns.C.profile.builds[1].link, "MAGE", ns.TalentLinks)
  local at = function(level) return lv and lv[level - 9] and lv[level - 9].name end
  check("leveling link: Missile Barrage 15, Arcane Blast 20, Arcane Wrath 27", at(15) == "Missile Barrage" and at(20) == "Arcane Blast" and at(27) == "Arcane Wrath",
    tostring(at(15)) .. " " .. tostring(at(20)) .. " " .. tostring(at(27)))
  check("leveling link: Arcane Power 42, Pyroblast 57, Heating Up 58", at(42) == "Arcane Power" and at(57) == "Pyroblast" and at(58) == "Heating Up",
    tostring(at(42)) .. " " .. tostring(at(57)) .. " " .. tostring(at(58)))
  check("the leveling build is followed first", ns.C.buildsFor(ns.C.profile)[1].name:find("leveling", 1, true) ~= nil)

  local f = tick(ns)
  check("checklist: armor and Arcane Intellect", missing(ns):find("No armor") ~= nil and missing(ns):find("No Arcane Intellect") ~= nil, missing(ns))
  check("the armor icon is Frost Armor at 27", f.missing[1].spell == "Frost Armor", tostring(f.missing[1].spell))
  M.P.buffs = { ["Frost Armor"] = true, ["Arcane Intellect"] = true, ["Well Fed"] = true }
  M.fire("UNIT_AURA", "player")

  -- out of water and food: conjure, not buy
  M.P.bag = { { id = 2589, count = 12, class = 7, sub = 5, name = "Linen Cloth", min = 1 } }
  M.advance(3); tick(ns)
  local function rowHint(label)
    for _, r in ipairs(ns.Journey.frame.rows) do
      if r.shown and r.label.text == label then return rawget(r, "hint") or "" end
    end
  end
  check("out of water: cast Conjure Water, not buy", (rowHint("Out of water") or ""):find("^Cast Conjure Water") ~= nil, tostring(rowHint("Out of water")))
  check("out of food: cast Conjure Food", (rowHint("Out of food") or ""):find("^Cast Conjure Food") ~= nil, tostring(rowHint("Out of food")))
  M.P.bag = nil

  -- the pull: Frostbolt to slow, then the round
  target({ name = "Raptor", level = 26, hostile = true, guid = "Creature-27" })
  f = tick(ns)
  check("pull with Frostbolt", f.name.text == "Frostbolt", f.name.text)
  check("plan: Arcane Wrath, then the Blasts", nextText(f):find("^Arcane Wrath > Arcane Blast") ~= nil, nextText(f))
  cast(8407); M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(1.5); f = tick(ns)
  check("Arcane Wrath first in the fight", f.name.text == "Arcane Wrath", f.name.text)
  cast(1326079); M.P.cooldowns[1326079] = M.now + 60; M.advance(1.5); f = tick(ns)
  check("then Arcane Blast 1 of 3", f.name.text == "Arcane Blast" and f.why.text:find("1 of 3", 1, true) ~= nil, f.name.text .. " / " .. f.why.text)
  check("the chain shows the round", nextText(f):find("^Arcane Blast > Arcane Blast") ~= nil, nextText(f))
  check("the smart key leaves Frost Nova to its own key", not ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, { macro = function() return true end }).sequence:find("Frost Nova", 1, true))
  cast(400574); M.advance(1.5); f = tick(ns)
  check("Arcane Blast 2 of 3", f.name.text == "Arcane Blast" and f.why.text:find("2 of 3", 1, true) ~= nil, f.why.text)
  cast(400574); M.advance(1.5); cast(400574); M.advance(1.5); f = tick(ns)
  check("after three: Arcane Missiles", f.name.text == "Arcane Missiles", f.name.text)
  cast(8417); M.advance(5); f = tick(ns)
  check("then Frost Nova", f.name.text == "Frost Nova", f.name.text)
  cast(865); M.P.cooldowns[865] = M.now + 25; M.advance(1.5); f = tick(ns)
  check("then Fire Blast while the stacks drop", f.name.text == "Fire Blast", f.name.text)
  cast(8412); M.P.cooldowns[8412] = M.now + 8; M.advance(1.5); f = tick(ns)
  check("then the wand, not a fourth Blast", f.name.text == "Shoot", f.name.text)
  M.advance(15); f = tick(ns)
  check("stacks gone: a new round of Arcane Blast", f.name.text == "Arcane Blast" and f.why.text:find("1 of 3", 1, true) ~= nil, f.name.text .. " / " .. f.why.text)
  -- Missiles early (Missile Barrage lit it up): the round ends there
  cast(400574); M.advance(1.5); cast(8417); M.advance(3); f = tick(ns)
  check("Missiles cast early: no Blast until the stacks drop", f.name.text ~= "Arcane Blast", f.name.text)
  -- a new enemy while the stacks are up: no new round yet
  target({ name = "Raptor", level = 26, hostile = true, guid = "Creature-28" })
  f = tick(ns)
  check("new enemy, stacks still up: no Arcane Blast yet", f.name.text ~= "Arcane Blast", f.name.text)
  -- low mana: Evocation
  M.P.mana = 120; M.advance(1); f = tick(ns)
  check("low mana: Evocation", f.name.text == "Evocation", f.name.text)
  M.P.mana = 1000
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  target(nil)

  -- level 60, an elite: Arcane Power, then the Arcane Fire rotation
  spells, list = book({ [12042] = { name = "Arcane Power", cost = 0 }, [18809] = { name = "Pyroblast", cost = 440 },
    [10054] = { name = "Conjure Mana Ruby", cost = 1470 }, [1318827] = { name = "Mana Gems", cost = 0 },
    [22783] = { name = "Mage Armor", cost = 300 } })
  M.player({ class = "MAGE", className = "Mage", level = 60, mana = 5000, maxMana = 5000, spells = spells, book = list,
    equipped = { [18] = 5240 }, talents = { 31, 17, 3 } })
  M.P.buffs = { ["Mage Armor"] = true, ["Arcane Intellect"] = true, ["Well Fed"] = true }
  M.fire("PLAYER_LEVEL_UP", 60); M.fire("SPELLS_CHANGED"); M.advance(3)
  f = tick(ns)
  check("no gem in the bag: conjure one (journey tip)", journey(ns):find("No mana gem", 1, true) ~= nil, journey(ns))
  target({ name = "Lord", level = 60, hostile = true, elite = true, guid = "Creature-60" })
  f = tick(ns)
  check("60: pull with Pyroblast", f.name.text == "Pyroblast", f.name.text)
  cast(18809); M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(1.5); f = tick(ns)
  check("elite: Arcane Power first", f.name.text == "Arcane Power", f.name.text)
  cast(12042); M.P.cooldowns[12042] = M.now + 180; M.advance(1.5); f = tick(ns)
  check("then Arcane Wrath", f.name.text == "Arcane Wrath", f.name.text)
  cast(1326079); M.P.cooldowns[1326079] = M.now + 60; M.advance(1.5); f = tick(ns)
  check("then Fire Blast for Heating Up", f.name.text == "Fire Blast" and f.why.text:find("Heating Up", 1, true) ~= nil, f.name.text .. " / " .. f.why.text)
  cast(8412); M.P.cooldowns[8412] = M.now + 8; M.advance(1.5); f = tick(ns)
  check("then Arcane Blast: keep 4 stacks", f.name.text == "Arcane Blast" and f.why.text:find("4 stacks", 1, true) ~= nil, f.name.text .. " / " .. f.why.text)
  for _ = 1, 4 do cast(400574); M.advance(1.5) end
  f = tick(ns)
  check("still Arcane Blast after four (no Missiles without the glow)", f.name.text == "Arcane Blast", f.name.text)
  M.P.cooldowns[8412] = nil; cast(8412); M.P.cooldowns[8412] = M.now + 8; M.advance(1.5); f = tick(ns)
  check("two Fire Blasts: Pyroblast", f.name.text == "Pyroblast", f.name.text)
  M.P.mana = 100; M.advance(1); f = tick(ns)
  check("low mana, no gem in the bags: Evocation, not the gem", f.name.text == "Evocation", f.name.text)
  M.P.items[8008] = 1; M.advance(1); f = tick(ns)
  check("low mana with a Mana Ruby: the gem first", f.name.text == "Mana Gems", f.name.text)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
  check("no tick error", ns.C.lastError == nil, ns.C.lastError)

---------------------------------------------------------------------------
-- Retribution Paladin (Icy Veins' Forever guide): the Crusader mark, the damage Seal
-- counted from your casts, Judgement and Holy Strike, Exorcism on Undead, Hammer of
-- Wrath only when the game allows it, Seal of Wisdom on low mana, and the Unsealed
-- Wrath Seal switching by weapon speed.
elseif SCENARIO == "paladin" then
  local PAL = {
    [20289] = { name = "Seal of Righteousness", cost = 80 }, [20915] = { name = "Seal of Command", cost = 90 },
    [20305] = { name = "Seal of the Crusader", cost = 100 }, [20271] = { name = "Judgement", cost = 30 },
    [680] = { name = "Holy Strike", cost = 30 }, [20116] = { name = "Consecration", cost = 300 },
    [5614] = { name = "Exorcism", cost = 200 }, [5588] = { name = "Hammer of Justice", cost = 60 },
    [20217] = { name = "Blessing of Kings", cost = 80 }, [10291] = { name = "Devotion Aura", cost = 0 },
    [1042] = { name = "Holy Light", cost = 300 }, [20066] = { name = "Repentance", cost = 60 },
  }
  local function book(extra)
    local spells, list = {}, {}
    for id, sp in pairs(PAL) do spells[id] = sp; list[#list + 1] = id end
    for id, sp in pairs(extra or {}) do spells[id] = sp; list[#list + 1] = id end
    return spells, list
  end
  local spells, list = book()
  M.player({ class = "PALADIN", className = "Paladin", level = 34, mana = 1000, maxMana = 1000, spells = spells, book = list,
    talents = { 0, 0, 24 } })
  M.P.swingSpeed = 3.6
  local ns = load()
  check("paladin profile chosen", ns.C.profile.spec == "Retribution", ns.C.profile.spec)
  check("Holy Light found by name", ns.C.spells["Holy Light"] and ns.C.spells["Holy Light"].id == 1042)

  local lv = ns.Engine.decodeBuild(ns.C.profile.builds[1].link, "PALADIN", ns.TalentLinks)
  local at = function(level) return lv and lv[level - 9] and lv[level - 9].name end
  check("leveling link: Seal of Command 22, Repentance 33, Unsealed Wrath 40",
    at(22) == "Seal of Command" and at(33) == "Repentance" and at(40) == "Unsealed Wrath",
    tostring(at(22)) .. " " .. tostring(at(33)) .. " " .. tostring(at(40)))
  local shock = ns.Engine.decodeBuild(ns.C.profile.builds[3].link, "PALADIN", ns.TalentLinks)
  check("the Shockadin link takes Holy Shock", shock and shock[#shock].name == "Holy Shock", shock and shock[#shock].name)

  local f = tick(ns)
  check("checklist: a Blessing and an Aura", missing(ns):find("No Blessing") ~= nil and missing(ns):find("No Aura") ~= nil, missing(ns))
  M.P.buffs = { ["Blessing of Kings"] = true, ["Devotion Aura"] = true, ["Well Fed"] = true }
  M.fire("UNIT_AURA", "player"); M.advance(1)

  -- a Beast: Seal of the Crusader, Judgement to mark it, then Seal of Command
  target({ name = "Boar", level = 33, hostile = true, guid = "Creature-34", kind = "Beast" })
  f = tick(ns)
  check("pull: Seal of the Crusader", f.name.text == "Seal of the Crusader", f.name.text)
  check("plan: Judgement, then Seal of Command", nextText(f):find("^Judgement > Seal of Command") ~= nil, nextText(f))
  check("no Exorcism on a Beast", not nextText(f):find("Exorcism", 1, true), nextText(f))
  cast(20305); M.advance(2); f = tick(ns)
  check("Seal of the Crusader up out of the fight: open with Judgement", f.name.text == "Judgement", f.name.text)
  check("out of reach: run in first", f.why.text:find("run in", 1, true) ~= nil, f.why.text)
  M.P.target.inMelee = true; M.advance(0.1); f = tick(ns)
  check("in reach (Forever's swing range check): Judgement now", f.why.text:find("In reach", 1, true) ~= nil, f.why.text)
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(0.5); f = tick(ns)
  check("in the fight: Judgement marks the enemy", f.name.text == "Judgement" and f.why.text:find("mark", 1, true) ~= nil, f.name.text .. " / " .. f.why.text)
  cast(20271); M.P.cooldowns[20271] = M.now + 10; M.advance(1); f = tick(ns)
  check("then Seal of Command (slow weapon)", f.name.text == "Seal of Command" and f.why.text:find("marked", 1, true) ~= nil, f.name.text .. " / " .. f.why.text)
  cast(20915); M.advance(1.5); f = tick(ns)
  check("then Holy Strike", f.name.text == "Holy Strike", f.name.text)
  cast(680); M.P.cooldowns[680] = M.now + 10; M.advance(1.5); f = tick(ns)
  check("mana high, one enemy: Consecration after Judgement and Holy Strike", f.name.text == "Consecration", f.name.text)
  cast(20116); M.P.cooldowns[20116] = M.now + 8; M.advance(1.5); f = tick(ns)
  check("all on cooldown: keep hitting", f.name.text == "Melee", f.name.text)
  check("no Seal of the Crusader again on a marked enemy", not nextText(f):find("Crusader", 1, true), nextText(f))
  M.advance(10); f = tick(ns)
  check("Judgement back: Judgement, not a new Seal yet", f.name.text == "Judgement", f.name.text)
  cast(20271); M.P.cooldowns[20271] = M.now + 10; M.advance(13); f = tick(ns)   -- the Seal is 27.5 s old
  check("Seal of Command about to run out: cast it again", f.name.text == "Seal of Command" and f.why.text:find("runs out", 1, true) ~= nil,
    f.name.text .. " / " .. f.why.text)
  check("the smart key leaves Exorcism and Hammer of Wrath to their own keys",
    not ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, { macro = function() return true end }).sequence:find("Exorcism", 1, true))
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  target(nil)

  -- an Undead: pull with Exorcism, and Exorcism in the fight
  M.P.cooldowns = {}; M.P.mana = 1000
  M.advance(31)
  target({ name = "Skeleton", level = 33, hostile = true, guid = "Creature-35", kind = "Undead" })
  f = tick(ns)
  check("an Undead: pull with Exorcism", f.name.text == "Exorcism", f.name.text)
  cast(5614); M.P.cooldowns[5614] = M.now + 15
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(1.5)
  for _, id in ipairs({ 20305, 20271, 20915, 680 }) do cast(id); M.P.cooldowns[id] = M.now + 10; M.advance(1.5) end
  M.advance(9); M.P.cooldowns[5614] = nil; M.P.cooldowns[20271] = M.now + 5; M.P.cooldowns[680] = M.now + 5; M.P.cooldowns[20116] = M.now + 5; f = tick(ns)
  check("its type hidden in the fight: the coach remembers it, Exorcism comes back", f.name.text == "Exorcism", f.name.text)
  check("the macro: Repentance and Judgement together", (function()
    for _, m in ipairs(ns.Engine.macros(ns.C.profile, ns.C.lastState)) do
      if m.name == "CC Repent" then return m.body:find("/cast Repentance\n/cast Judgement", 1, true) ~= nil end
    end
  end)() == true)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  target(nil)

  -- level 44: Unsealed Wrath (switch Seals by weapon speed), Hammer of Wrath, Seal of Wisdom
  spells, list = book({ [24275] = { name = "Hammer of Wrath", cost = 300 }, [20166] = { name = "Seal of Wisdom", cost = 120 } })
  M.player({ class = "PALADIN", className = "Paladin", level = 44, mana = 2000, maxMana = 2000, spells = spells, book = list,
    talents = { 0, 0, 34 } })
  M.P.swingSpeed = 3.6
  M.P.unusable = { [24275] = true }   -- the enemy is above 20% health
  M.P.buffs = { ["Blessing of Kings"] = true, ["Devotion Aura"] = true, ["Well Fed"] = true }
  M.fire("PLAYER_LEVEL_UP", 44); M.fire("SPELLS_CHANGED"); M.advance(31)
  target({ name = "Ogre", level = 43, hostile = true, guid = "Creature-44", kind = "Giant" })
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  for _, id in ipairs({ 20305, 20271 }) do cast(id); M.advance(1.5) end
  M.P.cooldowns[20271] = M.now + 10
  f = tick(ns)
  check("44: no Hammer of Wrath while the game says no", f.name.text ~= "Hammer of Wrath" and not nextText(f):find("Hammer of Wrath", 1, true),
    f.name.text .. " > " .. nextText(f))
  check("slow weapon: Seal of Command first", f.name.text == "Seal of Command", f.name.text)
  cast(20915); M.advance(1.5); cast(680); M.P.cooldowns[680] = M.now + 10; M.advance(9.5); f = tick(ns)
  check("three swings with Command: switch to Righteousness", f.name.text == "Seal of Righteousness" and f.why.text:find("Switch", 1, true) ~= nil,
    f.name.text .. " / " .. f.why.text)
  cast(20289); M.advance(3.7); f = tick(ns)
  check("one swing with Righteousness: back to Command", f.name.text == "Seal of Command", f.name.text)
  M.P.unusable = nil; M.advance(0.1); f = tick(ns)
  check("below 20%: Hammer of Wrath first", f.name.text == "Hammer of Wrath", f.name.text)
  M.P.unusable = { [24275] = true }
  -- mana runs low (read between two pulls: in a fight the game hides it)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.P.mana = 400; M.advance(1); tick(ns)
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(0.5); f = tick(ns)
  check("mana low: Seal of Wisdom", f.name.text == "Seal of Wisdom", f.name.text .. " / " .. f.why.text)
  cast(20166); M.advance(1.5); f = tick(ns)
  check("Seal of Wisdom up: no switching back while mana is low", not f.name.text:find("^Seal of"), f.name.text)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  target(nil)

  -- Seal of the Crusader makes you swing 40% faster: that reading is not the weapon's speed
  M.P.swingSpeed = 3.6 * 0.6; M.fire("SPELLS_CHANGED"); M.advance(2)
  check("a haste buff does not make a slow weapon fast", ns.C.swingSpeed == 3.6, tostring(ns.C.swingSpeed))
  -- Forever's swing timer: count real swings, not the clock
  M.P.mana = 2000; M.P.cooldowns = {}
  M.advance(31); tick(ns)
  target({ name = "Ogre", level = 43, hostile = true, guid = "Creature-46", kind = "Giant" })
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  for _, id in ipairs({ 20305, 20271 }) do cast(id); M.advance(1.5) end
  M.P.cooldowns[20271] = M.now + 20; M.P.cooldowns[680] = M.now + 20
  cast(20915); M.advance(0.5)
  M.fire("PLAYER_SWING", 3.6, 0); M.advance(1); M.fire("PLAYER_SWING", 3.6, 0); M.advance(12); f = tick(ns)
  check("two real swings with Command, though 13 s went by: keep Command", f.name.text ~= "Seal of Righteousness", f.name.text)
  M.fire("PLAYER_SWING", 3.6, 0); M.advance(0.1); f = tick(ns)
  check("the third swing: switch to Righteousness", f.name.text == "Seal of Righteousness", f.name.text)
  M.fire("PLAYER_SWING", 2.0, 2); M.advance(0.1)
  check("a ranged swing does not count as a melee one", ns.C.tracker:swingsSince("Seal of Command", M.now) == 3)
  -- the game reports the Seal removed (an aura update in the fight): cast it again
  cast(20289); M.advance(1); f = tick(ns)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  M.P.buffs = { ["Blessing of Kings"] = true, ["Devotion Aura"] = true, ["Seal of Righteousness"] = true }
  M.fire("UNIT_AURA", "player"); M.advance(1.5); tick(ns)
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(0.5); f = tick(ns)
  check("Seal of Righteousness up: not cast again yet", f.name.text ~= "Seal of Righteousness" or f.why.text:find("Switch", 1, true) ~= nil, f.name.text)
  M.fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { M.auraId("Seal of Righteousness") } }); M.advance(0.1); f = tick(ns)
  check("the game says it fell off: a Seal again", f.name.text:find("^Seal of") ~= nil and f.why.text:find("Switch", 1, true) == nil,
    f.name.text .. " / " .. f.why.text)
  check("/coach check counts the buff seen falling off", ns.C.dropsSeen == 1, tostring(ns.C.dropsSeen))
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  target(nil)

  -- a fast weapon: three swings with Righteousness, one with Command
  M.P.mana = 2000; M.P.swingSpeed = 2.4; M.P.cooldowns = {}; M.P.equipped[16] = 12345
  M.fire("PLAYER_EQUIPMENT_CHANGED"); M.advance(31); tick(ns)
  check("a new weapon: its own speed", ns.C.swingSpeed == 2.4, tostring(ns.C.swingSpeed))
  target({ name = "Ogre", level = 43, hostile = true, guid = "Creature-45", kind = "Giant" })
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  for _, id in ipairs({ 20305, 20271 }) do cast(id); M.advance(1.5) end
  M.P.cooldowns[20271] = M.now + 10
  f = tick(ns)
  check("fast weapon: Seal of Righteousness first", f.name.text == "Seal of Righteousness", f.name.text)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1)
  check("after the fight: one goal, the first tip", ns.C.lastReport and ns.C.lastReport.goal == ns.C.lastReport.tips[1],
    ns.C.lastReport and tostring(ns.C.lastReport.goal))

  -- your race's damage cooldown on the ring (an Orc would have Blood Fury): first on an elite, never on the smart key
  spells, list = book({ [24275] = { name = "Hammer of Wrath", cost = 300 }, [20166] = { name = "Seal of Wisdom", cost = 120 },
    [20572] = { name = "Blood Fury", cost = 0 } })
  M.player({ class = "PALADIN", className = "Paladin", level = 44, mana = 2000, maxMana = 2000, spells = spells, book = list,
    talents = { 0, 0, 34 } })
  M.P.unusable = { [24275] = true }
  M.P.buffs = { ["Blessing of Kings"] = true, ["Devotion Aura"] = true, ["Well Fed"] = true }
  M.fire("SPELLS_CHANGED"); M.advance(31); tick(ns)
  target({ name = "Ogre Boss", level = 45, hostile = true, elite = true, guid = "Creature-47", kind = "Giant" })
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true; M.advance(0.5); f = tick(ns)
  check("an elite: Blood Fury first", f.name.text == "Blood Fury", f.name.text .. " / " .. f.why.text)
  check("Blood Fury keeps its own key", not ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, { macro = function() return true end }).sequence:find("Blood Fury", 1, true))
  M.P.group = true; M.advance(0.1); f = tick(ns)
  check("in a group: Blood Fury first too", f.name.text == "Blood Fury", f.name.text)
  local pull
  for _, m in ipairs(ns.Engine.macros(ns.C.profile, ns.C.lastState)) do if m.name == "CC Pull" then pull = m.body end end
  check("never in the CC Pull macro (its cooldown would stop the sequence)", pull ~= nil and not pull:find("Blood Fury", 1, true), tostring(pull))
  M.P.group = nil
  -- the report: a resist note is about the enemy, so it is never the goal
  local r = ns.Engine.report(ns.C.profile, { duration = 20, casts = { { name = "Judgement", count = 8, mana = 0 } },
    castCount = { Judgement = 8 }, spent = 0, spentBy = {}, missed = 3, missedBy = {}, targets = 1 }, ns.C.lastState)
  check("report: the resist note is a note", r.note and r.note:find("resisted", 1, true) ~= nil, tostring(r.note))
  check("report: the goal is about your play (Holy Strike unused)", r.goal and r.goal:find("Holy Strike", 1, true) ~= nil, tostring(r.goal))
  cast(20572); M.P.cooldowns[20572] = M.now + 120; M.advance(1.5); f = tick(ns)
  check("then not again while it cools down", f.name.text ~= "Blood Fury", f.name.text)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  target(nil)
  check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
  check("no tick error", ns.C.lastError == nil, ns.C.lastError)

---------------------------------------------------------------------------
elseif SCENARIO == "template" then
  M.player({ class = "MAGE", className = "Mage", level = 12, mana = 400, maxMana = 400,
    spells = { [116] = { name = "Frostbolt", cost = 25 }, [205] = { name = "Frostbolt", cost = 35 },
      [2136] = { name = "Fire Blast", cost = 40 }, [168] = { name = "Frost Armor", cost = 60 }, [5019] = { name = "Shoot", cost = 0 } },
    book = { 116, 205, 2136, 168, 5019 }, equipped = { [18] = 1 }, talents = { 0, 0, 4 } })
  local ns = load("docs/ProfileTemplate.lua")
  check("template profile loads and is picked", ns.C.profile.spec == "Frost", ns.C.profile.spec)
  target({ name = "Murloc", level = 11, hostile = true, guid = "Creature-4" })
  M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
  local f = tick(ns)
  check("template priority works", f.name.text == "Fire Blast", f.name.text)
  check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))

---------------------------------------------------------------------------
elseif SCENARIO == "warrior" then
  M.player({ class = "WARRIOR", className = "Warrior", level = 8, powerType = 1, mana = 0, maxMana = 0,
    spells = { [78] = { name = "Heroic Strike", cost = 0 } }, book = { 78 } })
  Settings = nil   -- a client without the Settings system: the addon must still run
  local ns = load()
  check("runs without a settings screen", ns.C.optionsReady == false and ClassCoachDB.showCoach == true)
  SlashCmdList.CLASSCOACH("")
  check("generic profile", ns.C.profile.class == "ANY", ns.C.profile.class)
  local f = tick(ns)
  check("no mana bar for rage users", ns.C.usesMana == false)
  target({ name = "Wolf", level = 7, hostile = true, guid = "Creature-3" })
  M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  M.advance(5); f = tick(ns); cast(78); M.advance(5)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(0.5)
  check("report for any class", ns.C.lastReport ~= nil)
  check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
  check("no tick error", ns.C.lastError == nil, ns.C.lastError)
---------------------------------------------------------------------------
-- The game's action bars: reset to the coach's layout and undo, potions, and
-- the promise that the addon never changes a frame of the game
---------------------------------------------------------------------------
elseif SCENARIO == "bars" then
  local function warlock()
    M.player({ class = "WARLOCK", className = "Warlock", level = 13, mana = 300, maxMana = 300,
      spells = {
        [686] = { name = "Shadow Bolt", cost = 25 }, [348] = { name = "Immolate", cost = 25 },
        [172] = { name = "Corruption", cost = 35, text = "Corrupts the target, causing 40 Shadow damage over 12 sec." },
        [980] = { name = "Bane of Agony", cost = 25 }, [1454] = { name = "Life Tap", cost = 0 }, [5782] = { name = "Fear", cost = 30 },
        [687] = { name = "Demon Skin", cost = 50 }, [688] = { name = "Summon Imp", cost = 60 }, [5019] = { name = "Shoot", cost = 0 },
      },
      book = { 686, 348, 172, 980, 1454, 5782, 687, 688, 5019 }, equipped = { [18] = 11287 }, talents = { 3, 0, 0 },
      pet = { family = "Imp" },
      -- a player's own mix: a spell on the wrong button, a duplicate, a macro of their own, a mount, leftovers on bar 2 and 3
      actions = { [1] = 980, [3] = 172, [5] = 172, [9] = { macro = "MyOwn" }, [12] = { mount = 4 }, [61] = 687, [66] = 348, [50] = 5782, [25] = 686 },
      bindings = { ACTIONBUTTON1 = "1", ACTIONBUTTON7 = "7", ACTIONBUTTON8 = "8" },
    })
    M.P.buffs = { ["Demon Skin"] = true, ["Well Fed"] = true }
    M.P.professions = { { name = "Tailoring", skill = 50, max = 75 }, { name = "Enchanting", skill = 4, max = 75 }, { name = "First Aid", skill = 20, max = 75 } }
  end
  warlock()
  CreateMacro("MyOwn", "INV_MISC_QUESTIONMARK", "/dance")
  -- the fake client only knows spells, macros and items on a button: teach it "something else", like a mount
  local realInfo = GetActionInfo
  GetActionInfo = function(slot)
    local a = M.P.actions[slot]
    if type(a) == "table" and a.mount then return "summonmount", a.mount end
    return realInfo(slot)
  end
  local ns = load()
  local f = tick(ns)
  M.advance(3); tick(ns)
  local A = M.P.actions
  local function on(slot) local a = A[slot]; return type(a) == "table" and (a.macro or (a.item and ("item:" .. a.item)) or "other") or a end

  -- 1. The promise itself: the fake client's bars cannot be changed without the tests knowing
  local ok = pcall(function() ActionButton1:Hide() end)
  check("the test client refuses any change to a bar of the game and writes it down", not ok and #M.violations == 1 and M.violations[1]:find("ActionButton1:Hide") ~= nil,
    tostring(M.violations[1]))
  pcall(function() MainActionBar.alpha = 0 end); pcall(function() UIParent:SetScale(2) end); pcall(function() MultiBarBottomLeft:SetPoint("CENTER") end)
  pcall(function() RegisterStateDriver(MainActionBar, "visibility", "hide") end)
  check("also a written field, UIParent, and a state driver on a frame of the game", #M.violations == 5, #M.violations)
  M.violations = {}

  -- The same promise, read from the source: none of the calls that are known to upset the game's bars
  -- (hooking the game's functions, opening its settings or panels, reaching for its bar frames or its layout manager)
  local HAZARDS = { "hooksecurefunc", "OpenToCategory", "ShowUIPanel", "HideUIPanel", "EditModeManagerFrame", "ActionBarController", "SetOverrideBinding",
    "UIParent:Hide", "UIParent:SetScale", "UIParent:SetAlpha", "MainMenuBar[:%.]", "MainActionBar[:%.]", "MultiBar%w*[:%.]", "StatusTrackingBarManager", "PetActionBar",
    "SetFrameStrata%(\"TOOLTIP\"%)", "SetFrameStrata%(\"FULLSCREEN" }
  local toc, hazards = io.open(ROOT .. "/ClassCoach/ClassCoach.toc"):read("*a"), {}
  for line in toc:gmatch("[^\r\n]+") do
    if line:match("%.lua%s*$") then
      local file = line:gsub("\\", "/"):gsub("%s+$", "")
      local src = io.open(ROOT .. "/ClassCoach/" .. file):read("*a"):gsub("%-%-[^\n]*", "")   -- comments may name them
      for _, pattern in ipairs(HAZARDS) do
        if src:find(pattern) then hazards[#hazards + 1] = file .. ": " .. pattern end
      end
    end
  end
  check("the source holds none of the calls known to upset the game's bars", #hazards == 0, table.concat(hazards, "; "))

  -- 2. Reset: the three bars become exactly the coach's layout
  SlashCmdList.CLASSCOACH("bar preview")
  check("preview changes nothing", A[1] == 980 and A[5] == 172 and on(9) == "MyOwn")
  SlashCmdList.CLASSCOACH("bar reset")
  check("fight bar: the spells you have, side by side from button 1, with no gap for Drain Life or Drain Soul", barRow(1) == "CC Pull CC Wand 686 980 1454 172 348", barRow(1))
  check("fight bar: what the layout does not use is gone (the duplicate, the macro of your own, the mount)", A[8] == nil and A[9] == nil and A[12] == nil and A[10] == nil,
    tostring(A[9]) .. "/" .. tostring(A[12]))
  check("react bar: Fear on its button, the leftovers gone", A[61] == 5782 and A[66] == nil, tostring(A[61]) .. "/" .. tostring(A[66]))
  check("prepare bar: armor and demon on their buttons, the misplaced Fear gone", A[49] == 687 and A[50] ~= 5782, tostring(A[49]) .. "/" .. tostring(A[50]))
  check("a bar the layout does not use is not touched", A[25] == 686)
  local plan = ns.C.barPlan(ns.C.lastState)
  local exact = true
  for group, first in pairs({ fight = 1, react = 61, prep = 49 }) do
    local want = {}
    for _, e in ipairs(plan[group]) do if e.index then want[e.index] = e end end
    for i = 1, 12 do
      local e, a = want[i], A[first + i - 1]
      local same = (e == nil and a == nil) or (e ~= nil and (a == e.spell or (type(a) == "table" and (a.macro == e.macro and a.macro ~= nil or a.item == e.item and a.item ~= nil))))
      if not same then exact = false end
    end
  end
  check("button for button, the three bars are the plan and nothing else", exact)
  local backup = ClassCoachCharDB.barBackup
  check("what was there is remembered for undo", backup and backup.slots[1].spell == 980 and backup.slots[9].macro == "MyOwn" and backup.slots[12].other == "summonmount"
    and backup.slots[2] == false and backup.slots[25] == nil)
  SlashCmdList.CLASSCOACH("bar reset")
  check("a second reset changes nothing and keeps the layout", barRow(1) == "CC Pull CC Wand 686 980 1454 172 348" and A[61] == 5782, barRow(1))

  -- 3. Undo
  ClassCoachCharDB.barBackup = backup   -- the first reset's memory, as if you undo right away
  SlashCmdList.CLASSCOACH("bar undo")
  check("undo puts spells and macros back where they were and empties what was empty", A[1] == 980 and A[3] == 172 and A[5] == 172 and on(9) == "MyOwn"
    and A[2] == nil and A[4] == nil and A[61] == 687 and A[66] == 348 and A[50] == 5782, tostring(A[1]) .. "/" .. tostring(on(9)) .. "/" .. tostring(A[2]))
  check("the mount could not be put back, and the addon says so honestly", A[12] == nil and ClassCoachCharDB.barBackup == nil)
  SlashCmdList.CLASSCOACH("bar undo")
  check("nothing to undo twice", A[1] == 980)

  -- 4. Not in a fight, and never by accident
  M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED")
  local before = on(1)
  SlashCmdList.CLASSCOACH("bar reset"); SlashCmdList.CLASSCOACH("bar undo")
  check("in a fight the bars are left alone", on(1) == before and ClassCoachCharDB.barBackup == nil and errors() == 0)
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); tick(ns)
  ClassCoachCharDB.barBackup = "junk"; SlashCmdList.CLASSCOACH("bar undo")
  ClassCoachCharDB.barBackup = { slots = { [999] = { spell = 1 }, junk = true, [3] = "x" } }; SlashCmdList.CLASSCOACH("bar undo")
  check("a damaged memory of the old bars does no harm", errors() == 0 and A[3] == 172)
  M.P.bars = { false, true }
  A[61] = 348
  SlashCmdList.CLASSCOACH("bar reset")
  check("a bar that is switched off is left alone, not emptied blindly", A[61] == 348 and on(1) == "CC Pull")
  M.P.bars = nil

  -- 5. Potions: found in your bags, on the react bar, and asked for when you have none
  M.P.bag = { { id = 2589, count = 12, class = 7, sub = 5, name = "Linen Cloth", min = 1 } }
  M.fire("BAG_UPDATE_DELAYED"); M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns); M.advance(3); tick(ns)
  local potionHint = ""
  for _, r in ipairs(ns.Journey.frame.rows) do if rawget(r, "title") == "No healing potion" then potionHint = rawget(r, "hint") end end
  check("level 13 with no potion: the journey list says so, and how to get one", journey(ns):find("No healing potion", 1, true) ~= nil
    and potionHint:find("First Aid makes them in Forever from skill 55 (yours is 20)", 1, true) ~= nil and potionHint:find("works in a fight", 1, true) ~= nil, potionHint)
  check("no bandages with First Aid learned: said too", journey(ns):find("No bandages", 1, true) ~= nil)
  check("a Warlock has Life Tap: no mana potion line", not journey(ns):find("No mana potion", 1, true))
  M.P.bag = {
    { id = 118, count = 3, class = 0, sub = 1, name = "Minor Healing Potion", min = 1 },
    { id = 858, count = 2, class = 0, sub = 1, name = "Lesser Healing Potion", min = 3 },
    { id = 929, count = 1, class = 0, sub = 1, name = "Healing Potion", min = 12 },
    { id = 1710, count = 1, class = 0, sub = 1, name = "Greater Healing Potion", min = 21 },
    { id = 990001, count = 4, class = 0, sub = 1, name = "Minor Discolored Healing Potion", min = 1 },
    { id = 2455, count = 5, class = 0, sub = 1, name = "Minor Mana Potion", min = 5 },
    { id = 1251, count = 6, class = 0, sub = 7, name = "Linen Bandage", min = 1 },
  }
  M.fire("BAG_UPDATE_DELAYED"); M.advance(3); tick(ns); M.advance(3); tick(ns)
  local sup = ns.API.supplies(13)
  check("the strongest healing potion you can use at your level", sup.best.healingpotion.id == 929 and sup.best.manapotion.id == 2455 and sup.kindOf[118] == "healingpotion",
    tostring(sup.best.healingpotion and sup.best.healingpotion.name))
  check("Alchemy's Discolored potions heal at a price: not counted", sup.kindOf[990001] == nil)
  check("with a potion and bandages the lines are gone", not journey(ns):find("No healing potion", 1, true) and not journey(ns):find("No bandages", 1, true), journey(ns))
  SlashCmdList.CLASSCOACH("bar reset")
  check("the healing potion gets its own button on the react bar, right after Fear", barRow(61) == "5782 item:929", barRow(61))
  M.P.bag[3] = { id = 4306, count = 9, class = 7, sub = 5, name = "Silk Cloth", min = 1 }   -- drank it
  M.P.items = M.P.items or {}; M.P.items[929] = 0
  M.fire("BAG_UPDATE_DELAYED"); M.advance(3); tick(ns); M.advance(3); tick(ns)
  SlashCmdList.CLASSCOACH("bar")
  check("used up: the button moves to the next best one you carry", barRow(61) == "5782 item:858", barRow(61))

  -- 5b. Bars that follow what you know: no gaps, and nothing you press moves by itself
  SlashCmdList.CLASSCOACH("bar reset")
  local fightBefore = barRow(1)
  M.P.spells[689] = { name = "Drain Life", cost = 55 }; M.P.book[#M.P.book + 1] = 689; M.P.knownIds[689] = true
  M.fire("SPELLS_CHANGED"); M.advance(3); tick(ns); M.advance(3); tick(ns)
  check("learning a spell changes no bar by itself", barRow(1) == fightBefore and fightBefore == "CC Pull CC Wand 686 980 1454 172 348", barRow(1))
  M.printed = {}
  SlashCmdList.CLASSCOACH("bar")
  check("/coach bar: the new spell takes the first free button, and nothing you already press moves", barRow(1) == fightBefore .. " 689", barRow(1))
  check("...and you are told how to sort the bars", table.concat(M.printed, " | "):find("/coach bar reset sorts all three bars", 1, true) ~= nil, table.concat(M.printed, " | "))
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  SlashCmdList.CLASSCOACH("bar reset")
  check("/coach bar reset: Drain Life goes to its place in the order and the rest closes up", barRow(1) == "CC Pull CC Wand 686 980 1454 689 172 348", barRow(1))
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  -- a hole you made yourself is filled first: here Bane of Agony, which has a key lent by CC Pull
  A[4] = nil
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  SlashCmdList.CLASSCOACH("bar")
  check("a button you emptied is filled again before anything goes to the end", barRow(1) == "CC Pull CC Wand 686 980 1454 689 172 348", barRow(1))
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  -- the other way, for who wants a key to mean the same spell for good
  ClassCoachDB.barFixed = true
  SlashCmdList.CLASSCOACH("bar reset")
  check("fixed buttons: every spell on the button of its place in the list, with a gap for Drain Soul", barRow(1) == "CC Pull CC Wand 686 980 1454 689 - 172 348", barRow(1))
  check("fixed buttons: the react and prepare bars keep their gaps too", A[61] == 5782 and A[62] == nil and on(66) == "item:858" and A[49] == 687 and A[50] == nil and A[51] == 688 and on(59) == "item:1251",
    barRow(61) .. " / " .. barRow(49))
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  M.P.spells[1120] = { name = "Drain Soul", cost = 55 }; M.P.book[#M.P.book + 1] = 1120; M.P.knownIds[1120] = true
  M.fire("SPELLS_CHANGED"); M.advance(3); tick(ns); M.advance(3); tick(ns)
  SlashCmdList.CLASSCOACH("bar")
  check("fixed buttons: a new spell fills its own gap", barRow(1) == "CC Pull CC Wand 686 980 1454 689 1120 172 348", barRow(1))
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  -- back to the default from a layout with gaps: replace leaves nothing on a bar twice
  ClassCoachDB.barFixed = false
  SlashCmdList.CLASSCOACH("bar replace")
  check("/coach bar replace from a layout with gaps: closed up, nothing twice", barRow(61) == "5782 item:858" and barRow(49):find("^687 688 ") ~= nil and not barRow(49):find("-", 1, true),
    barRow(61) .. " / " .. barRow(49))
  local plan2, tidy = ns.C.barPlan(ns.C.lastState), true
  for _, entries in pairs(plan2) do
    for i, e in ipairs(entries) do if e.index ~= i then tidy = false end end
  end
  check("the plan itself numbers the buttons 1, 2, 3... on every bar", tidy)
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  M.P.bagSizes = { 6, 0, 0, 6 }
  ns.C.journey = nil; M.advance(3); tick(ns)
  check("an empty bag slot is pointed out", journey(ns):find("2 bag slots are empty", 1, true) ~= nil, journey(ns))
  M.P.bagSizes = nil
  SlashCmdList.CLASSCOACH("tips")
  check("/coach tips: ten habits, each one line", #ns.JourneyData.tips == 10)

  -- 6. The watcher: when the game's bars leave the screen, the addon notices and says what it saw
  M.advance(2); tick(ns)
  check("bars on screen: nothing to report", (ns.C.barsLost or 0) == 0 and ns.C.barsSeen == true)
  target({ name = "Gnoll", level = 9, hostile = true, guid = "Creature-80" }); M.advance(1); tick(ns)
  cast(980); M.advance(0.4); M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  M.fire("ADDON_ACTION_BLOCKED", "SomeOtherAddon", "MainActionBar:ClearAllPoints()")
  M.gameFrames.MainActionBar.points = 0; M.gameFrames.MainActionBar.shown = false
  local said = {}
  local realPrint = print
  print = function(text) said[#said + 1] = tostring(text) end
  M.advance(1.5); tick(ns); M.advance(1.5); tick(ns); M.advance(1.5); tick(ns)
  print = realPrint
  local all = table.concat(said, "\n")
  check("the main bar vanishing in a fight is noticed once", ns.C.barsLost == 1 and ns.C.barsGone ~= nil, tostring(ns.C.barsLost))
  check("it names the frame, what the game blamed, and how to get the bars back", all:find("MainActionBar is hidden", 1, true) ~= nil
    and all:find("SomeOtherAddon -> MainActionBar:ClearAllPoints()", 1, true) ~= nil and all:find("/reload", 1, true) ~= nil
    and select(2, all:gsub("left the screen", "")) == 1, all)
  check("noticing it changed nothing on the game's frames", #M.violations == 0, table.concat(M.violations, " | "))
  said = {}
  print = function(text) said[#said + 1] = tostring(text) end
  SlashCmdList.CLASSCOACH("bars")
  print = realPrint
  all = table.concat(said, "\n")
  check("/coach bars: each bar, the fight, and what the game blocked", all:find("main bar: NOT on screen: MainActionBar is hidden", 1, true) ~= nil
    and all:find("Action Bar 2: on screen", 1, true) ~= nil and all:find("in combat true", 1, true) ~= nil and all:find("SomeOtherAddon", 1, true) ~= nil, all)
  M.gameFrames.MainActionBar.shown = true; M.gameFrames.MainActionBar.points = 1
  M.advance(1.5); tick(ns)
  check("back on screen: the watcher is ready for a next time", ns.C.barsGone == nil and ns.C.barsLost == 1)
  M.gameFrames.MainActionBar.shown = true; M.gameFrames.MainActionBar.points = 0   -- shown, but its anchor was lost
  M.gameFrames.ActionButton1.shown = false
  M.advance(1.5); tick(ns)
  check("a button hidden on its own is told apart from a bar that lost its place", ns.C.barsLost == 2 and ns.C.barsGone.bars[1].why == "ActionButton1 is hidden", ns.C.barsGone and ns.C.barsGone.bars[1].why)
  M.gameFrames.ActionButton1.shown = true; M.gameFrames.MainActionBar.points = 1; M.advance(1.5); tick(ns)
  HasVehicleActionBar = function() return true end
  M.gameFrames.MainActionBar.shown = false; M.advance(1.5); tick(ns)
  check("a vehicle bar in their place is the game's doing: no alarm", ns.C.barsLost == 2)
  HasVehicleActionBar = nil
  M.gameFrames.MainActionBar.shown = true; M.advance(1.5); tick(ns)
  UIParent.shown = false; M.gameFrames.MainActionBar.shown = false; M.advance(1.5); tick(ns)
  check("hiding the whole interface yourself (Alt+Z): no alarm", ns.C.barsLost == 2)
  UIParent.shown = true; M.gameFrames.MainActionBar.shown = true
  ClassCoachDB.log = nil   -- the incidents above were written to the log on purpose
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); target(nil); M.advance(1); tick(ns)

  -- 7. A whole fight, a level up, the talent window, the demo and every command: still hands off
  for _, command in ipairs({ "check", "macros", "bar", "smart", "pages", "demo", "demo", "fonts", "fonts", "reset", "professions", "bars" }) do SlashCmdList.CLASSCOACH(command) end
  ClassCoachDB.barGlow = "sparkles"
  target({ name = "Gnoll", level = 9, hostile = true, guid = "Creature-81" }); M.advance(1); tick(ns)
  cast(980); M.advance(0.4); M.fire("PLAYER_REGEN_DISABLED"); M.P.combat = true
  for i = 1, 60 do
    M.advance(0.5); tick(ns)
    if i == 5 then cast(172) elseif i == 9 then cast(348) elseif i == 20 then M.P.page = 2 elseif i == 30 then M.P.page = 1 end
    if ns.BarGlow.holder and ns.BarGlow.holder.scripts.OnUpdate then ns.BarGlow.holder.scripts.OnUpdate(ns.BarGlow.holder, 0.1) end
  end
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1); target(nil)
  M.P.level = 14; M.fire("PLAYER_LEVEL_UP", 14); M.advance(2); tick(ns)
  M.talentWindow(true); M.advance(1); tick(ns); M.talentWindow(false); M.advance(1); tick(ns)

  -- Racials: each race gets its own on the right bar; other races keep the profile's next candidate
  local function barsFor(racials)
    local has = { macro = function() return true end, item = function() return nil end,
      book = function(name) return racials[name] or (name == "Hellfire" and 1949) or (name == "Ritual of Summoning" and 698) or nil end }
    local out = {}
    for _, fixed in ipairs({ false, true }) do
      local b = ns.Engine.bars(ns.C.profile, ns.C.lastState, has, fixed)
      local labels = {}
      for _, group in ipairs(ns.Engine.BAR_GROUPS) do
        for _, e in ipairs(b[group]) do labels[#labels + 1] = group .. ":" .. e.label .. "@" .. tostring(e.index) end
      end
      out[fixed and "fixed" or "packed"] = " " .. table.concat(labels, " ") .. " "
    end
    return out
  end
  local dwarf = barsFor({ ["Stoneform"] = 20594, ["Find Treasure"] = 2481 })
  check("dwarf: Stoneform on the react bar beside Hellfire, Find Treasure on the prep bar", dwarf.packed:find(" react:Stoneform@", 1, true) ~= nil
    and dwarf.packed:find(" prep:Find Treasure@", 1, true) ~= nil and dwarf.packed:find(" react:Hellfire@", 1, true) ~= nil, dwarf.packed)
  local troll = barsFor({ ["Berserking"] = 20554, ["Rapid Regeneration"] = 1260270 })
  check("troll: Berserking on the fight bar, Rapid Regeneration on prep", troll.packed:find(" fight:Berserking@", 1, true) ~= nil
    and troll.packed:find(" prep:Rapid Regeneration@", 1, true) ~= nil, troll.packed)
  local plain = barsFor({})
  check("a race without that racial keeps the profile's own button", plain.packed:find(" react:Hellfire@", 1, true) ~= nil
    and plain.packed:find(" prep:Ritual of Summoning@", 1, true) ~= nil, plain.packed)
  -- A racial no longer shares an entry with a spell, so it hides nothing and moves nothing.
  check("fixed buttons: the racial has its own slot, and Hellfire keeps its slot with or without it",
    dwarf.fixed:match(" react:Stoneform@(%d+) ") ~= nil
    and dwarf.fixed:match(" react:Stoneform@(%d+) ") ~= dwarf.fixed:match(" react:Hellfire@(%d+) ")
    and dwarf.fixed:match(" react:Hellfire@(%d+) ") == plain.fixed:match(" react:Hellfire@(%d+) "), dwarf.fixed .. " / " .. plain.fixed)
  check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
  check("no tick error", ns.C.lastError == nil, ns.C.lastError)

  -- 8. A macro lends its key only to the spells a plain press casts: not a
  -- modifier clause, not a /castsequence step, never by part of a name
  CreateMacro("CC Lend", "INV_MISC_QUESTIONMARK",
    "#showtooltip Life Tap\n/cast [mod:shift,@player] Shadow Bolt; [@player] Fear\n/castsequence reset=target Corruption, Immolate")
  ns.C.keys, ns.C.slots = { ["macro:CC Lend"] = "S1" }, { ["macro:CC Lend"] = 40 }
  ns.C.lendMacroKeys()
  local K = ns.C.keys
  check("lent to the plain /cast clause and the tooltip spell", K["Fear"] == "S1" and K["Life Tap"] == "S1" and ns.C.slots["Fear"] == 40,
    tostring(K["Fear"]) .. "/" .. tostring(K["Life Tap"]))
  check("not lent to a Shift clause nor to the steps of a cast sequence", K["Shadow Bolt"] == nil and K["Corruption"] == nil and K["Immolate"] == nil,
    tostring(K["Shadow Bolt"]) .. "/" .. tostring(K["Corruption"]))
  -- the player's own case: a CC Heal key must not show up on the Healing Wave step of the ring
  local realSpells = ns.C.spells
  ns.C.spells = setmetatable({ ["Healing Wave"] = { name = "Healing Wave" }, ["Lesser Healing Wave"] = { name = "Lesser Healing Wave" } },
    { __index = realSpells })
  CreateMacro("CC Heal", "INV_MISC_QUESTIONMARK", "#showtooltip\n/cast [@player] Lesser Healing Wave")
  ns.C.keys, ns.C.slots = { ["macro:CC Heal"] = "S1" }, { ["macro:CC Heal"] = 41 }
  ns.C.lendMacroKeys()
  check("CC Heal lends its key to Lesser Healing Wave, never to Healing Wave", ns.C.keys["Lesser Healing Wave"] == "S1"
    and ns.C.keys["Healing Wave"] == nil and ns.C.slots["Healing Wave"] == nil, tostring(ns.C.keys["Healing Wave"]))
  ns.C.spells = realSpells
  local heal = ns.Engine.macroCasts("/cast [mod:shift,@player] Healing Wave; [@player] Lesser Healing Wave")
  check("a whole name only: Healing Wave is not inside Lesser Healing Wave", heal["Lesser Healing Wave"] and not heal["Healing Wave"])
  local ranked = ns.Engine.macroCasts("#showtooltip\n/cast Lightning Bolt(Rank 1)\n/cast [nomod] !Shoot")
  check("a rank and a ! are not part of the name; [nomod] is a plain press", ranked["Lightning Bolt"] and ranked["Shoot"])
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)

  -- 9. A retired macro (keepOnly) is never made, but a copy you still have is rewritten
  local retired = { name = "CC Retired", keepOnly = true, body = function(s) return s:known("Shadow Bolt") and ("/cast " .. s.spells["Shadow Bolt"].name) or nil end }
  table.insert(ns.C.profile.macros, retired)
  M.printed = {}
  SlashCmdList.CLASSCOACH("macros")
  check("keepOnly: not created by /coach macros, and not listed", GetMacroIndexByName("CC Retired") == 0
    and not table.concat(M.printed, " | "):find("CC Retired", 1, true), table.concat(M.printed, " | "))
  ns.C.syncMacros(true)
  check("keepOnly: not created by the automatic update either", GetMacroIndexByName("CC Retired") == 0)
  CreateMacro("CC Retired", "INV_MISC_QUESTIONMARK", "/cast [mod:shift] Fear; Shadow Bolt")
  ns.C.macrosAt = nil
  ns.C.syncMacros(true)
  check("keepOnly: the copy you have becomes the plain spell", M.macros[GetMacroIndexByName("CC Retired")].body == "/cast Shadow Bolt",
    M.macros[GetMacroIndexByName("CC Retired")].body)
  table.remove(ns.C.profile.macros)

  -- 10. A full bar: the spell goes to a free button of another coach bar, never over something you use
  SlashCmdList.CLASSCOACH("bar reset")
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  for i = 1, 12 do A[i] = { macro = "MyOwn" } end
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  local reactBefore = barRow(61)
  M.printed = {}
  SlashCmdList.CLASSCOACH("bar")
  local said = table.concat(M.printed, " | ")
  local pullAt
  for i = 61, 72 do if type(A[i]) == "table" and A[i].macro == "CC Pull" then pullAt = i end end
  check("the main bar full: CC Pull goes to a free button of Action Bar 2", pullAt ~= nil and barRow(61):sub(1, #reactBefore) == reactBefore, barRow(61))
  check("...and you are told where it went", said:find("moved to a free button on Action Bar 2: CC Pull", 1, true) ~= nil, said)
  local mine = true
  for i = 1, 12 do if not (type(A[i]) == "table" and A[i].macro == "MyOwn") then mine = false end end
  check("...and nothing of yours was moved or overwritten", mine, barRow(1))
  -- the automatic fill: silent in chat, but what it left out is in the log
  SlashCmdList.CLASSCOACH("bar reset")
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  for i = 1, 12 do A[i] = { macro = "MyOwn" } end
  M.P.bars = { false, false }
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(61); tick(ns)
  ClassCoachDB.log = nil; M.printed = {}
  ns.C.barPaused = nil
  ns.C.setupBar(nil, true)
  local logged = table.concat(ClassCoachDB.log or {}, " || ")
  check("automatic fill: nothing in chat", #M.printed == 0, table.concat(M.printed, " | "))
  check("automatic fill: no room and switched-off bars go to the log", logged:find("no room for CC Pull", 1, true) ~= nil
    and logged:find("switched off, so left out", 1, true) ~= nil, logged)
  M.P.bars = nil; ClassCoachDB.log = nil
  -- the main bar and Action Bar 2 both full: the fight entries go on to Action Bar 3
  SlashCmdList.CLASSCOACH("bar reset")
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  for i = 1, 12 do A[i] = { macro = "MyOwn" } end
  for i = 61, 72 do A[i] = { macro = "MyOwn" } end
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  local held = {}
  for i = 1, 120 do if A[i] ~= nil then held[i] = A[i] end end
  local violationsBefore = #M.violations
  M.printed = {}
  SlashCmdList.CLASSCOACH("bar")
  said = table.concat(M.printed, " | ")
  local onThird
  for i = 49, 60 do if type(A[i]) == "table" and A[i].macro == "CC Pull" then onThird = i end end
  check("main bar and Action Bar 2 full: CC Pull goes to a free button of Action Bar 3", onThird ~= nil
    and said:find("moved to a free button on Action Bar 3: CC Pull", 1, true) ~= nil, barRow(49) .. " / " .. said)
  local kept = true
  for i, v in pairs(held) do if A[i] ~= v then kept = false end end
  check("...and every button that held something holds the same thing", kept)
  check("...and no frame of the game was changed", #M.violations == violationsBefore, table.concat(M.violations, " | "))

  -- 11. A bar has 12 buttons: an entry past the twelfth gets none of its own
  local long = { fight = {} }
  for i = 1, 14 do long.fight[i] = "book:Spell " .. i end
  local hasAll = { macro = function() return false end, item = function() return nil end, book = function(name) return 900000 + tonumber(name:match("%d+")) end }
  for _, fixedMode in ipairs({ false, true }) do
    local b = ns.Engine.bars({ bars = long, spells = {} }, ns.C.lastState, hasAll, fixedMode)
    check("an entry past button 12 has no button of its own (" .. (fixedMode and "fixed" or "packed") .. ")",
      #b.fight == 14 and b.fight[12].index == 12 and b.fight[13].index == nil and b.fight[14].index == nil)
  end
  -- ...and every bar command copes with it
  local realPlan = ns.C.barPlan
  ns.C.barPlan = function(s) return ns.Engine.bars({ bars = long, spells = {} }, s, hasAll, ClassCoachDB.barFixed) end
  for _, fixedMode in ipairs({ false, true }) do
    ClassCoachDB.barFixed = fixedMode
    for i = 1, 12 do A[i] = nil end
    A[3] = 686
    M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
    M.printed = {}
    for _, command in ipairs({ "bar preview", "bar", "bar replace", "bar reset" }) do SlashCmdList.CLASSCOACH("bar undo"); SlashCmdList.CLASSCOACH(command) end
    local said14 = table.concat(M.printed, " | ")
    check("14 entries on one bar: preview, fill, replace and reset run without an error (" .. (fixedMode and "fixed" or "packed") .. ")",
      errors() == 0 and ns.C.lastError == nil and A[12] == 900012 and A[13] ~= 900013, (ClassCoachDB.log and table.concat(ClassCoachDB.log, " || ") or "") .. said14)
  end
  -- replace with fixed buttons: an entry past the twelfth fills a gap and stays there
  local hasGap = { macro = function() return false end, item = function() return nil end,
    book = function(name) local n = tonumber(name:match("%d+")); return n ~= 5 and 900000 + n or nil end }
  ns.C.barPlan = function(s) return ns.Engine.bars({ bars = long, spells = {} }, s, hasGap, ClassCoachDB.barFixed) end
  ClassCoachDB.barFixed = true
  for i = 1, 12 do A[i] = nil end
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  M.printed = {}
  SlashCmdList.CLASSCOACH("bar replace")
  check("replace, fixed: the entry put on the free button 5 is still there afterwards", A[5] == 900013,
    tostring(A[5]) .. " | " .. table.concat(M.printed, " | "))
  ns.C.barPlan, ClassCoachDB.barFixed = realPlan, false
  -- an item that spilled to another bar is upgraded where it is, not copied again
  SlashCmdList.CLASSCOACH("bar reset")
  for i = 49, 60 do A[i] = { macro = "MyOwn" } end
  for i = 61, 72 do A[i] = { macro = "MyOwn" } end
  for i = 1, 12 do A[i] = nil end
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  local bandage = 1251
  local s = ns.C.lastState
  s.journey = s.journey or {}
  local realSupplies = s.journey.supplies
  s.journey.supplies = { kindOf = { [1251] = "bandage", [2581] = "bandage", [3530] = "bandage" }, best = {} }
  ns.C.barPlan = function() return { fight = {}, react = {}, prep = { { index = 10, label = "Bandage " .. bandage, item = bandage, kindOfItem = "bandage" } } } end
  for _, id in ipairs({ 1251, 2581, 3530 }) do
    bandage = id
    ns.C.keys = {}
    ns.C.barPaused = nil
    ns.C.setupBar(nil, true)
    M.advance(30)
  end
  local copies = {}
  for slot = 1, 72 do if type(A[slot]) == "table" and A[slot].item then copies[#copies + 1] = slot .. ":" .. A[slot].item end end
  check("a spilled bandage is upgraded on its button: one button, the best bandage", #copies == 1 and copies[1]:find(":3530$") ~= nil, table.concat(copies, ", "))
  s.journey.supplies, ns.C.barPlan = realSupplies, realPlan
  SlashCmdList.CLASSCOACH("bar reset")
  M.fire("ACTIONBAR_SLOT_CHANGED"); M.advance(3); tick(ns)
  check("no errors after the lending, retired macro and spill-over checks", errors() == 0 and ns.C.lastError == nil,
    (ClassCoachDB.log and table.concat(ClassCoachDB.log, " || ") or "") .. tostring(ns.C.lastError))

---------------------------------------------------------------------------
-- The ring: fonts, the cue, the lit bar button, click to cast, the demo
---------------------------------------------------------------------------
elseif SCENARIO == "focus" then
  local function warlock()
    M.player({ class = "WARLOCK", className = "Warlock", level = 12, mana = 300, maxMana = 300,
      spells = {
        [686] = { name = "Shadow Bolt", cost = 25 }, [348] = { name = "Immolate", cost = 25 },
        [172] = { name = "Corruption", cost = 35, text = "Corrupts the target, causing 40 Shadow damage over 12 sec." },
        [980] = { name = "Bane of Agony", cost = 25 }, [1454] = { name = "Life Tap", cost = 0 },
        [687] = { name = "Demon Skin", cost = 50 }, [688] = { name = "Summon Imp", cost = 60 }, [5019] = { name = "Shoot", cost = 0 },
      },
      book = { 686, 348, 172, 980, 1454, 687, 688, 5019 }, equipped = { [18] = 11287 }, talents = { 3, 0, 0 },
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
  local plainPage = ns.Window.show("Talents")
  ClassCoachDB.ownFonts = true; M.advance(2.1); f = tick(ns)
  local dressedPage = ns.Window.show("Talents")
  check("a page laid out before the typefaces changed is built again", dressedPage ~= plainPage and not plainPage.shown and dressedPage.shown)
  check("...and is not built again while nothing changed", ns.Window.show("Talents") == dressedPage)
  local tile = dressedPage.previews[1]
  check("the talent page's preview shows its highlight while in view", tile.glow.shown)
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
  check("/coach demo again stops it, and the hint goes", ns.C.demo == nil and not f.hint.shown)
  SlashCmdList.CLASSCOACH("check")
  check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
  check("no tick error", ns.C.lastError == nil, ns.C.lastError)

---------------------------------------------------------------------------
-- The settings window, the spellbook, the quiet coach, sharing settings, and
-- a plan that follows your mana on a client that hides it.
elseif SCENARIO == "ui" then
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
end

-- In every scenario: the addon never changed a frame of the game (see M.gameFrame in mock.lua).
check("the game's own bars and buttons were looked at, never changed", #M.violations == 0, table.concat(M.violations, " | "))

print_real(("%s: %d passed, %d failed"):format(SCENARIO, passed, failed))
return failed
