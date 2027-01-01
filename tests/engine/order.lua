-- The order of the main bar: "Attacks first" for who plays alone, "Heals first" for a group. The buttons only change places.
local T = ...
local M = T.M
local check, tick, errors, barRow = T.check, T.tick, T.errors, T.barRow

local DATA = {}
assert(loadfile(T.ROOT .. "/ClassCoach/Data/Spells.lua"))("ClassCoach", DATA)
local id
-- A character with every spell of its level. actions: names, or what the mock takes ({ macro = ... }).
local function login(class, spec, level, actions, more)
  local spells, book = {}, {}
  id = {}
  for name, d in pairs(DATA.SpellData[class]) do
    if (d.level or 1) <= level and not d.talent and not d.races then id[name] = d.ids[1]; spells[id[name]] = { name = name, cost = 10 }; book[#book + 1] = id[name] end
  end
  table.sort(book)
  local player = { class = class, className = class, level = level, mana = 300, maxMana = 300, spells = spells, book = book, actions = {} }
  for k, v in pairs(more or {}) do player[k] = v end
  M.player(player)
  M.macros, M.cursor = {}, nil
  for slot, what in pairs(actions or {}) do M.P.actions[slot] = type(what) == "string" and id[what] or what end
  ClassCoachDB, ClassCoachCharDB = nil, { welcomed = true, specChoice = spec }
  local ns = T.load()
  M.advance(4); tick(ns); tick(ns)
  M.advance(3); tick(ns)   -- what the list is made from is read every two seconds
  return ns
end
local said
local function coach(ns, command) M.printed = {}; SlashCmdList.CLASSCOACH(command); said = table.concat(M.printed, " | "); M.advance(1); tick(ns) end
local function row() local out = {} for i = 1, 12 do local a = M.P.actions[i]; out[i] = type(a) == "table" and (a.macro or "item") or a and M.P.spells[a] and M.P.spells[a].name or "-" end return (table.concat(out, ", "):gsub("[, %-]+$", "")) end
local function is(what, wanted) check(what, row() == wanted, row() .. " / " .. said) end

-- 1. The Priest of 1 January 2027: level 8, Holy chosen, alone, his heal on key 1
local ns = login("PRIEST", "Holy", 8, { "Lesser Heal", "Shadow Word: Pain", "Smite" })
local found
for _, l in ipairs(ns.Engine.journey(ns.C.profile, ns.C.lastState, ns.C.journeyOptions()).lines) do if l.run == "bar attacks" then found = l end end
check("alone with the heals first: the list offers the other order, with a button", found ~= nil and found.does == "Attacks first" and found.key ~= nil)
coach(ns, "bar attacks")
is("attacks first: what he presses alone is on 1 and 2, his heal right behind it", "Shadow Word: Pain, Smite, Lesser Heal")
check("...and he is told, with the way back", said:find("1 Shadow Word: Pain, 2 Smite, 3 Lesser Heal", 1, true) ~= nil and said:find("/coach bar heals", 1, true) ~= nil, said)
found = nil
for _, l in ipairs(ns.Engine.journey(ns.C.profile, ns.C.lastState, ns.C.journeyOptions()).lines) do if l.run == "bar attacks" then found = l end end
check("...and is not asked again", found == nil)
coach(ns, "bar attacks")
check("once more changes nothing", said:find("already stand first", 1, true) ~= nil, said)
check("the light and the keys follow the buttons", ns.C.slots["Smite"] == 2 and ns.C.slots["Lesser Heal"] == 3, tostring(ns.C.slots["Smite"]))
coach(ns, "bar heals")
is("heals first", "Lesser Heal, Shadow Word: Pain, Smite")
M.advance(3); tick(ns)
found = nil
for _, l in ipairs(ns.Engine.journey(ns.C.profile, ns.C.lastState, ns.C.journeyOptions()).lines) do if l.run == "bar attacks" then found = l end end
check("alone again after a group: it is offered again", found ~= nil)
coach(ns, "bar reset")
check("a reset keeps the order you chose", M.P.actions[1] == id["Lesser Heal"], row())
coach(ns, "bar attacks"); coach(ns, "bar reset")
check("...also the other one", M.P.actions[1] == id["Shadow Word: Pain"], row())

-- 2. Nothing of yours is lost or moved: a mount, one of two macros with one name, a spell that is in no list, an old rank, an empty button
local rank2 = 2052
ns = login("PRIEST", "Holy", 24, { "Flash Heal", { macro = " " }, "Mind Blast", "Resurrection", "Smite", nil, "Renew", "Shadow Word: Pain" })
CreateMacro(" ", "x", "/dance"); CreateMacro(" ", "x", "/wave")
M.P.spells[rank2] = { name = "Lesser Heal", cost = 5 }; M.P.actions[10] = rank2
coach(ns, "bar attacks")
is("your own buttons keep their place, and the rest sorts itself around them", "Shadow Word: Pain,  , Mind Blast, Resurrection, Smite, -, Lesser Heal, Flash Heal, -, Renew")
check("an old rank stays that rank", M.P.actions[7] == rank2, tostring(M.P.actions[7]))
check("a new spell that a fill put at the end comes in its place", ns.Engine.sortBar(ns.C.profile, ns.C.lastState, { "Smite", "Renew", false, "Mind Blast" }, "fight")[1] == 4)

-- 3. A reset can still be undone after the order changed
ns = login("PRIEST", "Holy", 8, { "Smite", { macro = "Mine" }, "Renew" }); CreateMacro("Mine", "x", "/dance")
coach(ns, "bar reset"); coach(ns, "bar heals"); coach(ns, "bar undo")
is("undo brings back your own buttons, whatever the order is", "Smite, Mine, Renew")

-- ...also one you put there after the reset, and when the game stops halfway
local function journeyOf(second)
  ns = login("PRIEST", "Holy", 24, { "Smite", { macro = "Mine" }, "Renew" }); CreateMacro("Mine", "x", "/dance")
  M.P.spells[rank2] = { name = "Lesser Heal", cost = 5 }
  coach(ns, "bar reset"); second(); coach(ns, "bar reset"); coach(ns, "bar undo")
end
journeyOf(function() M.P.actions[2] = rank2; coach(ns, "bar heals") end)
local back = false
for i = 1, 12 do back = back or M.P.actions[i] == rank2 end
check("a button you placed after a reset comes back with undo, also when the order changed since", back, row())
journeyOf(function()
  local real, n = PlaceAction, 0
  PlaceAction = function(slot) n = n + 1; if n <= 4 then real(slot) end end
  coach(ns, "bar heals"); PlaceAction = real
end)
is("the game stopped halfway: undo still has your first buttons", "Smite, Mine, Renew")

-- 4. When it does not work, it says so and changes nothing
ns = login("PRIEST", "Holy", 8, { "Lesser Heal", "Smite" })
M.P.combat = true; coach(ns, "bar attacks"); M.P.combat = false
check("not in a fight", M.P.actions[1] == id["Lesser Heal"] and said:find("out of combat", 1, true) ~= nil, said)
M.cursor = { spell = id.Smite }; coach(ns, "bar attacks")
check("not with something on the mouse", M.P.actions[1] == id["Lesser Heal"] and said:find("on your mouse", 1, true) ~= nil, said); M.cursor = nil
local real = PlaceAction
PlaceAction = function() end
coach(ns, "bar attacks"); PlaceAction = real
check("a game that refuses: it is said", said:find("did not let me move", 1, true) ~= nil, said)
ns = login("PRIEST", "Holy", 8, { "Lesser Heal", "Smite" })
local once = 0
PlaceAction = function(slot) once = once + 1; if once ~= 2 then real(slot) end end   -- it stops halfway
coach(ns, "bar attacks"); PlaceAction = real
check("...and a swap that stops halfway loses no button", M.P.actions[1] == id["Lesser Heal"] and M.P.actions[2] == id.Smite, row())
ns = login("MAGE", "Frost", 20, { "Fireball", "Frostbolt" })
coach(ns, "bar heals")
check("a class with one job has one order", M.P.actions[1] == id.Fireball and said:find("only one order", 1, true) ~= nil, said)
check("...and its page offers none", (function() ns.Window.show("Action bars"); local p = ns.Window.frame.pages["Action bars"]; ns.Window.close(); return not p.orders.shown and p.orderWhy.text == "" end)())

ns = login("PRIEST", "Discipline", 8, { "Shadow Word: Pain", "Smite", [61] = "Lesser Heal", [62] = "Renew" })
coach(ns, "bar heals")
check("no heal on the main bar: it does not say that they stand first", said:find("already stand first", 1, true) == nil and said:find("/coach bar reset", 1, true) ~= nil, said)
coach(ns, "bar reset")
check("...and the reset it names does it", M.P.actions[1] == id["Lesser Heal"], row())

-- 5. The page of who has the choice
ns = login("PRIEST", "Holy", 8, { "Lesser Heal", "Smite" })
ns.Window.show("Action bars")
local page = ns.Window.frame.pages["Action bars"]
local attacks, heals = page.orders.items[1], page.orders.items[2]
check("the page has both, and says which one it is now", page.orders.shown and heals.off == true and not attacks.off and page.orderWhy.text:find("Now: your heals", 1, true) ~= nil, page.orderWhy.text)
attacks.scripts.OnClick(attacks); M.advance(1); tick(ns); page:update()
check("a click turns it round", M.P.actions[1] == id.Smite and attacks.off == true and not heals.off, row())
ns.Window.close()

-- 6. A Druid: each form has its own bar, and only the one without a form is sorted
ns = login("DRUID", "Restoration", 24, {})
coach(ns, "bar reset")
check("no heals on the bar of the cat or the bear", M.P.actions[73] == nil and M.P.actions[97] == nil, barRow(73))
check("alone a Druid who heals attacks first", M.P.actions[1] == id.Wrath, row())
coach(ns, "bar heals")
check("...and in a group the heals are first", M.P.actions[1] == id.Rejuvenation, row())

ns = login("DRUID", "Feral Tank", 24, {})
ns.Window.show("Action bars")
page = ns.Window.frame.pages["Action bars"]
check("a tank is not told that it heals in a dungeon", page.orderWhy.text:find("in a dungeon group you heal", 1, true) == nil and page.orderWhy.text:find("As a cat or a bear", 1, true) ~= nil, page.orderWhy.text)
ns.Window.close()

-- 7. Both orders hold the same spells, at every level, and no more than five attacks stand before the first heal
local n = 0
for class in pairs({ PRIEST = 1, DRUID = 1, PALADIN = 1, SHAMAN = 1 }) do
  ns = login(class, nil, 60, {})
  for _, p in ipairs(ns.Profiles.forClass(class)) do
    if p.bars.group then
      n = n + 1
      local function all(list) local out = {} for _, e in ipairs(list) do out[#out + 1] = table.concat(e, "|") end table.sort(out) return table.concat(out, "; ") end
      check(p.spec .. ": both orders hold the same entries", all(p.bars.fight) == all(p.bars.group), all(p.bars.fight) .. " / " .. all(p.bars.group))
    elseif p.role == "heal" then check(p.spec .. " heals, and has a second order", false) end
  end
end
check("seven profiles have the choice", n == 7, n)

-- 8. Another page of the main bar: no key is named that would press something else
ns = login("PRIEST", "Holy", 8, { "Lesser Heal", "Smite" }, { bindings = { ACTIONBUTTON1 = "1", ACTIONBUTTON2 = "2" } })
check("page 1: the keys are known", ns.C.keys.Smite == "2", tostring(ns.C.keys.Smite))
M.P.page = 2; M.fire("ACTIONBAR_PAGE_CHANGED"); M.advance(1); tick(ns)
check("page 2: no key, because 2 presses something else there", not ns.C.keys.Smite, tostring(ns.C.keys.Smite))
coach(ns, "pages")
check("the coach never turns the page itself", M.P.page == 2 and said:find("small arrow", 1, true) ~= nil, said)
check("no errors logged", errors() == 0, table.concat(ClassCoachDB.log or {}, " | "))
