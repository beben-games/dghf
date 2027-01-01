# The mana bar shows how to spend it

**Date:** 2026-12-31. **Issue:** #201. **Status: proposed.** Picked by Ben on 2026-12-31 from a list of things to add before the weekend's playtest; the idea and every choice below are his Claude's. For the weekly meeting with the spell economy (#60) and the fourth button (#96, #183).

## Why

The logs of the first playtest (#152) show mana at 100 at every checkpoint after the first wave, in both runs, and no heavy spell cast. The level says nowhere that mana is for the motions: that is in the pause menu's list of keys, which a first-time player has no reason to open while the fight goes well.

## What it is

Under a player's bars, right-aligned with their frame, one line:

- **From a heavy spell's price (30):** "Spell", the fireball's motion as three arrows (down, down-forward, forward), then the heavy button: "+", its key L drawn as a key cap, "or (Y)". (It was "+ I or (LT)", Special, until the evening: see the last section.)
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

## The button nobody misreads, and a super that can be entered (2026-12-31, night, proposed)

Ben's third play: "What's the super supposed to be? I'm not sure I was able to cast it." His run (19:04) has a full bar for 4,627 of its 6,565 ticks and twelve double quarter circles ended on a button: eleven on **light**, which gave light fireballs, and one on heavy. He never pressed Special once in the run; his three heavy fireballs were all on heavy.

Two causes, both fixed here:

- **The prompt named Special as "+ I or (LT)".** A capital I alone, in the game's font, is a bar. The prompt now names **heavy**, the button he already casts heavy spells with (Special after the motion still does the same): "+", then L in a drawn key cap, then "or (Y)".
- **The reader cut every motion to 30 ticks** (`CommandReader.LONGEST_WINDOW`), whatever its move asked, and the super asks for 40. Read again by the reader alone, his eleven tries on light: cut at 30 ticks, five would have been the super with heavy in light's place and one with Special (which also wants the first direction to begin inside the window); cut at 40, nine with either. The two others were pressed too early in the second quarter circle. The one he ended on heavy (tick 3,988) was too slow for 30 ticks and is the super at 40: played back now, the super starts there, and a hit stops it on the same tick.

**A motion is used up by the move it starts** (`PlayerInput.use_motion`). A review of the longer cut found that, with a full bar, a light fireball followed by a quarter circle and heavy read as the double motion and spent the bar on a super: what the stick did up to a press that started a move is no longer read for the next one.

Not changed: 40 ticks (two thirds of a second) is still what the super asks. A first-time player on a keyboard may want more; that is a number for play to settle (`motion_window` in `data/moves/poc/super_fireball.tres`, and the cut with it). The pad's players are told (Y) where the left trigger also works.

Also for play to settle: the heavy fireball's own quarter circle must fit in 16 ticks; slower, heavy gives the plain heavy attack. His second quarter circles took 12 to 15.

Tested: `tests/spells_on_special_test.gd` plays two of his double motions tick for tick, by heavy and by Special, and a light fireball followed by a heavy one at seven spacings; `tests/hud_test.gd` holds the prompt's key to the key heavy is on.

## The pad's button is drawn as a button (2026-12-31, late night; proposed)

Ben, after the night's changes: "let's draw xbox controller buttons like we drew keyboard keys". In the prompt the pad's heavy button was the text "(Y)"; it is now a round button as tall as the key's cap, dark inside with a rim and a letter in that button's colour (`MotionPrompt.PAD_INKS`: A green, B red, X blue, Y amber, as most pads print them), after the word "or".

Not changed: the pause help still names pad buttons in words, "(X)", "(Y)", "the left trigger": it is a block of text, and drawing buttons in it is a layout of its own. A pad that prints other letters (a PlayStation pad's shapes) shows the Xbox letter.

Tested in `tests/hud_test.gd`: the button is round, as tall as the cap, after it on its line and inside the prompt, in its own colour.


## Two lessons besides the spells: the guard and the running attack (2027-01-01, issue #223, proposed)

From Ben's five runs of 2026-12-31: 0 to 2 hits blocked a run against 22 to 46 taken, and no running attack in any of them, on a character whose guard is her class and whose running attacks have animations of their own. The level taught the spells and nothing else. Picked by Ben on 2027-01-01 for the weekend's playtest ("Sure, why not").

- **The guard**, as the level's first wave walks in: `Guard: hold [K] or (B)`.
- **The running attack**, when a stone thrower is on the screen: `Run: [Shift] or (RT) + → then [J] or (X)`, the arrow pointing at the nearest thrower. It is the answer to him that #97 asks the playtesters about.
- Both are drawn over the player's head by the prompt that shows the spells, each key as a key and each pad button as a button; the trigger, whose name is two letters, is a pill.
- **A lesson goes** when its player has done it once in the level: the guard held for 20 ticks in one go (a press meant: taps do not add up), or a running light or heavy started. R teaches again, as it does the spells.
- **Or after ten seconds on the screen** (600 ticks shown, not 600 ticks of the level). The spell's prompt shares the place, and a player who never guards must still be told of the spells. This is where it differs from the spell's prompt, which stays until the spell is cast.
- **One at a time**, in this order: a spell cut short, the guard, the running attack, then the spell's prompt. While a lesson shows, the spell's prompt is still under the bars.
- Each player has their own; one who joins is taught from then. In the level only: the sandbox and the boss fight teach nothing.
- Drawing only. The fight does not read it and the kept replays are untouched.

Claude's calls, all of them: the wording, the ten seconds, the 20 ticks, the order, and that the lesson for the running attack waits for a thrower and does not show at the first dash. Not answered here: whether the guard goes unused because nobody is told of it or because it is not worth holding (#98). The playtest's logs will say whether blocked hits go up (`blocked`, and `taken` since #222).

Tested in `tests/hud_test.gd`: each lesson's moment and pieces, the arrow's way, the spell's prompt waiting its turn, the ten seconds, a lesson for each player, none in the sandbox. Not judged in play.
