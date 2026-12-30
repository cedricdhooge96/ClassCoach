# ClassCoach

A coach for beginners in **World of Warcraft: Forever**. One ring under your character shows the next spell to press, its key, and why. ClassCoach gives advice only: it never presses a button for you.

It works in Forever (patch 1.60.x) and in no other version of the game. There it prints one line and does nothing.

## What it shows

- **The ring.** The spell to press now. Left of it: what you already cast on this enemy. Right of it: what comes next. Only spells that your character has learned.
- **Before a fight.** Left of the ring: what is missing (a buff, your demon, mana), as the spell that fixes it. Click the icon to cast it.
- **Your damage over time.** Above the ring: an icon for each of your spells on this enemy, with the seconds it has left.
- **The button to press.** It lights up on your action bars. When the spell is on none of your bars, it lights up in your spellbook, so you can drag it from there.
- **After a fight.** Above the ring, for a few seconds: how it went, and one thing to do better in the next fight. After a death: why, and how to get back.
- **In a group.** The coach waits for the tank, says what your job is (damage, tank or healer), and warns you when an enemy turns to you.
- **What to use.** Which blessing, armor, aura or stance to use now, why, and when another one is better. Below it: your job in a dungeon group.
- **Your talents.** In the game's talent window the next talent of your build is lit.
- **Your Legacy points.** Which perk to take next for what you like to do, why, and which points are the least work to earn. ClassCoach never spends one for you.
- **The journey list.** Everything outside the fight: where to go, what to train, food, repairs, an old weapon or an empty slot, professions, and what matters most at your level. At 60 it says what to do next there. Right-click a line to put it away; right-click "1 put away" at the bottom to bring it back.

## Install

1. Close the game.
2. Copy the folder `ClassCoach` into `World of Warcraft\_forever_\Interface\AddOns\`. The file `ClassCoach.toc` must be directly in it: `AddOns\ClassCoach\ClassCoach.toc`.
3. Start the game. On the character screen, open AddOns and tick **ClassCoach**.

An update works the same way. Close the game first: `/reload` does not load new files.

## The first five minutes

The setup page opens by itself the first time you log in with a character. `/coach setup` opens it again. It has three steps:

1. **Lay out your action bars.** *Fill empty buttons* puts your spells on free buttons and moves nothing. *Reset to the coach's layout* makes your bars exactly the coach's: the fight on your main bar, emergencies on Action Bar 2, buffs on Action Bar 3. Is Action Bar 4 on too? Then travel and supplies go there, around what you already have on it. The page *Action bars* in `/coach` says which spells go where, and why. *Undo* puts back what was there. If Action Bar 2 or 3 is switched off, the page tells you where to turn it on. *Use Shift+1 to 6* gives the emergencies keys: the same number as the fight spell under it, with Shift. A key you use for something else is left alone.
2. **Follow a talent build.** You follow the build for your class from the start. To follow one from a guide, type `/coach build` and the link of Icy Veins' or Warcraft Tavern's talent calculator.
3. **Place the coach.** Drag the ring to where you like it. *Play the demo* shows everything the coach can show.

## Commands

| Command | What it does |
|---|---|
| `/coach` | Opens the settings window. The minimap's addon menu does the same |
| `/coach use` | Which buff, armor or stance to use now, and why |
| `/coach legacy` | Your Legacy points: which perk to take next, and why |
| `/coach bar` | Puts your spells on empty buttons of your action bars |
| `/coach build` | Your talent build, and where you are in it |
| `/coach demo` | Shows everything the coach can show, so you can place it |
| `/coach last` | The report of your last fight again |
| `/coach debug` | Something wrong? This makes a report, and says where to send it |
| `/coach help` | This list |

## Classes

Every class has a guide for each of its specs. The first one of each class is the default: you get it until your talents point to another one.

| Class | Spec | Role | For whom |
|---|---|---|---|
| Druid | **Feral** | damage | The default. A cat against one enemy, a bear against several |
| Druid | Feral Tank | tank | A bear who holds the enemies for the group. For one evening as tank: `/coach spec Feral Tank` |
| Druid | Balance | damage | Spells from far away, later as a Moonkin |
| Druid | Restoration | healer | Heals the group, and still fights when alone |
| Hunter | **Beast Mastery** | damage | The default, and the easiest start: your pet takes the hits while you shoot |
| Hunter | Marksmanship | damage | Big, slow shots, standing still |
| Hunter | Survival | damage | Shoots until about level 30, then fights up close with traps |
| Mage | **Frost** | damage | The default, and the safest alone: it slows and freezes enemies before they reach you |
| Mage | Arcane | damage | Short bursts of strong spells: hits hard and drinks a lot |
| Mage | Fire | damage | For later: up to level 45 it plays like Arcane, then big fire spells |
| Paladin | **Retribution** | damage | The default, and the best start: playing alone with a big two-handed weapon |
| Paladin | Protection | tank | Holds enemies in dungeons with a shield and takes the hits |
| Paladin | Holy | healer | Heals a group; alone it fights with Holy spells |
| Priest | **Discipline** | healer | The default: wand and shield when alone, a strong healer in a group |
| Priest | Holy | healer | For healing groups; slow when you play alone |
| Priest | Shadow | damage | The fastest Priest alone from level 40; damage in groups |
| Rogue | **Combat** | damage | The default, and the easiest start: face to face, with any one-hand weapon |
| Rogue | Assassination | damage | From level 40, with two daggers and strong poisons |
| Rogue | Subtlety | damage | From level 30: strikes from hiding and makes enemies bleed |
| Shaman | **Enhancement** | damage | The default, and the best choice for playing alone: up close with a big weapon |
| Shaman | Elemental | damage | Throws lightning from far away. Slower alone, good from level 30 |
| Shaman | Restoration | healer | Heals groups in dungeons. Not for playing alone |
| Warlock | **Affliction** | damage | The default, and the easiest start: slow damage, a demon in front, heals itself |
| Warlock | Demonology | damage | For players who want their demon to do much of the killing |
| Warlock | Destruction | damage | Big fire spells, best in dungeons; runs out of mana the fastest |
| Warrior | **Protection** | tank | The default: shield up, safe alone, and ready to tank dungeons |
| Warrior | Arms | damage | One big weapon, hard hits, strong against two enemies at once |
| Warrior | Fury | damage | Two weapons and fast swings; weak at first, better from level 36 |

The coach picks your profile from your talents. You can pick one yourself: `/coach`, page *Coach*.

## Good to know

- **Forever hides a lot from addons in a fight**: your mana, your buffs, the enemy's health and its debuffs. The mana bar under the ring is real, because the game draws it. The timers are counted from your own casts, so they are close but not exact.
- **Nobody's health can be read in a fight.** A healer gets advice on spells and mana. Whom to heal is your choice.
- **An icon can be clicked before a fight only.** In a fight, press your keys.
- **Your action bars are never hidden, moved or resized by ClassCoach.** If they disappear, `/reload` brings them back, and `/coach debug` has the game's own report on what was blocked.
- **Bartender4, Dominos and ElvUI** use the game's own buttons and keys, so the coach can fill their bars, show their keys and light their buttons. Not yet tried in the game with each of them.
- **`CC` macros.** Up to five for each character, only where a plain button cannot do the same. `/coach macros` makes them and says what each does and why. `/coach bar` puts them on a button. If you change one, it is yours: ClassCoach leaves it alone.
- **Heal yourself, or a friend you point at.** Hold Alt and press any heal: it goes to you. For a friend, switch on Mouseover Cast in Esc > Options > Combat. Both are options of the game itself.
- **Other languages.** A spell is found by its number, then by its English name. In another language a spell can be missing from the advice.

## Something is wrong

Few people have played with version 1.0 yet. It was tested outside the game, for every class and level, so a mistake in the real game is possible. Please tell us.

Type `/coach debug`. A window opens with a report and an address: github.com/cedricdhooge96/ClassCoach/issues. Copy the report and paste it there. No player names are in it.

If a mistake is hard to find, you can record a **debug trace**. It is off until you switch it on: `/coach`, page *Report a mistake*.

- It writes down your target (an enemy by name and level, a player only as "a player"), each cast and where it landed, resists, the start and end of each fight, and what the coach showed: the ring, the next steps, your mana, the timers. It also notes the lines of the report.
- It never writes down player names, realm names or player ids.
- It stays on your computer, in ClassCoach's own saved file (`WTF\Account\<account>\SavedVariables\ClassCoach.lua`). At most 10 sessions of 3000 lines: the oldest go first.
- `/coach trace export` shows it to copy, `/coach trace clear` deletes it.

## Credits

- The ring, the true mana bar, the pulse, the demo and the drink reminder take their ideas from **Sigil** by Narsil (github.com/thaoms/sigil), an addon for Forever. No code and no artwork were taken: Sigil is all rights reserved.
- The tables that read talent calculator links come from **Zbuilds** by Zael98 (github.com/Zael98/Zbuilds), MIT License.
- The profession steps follow the Forever guides on **wow-professions.com**.
- The advice on Legacy points follows **Method**, **Icy Veins** and **Spawnwise**; its page names them, with their dates.
- The guides behind each class are named on the page *What to use*, with their dates.
- ClassCoach itself: MIT License.
