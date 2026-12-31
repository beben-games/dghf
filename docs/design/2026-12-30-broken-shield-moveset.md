# A man whose shield is broken fights without it

**Date:** 2026-12-30. **Issue:** #167. **Status: proposed.** Written by Ben's Claude from Ben's pick; Ben approved the design on 2026-12-30 and it is built (see the end). Ben has not played it. The enemy kinds it changes (`docs/design/2026-10-17-enemy-kinds.md`) are themselves proposed, so this is Ben's call as a proposal, not a team decision.

## Why

Ben, 2026-12-30, after the shielded man was drawn without his shield once it breaks: "I think shielded items should change their movesets and lose ability to guard when their shields are broken."

What the game does today:

- **Guarding is already lost.** A body blocks only while its shield is above zero. No test checks a hit landing after the break.
- **The moves do not change.** He still plays the shield bash one swing in three, with its red mark and its guard break, drawn as an overhead chop.

Breaking a shield should take something from the man: his defence, and the one move the player cannot block.

## Goals

- Once the shield is broken, he has the moves of a man without one.
- A rule held in data, so a later shielded enemy gets it without new code.
- No new art: the animations made for the axe man without his shield are the ones used.

**Not in this change:** anything drawn of the shield breaking (pieces, an effect); a change to the man while he still has his shield; new numbers for the shield itself.

**Would make it a failure:** a slower crowd; a hitch when the first shield breaks; a replay that no longer plays back the same.

## Approaches

Three were put to Ben; he picked the first ("Two chops").

1. **Two chops (picked).** He keeps the chop, and the bash becomes an overhead chop that can be blocked. Breaking the shield takes away his defence and his dangerous move. No generations.
2. **Faster and wilder.** The same, and he walks faster and presses. A real change of behaviour, but breaking a shield becomes partly a punishment.
3. **The chop only.** Nothing replaces the bash. The simplest, but he becomes a slow plain footsoldier and the overhead chop made for him goes unused.

## The design

**A kind names the kind its bodies become.** `CrowdKind.broken` is another `CrowdKind`. When a body's shield breaks, it becomes that kind on the spot: its moves, speed, reach and art. It keeps its health, its place, its lane and the launch of the blow that broke the shield. A kind that names none behaves as today.

**The kind he becomes**, `data/enemies/shielded_broken.tres`:

| | With the shield (unchanged) | Shield broken |
|---|---|---|
| Art | `footsoldier/axe` | `footsoldier/axe_bare` |
| Shield | 40 | none |
| Walk speed | 3 | 3 |
| Usual swing | the chop (`jab`), 5 damage | the same |
| Second move, one swing in three | shield bash: 36-tick wind-up, 12 damage, **breaks a guard**, red mark | **overhead chop**: 36-tick wind-up, 12 damage, **can be blocked**, no mark |

**The overhead chop** is a new move, `data/moves/crowd/overhead_chop.tres`: the bash's numbers without the guard break.

**The red mark becomes the sign of a guard breaker.** Today it shows over the wind-up of any second move. It will show only when the move's hit breaks a guard, so the mark always means "do not block this". Claude's call, to change: the other way keeps the mark on every second move as "a heavy hit is coming".

**`CrowdKind.skin_broken` goes.** It was added on 2026-12-30 only to draw the man without his shield; the kind he becomes carries its own art. His sheet is still loaded with the first one, so the first shield to break loads nothing.

**Every number is data to tune by playing.**

## Tests, written first

- After the break he is the other kind, with the health he had.
- A hit from the front lands on him; none is blocked.
- His second move does not break a guard: a guarding player blocks it and keeps their guard.
- No mark over his wind-up; the mark still shows over the bash of a man with his shield.
- He is drawn from the sheet without the shield, in every state.
- A body revived as the shielded kind has its shield and its bash again.
- A kind that names no other kind is unchanged when its shield breaks.
- The replay test still plays back the same.

Then the whole suite, and the crowd's drawing bench with shields broken in it.

## As built (2026-12-30)

- The change of kind is in `CrowdBody.take_hit`, on the hit that breaks the shield: inside the fight's own tick, so replays hold.
- The animation in his sheet is renamed `overhead_chop` and he has no `shield_bash`; the axe man with his shield has no `overhead_chop`. A rebake of his sheet's list of animations: the picture is unchanged, and no generations.
- `scenes/stress_test/crowd_draw_bench.gd` takes `--broken`, which adds men whose shield is already broken to the mix.

**Checked:** the tests above, each watched failing first; the whole suite, 28 scripts, passes. A sandbox capture shows him thrown without his shield, then winding up the overhead chop with no mark. The crowd's drawing bench, Apple M4, the four kinds mixed, without and with the broken men: 4.13 and 4.18 ms a frame at 200 bodies, 11.94 and 12.02 ms at 500.

**Not checked:** nobody has played it. The capture's player did not guard, so the guard holding the chop is checked by its test only. The numbers are the bash's and are not tuned.
