-- The page "How you fight": your own spells once each, in the coach's order, with their everyday reason.
local T = ...
local M, duel = T.M, T.duel
local check, tick = T.check, T.tick

local ns = duel.login("Blade")
local spells = { Bolt = { name = "Bolt", icon = "b" }, Nova = { name = "Nova", icon = "n" }, Old = { name = "Old" }, Fallback = { name = "Fallback" } }
local s = ns.Engine.newState({ level = 20, spells = spells, keys = {}, buffs = {}, check = {} })
local out = ns.Engine.lessons(ns.C.profile, s, {
  { spell = "Bolt", when = function(m) return m:stacks("Bolt") == 5 end, why = "It is stuck in the ice." },
  { spell = "Nova", when = function(m) return m.inMelee end, why = function() return "Freeze it." end },
  { spell = "Unknown", why = "You do not have it." },
  { spell = "Old", when = function(m) return not m:known("Bolt") end, why = "Your main spell for now." },
  { spell = "Bolt", why = "Your main spell." },
  { spell = "Fallback", why = "Nothing ever gets this far." },
})
check("each spell once, in order", #out == 2 and out[1].label == "Nova" and out[2].label == "Bolt", #out)
check("the everyday reason, not the exception", out[2].why == "Your main spell.", out[2].why)
check("a reason that is a function", out[1].why == "Freeze it.", out[1].why)
local W = ns.Window
local page = W.show("learn"); tick(ns)
check("the page is on paper", W.frame.paper.shown)
check("it has your spells", #page.fight > 0 and page.fight[1].name.text ~= "" and page.fight[1].why.text ~= "", #page.fight)
W.show("road"); tick(ns)
check("the other pages are not", not W.frame.paper.shown)

-- A client that lost its art draws flat colours, and nothing breaks
M.noArt = true
ns = duel.login("Blade")
ns.Window.show("learn"); tick(ns)
check("without the game's art: no painting, no error", not ns.Window.frame.painting.shown and T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " | "))
M.noArt = nil

-- What is taught for a Frost Mage who has Frostbolt: nothing that the ring never asks for (up to 1.8 Fireball stood there)
M.player({ class = "MAGE", className = "Mage", level = 25, mana = 900, maxMana = 900, spells = { [116] = { name = "Frostbolt", cost = 50 }, [133] = { name = "Fireball", cost = 50 } }, book = { 116, 133 } })
ns = T.load(); ClassCoachCharDB.specChoice = "Frost"; ns.C.rescanSoon(); M.advance(3); tick(ns)
page = ns.Window.show("learn")
local taught = {}
for _, part in ipairs({ page.pull, page.fight }) do for _, l in ipairs(part) do if l.shown then taught[#taught + 1] = l.name.text end end end
check("Frostbolt, and no Fireball", table.concat(taught, " ") == "Frostbolt Frostbolt", table.concat(taught, " "))
local clock = os.clock(); ns.Engine.lessons(ns.C.profile, ns.C.lastState, ns.C.profile.priority)
check("asking the ring takes no time you notice", os.clock() - clock < 1, os.clock() - clock)

-- A healer reads what to cast on a friend, not only what to do alone
local healer = { role = "heal", spells = { Mend = { self = true }, Ward = { one = "shield" }, Spring = { totem = "water" }, Now = {} }, support = {
  { spell = "Now", rare = true, why = "It is lit." }, { spell = "Ward", why = "Yours." }, { spell = "Spring", why = "Mana." }, { spell = "Mend", why = "Your main heal." } } }
local hs = ns.Engine.newState({ level = 20, spells = { Mend = { name = "Mend" }, Ward = { name = "Ward" }, Spring = { name = "Spring" }, Now = { name = "Now" } }, keys = {}, buffs = {}, check = {} })
local heals = ns.Engine.heals(healer, hs)
check("the heals, not the own shield, totems or a rare moment", #heals == 1 and heals[1].label == "Mend", #heals)
healer.role = "damage"
check("nobody else sees that part", #ns.Engine.heals(healer, hs) == 0)
