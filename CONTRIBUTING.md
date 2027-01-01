# Working on ClassCoach

What a player sees is in [the guide](ClassCoach/README.md). This page is for who changes the addon.

## Rules

- **Forever only.** The addon calls only functions that the Forever client has, uses Forever's own data, and switches itself off on any other version of the game.
- **Advice only.** Nothing decides in a fight what a key casts.
- **No error reaches the game.** Every refresh, event and click runs inside a guard.
- **Never touch the game's own frames.** Look at them, never change them.
- **Hidden values.** In a fight Forever hides mana, buffs and the enemy's health. An unreadable value means "unknown", never "no".

## Made with AI

Nearly all of ClassCoach is written by Claude Code, with a small council of agents for the larger changes: [docs/COUNCIL.md](docs/COUNCIL.md). What only the real game can prove is in [docs/IN-THE-GAME.md](docs/IN-THE-GAME.md).

## The parts

```
ClassCoach/   the addon: this folder is what a player installs
  Core/       the engine (no knowledge of a class) and API.lua, the only file that reads from the game
  Data/       spells, zones, professions, Legacy points
  Profiles/   one file per class
  UI/         the ring, the journey list, the window; Style.lua holds the parts that all of them are built from
docs/         how to add a class, the template of a profile, the pictures
tests/        tests that run without the game, against a fake client
tools/        generated data, textures, the installer, pictures of the addon
```

To add a class or a spec you need one file: [docs/EXTENDING.md](docs/EXTENDING.md).

## Test

```
tests/run.sh            # everything (needs Lua 5.1: apt install lua5.1)
tests/run.sh robust     # one scenario
luacheck .              # the lint
```

The scenario `robust` is the safety net: event storms, a refresh that keeps failing, damaged settings, and 6000 steps in which every function of the game returns nothing, a hidden value, rubbish or an error. It fails when anything escapes into the game.

GitHub runs the same tests for every pull request.

## See it without the game

`tools/shots` draws the addon inside Blizzard's own Forever interface. It needs an installed game and [wow-ui-sim](https://github.com/Osso/wow-ui-sim); `tools/shots/shot.sh` says how.

```
tools/shots/shot.sh tools/shots/live.lua out.png     # what you see after a login
tools/shots/audit.sh out/                            # every screen of all nine classes, and what does not fit
tools/shots/gallery.sh                               # the pictures in docs/images
```

It proves the look, not the fight: it does not hide values as the client does.

## Install your copy

`tools/install.sh` copies the addon into the game and compares the copy. Then type `/reload`; after a new file, restart the game.

## Release

1. Write what is new for players in `CHANGELOG.md`, under `## <version>`.
2. Give `ClassCoach/ClassCoach.toc` the same version.
3. Tag the commit `v<version>` and push the tag. GitHub runs the tests, uploads to CurseForge and makes a release.
4. Did the look change? Run `tools/shots/gallery.sh`, and put the new pictures in the gallery on CurseForge by hand: its upload interface only takes the addon itself.
5. The description on CurseForge is `docs/CURSEFORGE.md`, pasted as Markdown. Change it there first.
