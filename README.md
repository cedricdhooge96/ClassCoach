<img src="docs/logo/logo-400.png" alt="ClassCoach logo: a gold ring around a lantern flame" width="128">

# ClassCoach

A coach for beginners in **World of Warcraft: Forever** (client 1.60.x). One ring under your character shows the next spell to press, its key, and why. Around it: what is missing before a fight, what you already cast and what comes next. It gives advice only: it never presses a button for you.

**What it does, the commands and the classes: [ClassCoach/README.md](ClassCoach/README.md).** That file is also the one a player gets with the addon.

**Forever only.** The addon calls only functions that the Forever client has, uses Forever's own data (spells, talents, zones, dungeons, XP buffs), and switches itself off on any other version of the game.

Adding a class or a spec is one file: see [docs/EXTENDING.md](docs/EXTENDING.md).

## Install

Copy the `ClassCoach` folder into
`World of Warcraft\_forever_\Interface\AddOns\`, then restart the game.
Type `/coach` in the game for the settings window.

## Layout

```
ClassCoach/   the addon (copy this folder into AddOns)
docs/         how to add classes, a profile template
tests/        offline tests against a fake game client
tools/        the generated data (spells, talent links), the textures, the logo, the installer
```

## Credits

See [ClassCoach/README.md](ClassCoach/README.md#credits). The tables that turn an Icy Veins or Warcraft Tavern talent calculator link into talent names (`ClassCoach/Data/TalentLinks.lua`) come from [Zbuilds](https://github.com/Zael98/Zbuilds) by Zael98, MIT License.

## Tests

```
tests/run.sh                    # everything (needs Lua 5.1: apt install lua5.1)
tests/run.sh robust             # one scenario
luacheck .                      # the lint
```

The `robust` scenario is the safety net: event storms, combat lockdown, a refresh that keeps failing, damaged saved settings, broken profiles, and 6000 steps in which every game function randomly returns nothing, a hidden value, rubbish or an error. It fails if anything escapes into the game, if a loop runs away, or if the addon leaves a stray global name behind.
