-- The debug trace: off until you switch it on, records no names, keeps to its limits, and can be exported.
local T = ...
local M = T.M
local check, load, tick, cast, target, errors = T.check, T.frozen, T.tick, T.cast, T.target, T.errors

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
M.printed = {}
M.advance(5); tick(ns)
check("the first login asks nothing, says nothing and records nothing", #sessions() == 0 and not ns.Trace.recording() and #M.printed == 0, table.concat(M.printed, " "))
target({ name = "Defias Looter", level = 12, hostile = true, guid = "Creature-1" })
M.P.combat = true; M.fire("PLAYER_REGEN_DISABLED"); cast(980); M.advance(2); tick(ns)
M.P.combat = false; M.fire("PLAYER_REGEN_ENABLED"); M.advance(1)
check("...also not during a fight", #sessions() == 0)
SlashCmdList.CLASSCOACH("trace consent")
local switch = ns.Window.frame.pages.share.byKey.trace
check("/coach trace consent opens the page with its switch", ns.Window.current == "share" and switch.on == false)
click(switch)
check("on: a session starts, kept in ClassCoach's own saved file", ClassCoachTrace.settings.consent == true and switch.on == true and ns.Trace.recording() and #sessions() == 1)
click(switch)
check("off: it stops", ClassCoachTrace.settings.consent == false and not ns.Trace.recording())
ns.Trace.clear(); click(switch)
ns.Window.close()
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
check("/coach trace export shows it, ready to copy", ex.shown and ex.box.text:find("== ClassCoach trace", 1, true) ~= nil and ex.box.text:find("cast", 1, true) ~= nil
  and ex.save.shown and not ex.address.shown)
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
-- the next login: already allowed, so it records again by itself
ns.Trace.stop()
player()
ns = load()
M.printed = {}
M.advance(5); tick(ns)
check("next login: it records again by itself, without a line in chat", ns.Trace.recording() and #M.printed == 0, table.concat(M.printed, " "))
M.printed = {}
M.advance(6); tick(ns)
check("ten seconds in, what /coach check says goes into the trace, quietly", all():find("check   client build", 1, true) ~= nil
  and all():find("check   fonts:", 1, true) ~= nil and not table.concat(M.printed, " "):find("client build", 1, true), all():sub(-400))
SlashCmdList.CLASSCOACH("check")
local now = ns.Trace.text()
check("/coach check also lands in the trace", select(2, now:gsub("check   client build", "")) == 2, select(2, now:gsub("check   client build", "")))
check("no errors logged", errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
check("hands off the game's frames", #M.violations == 0, table.concat(M.violations, "; "))
