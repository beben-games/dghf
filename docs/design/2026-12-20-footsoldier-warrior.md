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
- **Not wired** in this round. The sheet renderer for pooled crowd bodies came after, as issue #132 (`docs/design/2026-12-20-crowd-sheet-renderer.md`).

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

## What was made (2026-12-20)

**The stills** (80 generations). The four steered by Jeanne's still stood 226 to 228 pixels tall with their feet at y 245, hers to the pixel, in her stance. The words-only four drifted (221 to 243 pixels), and two showed the shield from the inside. All eight read more realistic than Jeanne. Ben:

> A B C and D with Jeanne as style image look OK, except the mace on holds his mace weirdly. Let's pick the axe guy for now, but keep the others around for later.

So the warrior is the axe man: a kettle hat, a green padded jack, knee cops, a hand axe and a plain heater shield. The other stills stay on Ben's Mac (`art/raw/footsoldier_concepts/`) for the later enemies.

**The proof** (9 generations): one idle, three takes of the walk and three of the jab. Ben: "Build the rest", without naming a take.

**The sheet** (14 generations): nine animations, 77 frames on a 288 by 256 cell, feet at (124, 245) as Jeanne's, in `assets/sprites/footsoldier/axe/`. Ben approved it as it stands ("Yes, open the PR").

| Animation | Frames | From | Faults Claude can name |
|---|---|---|---|
| `idle` | 8, loops | its own call | none measured: the feet hold their pixels |
| `walk` | 8, loops | take a of three | every take stands 4 to 5 pixels above the feet line for three frames and turns his chest to the camera |
| `jab` (34 ticks, hits on 16) | 13, retimed so the full reach is on the hit tick | take c of three | one frame with the axe head smeared mid-swing |
| `shield_bash` (62 ticks, hits on 36) | 17, retimed | take d of four | at full reach the shield is seen from its dark inner side |
| `block` | 1 | the last frame of its call | he turns toward the camera behind the shield |
| `hurt` | 8 | its own call | none measured |
| `launched`, `knockdown` | 8 and 2 | one knock-back call | lying flat he spans the canvas width |
| `getup` | 12 | starts from the knock-back's last frame | the last four frames are the stance |

**Claude's calls, to change:** the take of the walk (a), of the jab (c, because it lands at the height the move hits) and of the bash (d, because its wind-up raises the shield high, which is the telegraph `crowd_body.gd` shows). Each is one word in the recipe (`from`) and costs nothing to change; the takes are hidden entries (`_walk_a`, `_jab_c`, `_bash_d`).

**The burning death** (32 generations, `art/jobs/footsoldier_burning.json`): four candidates, all starting from his still. Two are animations of the still (his jack catches fire and he crumbles; he chars to a black shape and falls apart into an ash heap), on his canvas and feet line. Two are from the effects artist around the still (he turns white-hot and bursts; he chars from the feet up and scatters), on their own canvases. All four show the sprite itself burning, which is what Ben asked for on #63. Ben has not picked one; none is in the repository.

**Ben's review of the burning deaths (2026-12-20):**

> None for now, but good effort, especially 1 and 2, let's keep them. Let's assume we also need flying off burning death animation (pushing out enemies and making them fly off is a big part of the fun).

So none is committed yet; the two animations of the still (1 and 2) are kept as the direction, and the effects artist's two are set aside. **The flying-off burning death** (10 generations, the `fly_` calls of the same job file): the same two deaths with the body thrown backward while it burns, as animations of his still, at 16 frames and again at 24. All four leave the ground, fly on their back burning and end as ash or embers on the ground. Faults Claude can name: in the 16-frame "catches" take and the 24-frame "chars" take the lying body turns back to its unburnt colours for one frame before the ash; the 24-frame "catches" take tints his whole body orange from the third frame; the 24-frame "chars" take leaves its ash heap at the feet end of where the body lay. Waiting on Ben's pick. In the game the launch moves the body, so the pick is baked as frames in the air and frames on the ground, the way `launched` and `knockdown` take theirs from one knock-back.

**Ben's review of the flying-off takes (2026-12-20):**

> 5 is good but the flames could look better
> 6 is very good

Take 6 (thrown, he chars to a black shape and falls apart into ash, 16 frames) is in the sheet: `burn_launched` is its seven frames in the air, `burn_down` its six on the ground from the landing to the ash heap. The sheet is now eleven animations and 90 frames. The game asks for neither name yet. Take 5 (thrown, his jack catches fire and he crumbles) got three more takes with the flames reworked (6 generations): another seed, which gave a comet tail of fire behind him; small flames all over that grow tall once he lies; and fire hugging his whole shape, which makes him a figure of flame. Ben on those three, the same day:

> 6 is better, reworked is weird
> I like the whole street fighter dhalsim effects vibe of catching on fire

So none of the three replaces anything: they stay on Ben's Mac as rejected candidates, and take 6 is the flying-off burning death. The second line is the direction for fire on a body from here on: the whole figure lit as one burning shape, as take 6 does with its outline of fire around a darkening body, in place of separate flames drawn on top of an unchanged sprite. Whether the game gets that from generated frames per enemy, as here, or from one effect in code that recolours any enemy's own frames is Ben's call, and open.

Ben then asked for a standing burning death in take 6's look. Four `stand_` takes (8 generations) share take 6's words for the fire and the ash and differ in what his body does: he falls back (two seeds), kneels and topples forward, or falls apart where he stands. Measured: the second seed of the fall and the kneeling take each show him in his unburnt colours for a frame or two after the fire has taken him, and the first fall ends on a grey body shape beside the ash. Ben on those four:

> I like 14 except that the transition to ash isn't as smooth. Can we do 14's animation but smoothly transitioning to ash like 15 does?

14 is the kneeling take, 15 the one that falls apart where he stands. Take 14's motion is kept as generated: three endings (`kneel_end_` in the job, 4 generations) start from its frame 14, the black shape curled on the ground, and are joined after its first fifteen frames. One stays curled and crumbles to a heap in eight frames, one crumbles more slowly over twelve and ends as a flat scatter of ash, and one has the grey figure rise to its feet before it crumbles. A fresh generation of the whole animation with both sets of words (2 generations) changed the kneeling and shows him in tan and steel colours for three frames. Ben picked the first of those ("Bake 16"). It is in the sheet as `burn_stand`, 21 frames at 5 ticks each, played once: the fire takes him, he darkens to a black shape, sinks to his knees, topples forward, turns to ash and crumbles to a heap. The sheet is now twelve animations and 111 frames. The game asks for none of the three `burn_` names yet. The line of fire reaches up to 7 px under his feet line.

**Spent:** 165 generations of the 150 to 300 range.

## What is left

- **The wiring** is done in issue #132 (`docs/design/2026-12-20-crowd-sheet-renderer.md`, proposed): one renderer per lane, one shared texture per kind, measured with up to 500 bodies. Only the shielded kind wears him (Ben, 2026-12-20); the plain kind has his own sheet, below.
- ~~Ben's pick of a burning death and how the game chooses.~~ **Played in the game since 2026-12-30**: the flying-off one, for all four footsoldiers, when fire kills (`docs/design/2026-12-30-effects-wired.md`, "The burning deaths in play"). The standing one is in the axe man's sheet and not asked for, since every death flies.
- **Ben's notes on the fast one and the thrower** (both have their sheets since 2026-12-30, below), and the thrower's numbers (#97). Ben moved them ahead of T's and E's reactions with the first level slice (`docs/plans/2026-12-30-first-level-slice.md`). The five stills not picked for the plain kind (a falchion, a maul, a sword and a polearm among them) are on Ben's Mac in `art/raw/footsoldier_plain/` beside the first round's.
- **The walk's 4 to 5 pixels** above the feet line: a reroll, or the bake snapping a ground animation's lowest pixel to the line.

## The plain one (2026-12-20, evening)

Ben, after choosing that only the shielded kind wears the axe man: "Make the plain one". The plain small fry (`data/enemies/small_fry.tres`) is the crowd's most common body and carries no shield.

**The stills** (`art/jobs/footsoldier_plain.json`, 60 generations): two edits of the axe man's still, so the figure stays the same man without his shield, and four new designs steered by Jeanne's still (a falchion and a hood, a two-handed maul, a sword and a mail coif, a polearm). All six stand with their feet on her line. Ben: "2, the brown hood": the axe man in a rust-brown jack and a dark wool hood, his left hand an empty fist raised as a guard. He reads apart from the green shielded man by colour and by head, and his face is hidden.

**The sheet** (`art/skins/footsoldier_plain.json`, 14 generations): seven animations, 60 frames on a 256 by 256 cell, feet at (124, 245), in `assets/sprites/footsoldier/hood/`. A recipe of his own, because every motion of the warrior's names the shield. Ben approved the sheet as it stands ("Yes, open the PR") without naming takes, so the takes are Claude's calls and change for free in the recipe.

| Animation | Frames | From | Faults Claude can name |
|---|---|---|---|
| `idle` | 8, loops | its own call | none measured |
| `walk` | 8, loops | `_walk_c` of three takes | as the warrior's: he stands 4 to 5 pixels above the feet line for three frames and turns his chest to the camera. `_walk_a` and `_walk_b` also draw his back leg as a dark shape for two frames |
| `jab` | 34, one per tick | `_jab_b` of three takes | the axe lands at belly height, inside the move's hit box but lower than the warrior's chop. `_jab_a` and `_jab_c` drew a white arc behind the axe (rule 17) and are not used |
| `hurt` | 8 | its own call | a small lean back |
| `launched` | 10 | `_knock`, the frames in the air | the last three are the landing |
| `knockdown` | 1 | `_knock`, the last frame | one lying frame where the warrior has two |
| `getup` | 12 | its own call, from the knock-back's last frame | none measured |

**In the game:** `small_fry.tres` names the folder, as `shielded.tres` names the warrior's. With two sheets in a lane the crowd's draw calls grow a little faster than with one (measured with `crowd_draw_bench.gd --mixed`: 68 at 48 bodies, 679 at 500, 14.5 ms a frame); grouping a lane's bodies by sheet is not built.

**His burning death** (`burn_launched`, `burn_down`) was added on 2026-12-30, in the axe man's look: `docs/design/2026-12-30-effects-wired.md`.

## The fast one (2026-12-30)

Step 3 of the first level slice. The `fast` kind (`data/enemies/fast.tres`) has half the plain one's health, nearly twice his walking speed and the same jab, and was a yellow rectangle.

**His look, Ben's:** of three directions (a light knife man; one of the stills kept from the earlier rounds; a war dog), "Light knife man". Claude's reason for recommending it: the kept stills all have the warrior's build and a padded jack, so they would be hard to tell from the plain one in a crowd, and he has to read apart by build and posture. Of six stills (`art/jobs/footsoldier_fast.json`, 60 generations; new designs steered by Jeanne's still, as before), "A, the ochre jerkin": a bare head with cropped dark hair, a sleeveless ochre jerkin over a linen shirt, dark hose, a long dagger held out at arm's length, crouched and leaning forward. The ochre is the colour of the rectangle playtesters knew as the fast one. The five others are on Ben's Mac in `art/raw/footsoldier_fast/`: a coif cap, a scarf over the mouth with a short sword, two knives, a shaved head, and a pale one without ochre.

**Where this departs from the brief:** his face shows. The brief's "faceless under a plain helmet" was kept in the prompt by a bowed head, and the still came back with his eyes visible. Ben picked it knowing that; still C (the scarf) is the faceless one.

**His sheet:** `python3 tools/art/skin.py build art/skins/footsoldier_fast.json`, 14 generations, baked to `assets/sprites/footsoldier/knife/`: seven animations and 58 frames on a 296 by 256 cell. He is a new still, not an edit of the axe man's, so he has his own feet point (118, 245; the others' is 124, 245).

| Animation | Frames | From | Faults named |
|---|---|---|---|
| `idle` | 8 | its own call | very little moves |
| `walk` | 7, at 4 ticks each | `_run_a` of three takes, a run | his dagger arm stays held out stiff while he runs. `_run_b` tangles the legs on one frame; `_walk_a` is a short-stepped walk, too slow a look for his speed |
| `jab` | 34, one per tick | `_jab_b` of three takes | in the wind-up the blade is raised point up beside his shoulder, not toward the enemy (rule 11); it reads as a tell. `_jab_a` tucks the blade point down along his body. All three reach 176 pixels in front of the feet, past the box's 150 |
| `hurt` | 8 | its own call | he straightens and his face shows fully |
| `launched` | 8 | `_knock`, the frames in the air | the dagger points up as he flies |
| `knockdown` | 2 | `_knock`, the frames lying down | none measured |
| `getup` | 12 | its own call, from the knock-back's last frame | the last four frames are nearly the stance held |

`skin.py check` measured nothing against the rules. The stab was generated with 40 pixels of `room`, since his stance already reaches 128 pixels in front of his feet; that is why his cell is wider than the canvas.

**In the game:** `fast.tres` names the folder. Nothing else changes: his numbers are as they were, and he is still drawn at 0.88 of the others' size, as the rectangle was. With three sheets in a lane the drawing cost is what it was with two (`crowd_draw_bench.gd --mixed` on an Apple M4: 68 draw calls and 3.2 ms a frame at 48 bodies, 261 and 4.6 ms at 200, 679 and 14.3 ms at 500).

**For Ben to judge:** the takes above, which are Claude's calls and switch for free in the recipe; his size, since at 0.88 he is clearly the smallest figure on the stage; the run with a stiff arm; whether his face showing matters.

**His burning death** (`burn_launched`, `burn_down`) was added on 2026-12-30, in the axe man's look: `docs/design/2026-12-30-effects-wired.md`.

## The thrower (2026-12-30)

Step 4 of the first level slice. The `thrower` kind (`data/enemies/thrower.tres`) is slow and weak, stops 520 pixels away, throws a rock and backs off when the player comes close. He was an olive rectangle and his rock a circle.

**His look, Ben's:** of three directions (a stone thrower by hand; an English longbowman; a slinger), "Stone thrower by hand". Claude's reasons for recommending it: it matches the rock he throws today, and an overhand throw animates reliably, where a bow and string are thin parts the animation model bends and a hanging sling is what rule 9 asks to avoid; and archers are a class Ben named for later. Of six stills (`art/jobs/footsoldier_thrower.json`, 60 generations), "A, the blue-grey tunic": a camp hand in a linen coif cap and a blue-grey tunic, a satchel at his hip, a stone raised beside his ear. The blue-grey is a colour none of the other three wear; the rectangle's olive was too near the warrior's green. The five others are on Ben's Mac in `art/raw/footsoldier_thrower/`.

**His sheet:** `python3 tools/art/skin.py build art/skins/footsoldier_thrower.json`, 14 generations, baked to `assets/sprites/footsoldier/stone/`: seven animations and 58 frames on a 296 by 256 cell, his feet on the others' feet point.

| Animation | Frames | From | Faults named |
|---|---|---|---|
| `idle` | 8 | its own call | very little moves |
| `walk` | 8, at 5 ticks each | `_walk_a` of two takes | the satchel swings a little; the two takes are alike |
| `rock` | 44, one per tick | `_rock_b` of three takes | he turns his back to the view as the arm goes overhead. `_rock_a` drew pale streaks beside his hand at the release (rule 17), and its arm and `_rock_c`'s reach the canvas edge |
| `hurt` | 8 | its own call | a small lean back |
| `launched` | 8 | `_knock`, the frames in the air | none measured |
| `knockdown` | 1 | `_knock`, the last frame | one lying frame |
| `getup` | 12 | its own call, from the knock-back's last frame | he picks a stone up from the ground as he rises; the last three frames are nearly the stance held |

`skin.py check` measured nothing against the rules. No frame shows a stone in the air: the stone is in his fist until the arm comes forward, and gone after.

**The throw's timing.** The move has no hit box, so until now the bake had nothing to time a throw by and would have spread its frames evenly. `tools/art/skin.py` now times a move that throws by `projectile_frame`, the tick the projectile leaves: the frame at full reach is the release, shown from tick 20 of 44. No other recipe has such an entry, so no other sheet changes.

**The rock:** two tries with the effects artist (`art/jobs/vfx_rock.json`, 14 generations), a stone turning in place on a 32 pixel canvas, 8 frames. A, the grey chipped one, is `assets/vfx/rock`; B came out looking like a potato. `rock.tres` names it, drawn at one and a half times so the stone fills the rock's box (about 37 pixels across): larger than the stone in his fist, so it can be seen coming.

**One thing changes in the fight.** The rock used to appear 50 pixels in front of his feet and 160 up, which with the sheet is beside his ear while his open hand is 158 pixels out. `projectile_offset` is now (150, -175), his hand in the release frame. The rock starts 100 pixels nearer its target, so from where he stops it lands about 11 ticks sooner (41 ticks in the air, not 52). Claude's call, one line to put back, and part of his numbers that #97 tunes with Ben at the keyboard.

**In the game:** `thrower.tres` names the folder, and the stage reads the small fry's own effect sheets with the players' when it is built. Every kind is drawn from a sheet now, so a lane's draw calls fall (`crowd_draw_bench.gd --mixed` on an Apple M4: 53 and 3.4 ms a frame at 48 bodies, 219 and 4.2 ms at 200, 531 and 11.8 ms at 500; with the thrower a plain figure they were 68, 261 and 679, and 14.3 ms at 500).

**For Ben to judge:** the takes above; the rock's size; the rock leaving from his hand and landing sooner; his face, which shows under the coif.

**His burning death** (`burn_launched`, `burn_down`) was added on 2026-12-30, in the axe man's look: `docs/design/2026-12-30-effects-wired.md`. **Not done:** his numbers (#97): how far he keeps away and how he backs off.

## The axe man without his shield, and gear as versions (2026-12-30, proposed)

Step 6 of the first level slice, issue #63. Until now a shielded man whose shield had broken was still drawn holding it. Ben on 2026-12-30, asked what he should look like: "Can we have a similar system for enemies as we do for main characters? where weapons can be generated separately from the character? I'd rather solve this permanently so we can do some variants at a lower cost." Then, on the answer below, "Build it".

**The answer.** Jeanne's weapons are not generated apart from her: each is a version, an edit of her still and her animations generated again from it; only a weapon's streak is its own layer. The enemies' recipes are the same tool, so a man with other gear is a second version of his recipe. A weapon drawn as its own layer at run time is not built for anyone and is not proposed: a flat sprite pinned to a hand cannot pass behind the body, and a shield turning edge-on cannot be drawn that way.

**What was missing, now in `tools/art/skin.py`:**

- A motion, a pose or the stance can be a table of texts by version, so the man without a shield is described in his own words where the first text names the shield.
- A version's `without` names the animations it does not have. It is baked without them, and only the takes its own animations use are generated for it, not every take the first version tried.
- The frames an animation uses (`use`) can be a table by version: another still's take of the same motion has its moments on other frames.

**In the game:** a kind names a second sheet, `CrowdKind.skin_broken`, drawn for a body of the kind once its shield is gone. Where the second sheet lacks the animation asked for, the first is drawn. It is loaded with the first, so the first shield to break loads nothing. Only drawing: the fight is the same.

**`axe_bare`**, in `assets/sprites/footsoldier/axe_bare/`: 76 frames, 10 animations, the axe man's cell and feet, so the swap moves nothing. From the still made on 2026-12-20 as a candidate for the plain kind (`edit_axe_bare_arm`: the axe man with the shield removed and his left fist raised). 35 generations: 24 for his eight animations and 11 for three rerolls.

- He has no `block` and no `burn_stand`.
- **His `shield_bash` is a two-handed overhead chop. Claude's call, to change.** The game still plays that move one swing in three once the shield is gone, with its red mark and its guard break, and a bash with no shield would be nothing to look at. The other way is a rule: no second move without the shield. That changes the fight, so it is Ben's and the team's.
- Rerolled: the chop and the overhead chop each came back with a motion arc drawn into a frame and landed at knee height; the burning death showed him in his unburnt colours for two frames before the ash. The second chop lands at chest height with no arc. The second overhead chop still has a slash crescent on one wind-up frame, so his animation starts after it, on the axe already raised.

**Faults for Ben to judge in play:**

- The shield is there one frame and gone the next. Nothing is drawn of it breaking: no pieces, no effect.
- The overhead chop starts with the axe already above his head, without the frames that raise it.
- His walk has frames with one dark leg, as the other footsoldiers' walks have.

**What a variant costs from here:** a still (an edit, 10 generations) and its animations (about 25, more with rerolls), and a look at every take. A falchion man, a maul man or a man with a different shield is a version of a recipe and a kind's data file.

**Measured:** the crowd's drawing bench is unchanged (the four kinds mixed, Apple M4: 219 draw calls and 4.16 ms a frame at 200 bodies, 531 and 12.22 ms at 500). The bench breaks no shields, so a lane of whole and broken shields mixed is not measured; it is two textures for one kind where the four kinds are already four.
