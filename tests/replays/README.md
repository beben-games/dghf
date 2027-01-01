# Kept replays

Every `.json` file in this folder is a play session saved from the game with F10. `scripts/test.sh` plays each one headless after the tests, on our machines and on GitHub's Linux runner for every pull request, and prints a line for each. One fails if the fight stops matching what was recorded, and its line names the tick.

- **To add one:** play, press F10, copy the file here under a name that says what it shows (`melee_blocked_swing.json`), and check it with `scripts/replay.sh --check tests/replays/<file>`.
- **What a failing replay means:** with the same buttons on the same ticks, the fight no longer plays out as it did when the session was recorded. Any change to a move's numbers, to the crowd or to the order things happen in does that, by design.
- **When one fails after a change made on purpose:** watch it with `scripts/replay.sh tests/replays/<file>`. If it still shows what it was kept for, `scripts/replay.sh --bless tests/replays/<file>` rewrites its checks: commit the blessed files in the same pull request as the change, and say so in its description. If the inputs no longer lead to the scene it was kept for, record it again.
- **When one fails and nothing was meant to change:** that is the test doing its job. Find what changed the fight; do not bless it away.
- **When one fails on GitHub and passes on your machine:** the fight gave different numbers on two systems. Do not bless it: report it on an issue, with the tick.

A replay records buttons, not names or anything about the machine beyond the engine version and the operating system. This repository is public: record a session you are happy to publish.

## The replays kept

The first three (2026-12-31, issue #188) are the sessions of the first person other than Ben to play, on Windows with build `7b1e64b` (issue #152). They were recorded on Windows and matched on a Mac and on GitHub's Linux runner on every check (pull request #189).

| File | Length | What it holds |
|---|---|---|
| `melee_first_seconds.json` | 17 s | The first seconds of a first play of the level: walking, jabs, a jump and four heavies. Saved with F10 from the session below, so it is that session's start: it adds no fight of its own, and fails first when something early changes. |
| `melee_clear_heavies.json` | 147 s | That session whole: a start over (R) after 24 seconds, then the level fought with the light string, heavies and lane changes, no spell. It cleared the level when recorded. Since the throwers changed (issue #97, below) the same buttons leave two men of the second arena standing. |
| `melee_clear_spells.json` | 77 s | The level fought with the light string, air lights and six light spells. It cleared the level when recorded. Since issue #97 the same buttons leave one thrower of the second arena standing. |

A blessed file keeps the system it was recorded on in its `machine` line, with checks from the machine that blessed it.

**Blessed on 2026-12-31 for issue #97** (the throwers give a short, slow step back, and one winds up at a time), on a Mac: `melee_clear_heavies.json`, which differed from tick 7920, and `melee_clear_spells.json`, from tick 900. Played headless afterwards, neither session clears the level any more: each ends in the second arena with a thrower at 5 health still standing (and, in the heavies session, a man whose shield broke), because the recorded player no longer walks to where the thrower now is. Both are kept as fights to check, 147 and 77 seconds of them; new recordings of a cleared level, one with heavies and one with spells, should take their places.

**Blessed four more times on 2026-12-31**, on a Mac, each in the pull request that changed the fight: for issue #200 (an enemy knocked out of its swing gives its attack token back, so the crowd attacks more), all three files; for issue #23 (the air light's box reaches down), `melee_clear_heavies.json` and `melee_first_seconds.json`; for issue #62 (the level has three arenas and six waves), all three; and for issue #196 (a direction held in a jump steers it), `melee_clear_spells.json`. Since #200 the recorded player, who does not react, goes down part of the way through both long sessions. The three files are still fights to check, and no longer show a level cleared: new recordings are wanted all the more.

**And a fifth time that evening**, for issue #80: the light and the second light no longer carry her forward (Ben, after playing), so every recorded light string leaves her 40 pixels further back. All three files.
