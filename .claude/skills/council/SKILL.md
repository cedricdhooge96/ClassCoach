---
name: council
description: How ClassCoach decides and checks a change. Use it at the start of every change to the addon, before the first edit, to choose how much of the council it needs (often none), and again at the end to write down what was learned. Also when Cedric says "council", "tactician", "devil's advocate" or asks for a second opinion.
---
# The council of ClassCoach

Independent seats, each with evidence that the others do not look at, and one decider: you, the main session. They never talk to each other, there is no vote,
and how many agree is no proof. Why it is built like this: [docs/COUNCIL.md](../../../docs/COUNCIL.md).

## 1. Choose the size first, and say it in one line

| The change | Council |
|---|---|
| **Small**: a text, a number, a clear fault with a test that fails | None. Tests and lint |
| **Medium**: other advice in a fight, a new line on the list, a screen that changes, a new function of the game | The one or two seats it touches, once |
| **Large**: a new feature, anything that writes to bars, keys, macros or saved data, a new direction | Two to four seats on the request; you write the proposal; then the devil's advocate |

In doubt the smaller one. Never more than five agents for a change, and one round. More only when Cedric asks.

| Seat | Its question | Its evidence |
|---|---|---|
| `tactician` | Is it the right thing to press? | Forever's guides, the sweep |
| `newcomer` | What do I do now? | Pictures and words only, never the code |
| `client-engineer` | Does the real client do this? | The client's source, the mock |
| `veteran` | Did we do this before, is it worth it? | git, the logs, other addons |
| `devils-advocate` | Should it exist, and what breaks it? | The finished proposal |

### Which model does what

| Step | Model, effort | Why |
|---|---|---|
| Deciding and building (the main session) | Opus, medium | It holds the whole context, and one wrong decision costs more than all seats together |
| `tactician`, `client-engineer` | Opus, medium | A mistake they miss teaches a player the wrong key, or loses his buttons |
| `newcomer`, `veteran` | Sonnet, medium | They read words, pictures and history: easy to check, half the price |
| `devils-advocate` | Sonnet, high | Has to dig; on its first run it broke the proposal of an Opus session |
| Repetitive edits over many files, with a test that proves them | Sonnet, medium | The test judges, not the model |
| A lookup, a build, a test run, a picture | No agent | A command is free |

**Hard rule of Cedric: never higher than Opus with medium effort, in any step, also for agents outside the council.** So no Fable, and no Opus with high effort; only he changes that, for his own session with `/effort`. Sonnet may go to high. A seat costs about a dollar at list prices (measured on 1 January 2027), and most of that is what it reads. So give it the
three files that matter in `material`, and not "look at the repository". A seat that proves nothing in ten runs goes down a model, or out.

## 2. Before you build

1. **A screen, or something the player will see changing: show Cedric a picture or a sketch and say in one line how you read the request.** Up to 1.10 "make the
   window bigger" was built as a zoom while he meant more room. When he works elsewhere ("work autonomously"), write down your reading in the proposal and let the newcomer judge it against his words.
2. Large: write the proposal as numbered decisions in a scratch file, with what is *not* built and "done means" (what you can see or test when it is right).

## 3. Run it

Workflow `council` (not found? It was added after this session began: give `scriptPath` `.claude/workflows/council.js` in full), with `args`: `{ request, seats, proposal, material, devil }`.
- Large, first time: `{ request: <his words>, seats: ["tactician", "client-engineer", ...] }`. Then the proposal, then `{ request, proposal: <path>, material: [<findings>], seats: [], devil: true }`.
- Medium, or a review of what you built: `{ request, seats: [...], material: ["git diff main", <pictures>] }`.

## 4. Decide

- One proven objection weighs more than four approvals. A finding without proof blocks nothing.
- Check a defect yourself before you repair it: a test that fails, a line in the source, a picture.
- Taste and direction are Cedric's. What only the game can show goes to [docs/IN-THE-GAME.md](../../../docs/IN-THE-GAME.md).

## 5. Learn: this is the part that makes it better

1. One line in [docs/COUNCIL-LOG.md](../../../docs/COUNCIL-LOG.md): the change, the seats, what was proven and repaired, what was wrong.
2. Cedric found something in the game that the tests did not: first make `tests/mock.lua` or a scenario fail in the same way, then repair it, then write it in docs/IN-THE-GAME.md.
3. Every tenth line of the log: a seat that rarely proves anything is rewritten or removed. A mistake made twice becomes a test, not a longer instruction.
