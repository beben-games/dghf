# The crowd can't walk through a player, and surrounds through the lanes

**Date:** 2026-10-17. **Issue:** #75. **Agreed with:** Ben, after playing the melee with mana and the guard bar. A rework of the going-around rule of #49 (`docs/design/2026-10-04-hits-landing.md`, "Following and surrounding").

**Status: proposed.** The rules are Ben's: a player is a wall in its lane, guarding or not, so a tank can pack a mob for the casters to blast into and protect the characters behind it; small fry get to the other side through the lanes, not through the player. The numbers are Claude's, to tune by playing.

## What it does

- **Players are walls.** A small fry in a player's lane never crosses the player's x: walking, pushed by its neighbours or knocked back, it stops a step short. Players walk through the crowd as before, and a launched body flies over.
- **Around through the lanes.** When a body's side of its target is full, or a player has held it back on its way for a moment, it changes to the side lane with the most room, walks along it past the target, and changes back in on the far side. While the target's lane is full it waits in the side lane, beside the target.
- **No more walking through.** The old going-around, where a body crossed through the player with nobody pushing it, is gone.

Seen from the player: a wave from the left piles up against a guard and spreads into the back and front lanes, and the first ones come round behind after a few seconds. A tank at a wall with the crowd on one side holds it there for as long as its guard bar lasts.

## Numbers to tune (proposed)

| What | Value | Where |
|---|---|---|
| A body stops this far from a player it can't pass | 70 px | `CrowdDirector.wall_gap` |
| A flanking body walks this far past the target before coming back in | 220 px | `CrowdDirector.flank_past` |
| Ticks held back by a wall on its way before a body flanks | 20 | `CrowdDirector.blocked_ticks` |
| Bodies per side, per lane near the target | 3, 6, as before | `max_per_side`, `max_per_lane` |
| Bodies going round behind a player at a time | 2 (added with the taunt, so a pile spreads out gradually) | `max_flanking` |

## How it is built

- Once a tick, after the players have moved, the director notes which side of each living player every body in that lane is on; after the bodies have moved and pushed each other, any body that ended up on the other side, or within `wall_gap`, is put back at `wall_gap` from the player. Launched, dead and lane-changing bodies are left alone. A body that was walking into the wall counts the ticks it has been held.
- `CrowdBody.flank_side` and `flank_dist` say where a flanking body is going, relative to its target, and `flank_lane` which lane it took. The goal follows the target, so a player who walks away is still flanked.
- The crowd test checks that six from the left never cross a passive player, that with flanking on they still end up on both sides without a single crossing, and that a body held back by one player on its way to another goes round.

## Proposed: choices made while building, to confirm or change

- **Launched bodies fly over.** A launcher throws a small fry over the tank's head and out of the pack. The alternative is to hold launched bodies at the wall too, which would keep the pack tighter but look odd.
- **Walls are the living players only.** A player who is down is not a wall. The big dummies are not walls either; enemies pass through each other as before.
- **A dead end is a wait.** A body whose both side lanes are full stands where it is until one clears; it does not try to push through.

## What a tick of the director costs (#107)

**Proposed, 2026-12-20 (#107).** Nothing about how the crowd behaves changes here: the same bodies do the same things on the same ticks. What changes is how the director finds what it needs, so that a tick costs in line with the number of bodies and no longer with its square.

**What was measured.** With the game's own director, bodies, combat and projectiles ticked headless (no drawing), 500 bodies took 19 ms a tick on an Apple M4, more than the 16.7 ms a tick has. The director was 17.4 ms of it. Three quarters of the director's share was the spacing, which compared every pair of living bodies every tick (115,000 pairs at 500, of which about 1,500 were close enough to push). Most of the rest was the thinking: each count a think asks for (how many crowd this lane near the target, how many stand on this side, how many are going round, how many hold a token) went over the whole crowd, about a hundred times a tick at 500.

**How the director finds neighbours now.**

- **Spacing.** Once a tick the bodies are sorted into cells along each lane, each cell a pixel wider than `spacing`, the lowest-numbered body first in each cell. A body looks only in its own cell and the two beside it: nobody further off can be within `spacing`. It still meets the others in the order they are ticked, a pushed body moves to its new cell at once, and a body pushed into another cell while it looks carries on from there, so every pair that would have pushed still does, in the same order, by the same amount. The plain rule stays in the code as `_keep_apart_pairwise`: it is what the quick one must equal, and it runs if a body is ever in no lane.
- **Counts.** The director counts the whole crowd once as the tick begins, per target. While the bodies take their turns only the one being ticked changes, so before a body that asks, the counts are brought up to date for the bodies ticked since the last one that asked. The answer is the one a full recount would give at that moment.
- Bodies outside the bounds (the stage moves them with the camera) sit in the end cells. No new tuning value, and the pool, the exported values and what the stage calls are as before.

**How it is checked.**

- `tests/crowd_linear_test.gd` runs crowded fights with a director that does everything both ways: every count is also taken over the whole crowd, and after every spacing pass the bodies are put back and spaced pair by pair. A count off by one or an x off by its last bit fails.
- The benchmark below prints a hash of every tick of a run (each player and body: x, lane, height, state, health, facing, and what the director told it). The hashes before and after this change are equal for seeds 0 to 12 at 48, 100, 200, 300 and 500 bodies, and for four seeds over 3,000 ticks at 100 and 300: 73 runs. The other tests print what they printed before.

**The benchmark.** `scenes/stress_test/crowd_director_bench.gd`, a script, not a scene:

```
godot --headless --path . -s scenes/stress_test/crowd_director_bench.gd --quit-after 100000 -- 48 100 200 300 500
```

After the `--`: the body counts, `--ticks=N` (600 when left out) and `--seed=N` (0). Seed 0 is one knight standing in the middle and swinging, the bodies walking in from both sides of a stage three screens wide. Any other seed is another fight made from that number: one to three players who walk, hop lanes, guard and swing, bodies all over the stage, the dead replaced. The same arguments give the same run and the same hash on every machine, so a change that is meant to leave the crowd alone can be checked against `main` with it. Run it before calling an enemy feature done (the crowd rule in `CLAUDE.md`).

Seed 0, 600 ticks, Godot 4.7.2 headless, Apple M4, milliseconds a tick on average. The whole tick is the players, the director, the projectiles and combat; a tick has 16.7 ms.

| Bodies | Director, before | Director, after | Whole tick, before | Whole tick, after | Worst tick, before | Worst tick, after | Share of a tick, before | after |
|---|---|---|---|---|---|---|---|---|
| 48 | 0.22 | 0.17 | 0.27 | 0.21 | 0.45 | 0.32 | 2% | 1% |
| 100 | 0.79 | 0.35 | 0.88 | 0.44 | 1.31 | 0.64 | 5% | 3% |
| 200 | 2.97 | 0.72 | 3.29 | 1.04 | 5.13 | 1.81 | 20% | 6% |
| 300 | 6.22 | 1.11 | 6.87 | 1.76 | 11.28 | 3.06 | 41% | 11% |
| 500 | 17.37 | 2.17 | 19.04 | 3.83 | 30.68 | 7.29 | 114% | 23% |
| 1,000 | 64.56 | 5.71 | 70.83 | 11.93 | 106.31 | 24.71 | 425% | 72% |

The director now costs about 3.5 microseconds a body at 48 and 4.3 at 500. It still rises with the crowd, 5.7 at 1,000, because this stage is only three screens wide: 1,000 bodies stand closer together than 100, and each one really does push more neighbours. Half of the director's tick at 500 is still the spacing (0.95 ms); the rest is each body's own tick, the walls and the counts.

**What is left, not built.**

- **Carried launches in `Combat`.** Combat is 1.65 ms of the 3.83 at 500 and 6.2 of the 11.9 at 1,000, and most of it is `_resolve_carries` (#95): 1.4 ms at 500, 5.7 at 1,000. Every body flying fast enough is checked against every body, and in this pile a dozen are flying at any moment at 500, twenty-eight at 1,000, so it grows with the square too. Swings and projectiles are fine: one or two attackers a tick against the crowd (0.23 ms at 500). It needs its own neighbour search, by lane and by where each body's box is, and its own issue; `Combat` is untouched here.
- **The drawing.** None of this is measured here. A body is still a node that draws itself every frame.
- **Per player.** With three players the walls and the counts cost about half as much again (1.8 ms for 300 bodies and three players, against 1.1 for one). In line with the crowd, so left alone.
