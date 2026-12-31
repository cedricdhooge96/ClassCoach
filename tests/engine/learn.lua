-- The page "How you fight": your own spells once each, in the coach's order, with their everyday reason.
local T = ...
local M, duel = T.M, T.duel
local check, tick = T.check, T.tick

local ns = duel.login("Blade")
local spells = { Bolt = { name = "Bolt", icon = "b" }, Nova = { name = "Nova", icon = "n" } }
local s = ns.Engine.newState({ level = 20, spells = spells, keys = {}, buffs = {}, check = {} })
local out = ns.Engine.lessons(ns.C.profile, s, {
  { spell = "Bolt", when = function() return false end, why = "It is stuck in the ice." },
  { spell = "Nova", why = function() return "Freeze it." end },
  { spell = "Unknown", why = "You do not have it." },
  { spell = "Broken", why = "x" },
  { spell = "Bolt", why = "Your main spell." },
  { spell = "Nova", why = function() error("only known in a fight") end },
})
check("each spell once, in order", #out == 2 and out[1].label == "Bolt" and out[2].label == "Nova", #out)
check("the everyday reason, not the exception", out[1].why == "Your main spell.", out[1].why)
check("a reason that only exists in a fight is left out", out[2].why == "Freeze it.", out[2].why)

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
