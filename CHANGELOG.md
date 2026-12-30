# ClassCoach: what is new

## 1.6.0

**Playing with others**

- **Your job in this group.** In a dungeon the first line of the journey list is your job: damage, tank or healer. Put your mouse on it for what the others expect of you, and one tip for your class. After five dungeons in that role the line goes away. `/coach use` always has the text.
- **"It attacks you".** You are not the tank, and the enemy turns to you? The line under the ring says what to do.
- **Quiet.** In a group the report after a fight only comes when it has advice, or after a long fight with an elite. `/coach last` has every report.

**When you die,** the report says why, as one thing to do differently: too many enemies at once, an enemy far above you, too little mana. Under the ring stands how to get back: also when a Soulstone or Reincarnation can do it, and what the Spirit Healer costs.

**At level 60** the journey list no longer talks about XP and leveling. The first line is what to do next. Done, or not for you? Right-click it, and the next thing takes its place.

**Fewer settings**

- **The sound** is now part of "When a new key is needed": nothing, a pulse, or a pulse and a click. Your choice comes with you. The "Ready check" sound is gone.
- **Always on now:** your `CC` macros learn new spells (had you switched that off? Then they stay as they are, until you type `/coach macros`), and the journey list stays on screen in a fight.
- **Gone:** ClassCoach's own typefaces (the download is less than half as big), and your settings as a line to share.
- The pages "Look" and "Professions" are now part of "Coach" and "Journey".

**Fewer commands.** Gone are `/coach` `smart`, `tips`, `fonts`, `share`, `hide`, `show`, `talents`, `layout`, `errors` and `bars`. `/coach debug` holds what most of them told. To hide the coach, type `/coach set showCoach off`.

**Less memory:** after you log in, ClassCoach only keeps the guides of your own class.

## 1.5.0

**The journey list looks at your gear.** One line at most, about what helps you soonest:

- **Broken gear** by name, or low durability. At a vendor who repairs you now see one line about it, not two.
- **An old weapon.** From level 12 the list says when your weapon, wand or bow was made for a much lower level, and where to get a new one. If a better one of the same kind is in your bags, it names that one. Right-click puts the line away until you wear another old weapon.
- **Empty slots,** from level 12.

**A hard enemy:** the coach now also says when your old weapon or broken gear makes the fight harder. For an enemy far above you it no longer says that most of your attacks will miss: nothing we found proves that.

**Do you have GearQuest or Pawn?** The coach points you to GearQuest's list, and does not name an item from your bags that Pawn calls no better. You need neither of them.

**Gone:** the Priest's lines "A better wand" and "A much better wand". They also came when you already had that wand.

## 1.4.0

**The journey list says what matters now**

- **One sentence under "Quest in"** says what to do first at your level, and why. For example: save your gold for riding, or run each dungeon once for its quests.
- **Better places to quest.** About half of them were wrong. The list now names zones with many quests for your level, and up to level 17 the one next to your race's first zone. A Skyborne stays on Zephras Isle until level 13.
- **When to leave a zone, and what to do before a dungeon:** put your mouse on "Quest in". City of Dalaran needs a quest first, and Dire Maul's east side is open from 56.
- **Your first mount and Dual Specialization** stay on the list until you have them, up to level 50. They used to go away at 42, when most players can just pay for them.
- **The Cozy Sleeping Bag** quests start at the Burned-Out Remains for both sides. The place it named for the Alliance was wrong.
- **Professions** say who sells a recipe that no trainer teaches.

**Do not want a line? Right-click it.** It goes away for this character. Right-click "1 put away" at the bottom to bring it back. Lines you need every time, such as "Bags full", stay.

**Gone:** the settings "My first profession", "My second profession" and "Suggest First Aid, Cooking and Fishing". What you chose there still counts, until you pick another goal for your professions. Five tips in `/coach tips` that the list already says are gone too.

## 1.1.0

**Close the game and start it again after this update:** files were removed.

**The smart key is gone**

- **What:** the one key that walked through the coach's plan, with its setting, its step on the setup page and its command.
- **Why:** it was a fixed list, made before the fight. The game does not let an addon change a key in a fight, so the key could not follow what really happened. The ring can.
- **Use instead:** press the key the ring shows. `/coach bar` puts your spells on empty buttons of your action bars, and the button to press lights up. Before a fight you can also click an icon to cast it. The `CC` macros stay.
- **Your key comes back.** At your first login the key you used does again what it did before, and the chat says so. If that was not remembered, the chat tells you which key is free now.

**Faster:** reading your talents takes much less work for your computer.

## 1.0.0

A large update. Your settings, your talent build link and the place of the ring and the journey list come with you.

**Restart the game after this update.** There are new files, and `/reload` does not load those.

**Few people have played with this version yet.** It was tested with a copy of the game's rules on a computer, class by class and level by level, but hardly in the real game. Does the coach say something odd? Type `/coach debug`: it makes a report to copy, and gives the address to send it to.

**New**

- **All nine classes.** Warrior, Rogue, Hunter and Druid are new, and every class now has a guide for each of its specs (the Druid has two for Feral: cat and tank). The coach finds yours from your talents, or you pick it: `/coach`, page Coach.
- **What to use** (`/coach use`): which Blessing, armor, aura, stance or weapon buff to use now, why, and when another one is better. Click a friend before a fight, and the ring says which Blessing or other buff he needs. The coach also says how many in your group have none.
- **Legacy points** (`/coach legacy`): which perk to take next for what you like to do, why, and which points are the least work to earn. The coach never spends one for you.
- **A setup page.** It opens once for each new character and helps you with your action bars, your smart key, your talent build and the place of the ring.
- **Rage, energy, combo points, stances and forms** are understood, so the ring also works for fighters and shapeshifters.
- **"Step closer"** when a spell does not reach, "pick an enemy" when you have none, and in a group the ring waits for the tank.
- **`/coach debug`** makes that report. No player names are in it.
- **The journey list** knows the zones and dungeons of both sides and the starting zone of your race.

**Different**

- **A new Mage starts as Frost**, no longer as Arcane: it is the safest way to play alone. With points in Arcane talents you stay Arcane.
- **A macro does one thing.** The `CC` macros no longer do something else with Shift or Ctrl, and `CC Pull` casts the same spell in every fight.
- Did you pick a talent build by its number? Then pick it again with `/coach build`: the lists are new.

**Better**

- The count of your mana is closer to the truth: level-ups, potions, drinks, forms and long fights are counted.
- A dodged strike, a destroyed totem and a resisted spell are noticed.
- Undo after a bar reset puts back every button it can, and remembers the rest. Filling the bars never takes a button of yours.
- When you pick another smart key or switch it off, your old key does again what it did before.
- The ring and the journey list keep their place when you change their size. In a group the list makes room for your party.
- The icons beside the ring let your mouse through in a fight, when you lock the panels, and when you switch off "Click an icon to cast it".
- At a level-up the note about what to train and which talent to take stays on screen after the fight.

**Simpler: these switches are gone**

There were 47 settings, now there are 30. What these switched is always on now, also if you had it off:

- the mana bar, the soft light under the coach, and how far it fades when you are ready
- the warning about an enemy you should not fight, and no new damage over time on an enemy that is nearly dead
- the light on a missing spell in your spellbook
- the look of the next talent, the dimmed talents, the build card and the talent note at a level-up
- the reminders for food, rest, trainer, repairs, supplies and professions, and the zones and dungeons in the journey list

Fight tips no longer go to the chat window: they stand above the ring, and `/coach last` shows them again.

Do you want less on your screen? Two switches help most: **Guide me in the talent window** (page Talents) and **Show the journey list** (page Journey).
