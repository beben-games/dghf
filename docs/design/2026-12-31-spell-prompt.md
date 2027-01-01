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

## Over her head, until she has done it once (2026-12-31, evening, proposed)

Ben played the level with the line under the bars: "I did not see the prompt". A player's eyes are on their character, not on the corner.

So the same line is also drawn in the world over the player's head, half as big again (arrows 32 pixels, text 26) on a dark plate, bobbing a little:

- It shows whenever the line under the bars shows, **until that player has cast a spell of that word once in this level**: a heavy spell for "Spell", the super for "Super". Then it never comes back for that word, and the line under the bars is what is left.
- A light spell does not count: it is free, so it teaches nothing about mana.
- A spell counts once it has left her hand. One she is knocked out of during its wind-up does not: in Ben's run of 2026-12-31 the one heavy fireball he tried was cut short on tick 19 of 22, so he saw no sword, and the prompt had gone.
- It starts again with the level, and when the level is started over with R. Each player has their own.
- It stays on the screen at the screen's edge, and sits above the tag when players wear one.

The rule is `PocStage._update_head_prompt`; the sizes are `MotionPrompt.over_head()`.

Where it shows that nobody asked for, for Ben to say (found in review):

- **In the sandbox and the boss fight** a player starts with full mana, so "Super" is over her head from the first tick until she casts it. In the boss fight the camera's zoom enlarges it with the world (531 pixels wide at the closest zoom).
- **In co-op** two players standing within about 350 pixels of each other have their prompts one over the other, which is how they stand when the second joins.

## How it picks

`MotionPrompt.pick` (`scenes/hud/motion_prompt.gd`) reads the player's own move list: of the moves with a mana price and a motion that the player can pay for, the dearest, and at one price the first in the list. So it is data: another character's spells, or a change of price, show without a change here. Today the three heavy spells cost the same and the fireball is first in the list, so it is the one shown. A fighter with no mana bar has no prompt.

A motion that is one half done twice is drawn once with "x2", which keeps the super's line beside the wave count.

## What it does not do

- It does not say which device the player holds: both the key and the pad button are named, as the menus do.
- It does not show the missiles' or the blast's motion, or the free spells on Special alone.
- It makes no sound when it appears.
- It is not the spell menu of #183.

## Tested

`tests/hud_test.gd`, for the line under the bars: nothing at 0 and at 29, the fireball at 30, the super at 100 drawn as the fireball's motion twice, the arrows' facing, its place under the frame beside the wave line and over the test readout, and `pick` on a made-up list.

And for the one over her head: shown at 30 mana with what the line under the bars shows, bigger, in the world over every body and effect, centred just over her head and on the screen at its edge; a free spell leaves it, a heavy spell removes it for good, a full bar brings it back for the super until that is cast, and a player who is down has none.

## For Ben to judge in play

Whether the one over her head is seen, and whether it is in the way: it covers whoever stands behind her head in the lane above. Whether "until cast once" is the right moment to stop, or a few seconds would do. Whether "Spell" should name the spell, and whether showing only the fireball is enough.
