# The council: how ClassCoach is made with AI

Nearly all work on ClassCoach is done by Claude Code. This page says how that is organised, and why. The parts:

| Part | Where |
|---|---|
| What is always true (rules, layout, workflow) | `CLAUDE.md` |
| When to use the council, and how to decide | `.claude/skills/council/SKILL.md` |
| The seats: one file each, with their question and their evidence | `.claude/agents/` |
| Rules by subject, loaded when a file of that subject is opened | `.claude/rules/` |
| The program that asks them | `.claude/workflows/council.js` |
| What the council found, and what was wrong | `docs/COUNCIL-LOG.md` |
| What only the game could show, and the test that came out of it | `docs/IN-THE-GAME.md` |

## The loop

```
request -> size -> (seats) -> proposal -> (devil's advocate) -> build -> tests, pictures -> release -> Cedric plays
   ^                                                                                                      |
   +------------- a surprise in the game becomes a rule of the fake client, or a test  <------------------+
```

The last arrow is the most valuable one. Tests and pictures run without the game, so they are only as good as the fake client is honest.

## Why it is built like this

Read on 1 January 2027. Most papers are preprints, and none measured a council for a game addon: the step to this project is a judgement.

- **Independent views and one decider, no debate.** Agents that discuss change from right to wrong more often than the other way round ([2509.05396](https://arxiv.org/html/2509.05396v2)),
  and adopt the majority's answer ([2605.00914](https://arxiv.org/html/2605.00914)).
- **A seat is a question with its own evidence, not a character.** 162 personas made no model know more ([2311.10054](https://arxiv.org/abs/2311.10054)).
- **A short `CLAUDE.md`.** Every agent pays for all of it: on 1 January 2027 half of it moved to rules that load only with their files.
- **Small changes get none.** One agent matches a team of specialists in code review at a fraction of the cost ([2611.23283](https://arxiv.org/html/2611.23283v1)).
- **Proof, not agreement.** More than 80 agents once endorsed a fault that did not exist; one test ended it ([2604.19049](https://arxiv.org/html/2604.19049)).
- **The devil's advocate may say "it holds".** Who must object, invents: reviewers reject right code for demands that nobody made ([2603.00539](https://arxiv.org/html/2603.00539v1)).
- **The first-time player is no real player.** Simulated users clicked differently from real ones in half of the tasks ([2605.18302](https://arxiv.org/html/2605.18302)). It checks words; Cedric checks the game.
- **From the "software factory"** ([StrongDM](https://factory.strongdm.ai/), [OpenAI](https://openai.com/index/harness-engineering/), [Anthropic](https://www.anthropic.com/engineering/harness-design-long-running-apps)):
  a copy of the outside system that is checked against the real one, checks that cannot be talked round, and failures that become tests. Left out: work that no human looks at, scores, and fleets of agents.

## To change it

Edit the files; nothing has to be installed. The scenario `docs` checks that every seat named in the skill and in the workflow has its file, and that the rules name files that exist.
Not used: agent teams (experimental, and seats that talk to each other drift), a memory for each seat (it would let a reviewer write, and spread the lessons over five files).
