---
paths:
  - "ClassCoach/Game/Bars.lua"
  - "ClassCoach/Core/Keys.lua"
  - "ClassCoach/Core/API.lua"
  - "ClassCoach/UI/*Glow.lua"
  - "ClassCoach/UI/Spellbook.lua"
  - "ClassCoach/UI/Click.lua"
  - "tests/engine/{bars,whichbar,undo,macros}.lua"
---
# Action bars, keys and macros

## The game's frames are looked at, never changed

Cedric's action bars have vanished in fights more than once and no cause was found in this addon. Whatever the cause, ClassCoach must never be it:

- Never call a method that changes a frame the addon did not create (`Hide`, `Show`, `SetShown`, `SetAlpha`, `SetPoint`, `ClearAllPoints`, `SetParent`, `SetScale`, `SetSize`, `SetAttribute`), never write a field on one, never register a state driver on one. That covers the action bars and their buttons, `UIParent`, the talent window. Reading (`IsShown`, `GetWidth`, `button.action`) and anchoring the addon's own frame to one are fine.
- No `hooksecurefunc`, no opening the game's settings or panels, nothing from `EditModeManagerFrame` or `ActionBarController`. ClassCoach's settings are its own window (`UI/Window.lua`); it does not join `UISpecialFrames` (a table of the game's): Esc is handled by the window's own keyboard script, and only out of combat (`SetPropagateKeyboardInput` is never called in a fight).
- The spellbook (`PlayerSpellsFrame.SpellBookFrame.PagedSpellsFrame`) is read like the talent window: its frames and their `spellBookItemInfo`, never a page turned. In the mock it is `M.spellbook`, built from `M.gameFrame` with readable `fields`.
- `tests/mock.lua` builds the game's bars with `M.gameFrame`: any change raises an error and lands in `M.violations`, which every scenario checks at its end. The `bars` scenario also scans the source. A new game frame the addon reads goes into the mock as a `M.gameFrame`, not as a plain widget.
- Never switch a bar on for the player, not with `Settings.SetValue("PROXY_SHOW_ACTIONBAR_n")`, `SetActionBarToggles` or `MultiActionBar_Update`: on Forever that makes the main bar vanish in every fight until /reload (WoWUIBugs 888). Ask him (`C.barsMissing`), in the words of his own client (`API.word`). `IsShown` of a bar says yes when Edit Mode hides it: read `visibility` (`API.barTrouble`).
- One table of bars (`BARS` in `Core/API.lua`), one of what goes where and why (`C.PLACES` in `Game/Bars.lua`): fight, react, prep, and bag on Action Bar 4 only while the game says that it is on. `/coach bar` and `reset` fill the main bar of every stance and form, also those not on screen (not yet seen in the game). A reset works around the player's own buttons on Action Bar 4; what finds no room there goes to Action Bar 5 when that is on, else beside the buffs (`resetPlan`). The Hearthstone is the first entry of every `bag` list.
- Key bindings change on a click only (`C.shiftKeys`, Shift+1 to 6 for Action Bar 2): never a key that does something else, and what each did is noted for undo.
- Bartender4, Dominos and ElvUI hide the game's bars but keep its slots and binding names. While one draws them (loaded, and `MainActionBar` not on screen: ElvUI can run with its bars off) nothing is called switched off, and `API.barButton` looks at their buttons (`IsVisible`, `GetAttribute`), again before each light.
- Who can heal has two orders of one list: `bars.fight` (alone) and `bars.group` (heals first), the same entries. `C.orderBar` lets the buttons change places on a click (`Engine.sortBar`, `API.swapActions`), so nothing can be lost. Rejected on 1 January 2027: a switch by itself when you join a group, the second page of the main bar (it hides the bars of forms), two remembered layouts (new spells get lost), and changing the guide with the bars (a cat was told to heal).
- The coach never turns the page of the main bar (`SetActionBarPage` runs the code of WoWUIBugs 888): it asks for a click on the arrow.
- Bar layout: `Engine.bars` numbers what you can use right now 1, 2, 3... per bar (no gaps); `barFixed` keeps each entry on the button of its place in the profile's list. `/coach bar` and the automatic fill only use free buttons and never move one; only `/coach bar reset` re-orders. What a reset replaced is remembered per talent set (`ClassCoachCharDB.barBackup[1 or 2]`) until every button is back; the items the coach placed are in `coachItems`, and only those, or a weaker one of the same kind in your bags, are ever replaced by a fill.
- With the game's gamepad interface (`API.gamepad`) the game itself hides the keyboard bars: nothing is called missing, no key is shown, no automatic fill runs.
- `C.watchBars` notices when the bars leave the screen and reports the frame and what the game blocked (in `/coach debug`). It only reads.

## Macros

A `CC` macro is rewritten only while it still holds exactly the text ClassCoach last wrote (`ClassCoachCharDB.macros`): up to 1.1 a macro the player had changed was overwritten at the next login. A macro that ClassCoach stops making is never deleted or emptied, because it may sit on a button the player uses. There is no switch for the updates since 1.6; a saved `autoMacros = false` still says that a text from before 1.2, when nothing was written down, is not to be taken for ours (`C.macroState`).
