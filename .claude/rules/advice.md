---
paths:
  - "ClassCoach/Profiles/**"
  - "ClassCoach/Core/{Engine,Lessons,Choices,Prepare,Mana,Tracker,Profiles}.lua"
  - "ClassCoach/Data/{Journey,Professions,Racials,Spells}.lua"
  - "ClassCoach/ClassCoach.lua"
  - "tests/classes/**"
---
# Advice: fights, groups, gear, mana

## Groups

`Engine.job` is the role the group gave you, else the one of the profile. "It attacks you" (`Engine.chased`) and "Your job" (`Engine.groupCard`) use it; who pulls (`Engine.pullsHere`) goes by the profile, because its rotation was written for that role. No threat meter: the game has its own number (`/console threatShowNumeric 1`), and the coach only names it. Which cast to stop, boss tactics and the way through a dungeon are left out on purpose: the client hides them or another addon does it.

## Gear

The journey list says that gear is a problem, never which item is best: no stat weights, scores or item lists (GearQuest and Pawn do that). The rule for an old weapon and where its numbers come from stand in `Core/Prepare.lua`. Pawn and GearQuest are read in `Core/API.lua` only, through `_G.` and `try`, when the line is made; everything works without them, and they are not in `NEEDS`. Quest rewards are left out: the client's own quest log selects a quest before it reads the reward's link, so for another quest nothing is proven.

## Mana

Forever hides mana from addons in combat, and on Cedric's client out of combat too. `Core/Mana.lua` keeps a ledger: exact readings when there are any, else the cost of every own cast, Life Tap's gift, regen from `GetManaRegen` (not `GetPowerRegen`: that is energy or rage in a form) (or a guess) outside the five-second rule, faster while drinking, what a channel such as Evocation gives as it runs (`Mana.pour`), fenced by which spells are affordable. After a login it is unknown (nil), not 100%, until a rest, a full drink or a spell you cannot pay for; it is saved over a `/reload`. Out of combat `Mana.quiet` sees a full bar: the game hides the number but tells of each change (`UNIT_POWER_UPDATE`), and when mana that came back by itself stops, it is full. Whether Forever sends that event for hidden mana is not yet seen in the game. A counted number is shown as "about". What a cast costs is asked at `UNIT_SPELLCAST_START`, or at `UNIT_SPELLCAST_SENT` when nothing is being cast, and matched by its castGUID: a free cast costs nothing. The name in SENT says who got a heal (`API.unitNamed`); the name itself is never kept or traced. In a fight the level may rise again, past a wide line (`Mana.FIGHT_PAD`). `Engine.plan` and the chain spend each step's cost from it (`Sim:pressed`, `Sim:usable`), so the pull plan on the ring follows the mana you have. The `CC Pull` macro does not follow the plan: it is written from the spells you know, so its key does the same thing every fight.

## Bleeds, languages, Hardcore

- A spell with `bleed = true` counts as immune on Elementals and Mechanicals (`State:immune`): no profile checks that itself.
- Compare what the client names in its own language by number: the kind of an enemy (`KINDS`), food, water and potions (`WORD_OF`). What is unknown counts for both, never as "none".
- Also by number: professions (`PROFESSIONS`), a Warlock's demons (`DEMONS`), Healthstones, the food, bed and camp buffs (`BUFF` in Core/Prepare.lua, `twinId` in Data/Professions.lua). In a client that is not English `API.talents` answers nil, because the builds are lists of English names: a table from spell number to name would be the real repair.
- `RANK_LASTS` in Core/API.lua: the ranks of Corruption and Rend that do not last as long as the profile's number (client tables, build 1.60.1.71619). The spell's own text comes first.
- Which enemy is grey comes from the game (`s.target.grey`), never from a formula; whose enemy it is from `s.target.tapped`.
- Hardcore (from 4 February 2027): `s.hardcore` changes only advice that would be wrong there (the way back, the Ankh). No Hardcore mode. Its Legacy points are not built: the live client has no function for them yet.
