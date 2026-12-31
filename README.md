<img src="docs/logo/logo-400.png" alt="ClassCoach logo: a gold ring around a lantern flame" width="128">

# ClassCoach

A coach for beginners in **World of Warcraft: Forever** (patch 1.60.x). It shows which spell to press next, its key, and why. Between fights it says what to do and what comes at your next levels. It gives advice only: it never presses a button for you.

![Before a fight: a list of what to do first, the spell to start with and its key](docs/images/before-a-fight.png)

## What you get

| | |
|---|---|
| ![The journey list: your level, one thing to do now, and what comes next](docs/images/journey-list.png) | **One thing to do now.** Where to quest, what to train, what to buy or repair, and your road to 60. |
| ![The page How you fight on parchment, with each spell, its key and why](docs/images/how-you-fight.png) | **Learn your class.** Your own spells, in the order you press them, and the reason for each. All nine classes and all their specs. |
| ![The page Action bars, with every bar and what stands on it](docs/images/action-bars.png) | **Bars that make sense.** The fight, emergencies, buffs and travel each on their own bar. One click fills them, one click puts yours back. |

More pictures are in [docs/images](docs/images). They were made outside the game, with the game's own interface and art.

## Install

- **CurseForge:** search for *ClassCoach* in the app, under World of Warcraft: Forever, or open [the project page](https://www.curseforge.com/projects/1843170).
- **By hand:** close the game, copy the folder `ClassCoach` into `World of Warcraft\_forever_\Interface\AddOns\`, and start the game.

Then log in: the setup opens by itself. `/coach` opens the window at any time.

## Read more

| For | Document |
|---|---|
| Players | [The guide](ClassCoach/README.md): the first five minutes, commands, classes, questions |
| Players | [What is new](CHANGELOG.md) |
| Whoever wants to change the addon | [CONTRIBUTING.md](CONTRIBUTING.md): the parts, the tests, the pictures, a release |
| Whoever adds a class or a spec | [docs/EXTENDING.md](docs/EXTENDING.md): the format of a profile |

Something wrong in the game? Type `/coach debug` and paste the report in [an issue](https://github.com/cedricdhooge96/ClassCoach/issues).

## Credits and license

The addon is under the [MIT License](LICENSE). Whose ideas and data it uses: [the credits](ClassCoach/README.md#credits).
