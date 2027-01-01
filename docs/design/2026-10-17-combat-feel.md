# Combat feel: a landed hit frees you, a dash with a running attack, lights that stepped forward (until 2026-12-31)

**Date:** 2026-10-17. **Issue:** #80. **Agreed with:** Ben, after playing the enemy kinds ("the feel is too clunky because our character can't move and hit at the same time") and a spike of this on a branch ("much better, a few minor quirks to fix"). The rule is Ben's and his Claude's together; the numbers are Claude's, to tune by playing.

**Status: proposed.** It changes how a swing ends, which section 3 of `docs/architecture.md` (cancel windows as data, proposed) and the "Cancels between moves" section of `docs/design/2026-10-04-hits-landing.md` describe. The windows stay; this is one rule on top of them. It is a feel change the whole team should play, so it goes to the weekly meeting before it counts as decided.

## Why

Guardian Heroes and Absolum, the references, never let you walk while swinging. They keep swings from feeling stuck in three ways: a hit that connects opens the next action at once, attacks carry you across the floor, and a dash with its own attack gets you around. Absolum leans on a dodge that cancels anything, which fits its free floor; on lanes the hop is the sidestep, so our cancel goes into the hop and the dash as much as into the next attack.

## The rule

**A landed hit frees you.** Once a swing has connected, anything can follow at once: the next attack (a chain's follow-up included), a special, a jump, a lane hop, the dash, or walking off. **A whiff commits you**: a swing that hits nothing keeps to its own cancel windows and its recovery. That is the one thing to learn, and what enemies punish.

## On block

**Proposed, 2026-12-20 (#105).** Written by Claude from the code, not yet played: Ben has to play it before it counts for anything.

**A blocked swing does not free you.** Until #105 the code freed the attacker as soon as its swing touched anyone, so a light into a raised guard or a shield could be cut by the dash, with its invincible ticks, by a hop, a jump, walking off, or any move at any time. Now "landed" means the hit got through: it was not blocked. A guard break lands (the hit that empties the bar goes through in full), and so does a hit in the back, a grab or a shove. A hit that a fighter's guard or a shield bearer's shield stops from the front does not.

**Three exceptions since #142** (`docs/design/2026-12-20-combo-strings.md`, proposed). A chain's follow-up is no longer part of "anything": it starts only through a cancel window of the move before it, so the second light cannot follow itself. And a move that ends its string, the third light, frees the jump, the hop and the dash when it lands, not another move and not walking off. A third: while a landed light can still be followed by the next move of its string, a direction held since before the hit does not walk her off it; one pressed after the hit does.

**A blocked swing still keeps its move's own cancel windows**, the ones that ask for a hit included, as before #80: light, second light, heavy is still a string on a guard or a shield, each blocked in turn and each draining the bar, and a blocked heavy can still be cut by a jump, because the heavy's window lists it. Outside the windows a blocked swing plays out its recovery like a whiff. So there are two words in the code: a swing has **touched** when a hit of it met a body, blocked or not (it uses the swing's one hit on that target, and opens the windows); it has **landed** when a hit of it got through (it frees you, pays mana and guard, and counts for the combo).

What that changes elsewhere, to feel in play:

- **A boss's string on a raised guard** goes on rather than breaking (a blocked step is not a whiff), but each next step comes through the blocked move's own window or after its recovery, no longer at once. The Captain's light lists its light, heavy and grab and its lunge lists the light, so its strings today read the same; a blocked `boss_heavy` lists nothing, and no string of its continues from one.
- **A block that leaves the bar or the shield with less than the hit's damage** used to be counted as landed afterwards, paying mana and guard and adding to the combo. It is a block now, like any other.
- **One swing through several bodies** has landed as soon as one of them took it clean.

The alternative, for the meeting: a blocked swing as a plain whiff, with no cancel at all, which would make a guard and a shield much stronger against the knight's string.

## The dash and the running attack

Shift (the right trigger) with a direction is the dodge as before: a short dash along the lane with invincible ticks in the middle. Kept held past them, it is a **run** along the lane until let go, with no invincibility. Light or heavy during the dash or the run is a **running attack**: a lunge that carries the fighter on (`dash_light`, which chains into the second light, the heavy and the fireball on hit; `dash_heavy`, a launcher). Shift alone is still the step back, and never runs.

## Lights that step forward (taken out on 2026-12-31)

The light and the second light carried the fighter forward a little during their hits, so a chain walked into the crowd on its own.

**Taken out (Ben, 2026-12-31, after playing the level):** "the standing light attack should never move the character, it feels very bad gameplay wise". The light and the second light have no `travel` any more, as the third light and the heavy never had: a standing attack leaves her where she stands. The running attacks still carry her, which is what they are for. The crowd's swings and the boss's have their own files and keep their steps; the sandbox's big dummies swing the player's lights, so theirs are gone too. `travel` and its easing stay in `Move`.

What it changes in play: a lone light moved her 41 pixels, whether it touched or not, so a poke at the edge of her reach slid her into the crowd. That is gone.

**What it costs, measured in review against a standing man** (today's moves against copies that step as before): the step was also what kept a slow string connected, since a landed light slides the body back 54 pixels and the second light 44, and she no longer follows.

| Case | With the step | Without |
|---|---|---|
| Farthest gap a lone light reaches | 340 px | 318 px |
| Light, light, light pressed 14 ticks apart or faster | connects | the same, but the second light misses at gaps of 280 to 286 |
| Pressed 18 ticks apart | connects | the third hit is lost at gaps of 226 to 247, the second at 271 to 319 |
| Pressed 24 ticks apart | connects | the third hit is lost from a gap of 223, the second and third from 267 |

So a player who presses slowly, from mid range, drops the string where a fast one does not. **For Ben to judge in play.** If it shows, the fix that keeps her still is less knockback on the first two lights (9 and 7 today) or a little more reach (265), not a step.

## Eased travel (Ben's quirk, 2026-10-17)

After playing the spike: the character moves a little when hitting, but it isn't smooth. The swing's frames don't step, so the fighter glides under a fixed pose, and the travel started and stopped in one tick. Now a move's travel rises over its hit frames and settles to nothing over `travel_settle` frames after them, so it reads as a step and a settle rather than a skate. A running attack keeps the run's pace into the hit (`travel_ease_in` off) and settles longer. The slide is still a slide; the proper fix comes with the art, when each animation frame can say how far the feet moved.

## Numbers to tune (proposed)

| What | Value | Where |
|---|---|---|
| Run speed | 12 px a tick | `Fighter.run_speed` |
| The dodge's speed and invincible ticks | 18, ticks 2 to 11 of 16, as before | `Fighter.dodge_*` |
| Light, second light step | none since 2026-12-31 (it was 4 and 5 px a tick, eased, about 40 px in all) | `travel`, `travel_settle` in a move's file |
| Running light | 12 damage, hits frames 4 to 12 of 22, travels 9 a tick at the run's pace, settling over 8 | `dash_light.tres` |
| Running heavy | 20 damage, a launch of 24, hits frames 8 to 16 of 30, travels 11, settling over 10 | `dash_heavy.tres` |
| The shield bash's lunge | 6 a tick eased, settling over 8 | `shield_bash.tres` |

## How it is built

- `Fighter._tick_attack` computes `free` (the swing has landed on someone: `Body.swing_landed`, set by `Combat` for a hit that was not blocked, #105) and passes it to `_try_moves` and `_can_start`, which then ignore the cancel windows; with `free`, a jump, the dash, a lane hop or a held direction also end the move. The hitstop of the hit still plays out first, so the rhythm is hit, freeze, go.
- `Move.from_dash` marks a running attack: `_try_moves` offers those only from the dash (`_tick_dodge` tries them first), and never elsewhere.
- `_tick_dodge` runs while the button is held after the invincible ticks (`_dodge_back` remembers a step back, which never runs); letting go slides to a stop as before.

## Proposed: choices made while building, to confirm or change

- **Follow-ups count as "anything".** A light pressed after a heavy that landed gives the second light (the faster one), since the heavy is "another move" to chain from. The alternative is to keep follow-ups to their chains.
- **The free cancel applies on the ground only.** Air attacks keep their windows; landing ends them anyway.
- **Walking off needs a held direction**, and happens on the tick after the hitstop; the active frames that remain are dropped. A multi-hit move cut this way loses its later hits.
- **No double-tap dash yet**, only the button. A double tap is a reading problem on the keyboard's A and D and can come later.
- **Ben's quirks from the spike are not fixed here**; they go on issue #80 as he lists them.

## The jump: steering, and a jump out of a run (2026-12-31, proposed)

Issue #196. Ben, 2026-12-31: the jump "feels a little clunkier than I would expect for fighting game mechanics". Of the four things the issue lists as possible causes, he picked two to build before the weekend's playtest, as a proposal on a branch; which of them it is, and the rest, stays open. **Jumping over an enemy is not touched:** an enemy in her lane still stays on the side of her it was on, and that question goes to the meeting as the issue says.

- **A direction held in the air steers the jump.** Each tick it moves her speed along the lane by 0.35 (`Fighter.air_steer`) towards a walk's speed that way, 7. A straight jump with forward held from take-off lands 164 pixels forward, where a jump that left with forward held lands 231; back held through a forward jump shortens it to 46. With nothing held the jump is exactly as it was, so a jump aimed at take-off and left alone has not changed. (At 0.6, tried first, back held through a forward jump landed her 61 pixels behind where she left, which is a platformer's jump more than a fighting game's.)
- **A jump out of a run keeps the run's speed.** Up (or the jump button) while the dash is held as a run jumps at 12 a tick, 396 pixels, where a jump could not start from a run at all: she had to let go, slide to a stop and jump at a walk's pace. Forward held in it neither slows nor speeds it; back held shortens it to 211. The dash's first, invincible ticks and the step back do not jump.
- She still does not turn round in the air, and an air attack follows the steered arc.
- A rising move (the launcher followed with up held) is not steered until it has ended and become a jump.

**Not built, still open on the issue:** a short hop on a tap and a full jump on a hold; a quicker rise or fall (measured here, the jump tops out at 252 pixels, under a standing man's 260, and lasts 33 ticks, both unchanged; the issue's 237 is the arc's height without the game's ticks); and everything about getting behind an enemy.

**What it may cost:** the jump can start on the run's first tick, so a dash with up held is eleven invincible ticks and then a jump at the run's speed, with none of the dash's slide to a stop: a dash jump. Whether that is wanted, or the run should last a few ticks first, is Ben's to say after playing. On a pad's stick, a run with the stick more than 22.5 degrees above level now jumps, as a walk already did (#182). A motion begun in the air (for a spell on landing) steers the jump a little.

**Tested:** `tests/poc_player_test.gd` (a straight jump, a jump left alone, steering forward and back, the speed never past a walk's, no turning, the jump out of a run and its reach, none from the dash's first ticks).
