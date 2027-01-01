---
paths:
  - "ClassCoach/UI/{Guide,Talents,LegacyWindow,Legacy}.lua"
  - "ClassCoach/Core/{Builds,Legacy}.lua"
  - "ClassCoach/Data/{Legacy,TalentLinks}.lua"
  - "tests/engine/{talents,legacy,legacywindow}.lua"
---
# The talent window and the Legacy window

## Talent window

Forever's talent window is `PlayerSpellsFrame.TalentsFrame`; talents live in the traits system as ONE tree per class holding all three specs. ClassCoach finds talents by name and lays its own frames over the game's buttons (never as their children, never taking clicks): the glow, numbered discs, veils over talents outside the build, and a draggable build card. It learns a talent only when the player clicks the opt-in "Learn now" (`API.learnTalent`: `C_Traits.PurchaseRank`, then `C_ClassTalents.CommitConfig` for the last selected loadout, as the talent window's Apply does; refused while the window holds unapplied changes, rolled back when the game says no; out of combat only). The game's UI source for this exact client is the `forever` branch of github.com/Gethe/wow-ui-source.

- `UI/Guide.lua` holds what the talent window and the Legacy window share: the glow, the marks, the card with the painted head (`Style.painting`, `Style.frame`), where the card stands (`talentCardPos`, `legacyCardPos`) and the look each frame whether the window is still there. The coach's refresh alone is not enough for that: a refresh that failed left the card on the screen without its window (1.8.0).
- The marks, the glow and the veils draw in the DIALOG strata (level 20, under the game's dialogs), not a few levels above the buttons: in game (0.15.4) frames placed 20 levels above the talent buttons in the same strata were "visible" yet never drawn. The glow only shows with an unspent point; the Next tag always.

## Legacy points

Points of the account, at most 16 to spend per character (for now: read `maxQuantity`), in three trees with a traits config of their own (`C_Traits.GetConfigIDByTreeID`, never `C_ClassTalents`). `API.legacy` reads them, `Engine.legacy` picks the order, `/coach legacy` shows it. The coach never spends one: an applied point only comes back at a trainer for gold. Perks are found by node number, never by name. A clicked perk that waits for Apply counts as spent, in the ranks and in the points (`excludeStagedChanges` false, as the game's own window). When the client does not say which perks you have, the page shows the order without "you have" and the journey list says nothing. The perk Talented moves talent points forward: `Engine.bringsTalent`. Written from the client's interface code (build 1.60.1.71619), not yet tried in game; `/coach check` prints what it reads.

In the game's own window (`UI/LegacyWindow.lua`) the next perk is lit as a talent is. The perks are buttons of `LegacySystemFrame.TreePage.LegacyTreeTraitPanel` (`EnumerateAllTalentButtons`, `GetNodeID`), one tree at a time (`GetTalentTreeID`), and the same buttons show another perk after a change of tree: a mark is checked against its node each frame. In the mock it is `M.legacyWindow`.
