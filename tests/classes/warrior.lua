-- The Warrior guides: what each spec presses at each level, which stance and shout, and what a pull is told.
local T = ...
local M, check, tick, target = T.M, T.check, T.tick, T.target
local look, enemy, leave = T.duel.look, T.duel.enemy, T.duel.leave

local BD, BB = { 1, 2 }, { 1, 3 }   -- the stances: 1 battle, 2 defensive, 3 berserker
-- What the client says a spell costs, needs and reaches (foreverchanges.pro, 22 December 2026).
local GAME = {
  ["Battle Shout"] = { rage = 10 }, ["Demoralizing Shout"] = { rage = 10 }, ["Charge"] = { form = { 1 }, range = 25 },
  ["Rend"] = { rage = 10, form = BD, range = 5 }, ["Thunder Clap"] = { rage = 20, form = BD }, ["Hamstring"] = { rage = 10, form = BB, range = 5 },
  ["Sunder Armor"] = { rage = 15, range = 5 }, ["Heroic Strike"] = { rage = 15, range = 5 }, ["Cleave"] = { rage = 20, range = 5 },
  ["Overpower"] = { rage = 5, form = { 1 }, range = 5 }, ["Revenge"] = { rage = 5, form = { 2 }, range = 5 }, ["Execute"] = { rage = 15, form = BB, range = 5 },
  ["Shield Bash"] = { rage = 10, form = BD, range = 5 }, ["Shield Block"] = { rage = 10, form = { 2 } }, ["Taunt"] = { form = { 2 }, range = 5 },
  ["Victory Rush"] = { range = 5 }, ["Shield Slam"] = { rage = 20, range = 5 }, ["Mortal Strike"] = { rage = 30, range = 5 }, ["Slam"] = { rage = 15, range = 5 },
  ["Spearing Strike"] = { form = { 1 }, range = 5 }, ["Sweeping Strikes"] = { rage = 30, form = { 1 } }, ["Whirlwind"] = { rage = 25, form = { 3 } },
  ["Bloodthirst"] = { rage = 30, range = 5 }, ["Death Wish"] = { rage = 10 }, ["Pummel"] = { rage = 10, form = { 3 }, range = 5 }, ["Berserker Rage"] = { form = { 3 } },
  ["Intimidating Shout"] = { rage = 25 }, ["Intercept"] = { rage = 10, form = { 3 }, range = 25 }, ["Disarm"] = { rage = 20, form = { 2 }, range = 5 },
  ["Shield Wall"] = { form = { 2 } }, ["Retaliation"] = { form = { 1 } }, ["Recklessness"] = { form = { 3 } }, ["Mocking Blow"] = { rage = 10, form = { 1 }, range = 5 },
  ["Concussion Blow"] = { rage = 10, range = 5 }, ["Piercing Howl"] = { rage = 10 }, ["Challenging Shout"] = { rage = 5 },
}
local PROCS = { "Overpower", "Revenge", "Execute", "Victory Rush" }
local FORM = { battle = 1, defensive = 2, berserker = 3 }
local SWORD_SHIELD, TWO_HANDER, TWO_SWORDS = { { 2, 7 }, { 4, 6 } }, { { 2, 8 } }, { { 2, 7 }, { 2, 7 } }
local WEAPONS = { Protection = SWORD_SHIELD, Arms = TWO_HANDER, Fury = TWO_SWORDS }

local DATA = {}
assert(loadfile(T.ROOT .. "/ClassCoach/Data/Spells.lua"))("ClassCoach", DATA)
local id = {}
for name, spell in pairs(DATA.SpellData.WARRIOR) do id[name] = spell.ids[1] end

local current   -- the addon of the last login
local order, talents = {}, {}   -- the leveling build of each spec point by point, and every talent there is
do
  M.player({ class = "WARRIOR", className = "Warrior", level = 1 })
  local ns = T.load()
  for _, p in ipairs(ns.Profiles.forClass("WARRIOR")) do order[p.spec] = ns.Engine.decodeBuild(p.builds[1].link, "WARRIOR", ns.TalentLinks) end
  for _, talent in pairs(ns.TalentLinks.iv.WARRIOR) do talents[talent] = true end
  check("three specs, and Protection is the one to start with", ns.C.profile.spec == "Protection" and order.Protection and order.Arms and order.Fury and true, ns.C.profile.spec)
end

-- A Warrior who follows the leveling build and has been to the trainer.
--   stance (default: battle), weapons, talents = false: the game does not show them, without = { a spell he did not get yet }
local function login(spec, level, stance, o)
  o = o or {}
  local spells, book, ranks, tree = {}, {}, {}, {}
  for i = 1, level - 9 do ranks[order[spec][i].name] = (ranks[order[spec][i].name] or 0) + 1 end
  for talent in pairs(talents) do tree[#tree + 1] = { name = talent, max = 5, rank = ranks[talent] or 0 } end
  for name, data in pairs(DATA.SpellData.WARRIOR) do
    local has = ranks[name] ~= nil
    if not data.talent then has = data.level <= level end
    for _, missing in ipairs(o.without or {}) do has = has and missing ~= name end
    if has then
      local spell = { name = name }
      for k, v in pairs(GAME[name] or {}) do spell[k] = v end
      if name == "Charge" and ranks["Vanguard"] then spell.form = BD end
      spells[id[name]], book[#book + 1] = spell, id[name]
    end
  end
  table.sort(book)
  M.player({ class = "WARRIOR", className = "Warrior", level = level, spells = spells, book = book, powerType = 1, power = { [1] = 0 }, equipped = { [16] = 1, [17] = 2 } })
  local w = o.weapons or WEAPONS[spec]
  M.P.itemClass, M.P.equipped = { [1] = w[1], [2] = w[2] }, { [16] = 1, [17] = w[2] and 2 or nil }
  if o.talents ~= false then M.P.tree = tree end
  M.P.unusable = {}
  for _, name in ipairs(PROCS) do M.P.unusable[id[name]] = true end
  local forms = { { id = id["Battle Stance"], bar = 1 } }
  if level >= 10 then forms[2] = { id = id["Defensive Stance"], bar = 2 } end
  if spells[id["Berserker Stance"]] then forms[3] = { id = id["Berserker Stance"], bar = 3 } end
  M.forms(forms); M.shape(FORM[stance or "battle"])
  ClassCoachDB, ClassCoachCharDB = nil, { specChoice = spec }
  local ns = T.load()
  M.fire("PLAYER_TALENT_UPDATE"); ns.C.rescanSoon(); M.advance(3); tick(ns)
  current = ns
  return ns
end
local function rage(n) M.P.power[1] = n end
local function lit(name, on) M.P.unusable[id[name]] = on == false or nil end
local COOLDOWN = {}
for name, spell in pairs(DATA.SpellData.WARRIOR) do COOLDOWN[name] = spell.cooldown end
local function press(name)
  T.cast(id[name])
  if COOLDOWN[name] then M.P.cooldowns[id[name]] = M.now + COOLDOWN[name] end
  local form = ({ ["Battle Stance"] = 1, ["Defensive Stance"] = 2, ["Berserker Stance"] = 3 })[name]
  if form then M.shape(form); rage(math.min(M.P.power[1], 10)) end
end
-- seen by the addon before the fight: in one the game hides your buffs
local function shouted() M.P.buffs["Battle Shout"] = { left = 900, lasts = 900 }; M.fire("UNIT_AURA", "player"); look(current) end
local function ring(ns) return look(ns).name.text end
local function why(ns) return tick(ns).why.text end
local function pull(e) target(e or enemy({ yards = 3 })); M.P.target.threat = M.P.target.threat or 3; T.duel.pull() end
-- `count` enemies in a fight with you, the first is your target
local function pack(count)
  M.P.plates = { nameplate1 = M.P.target }
  for i = 2, count do M.P.plates["nameplate" .. i] = enemy({ threat = 3 }) end
  for i = 1, count do M.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
end
local function is(ns, what, spell) local now = ring(ns); check(what .. ": " .. spell, now == spell, now .. ": " .. why(ns)) end
if T.play then return T.play({ login = login, rage = rage, lit = lit, press = press, shouted = shouted, pull = pull, pack = pack, id = id, GAME = GAME }) end   -- for a script that plays whole fights

local function reset() leave(); M.P.plates, M.P.group, M.P.combat = nil, nil, false; target(nil) end
local function charge(e) target(e or enemy({ yards = 20 })); press("Charge"); M.P.target.yards, M.P.target.threat = 3, 3; T.duel.pull(); M.advance(1) end
local function pick(ns, family)
  look(ns)
  for _, f in ipairs(ns.Engine.choices(ns.C.profile, ns.C.lastState)) do if f.id == family then return f.pick, f.why, f end end
end
local function chain(ns) local out = {} for _, st in ipairs(ns.C.lastView.chain) do out[#out + 1] = st.label end return table.concat(out, " > ") end
local function macro(ns, name)
  look(ns)
  for _, m in ipairs(ns.Engine.macros(ns.C.profile, ns.C.lastState)) do if m.name == name then return m.body end end
end
-- The goal a fight like this one gives. f: what was cast, and what else is known about the fight
local function goal(ns, casts, f)
  local fight = { castCount = casts, casts = {}, duration = 20, targets = 1, spent = 0, spentBy = {}, swings = 5, missed = 0, missedBy = {} }
  for k, v in pairs(f or {}) do fight[k] = v end
  fight.most = fight.most or fight.targets
  return ns.Engine.report(ns.C.profile, fight, ns.C.lastState).goal or ""
end
local function says(what, text, part) check(what, text ~= nil and text:find(part, 1, true) ~= nil, text) end

---------------------------------------------------------------------------
-- The first levels: the same for everybody
---------------------------------------------------------------------------
local ns = login("Protection", 1)
target(enemy({ yards = 3 }))
is(ns, "level 1, nothing to pull with", "Melee")
pull(M.P.target); rage(12)
is(ns, "level 1, the first rage", "Battle Shout")
press("Battle Shout"); shouted(); rage(5)
is(ns, "level 1, no rage", "Melee")
rage(26)
is(ns, "level 1, rage to spare", "Heroic Strike")
M.P.queued = id["Heroic Strike"]
is(ns, "level 1, it waits for the swing", "Melee")
M.P.queued = nil; reset()

ns = login("Protection", 8); shouted()
target(enemy({ yards = 20 }))
is(ns, "level 8, the pull", "Charge")
M.P.target.yards, M.P.target.inMelee = 3, true
is(ns, "level 8, already next to it, no rage", "Melee")
rage(12)
is(ns, "level 8, already next to it", "Rend")
reset(); charge(); rage(12)
is(ns, "level 8, one enemy", "Rend")
pack(2); rage(30)
is(ns, "level 8, two enemies", "Thunder Clap")
reset()

---------------------------------------------------------------------------
-- Protection
---------------------------------------------------------------------------
ns = login("Protection", 12, "battle", { weapons = TWO_HANDER })
target(enemy({ yards = 20 }))
is(ns, "level 12, no rage and no shout: rage first", "Bloodrage")
rage(12)
is(ns, "level 12, then the shout", "Battle Shout")
shouted()
is(ns, "level 12, then in", "Charge")
charge(); rage(20); lit("Overpower")
is(ns, "level 12, it dodged", "Overpower")
lit("Overpower", false); press("Rend"); M.advance(1.5)
is(ns, "level 12, no Defensive Stance yet", "Sunder Armor")
for _ = 1, 2 do press("Sunder Armor"); M.advance(1.5) end
is(ns, "level 12, two are enough for a normal enemy", "Heroic Strike")
reset()
check("level 12: Battle Stance is right", pick(ns, "stance") == "Battle Stance")
check("level 12: nobody asks for a shield yet", not T.missing(ns):find("shield"), T.missing(ns))

ns = login("Protection", 16, "defensive"); shouted()
target(enemy({ yards = 20 }))
is(ns, "level 16, Charge needs Battle Stance", "Battle Stance")
check("...and the plan goes back", chain(ns):find("Battle Stance > Charge", 1, true) ~= nil, chain(ns))
press("Battle Stance"); M.advance(1)
is(ns, "level 16, then", "Charge")
charge(); rage(9)
is(ns, "level 16, after the Charge", "Defensive Stance")
press("Defensive Stance"); rage(20); M.advance(1)
is(ns, "level 16, block to light up Revenge", "Shield Block")
press("Shield Block"); lit("Revenge"); M.advance(0.5)
is(ns, "level 16, you blocked", "Revenge")
M.advance(6)
is(ns, "level 16, no block is needed while Revenge is lit", "Revenge")
lit("Revenge", false); M.P.target.casts = "cast"
is(ns, "a cast, with a shield", "Shield Bash")
M.P.target.casts = nil; M.P.cooldowns[id["Shield Block"]] = M.now + 60
is(ns, "level 16, nothing lit", "Rend")
rage(50); pack(3)
is(ns, "level 16, three enemies", "Thunder Clap")
reset()
check("level 16: the stance to start in, and Defensive for the fight", pick(ns, "stance") == "Battle Stance")
T.duel.pull()
check("...in the fight", pick(ns, "stance") == "Defensive Stance")
reset()

ns = login("Protection", 16, "defensive", { weapons = TWO_HANDER })
says("a tank without a shield is told so", T.missing(ns), "No shield")
shouted(); M.shape(2); pull(); rage(30)
check("...and not asked to block", ring(ns) ~= "Shield Block", ring(ns))
M.P.target.casts = "cast"
check("...nor to bash", ring(ns) ~= "Shield Bash", ring(ns))
M.P.target.casts = nil; reset()

ns = login("Protection", 40, "defensive"); shouted()
target(enemy({ yards = 20 }))
is(ns, "Vanguard: Charge from Defensive Stance", "Charge")
check("...which is the right stance", pick(ns, "stance") == "Defensive Stance")
check("...and the macro stays in it, or goes to it", macro(ns, "CC Pull") == "#showtooltip Charge\n/startattack [harm,nodead]\n/cast [nocombat,stance:3] Defensive Stance\n/cast Charge", macro(ns, "CC Pull"))
M.P.group = true
is(ns, "the tank pulls, also in a group", "Bloodrage")   -- rage for the first Thunder Clap
rage(20)
check("...by himself", ring(ns) == "Charge" and not ns.C.lastView.next.wait, why(ns))
charge(); rage(60); press("Shield Block"); lit("Revenge")
is(ns, "Revenge before Shield Slam", "Revenge")
lit("Revenge", false)
is(ns, "then", "Shield Slam")
press("Shield Slam"); press("Rend"); M.advance(1.5); M.P.cooldowns[id["Shield Block"]] = M.now + 60
is(ns, "in a group Sunder Armor holds it", "Sunder Armor")
M.P.target.threat = 1
is(ns, "it runs to somebody else", "Taunt")
reset()

ns = login("Protection", 40, "defensive"); shouted(); M.P.group = true
pull(enemy({ yards = 3, elite = true })); rage(90); press("Shield Block"); M.P.cooldowns[id["Shield Block"]] = M.now + 90
for i = 1, 5 do is(ns, "a boss, first five of them, " .. i, "Sunder Armor"); press("Sunder Armor"); M.advance(1.5) end
is(ns, "a boss, then slow it", "Thunder Clap")
press("Thunder Clap"); M.advance(1.5)
is(ns, "a boss, then soften it", "Demoralizing Shout")
press("Demoralizing Shout"); M.advance(1.5)
is(ns, "a boss, and only then", "Shield Slam")
reset()

ns = login("Protection", 60, "defensive"); shouted(); pull(); rage(0)
is(ns, "level 60, no rage at all", "Reckless Swings")
pack(4)
check("...not when four hit you", ring(ns) ~= "Reckless Swings" and ring(ns) ~= "Bloodrage", ring(ns))
reset()
says("tip: block", goal(ns, { ["Charge"] = 1 }), "Shield Block")
says("tip: several enemies", goal(ns, { ["Shield Block"] = 2 }, { targets = 3 }), "Thunder Clap")
says("tip: rage on Heroic Strike", goal(ns, { ["Shield Block"] = 2, ["Heroic Strike"] = 4, ["Revenge"] = 1 }), "Revenge first")
check("...not when Revenge kept up with it", not goal(ns, { ["Shield Block"] = 2, ["Heroic Strike"] = 4, ["Revenge"] = 2 }):find("Revenge first"))
says("tip: Shield Slam", goal(ns, { ["Shield Block"] = 2, ["Revenge"] = 3 }), "every 6 seconds")
check("...not for an elite, which gets the other effects first", not goal(ns, { ["Shield Block"] = 2, ["Revenge"] = 3 }, { elite = true }):find("Shield Slam"))
says("tip: Charge", goal(ns, { ["Shield Block"] = 2, ["Revenge"] = 3, ["Shield Slam"] = 3 }), "Charge")
check("a good fight: no complaint", goal(ns, { ["Shield Block"] = 2, ["Revenge"] = 3, ["Shield Slam"] = 3, ["Charge"] = 1 }) == "")

---------------------------------------------------------------------------
-- Arms
---------------------------------------------------------------------------
ns = login("Arms", 25); shouted(); charge(); rage(20)
is(ns, "Arms 25", "Rend")
press("Rend"); M.advance(1.5); lit("Overpower")
is(ns, "Arms 25, lit up", "Overpower")
lit("Overpower", false)
is(ns, "Arms 25, on every enemy", "Spearing Strike")
press("Spearing Strike"); M.advance(1.5)
check("Arms 25: no Slam before the talent", ring(ns) ~= "Slam", ring(ns))
reset()

ns = login("Arms", 50); shouted(); charge(enemy({ yards = 20, kind = "Dragonkin" })); rage(35)
is(ns, "a dragon", "Spearing Strike")
reset(); charge(); rage(35); pack(2)
is(ns, "two enemies", "Sweeping Strikes")
press("Sweeping Strikes"); press("Rend"); press("Spearing Strike"); M.advance(1.5); lit("Overpower")
is(ns, "two enemies, a chance", "Overpower")
lit("Overpower", false)
is(ns, "two enemies, then", "Mortal Strike")
reset(); charge(); press("Rend"); press("Spearing Strike"); press("Mortal Strike"); rage(20); M.advance(1.5)
is(ns, "Mortal Strike is far off", "Slam")
M.advance(3.2)
check("Mortal Strike is nearly back: save the rage", ring(ns) == "Melee", ring(ns))
M.readable.power = true; rage(50)
is(ns, "rage for both", "Slam")
M.readable.power = nil
press("Slam"); press("Mortal Strike"); rage(20); lit("Execute")
check("a weak enemy falls to your swings", ring(ns) ~= "Execute", ring(ns))
reset(); charge(enemy({ yards = 20, kind = "Humanoid" }))   -- the game tells its kind before the fight, not in it
for _, name in ipairs({ "Rend", "Spearing Strike", "Mortal Strike" }) do press(name) end
rage(20); M.advance(1.5); lit("Execute")
is(ns, "one that runs for help", "Execute")
lit("Execute", false); M.shape(3)
is(ns, "in the wrong stance", "Battle Stance")
M.shape(1); M.P.target.casts = "cast"
check("a cast: Pummel, by way of its stance", ring(ns) == "Berserker Stance" and why(ns):find("Then Pummel", 1, true) ~= nil, why(ns))
M.P.target.casts = nil; reset()

M.P.group = true; pull(); pack(4); rage(40)
for _, name in ipairs({ "Rend", "Sweeping Strikes", "Spearing Strike", "Mortal Strike" }) do press(name) end
M.advance(1.5)
check("four enemies in a group: Whirlwind", ring(ns) == "Berserker Stance" and why(ns):find("Then Whirlwind", 1, true) ~= nil, why(ns))
M.shape(3); rage(25)
is(ns, "...there", "Whirlwind")
press("Whirlwind"); rage(0); M.advance(1.5)
is(ns, "...and back", "Battle Stance")
M.P.group = nil; M.shape(1); rage(40)
check("alone never", not why(ns):find("Whirlwind", 1, true), why(ns))
reset()
check("Arms: Battle Stance", pick(ns, "stance") == "Battle Stance")
M.P.group = true; target(enemy({ yards = 20 })); look(ns)
check("in a group the tank goes first", ns.C.lastView.next.wait == true, why(ns))
reset()
says("tip: rage for Mortal Strike", goal(ns, { ["Heroic Strike"] = 4, ["Rend"] = 1 }), "Mortal Strike")
says("tip: Rend", goal(ns, { ["Mortal Strike"] = 3 }), "Put Rend on it")
says("tip: two enemies", goal(ns, { ["Mortal Strike"] = 3, ["Rend"] = 2, ["Overpower"] = 2, ["Spearing Strike"] = 2 }, { targets = 2 }), "Sweeping Strikes")
says("tip: stances", goal(ns, { ["Mortal Strike"] = 3, ["Rend"] = 1, ["Overpower"] = 2, ["Spearing Strike"] = 2, ["Berserker Stance"] = 2, ["Battle Stance"] = 2 }), "stance 4 times")
local obeyed = { ["Charge"] = 1, ["Mortal Strike"] = 3, ["Rend"] = 1, ["Overpower"] = 2, ["Spearing Strike"] = 1, ["Pummel"] = 2, ["Berserker Stance"] = 2, ["Battle Stance"] = 2 }
check("...not for a Pummel the ring asked for, nor one Spearing Strike in 20 seconds", goal(ns, obeyed) == "", goal(ns, obeyed))
obeyed["Rend"] = 2
says("tip: Rend too soon", goal(ns, obeyed, { duration = 14 }), "Let Rend run out")
check("...not when it had run out", goal(ns, obeyed, { duration = 24 }) == "", goal(ns, obeyed, { duration = 24 }))
check("...nor when the first one missed", goal(ns, obeyed, { duration = 14, missedBy = { ["Rend"] = 1 } }) == "")

---------------------------------------------------------------------------
-- Fury
---------------------------------------------------------------------------
ns = login("Fury", 30); shouted(); charge(enemy({ yards = 20, elite = true })); rage(20)
is(ns, "Fury 30, an elite", "Death Wish")
press("Death Wish"); M.advance(1.5); lit("Overpower")
is(ns, "Fury 30 stays in Battle Stance", "Overpower")
reset()

ns = login("Fury", 40, "berserker"); shouted()
target(enemy({ yards = 20 }))
is(ns, "Fury 40, to charge", "Battle Stance")
M.shape(1); charge(); rage(15)
is(ns, "Fury 40, at once", "Berserker Stance")
press("Berserker Stance"); rage(60); M.advance(1)
is(ns, "Fury 40, on one enemy", "Whirlwind")
press("Whirlwind"); M.advance(1.5)
is(ns, "Fury 40, next", "Bloodthirst")
press("Bloodthirst"); rage(5); M.advance(1.5)
is(ns, "Fury 40, rage and healing", "Berserker Rage")
press("Berserker Rage"); M.advance(1.5)
check("Fury 40: not two healing buttons at once", ring(ns) ~= "Reckless Swings" and ring(ns) ~= "Bloodrage", ring(ns))
check("Fury 40: no Rend any more", ring(ns) ~= "Rend", ring(ns))
rage(40); lit("Execute")
is(ns, "Fury 40, nearly dead", "Execute")
check("Fury 40: Berserker Stance in the fight", pick(ns, "stance") == "Berserker Stance")
reset()
check("Fury 40: Battle Stance to start", pick(ns, "stance") == "Battle Stance")
says("tip: Whirlwind", goal(ns, { ["Charge"] = 1 }), "Whirlwind is your hardest hit")
says("the pull macro leaves the other stances first, but not in a fight", macro(ns, "CC Pull"), "/cast [nocombat,stance:2/3] Battle Stance")

check("tip: no word about Heroic Strike when Whirlwind came every time", goal(ns, { ["Charge"] = 1, ["Heroic Strike"] = 4, ["Whirlwind"] = 2 }) == "",
  goal(ns, { ["Charge"] = 1, ["Heroic Strike"] = 4, ["Whirlwind"] = 2 }))
target(enemy({ yards = 3 })); rage(12)
check("Fury 40, next to the enemy: no Rend, which the report would call a waste", ring(ns) ~= "Rend", ring(ns))
reset()
-- Both change the same next swing: asked in turn, each press threw the other one out
for spec, level in pairs({ Arms = 24, Fury = 30, Protection = 48 }) do
  ns = login(spec, level, spec == "Protection" and "defensive" or "battle"); shouted(); pull(); pack(3); rage(100)
  for _, name in ipairs({ "Cleave", "Heroic Strike" }) do
    M.P.queued = id[name]; M.advance(0.3)
    local now = ring(ns)
    check(("%s %d: %s waits for your swing, no other one"):format(spec, level, name), now ~= "Cleave" and now ~= "Heroic Strike", now)
  end
  M.P.queued = nil; reset()
end

-- Level 36 comes before the trainer, and for many before the quest of level 30.
for _, missing in ipairs({ "Whirlwind", "Berserker Stance" }) do
  ns = login("Fury", 37, "battle", { without = { missing } }); shouted(); charge(); rage(40)
  local what = "Fury 37 without " .. missing
  is(ns, what, "Rend")
  lit("Overpower")
  is(ns, what .. ", it dodged", "Overpower")
  lit("Overpower", false); press("Rend"); M.advance(1.5)
  is(ns, what .. ", then", "Sunder Armor")
  for _ = 1, 2 do press("Sunder Armor"); M.advance(1.5) end
  is(ns, what .. ", rage to spare", "Heroic Strike")
  local stance, because = pick(ns, "stance")
  check(what .. ": Battle Stance, and no word about the other", stance == "Battle Stance" and not because:find("Berserker"), because)
  reset()
end

---------------------------------------------------------------------------
-- Moments that went wrong once, for more than one spec
---------------------------------------------------------------------------
-- The slow of the first Thunder Clap lasts 10 seconds, of the last one 30.
for level, lasts in pairs({ [12] = 10, [30] = 18, [58] = 30 }) do
  ns = login("Protection", level, "defensive", { without = { "Shield Slam" } }); shouted(); M.P.group = true
  pull(enemy({ yards = 3, elite = true })); rage(90); M.P.cooldowns[id["Shield Block"]] = M.now + 900
  for _ = 1, 5 do press("Sunder Armor"); M.advance(1.5) end
  if level >= 14 then press("Demoralizing Shout") end
  press("Rend"); press("Thunder Clap"); M.advance(lasts * 0.6)
  local early = ring(ns)
  press("Sunder Armor"); M.advance(lasts * 0.35)
  check(("level %d: Thunder Clap again just before its %d seconds end"):format(level, lasts), early ~= "Thunder Clap" and ring(ns) == "Thunder Clap", early .. ", " .. ring(ns))
  reset()
end

ns = login("Protection", 12, "defensive", { weapons = TWO_HANDER }); shouted()
target(enemy({ yards = 20 }))
check("level 12, to charge: nobody sends you back to Defensive Stance", ring(ns) == "Battle Stance" and not why(ns):find("Defensive"), why(ns))
pull(); rage(5)
is(ns, "level 12, a fight in Defensive Stance", "Battle Stance")
M.P.group = true
check("...in a group it stays for Taunt", ring(ns) ~= "Battle Stance", ring(ns))
reset()

ns = login("Protection", 5); shouted(); pull(); pack(2); rage(12)
is(ns, "level 5, two enemies and no Thunder Clap yet", "Rend")
M.P.group = true; press("Rend"); rage(60)
is(ns, "level 5 in a group, no Sunder Armor to wait for", "Heroic Strike")
reset()
local _, because = pick(login("Arms", 1), "stance")
check("level 1: no spell he does not have", not because:find("Charge") and not because:find("Overpower"), because)

ns = login("Protection", 40, "berserker"); shouted()
target(enemy({ yards = 20 }))
check("with Vanguard you charge from Defensive Stance", ring(ns) == "Defensive Stance" and why(ns):find("Then Charge", 1, true) ~= nil, why(ns))
pull(); rage(20); M.P.target.casts = "cast"
check("...and stop a cast from there", ring(ns) == "Defensive Stance" and why(ns):find("Then Shield Bash", 1, true) ~= nil, why(ns))
reset()

ns = login("Protection", 40, "defensive"); shouted(); M.P.group = true
pull(enemy({ yards = 3, elite = true })); rage(90); M.P.cooldowns[id["Shield Block"]] = M.now + 900
for _ = 1, 5 do press("Sunder Armor"); M.advance(1.5) end
for _, name in ipairs({ "Rend", "Thunder Clap", "Demoralizing Shout" }) do press(name) end
M.advance(1.5); rage(16)
is(ns, "a boss, Shield Slam is ready: save for it", "Melee")
rage(100); press("Shield Slam"); M.advance(1.5)
is(ns, "a boss, all is done", "Sunder Armor")
press("Sunder Armor"); M.advance(0.3)
is(ns, "...and rage left right after it", "Heroic Strike")
pack(3)
is(ns, "...with more enemies", "Cleave")
rage(20)
is(ns, "...but not with little", "Sunder Armor")
reset()

for spec, stance in pairs({ Protection = "defensive", Arms = "battle", Fury = "berserker" }) do
  ns = login(spec, 40, stance); shouted(); pull(); rage(0)
  M.P.target.dead, M.P.target.threat = true, nil
  is(ns, spec .. ", the last enemy fell and no rage", "It is dead")
  rage(30)
  is(ns, spec .. ", the last enemy fell and rage to keep", "It is dead")
  reset()
end

for _, spec in ipairs({ "Arms", "Fury" }) do
  ns = login(spec, 40); shouted(); M.P.group = true
  target(enemy({ yards = 20 })); M.P.target.fighting = true
  is(ns, spec .. ", the tank has it and you are not in the fight", "Charge")
  check("...and nobody says wait", not ns.C.lastView.next.wait, why(ns))
  reset()
end

ns = login("Arms", 40); shouted(); pull(); rage(6); M.P.target.casts = "cast"
check("a cast and no rage for Pummel: stay in your stance", ring(ns) ~= "Berserker Stance", why(ns))
rage(10)
check("...with the rage for it", ring(ns) == "Berserker Stance" and why(ns):find("Then Pummel", 1, true) ~= nil, why(ns))
press("Berserker Stance"); M.advance(1)
is(ns, "...there", "Pummel")
reset()

---------------------------------------------------------------------------
-- What to use, bars, and a client that shows no talents
---------------------------------------------------------------------------
pull(); pack(2); shouted()
check("two enemies: Cleave", pick(ns, "swing") == "Cleave")
reset()
local key, _, family = pick(ns, "swing")
check("one enemy: Heroic Strike, and it is never missing", key == "Heroic Strike" and family.ok == nil, key)
key, _, family = pick(ns, "shout")
check("shouts are explained, not asked for: before a pull there is no rage", key == "Battle Shout" and family.ok == nil and not T.missing(ns):find("shout"), T.missing(ns))

for _, spec in ipairs({ "Protection", "Arms", "Fury" }) do
  ns = login(spec, 60, "battle", { talents = false })
  local p = ns.C.profile
  for form, bar in pairs(p.bars.forms) do check(spec .. ": the bar of " .. form .. " fits", #bar <= 12, #bar) end
  check(spec .. ": the other bars fit", #p.bars.react <= 12 and #p.bars.prep <= 12, #p.bars.react .. " " .. #p.bars.prep)
  -- one of these on a stance bar too would leave the other bars when you change stance
  for form, bar in pairs(p.bars.forms) do
    for _, entry in ipairs(bar) do for _, group in ipairs({ "react", "prep" }) do for _, other in ipairs(p.bars[group]) do
      check(("%s: %s is on one bar only (%s)"):format(spec, entry[#entry], form), entry[#entry] ~= other[#other])
    end end end
  end
  shouted(); pull(); rage(40); look(ns)
  check(spec .. ": it works without the talent list", ns.C.lastError == nil and ring(ns) ~= "", ns.C.lastError)
  reset()
end

-- The smart key: something to strike with from level 1 on
for _, case in ipairs({ { "Protection", 8, "Heroic Strike" }, { "Protection", 14, "Revenge" }, { "Arms", 4, "Heroic Strike" }, { "Fury", 8, "Heroic Strike" },
  { "Fury", 20, "Overpower" }, { "Fury", 36, "Whirlwind" } }) do
  ns = login(case[1], case[2]); look(ns)
  local body = ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).macrotext or ""
  check(("%s %d: the smart key fights with %s"):format(case[1], case[2], case[3]), body:find("/cast [combat] " .. case[3], 1, true) ~= nil, body)
end
ns = login("Fury", 36, "battle", { without = { "Berserker Stance" } }); look(ns)
check("Whirlwind without its stance would be a dead key", (ns.Engine.smartSteps(ns.C.profile, ns.C.lastState, {}).macrotext or ""):find("/cast [combat] Overpower", 1, true) ~= nil)
check("no errors logged", T.errors() == 0, ClassCoachDB.log and table.concat(ClassCoachDB.log, " || "))
