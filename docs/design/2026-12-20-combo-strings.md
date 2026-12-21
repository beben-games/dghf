# Combo strings: a third light that ends the string, beside the launcher

**Date:** 2026-12-20. **Issue:** #142. **Written by:** Ben's Claude, from a brainstorm with Ben the same day.

**Status: proposed.** Built on 2026-12-20 (see "As built" at the end, which says where the build differs from this note); not played by Ben. It changes how the "landed hit frees you" rule (#80, `docs/design/2026-10-17-combat-feel.md`, proposed) treats follow-ups, and it is one answer to the ground combo limit of #112, which is for the weekly meeting. Nothing decided changes: moves stay data played by one move player, juggles still end by gravity, every input goes through a player index.

## Why

Ben, 2026-12-20: "we need to start thinking about possible combos, like a three hit light light light, or light light heavy." He had Dynasty Warriors in mind for the play and Absolum as the standard for how fighting feels.

What is in the game today:

- Light, light, heavy exists: `light` cancels into `light_2`, which cancels into `heavy`, the launcher. Landed on one body the three pay 30 mana, one heavy spell (`docs/design/2026-10-17-mana.md`).
- Light, light, light does not. A third press replays `light_2`, and at a wall that never ends: 46 hits unbroken in the measurement on #112.
- The fast one has 15 health and the thrower 20; two lights do 22. A third hit rarely lands on the body the first two hit, so an ending is judged by what it does to the crowd.

What the research review of 2026-12-20 says (`reports/`, local): mashing one button must not be the best play, and fighting games prevent it with chains where a move never cancels into itself; repetition is the genre's most common complaint; Absolum's depth comes from cancelling into movement and from defence that pays, not from long strings; this game has no back attack while being flanked is its normal state.

## What the player does

| Input | What happens | What it is for |
|---|---|---|
| Light, light, **light** | The third light strikes behind her with the butt of the spear, then sweeps the blade across in front. Everyone it touches on her lane is pushed away from her and ends on the floor. | Room. It answers a pile on both sides and ends the string. |
| Light, light, **heavy** | The launcher, as today. | The combo. The body goes up, where the air hits and the spells follow. |
| Light, heavy | The launcher, as today. | The same, one hit sooner. |

- **The third light pays no mana.** Mana is paid for each body a hit lands on, so a wide swing through five bodies at a light's 8 would pay 40, more than the launcher's whole string. At nothing, the two endings are a real choice: room, or a spell.
- **After a landed third light** she can hop, dash, dodge, jump or cast, as after any landed hit, but not start a light or a heavy until the move has played out. Mashing light gives light, light, swing, a pause, and again; it never becomes one unbroken stream.
- **A body on the floor can't be hit** (proposed in `docs/design/2026-10-04-hits-landing.md`, unchanged), so the swing ends the combo on what it touched.
- **A shield stops it** from the side it faces, like any light.
- **It stays on her lane.** Ben: "Your lane only". The blast remains the only move that reaches other lanes.

## The rules that change

1. **A follow-up only starts from the move before it.** `light_2` starts from `light`'s cancel window and the new `light_3` from `light_2`'s, whether the hit landed or not. Before this, a landed hit freed the fighter into any move in her list, follow-ups included, which is how `light_2` followed itself.
2. **A move can end its string.** A landed hit of such a move frees the fighter into movement and spells, not into a normal. Only `light_3` is one today.
3. **A hit can push away from the attacker** instead of the way the attacker faces, so a body struck behind her flies backward. Only `light_3`'s boxes use it today.

Everything else about #80 stays: a landed light or heavy still frees her into a hop, a dash, a spell, a jump, or a normal that is not a follow-up; a whiff or a blocked swing still keeps to the move's own cancel windows.

**What this does not fix.** The other loop of #112, a dash into the running light repeated, is untouched. Any limit beyond these rules (a count of grounded hits, hitstun that shortens, damage scaling, armour for bosses) is still for the meeting.

## Numbers to tune (proposed)

All in `data/moves/poc/light_3.tres`, to be changed in the move preview tool.

| | `light` | `light_2` | `light_3` | `heavy` |
|---|---|---|---|---|
| Length, ticks | 27 | 24 | 36 | 34 |
| Hits on ticks | 8 to 16 | 6 to 12 | behind 6 to 10, in front 12 to 18 | 12 to 17 |
| Reach in front, pixels | 40 to 265 | 40 to 265 | 40 to 290 | 40 to 265 |
| Reach behind, pixels | none | none | 40 to 200 | none |
| Damage | 10 | 12 | 14 | 22 |
| Mana for each body | 8 | 8 | 0 | 14 |
| Push, pixels a tick | 9 | 7 | 12, away from her (built as 5: see "As built") | 3 |
| Lift, pixels a tick | none | none | 12, enough to floor | 32 |

Each body is hit once by the move, by whichever box reaches it first. The cancel window opens on a landed or blocked hit from tick 12 to 26 and lists the jump and the spells.

## The drawing

Jeanne needs one new animation, `light_3`, in `art/skins/jeanne.json`.

A full circle of the spear would break two of the team's own art rules (`docs/art-rules.md`): rule 11, the point toward the enemy in every frame and never reversed, and rule 13, since a levelled spear already spans the canvas. So the motion proposed is the one in the table: the butt driven straight back past her hip, then the blade swept level across in front, the point forward throughout. It hits the same bodies as a round swing would.

Whether the tool can draw it is not known until it is tried. The move works without it: a skin that lacks an animation shows the plain figure for that move. The other Jeanne versions on Ben's Mac and the private placeholder skin would show the plain figure for the third light until they have the animation too.

## Approaches considered

1. **A short string with two endings (picked by Ben: "Short string, two endings").** One new move, one animation for each character, and the loop goes with it.
2. **The full Dynasty Warriors grammar:** four or five lights, a different heavy ending at each step. The most vocabulary, but four to six animations for each character and skin, and the late hits rarely land on a small fry.
3. **No strings, only a limiter:** keep the free cancel and stop the loop with a rule alone. The cheapest, but light gets no ending and stays the one button to press.

For the swing's reach, the lanes beside her were considered and left out: it needs a new rule for melee hits and overlaps with the blast, which the review already finds too strong.

## What is left to the builder

- How rules 1 to 3 are written as data on `Move` and `HitBox`, and where `Fighter` and `Combat` read them.
- The tests: each string from the player's real move list; the third press after `light_2` is `light_3` and never `light_2`; mashing light at a wall no longer chains without end; a body behind is hit and pushed backward; a landed `light_3` allows a hop and a spell and refuses a light and a heavy; the swing pays no mana; the default skin has the animation once it is made.
- The frame cost of a wide box through a packed lane, read with the stress test.
- The controls shown in the game, `docs/STATUS.md`, the cancel sections of `docs/design/2026-10-04-hits-landing.md` and `docs/design/2026-10-17-combat-feel.md`, and a note on #112.

## Claude's calls, for Ben to correct

- The third light hits behind as well as in front. Ben asked for a third light; the back hit comes from the review's finding that the game has no back attack.
- It pays no mana, and nothing but movement and spells follows it.
- The drawing is the butt back and the blade forward, not a full circle.
- Every number in the table.

## As built (2026-12-20)

Plan: `docs/plans/2026-12-20-combo-strings.md`. Tests: `tests/combo_strings_test.gd`. A second reader went over the whole branch before the pull request; two of the points below come from that review.

**The three rules** are `Fighter._can_start` (a follow-up never takes the freedom of a landed hit), `Move.ends_string` and `HitBox.away` (read by `Combat.push_direction`, which also gives the side a guard must face and the half of the body the impact is drawn on).

**A fourth rule, added after the review: a held direction does not walk her off a string.** Walking off is free after a landed hit (#80), and it happened on the first free tick. With the stick held toward the enemy, which is how the game is played, a light pressed six ticks or more after a hit found her already walking and came out as a fresh first light: light, light, light was three first lights, and at a wall a press every 14 to 18 ticks chained 43 hits. Now, while the move being played can still be followed by the next move of its string, only a direction pressed after the hit walks her off (`Fighter._string_goes_on`, `_pressed_since_landing`). Once the window for the follow-up has closed, a held direction walks her off as before. Hops, dashes and jumps are unchanged.

**Where the build differs from the note above:**

- **The drawing is a strike back and a thrust, not a sweep.** The first take, asked to swing the blade across, raised the spear, turned its point backward and smeared a frame. The second keeps the spear level: drawn back so the butt goes behind her, then thrust forward. One frame with a white arc at the point is left out. 4 PixelLab generations.
- **The reach follows the drawing:** 40 to 140 pixels behind (the note said 200) and 40 to 265 in front, the same as the other lights (the note said 290).
- **The push is 5 pixels a tick, not 12.** A body sent flying at 6 or more bowls over the small fry in its way (#63, `Combat.carry_min_speed`). At 12 the third light knocked over every body on the lane in both directions, those off screen included, for no mana: twelve of twelve in the review's run, where light, light, heavy touched one. That is the heavy fireball's job at 30 mana, and nobody decided it. At 5 it floors what it reaches and nothing else. Whether the third light should bowl is a choice for Ben: one number in `light_3.tres`.
- **Walking off waits too.** After a landed third light, holding a direction does not end the move: a light pressed while walking starts at once, which would have brought back the unbroken stream.
- **The second light has a second window** for the third, to its last frame, instead of a longer first one, so its cancels into the heavy and the fireball are as they were.
- **A light after a landed heavy is the first light** (10 damage), no longer the second (12): the second is a follow-up. `tests/hits_test.gd` says so.

**What was measured:**

- Light pressed on a fixed rhythm for 600 ticks against a body with its back to a wall: never more than three hits in a chain, with the stick neutral on rhythms of 1 to 15 ticks and with forward held on rhythms of 2 to 18. On `main` the same fight gives 46.
- **A loop that remains:** a direction pressed afresh after each landed light, then light, so that she walks off every hit on purpose, chains 40 hits unbroken in 600 ticks at a wall. It never uses the third light, and it exists without this work. "The loop is gone for lights" holds for a press rhythm with the stick neutral or held, not for that one; it belongs to #112 with the dash loop.
- **The rules alone do not end the loop: the third light does.** A move list with the second light and no third (the stage's dummy, most test fixtures) still alternates light and second light for 44 hits at a wall. Each character's string needs its own ender, and a window for it that runs to the last frame of the move before.
- Frame cost, on an Apple M4, two runs each, taken before the two changes that came out of the review: 3.75 and 3.74 ms a frame on `main`, 3.82 and 3.63 with the strings. These came from a scratch copy of `scenes/stress_test/stage_draw_bench.gd` in which the player presses light every 4 ticks among 48 bodies; the committed benchmark's knight stands still, so the branch alone does not reproduce them.
- In a window: the body behind is knocked over on the strike, the bodies in front on the thrust, both sides end on the floor, and a body walking in from further back is untouched. A skin without the animation plays the plain figure for that move, with no error.

**For Ben to feel, not changed:**

- With enemies on both sides the strike behind lands first and gives the swing its one freeze, so the thrust in front lands without a freeze for her.
- On a body the third light can't lift (the Captain resists launches) she is free 4 ticks after it is, with lights, heavies and walking withheld; she can still dash, hop, jump or cast.
- `hit_tick` in Jeanne's recipe is the front box's first tick, copied by hand: if that box is retimed in the move preview tool, the recipe's number must follow before the next bake.

**Not done:** Ben has not played it. The other Jeanne versions and the private placeholder skin have no `light_3`. The sword's motion is written in the recipe and was never generated. No test runs the game with a skin that lacks the animation, a shield behind her, or the running light into the string.
