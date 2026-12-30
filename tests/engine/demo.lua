-- /coach demo for whoever plays it first: a new character with one attack, and a class without mana.
-- (With a full set of spells: the scenario `focus`.)
local T = ...
local M, check, tick = T.M, T.check, T.tick

-- Plays it once around: what each view shows.
local function play(ns)
  SlashCmdList.CLASSCOACH("demo")
  local views, first = {}, nil
  for _ = 1, 10 do
    M.advance(3.6)
    local f = tick(ns)
    if f.msg.text == first then break end
    first = first or f.msg.text
    local ring, done, timers = { f.name.text }, {}, 0
    for _, s in ipairs(f.upcoming) do if s.shown and rawget(s, "title") then ring[#ring + 1] = s.title end end
    for _, s in ipairs(f.done) do
      if s.shown and rawget(s, "title") then
        done[#done + 1] = s.title
        if s.timer.text:find("%d") then timers = timers + 1 end
      end
    end
    for _, d in ipairs(f.dotIcons) do if d.shown then timers = timers + 1 end end
    local missing = {}
    for _, s in ipairs(f.missing) do if s.shown and rawget(s, "title") then missing[#missing + 1] = s.title end end
    views[#views + 1] = { ring = ring, done = done, timers = timers, said = table.concat({ f.msg.text, f.why.text, f.status.text, table.concat(missing, " ") }, " | ") }
  end
  SlashCmdList.CLASSCOACH("demo")
  return views
end
local function twice(list)
  local seen = {}
  for _, label in ipairs(list) do if seen[label] then return label end seen[label] = true end
end

local views = play(T.duel.login("Blade", { "Jolt" }))
check("one attack: the demo still plays", #views >= 3 and views[1].said:find("Demo 1 of " .. #views, 1, true) ~= nil, #views)
for i, v in ipairs(views) do
  check("one attack: no step twice in view " .. i, not twice(v.ring) and not twice(v.done), table.concat(v.ring, ", ") .. " / " .. table.concat(v.done, ", "))
  check("one attack: no seconds left on a spell that does not last, view " .. i, v.timers == 0 and not v.said:find("ran out"), v.said)
end
views = play(T.duel.login("Blade", { "Gash", "Jolt" }))
local ranOut = 0
for _, v in ipairs(views) do if v.said:find("Gash ran out: cast it again.", 1, true) then ranOut = ranOut + 1 end end
check("the one that lasts is the one that runs out", ranOut == 1, ranOut)

local ns = T.hero("WARRIOR", "Arms", 10, { ["Battle Stance"] = {}, ["Charge"] = { form = { 1 }, range = 25 }, ["Rend"] = { rage = 10, form = { 1 } }, ["Heroic Strike"] = { rage = 15 }, ["Battle Shout"] = { rage = 10 } }, { powerType = 1, power = { [1] = 0 } })
M.forms({ { id = 2457, bar = 1 } }); M.shape(1); T.duel.look(ns, 1)
views = play(ns)
local text = ""
for _, v in ipairs(views) do text = text .. v.said .. "\n" end
check("a class without mana hears nothing about it", #views >= 3 and not text:lower():find("mana") and not text:find("[Dd]rink"), text)
check("no errors logged", T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
