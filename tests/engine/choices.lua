-- "Which one now" (Core/Choices.lua) with a small Paladin (tests/fixtures/paladin.lua): alone, as a
-- tank, as a healer; a friend; another Paladin. And the other ways a family can be seen.
local T = ...
local M, check, tick, target, hero, look = T.M, T.check, T.tick, T.target, T.hero, T.duel.look

local LEARNED = { ["Blessing of Might"] = 4, ["Blessing of Wisdom"] = 14, ["Blessing of Kings"] = 20, ["Devotion Aura"] = 1, ["Retribution Aura"] = 16,
  ["Seal of Righteousness"] = 1, ["Seal of the Crusader"] = 6, ["Judgement"] = 4, ["Holy Light"] = 1 }
local ID
local function login(spec, level, buffs)
  local spells = {}
  for name, at in pairs(LEARNED) do if at <= level then spells[name] = { cost = 20, range = 30 } end end
  local ns, id = hero("PALADIN", spec, level, spells, { mana = 1000, maxMana = 1000 })
  ID = id
  M.readable.mana = true
  -- every Blessing on the main bar, with keys: 1 Might, 2 Wisdom, 3 Kings
  M.P.actions = { [1] = id["Blessing of Might"], [2] = id["Blessing of Wisdom"], [3] = id["Blessing of Kings"], [4] = id["Judgement"] }
  for i = 1, 4 do M.P.bindings["ACTIONBUTTON" .. i] = tostring(i) end
  M.P.buffs = buffs or {}
  ns.C.rescanSoon(); M.advance(3); M.fire("UNIT_AURA", "player"); look(ns)
  return ns
end
local function family(ns, id)
  for _, f in ipairs(ns.Engine.choices(ns.C.profile, ns.C.lastState)) do if f.id == id then return f end end
end
local function missing(ns) local out = {} for _, item in ipairs(ns.C.lastView.missing) do out[#out + 1] = item.text end return table.concat(out, " | ") end
local function lit(ns) local at = ns.BarGlow.frame and ns.BarGlow.frame.shown and ns.BarGlow.button; return at and at.name or nil end
local AURA = { ["Retribution Aura"] = { spell = 7294 } }
local function with(more) local b = {} for k, v in pairs(AURA) do b[k] = v end for k, v in pairs(more or {}) do b[k] = v end return b end

-- You bless yourself in a fight, with yourself targeted
do
  local ns = login("Retribution", 24, with({ ["Blessing of Might"] = { left = 8, lasts = 300 } }))
  T.target(M.P); M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); look(ns)
  T.cast(ID["Blessing of Might"]); M.advance(10); look(ns)
  check("a Blessing on yourself starts its time anew", ns.C.lastState:buffLeft("Blessing of Might") > 280, ns.C.lastState:buffLeft("Blessing of Might"))
  M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); T.target(nil)
end

-- Alone, level 24: nothing on
local ns = login("Retribution", 24, with())
check("no mistakes in the small profile", #ns.Profiles.problems == 0, table.concat(ns.Profiles.problems, " | "))
check("nothing on: what is missing is named", missing(ns) == "No Blessing", missing(ns))
local item = ns.C.lastView.missing[1]
check("...with the one to use, its key and why", item.spell == "Blessing of Might" and item.keybind == "1" and item.hint == "Alone: more damage with every hit.",
  tostring(item.spell) .. " " .. tostring(item.keybind) .. " " .. tostring(item.hint))
check("...it is a reason to wait", ns.C.lastView.statusKind == "warn" and ns.Panel.mood == "prepare")
check("...and its button lights up", ns.BarGlow.slot == 1, tostring(ns.BarGlow.slot))
local f = family(ns, "blessing")
check("the family says it all", f.now == nil and f.pick == "Blessing of Might" and f.ok == false and #f.rows == 3 and f.note ~= nil and f.kind == "buff")
check("a row: what the spell is, known, picked", f.rows[1].name == "Blessing of Might" and f.rows[1].known and f.rows[1].picked and not f.rows[1].now
  and f.rows[2].key == "Blessing of Kings" and not f.rows[2].picked and f.rows[1].text:find("up to level 39", 1, true) ~= nil and f.rows[1].icon ~= nil)
check("a family that is only explained never nags", family(ns, "seal").ok == nil and family(ns, "seal").pick == "Seal of Righteousness")
M.P.buffs = with({ ["Blessing of Might"] = { left = 200, lasts = 300 } }); M.fire("UNIT_AURA", "player"); look(ns)
check("the right one on: nothing to say", missing(ns) == "" and family(ns, "blessing").ok == true and family(ns, "blessing").rows[1].now == true, missing(ns))
check("...and nothing lit", ns.BarGlow.slot == nil, tostring(ns.BarGlow.slot))

-- Level 44: Kings is better now
ns = login("Retribution", 44, with({ ["Blessing of Might"] = { left = 200, lasts = 300 } }))
check("another one is better", missing(ns) == "Better: Blessing of Kings", missing(ns))
item = ns.C.lastView.missing[1]
check("...what is on, what is better, and why", item.hint == "Blessing of Might is on. Now better: Blessing of Kings. 10% more of everything you have.", item.hint)
check("...good to know, no reason to wait", item.soft == true and ns.C.lastView.statusKind ~= "warn" and ns.Panel.mood == "calm", tostring(ns.C.lastView.statusKind) .. " " .. tostring(ns.Panel.mood))
check("...its button lights up", ns.BarGlow.slot == 3, tostring(ns.BarGlow.slot))
M.P.mana = 100; look(ns, 3)
check("...after what is really missing", missing(ns):find("^Mana 10%% | Better: Blessing of Kings$") ~= nil, missing(ns))
target(T.duel.enemy()); look(ns)
check("with an enemy targeted the glow is for the fight", ns.BarGlow.slot ~= 3, tostring(ns.BarGlow.slot))
target(nil)

-- The page "What to use" shows the same family (level 44, Might is on), and follows you
ns.C.profile.sources = { { site = "Icy Veins", url = "x", read = "2026-12-27", updated = "2026-12-20", for_ = "rotation" }, { site = "Wowhead", url = "y", read = "2026-12-27" } }
SlashCmdList.CLASSCOACH("use")
local page = ns.Window.frame.pages.use
local function read(seconds) look(ns, seconds); page.scripts.OnUpdate(page, 0.6) end
read()
local shown = page.families[1]
local r1, r2, r3 = shown.rows[1], shown.rows[2], shown.rows[3]
check("the row for now is gold, says now and why", shown.head.text == "Blessing" and r2.name.text == "Blessing of Kings" and r2.pill.shown and r2.now.text == "now"
  and r2.wash.shown and r2.ring.shown and r2.text.text == "10% more of everything you have.", r2.text.text)
check("the others say when to use them", not r1.pill.shown and r1.now.text == "" and r1.text.text == "Alone, up to level 39: more damage with every hit." and r1.name.text == "Blessing of Might", r1.text.text)
check("every row has its picture", r1.icon.texture ~= nil and r2.icon.texture ~= nil and r3.icon.texture ~= nil)
check("what is on you now stands beside the name of the family", shown.status.text == "Blessing of Might is on", shown.status.text)
check("a family that is only explained claims nothing", page.families[3].head.text == "Seal" and page.families[3].status.text == "")
check("the note, and the pages it comes from with their dates", shown.note.words == "One Blessing from you on each player: a new one replaces it."
  and page.sources.words == "Sources: Icy Veins and Wowhead. Last read on 27 December 2026."
  and page.sources.hint == "Icy Veins, rotation: updated 20 December 2026, read 27 December 2026\nWowhead: read 27 December 2026", page.sources.words)
M.P.buffs = with({ ["Blessing of Kings"] = { left = 300, lasts = 300 } }); M.fire("UNIT_AURA", "player"); read()
check("the right one cast while you read: it says so at once", shown.status.text == "Blessing of Kings is on", shown.status.text)
T.duel.pull(); read()
check("in a fight: the ones you had before it", shown.status.text == "Blessing of Kings is on", shown.status.text)
T.duel.leave()
local all = ns.C.profile.choices
ns.C.profile.choices = {}; read()
check("a family that is gone leaves nothing behind", not shown.box.shown and shown.head.text == "" and shown.note.words == "")
ns.C.profile.choices = all
ns.Window.close()
ns = login("Retribution", 18, with()); ns.Window.show("use")
page = ns.Window.frame.pages.use
look(ns); page.scripts.OnUpdate(page, 0.6)
r2 = page.families[1].rows[2]
check("one you do not have yet is grey and says when", r2.later.text == "at level 20" and rawget(r2.icon, "alpha") == 0.5, r2.later.text)
ns.Window.close()

-- `also`: just as good, so no word about it
ns = login("Retribution", 18, { ["Devotion Aura"] = { spell = 465 }, ["Blessing of Might"] = { left = 200 } })
check("equally right now: no nagging", missing(ns) == "" and family(ns, "aura").ok == true and family(ns, "aura").now == "Devotion Aura", missing(ns))
check("a spell you do not know yet is no advice", family(ns, "blessing").pick == "Blessing of Might" and family(ns, "blessing").rows[2].known == false)
check("...it still has its picture", family(ns, "blessing").rows[2].icon ~= nil)

-- As a tank, as a healer
ns = login("Protection", 24)
check("a tank", missing(ns) == "No Blessing | No Aura" and family(ns, "blessing").pick == "Blessing of Kings" and family(ns, "aura").pick == "Devotion Aura", missing(ns))
ns = login("Holy", 24, with())
check("a healer", family(ns, "blessing").pick == "Blessing of Wisdom", family(ns, "blessing").pick)

-- Another Paladin gave you Kings
ns = login("Protection", 24, { ["Devotion Aura"] = { spell = 465 }, ["Blessing of Kings"] = { left = 200, from = "party1" } })
check("taken: yours is another one", ns.C.lastState:taken("Blessing of Kings") == true and family(ns, "blessing").pick == "Blessing of Might" and missing(ns) == "No Blessing",
  tostring(family(ns, "blessing").pick) .. " " .. missing(ns))
M.P.buffs["Blessing of Might"] = { left = 300 }; M.fire("UNIT_AURA", "player"); look(ns)
check("both on: fine", missing(ns) == "" and family(ns, "blessing").now == "Blessing of Might", missing(ns))
M.P.buffs["Blessing of Kings"].from = false; M.fire("UNIT_AURA", "player"); look(ns)
check("the giver is out of sight: still not yours", ns.C.lastState:taken("Blessing of Kings") == true)

local blessing = ns.C.profile.choices[1]
local pick = blessing.pick
blessing.pick = function() return "Blessing of Kings", "Always." end
M.P.buffs = { ["Devotion Aura"] = { spell = 465 }, ["Blessing of Kings"] = { left = 200, from = "party1" } }; M.fire("UNIT_AURA", "player"); look(ns)
check("the one to use is on you, from another: that is good enough", missing(ns) == "" and family(ns, "blessing").ok == true, missing(ns))
-- None is right now, with the reason
target(nil); M.P.buffs = {}; M.fire("UNIT_AURA", "player"); look(ns, 3)
check("(none on: it is asked for)", missing(ns):find("No Blessing", 1, true) ~= nil, missing(ns))
blessing.pick = function() return false, "Not now: save your mana." end; look(ns, 3)
f = family(ns, "blessing")
check("'none now' is an answer: nothing is missing", f and f.ok == true and f.pick == nil and not missing(ns):find("Blessing", 1, true), missing(ns))
ns.Window.show("use"); look(ns)
do
  local page = ns.Window.frame.pages.use
  page.scripts.OnUpdate(page, 0.6)
  local shown, marked = page.families[1], 0
  for _, r in ipairs(shown.rows) do if r.shown and r.pill.shown then marked = marked + 1 end end
  check("...the page marks no row, and says why", shown.head.text == "Blessing" and marked == 0 and shown.status.text == "None now"
    and shown.note.words:find("^Not now: save your mana%.\nOne Blessing") ~= nil, marked .. " " .. shown.status.text .. " / " .. shown.note.words)
end
ns.Window.close()
M.printed = {}; SlashCmdList.CLASSCOACH("check")
check("...and /coach check can say it too", table.concat(M.printed, " "):find("Blessing: on nil, best now none", 1, true) ~= nil)
blessing.pick = pick

-- A friend: a Priest you target
ns = login("Retribution", 24, with({ ["Blessing of Might"] = { left = 200 } }))
local priest = { name = "Secretname", player = true, hostile = false, class = "PRIEST", level = 22, guid = "Player-1", role = "HEALER", buffs = {} }
target(priest); look(ns)
f = tick(ns)
check("a friend without a Blessing: which one, and why", f.name.text == "Blessing of Wisdom" and f.why.text:find("They live on mana", 1, true) ~= nil, f.name.text .. " " .. f.why.text)
check("...lit on your bar", ns.BarGlow.slot == 2, tostring(ns.BarGlow.slot))
M.P.buffs = with(); M.fire("UNIT_AURA", "player"); look(ns)
check("...and nothing about your own under it", missing(ns) == "No Blessing" and tick(ns).name.text == "Blessing of Wisdom" and not ns.Panel.frame.status.shown, ns.Panel.frame.status.text)
M.P.buffs = with({ ["Blessing of Might"] = { left = 200 } }); M.fire("UNIT_AURA", "player"); look(ns)
T.cast(ID["Blessing of Wisdom"]); priest.buffs["Blessing of Wisdom"] = { left = 300 }; look(ns)
check("he has it: back to your own plan", ns.C.lastView.planning == true, tick(ns).name.text)
check("...and it did not become your own Blessing", ns.C.tracker.buffs["Blessing of Wisdom"] == nil and ns.C.tracker.one.blessing == nil)
priest.buffs = { ["Blessing of Wisdom"] = { left = 300, from = "party2" } }; look(ns)
check("another Paladin gave him that one: the next best", tick(ns).name.text == "Blessing of Kings", tick(ns).name.text)
local choice, own = ns.C.profile.choices[1], ns.C.profile.choices[1].friend
choice.friend = function() return "Blessing of Wisdom", "They live on mana." end   -- a guide that does not look at what he has
look(ns)
check("...also when the guide forgets to look: never the one he has from another", ns.C.lastView.planning == true, tick(ns).name.text)
choice.friend = own
priest.buffs = { ["Blessing of Kings"] = { left = 300 } }; look(ns)
check("one from you is enough", ns.C.lastView.planning == true)
priest.dead = true; priest.buffs = {}; look(ns)
check("a dead friend needs something else", ns.C.lastView.planning == true)
target({ name = "Guard", hostile = false, level = 50, guid = "Creature-77", buffs = {} }); look(ns)
check("a townsman is no friend", ns.C.lastState.friend == nil and ns.C.lastView.planning == true)
target(nil)

-- The group
local warrior = { name = "Othername", class = "WARRIOR", level = 24, role = "TANK", guid = "Player-2", buffs = {}, unit = "party2" }
priest.dead, priest.role = nil, "HEALER"
M.P.party = { priest, warrior }
M.fire("GROUP_ROSTER_UPDATE"); look(ns)
check("your group: how many, not who", missing(ns) == "Group: 2 without Blessing"
  and ns.C.lastView.missing[1].hint == "2 in your group have no Blessing: target them, the ring says which.", missing(ns) .. ": " .. tostring(ns.C.lastView.status))
check("...no reason to wait", ns.C.lastView.missing[1].soft == true)
local party = ns.C.lastState.party
check("what a profile can read of them", #party == 2 and party[1].class == "PRIEST" and party[1].role == "heal" and party[2].role == "tank" and party[1].unit == "party1")
local function names(t, seen)
  seen = seen or {}
  for k, v in pairs(t) do
    if v == "Secretname" or v == "Othername" or k == "Secretname" then return true end
    if type(v) == "table" and not seen[v] then seen[v] = true; if names(v, seen) then return true end end
  end
  return false
end
check("...never a name", not names(party) and not names(ns.C.lastView.missing))
priest.buffs["Blessing of Wisdom"] = { left = 300 }; warrior.away = true; look(ns, 3)
check("he has one, and who is away is not counted", missing(ns) == "", missing(ns))
warrior.away = nil; warrior.buffs["Blessing of Might"] = { left = 100, from = "party1" }; look(ns, 3)
check("one left", ns.C.lastView.missing[1] and ns.C.lastView.missing[1].hint == "1 in your group has no Blessing: target that player, the ring says which.", tostring(ns.C.lastView.status))

-- Who they are is still known in a fight, though their buffs are not
warrior.role, priest.role = nil, "HEALER"; look(ns, 3); T.duel.pull(); look(ns, 3)
local with_ = ns.C.lastState
check("the classes in your group", with_.party == nil and with_:groupHas("WARRIOR") == true and with_:groupHas("MAGE") == false)
check("somebody chose no role: nobody knows whether there is a tank", with_.groupTank == nil)
warrior.role = "TANK"; M.fire("GROUP_ROSTER_UPDATE"); look(ns)
check("...there is", ns.C.lastState.groupTank == true)
warrior.role = "DAMAGER"; M.fire("GROUP_ROSTER_UPDATE"); look(ns)
check("...there is none", ns.C.lastState.groupTank == false)
M.P.raid = true; M.fire("GROUP_ROSTER_UPDATE"); look(ns)
check("a raid is more than you can see", ns.C.lastState:groupHas("MAGE") == nil and ns.C.lastState:groupHas("WARRIOR") == true and ns.C.lastState.groupTank == nil)
M.P.raid = nil; T.duel.leave(); look(ns, 3)

-- The trace says nothing about them
ns.Trace.answer(true); look(ns)
priest.buffs = {}; look(ns, 3); target(priest); look(ns); T.cast(ID["Blessing of Wisdom"]); look(ns)
local function find(t, what) for _, v in pairs(t) do if type(v) == "table" then if find(v, what) then return true end elseif tostring(v):find(what) then return true end end return false end
local trace = ns.Trace.session
check("the trace: a spell for a friend, a line about your group", trace and find(trace.events, "a spell for a friend") and find(trace.events, "a line about your group"))
check("...no class, no name", trace and not find(trace.events, "Secretname") and not find(trace.events, "PRIEST") and not find(trace.events, "Priest") and not find(trace.events, "in your group"))
ns.Trace.stop()
target(nil); M.P.party = nil

-- In a fight: the friend's buffs are hidden, the healer's list goes on
ns = login("Holy", 24, with({ ["Blessing of Wisdom"] = { left = 200 } }))
M.P.party = { priest }; priest.buffs = {}
target(priest); T.duel.pull(); look(ns)
f = tick(ns)
check("a friend in a fight: the support list", f.name.text == "Holy Light" and ns.C.lastState.friend.has == nil, f.name.text)
target(nil); look(ns)
check("nobody targeted: whom to heal", tick(ns).name.text == "Heal", tick(ns).name.text)
T.duel.leave()

-- The game hides buffs out of a fight too: nobody is said to lack one
local askSecret = C_Secrets.ShouldAurasBeSecret
C_Secrets.ShouldAurasBeSecret = function() return true end
ns = login("Retribution", 24)
M.P.party = { priest, warrior }; priest.buffs, warrior.buffs = {}, {}
target(priest); look(ns, 3)
check("buffs hidden: no word, for you or for a friend", missing(ns) == "" and family(ns, "blessing").ok == nil and ns.C.lastView.planning == true, missing(ns))
target(nil); M.P.party = nil
C_Secrets.ShouldAurasBeSecret = askSecret

-- A number of the profile that follows your talents
M.P.tree = { { name = "Improved Judgement", max = 2, rank = 2 } }
M.fire("PLAYER_TALENT_UPDATE"); look(ns, 3)
check("a talent shortens a cooldown", ns.C.lastState:talent("Improved Judgement") == 2 and ns.C.lastState:cooldown("Judgement") == 8, tostring(ns.C.lastState:cooldown("Judgement")))
check("a talent nobody has heard of is unknown, not zero", ns.C.lastState:talent("Improved Nothing") == nil)
M.P.tree = nil

-- A Seal: one at a time, by your own casts
ns = login("Retribution", 24, with({ ["Blessing of Might"] = { left = 200 } }))
target(T.duel.enemy()); look(ns)
check("Seal first", tick(ns).name.text == "Seal of Righteousness", tick(ns).name.text)
T.cast(ID["Seal of Righteousness"]); M.P.buffs["Seal of Righteousness"] = { left = 30 }; T.duel.pull(); look(ns, 1)
local s = ns.C.lastState
check("the Seal's time is counted", math.abs(s:buffLeft("Seal of Righteousness") - 29) < 0.2, s:buffLeft("Seal of Righteousness"))
T.cast(ID["Seal of the Crusader"]); look(ns, 1); s = ns.C.lastState
check("another one ends the first", s:buffLeft("Seal of Righteousness") == 0 and s:buff("Seal of the Crusader") == true)
check("a Blessing you had is still there", s:buff("Blessing of Might") == true and s:buffLeft("Blessing of Kings") == 0)
M.advance(30); look(ns); s = ns.C.lastState
check("...and it runs out", s:buffLeft("Seal of the Crusader") == 0, s:buffLeft("Seal of the Crusader"))
T.duel.leave()
check("no errors logged", T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
