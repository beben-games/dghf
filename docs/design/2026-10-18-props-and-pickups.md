# Props and pickups: barrels in three states that drop health

**Date:** 2026-10-18. **Issue:** #64, step 7 of `docs/plans/2026-10-17-vertical-slices.md`. **Built by:** Ben's Claude from the plan, with Ben at the keyboard. Ben has not reviewed the numbers yet.

**Status: proposed.** Barrels stand on the stage, break in three states under anyone's hits, and drop a health potion the player walks over. They are the first things T and E can draw with `docs/art.md` (a destructible prop: whole, damaged, broken, plus debris; a pickup); until then they are drawn in code.

## What it does

- **Barrels** stand in a lane at an x. A hit from anyone, players or enemies, projectiles too, knocks them to the next state: whole, cracked, broken. The breaking hit drops a **health potion** where the barrel stood; the broken barrel lies there a second and a half, then goes.
- **The potion** bobs on the ground. A living player who walks over it in its lane picks it up and heals 25, capped at full health; a full player picks it up too.
- **Hitting a barrel is free:** it doesn't count toward the combo, pays no mana or guard, and missiles never home on it. The hit's hitstop plays as on anything.
- **The melee's arenas have barrels**, placed by the level data: two in the first, three in the second. In the sandbox, **6** puts one in front of you; F2's presets move them with the lanes.

## Numbers to tune (proposed)

| What | Value | Where |
|---|---|---|
| Hits a barrel takes | 2 (whole, cracked, broken) | `Prop.barrel_hits` |
| A potion heals | 25 | `Props.heal` |
| Pick-up reach, along the lane | 70 px | `Props.pickup_reach` |
| A broken barrel lies there | 90 ticks | `Prop.GONE_AFTER` |
| Barrels in the melee | arena 1: x 1,900 front lane, x 2,200 back lane; arena 2: x 3,700 middle, x 4,600 back, x 5,300 front | `data/levels/melee.tres`, `ArenaData.props` |
| The pool | 24 props | `Props.capacity` |

## How it is built

- `Prop` (`scenes/props/prop.gd`) is a `Body` of team 3 with no health of its own: a barrel counts hits, a potion can't be hit. `Body.fights()` is false for it, which `Combat` reads to skip the combo count and the pay, and `Projectiles` to skip it when a missile picks a target. `Props` (`scenes/props/props.gd`) is the pool, ticked by the stage after the crowd: it drops the potion when a barrel breaks, hands potions to players who walk over them, and takes done props back. The stage adds the live props to the bodies `Combat` resolves.
- `ArenaData.props` is a list of (x, lane) for the barrels of an arena, placed when the level starts.

## Proposed: choices made while building, to confirm or change

- **Only barrels for now.** Crates and anything else are a `kind` on the same prop; the issue's "room for power-ups later" is a new kind that does something else on pick-up.
- **Enemies break barrels too.** A crowd that jabs through a barrel at the player breaks it, and a thrower's rock does. The alternative is props that only players can hit.
- **A full player still picks the potion up.** Simpler, and it clears the floor; a potion that waits for a hurt player is the alternative.
- **No debris flying, no sound.** The broken state is planks on the ground; the crowd feel pass (#63) and the sound pass (#65) can add to it.

## The barrel's art, and food for the pickup (2026-12-30, proposed)

Step 6 of the first level slice. Ben on 2026-12-30: the barrel and its pickup are generated, not left as T's and E's first drawing; of twelve barrels he picked **A1**, a stout pale oak cask with four iron hoops; and of the pickup: "let's replace health potions with food. Low end health recovery item could be gruel or soup."

**The barrel** is drawn from `assets/sprites/props/barrel_states.png`: three cells of 128 in a row, whole, cracked and broken, each standing on the same pixel of its cell (64, 120), so a hit does not move it. `Prop.art_region()` picks the cell. The whole barrel is 84 by 109 pixels, the size of the box hits land on (80 by 110).

- **Made with** `generate-image-v2` on a 128 canvas from words alone (`barrel_a` in `art/jobs/props_barrel.json`, the first of its four images), then `edit-images-v2` on that image for the two other states (`a1_cracked`, `a1_broken_heap`), 10 generations a call. The cracked barrel kept the whole one's outline to the pixel. `tools/art/prop_sheet.py` joins them.
- **The broken state is Claude's call, to change:** the low heap of staves, hoops and the lid. The other take (`a1_broken_stump`, the bottom third still standing with jagged staves) is on Ben's Mac. A stump still reads as something in the way; the heap reads as gone.
- **Set aside:** the barrels steered by Jeanne's still (they filled the canvas, up to 102 by 126), the tarred ones with willow bands, and all 48 potions.
- `assets/sprites/props/` is a new folder, for props that are not a character, an enemy or an effect.

**The pickup is a bowl of gruel** (Ben's pick on 2026-12-30, G6 of sixteen: a dark wooden bowl of grey-brown gruel with a spoon standing in it), drawn from `assets/sprites/props/gruel_bowl.png`, one cell of 64 with the bowl standing on (32, 62). It is 52 by 56 pixels and bobs a little above the ground, as the drawn potion did. Made with `generate-image-v2` on a 64 canvas from words alone (`food_gruel` in the same job, its sixth image). The older text above still says potion: the thing is the same, a pickup that heals 25. Set aside on Ben's Mac: the other gruels and sixteen bowls of soup. On a 128 canvas the bowl fills it (about 100 wide) whatever size the words ask for, so the small canvas is the path for pickups; its outline is thicker than the characters'.

**The newest prop is drawn over the others in its lane** (`Props.spawn`). The pool handed out its props from the end, so a pickup was drawn under the barrel it dropped from, and the heap, wider than the planks drawn in code before, hid the bowl until it faded.

**Faults for Ben to judge in play:**

- The bowl is brown on a brown floor. It reads by its pale gruel and its bob, less than the red potion did.
- A bowl of gruel floating and bobbing is a pickup's habit, and odd for a bowl. It could sit on the ground.
- The barrel's shadow is the round one drawn in code, the same under all three states.

**Open, for Ben and the team:** food in tiers (gruel or soup at the low end, and what above it), and what each heals; today there is one pickup and it heals 25.
