# Levels as data, waves of kinds, and a results screen

**Date:** 2026-10-18. **Issue:** #62, step 5 of `docs/plans/2026-10-17-vertical-slices.md`. **Built by:** Ben's Claude from the plan, with Ben at the keyboard. Ben has not reviewed the numbers yet.

**Status: proposed.** It makes the melee the first level: a `Level` resource is a stage width and a list of arenas, each a list of waves, each a count of every kind of small fry. The arenas of #58 (`docs/design/2026-10-17-camera-and-scrolling-stage.md`) take their waves from it, and a results screen closes the level. Every number is data to tune by playing.

## What it does

- **A level is data** (`data/levels/melee.tres`, "The camp"): three screens wide, two arenas. Arena one, 0 to 2,400: a wave of 8 plain and 2 fast, then 6 plain, 2 fast, a shielded one and a thrower. Arena two, 3,360 to 5,760: 6 plain, 3 fast and a thrower, then 8 plain, 3 fast, 2 shielded and 2 throwers. A wave's kinds are spread through it, rarest first, so the thrower and the shield never arrive last or sorted.
- **Clear, walk on, as before:** the camera locks in an arena until its waves are beaten, GO points on, the next arena locks.
- **A results screen** when the last arena is beaten: **LEVEL CLEAR**, then the time (the clock runs while someone is alive and stops on the clear), the hits each player took (blocked hits don't count), the best combo seen, and the keys: R to go again, Tab then M for the menu. Going down shows DOWN as before, with no results.
- The menu's Melee starts it (since 2026-12-30 the menu's first choice, selected when it opens, under the name Ben gave it: "Test Level 1 - Domrémy"). F6 still adds a sandbox wave of ten with its own mix.

## How it is built

- `Level`, `ArenaData` and `WaveData` (`scenes/levels/`) are resources. `WaveData.kind_at(i)` spreads the kinds. `Arenas.setup_level` turns a level into its arena list, and sends the wave itself to the stage's spawn callable, which places each body as its kind.
- `Body.hits_taken` counts hits that land, reset when the body is placed; the stage keeps the level's ticks and the best combo, and `PocStage.results()` returns the three.

## Proposed: choices made while building, to confirm or change

- **Hits taken counts hits, not damage.** A jab and a bash count the same. Damage taken, or health left, could be shown too.
- **The best combo is the counter's best**, the attacker's hits in a row on anyone, as the combo counter counts.
- **No rating or score yet.** The three numbers are what the plan asked for; a rank from them is a later choice.
- **Spawn positions and gaps stay the arenas'**: a wave comes when four or fewer stand, at least two seconds after the last, from off screen.
- **One level.** The menu goes straight to it; a level select comes with a second level.

## The bars tidied (2026-12-30, proposed)

Step 7 of the first level slice (`docs/plans/2026-12-30-first-level-slice.md`), its second half. Ben, 2026-12-30, on a capture of the melee and this list: "Tidy the bars". The first half (wave sizes, the level's length and its ending) waits for his play of the level and is not started.

**What was on screen:** three bars with no frame, 196 pixels down the screen under two lines of text; and a test readout across the top (the first player's state, lane, mana, guard and position, the frame rate, what the enemies are told to do), which T and E would see in their build. The level's wave count was only inside that readout.

**What is there now:**

- **A frame per player in the top corner**, under the one line of help: health, the tall bar in the player's colour, then mana, then the guard. In co-op the frames sit side by side and the tag (P1, P2) is inside the health bar.
- **The test readout is hidden in a level and in the boss fight**, and shown in the sandbox. **F12** shows or hides it anywhere. It is not part of a recording.
- **The wave count is a line of its own** under the bars, counted through the whole level: "Wave 3 of 4". No line between arenas, where GO points on, or in the sandbox.
- The line of help stays, and still carries the notices and the freeze's line.
- The pause menu lists F12, says a barrel drops a bowl of gruel, and says what a man without his shield does.

**How:** `PocStage.bar_frames`, `readout_shown`, `wave_line()`; `tests/hud_test.gd`.

**Faults for Ben to judge in play:**

- The bars have no names or icons: the colours alone say which is which.
- An empty mana bar is as dark as the frame, so at the start of a level it reads as a gap between the other two.
- The guard bar, cream and at the bottom, can read as the frame's edge.
- The frame is a flat dark rectangle, drawn by code as the plan said, not art.

