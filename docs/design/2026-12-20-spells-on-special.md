# Spells on Special: one spell button, the stick picks the spell

**Date:** 2026-12-20. **Issue:** #96, step 3 of `docs/plans/2026-10-18-core-loop-feel-pass.md`. **Built by:** Ben's Claude, from Ben's play of 2026-10-18 (spells "could be a little easier to cast"), his note of 2026-10-25 on the issue ("light, heavy, special, guard. Pressing special alone may default to a spell in its less potent form, then specific moves with the special button allow players to cast the more powerful versions"), and his two choices of 2026-12-20: one Special button with the stick picking the spell, and the heavy forms kept on motions.

**Status: proposed.** Not played yet. It changes the button layout Ben and T agreed in writing on 2026-10-11 (two attacks plus guard; E to confirm), from three buttons to four, so it goes to the weekly meeting with the build to play. Nothing decided changes: motions stay (`docs/design/2026-10-03-combat-core.md`), the moves are still data played by one move player, and every input goes through a player index.

## What the player does

| Input | Spell | Cost |
|---|---|---|
| Special | Light fireball | free |
| Forward or back with Special | Light missiles | free |
| Down with Special (down-forward and down-back too) | Light blast, the get-off-me move | free |
| Down, down-forward, forward, then Special | Heavy fireball | 30 |
| Forward, down-forward, then Special | Heavy missiles | 30 |
| Down twice, then Special | Heavy blast | 30 |
| The fireball motion twice, then Special | Super fireball | 100 |

Special is I on the keyboard and the left trigger on a pad, the one trigger that was free. The motions with light (J) and heavy (L) work exactly as before: whoever likes them keeps them, and the light forms by motion are still there.

- **The stick is read on the tick Special goes down.** A press that waits, in the buffer before a move ends or through the freeze of a landed hit, casts what it would have cast at once (the rule of #106).
- **Down wins over a side.** Walking forward and adding down, with forward still held, is the blast. That is the input a player makes when the crowd closes in, so it must never be anything else.
- **A heavy spell you can't pay for** comes out as its light form while the bar flashes red, as with L.
- **A landed hit frees you into a spell on Special**, like any move (#80), and the cancel windows that list a spell take it from either button.
- **In the air and in a dash** Special does nothing: there are no spells there today.

## Two things that differ from the plan Ben picked

**The missiles are on a side, not on up.** The first proposal was up with Special. Up is the jump: held one tick before Special, the fighter is already in the air, where there are no spells, so the input would work only when both went down on the same tick. Forward and back are safe. Up with Special on the same tick still casts, and gives the fireball. Which light spell sits on neutral and which on a side is one number in each move file (`special`), so swapping the fireball and the missiles is a two-line change to try.

**A motion for Special must begin inside its window.** The motion reader is loose on purpose: it asks for the directions in order and allows anything in between, and a direction held since before the window counts as the motion's first step. With J and L that is how it has always been. With Special it would break the blast: walking forward, then down with forward still held, reads as "forward, down-forward", the heavy missiles' motion, and would spend 30 mana on missiles in place of the free blast. So for Special only, the stick has to arrive at the motion's first direction inside the window: a direction that was already held starts nothing. A long crouch and then walking off with Special is the light missiles, not a heavy fireball; down twice means two taps made in the window, so holding a crouch, letting go and tapping down once is the light blast. The motions with J and L are not changed.

## No discount for motions

The research review of 2026-12-20 suggested buttons as the full way to cast, with a mana discount as the reward for a motion. Ben chose to keep the heavy forms on motions, as in his note, so there is nothing to discount: a motion is the only way to a heavy spell, with Special or with L, at the same 30.

What that leaves open, for Ben's play and the meeting: the plan's complaint was that "the heavy motions must fit in 16 to 18 ticks, in a pile, where any hit taken drops the motion". This step makes the light spells one press, the get-off-me blast above all; the heavy spells are as hard to cast in a pile as they were. If they still fight the crowd, the two ways out are a button for the heavy form (Special with heavy held, at full cost, and then the motion could earn a discount) or wider windows.

## How it is built

- `Buttons.SPECIAL` (`systems/input/buttons.gd`), mapped in `InputSource.Device` to the I key for player 1 and the left trigger of each player's pad.
- `Move.special` (`systems/combat/move.gd`), an enum on every move: `NONE` (the default: every move but the spells), `MOTION` (Special in place of the move's button, after its motion: the heavy spells and the super), `NEUTRAL`, `SIDE`, `DOWN` (Special alone with the stick there: the light spells). `Move.special_pick()` turns a stick direction into one of the last three.
- `Fighter._asked_by()` (`scenes/fighter/fighter.gd`) says which waiting press asks for a move: its own button after its motion, as before, or Special. `_try_moves` consumes that press. The order of the move list still decides: the super, then each spell's heavy form before its light one.
- `CommandReader.matches()` takes `fresh`, the rule above, used for Special only.
- The seven spells in `data/moves/poc/` carry their `special`.
- `tests/spells_on_special_test.gd`: each input of the table, the cost and the fall-back, the blast out of a walk, the old ways, a press that waits, a spell out of a landed hit, a player facing left, and the device's mapping.

## Proposed, to confirm or change

- Four buttons: light, heavy, Special, guard. The team's layout was three.
- The key (I) and the pad's left trigger.
- Fireball on neutral, missiles on a side, blast on down.
- Heavy forms on motions only, with no button of their own.
- The stricter start of a motion for Special, and whether J and L should get it too: the reader's looseness also casts by accident with them (walking forward, then crouching with forward held, then J is the light missiles; ducking twice then J is the light blast).
- Special in the air and in a dash, which do nothing today.
