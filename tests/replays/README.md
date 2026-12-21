# Kept replays

Every `.json` file in this folder is a play session saved from the game with F10. `tests/replay_test.gd` plays each one headless and fails if the fight stops matching what was recorded, naming the tick.

- **To add one:** play, press F10, copy the file here under a name that says what it shows (`melee_blocked_swing.json`), and check it with `scripts/replay.sh --check tests/replays/<file>`.
- **When one fails after a change made on purpose:** watch it with `scripts/replay.sh tests/replays/<file>`. If it still shows what it was kept for, `scripts/replay.sh --bless tests/replays/<file>` rewrites its checks. If the inputs no longer lead to the scene it was kept for, record it again.
- **When one fails and nothing was meant to change:** that is the test doing its job.

A replay records buttons, not names or anything about the machine beyond the engine version and the operating system. This repository is public: record a session you are happy to publish.

None is kept yet (2026-12-20): several open pull requests change the fight, and each would make a recording differ. The first ones go in after they merge.
