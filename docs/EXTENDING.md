# Adding a class or spec to ClassCoach

The engine has no class knowledge. Everything about a class lives in one file,
`ClassCoach/Profiles/<Class>.lua`, which calls `ns.RegisterProfile({ ... })`
once per spec. To add a class:

1. Copy `docs/ProfileTemplate.lua` to `ClassCoach/Profiles/<Class>.lua`.
2. Fill it in (fields below).
3. Add the file to `ClassCoach.toc` under the other profiles.
4. Run the tests (`tests/run.sh`, and `luacheck .`), then `/reload` in game and `/coach check`.

ClassCoach is for WoW Forever only. Use Forever's spell names, trainer levels and talents (a Forever
guide or the in-game trainer, not the original game's), and if you add a call to the game in
`Core/API.lua`, use a function the Forever client has and add its name to the `NEEDS` list there so
`/coach check` can report it. `tests/run.sh forever` fails on a call Forever lacks, and `luacheck .` flags a game function that is not in `NEEDS`.

Several specs of one class go in the same file, each with its own `RegisterProfile` call.
Spells they share are a local table at the top of the file; each spec takes its own copy
with `Kit.spells(SHARED, { its own })` (see `Shaman.lua`).

`Profiles/Kit.lua` holds what several classes need: `count`, `tough`, `wandOrMelee`, `spells`,
`wandFiller`, `wandTip` and `wandMacro`. Something new goes in when a second class needs it.

## Profile fields

| Field | Required | Meaning |
|---|---|---|
| `class` | yes | Class token: `WARRIOR`, `PALADIN`, `HUNTER`, `ROGUE`, `PRIEST`, `SHAMAN`, `MAGE`, `WARLOCK`, `DRUID` |
| `spec` | yes | Name shown on the panel and used by `/coach spec <name>` |
| `default` | no | `true` for the profile used before level 10, and while the game does not show your talents |
| `builds` | no | `{ name, link = "..." }` or `{ name, points = { { 10, 14, "Talent" }, ... } }`. The class's profile whose builds leave the fewest of your talent points outside is the one in use; on a tie nothing changes |
| `freeDamage` | no | What does damage for free, used in tips: `"your melee swings"`, `"your wand"` |
| `restHint` | no | Hint shown when mana is low out of combat (default: "Drink before the next pull.") |
| `conjure` | no | `{ drink = "Conjure Water", food = "Conjure Food" }`: spell keys that make water or food. When you run out, the journey list says "Cast X" instead of "buy some" |
| `mana` | no | `{ low = 25, medium = 55 }`: mana % lines for the low / medium / high levels |
| `spells` | yes | Every spell the profile mentions (see below) |
| `role` | no | `"damage"` (default), `"tank"` or `"heal"`: who pulls in a group (see below) |
| `priority` | no | In combat: what to press, in order |
| `opener` | no | Out of combat with an enemy targeted: how to pull |
| `filler` | no | What to do when nothing in `priority` fits (default: melee) |
| `checklist` | no | What must be on before a pull |
| `advice` | no | Live line in combat per mana level: `{ low = "...", medium = "..." }` (string or function) |
| `tips` | no | After-fight coaching rules |
| `trainer` | no | `[level] = "spells taught"` |
| `talents` | no | `{ fromLevel, toLevel, "talent name" }` ranges |

### spells

```lua
spells = {
  ["Flame Shock"] = { debuff = 12 },
  ["Searing Totem"] = { totem = "fire", lasts = 30 },
  ["Stormstrike"] = { core = true },
  ["Shoot"] = { ids = { 5019 }, auto = true },   -- not in Data/Spells.lua
}
```

- **Key** = the spell's English name, as in `Data/Spells.lua`. All other fields refer to spells by this key.
- `ids` come from `Data/Spells.lua`, which holds every spell of the nine classes and is generated
  from the client's data (`tools/forever_spells.py`). Write them yourself only for a spell that table
  lacks: every rank, lowest first. The addon uses the highest rank you know, and remembers rank 1
  (`/coach check` shows both). Missing or changed ids fall back to the name.
- `debuff = seconds`: a damage-over-time spell. The addon times it per enemy from your casts,
  so `s:debuffUp("Flame Shock")` works in combat.
- `totem = "fire" | "earth" | "water" | "air"`, `lasts = seconds`: for `s:totemUp("fire")`.
- `core = true`: a main spell. The generic "most of your mana went on X" tip skips it.
- `learn = 8`: the level the trainer sells it. From that level the checklist says "Not trained: X" until it is learned.
- `cdTime = 6`: its cooldown in seconds. Taken from `Data/Spells.lua` when you leave it out; write it yourself only when that is wrong for your build (a talent), and say why. During the global cooldown the game reads every spell as busy, so the coach counts from your own last cast. What the game says clearly (ready, or really on cooldown) wins.
- `cd = "shock"`: spells that share one cooldown use the same name. `cd = true` is implied by `cdTime`; a `cd` for which nobody knows the seconds is noted in `/coach errors`.
- Opener entries that are totems or buffs on yourself (`totem`, `self`) don't start the fight: the plan carries on down the opener list, so a pull plan can be "shield, totems, then the pull spell".
- `debuff = 18`: it leaves damage over time on the enemy for about that long. The real length is read from the spell's description when possible; this is the fallback. The coach then tracks it per enemy and stops suggesting it on enemies about to die (add `always = true` to a priority entry to opt out).
- `harm = true`: it damages or hinders the enemy, so it can be resisted. (Spells with `debuff` count already.) Add `travel = true` when it flies to the enemy, so its result arrives later.
- `auto = true`: it repeats by itself once started (a wand). It is never treated as "on cooldown".
- `melee = true`: a strike that needs melee reach. When it is dodged, parried or missed (alone, without a pet) its timer and count are undone.
- `channel = 5`: you channel it for that many seconds. The plan counts them; the game does not say how long before you start.
- `cast = 2.5`: its cast time, only when the one the game gives is wrong for the plan.
- `summons = "Voidwalker"`: casting it brings out that pet (`s.demon`).
- `restores = 0.15`: it gives mana back (Life Tap): a rough share of maximum mana, for the mana level.

### priority, opener, filler

```lua
priority = {
  { spell = "Stormstrike", why = "Your main attack." },
  { spell = "Flame Shock", mana = "medium",
    when = function(s) return not s:debuffUp("Flame Shock") end,
    why = "Put Flame Shock on the enemy once." },
},
filler = {
  { spell = "Shoot", when = function(s) return s.hasWand end, why = "Wand: free damage." },
  { label = "Melee", why = "Your swings cost nothing." },
},
```

The first entry that passes all of these is shown:
the spell is known → off cooldown → affordable → `mana` level allows it
(`"any"`, `"medium"` = medium or high, `"high"`) → `minLevel` → `when(s)` returns true.
Unknown values (the game hiding something) count as "fine", so advice never freezes.

What the engine does by itself, so no profile has to:

- **In a group the tank pulls.** Until the enemy is in a fight, an `opener` entry on the enemy is shown as "In a
  group: let the tank hit it first. Then ...", and the smart key does nothing to it. A profile with `role = "tank"`
  pulls. Ask `Engine.pullsHere(profile, s)`, not `s.inGroup`, when you mean "somebody else pulls".
- **Nobody to hit.** In a fight without a living enemy targeted only steps on yourself are shown (`self`, `totem`,
  `summons`, `restores`), else "Pick an enemy" or "It is dead". A healer in a group keeps his `filler`.
- **Too far away.** A step that does not reach stays, with "Step closer: ...". Only a spell with `melee = true` (a
  strike) gives way to the first entry of the list that does reach. Do not write range rules yourself.
- **You are busy.** During a channel the ring keeps it ("let it finish"); during a cast it shows what follows. After
  the pull it goes on with `priority`, also while the spell is still in the air.

### The `s` object your functions receive

| Field / method | Meaning |
|---|---|
| `s.level`, `s.inCombat`, `s.inGroup`, `s.fightTime` | Basics |
| `s.manaPct`, `s.manaLevel` (`"high"`/`"medium"`/`"low"`), `s.manaExact`, `s.usesMana` | Mana. `s.manaPct` is `nil` while nobody can know it (after a login, until a rest, a drink or a spell you cannot pay for); the level is `"high"` then |
| `s.target.exists`, `.hostile`, `.dead`, `.elite`, `.level` | Target (name may be hidden in combat) |
| `s.target.kind` | The enemy's type (`"Undead"`, `"Demon"`, `"Beast"`...), kept from before the fight when the game hides it; nil when unknown |
| `s.swingSpeed` | Seconds between your main-hand swings, read out of combat; nil when unknown |
| `s:swingsSince(key)` | Main-hand swings since your last cast of that spell, from Forever's swing timer (`PLAYER_SWING`); nil when no swing was ever seen |
| `s.inMelee` | Your target is within reach of your main-hand swing (Forever's swing timer); nil when the game can't say |
| `s.hasWand` | Something in the ranged slot |
| `s.demon` | Which pet is out, when known (`"Imp"`, `"Voidwalker"`, ...) |
| `s:debuffLeft(key)`, `s:timeOnTarget()`, `s.killTime` | Seconds left on your spell on this enemy; seconds on this enemy; your usual kill time |
| `s.hasPet` | Pet out (`nil` = unknown). In combat: what it was at the pull |
| `s.healthPct` | Your health %. By the game's documentation always hidden, so probably always `nil`: never lean on it |
| `s:known(key)`, `s:ready(key)`, `s:usable(key)` | Spell checks (`nil` = unknown) |
| `s:debuffUp(key)`, `s:totemUp(element)` | Own timers from your casts |
| `s.casting` | What you cast or channel now: `{ key, name, icon, channel, left }`, or nil |
| `s:inRange(key)`, `s.inMelee` | Does it reach your target; are your swings in reach. nil = the game can't say |
| `s:sinceCast(key)`, `s:castsOnTarget(key)` | Seconds since last cast; casts on this enemy this fight |
| `s:enemies()` | Living enemies you cast at in this fight. Not the ones seen dead, nor one you did not touch for 15 seconds with nothing of yours ticking on it |
| `s:buff(keyOrName)`, `s:buffLeft(keyOrName)` | Is it up; seconds left (0 = not up, `math.huge` = no end). In a fight the game hides your buffs: then by the end time read just before it and your own recasts, `nil` when it was never seen. A dispelled buff is not noticed |
| `s.mainHandBuff`, `s.offHandBuff` | A temporary buff on that weapon: true / false / nil (unknown, or no weapon in the off hand) |

Never read game functions inside a profile: use `s`. That keeps profiles safe
from Forever's hidden values and lets the tests run them.

`why`, `label` and `hint` may be a string or a `function(s)` returning one. Use a
function whenever the text names a spell, a pet or a wand the character may not
have yet: `s:have({ "A", "B" })` returns the names of the ones that are known
("A and B", or `nil`). The level sweep (`tests/engine/sweep.lua`) plays every profile from
level 1 to 60 and fails if any text names a spell before it is learned. It takes the levels
from `Data/Spells.lua`, and a talent's from the profile's builds.

Entries also take `minLevel` / `maxLevel`, and `again = true` for a spell cast a few times in a row
(Arcane Blast): the chain normally stops when a step would follow itself; with `again` it goes on
until the entry's own `when` says stop. A `filler` entry with a `spell` follows
the same rules as a priority entry (known, ready, affordable, `mana`, `when`).

The panel's chain strip is built from `priority`, `opener` and `filler`
automatically (`Engine.chain`): it presses each step in a simulation and asks
what comes next.

### macros

```lua
macros = {
  { name = "CC Pull", about = "Shown after /coach macros.",
    body = function(s)                       -- return nil when the spells aren't known yet
      if not s:known("Frostbolt") then return nil end
      return "#showtooltip\n/cast " .. s.spells["Frostbolt"].name
    end },
}
```

Bodies are limited to 255 characters and use the spell names from `s.spells[key].name`.
Write a macro from the spells you know, never from the pull plan: the plan follows mana,
so the key would do a different thing from fight to fight. A change of plan between
fights reloads only the smart key, never the macros.
`ns.Engine.pullPart(profile, plan, s)` gives the pull part of a plan: the buffs and
totems, then the first spell on the enemy. Where somebody else pulls it stops before
that spell (the tank pulls), and it never holds a spell with `cd = true` (a cast
sequence stalls on it, and the cooldown is lost before the fight).

A macro that is no longer wanted gets `keepOnly = true`: it is never created, but a
copy the player still has is rewritten with its `body`, so the button on the bar keeps
working. Use it to turn an old modifier macro into one plain spell. Macros are never deleted.

A macro on a bar lends its key to the spells a plain press casts (`Engine.macroCasts`):
the spell of each `/cast` clause without a `[mod...]` condition, and the
`#showtooltip` spell. A `/castsequence` step or a `[mod:shift]` clause gets no key.
Avoid modifier conditions: `/coach pages` frees Shift+number, so a macro bound to
Shift+1 always casts its `[mod:shift]` clause.
After-fight tips also get `f.demon`, `f.precast` (you cast before combat started),
`f.targets` and `f.elite`.

### smart

```lua
smart = {
  pet = true,                      -- every press also sends the pet in
  attack = true,                   -- every press also starts your auto attack
  skip = { ["Power Word: Shield"] = true },   -- steps with their own key
},
-- A spec whose fight has more choices than one fixed list (mana, number of enemies):
smart = { attack = true, pull = true, combat = "Stormstrike" },
--   out of a fight the key walks the pull plan (a shield, totems, the pull spell);
--   in a fight it only casts `combat`, so it can never stall on a spell that cannot
--   be cast or drop a totem on an add. The coach shows the other spells, each on its own key.
```

The smart key's steps come from the pull plan (`Engine.smartSteps`, through
`Engine.pullPart` for `pull = true`; in a group the key casts nothing on the enemy
before the fight, also without `pull`: then the whole key waits for the fight).

### bar, supplies, milestones

```lua
bars = {                                  -- three bars by purpose, up to 12 buttons each
  fight = {                               -- main bar: entries in bar order, best candidate first;
                                          -- one you cannot use yet takes no button, so the bar has no gaps
    { "macro:CC Pull", "Frostbolt" },     -- a CC macro, else a spell key
  },
  react = { { "book:Blink" }, { "racial:react", "book:Counterspell" } },   -- Action Bar 2; "book:" = not in `spells`
  prep  = { { "book:Arcane Intellect" }, { "book:Conjure Water" } },   -- Action Bar 3
},
supplies = { { item = 17020, name = "Arcane Powder", needs = "Arcane Brilliance", low = 5 } },
milestones = {
  { level = 20, text = "Blink", hint = "Your escape: put it on an easy key." },
  { level = 5, text = "Get a wand", done = function(s) return s.hasWand end },
},
```

A bar has 12 buttons: an entry past the twelfth gets no button of its own. When
an entry finds no free button on its own bar, `/coach bar` and the automatic fill put
it on the first free button of another shown coach bar (fight, react, prep order) and
say so; only then is it "no room". Nothing already on a bar is moved. The automatic
fill writes what it left out to the log (`/coach errors`), not to chat. An entry with
several candidates takes the first one you can use, so a later candidate never shows
while an earlier one is usable: give a spell its own entry when it must be on a bar.

`"racial:fight"` (or `react`, `prep`) is your race's racial for that bar, from `Data/Racials.lua`: the
first one your spellbook has. Put the profile's own entry after it, so other races keep that button.

You do not add the fight racials (Berserking, Blood Fury, Eureka!, Elune's Light) to a profile's
`priority`: `ns.RegisterProfile` adds them to every profile, first on tough fights (an elite or a group),
with `racial = true` in `spells` and left off the smart key.

A milestone with `done` stays on the journey panel until it is done; without it,
it shows for that level and the next. Milestones for every class, and the zones
and dungeons per level, are in `Data/Journey.lua`.

### checklist

```lua
checklist = {
  { buff = { "Lightning Shield", "Water Shield" }, label = "No shield", hint = "Cast it before the pull." },
  { weapon = { "Windfury Weapon", "Rockbiter Weapon" }, label = "No weapon buff", hint = "..." },
  { item = 17030, needs = "Reincarnation", label = "No Ankh", hint = "..." },
  { slot = 18, needs = "Shoot", label = "No wand", hint = "..." },
  { pet = true, needs = { "Summon Imp", "Summon Voidwalker" }, label = "No demon", hint = "..." },
  { check = function(s) return s.level >= 20 and not s:buff("Some Buff") end, label = "...", hint = "..." },
}
```

Buff and weapon checks only nag when you know at least one of the spells.
`needs` = a spell key (or list) the character must know; `minLevel` also works.
Give a `tip` entry an `icon = "Interface\\Icons\\..."` for its row on the journey panel.
A missing entry is shown as the icon of the spell that fixes it: by default the
first spell of its `buff` / `weapon` / `needs` list that you know. Set
`fix = "Spell"` or `fix = function(s) return "Spell" end` to choose another, or
`icon = "Interface\\Icons\\..."` for something that is not a spell. A profile's
`restFix = "Life Tap"` is the icon for low mana.
Add `tip = true` to an entry that is advice rather than something to fix before
every pull (a missing wand, a class quest, a reagent): it then shows on the
journey panel instead. Health and mana checks, and the journey panel's XP,
rested XP, food, talent, trainer, repair and bag lines, are added for every class
automatically (`Engine.journey`).
After a fight, tips get `f.hadPet` (was a pet out at the pull).

### tips

```lua
tips = {
  function(f, s)
    if (f.castCount["Earth Shock"] or 0) >= 2 and (f.endPct or 100) < 45 then
      return "Keep Earth Shock for interrupts; melee is free."
    end
  end,
},
```

`f` is the fight summary: `duration`, `castCount[key]`, `spentBy[key]`, `spent`,
`startPct`, `endPct`, `spentPct`, `swings`, `casts` (list sorted by mana).
Return a sentence or `nil`. At most two tips show, profile tips first.

## What happens when a profile is wrong

A profile that is not a table, has no class, or lists a spell it never defined is skipped with a note
instead of stopping the addon: `/coach errors` shows which one and why. Your `when`, `why`, `advice`
and `tips` functions are called inside a guard too, so an error in one costs that line, not the panel.
Counts you read from the game should go through `ns.API.upTo(n, most)` before you loop over them.

## Testing a new profile

Add `tests/classes/<class>.lua` (copy `priest.lua`, the shortest): give the fake player the spells,
cast them, and check what the panel shows. `tests/run.sh` finds the file by itself. The fake client
returns hidden values in combat where Forever does.

`tests/compare.sh main` plays every profile at every level and prints what the coach shows
differently since `main`: a change of one profile may only change that profile. Tests of the engine
use a frozen Warlock (`tests/fixtures/warlock.lua`), so a guide update never breaks them.
