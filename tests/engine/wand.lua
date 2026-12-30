-- While the wand fires: the next step stays right, during the global cooldown and for spells
-- cast by macros on your bars.
local T = ...
local M = T.M
local check, load, tick, cast, target, nextText = T.check, T.frozen, T.tick, T.cast, T.target, T.nextText

-- Regression (seen in game, 0.14.5): while the wand fires, the global cooldown runs.
-- Forever then reports every spell's cooldown as active with its times hidden, and the
-- coach read that as "not ready": the step after the wand disappeared.
for _, noGcd in ipairs({ false, true }) do
M.noGcdSpell = noGcd
for _, kill in ipairs({ "none", 8, 12, 16, 25 }) do
  for _, keyed in ipairs({ "unused", "pressed", "bound, but the spells cast with their own keys" }) do
    M.player({
      class = "WARLOCK", className = "Warlock", level = 13, mana = 300, maxMana = 300,
      spells = {
        [686] = { name = "Shadow Bolt", cost = 25 }, [348] = { name = "Immolate", cost = 25 },
        [172] = { name = "Corruption", cost = 35, text = "Corrupts the target, causing 40 Shadow damage over 12 sec." },
        [980] = { name = "Bane of Agony", cost = 25 }, [1454] = { name = "Life Tap", cost = 0 },
        [687] = { name = "Demon Skin", cost = 50 }, [697] = { name = "Summon Voidwalker", cost = 100 }, [5019] = { name = "Shoot", cost = 0 },
      },
      book = { 686, 348, 172, 980, 1454, 687, 697, 5019 }, equipped = { [18] = 11287 },
    })
    local ns = load()
    M.P.pet = { family = "Voidwalker" }; M.P.buffs = { ["Demon Skin"] = true }
    M.P.actions[2] = 5019; M.P.bindings.ACTIONBUTTON2 = "2"; M.fire("ACTIONBAR_SLOT_CHANGED", 2)
    ClassCoachCharDB.kill = kill ~= "none" and { avg = kill, n = 5 } or nil
    M.advance(3); tick(ns); M.advance(3); tick(ns)
    if keyed ~= "unused" then
      SlashCmdList.CLASSCOACH("smart")
      M.P.bindings["CLICK ClassCoachSmartButton:LeftButton"] = "1"
      M.advance(2.5); tick(ns)
    end
    target({ name = "Defias", level = 12, hostile = true, guid = "Creature-9" .. tostring(kill) .. keyed })
    M.advance(2.1); local f = tick(ns)
    local b = ns.Smart.button
    local function go(id) if keyed == "pressed" then M.press(b) end cast(id) end
    go(980); M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); M.advance(3)
    go(172); M.advance(1.5)
    go(348); M.advance(4.5)
    go(5019); M.advance(1)
    M.gcdUntil = M.now + 1   -- a wand shot just went off: the global cooldown runs
    f = tick(ns)
    local tag = ("kill time %s, smart key %s%s"):format(tostring(kill), keyed, noGcd and ", no global-cooldown spell on this client" or "")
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
  book = { 348, 172, 980, 697, 5019 }, equipped = { [18] = 11287 },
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
-- While it fires: the profile may have something better to say than "leave it running"
ns2.C.profile.spells.Shoot.channelWhy = function(s) return s.inGroup and "Press Tab." or nil end
M.P.repeating = 5019; f2 = tick(ns2)
check("the wand fires, and the profile says nothing: leave it running", f2.name.text == "Shoot" and f2.why.text:find("^Firing") ~= nil, f2.why.text)
M.P.group = true; f2 = tick(ns2)
check("...or its own line", f2.name.text == "Shoot" and f2.why.text == "Press Tab.", f2.name.text .. ": " .. f2.why.text)
M.P.repeating, M.P.group = nil, nil
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED")
