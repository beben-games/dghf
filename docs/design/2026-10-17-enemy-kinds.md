# Enemy variety: kinds of small fry as data, and a telegraphed guard breaker

**Date:** 2026-10-17. **Issue:** #61, step 4 of `docs/plans/2026-10-17-vertical-slices.md`. **Built by:** Ben's Claude from the plan, with Ben at the keyboard. Ben has not reviewed the numbers yet.

**Status: proposed.** The crowd body stays one pooled `CrowdBody`; a `CrowdKind` resource in `data/enemies/` says what it is when revived: health, speed, colour and size, reach, a shield, its swing and an occasional special. Four kinds to start, and the director mixes them into every wave. Every number is data to tune by playing.

## The kinds

| Kind | Health | Speed | What it does | Beat it with |
|---|---|---|---|---|
| **Small fry** (`small_fry.tres`) | 30 | 4 | The jab, as before. | Anything. |
| **Fast** (`fast.tres`) | 15 | 7.5 | Slighter, with a knife; closes in quickly and jabs. | A light; it dies in two. |
| **Shielded** (`shielded.tres`) | 40 | 3 | A shield of 40 stops hits from the front while it stands or walks, drained by their damage; the hit it can't take breaks it and launches the body. One swing in three is the **shield bash**: a 36-tick wind-up with a red mark over its head and the shield raised, then a hit that **breaks a raised guard**, so a player who blocks it is launched. | Two heavies, hits from behind, or a launcher. Dodge the bash, or step out of its reach: it travels. |
| **Thrower** (`thrower.tres`) | 20 | 3.5 | Stops 520 pixels away, backs off when the player comes within 320, and throws a rock: a small slow projectile for 8. Since issue #97 he backs off at 2.5, gives 140 pixels at most and then holds his ground for 90 ticks, and one thrower at a time winds up at a player. | Close in: he gives a step and stands. The running light from where he stops. A fireball from range. |

A wave of ten is mostly plain, with every sixth from the second fast, every sixth from the fourth shielded, and every eighth from the seventh a thrower (`PocStage.wave_kind`): about two fast, one or two shielded and one thrower. In the sandbox, **3**, **4** and **5** put one of each in front of you.

## How it is built

- `CrowdKind` (`systems/enemies/crowd_kind.gd`): `max_health`, `walk_speed`, `body_color`, `scale`, `look` (how the plain figure is varied), `attack`, `special` and `special_one_in`, `reach`, `keep_away`, `shield`.
- `CrowdBody.revive` takes a kind and applies it; `CrowdDirector.spawn` takes a kind, the plain small fry when left out. The director asks each body its `reach()` and `keep_away()`, rolls the special one swing in `special_one_in` when it hands out a token, and gives bodies the stage's `Projectiles` for their rocks.
- **The shield** reuses the guard-bar rules on the crowd body: `blocks`, `blocks_hit`, `take_block` (drains, nudges back) and `take_hit` (breaks: the hit lands with at least an 18 launch, and `just_broke` shakes the screen).
- **The guard breaker** is one flag on hit data, `HitBox.breaks_guard`: no guard or shield stops it, and a raised guard breaks (the fighter's own break rule: bar emptied, launched). The bash has it; nothing else does yet.
- The telegraph is `CrowdBody.telegraphing()`: the wind-up of a special before its first hit frame (since issue #167, only of one whose hit breaks a guard). The figure leans back, raises its shield and shows a red mark; a skin can use the same test.

## Proposed: choices made while building, to confirm or change

- **The shield blocks until drained, not forever.** The issue said "needs a heavy or a grab"; there is no grab yet. Two heavies (22 each against 40) do it, as do four lights; a launcher breaks it on the hit that empties it.
- **The bash breaks the guard rather than ignoring it.** A guarding player is launched, as by a guard break; a dodging one is fine; a walking one just takes 12. It travels 6 pixels a tick during its hit so it reaches a player who backs up a little.
- **Throwers hold a token** like any attacker, so three throwers at range can keep the player busy with no melee pressure. They may need their own count. (They have one since issue #97: see below.)
- **Mixing by position in the wave**, not by data: the arena's waves are still counts. #62 (waves as data) can carry a kind list per wave.

## Since then

- **2026-12-30, issue #167 (proposed):** once his shield breaks, a shielded man becomes another kind, `shielded_broken.tres`: he cannot guard, and his second move is an overhead chop that a guard holds, with no red mark. `docs/design/2026-12-30-broken-shield-moveset.md`.
- **2026-12-31, issue #97 (proposed): the thrower gives a step and stands.** The last step of the core-loop feel pass, from Ben's "the casters flee too much and are hard to reach with our current player character" (2026-10-18). Tuned with Ben playing the sandbox; every number is still data to change.

  | What | Before | Now | Where |
  |---|---|---|---|
  | Stopping distance | 520 px | 520 px | `reach` in `data/enemies/thrower.tres` |
  | Keep-away: he backs off when a player is nearer | 320 px | 320 px | `keep_away` |
  | Back-off speed | 3.5 a tick, his walk | 2.5 a tick | `back_off_speed` (new; 0 is the walk speed) |
  | Ground he gives in one go | no limit | 140 px | `back_off_step` (new; 0 is no limit) |
  | How long he then holds his ground | never | 90 ticks | `back_off_rest` (new) |
  | Throwers holding a token on one player | up to all 3 | 1 of the 3 | `thrower_tokens` on the director (new) |
  | The running light | a 225 px box from 40, 9 a tick of travel | unchanged | `data/moves/poc/dash_light.tres` |

  - **The step.** Once he has given 140 pixels he stands, and throws if he has a token, until 90 ticks have passed without backing off; then he has a whole step again. A part of a step left unused comes back the same way. The body caps its own last tick, so the step is exact (`CrowdBody.backed`, `stood`), except against the stage's edge, where the step is spent without ground to give and a cornered thrower turns and throws. A rest of 0 means he never holds, so the step is no limit.
  - **Whose token is a thrower's.** A body whose usual attack is thrown (`CrowdBody.throws()`), while it is in its throw or has just been handed the token for it (`throwing()`). The other two tokens stay for the men who come close; the count is kept with the director's other counts, and `crowd_linear` checks it both ways. A thrower knocked out of his throw stops counting at once, so another may throw.
  - **Why the keep-away is still 320.** The first set played had it at 220, so that a standing light (which reaches 320: a 265 px box and half his body) landed before he moved. Ben, alone with one thrower: "it feels like it starts walking away too late". Back at 320 with the slow step: "Feels right". Measured headless with his rocks off, a light pressed after walking up to him lands at every keep-away from 220 to 320 with the back-off at 2.5 (and at 320 with the old back-off too), so the earlier reaction costs nothing in reach.
  - **What was measured.** From his stopping distance a dash and the running light land for a press 9 to 18 ticks after the dash (he is mid-throw and stands), before and after the change; `enemies` pins the step, the stand and the one token, which are new, and guards that window and the walked-up light, which held before too.
  - **Not said yet.** The issue asks that Ben catch a thrower with the running lunge on the first try most of the time. His three sandbox runs of 2026-12-31 show no running light in their logs. His call the same day: the question goes to T, E and L (the playtester) with the other playtest asks. It is in the "Playtest notes" section of the team's Google Doc, as a thing to try and as a question with a line for each of the three. A build with this change (`6723a5a`) is in the shared folder since the same day, beside the one before it (`34239b0`), which has the old thrower; the doc says which to play. Nobody has played the new numbers in the level.
  - **Known and left.** A thrower hit during his throw never throws again, and keeps one of the player's three tokens until he dies. That is not new and not his alone: on `main` any body hit in its swing keeps `has_token` (the director only takes it back on the swing's last frame, or from the dead), so it never swings again. It is a bug of its own, for its own issue, since fixing it changes how hard every kind presses. A thrower holding his ground with a player closer than about 120 pixels throws over him: the rock leaves 150 pixels ahead of his feet (since #4), so a thrower you stand against is harmless. His rock stops a run: the dash is invincible for its first ticks only, and a rock that lands on the way ends the run in hitstun. A walking player pushes him along, as it does every body (players are walls, issue #75), which is not his backing off. He turns his back to step away, as before. Two of the kept replays were blessed again, and neither ends on a cleared level any more (`tests/replays/README.md`).
