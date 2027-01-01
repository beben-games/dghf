# A way out of the pile: the light blast as the get-off-me move

**Date:** 2026-10-18. **Issue:** #94, step 1 of `docs/plans/2026-10-18-core-loop-feel-pass.md`. **Built by:** Ben's Claude from the plan, after Ben's play of the melee for #92: "it's a little too difficult and frustrating to get out once you're surrounded."

**Status: proposed.** Ben played it on 2026-10-18: surrounded by six in the sandbox he gets out every time with one input, and the melee no longer frustrates when the crowd closes in. Every number is move data in `data/moves/poc/blast_light.tres`, or a value on the boss kind, to tune by playing. Nothing decided changes: the blast keeps its motion (two taps of down, then J), mana keeps its rules (`docs/design/2026-10-17-mana.md`), the crowd keeps its walls and flanks (`docs/design/2026-10-17-crowd-walls-and-flanks.md`).

## The sandbox test first: the kit, not the chaining

The plan asked for the test the review skipped: six small fry placed in front of the player (1 six times), F5, and the hop, the dash and the light blast tried in turn from the pile, to settle whether being stuck is the kit's fault or the crowd's chaining. `tests/way_out_test.gd` runs it headless, pressing each escape on the first tick the player can act once the six have surrounded it. With the kit as it was on 2026-10-18:

| Escape | Hits taken in the two seconds after it | First hit after |
|---|---|---|
| Nothing, ten seconds | 9 hits; the player can act on 118 of 600 ticks, in stretches of 5 to 29 ticks | |
| The lane hop | 4 | 72 ticks |
| The dash (right, with the pile on both sides) | 5 | 28 ticks |
| The light blast | 1 (the blast's wind-up got hit; nobody launched; the pile 70 pixels away afterwards) | |

So the crowd's chaining leaves gaps: a 3-tick input fits in every one of them, and the player is free a fifth of the time. What is missing is a move that uses the gap to clear the space: the hop buys a second before the crowd follows across the lane, the dash lands in the other half of the pile, and the old blast had ten frames of wind-up to be hit out of, no launch, and a push of about 80 pixels. It is the kit. The cap on the crowd's chain and the invincible hop ticks from the plan are not built; they stay the fallback if Ben still gets stuck.

## What it does

**The light blast is the get-off-me move.** Two taps of down, then J, from standing, walking, crouching, or out of a landed hit:

- **Out at once.** The burst leaves on the move's first frame, at its full size, and hits on the next tick. There is no wind-up to be hit out of.
- **Invincible while it comes out.** Nothing hits the knight from the first frame to the tenth: a swing that was about to land is launched instead of landing. The knight is drawn half transparent then, as in a dodge.
- **Launches everything around the knight, in every lane.** Every body within about 240 pixels, in front, behind and in the lanes beside, flies up and away from the knight, lands knocked down about 270 pixels further out, and takes a moment to get up and walk back: the space is clear for two to three seconds.
- **A shove, not a hit.** No shield or guard stops it and none breaks: a shield bearer facing it is launched like the rest and keeps its shield. It does a jab's damage, 6, so it clears the pile without killing it, and it pays no mana and costs none. The heavy blast, with L, is unchanged and stays the damage version (24, launches, 40 mana): step 2 of the plan (#95) makes it kill.
- **A boss stands through it.** The Captain takes the light blast standing, pushed back a step, so the boss fight can't be won by blasting over and over. The heavy blast and the heavies still launch it.

In the melee: surrounded, tap down twice and J. Everyone flies, the knight is clear, and the next wave of the pile is two seconds away.

## Numbers to tune (proposed)

| What | Value | Where |
|---|---|---|
| The burst leaves on | frame 0 (the move's first frame) | `projectile_frame` in `data/moves/poc/blast_light.tres` |
| Invincible | frames 0 to 10 | `invincible_from`, `invincible_to` |
| The move lasts | 24 frames | `total_frames` |
| Reach, in her lane and the lanes beside it (every lane until 2027-01-01, see the last section) | 7 times the plain fireball: about 240 pixels in the middle lane (the heavy is 10, about 340) | `projectile_size`, `projectile_lane_reach` |
| Full size from | its first tick | `projectile_grow` (1; 0 is the old growth over 60 percent of its life, as the heavy still grows) |
| The ring shows for | 24 ticks, the whole move (12 until #95: Ben found it too quick to see) | `projectile_lifetime` |
| Launch | 18 pixels a tick up (about 19 ticks in the air at the crowd's gravity) | `launch` on `projectile_hit` |
| Push | 14 pixels a tick away from the knight (about 270 pixels by the landing) | `knockback` |
| Damage | 6, a jab's | `damage` |
| Hitstun, hitstop, blockstun | 16, 4, 10 | the same |
| Screen shake | 6 pixels | `shake` |
| Mana cost, mana paid per body | 0, 0 | `mana_cost` on the move, `mana` on the hit |
| A shove | yes | `unblockable` on the hit |
| A boss stands through a launch up to | 20 (the light blast's 18 pushes it; the heavy blast's 22, the heavy's 32 and the dash heavy's 24 launch it) | `BossKind.launch_resist` in `data/bosses/captain.tres`, copied to `Body.launch_resist` |

A small fry it launches lands about 270 pixels further out, lies 40 ticks (`knockdown_ticks`), gets up in 20 (`getup_ticks`) and walks back at 4 pixels a tick: about two and a half seconds before it is in reach again.

## How it is built

- `Move.projectile_grow` says how many ticks a burst takes to reach its full size; `Projectiles` keeps it per projectile and the burst's radius follows it. The light blast asks for 1; the heavy blast is untouched.
- `HitBox.unblockable` is the shove: `Fighter.blocks_hit` and `CrowdBody.blocks_hit` let it through, and their `take_hit` does not treat it as a break, so the guard bar and the shield stay.
- `Body.launch_resist`: in `take_hit`, a launch at or below it becomes a plain hit with its knockback. `BossKind.launch_resist` sets it on the boss when the stage adds one. Players and small fry keep 0: anything lifts them.
- The invincible frames, the instant burst and the rest are the move data above. Nothing new in the fighter: `invincible_from` and `invincible_to` existed for a rising uppercut, and the burst already hit every lane and pierced.

## Proposed: choices made while building, to confirm or change

- **The light blast does less than it did** (6 damage, down from 12, and pays no mana, down from 2 a body). A free, instant, invincible move that also hurt and paid would be the only move worth pressing, and a mana farm. If the melee wants it to hurt, the number is `damage`; if the spells should pay, `mana` on the hit.
- **It shoves through shields.** The alternative is that the shield bearer stands through it as the counter to blasting, which breaks "always works": a pile with a shield bearer on each side would hold.
- **The boss stands through it** rather than being launched (a free knockdown loop) or being immune (a get-off-me that does nothing against a boss would feel broken). Pushed back a step, the Captain is out of grab range for a moment, which is what a get-off-me should buy.
- **The big dummies of the sandbox are launched** like small fry: they have no `launch_resist`.
- **No blast from a held guard.** The guard is let go of first; a motion during blockstun is read as before. Letting moves start out of a guard is a bigger change to the guard's feel, for its own issue.
- **The blast's own hits do not free the knight** the way a landed swing does (#80): the burst is a projectile, so the knight plays the 24 frames out. It is invincible for the first 10 and everything nearby is in the air for the rest.
- **The crowd's chain and the hop's invincible ticks are not changed.** The test above says the chain leaves gaps; if Ben still gets stuck, they go on this branch.

## Checks

`godot --headless --path . -s tests/way_out_test.gd --quit-after 8000`: the sandbox test above (the pile with no input, then the hop, the dash and the blast from it, printing their numbers; the blast must leave the player unhit for a second with nobody standing within 250 pixels), and the blast's rules: out one tick after the press and not hit out of by a swing landing that tick, every lane and behind launched and landing out of the pile, a shield shoved and kept, no mana paid or gained, a boss pushed by the light blast and launched by the heavy. `tests/hits_test.gd` keeps its blast check with the new damage.

## Changed on 2027-01-01: the blast reaches her lane and the lanes beside it (#227)

**Status: proposed.** Asked by Ben while defining the caster: an area spell reaches the lane its caster stands in and the lanes beside it, so all three only from the middle lane, "but Jeanne's blast should as well". Not yet played by him.

- **What changed.** The light blast and the heavy blast hit every lane from wherever she stood. From the middle lane they still hit all three. From the back lane or the front lane they hit that lane and the middle one, and leave the far lane alone.
- **The get-off-me move still gets her out.** Only a man in her own lane can hit her, and the men of a pile hop into it to do so. Probed by the second reader of this change, not kept as a test: the six of the sandbox's pile around her in the back lane, and in the front lane, all fly or lie down ten ticks after the blast and land no hit in the next 120, as from the middle lane.
- **How.** `Move.projectile_lane_reach` says how many lanes to each side of its own a projectile also hits (0 by default; both blasts say 1). `Projectiles.reaches_lane` answers for the hit check in `Combat` and for a missile choosing its target. `projectile_all_lanes` stays, for what hits every lane from anywhere.
- **Left as they were:** the super still sweeps every lane, as the exception (Claude's proposal, not ruled on by Ben), and the missiles still home across lanes (they are not blasts).
- **The drawing follows the lanes it hits** (Ben, 2027-01-01, on seeing the upright sun drawn over men in the far lane who stayed standing: "we have to redesign visual effects for aoe spells to give an impression of depths"). The blast is one sheet, laid on the ground: as wide as before and only as deep as the lanes the blast reaches (move data, `projectile_art_flat`; how it is built is in `docs/design/2026-12-30-effects-wired.md`). It is one thing, not several: a first build sent flames out along each lane, and Ben on seeing it: "Flame pillars are ugly as hell, and the Jeanne blast shouldn't have projectiles conceptually. It's a single fireblast expanding outward". Of five takes captured in play he picked the wash, a filled sheet of fire spreading over the ground ("Use the wash, but make sure it doesn't get trimmed on its bigger size"): `assets/vfx/jeanne_blast`, refitted so that no frame reaches its canvas edge.
- **It hits only what is on the ground** (Ben, 2027-01-01: "let's tweak Jeanne's spell to hit only enemies on the ground (another difference from the caster)"). The blast's hit is `grounded_only`: it passes under a body that is launched or jumping, and hits it only if it is back on its feet while the ring still lives (a launched body lands lying down, which no hit reaches). So a blast no longer adds to a juggle, hers or a partner's. The fireballs, the super and every melee hit reach a body in the air as before. In the air means launched or jumping. A body hopping between lanes counts as on the ground and is hit; so would a fighter lifted by a move that rises (`Move.rise`), which no move does today. Proposed until he has played it.
- **The fight changed for a blast cast from a side lane, and for any blast with a body in the air.** The three kept replays match without being blessed again, which shows nothing about this change: none of them casts a blast.
- **A man changing lane counts for the lane he is going to** from the first tick of his hop, as for every other hit: with her in the back lane, one hopping from the front lane to the middle is hit while still drawn in the front lane, and one hopping away from the middle is safe while still drawn in it. The blast is the first hit where that decides for a man drawn inside the ring. Not tested.
- **Tested** in `tests/way_out_test.gd`: both blasts, from the back lane and from the front lane, launch their own lane and the middle one and leave the far lane untouched; the middle-lane test is as it was. A ring keeps its reach when another projectile is taken out of the pool before it. Both blasts pass under a body thrown into the air for the ring's whole life and hit one standing beside her; the same ring with a plain hit does hit the body in the air. The rule is also read for a melee box, which no move uses and no test covers.
