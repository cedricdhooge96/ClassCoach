# Adding a class or spec to ClassCoach

The engine knows no class. Everything about a class is in one file, `ClassCoach/Profiles/<Class>.lua`,
which calls `ns.RegisterProfile({ ... })` once per spec.

1. Copy `docs/ProfileTemplate.lua` to `ClassCoach/Profiles/<Class>.lua` and add it to `ClassCoach/ClassCoach.toc`.
   The template is a small Frost Mage that works at every level.
2. Fill it in with this page. Use Forever's own data: Forever guides, `Data/Spells.lua`, never the original game.
3. Add `tests/classes/<class>.lua` and run `tests/run.sh` and `luacheck .` (see "Testing" at the end).
4. In game: `/reload`, `/coach check`, `/coach debug`.

A field name that does not exist is noted in `/coach debug` and in the tests; the profile is kept. All specs of a class
go in one file. They share a local table of spells; each takes its own copy with `Kit.spells(SHARED, { its own })`.
`Profiles/Kit.lua` holds the pieces that several classes use: look there first (joining lists, talents, the wand, the line at low mana).

A profile never calls the game: it reads `s` (below). Many values are hidden in a fight. They are `nil` then, which means
"unknown" and never "no". Write `s.tanking == false`, not `not s.tanking`.

## The profile

| Field | Meaning |
|---|---|
| `class`, `spec` | `"WARRIOR"` and so on; the name on the panel and for `/coach spec <name>` |
| `default` | `true` for the spec used until your talents say otherwise. Then it is the spec whose builds leave the fewest of your points outside; on a tie, the one whose order you follow best |
| `role` | `"damage"` (default), `"tank"` or `"heal"`. A tank pulls in a group, the others wait |
| `power` | `"mana"` (default), `"rage"` or `"energy"`: what the class fights with. Without mana there are no drink or mana lines. A Druid with `"energy"` or `"rage"` keeps them between fights |
| `spells`, `priority`, `opener`, `filler`, `support` | below |
| `choices` | of which only one can be on: which one now, and why (below) |
| `checklist` | what else must be there before a pull (below) |
| `builds` | `{ name, link }` with an Icy Veins or Warcraft Tavern calculator link, or `{ name, points = { { 10, 14, "Talent" }, ... } }`. The first is the default |
| `sources` | the pages you really read: `{ site, url, for_ = "rotation", read = "2026-12-27", updated = "2026-12-20" }`, from at least two sites |
| `freeDamage` | what does damage for free, for the tips: `"your melee swings"`, `"your wand"`. A name with "wand" in it is left out for a player without one. May be a `function(s)`; nil: no such tip now |
| `mana` | `{ low = 25, medium = 55 }`: under this many % the level is low or medium |
| `restHint`, `restFix` | the hint at low mana, before a pull and in the report after a fight; the spell that gives mana back without a drink (`"Life Tap"`) |
| `conjure` | `{ drink = "Conjure Water", food = "Conjure Food" }`: spells instead of a shop |
| `closeUp` | `true`, or a `function(s)`, for a damage spec that fights within reach of the enemy: in a group it reads to stand behind it |
| `group` | one sentence for the card "Your job" of a dungeon group: what this class brings or must leave alone there. Text or `function(s)`; nil: nothing |
| `advice`, `tips`, `macros`, `bars`, `supplies`, `milestones` | below |

What the trainer teaches at each level, whether to buy mana potions, and which Legacy perk comes next (`Data/Legacy.lua`), the engine works out itself.

## Spells

`spells["Flame Shock"] = { ... }`: the key is the English name, as in `Data/Spells.lua`. Every spell the profile names is in it.

| Field | Meaning |
|---|---|
| `ids`, `learn`, `cdTime`, `taughtBy` | come from `Data/Spells.lua`. Write one only when it is wrong or missing there, and say why in a comment. `taughtBy = "quest"`, `"book"` or `"demon"`: not the trainer's, so nobody says "Not trained". A spell only some races can learn gets no `learn` either |
| `cdTime` | its cooldown in seconds, or `function(s)` for a talent: `return 10 - (s:talent("Improved Judgement") or 0)` |
| `cd = "shock"` | spells with the same word share a cooldown |
| `harm = true` | it hurts or hinders the enemy, and can be resisted. `travel = true`: it flies there first |
| `debuff = 12` | damage over time, in seconds. Not cast on an enemy that is about to die |
| `mark = 30` | another timed effect on the enemy: Sunder Armor, Hunter's Mark, a curse. Without `harm` it starts no fight, and may go before the tank |
| `stacks = 5` | the effect stacks: `s:stacks(key)` |
| `slot = "curse"` | one of the group per enemy: another one ends it |
| `buff = 30` | a timed buff on you: `s:buffLeft(key)` |
| `one = "seal"` | one of the group on you: another one ends it |
| `heal = true` | a heal you can cast on yourself or a friend. One of the first you learn is enough: the journey list then explains Self Cast and Mouseover Cast |
| `taunt = true` | it makes an enemy attack you: a tank who knows it hears about Mouseover Cast in a group |
| `hot = 12` | a heal over time: `s:hotLeft(key)` |
| `shortens` | `{ spell = "Power Word: Shield", by = 3 }`: this heal takes so many seconds off that timer on the same friend. `by` may be a `function(s)` for a talent |
| `self = true` | on yourself, and no reason to pull. Implied by `buff` and `isForm` |
| `isForm = "bear"` | brings that form. Names: `battle`, `defensive`, `berserker`, `bear`, `cat`, `travel`, `aquatic`, `moonkin`, `tree`, `shadow`, and `stealth` for Stealth and Prowl |
| `form = "bear"` or a list | only works in that form. In another one the ring shows the first form of the list you can take, with "Then ...". `"none"`: also without a form; the game takes you out of another one by itself |
| `stealth = true` | only from stealth |
| `builds = 1`, `spends = true` | combo points. `builds` may be a `function(s)` for a talent that adds some: the game hides your points in a fight, so the coach counts them. Count a talent of chance only when it is certain, at its full rank; `0` gives none and leaves the points on another enemy alone |
| `proc = true` | only sometimes possible (Overpower, Revenge, Execute): shown only when the game says so, never planned |
| `queued = true` | lands on your next swing (Heroic Strike, Maul): not asked for again while it waits |
| `interrupt = true` | stops a cast. The engine offers it by itself, before everything else. Or `function(s)`, true when you can: `s.offHand == "shield"` |
| `melee = true` | a strike: needs melee reach, and can be dodged |
| `bleed = true` | it bleeds: the coach leaves it out on Elementals and Mechanicals |
| `channel = 5`, `cast = 2.5` | seconds; `cast` only when the game's own number is wrong for the plan |
| `channelWhy` | the line while its `channel` runs, for one that is not safe to let finish; with `auto`: while it repeats. Text or `function(s)`. Without it, or when it gives nothing: "let it finish", "leave it running" |
| `offGcd = true` | takes no time in the plan |
| `auto = true` | repeats by itself once started (a wand, Auto Shot). Who knows such a spell is told when the wand or bow is old, others when the main hand is |
| `needsPet = true` | needs a living pet. `summons = "Imp"`: brings that one (`s.demon`) |
| `needsOne = "seal"` | cannot be cast without one of that group (`one`) on you. The plan then counts the one it puts on first |
| `totem = "fire"`, `lasts = 55` | a totem: `s:totemUp("fire")`. `totem = "all"`: one cast that plants one of each element (Call of the Elements) |
| `restores = 0.15` | gives back that part of your mana; with `channel`: bit by bit while it runs |
| `core = true` | a main spell: no tip says you used it too much |
| `worth = 0.25` | with `debuff`: cast it when this part of it still has time to tick (default 0.4) |

`debuff`, `mark`, `buff` and `hot` may be a `function(s, points)`: `function(_, points) return 6 + 3 * points end`. The length is
fixed at the moment of the cast, with the combo points you had. All timers are counted from your own casts.
(`name` and `racial` are written by the engine.)

## Lists: priority, opener, filler, support

- `opener`: before the fight, with an enemy targeted.
- `priority`: in the fight. The first entry that fits is on the ring.
- `filler`: when nothing in `priority` fits. `{ label = "Melee", why = "..." }` is no spell but a word on the ring (`icon` is its picture).
  In `priority` a word is for something that goes before the next spell: `{ label = "Other enemy", when = ..., why = "Press Tab ..." }`. What comes after it is not
  known, so it ends the plan. Give it a `when`, or nothing after it is ever shown.
- `support`: with a friendly player targeted. A spell with `buff` or `one` in it is one on yourself (Water Shield), unless a choice with `friend` has it.

| Entry field | Meaning |
|---|---|
| `spell`, `why` | the key; one short line for a beginner: what it does for him. Text or `function(s)` |
| `when` | `function(s)`, true when it is right now |
| `mana = "medium"` | at least that level: `"any"`, `"medium"`, `"high"` |
| `talent = "Nightfall"` | the talent that makes this happen: "How you fight" leaves the line out for who does not have it. The ring does not look at it |
| `rare = true` | an exception: "How you fight" takes its reason and its place from another entry of the same spell, when that gets a turn too. The ring does not look at it |
| `points = 5`, `power = 30`, `enemies = 3` | at least so many combo points, so much rage or energy, so many enemies |
| `stealth = true` / `false`, `form = "cat"` | only then. No step to change the form is shown, as the `form` of the spell does |
| `minLevel`, `maxLevel` | levels |
| `rank = 1` | cast rank 1: a pull only has to bring the enemy. The ring then shows the key of a macro that casts `Name(Rank 1)`, so offer one |
| `again = true` | shown each time when it is cast a few times in a row |
| `always = true` | a damage over time that is worth it on a dying enemy too |
| `precast = true` | in `opener`: a slow cast that may begin before the tank hits. Your text stays in place of "let the tank hit it first", so say when: "Start it when the tank runs in". Too early pulls: only for an enemy where that is worth it |
| `stay = true` | keeps your text when the enemy is out of reach. For a word that is no strike ("Step back", "Other enemy"): else it reads "Walk to the enemy" |

Known, ready and affordable are checked for you. So are these, so do not write them:

- In a group the tank pulls: the others see "let the tank hit it first". Ask
  `ns.Engine.pullsHere(profile, s)` when you mean "I start this fight", not `s.inGroup`.
- Nobody targeted in a fight: only steps on yourself, else "Pick an enemy". A healer in a group keeps his `filler`.
- Too far away: the step stays, with "Step closer". Only a strike gives way to an entry that does reach. Too close for a bow is said
  as well, and right after your own pull "It is coming to you".
- A channel stays on the ring until it is done; during a cast the ring shows what follows.
- The enemy casts: a ready spell with `interrupt` comes first.

## The state `s`

| Read | Meaning |
|---|---|
| `s.level`, `s.role`, `s.inCombat`, `s.inGroup`, `s.fightTime` | |
| `s:known(key)`, `s:ready(key)`, `s:usable(key)`, `s:inRange(key)` | your spells |
| `s:cooldownLeft(key)`, `s:sinceCast(key)`, `s:castsOnTarget(key)` | by your own casts |
| `s:queued(key)`, `s:lit(key)`, `s:instant(key)` | waits for your swing; the game lights up its button; it lost its cast time for now |
| `s:have({ "A", "B" })` | "A and B": the names of the ones you know, or nil. For texts |
| `s:talent("Name")` | your points in it, 0 to its last rank; nil while the game does not show your talents. `Kit.took(s, "Name", 27)` then goes by the level at which your build takes it |
| `s.manaLevel`, `s.manaPct`, `s.usesMana` | `"low"`, `"medium"`, `"high"`; the % is often unknown |
| `s.power`, `s:powerAtLeast(30)` | rage or energy. The number is hidden in a fight; `powerAtLeast` then goes by what your spells cost |
| `s:comboPoints()` | on your target, counted when hidden |
| `s.form`, `s.stealthed` | the form's name or `"none"` |
| `s.target` | `exists`, `hostile`, `dead`, `elite`, `level`, `kind` (`"Undead"`...), `grey` (no XP for you), `tapped` (somebody else hit it first). Never its health: that is always hidden |
| `s.targetCasting`, `s.tanking`, `s.inMelee` | the target casts; it attacks you; you can reach it with your weapon |
| `s:debuffLeft(key)`, `s:debuffUp(key)`, `s:stacks(key)` | your effects on the target (`stacks` also for a buff on you) |
| `s:hotLeft(key)` | your heal over time on the friend you target, else on you |
| `s:buffLeft(key)`, `s:buff(key)`, `s:taken(key)` | a buff on you: seconds (0 none, `math.huge` no end), yes or no; somebody else gave it |
| `s:enemies()`, `s:timeOnTarget()`, `s.killTime` | living enemies in this fight; seconds on this one; how long you usually need |
| `s:swingsSince(key)`, `s.swingSpeed`, `s:totemUp("fire")` | |
| `s.casting` | `{ key, name, channel, left }` or nil |
| `s.atVendor` | a vendor's window is open |
| `s.dead`, `s.flying` | you are dead or a ghost; on a flight path. The checklist is empty then |
| `s.pet`, `s.hasPet`, `s.demon` | `{ out, dead, happy }` (`happy` 1 to 3); alive at your side; which one |
| `s.mainHand`, `s.twoHand`, `s.offHand`, `s.offHandType`, `s.ranged`, `s.hasWand` | `"dagger"`, `"sword"`, `"axe"`...; both hands; `"shield"` or `"weapon"`; which weapon that is, as for the main hand; `"bow"`, `"gun"`, `"wand"`... |
| `s.mainHandBuff`, `s.offHandBuff` | a buff on that weapon |
| `s.party` | out of a fight, your group: `{ unit, class, role, level, has = { [spell name] = "you" or "other" } }`. Never show who |
| `s.givenRole`, `s.place` | the role your group gave you, nil when it chose none; `"party"` in a dungeon, `"raid"`, `"pvp"`, `"none"` outside |
| `s:groupHas("WARRIOR")`, `s.groupTank` | is somebody else of that class in your group; has somebody else the role of tank. Also in a fight. `nil` when unknown: many groups choose no roles, and of a raid only your own part can be read |
| `s.lastFight` | the summary of the last fight (as in `tips`) |
| `s.itemCount(id)` | how many you carry |

## One example of each

**Rage, stances and procs.** Charge needs Battle Stance. In another stance the ring shows "Battle Stance: Then Charge: ...".

```lua
spells = {
  ["Battle Stance"] = { isForm = "battle" },
  ["Berserker Stance"] = { isForm = "berserker" },
  ["Charge"]        = { form = "battle", harm = true },
  ["Execute"]       = { form = { "battle", "berserker" }, melee = true, harm = true, proc = true },
  ["Heroic Strike"] = { melee = true, harm = true, queued = true },
  ["Pummel"]        = { form = "berserker", melee = true, harm = true, interrupt = true },
},
opener = { { spell = "Charge", why = "You run at it and it is stunned for a moment." } },
priority = {
  { spell = "Execute", why = "It is nearly dead: this hits hardest." },
  { spell = "Heroic Strike", power = 30, why = "Rage to spare: it goes with your next swing." },
},
```

**Stealth, energy and combo points.** The plan knows that Stealth hides you, that a strike ends it, and when energy is back.

```lua
spells = {
  ["Stealth"]         = { isForm = "stealth" },
  ["Cheap Shot"]      = { stealth = true, melee = true, harm = true, builds = 2 },
  ["Sinister Strike"] = { melee = true, harm = true, builds = 1 },
  ["Slice and Dice"]  = { spends = true, buff = function(_, points) return 6 + 3 * points end },
  ["Eviscerate"]      = { melee = true, harm = true, spends = true },
},
opener = {
  { spell = "Stealth", why = "Hide first." },
  { spell = "Cheap Shot", why = "It is stunned and you have two combo points." },
},
priority = {
  { spell = "Slice and Dice", points = 1, when = function(s) return s:buffLeft("Slice and Dice") < 2 end, why = "You swing faster." },
  { spell = "Eviscerate", points = 5, why = "Five combo points: finish it." },
  { spell = "Sinister Strike", why = "Builds a combo point." },
},
```

**Forms with mana.** Wrath works without a form and as a Moonkin; from a bear it takes you out of the form by itself.

```lua
spells = {
  ["Moonkin Form"] = { isForm = "moonkin" },
  ["Bear Form"]    = { isForm = "bear" },
  ["Wrath"]        = { form = { "none", "moonkin" }, harm = true, travel = true },
  ["Maul"]         = { form = "bear", melee = true, harm = true, queued = true },
},
```

**A tank.** `role = "tank"` pulls, also in a group.

```lua
spells = { ["Taunt"] = { harm = true }, ["Sunder Armor"] = { melee = true, harm = true, mark = 30, stacks = 5 } },
priority = {
  { spell = "Taunt", when = function(s) return s.tanking == false end, why = "It hits somebody else: bring it back." },
  { spell = "Sunder Armor", when = function(s) return s:stacks("Sunder Armor") < 5 or s:debuffLeft("Sunder Armor") < 5 end,
    why = function(s) return ("Sunder Armor: %d of 5."):format(math.min(5, s:stacks("Sunder Armor") + 1)) end },
},
```

**A curse, a mark, a pet, a shared cooldown.**

```lua
spells = {
  ["Curse of Weakness"] = { harm = true, mark = 120, slot = "curse" },
  ["Curse of Tongues"]  = { harm = true, mark = 30, slot = "curse" },     -- ends the other one
  ["Hunter's Mark"]     = { mark = 120 },                                 -- no harm: it starts no fight
  ["Mend Pet"]          = { self = true, channel = 5, needsPet = true },
  ["Freezing Trap"]     = { self = true, cd = "trap" },
  ["Frost Trap"]        = { self = true, cd = "trap" },
},
```

**A healer.** Nobody's health can be read. Say whom to look at; `support` says what to cast on the player he targets.

```lua
spells = { ["Rejuvenation"] = { hot = 12 }, ["Healing Touch"] = {} },
support = {
  { spell = "Rejuvenation", when = function(s) return s:hotLeft("Rejuvenation") < 2 end, why = "It heals them for 12 seconds." },
  { spell = "Healing Touch", why = "Your big heal, for somebody who is badly hurt." },
},
filler = { { label = "Heal", when = function(s) return s.inGroup end, why = "Click the player who gets hurt." } },
```

## Choices: which one now

For families of which only one can be on: Blessings, Auras, armors, aspects, stances, shields, weapon buffs, demons, curses. The
coach says "No Blessing" with the one to use, or "Better: Blessing of Kings" when another one is on, lights its button before a
pull, and explains the family on the page "What to use" (`/coach use`).

```lua
choices = {
  { id = "blessing", name = "Blessing",
    of = { "Blessing of Might", "Blessing of Kings", "Blessing of Wisdom" },
    pick = function(s)
      if s.role == "tank" and not s:taken("Blessing of Kings") then return "Blessing of Kings", "10% more of everything you have." end
      return "Blessing of Might", "More damage with every hit."
    end,
    also = { "Blessing of Kings" },
    rows = {
      { "Blessing of Might", "Alone: more damage with every hit." },
      { "Blessing of Kings", "When you tank, or when you are unsure: 10% more of everything." },
      { "Blessing of Wisdom", "When you heal: mana back every 5 seconds." },
    },
    friend = function(s, who)
      if who.role == "heal" and not who.taken["Blessing of Wisdom"] then return "Blessing of Wisdom", "A healer needs mana." end
      return "Blessing of Might", "More damage with every hit."
    end,
    note = "One Blessing from you on each player: a new one replaces it." },
},
```

- `name`: as in the middle of a sentence, for "No Blessing" and "No weapon buff".
- `pick` gives a key and why. While you do not know that spell yet, the first of `rows` that you know is taken. When none is right now it
  gives `false` and why ("Its power is in you already"): then nothing is called missing, and the page marks no row and shows the reason.
- `also`: just as good now, so nothing is said. A key, a list or `function(s)`.
- `rows`: every member, in the order of the page, with when to use it. Here you may name spells the player learns later.
- `friend`: what to give a friendly player he targets out of a fight, and how many of his group lack one. `who` is `{ class, role, level, taken }`;
  `role` is often unknown. Return nil for nothing.
- `kind`: how the coach sees which one is on.
  `"buff"` (default); `"weapon"` and `"offhand"` (a buff on that weapon: known after you cast it once); `"form"` (`isForm`); `"pet"` (`summons`);
  `"info"`: only explained, never asked for. Use `"info"` for totems, curses, and buffs that cost rage: before a pull nobody has rage.

## Checklist

For what is no choice. An entry is missing when its first field is:

```lua
checklist = {
  { buff = { "Power Word: Fortitude", "Prayer of Fortitude" }, label = "No Fortitude", hint = "Cast it: more health for an hour." },
  { weapon = { "Rockbiter Weapon" }, label = "No weapon buff", hint = "Cast it before you pull." },
  { item = 17030, min = 1, needs = "Reincarnation", label = "No Ankh", hint = "Buy one from a reagent vendor." },
  { slot = 18, needs = "Shoot", minLevel = 5, tip = true, label = "No wand", hint = "Get one.", icon = "Interface\\Icons\\INV_Wand_01" },
  { pet = true, needs = { "Summon Imp" }, label = "No demon", hint = "Summon your Imp.", fix = "Summon Imp" },
  { check = function(s) return s.level >= 20 and s:buff("Ghost Wolf") == true end, label = "Still a wolf", hint = "Leave the form first." },
},
```

`needs`: a spell (or one of a list) you must know. `fix`: the spell whose icon and key are shown, a key or `function(s)`. `tip = true`: advice for the
journey list, not for every pull. Health, mana, food, bags and the trainer are checked for every class.

## Advice, tips

`advice = { low = "...", medium = function(s) ... end }`: the line under the ring at that mana level in a fight.

`tips` are functions of the fight that ended. The first that returns a sentence is the goal for the next fight. `f` has `duration`, `castCount[key]`, `spent`,
`spentBy[key]`, `startPct`, `endPct`, `swings`, `targets` (how many you cast at), `most` (the most enemies at one time, also the ones you never targeted: for a tip about many or one), `elite`, `hadPet`, `demon`, `precast`, `killed`, `missed`, `missedBy[key]`.

```lua
tips = {
  function(f, s)
    if (f.castCount["Earth Shock"] or 0) >= 2 and (f.endPct or 100) < 45 then return "Keep Earth Shock for casters: your swings are free." end
  end,
},
```

## Bars

```lua
bars = {
  fight = { { "Frostbolt" }, { "macro:CC Wand", "Shoot" }, { "Fire Blast" }, { "racial:fight" } },   -- the main bar
  group = { { "Fire Blast" }, { "Frostbolt" }, { "macro:CC Wand", "Shoot" }, { "racial:fight" } },   -- optional: the same entries, heals first
  react = { { "book:Counterspell" }, { "item:healingpotion" }, { "racial:react" } },    -- Action Bar 2: emergencies
  prep  = { { "Mage Armor", "Frost Armor" }, { "Arcane Intellect" } },                  -- Action Bar 3: buffs, pets, stances
  bag   = { { "item:hearth" }, { "book:Portal: Stormwind" }, { "macro:CC Rest" } },     -- Action Bar 4: travel, rest, supplies
  forms = {                                                                             -- the main bar of a form
    bear = { { "Maul" } },
    stealth = { { "Cheap Shot" } },
  },
},
```

`fight` is the order for who plays alone. A healer does another job in a group: `group` holds exactly the same entries with the heals first. The player turns the order round
on the page "Action bars" or with `/coach bar heals` and `/coach bar attacks`: the buttons change places, nothing is added or taken away. Put at most five attacks
before the first heal, so that one hand reaches both.

The first six of `react` get Shift+1 to 6, so put the urgent ones there, the same job in the same place as the other classes: what stops a cast, your
defence, what holds or scares the enemy, what gets you away or saves the pet, the strongest save, the healing potion. Without one of them the rest moves up.

`bag` is optional for the player: while his Action Bar 4 is off, it stands behind `prep` on Action Bar 3. So keep the two together at twelve, and put in `bag`
what may be clicked, never what a fight needs.

At most twelve entries a bar. An entry is a list: the first one you can use gets the button, so give a spell its own entry when it must be on a bar.
`book:` is a spell that is not in `spells`, `item:` the best `healingpotion`, `manapotion`, `healthstone`, `bandage`, `food`, `drink`, `tea` (Thistle Tea) or `hearth` you carry, `racial:` your race's ability.

In a stance, a form and stealth the game shows another main bar. Name every one that has its own (`battle`, `defensive`, `berserker`, `bear`, `cat`, `stealth`) in `forms`, also
when two hold the same. `/coach bar` fills them all, of each form the player has learned (`FORM_BAR` in `Core/API.lua` says which buttons). A form whose bar the profile does not care about gets an empty list (`cat = {}`), or a fill puts the `fight` list on it. A Moonkin keeps the normal bar. Every spell the ring can name needs a button; a
stance or form has one on the game's own stance bar, Stealth and Prowl need an entry.

## Macros

```lua
macros = {
  { name = "CC Stop", about = "Stops your own cast, then the enemy's.", why = "Counterspell cannot wait until your cast is done.",
    body = function(s) return s:known("Counterspell") and "#showtooltip Counterspell\n/stopcasting\n/cast " .. s.spells["Counterspell"].name or nil end },
},
```

`about` says what it does, `why` why it is no plain button: one short sentence each, for the journey list, `/coach macros` and the settings window.
Return nil while a plain button does the same, or the player cannot use it yet. Five for each character at most, `CC Rest` included.

A macro stays only when a plain button cannot do the same: it works in the middle of a cast or in the wrong stance, it does two things that belong in
one press, or it stops a second press from undoing the first. "On myself" and "on who is under my mouse" are options of the game for every button.

A macro holds 255 letters, does the same on every press and in every fight, and has no Shift or Ctrl variants. It is rewritten when its text changes, but
only while it holds exactly what ClassCoach last wrote (`ClassCoachCharDB.macros`): any other text is the player's. A macro that goes away is only removed
from the profile; the player keeps his copy. `was = function(s, now)`: true when `now` is a text that 1.1 wrote, for a macro whose text changed since.

## Supplies, milestones

```lua
supplies = { { item = 17020, name = "Arcane Powder", needs = "Arcane Brilliance", low = 5 } },
milestones = {
  { level = 20, text = "Blink", hint = "Your escape: put it on an easy key.", icon = "Interface\\Icons\\Spell_Arcane_Blink" },
  { level = 10, text = "Your first pet", hint = "Do Taming the Beast at your class trainer.", done = function(s) return s:known("Call Pet") end },
},
```

Supplies: at a vendor "Buy Arcane Powder: 2 left" when you have fewer than `low` (default 2), elsewhere "Out of Arcane Powder" at 0. `item` and `name` may be a
`function(s)`, for a reagent that changes with the rank. `items = { ids }`, or a function that gives them: several that count together (all kinds of arrows).
`when`: `function(s)`, true when it matters. `needs` and `minLevel`: as in the checklist. `from`: who sells it (default "a reagent vendor"). `hint`: a sentence to add, what it is for.

A milestone with `done` stays until it is done, for ten levels at most; the others stay for two levels, and so does one whose `done` returns nil (the game will not say). Keep a hint under 150 letters: the first one is drawn under the list. The fight racials (Blood Fury, Berserking...) are put in `priority` for every profile.

## Testing

`tests/run.sh sweep:<CLASS>` plays every spec at every level with every mix of wand, pet, mana, form and power. It fails when a text names a spell that is not learned yet, a
spell on the ring has no button, a function of the profile stops with an error, or a macro is too long. `tests/run.sh --print sweep:<CLASS>` shows what it plays: read it, it is the
quickest way to see a wrong order.

`tests/classes/<class>.lua` is for what your guide says: give the fake player spells, cast them, look at the ring. `T.hero` makes one from `Data/Spells.lua`; `tests/engine/rage.lua`, `energy.lua`,
`effects.lua` and `choices.lua` do this with small profiles in `tests/fixtures/`, one for each mechanism above. `M.forms`, `M.shape`, `M.stealth`, `M.P.power`, `M.P.party` play the rest.

`tests/compare.sh main` prints what every profile shows differently since `main`. A change of one profile may only change that profile.

A new call to the game goes in `Core/API.lua`, through `try` and `plain`, with its name in `NEEDS`; then run `tools/secrecy.lua` and add its question to `tests/engine/secrecy.lua`.
