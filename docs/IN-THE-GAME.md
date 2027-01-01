# What only the game can show

The tests and the pictures run without the game. Here stands what still has to be tried there, and what it has taught before.

## To try

Cedric tries these; each line goes when it is answered. What was different goes to "Learned".

- [ ] Mana: does "about …%" go away when the bar is full?
- [ ] "Low health: eat first": under half health, and gone after eating?
- [ ] The Legacy window (Y): is the next perk lit, with the card beside it?
- [ ] The corner of the `/coach` window: does the page get more room, and is the size kept after a login?
- [ ] *Attacks first* and *Heals first*: do the buttons change places, also a mount or an old rank among them?
- [ ] With a second talent set: does each set have its own buttons? (Nobody could prove it from the client's source.)
- [ ] A flight point that the list names: is it really one you do not have?

## Learned

What the game did that the fake client did not, and what now guards it.

| When | What happened in the game | What guards it now |
|---|---|---|
| 0.15.4 | Marks 20 levels above the talent buttons were "visible" and never drawn | They stand in the DIALOG strata; `talents` |
| 1.5 | Typefaces of our own, set while the addon loads, drew nothing on some texts | Only the game's fonts; `Style.layoutCheck` in `/coach debug` |
| 1.8.0 | The build card stayed on the screen without its window | Looked at each frame; `legacywindow`, `talents` |
| 1.9.0 | "Mana about 53%" with a full bar: free casts were counted as paid | `ledger` |
| 1.10.0 | "Make the window bigger" was built as a zoom, and he meant more room for the page | The council's rule: first a picture and how you read the request; `layout` in eight widths |
