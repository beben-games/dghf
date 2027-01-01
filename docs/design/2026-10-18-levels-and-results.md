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


## The level pass: three arenas, six waves (2026-12-31, proposed)

Step 7 of the first level slice, its first half. Ben, 2026-12-31, picked "bigger or more waves and a longer level" from a list before the weekend's playtest: his Claude proposes the numbers and he plays them. **Every number below is his Claude's call and none has been played.**

**Why longer.** The first playtester's logs (#152): the level cleared twice with nobody down, in about 55 seconds of fighting each time. And until #200 an enemy hit during its swing never attacked again, so those runs were easier than the level was meant to be.

**What changed in `data/levels/melee.tres`:**

| | Before | Now |
|---|---|---|
| Stage | 5,760 pixels, three screens | 9,120 pixels, four and three quarters |
| Arenas | 2 | 3, each 2,400 wide, a walk of 960 between them |
| Waves | 10, 10 and 10, 15 | 10, 12 and 12, 15 and 14, 20 |
| Enemies in waves | 45 | 83 (86 with the three who greet her) |
| Barrels | 2 and 3 | 2, 3 and 3 |

| Wave | Plain | Fast | Shielded | Throwers | Total |
|---|---|---|---|---|---|
| 1 | 8 | 2 | | | 10 |
| 2 | 6 | 3 | 1 | 2 | 12 |
| 3 | 7 | 3 | 1 | 1 | 12 |
| 4 | 8 | 3 | 2 | 2 | 15 |
| 5 | 6 | 4 | 2 | 2 | 14 |
| 6 | 10 | 4 | 3 | 3 | 20 |

- The first wave is unchanged, and so is the fourth, the old last wave.
- The second wave has one more fast man and one more thrower; the third gets its first shielded man.
- The third arena is new: a wave of 14 with two of each of the rarer kinds, then the level's biggest, 20. With the four who may still stand when it comes, that is 24 bodies on screen, half the pool.
- The rule for the next wave is unchanged: it comes when four or fewer stand, at least two seconds after the last.
- The ending is unchanged: the victory line, then the results.

**The backdrop on a longer stage.** The far valley is drawn once, and at 0.118 of the camera's speed its 2,376 pixels last exactly three screens of stage. On a longer stage `CampArt` now slows it so that its right edge meets the view's at the stage's end (0.063 here), where it would have shown its last column stretched. A stage of three screens or fewer keeps 0.118. The tents and the road are loops and needed nothing.

**Not changed, and Ben's to say after playing:** the health a bowl of gruel gives (25), the kinds' own numbers, how the level ends, and whether a player who goes down should start again from the first wave: the level is about twice as long, and there is no checkpoint.

**Tested:** `level_test` (three arenas, the six totals, the last wave the biggest), `level_dialogue_test` (86 enemies), `hud_test` and `run_log_stage_test` (six waves, three arenas), `props_test` (eight barrels), `camp_art_test` (the far layer's speed on a long stage and on a short one). A capture at the stage's end shows the valley reaching the view's right edge and the sixth wave around Jeanne.

## A finish on an arena's last enemy (2027-01-01, issue #224, proposed)

Nothing marked an arena cleared but GO, which comes once the last body is gone. Picked by Ben on 2027-01-01 for the weekend's playtest.

- **Which blow.** The one that kills the last enemy standing in the locked arena, once every wave of that arena has been sent: everyone else is already falling. A thrown body's knock counts, a blow on a man already falling does not, and neither does a barrel.
- **What it does.** The game plays one tick every 3 frames for 54 frames (0.9 seconds for 18 ticks), 90 frames for the last arena's, which is the level's. The blow's own freeze falls inside it, so it reads as a held frame and then a slow flight. The screen shakes at 22 pixels, where a heavy shakes at 14.
- **What it does not do.** It changes no tick: the combat core has 60 ticks a second of the game's own time, and a game that slows and never skips (decided). The same ticks are played later. The fight, its hash and a replay do not know of it, and the kept replays are untouched; a test plays two stages through the same finish, one slowed, and compares their hashes.
- **Not in a headless run** (`PocStage.finish_slows`): a test and a replay's check step the stage a call a tick. A replay watched in a window is slowed like the game.
- **How it looks is not judged yet.** A heavy's own freeze is 9 ticks, so 27 of the 54 frames are the held blow, and the shake, which changes side each tick, changes side every 3 frames there. Sounds and the taunt's effect keep their speed.
- **For two thirds of those frames the game reads no input.** A press is read on the next tick as long as it is still held; a tap shorter than 50 milliseconds between two ticks is lost, a spell's motion entered then may miss a direction, and so may the press of a pad that joins. At that moment nobody is left to hit.

Claude's calls: every number, that the level's last is longer, and that there is no sound or flash of its own. The other route was a longer freeze on the blow (its hitstop), which is a tick's business: it would change the fight and every replay, for the same look.

Tested in `tests/arena_finish_test.gd`. Not judged in play: whether 0.9 seconds is a finish or a stall is Ben's to say, and a finish in every arena may be one too many.

## A warning at low health (2027-01-01, issue #225, proposed)

Nothing told a player they were nearly down. In four of Ben's five runs of 2026-12-31 he went down in the last arena. Picked by Ben on 2027-01-01 for the weekend's playtest.

- **When.** A living player at or under three tenths of their health (30 of 100), while the fight is on. Not once the level is cleared, and never a fighter with no health to lose.
- **What shows.** The health bar pulses between the player's colour and red, a beat every 50 ticks. The player's own body pulses towards red too, less (four tenths of the way at most), since the bars are in a corner and the eyes are on her (Ben, 2026-12-31, of the spell's prompt: "I did not see the prompt"). Players 2 and 3 pulse from their own tint.
- **What sounds.** `low_health`, once, as the player drops under the line, and again if they are healed over it and drop again. The placeholder is two low thumps made by `tools/audio/make_placeholders.py low_health`; E's list in `docs/audio.md` has its line. The script now remakes only the cues named after it, since some are made from random numbers and a run of all of them changes every file.
- Drawing and sound only: the fight does not read it, and the kept replays are untouched.

Claude's calls: the three tenths (a bowl of gruel heals 25, so one bowl takes a player at the line back over it), the pulse on the body, and that there is no vignette or screen edge. Tested in `tests/hud_test.gd`. Not judged in play: whether the red on her body reads as a warning or as a hit, which flashes her white.
