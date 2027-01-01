# The mana bar shows how to spend it

**Date:** 2026-12-31. **Issue:** #201. **Status: proposed.** Picked by Ben on 2026-12-31 from a list of things to add before the weekend's playtest; the idea and every choice below are his Claude's. For the weekly meeting with the spell economy (#60) and the fourth button (#96, #183).

## Why

The logs of the first playtest (#152) show mana at 100 at every checkpoint after the first wave, in both runs, and no heavy spell cast. The level says nowhere that mana is for the motions: that is in the pause menu's list of keys, which a first-time player has no reason to open while the fight goes well.

## What it is

Under a player's bars, right-aligned with their frame, one line:

- **From a heavy spell's price (30):** "Spell", the fireball's motion as three arrows (down, down-forward, forward), then "+ I or (LT)", Special by its key and its pad button.
- **With a full bar:** "Super", the same three arrows and "x2", then the button.
- **Below a heavy spell's price:** nothing.
- **For a player who is down, and once the fight is over:** nothing.

The arrows follow the way she faces: a motion is written facing right and mirrored when she faces left.

## How it picks

`MotionPrompt.pick` (`scenes/hud/motion_prompt.gd`) reads the player's own move list: of the moves with a mana price and a motion that the player can pay for, the dearest, and at one price the first in the list. So it is data: another character's spells, or a change of price, show without a change here. Today the three heavy spells cost the same and the fireball is first in the list, so it is the one shown. A fighter with no mana bar has no prompt.

A motion that is one half done twice is drawn once with "x2", which keeps the super's line beside the wave count.

## What it does not do

- It does not say which device the player holds: both the key and the pad button are named, as the menus do.
- It does not show the missiles' or the blast's motion, or the free spells on Special alone.
- It does not flash or make a sound when it appears.
- It is not the spell menu of #183.

## Tested

`tests/hud_test.gd`: nothing at 0 and at 29, the fireball at 30, the super at 100 drawn as the fireball's motion twice, the arrows' facing, its place under the frame beside the wave line and over the test readout, and `pick` on a made-up list.

## For Ben to judge in play

Whether it is seen at all during a fight, its size (arrows 22 pixels, text 18), whether "Spell" should name the spell, and whether showing only the fireball is enough.
