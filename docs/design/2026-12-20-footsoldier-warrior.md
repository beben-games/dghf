# The first enemy: the footsoldier warrior

**Date:** 2026-12-20. **Issue:** #4. **Written by:** Ben's Claude, from a brainstorm with Ben on 2026-12-20. **Status: proposed.** Ben set who the enemy is and how big; the look is a placeholder for the first demo, for T and E to react to. What touches the team's agreements (the sprite size, the art direction) is already on the meeting's list through `docs/design/2026-11-09-jeanne-paladin-and-generated-skins.md`.

## Intent

Step 2 of the combat slice: after Jeanne, the crowd she fights. The small fry are rectangles drawn in code today. This round makes the first one as art, with the method Jeanne's sheets proved: a side-stance still the person approves, then every animation generated from that still through a recipe.

Issue #4 was written in October for CC0 packs of small sprites. With the 1080p direction and generated art, it is this instead.

## Who he is (Ben, 2026-12-20)

> She's cutting through basic anonymous footsoldiers, with basic weapons and armor.

- **English common infantry of about 1430** (Claude's guess, agreed by Ben): a padded jack, a plain helmet, dull colours. Rank and file: nothing on him asks to be looked at twice.
- **The helmet does the anonymising** (Claude's guess, agreed): a kettle hat or a mail aventail keeps the face in shadow, which also sets him apart from bare-headed Jeanne at a glance.
- **No emblems, no elves yet.** English elves and anything fancier are later enemies.
- **The same size as Jeanne.** Ben: "I'd say most footsoldiers are the same size as Jeanne." So her 256 canvas, her height (227 pixels) and her feet line.
- **He is the warrior, and the warrior carries the shield.** Ben: "Fast, shielded, and thrower should be different enemies and kits. Let's pick one as what I've been calling the warrior (shielded makes sense there)." He stands in for the game's `shielded` kind.
- **Clones are fine.** Ben: "Any basic warrior enemy can be a clone for now."

## What this round is not

- **Not the other enemies.** Ben: "Agreed that we need to nail warrior before generating further enemies." The fast one and the thrower get their own look and kit after him.
- **Not the classes.** Ben needs to tell classes of enemies apart later ("warriors, archers, rogues, healers, bombers, etc."). Claude's guess: by silhouette and kit, which is why the warrior stays plain.
- **Not colour coding.** Ben: "Eventually I'd say subtle touches of colour could help provide insights about enemies (such as which type of damage they cause)." Noted for later, not drawn now.
- **Not final.** Ben: "Warrior is still a placeholder for the first actual demo. We'll iterate with T and E and give feedback."
- **Not wired.** The sheet renderer for pooled crowd bodies is code, and code is Ben's.

## How he is made

1. **Stills** (`art/jobs/footsoldier_concepts.json`): four designs that vary what Ben left open (the weapon, the shield's shape, the helmet), each generated twice with the Pro image model at 256: once from words alone, once with Jeanne's top-ranked still lending its rendering (`art/refs/jeanne_black_lys.png`, approved as a reference by Ben on 2026-12-20). Ben picks one, or asks for another round.
2. **Three animations as proof**, from the picked still: idle, walk and the jab. Ben looks before the rest is made.
3. **The rest of the sheet**, the states `scenes/enemies/crowd_body.gd` has for the shielded kind: the shield bash with its wind-up (the telegraph), the hurt, the knock-back in the air and on the ground, the get-up. A recipe, `art/skins/footsoldier.json`, built with `tools/art/skin.py`.
4. **The burning death** of issue #63, generated around his own sprite with the effects artist, as an extra at the end.

`docs/art-rules.md` applies and is written into the prompts as what to draw: a short jack belted at the waist (rule 4), one weapon and one shield and a bare belt (rule 5), the weapon held toward the enemy (rule 11), motions that describe the body and never the force (rule 17).

**Budget range:** 150 to 300 generations, rerolls included (Ben: "Sure, let's start with that").

## Left open

- **The plain kind** (`data/enemies/small_fry.tres`, no shield) has no look of its own in this round. Which sprite it draws is for Ben, in the wiring.
- **Which way the picked still's kit goes for later enemies**: whether the fast one and the thrower are edits of this still (as Jeanne's versions were) or their own stills. Decided when the warrior is right.
