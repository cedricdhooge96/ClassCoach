---
paths:
  - "ClassCoach/UI/**"
  - "ClassCoach/Media/**"
  - "tools/shots/**"
  - "tests/engine/{ui,layout,focus,trace}.lua"
---
# What ClassCoach draws

## Drawing in the game

The coach is drawn only with what Forever has: flat colour textures, texture files (32-bit TGA, sides a power of two, white on transparent and tinted in game), a mask for round icons, status bars, and the game's own fonts. There are no vector shapes and no letter-spacing. Since 1.7 the frames wear the game's own art: `Style.art(texture, atlas name)` asks `C_Texture.GetAtlasInfo` first, and a part without its art falls back to flat colours. Behind a panel: opaque colours, because thin white blends differently from client to client. A design is drawn on a 1365 x 768 grid so sizes copy straight into the code.

- **The button on the card of the journey list** (cast a spell) is the 12th secure button of `UI/Click.lua`: it lies over the card's own button by its place on the screen, out of combat only, never anchored to the list.
- **Mana is a status bar.** In combat the value is hidden; `StatusBar:SetValue` is the call that accepts it. Do not build a mana ring.
- **Your health** is hidden out of combat too. `API.drawHurt` lets the game draw a board of ours by a curve (`UnitHealthPercent`, then `SetAlpha` with the hidden answer): never read or set the alpha of `Panel.frame.hurt` elsewhere, and let nothing depend on whether it is seen.
- **Secure frames** (the click-to-cast buttons) are created, shown, hidden, moved and given attributes out of combat only, and are never anchored to an insecure frame that moves. `tests/mock.lua` raises an error when a test breaks that rule.
- **Frames over the game's own buttons** (talent marks, bar highlight) are children of `UIParent`, anchored to the button, with the mouse off.
- **Text uses the game's own font objects** (`Style.text` picks one by size). ClassCoach had typefaces of its own up to 1.5: set while the addon loaded they drew nothing on some texts. Do not add them again.

## Texts, and the size of the window

- A long text is a list, not a block: `Style.list` makes a point of every line, and a line "Name: words" gets its name as a heading (`Style.split`), also in a tooltip of several lines. Write jobs, challenges and warnings in that form.
- The corner of the window (`grip` in `UI/Window.lua`) changes its width and its height, never the size of its letters (Cedric, 1 January 2027: as a web page in a browser, not a zoom). `ClassCoachDB.window`, clamped to the screen.
- No page has a fixed width. A page lists its pieces in `page.flow`, and `UI/Flow.lua` places them at the width there is: blocks (`start`) stand in up to three columns of at least 340, `wide` pieces go over all of them. A piece that holds more than one text has a `fit(width)` that lays it out and sets its height. `layout` looks at every page in eight widths.
- A text that names a city, trainer or dungeon of one side goes through `Kit.side` or a function of `s.faction` (`API.faction`: the game's word, else by race).

## Debug trace

`UI/Trace.lua` works like QuestieTrace (idea only; its code is GPL and is not used): off until the player switches it on (the settings page "Report a mistake", or `/coach trace consent`; nothing asks at login), sessions of every character recorded into `ClassCoachTrace.sessions` (the account's saved variables, written at /reload and logout), at most 10 sessions of 3000 lines, `/coach trace` status/export/clear/consent. Never record a player's name, a realm name or a player GUID (`Trace.clean`, `Trace.unit`). With Cedric's approval Claude reads `_forever_\WTF\Account\<account>\SavedVariables\ClassCoach.lua` to debug.
