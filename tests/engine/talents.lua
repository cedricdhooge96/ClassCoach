-- Talent guidance: follow a guide's build from the talents you actually have,
-- and mark the next one in the game's own talent window.
local T = ...
local M, ROOT = T.M, T.ROOT
local check, load, tick, journeyNow, journey, errors = T.check, T.frozen, T.tick, T.journeyNow, T.journey, T.errors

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
check("settings saved before the numbering get every step", ran == 1 and old.stepsBefore == 0 and old.showCoach == false and old.opacity == 90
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
local function banner() return ns.Talents.shown and rawget(ns.Talents.holder.card, "text") or "(hidden)" end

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
  and ns.Talents.holder.card.title.text:find("Icy Veins: Wrack Build", 1, true) ~= nil, banner() .. " / " .. ns.Talents.holder.card.title.text)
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
ClassCoachDB.barGlow, ClassCoachDB.glowColor = "ants", "blue"; M.advance(1); tick(ns)
check("the talent has the look and colour you picked for the bars", holder.glow.style == "ants" and holder.glow.dashes[1].shown and holder.glow.colorKey == "blue")
ClassCoachDB.barGlow, ClassCoachDB.glowColor = "off", "gold"; M.advance(1); tick(ns)
check("the bars' own light turned off: the next talent still glows", holder.glow.style == "glow" and holder.glow.shown)
ClassCoachDB.barGlow = "glow"; M.advance(1); tick(ns)
local card = holder.card
check("the card sits beside the window, on the side with room", card.shown and card.where == "right", tostring(card.where))
local row1 = card.rows[1]
check("the card: the next point first, with its rank and the level the build takes it", row1.shown and row1.name.text == "Suppression"
  and row1.detail.text == "Ranks 1 to 5: now to level 15" and row1.icon.texture ~= nil, row1.name.text .. " / " .. row1.detail.text)
M.P.talentPoints = 0; M.fire("PLAYER_TALENT_UPDATE"); M.advance(3); tick(ns)
check("no point to spend: nothing says now, and the levels count from your next point", row1.detail.text == "Ranks 1 to 5, levels 12 to 16", row1.detail.text)
do
  local late = { next = 1, steps = {} }
  for i = 1, 4 do late.steps[i] = { name = "Late", node = 1, want = i, max = 5 } end
  local rows = ns.Engine.talentSchedule(late, 59, 5, 0)
  check("no point comes after 60: no row promises one", rows[1].toRank == 1 and rows[1].toLevel == 60 and #ns.Engine.talentSchedule(late, 60, 5, 0) == 0, rows[1].toLevel)
end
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
check("a number that is not on the list", table.concat(M.printed, " "):find("no build number 9", 1, true) ~= nil and ClassCoachCharDB.build == ns.Engine.buildId(ns.C.talentState.build))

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
check("talents unreadable: no marks, and the line says why", #marks() == 0 and banner():find("cannot read your talents", 1, true) ~= nil, banner())
check("and the suggestion goes by your level", journey(ns):find("Suggested:", 1, true) ~= nil and errors() == 0, journey(ns))
C_Traits.GetTreeNodes = realNodes

-- A client in another language: no name of a build matches, which is no reason to call a point wrong
M.fire("PLAYER_TALENT_UPDATE"); M.advance(3); tick(ns)
local marked = #marks()
M.P.locale = "deDE"; M.fire("PLAYER_TALENT_UPDATE"); M.advance(3); tick(ns)
check("in German the talents are unknown: no veil, no mark, no warning", marked > 0 and ns.API.talents() == nil and ns.C.talentState.plan.readable == false and ns.Talents.veiled == 0
  and #marks() == 0 and not banner():find("never takes", 1, true) and banner():find("English names", 1, true) ~= nil, banner())
M.P.locale = "enGB"; M.fire("PLAYER_TALENT_UPDATE"); M.advance(3); tick(ns)
check("...and British English is English", #marks() == marked and errors() == 0, #marks())
M.P.locale = nil
M.talentWindow(nil)
M.fire("PLAYER_TALENT_UPDATE"); M.advance(3); tick(ns)
M.printed = {}
SlashCmdList.CLASSCOACH("check")
check("/coach check says what the marks found", table.concat(M.printed, " "):find("talent window: ", 1, true) ~= nil, table.concat(M.printed, " "))
check("no talent window at all: nothing drawn, no error", #marks() == 0 and errors() == 0 and ns.C.lastError == nil, tostring(ns.C.lastError))

-- 9. Professions on the journey panel
M.P.talentPoints = 0
M.P.professions = { { name = "Tailoring", skill = 62, max = 75 }, { name = "Enchanting", skill = 40, max = 75 }, { name = "First Aid", skill = 75, max = 75 } }
ns.C.journey = nil; M.advance(3); tick(ns)
check("professions: what to craft next, from the Forever guide", journeyNow(ns):find("Tailoring 62: craft Bolt of Woolen Cloth", 1, true) ~= nil, journeyNow(ns))
check("professions: at the cap, any profession", journeyNow(ns):find("First Aid 75 of 75: train the next rank", 1, true) ~= nil, journeyNow(ns))
check("the second profession's next step is there too", journeyNow(ns):find("Enchanting 40: craft Enchant Chest - Inferior Stamina", 1, true) ~= nil, journeyNow(ns))
check("both slots taken: no suggestion to learn another", not journey(ns):find("Learn T", 1, true), journey(ns))
M.P.professions[1].skill = 73; ns.C.journey = nil; M.advance(3); tick(ns)
check("Tailoring near its cap: train Journeyman", journeyNow(ns):find("Tailoring 73 of 75: train the next rank", 1, true) ~= nil, journeyNow(ns))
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
M.P.professions = {}; ns.C.journey = nil; M.advance(3); tick(ns)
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
  and journey(ns):find("Mining 70 of 75: train the next rank", 1, true) ~= nil and journey(ns):find("Cooking 10: cook Brilliant Smallfish", 1, true) ~= nil
  and not journey(ns):find("First Aid 30", 1, true), journey(ns))
ClassCoachCharDB.putAway = { ["step Herbalism"] = true }; ns.C.journey = nil; M.advance(3); tick(ns)
check("a profession you put away gives its place to the next one", not journey(ns):find("Herbalism 20", 1, true) and journey(ns):find("First Aid 30: make", 1, true) ~= nil, journey(ns))
ClassCoachCharDB.putAway = {}
GetProfessionsReal, GetProfessions = GetProfessions, function() error("not now") end
ns.C.journey = nil; M.advance(3); tick(ns)
check("when the game will not say what you have, nothing is suggested", not journey(ns):find("Learn ", 1, true) and errors() == 0, journey(ns))
GetProfessions = GetProfessionsReal
SlashCmdList.CLASSCOACH("professions")
local report = table.concat(E.professionReport(ns.API.professions(), "Affliction Warlock", ns.C.journeyOptions()), "\n")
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
