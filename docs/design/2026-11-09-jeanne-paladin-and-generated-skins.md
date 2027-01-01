# Jeanne the paladin, and skins built from the game's data

**Date:** 2026-11-09. **Issue:** #104. **Written by:** Ben's Claude, from a brainstorm with Ben on 2026-11-09. **Status: proposed.** Ben set the direction and the character's brief; what touches the team's agreements (the sprite size and resolution, the art direction, who the characters are in #33) goes to the weekly meeting before it counts as decided.

## Intent

The project sat untouched from 2026-10-26 to 2026-11-09. Ben's direction on his return: dghf is now his main project and gets most of every tool's credits; October ended with about 3,600 of 5,000 PixelLab generations unused; the goal is **a working vertical slice of combat with dynamically generated art**. "Dynamically generated" means the art is built from the game's own data by the pipeline (Ben, 2026-11-09), not generated while the game runs: the move list and the enemy kinds say which animations exist, one command generates them and bakes the skin, and a new or retimed move regenerates only its own animation.

This moves on from "gameplay feel before visuals" (Ben, 2026-10-13). The feel pass is not finished (#96, #97 are open), but the art no longer waits for it.

## Jeanne

The knight of the melee becomes Jeanne d'Arc. The final release has two versions of her: **a paladin of fire and light**, and **a witch of dark fire and darkness**. The slice does only the paladin. Ben's brief for her, in his words:

> The paladin version should be a somewhat historically accurate version of Jeanne, done in subtle anime style (similar to guilty gear or last blade aesthetic).
>
> * Her head is uncovered and her face visible
> * Her plate armor is French, slightly more epic/stylish than historically accurate but not over the top
> * A fleur-de-lys emblem would be nice
> * Let's try with a one handed spear and shield as her weapon
>
> For the rest, we can play around with haircut, hair color, eye color, facial features, etc.

The prompts describe that aesthetic in words (a 1990s 2D fighting game sprite: expressive face, slender realistic proportions, clean cel shading) and name no game, since nothing in this repository comes from another game.

**What this changes, for Ben or the meeting:**

- The art direction in `docs/art.md` was Ben's realistic knight (`art/refs/user/knight_idle_frame.png`). A subtle anime style replaces it once a concept is picked: the pick becomes the approved reference for every character after her.
- A one-handed spear and shield replace the two-handed sword. Her moves are data and keep their timing, but their animations are thrusts and shield blows, and the tank's guard has a shield to show. The "sword of flame" spell may want another shape (a spear of flame); Ben's call when he sees it.

## The concept round (2026-11-09)

Eighteen candidates across eight looks (`art/jobs/jeanne_concepts.json`, 188 generations), varying hair, eyes, face and tabard, all at the 256 canvas. Three methods side by side:

- **Stills with the Pro image model** (`generate-image-v2`, 10 generations each, one 256 image): the brief held on all ten. A side stance facing right, the spear levelled, the shield forward with its fleur-de-lys, the face visible, realistic proportions with an anime face. Two of them took Ben's knight as the style image (its outline, detail and shading, not its colours): more mail and grit, less anime.
- **Characters with v3 from scratch** (9 generations, eight rotations): bigger heads and a stronger anime look, but three of six came out holding a sword with the spear on the back, and the east views are stiff.
- **Characters with Pro Flash** (17 generations): the weapons are right and the proportions realistic, but the figure is small on the canvas (about 170 pixels tall) and stands with the spear upright.

**What it means for the pipeline:** the stills are already the in-game sprite: the side view, the stance, the size. A side-scroller needs one facing, so the approved still can be animated directly as the first frame (`animate-pixminimax`, up to 40 frames at 256) with no eight-direction character in between. The recipe below names a still rather than a character id; the three-animation proof decides whether that holds.

Ben's ranking of the first round (2026-11-13) is on issue #104. In short: the faces and the armour work with every method; his top three were the black-haired still (b), the Pro Flash blonde braid (d) and the v3 ash pixie (f); the spear was the weak point nearly everywhere (bland, or a sword with a long handle); the long blue tabard "looks weird" on the stills; the knight's rendering as a style image ranked last; the ribbon is out; platinum needed more material.

## The second round, and two questions answered (2026-11-13)

`art/jobs/jeanne_round2.json`, 21 calls, 156 generations. The liked looks again as stills with an ornate winged spear and a short or no surcoat, platinum twice and as characters; and probes for the two questions Ben raised.

### Does a feature need a particular model?

Ben: "some of the new features (attacks, vfx, etc.) may require us to use a specific model." Measured, with the same motions from his top still and from a v3 character:

| | From a lone still (`animate-pixminimax`) | From a v3 character (`animate-character`, pixminimax) |
|---|---|---|
| Idle, 8 frames | 1 generation; the feet on the same pixels in every frame | not run |
| Walk, 8 frames | 1 generation; walks in place out of the stance and back | 1 generation; upright, the spear dragging through the legs |
| Spear thrust, 12 frames | 2 generations; draws back, steps, stabs with a small arc, returns to the stance; the bottom row and the foot span do not move by a pixel | 2 generations; starts facing the camera, turns, a stiff thrust, the spear changes shape |

So attacks need no character: a still is enough, and it animated better. What each kind of asset unlocks, from the API's own reference:

- **Any image up to 256 by 256:** custom animations (`animate-pixminimax`, 4 to 40 frames, with an optional end pose; `animate-with-text-v3`, at most 8 frames at 256), frame edits (`edit-images-v2`, `edit-animation-v2`, `transfer-outfit-v2`), a skeleton estimate (0.1 generation), and effects built around it (`/vfx` takes any PNG or GIF up to 512 and 32 frames).
- **Only a PixelLab character** (v3, Pro Flash or Pro, all built from a front-facing image): the template library by id and the skeleton modes (1 generation a direction), the website's template actions, and character states (one edit across every direction). Pro characters stop at 168 pixels; v3 and Pro Flash reach 256.
- **The ceiling everywhere is the 256 canvas** for anything animated. The 1080p direction's 230-pixel characters fit; nothing bigger can be animated.

The slice therefore animates from the approved still. A character can be made later from a front view of the same design if a template motion is wanted; nothing is lost by starting from the still. And the fixed canvas held: the still's 256 canvas is every frame's canvas, so the bake needs no realignment for moves that stay on the ground (the risk named below is smaller than feared; air moves are still to prove).

### Can the weapon in hand change?

Ben: "any chance that we can have an equipment system that allows us to change the visual for the weapon in hand?" Yes, by building it into the recipe rather than into the renderer:

1. **The weapon is swapped on the still** with `edit-images-v2` (10 generations): three spears and an arming sword were swapped onto still b with the knight, the pose, the armour and the shield unchanged.
2. **Each loadout's animations are generated from its own still.** A thrust from the winged-spear frame and a slash from the sword frame (2 generations each) kept the weapon through all twelve frames, with the feet as steady as the original.
3. **The game picks the skin by loadout:** `assets/sprites/jeanne/<loadout>/`, one sheet each, the same animation names. About 10 generations for the swap plus one or two per animation, so roughly 40 a weapon.

What this is not: a weapon drawn as its own layer at run time. That would give any number of weapons without generating, from hand positions (`estimate-skeleton` gives keypoints for 0.1 generation a frame), but the weapon would be a rotated sprite and could not pass behind the body or the shield. Kept as an option if the game ever wants dozens of weapons. **Open, for Ben and the team:** whether equipment is only a look or also changes moves and numbers; a weapon of another kind (a sword for a spear) wants its own motion prompts, which the recipe allows per loadout.

One fault to name in the second round: the v3 character for the platinum look ignored the prompt (a blonde bun, a blue dress under the armour) and reads like an existing anime knight. It is not a candidate.

## Ben's review of round two, the rules, and the first full sheets (2026-11-27)

Ben's feedback on round two is quoted on issue #104, and he asked for it to be kept as rules for future generations: **`docs/art-rules.md`** (sixteen rules for characters, generated weapons and animations, each with the review it came from). He also asked for a fresh read of PixelLab (the additions are listed in `docs/art.md`: sound effects, music, custom skeletons that can carry a weapon; the unused generations rolled over, 9,656 for the period), for more spending, and then for **a full character sheet for several versions of Jeanne**.

**The versions** (Claude's choice from the ranking, for Ben to cut or extend): all five are edits of his top still, so the armour, the stance and the feet are identical and only the head or the weapon differs.

| Version | Head | Weapon | From |
|---|---|---|---|
| `black_lys` | short black hair, grey eyes (his top-ranked look) | the fleur-de-lys spear ("looks good") | round two's edit |
| `black_radiant` | the same | the radiant spear, its tassel removed ("too hard to animate") | a new edit |
| `black_sword` | the same | the arming sword ("looks good") | round two's edit |
| `platinum_lys` | long loose platinum hair, golden eyes ("good character look") | the fleur-de-lys spear | a new edit of the head |
| `auburn_lys` | auburn ponytail, green eyes, freckles ("very good" in round one) | the fleur-de-lys spear | a new edit of the head |

The blonde braid is left out: a blonde-braided Jeanne in plate sits close to an existing anime character, and rule 2 says to steer away.

**The pipeline as built:** `tools/art/skin.py` with the recipe `art/skins/jeanne.json`. `plan` reads the move files and reports an animation the game asks for and the recipe lacks; `build` generates what is missing or changed and bakes; `review` writes a page of every animation at game speed with the feet line. What proving it on `black_lys` settled:

- **Seventeen animations cost 19 generations** a version (8 frames 1, 12 or 16 frames 2).
- **An end frame closes the loop:** `end: "still"` makes a move return to the stance and the idle loop exactly.
- **`room`:** a levelled spear spans the 256 canvas, which is why the thrusts were "too short". The still is shifted 48 pixels back on the canvas before the call and the frames shifted forward again on a 304-pixel cell; the heavy thrust then reached the cell's far edge.
- **Chained starts:** the get-up starts from the knockdown's last frame, the air attacks from the jump's apex frame; the knock-back is one 16-frame generation that `launched` and `knockdown` both take frames from.
- **Air frames** keep the body in place and let the legs tuck (the top of the figure held where the still's is), as `docs/skins.md` asks.
- **An edit can move the figure:** the sword still came back 46 pixels to the left and the auburn one 5 pixels lower; `shift` in the recipe puts the feet back, measured, so every version shares one feet point.
- **First-pass faults, fixed by rewording the motion:** "fast dash" smeared a frame and reversed the spear; "struck hard" and "a heavy blow" painted a red streak and a white crescent into the frames. Motions now describe the body only, which is rule 12 and the effects rule of `docs/skins.md`.

**Trying a skin in the game:** `scripts/run.sh -- --skin=<folder>` loads the player's skin from that folder instead of the local one (`PocStage.skin_folder`, tested in `tests/poc_player_test.gd`). The baked sheets stay out of the repository (`art/work/skins/jeanne/<version>/`, git-ignored) until Ben approves a version; then that version moves to `assets/sprites/jeanne/`.

**The five sheets, built on 2026-12-19** (the build of 2026-11-27 was cut short by a shutdown and resumed from the ledger; one job left uncollected for three weeks had expired on the server and was generated again). Seventeen animations a version, about 130 frames on a 304 by 256 cell, baked to `art/work/skins/jeanne/<version>/` and loaded through `FighterSkin` with every animation the game asks for. About 160 generations in all, rerolls included.

What four passes of checking taught, now in the recipe's notes and in `skin.py check`:

- **Words that describe force or magic get drawn.** "Fast", "snaps" and "dash" smear a frame; "struck", "a heavy blow" and "in pain" paint a red streak, a crescent or blood; "casts a spell" and "glowing" add sparkles and trails. Motions describe the body ("she is pushed back", "pushes the spear straight forward") and ask for crisp frames.
- **`check` measures the gross faults**: colours the still does not have (1.5% of a frame or more), a frame 1.2 times the still's area, feet off the feet line. It caught the red streaks, the blood and the crescents. It does not see a fault in the figure's own colours (gold sparkles, a grey smear, a reversed spear), which still need eyes.
- **A knock-back leaves the ground on a different frame in every take**, so `launched` and `knockdown` pick their frames by what they show (`"use": "air"` and `"down"`).
- **`rerolls`** gives one animation of one version another seed; nothing else is regenerated.

**Faults left for Ben to judge or for another reroll:** the swings draw slash arcs on the sword's attacks and on the air attacks (a fighting-game smear, or an effect that `docs/skins.md` wants as its own sprite: his call); the sword's light has one full-width blur frame; `black_radiant`'s air heavy shows a red cloth at the hip that the still does not have, twice in two takes; `auburn_lys`'s second light has a dark streak on the shaft in one frame; the dodge on `platinum_lys` barely moves. The frames have not been watched in the running game yet.

Ben's pick among the versions: pending.

## Ben's first play, and a streak laid over the thrust (2026-12-19, proposed)

Ben played `auburn_lys` in the melee through the debug skin select screen (`scenes/tools/skin_select/`). His three notes and the measurements are on issue #104. The one acted on so far is reach.

- **What was measured.** Every ground attack is drawn to 180 px in front of the feet, the edge of the cell. The idle spear tip is already at 126 px, so a thrust gains 54 px. The hit boxes of `light`, `light_2` and `heavy` reach 265 px. The attack frames touch both edges of the 256 px canvas PixelLab animates on, so a longer thrust can't be generated in one piece.
- **What was tried.** A version with a `base` reuses another version's generations and costs nothing. Its `overlays` lay a `/vfx` effect over an animation's extended frames, anchored on the weapon's tip, on a cell that grows in front. `auburn_lys_streak_fire` puts a flame lance on the lights and a thick lance of light on the heavy; `auburn_lys_streak_steel` puts a plain steel streak on all three. The four candidate streaks are in `art/jobs/skin_fx.json` (24 generations estimated, 30 charged).
- **Ben's second play (2026-12-20):** "Steel streak isn't bad, but the main issue visually is that button mashing resets the animation and pretty much prevents it from disappearing." The streak played across every extended frame, 12 of the light's 27 ticks, and a baked effect is held as long as the body frame it sits on. It is now a flash: `frames` names two effect frames for the lights and three for the heavy, so it shows for 6 of 27 ticks, and `skip` starts the heavy's on its hit frame. A mashed light in a recorded run shows the streak on two samples in nine.
- **Ben's third play (2026-12-20):** "The streak is better, but the impact animation on the boss is not aligned with the spear or streak". Three causes, each fixed:
  - **Height.** `Combat` drew the impact at the middle of where the hit box and the target overlap. The lights' box runs from the feet to 210 px, so that is 105 px up, and the spear is at 140. A hit box can now name its weapon's point (`HitBox.impact`, proposed); the impact is drawn there, kept on the half of the target the attacker faces. The five thrust moves in `data/moves/poc/` name theirs. A box that names none keeps the old middle.
  - **Timing.** The game spreads an attack's frames evenly over its move, so on the tick the light landed the spear was drawn part way out, and on the second light it was drawn pulled back. An animation whose recipe entry says `hit: "reach"` is now baked with one frame per tick of its move, so the first frame at full reach is on screen on the hit's first tick. This applies to every version, at no cost.
  - **A drawn-in fault.** That first full-reach frame of `auburn_lys light_2` had black speed lines along the shaft, a fault named on 2026-12-19 and now frozen on screen at every hit. Rerolled by seed (2 generations, the second take kept).
- **Ben's fourth play (2026-12-20):** "Impact looks better, and streak is also good, except hitting the boss stops the streak and I'm not sure that's the right design since in melee we want the spear to pierce enemies and the streak to hit multiple enemies at once". The rules already pierce: a thrust hits every enemy in its box, with an impact each. The picture stopped because the streak was part of her sprite: enemies of her lane are drawn over her, and a landed hit cancels into the next attack before the streak has played. Ben chose to make the streak an effect of its own, lifting the hold on effects wiring for this one effect.
  - **In the game (proposed).** `Effects` (`systems/combat/effects.gd`) is a pooled system like the hit sparks: an `EffectSheet` plays once where it was started, and the stage draws it over every fighter. A skin names its effects: `skin.json` has an `effects` table of sheets beside `sheet.png`, and an animation may carry `effect: {name, from, at}`. `FighterView` starts it once a swing, when the animation reaches frame `from`, at `at` from the feet. Nothing in the move files changes, so a skin with another weapon carries other effects or none.
  - **In the pipeline.** A version's `effects` replace the `overlays` of the first try, which are gone from `tools/art/skin.py`. The bake copies the chosen frames of a `/vfx` strip into the skin's folder and writes `from` (the first frame at full reach, on its hit tick) and `at` (the measured tip, `overlap` pixels back). The cell is 304 px wide again.
  - **Seen in a recorded melee:** the streak crosses four enemies with an impact on each, and it still plays after the light is cancelled into the second. The steel streak is white and enemies flash white when hit, so it is hard to see inside a crowd; that is a look for Ben to judge.
  - `specks` in the recipe drops stray pixels a generation left beside the figure (16 pixels in one frame of `auburn_lys light_2`).
- **Ben's pick (2026-12-20):** "Streak is good now. Keep steel by default but save fire for later. Eventually we want to be able to equip weapons, and for Jeanne weapons can be plain (steel), fire, or light." So the recipe has `effect_sets`: `steel`, which every spear version names and bakes with, and `fire`, kept and still playable as `auburn_lys_streak_fire`. The sword version has no streak: its attacks are cuts. There is no `light` set yet; the unused thin gold candidate (`thrust_light_a`) is a place to start. The select screen's preview and the review page do not show effects yet.
- **Towards equipping weapons (Ben's direction, for the team; nothing built).** A weapon would be two things the pipeline already keeps apart: the still that shows it in her hand, which decides the sheet, and its kind (steel, fire or light), which decides the effect set. Whether a kind also changes what a hit does is open, as is where the player equips. Still open from the same play: a left-facing set so she keeps her spear hand when she turns, and what guard does from a crouch.

## The running attacks and three casting poses (2026-12-30, proposed)

Step 5 of the first level slice (`docs/plans/2026-12-30-first-level-slice.md`). Both running attacks played the standing ones, and all seven spells played the fireball's pose: the spear raised, then pointed forward.

**The poses are Ben's**, picked on 2026-12-30 from two or three described for each:

| Move | His pick | The others offered |
|---|---|---|
| The blast (the sun around her) | "Arms thrown wide" | the shield raised to the sky (Claude's recommendation); the spear planted upright, which breaks rule 11 |
| The missiles (the light darts) | "Spear pointed up and forward" | a javelin pose; keeping the fireball's |
| The super (three swords of flame) | "Its own long wind-up" | keeping the fireball's |
| The running heavy | "Rising thrust" | a long level lunge; a shield ram |

The running light is a level thrust at a full stride, Claude's call. The two fireballs keep the fireball's pose: it points where the sword of flame goes.

**A skin's own animation for a move.** A move names its animation, and several moves share one: the running light names `light`. Changing the move files would have left every other skin (the four other Jeannes, a skin beside a built game) showing the plain figure for those moves. So the view asks the skin first for an animation named like the move itself (`dash_light`, `blast_heavy`) and shows the one the move names when there is none (`FighterView.move_animation`). No move file changed; a skin changes only what is drawn, as before. `tools/art/skin.py` times such an animation against its own move.

**The takes** (`art/skins/jeanne.json`, 14 takes, 42 generations; the tool's estimate was 26). Each of the seven is cut from one take:

| Animation | Take | Timed so that | Faults named |
|---|---|---|---|
| `dash_light` | `_dash_light_a` of two | the spear is out on tick 4, when the hit box is | a few stray pixels by the point were cleaned off. In `_dash_light_b` the blade leaves the canvas |
| `dash_heavy` | `_dash_heavy_c` of three | the spear is up on tick 8 | she turns her back to the view as it rises; it has no streak, so the drawn point is about 100 pixels short of the hit box. Flecks of orange drawn by the point were cleaned off. In the first two takes she drops to one knee and the spear goes up at 60 degrees |
| `blast_heavy` | `_blast_d` of five | her arms are open on tick 12, as the sun appears | the shield shows its dark inside. In `_blast_a` the spear points at the ground behind her; in `_blast_b` her arms stay in; in `_blast_c` the spear changes hands. `_blast_e` is close, with the shield edge on |
| `blast_light` | the same take, from the open pose | she is open from the first tick, since its sun is out at once | she does not wind up at all |
| `missiles_light`, `missiles_heavy` | `_missiles_a` of two | the spear is up on the tick the darts leave (12, and 18) | she stands in her stance for the first 6 to 9 ticks. In `_missiles_b` the shaft crosses her face |
| `super_fireball` | `_super_a` of two | the lunge is out on tick 28, as the swords leave | the lunge itself looks like her other thrusts; the wind-up is what is its own |

For the takes whose moment is not their furthest reach forward (a spear raised, arms opened), the recipe names the frame that goes on the tick (`hit_frame`).

**In the game the sun covers her.** The blast's sun is drawn over Jeanne, so most of the open pose is hidden while it shows: the shield and her legs are what is seen. That is true of any pose under that effect, and it is for Ben to judge whether the pose earns its place, or the sun should sit higher or behind her.

**Changed on 2027-01-01: the blast's cast touches the ground (#104).** With the blast redrawn as one wash of fire over the ground (issue #227), Ben asked: "Let's also have a casting animation where Jeanne touches the ground, or throws her hand/spear toward the ground, or something like that." Three takes of 12 frames were generated (`_blast_f`: the spear's butt set on the ground as she crouches; `_blast_g`: on one knee, head bowed, her left hand flat on the ground; `_blast_h`: the spear turned point-down and pushed into the ground as she kneels; 9 generations), and he picked `_blast_h` from their frames ("H, point into ground"). `blast_heavy` plays all of it with the frame where the point reaches the ground on tick 12, as the fire leaves; `blast_light` starts from that frame, since its fire is out at once. The arms-wide take (`_blast_d`) stays in the recipe, unused. The pose reverses the spear, which rule 11 of `docs/art-rules.md` forbids: the rule now names this cast as its one exception, on his pick. In the `_blast_f` take the blade leaves the top of the canvas for two frames. **Seen in a real window**: both blasts from the middle lane, tick by tick. The fire was first drawn over her and hid the kneel; on seeing that, Ben asked for it under the fighters ("Fire under fighters"), which issue #227 builds, so she kneels in the middle of it with the spear standing in the ground. Ben has not played it.

**The sheet.** With seven more animations, at its old width of eight cells, the sheet would have been 2,432 by 6,400 pixels. It was already 4,608 tall, past the 4,096 a side that older graphics hardware is safe up to, which nobody had measured for Jeanne. The bake now stores a cell once however many animations show it (the blast's two share one take, and so do the missiles'), a recipe sets its sheet's width in cells (`columns`, 13 for Jeanne), and the bake says so when a side passes 4,096. Jeanne's sheet is 3,952 by 4,096: 198 cells of the 208 that fit. The eighteen animations she had are the same frames, pixel for pixel, checked against the sheet from before. **Ten cells are left**: the next animations (a left-facing set, more characters' worth of moves) need a second sheet or a smaller cell, which is not built.

**Not done:** casting poses for the other versions of Jeanne (they show the fireball's pose, as before); a streak for the rising thrust; Ben's play.

## Goals, non-goals, anti-goals

- **Goal:** Jeanne playable in the melee with a generated skin, every animation the game asks for, feet steady on the ground. Then the small fry, the effects of #63 wired in, and the rest of the slice in that order.
- **Goal:** the skin is rebuilt by one command from files in the repository, so anyone on the team can regenerate or extend it and every call is in the ledger.
- **Non-goal for the slice:** the witch version, the other two characters, final art. These are placeholders in the right look and size.
- **Anti-goal:** a set generated in bulk that nobody looked at. The team judges the look (`docs/art.md`): Ben approves the still before any animation, and three animations before the rest.
- **Anti-goal:** letting the period's generations expire again. `python3 tools/art/budget.py` shows the pace; this project's share is 0.8 since 2026-11-09.

## The pipeline: a skin from a recipe

**A recipe per character**, `art/skins/<name>.json`, committed:

- who they are: the subject sentence and the style sentence used in every prompt;
- the approved still that every animation starts from (a file under `art/refs/`, approved in `refs.json`), facing the way the game mirrors from; or a PixelLab character id and its in-game direction, if the proof shows a character animates better;
- the canvas (`cell`) and the feet point;
- one entry per animation: its name as the game asks for it, the motion in words, whether it loops, the frame count, and optionally the start or end pose.
- the loadouts: for each weapon look, the edit that makes its still from the base still, and any motion prompts that differ for it.

**One command**, `python3 tools/art/skin.py build <name>` (and `plan`, which spends nothing):

1. Reads the recipe, and the move files of the character's folder (`data/moves/<folder>/*.tres`) for each move's `animation` and `total_frames`. A move whose animation the recipe lacks is reported; an attack's frame count comes from its length (a multiple of 4, about one frame per two or three ticks) unless the recipe sets it.
2. Generates what is missing or changed (a hash of the prompt, the frames and the still) with `animate-pixminimax` from the still, optionally toward an end pose: up to 40 frames at 256; the 12-frame slash of October's probe cost 2 generations. Template walks and hit reactions where a template exists (1 generation). Everything through `gen.py`, so the ledger and the allowance apply.
3. Bakes: every frame onto the recipe's fixed cell with the feet point on one pixel (`docs/skins.md`), the sheet as a grid, `skin.json` in the format `FighterSkin` already loads. Into `assets/sprites/<name>/`.
4. Writes a review page (the frames, a GIF per animation at game speed, the feet line drawn) for the person to approve or reroll an animation by name.

**The game** loads a character's skin from `assets/sprites/<name>/` (today it looks only in the private `local/skins/player/`, which stays as an override for trying art). **Since 2026-12-20** this is built for Ben's pick: "Jeanne auburn steel streak ... I consider her the default skin", then "Yes, make her default". The recipe's `auburn_lys` version has its own `out` and bakes into `assets/sprites/jeanne/auburn_lys/`, and the stage, the move preview tool and a built game show it when nothing else is picked (`PocStage.DEFAULT_SKIN`). One difference from the line above, Claude's call for Ben to correct: the local folder is not an override any more, since it would hide the default on the one machine that has it; it is picked on the select screen or with `--skin=local/skins/player`, and a built game still takes a `skins/player` folder beside its executable first. Nothing else in `FighterView` changes.

**The risk, proved first.** PixelLab gives an animation its own canvas when the motion needs room, and the game needs the feet on one pixel of a fixed cell. The bake has to realign frames (the planted foot for ground moves, the body's centre in the air, as `docs/skins.md` describes for art without anchors). So the pipeline is proved on idle, walk and one attack, played in the game with F1 showing the feet point, before the other animations are generated.

## The slice, in order

1. **Jeanne** (#104): concepts, a pick, the character, three animations proved, then the rest (17 in all: idle, walk, crouch, jump, land, block, dodge, hurt, launched, knockdown, getup, light, light_2, heavy, air_light, air_heavy, and the cast the spells share).
2. **The small fry.** Four kinds (`data/enemies/`): plain, fast, shielded, thrower. They are rectangles drawn in `scenes/enemies/crowd_body.gd` today, so this needs code: one shared sheet per kind, drawn from the pooled bodies without a node or a texture per enemy, and the frame rate checked with a large crowd (`CLAUDE.md`, Crowds). About six animations each (idle, walk, the attack, hurt, launched and down, getup); recolours and character states for variety.
3. **The effects** of #63 (pull request #103) wired in, and the burning death generated around the small fry's own sprite.
4. **The Captain, the camp's floor and backdrop, the barrel and the potion.**

Each step is its own issue and pull request. The cost is small beside the allowance: a character is about 9 generations and a custom animation 2 to 6, so a full character with rerolls is 50 to 100.

## Claude's calls, to check

- **The 256 canvas for the 1080p screen**, matching the knight's size (about 230 pixels tall). The sprite size and the resolution are proposed and for the meeting; the slice commits art to that direction.
- **PixelLab's low top-down view, east rotation** as the in-game sprite: October's probe found it gives the three-quarter look, where the strict side view is a flat profile.
- **One recipe file per character** rather than prompts in the move files: the moves stay pure gameplay data, and two characters can share a move with different art.
- **The cast animation shared by every spell**, as today (`fireball`), until a spell wants its own. Since 2026-12-30 the blast, the missiles and the super have theirs (the section below); the two fireballs keep it.

## What is left to the builder

The recipe's exact fields, the `.tres` reading, the frame-count rule, the realignment method and the review page's layout: settled while proving the three animations, and written back here.

## The heavy and the air light are cuts, with a trail drawn in (2026-12-31, night; Ben's picks, proposed)

Ben, after playing the bigger thrusts tried that day: "Heavy doesn't look that good. Would look better with a wider spear strike and a slashing effect, not with Jeanne taking a weird pose. Think guilty gear style of bladed attack"; "Air attacks are better but could also use more flourish and slashing". From 22 takes and 14 separate slash trails (135 generations, `art/work/slash_2026-12-31/review.html` on his Mac) he said: "H10 H7 and H6 look about right for heavy. AL4 is best for aerial currently, AL3 second but weird hair clipping".

In the game, for him to play:

- **Heavy: S-H10** (`_slash_heavy_j`), a rising cut from a planted stance, the blade from her shins to over her head, with a white-gold crescent drawn by the animation model. All 13 frames, the hit on frame 6. S-H7 is the same cut from an earlier wording; S-H6 is the two-handed one, without a trail.
- **Air light: S-AL4** (`_slash_air_light_d`), a diagonal downward cut with a drawn crescent.
- **The thrust's steel streak no longer plays on the heavy** (`effect_sets`): it is a thrust's effect.
- **The air heavy is unchanged** (the overhead thrust tried that day): he has not picked one. S-AH4 is the take that matches.

What came with a trail drawn into her frames, as the review page said (the next section takes them out again):

- **It stops where her canvas stops**, about 180 pixels in front of her feet. The heavy's hit box reaches 265, so the last 85 pixels hit with nothing drawn there. A separate trail sheet over the attack (T1 on the page) would cover it; that needs `skin.py`'s effects to take a place, a start tick and an anchor by hand. Or the box comes in, which changes her reach.
- **It is part of her sprite**: it flashes with her when she is hit and goes when the move is cancelled.
- **`skin.py check` reports it** (five faults: colours the still lacks and oversized frames, on heavy frames 6 and 7 and air light frame 2). Here they are the trail he picked.

The running heavy keeps its own animation. The sheet is still 3,952 by 4,096, 202 cells of 208.

## The trails are built on the blade (2026-12-31, late night; proposed)

Ben, on seeing the two cuts above in the game: "let's align the slashes for all animations with the actual spear blades if possible", and of the air heavies: "They look very similar but AH6 also clips the hair (not sure if this is an artifact of the review page of the actual frames".

What the frames showed:

- **The clipping is in the frames.** Every air take starts from a jump frame whose head is on row 1 of the 256 pixel canvas, so a spear or a ponytail lifted above her head is cut off at the top: S-AH6's hair, S-AL3's, and the crescents of S-AL4, S-AH4 and S-AH6 at the top and the right edge.
- **A crescent the model draws ends on the blade but does not start where the blade did.** The heavy's ran from behind her back foot, under the ground line, where the spear never was.

So the crescents the model drew are taken out of her frames, and each cut's trail is built from the blade itself:

- **`retouch`** on a take: `copy` shows a clean frame of the same held pose in place of one with a crescent across it, and `erase` takes a leftover line out along a stroke. The heavy's landing pose is its frame 9 with the line removed, shown from frame 6; the air cuts' is their frame 6, shown from frame 3. The in-between frame the model drew with a crescent is gone: she goes from the wind-up to the landed cut in one tick, with the trail across the gap.
- **`trail`** on a take: the blade, base and tip, marked by hand on the frame the cut starts from and the frame it lands on, the point the spear turns about, and the way it turns. `blade_trail` draws five frames from those marks: the outer edge is the tip's path, the inner edge the base's. It starts where the blade started and ends on the blade, by construction. Nothing is generated.
- **It is an effect of its own** (`docs/skins.md`: effects are not part of the character), played over the enemies and past the canvas, and it says `follow`: it goes with her while the swing lasts, so it stays on the blade as she rises and falls, and stays where it was once the swing is over (`Effects.spawn`'s `follow`, `let_go`).
- **The air heavy is S-AH4** (`_slash_air_heavy_d`), the one without the hair fault. Its arc goes some 50 pixels over the top of her cell, which only a trail of its own can draw.

What this answers from the section above: the trail no longer stops at her canvas, no longer flashes with her, and `skin.py check` measures no fault on the three attacks. What it does not: a trail is as long as the blade's real path, and the boxes were drawn for other poses. For Ben, as move values: the heavy's blade reaches 174 pixels in front of her feet and its box 265; the air heavy's trail reaches about 223 and its box 160; the air light's about 195 and its box 190.

The thrusts were already placed by measurement: the streak's left end goes on the weapon's tip (`overlap` pixels back). The running heavy has no effect of its own yet.

After a review (the same night): `retouch` and `trail` are keyed by the version whose generation they were read from, since another version's take of the same motion is another drawing; and an air take whose blade ends under her soles says `below_feet`, or the bake, which keeps her soles off the feet line by the frame's lowest pixel, pushed her whole body up 12 pixels for the length of the air light's cut. Her head now moves 3 pixels there, the blade stopping at the cell's lower edge.

To mark a new cut: enlarge the two frames on a grid, read the blade's base (the crossguard) and tip, take the pivot where the two spear lines cross (or between the hands when they are opposite), and look at the bake.

Tested in `tests/poc_player_test.gd`: a trail goes with her, is where she is the moment she moves, stays put once the swing is over or is cancelled into another move, keeps its body when another effect ends, stays where it last was if its body is gone, and her three cuts carry one. The sheet is 192 cells, 3,952 by 3,840.

