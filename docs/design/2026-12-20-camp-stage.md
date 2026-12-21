# The camp: the first stage's art

**Date:** 2026-12-20. **Issue:** #5. **Written by:** Ben's Claude, from a brainstorm with Ben on 2026-12-20 and a probe of PixelLab the same day. **Status: proposed.** Ben set what the camp is, picked from the probe and from the candidates, and confirmed the assembled stage the same day ("Yes, install it"): the pieces are in `assets/tiles/camp/` and `assets/backgrounds/camp/`, not wired. The art is a placeholder for the first demo, for T and E to react to. The place and date are story, which is the team's to write: they go to the weekly meeting before they count as decided. The 1080p direction this is drawn for is already on the meeting's list through `docs/design/2026-11-09-jeanne-paladin-and-generated-skins.md`.

## Intent

Step 3 of the combat slice: after Jeanne and the footsoldier, the place they fight in. "The camp" (`data/levels/melee.tres`) is three screens wide with two arenas, and today it is a brown rectangle with three lines for the lanes, in front of hills, a castle, tents and trees drawn in code. This round makes its floor and its backdrop as art, judged on a 1080p mock-up with Jeanne and the axe man standing on it.

Issue #5 was written in October for a CC0 pack and small sprites. With the 1080p direction and generated art, it is this instead.

## What the camp is (Ben, 2026-12-20)

> English siege camp, something that lines up with historical early Jeanne victory, but we can make it uchronic. Like breaking out of Domremy or something

- **An English siege camp outside Domrémy, in the summer of 1428** (Claude's suggestion from Ben's words, picked by Ben over Orléans in 1429). The hook is real: in July 1428 an Anglo-Burgundian force marched on Vaucouleurs nearby, Domrémy's villagers fled and the village was burned. In the game's version Jeanne does not flee: she fights her way out through the camp. **For the meeting:** this is story, and Ben and T may rewrite it. The art depends on it only through the far layer (what stands on the horizon).
- **Late afternoon** (Ben's pick over a cold dawn and a night of fires): a low sun from the top left, the one light direction of `docs/art.md`, warm dusty ground, a hazy sky. Claude's reasons: it is the only one of the three where the light on the sprites and the contrast with steel both work.
- **A mud road with grass behind it, and wheel ruts on the lanes** (Ben: "Road, grass and ruts"). The ruts are a separate see-through strip the game lays on each lane line, because the lane spacing is still proposed (50 pixels is Ben's pick for the meeting): ruts painted into the ground would be wrong the day it changes.
- **No fantasy in this camp** (Ben: "None", asked how much of the elves and steampunk it shows). A plain camp of 1428: pale canvas tents, carts and barrels, cooking smoke, a red-cross banner once or twice a screen. The strangeness is for later levels and enemies.
- **The village's smoke moves** (Ben asked: "will the village smoke animate?"). The village is painted without smoke; each column is its own looping effect, placed by the game.
- **The tents are a little bigger than the probe's** (Ben: "Bigger tents are too big", of the panel at twice the size, and "the tents need to be slightly bigger"; he picked 1.25 times from two previews): about 206 pixels tall beside the 230-pixel fighters, drawn at that size, not stretched.

## What must stay readable (Claude's calls, for Ben to correct)

Measured on the stage as it is (`scenes/levels/poc_stage/poc_stage.gd`, lanes at y 900, 950 and 1000, the ground from y 780 down, fighters at 0.8, 1.0 and 1.2 of their size from the back lane to the front):

- **The fighters cover y 670 to 1000.** Whatever stands on the ground right behind them is behind their heads, so it stays sparse and plain: tent walls, the odd cart or barrels in a gap between tents. No palisade along the front. The detail goes above head height: tent tops, poles, the banner, smoke.
- **Nothing in front of the fighters.** No foreground layer: it would hide feet and lanes in a crowd.
- **The backdrop is paler and less saturated than the fighters**, and its far layers have no dark outline.
- **The village appears once.** A far layer 2,376 pixels wide never repeats over the level if it scrolls at 0.118 of the camera's speed or less (it is 0.2 today, a number in the stage's code). The tents repeat, so nothing in them is one of a kind.

## What the probe found (173 generations, `art/jobs/camp_probe.json`)

`docs/art.md` asked for floor tiles of 128 pixels and parallax layers of 1920 by 1080. Neither holds as written:

- **No PixelLab call returns 1920 by 1080.** The Pro image model stops at about a quarter of a megapixel (512 square, 688 by 384, 792 by 336 at its widest), the fast pixen model at the same area, tiles at 128 pixels, connected tile sets at 96.
- **The floor is seen from a low side angle, and tiles are top-down.** Laid flat, the 128-pixel tiles read as a map; squashed to half height, their cracks and the rut turn into stripes and the pixels stop being square.

| Piece | Call | Cost | What came back |
|---|---|---|---|
| Floor strip, 792 by 336 | `generate-image-v2` | 25 | The ground at the game's angle: grass at the back, the mud road, a darker front edge. With Jeanne's still as style image: more colours (42 against 19), otherwise alike |
| Floor strip, 768 by 300 | `create-image-pixen`, three views | 1 each | The ground drawn as a wall seen side-on, with a kerb: the wrong form |
| Four 128-pixel tiles | `create-tiles-pro`, `square_topdown` | 15 | Flat mud, mud with a rut, two grasses: usable only for a top-down game |
| Grass-to-mud corner set, 96 pixels | `create-tiles-pro`, `tile_feature: tileset` | 25 | Sixteen tiles that join, pale and blobby |
| Far landscape, 688 by 384 | `generate-image-v2` | 25 | A hazy valley, a village with a church tower, three smoke columns, lit from the left; but seen from above |
| Far landscape, 680 by 384 | `create-image-pixen`, three seeds | 1 each | A sun drawn in the frame, dark trees in front, chimneys that read as a factory |
| Tents panel, 792 by 336, cut out | `generate-image-v2`, `no_background` | 25 | A row of tents with a banner, a cart and barrels; half the panel transparent, so it sits over the far layer. Styled by Jeanne's still, it drew its own ground and a line of stakes |
| Tents image, 768 by 340 | `create-image-pixen`, two seeds | 1 each | A sun in the frame, open fires, dark outlines |

Faults measured on the pieces Ben liked (mock-ups 1 and 2), for the next round to fix:

- **The floor's ends do not join:** its two outer columns differ 3.5 times more than neighbouring columns inside it, a visible step every 792 pixels.
- **The cut-out leaves a dark line 3 pixels wide** down each side of a tents panel (and 5 rows along the bottom of the styled one).
- **One panel repeats 2.4 times a screen,** so the same banner shows three times.
- **The stakes, the cart and the barrels sit at y 740 to 790,** behind the fighters' heads.
- **The far image's horizon is at y 330 on screen and the floor's at 780,** so the valley rises behind the tents like a hillside; its pixels are three times the fighters'.
- **The floor is brighter and more saturated than the fighters** (saturation 0.54 against 0.35 for Jeanne's still).

## Approaches

**The floor.**

1. *Top-down tiles, squashed.* Seamless by construction and any width, but the wrong angle, and squashing breaks the pixels. Shown in mock-ups 5 and 6.
2. *Strips painted at the game's angle, joined end to end* (chosen: mock-ups 1 and 2 are what Ben liked). The right perspective at the fighters' pixel size. The joins are the work. As built: no blending at all (a cross-fade invents colours and blurs the pixels): `tools/art/strip.py` overlaps two strips by 96 pixels and cuts between them along the path where they differ least, each side keeping its own pixels. No inpainting was needed.
3. *The side-scroller tile maker.* Ruled out before the probe: its tiles stop at 32 pixels.

**The backdrop.**

1. *One image a layer, scaled up three times.* Cheap and coherent, pixels three times the fighters'.
2. *Panels at the fighters' pixel size, joined.* Matches the sprites; more calls, and joins to repair.
3. *A mix* (chosen, as the probe's mock-ups 1 and 2): the sky and the far valley are one image scaled three times, soft and distant, where bigger pixels read as haze; the tents are panels at the fighters' pixel size.
4. *Another generator, pixelated afterwards.* Not needed: PixelLab's Pro image model did both layers.

**The fast model** costs a twenty-fifth of the Pro one and ignored the brief every time (suns, fires, outlines, a wall for a floor). Not used for this stage.

## Ben's picks from the candidates (2026-12-20)

Seventeen candidates (`art/jobs/camp_candidates.json`, 322 generations), shown on an interactive page built by `tools/art/stage_review.py`: the stage at 1920 by 1080 with a camera slider, every piece switchable, Jeanne and ten footsoldiers on the lanes. Ben's words:

> My personal picks are: far A; tent A but slightly less dense if possible; smoke pro A because it lines up really well; road B or D; ruts drawn by code but slightly less visible

| Piece | Candidates | What was measured | Ben's pick |
|---|---|---|---|
| Road, 792 by 336 | A (words), B (Jeanne's still as style image), C (dry), D (dark) | Ends against the inside: A 3.5 times, B 0.7, C 0.6, D 4.4. Saturation 0.25 to 0.30, under Jeanne's 0.35 (the probe's was 0.54) | B or D; B completed |
| Ruts, 396 by 168 cut-outs | three generated, one drawn by code | The generated ones are 74 to 91 pixels tall and grey, for lanes 50 pixels apart | Drawn by code, fainter |
| Far layer, 792 by 336 | A, B, C | All at eye level with a low horizon this time. Lightness 0.75 to 0.81, saturation 0.16 to 0.20: paler than the fighters, as asked | A |
| Tents, 792 by 336 cut-outs | A and B standing on nothing, C and D on a strip of grass | Rows 147 to 191 pixels tall at the median (206 asked). A drew its own ground and fills the panel edge to edge | A, less dense |
| Smoke, 96 by 192, 16 frames at 8 fps | lite, pro A, pro B | Pro A is the calmest (the mean change a frame is 1.0, against 2.4 for lite) and the narrowest. At three times its size it is taller than the church | Pro A |

## What was made

Everything as game-ready PNG, with its job files (`camp_candidates.json`, `camp_complete.json`) and ledger lines. Ben confirmed it on the assembled stage: "Yes, install it", to "Is this the stage to install: road B loop, the less dense tents, and the rut at 65%?".

| Piece | Size | Where | How |
|---|---|---|---|
| The road: three strips that join into one loop | 696 by 300 each, 2,088 in all | `assets/tiles/camp/camp_road_1.png` to `_3.png` | Road B and two more strips from the same call with new seeds (`road_b4`, `road_b5`), brought to B's tone, joined with cuts and cut back into three |
| The rut: a see-through strip for one lane | 792 by 16 | `assets/tiles/camp/camp_rut.png` | Drawn by `tools/art/strip.py rut`, at 0.65 of the first one's darkness. It repeats on its own |
| The far layer: sky, hills and the village, no smoke | 792 by 336, shown at three times | `assets/backgrounds/camp/camp_far.png` | Far A as generated |
| The tents: four panels that join into one loop | 696 by 300 each, 2,784 in all | `assets/backgrounds/camp/camp_tents_1.png` to `_4.png` | Four new panels steered by tents A (`art/refs/camp_tents_a.png`), five tents each with sky between them, trimmed, joined with cuts and cut back into four |
| The smoke: a looping column, as a sheet with its timings | 16 frames of 96 by 192 on a sheet of 384 by 768 | `assets/backgrounds/camp/camp_smoke.png` and `.json` | Smoke pro A as generated, with the effects artist's JSON and a `source` block, as in `assets/vfx/` |

`assets/backgrounds/<level>/` is new, for a level's parallax layers. Ben confirmed it on 2026-12-20 ("Yes, add it", asked whether `CLAUDE.md`'s folder layout should list it), and it is in `CLAUDE.md`.

**The parts of a loop join only in their order**, the last to the first: a part alone does not repeat cleanly (its ends differ 2 to 6 times more than its inside), because the cuts wander. The game lays 1, 2, 3 and 1 again.

**To build them again from the raw outputs** (`art/raw/`, git-ignored; Ben's copy is in his main checkout):

```
R=art/raw/camp_candidates; K=art/raw/camp_complete; W=art/work/camp
for n in tents_a2_banner tents_a3_cart tents_a4_barrels tents_a5_plain; do python3 tools/art/strip.py panel $W/$n.png $K/$n/00.png; done
python3 tools/art/strip.py loop $W/tents_loop.png $W/tents_a2_banner.png $W/tents_a3_cart.png $W/tents_a4_barrels.png $W/tents_a5_plain.png --overlap 96 --parts assets/backgrounds/camp/camp_tents_
for n in b4 b5; do python3 tools/art/strip.py match $W/road_$n.png $R/road_b_styled/00.png $K/road_$n/00.png --crop 0,0,792,300; done
python3 tools/art/strip.py loop $W/road_loop.png $R/road_b_styled/00.png $W/road_b4.png $W/road_b5.png --crop 0,0,792,300 --overlap 96 --parts assets/tiles/camp/camp_road_
python3 tools/art/strip.py rut assets/tiles/camp/camp_rut.png --strength 0.65
```

**How the mock-up lays them, for the wiring** (numbers Ben saw, all proposed; the wiring is code and Ben's):

- **The road** at its own size from y 780 (the stage's horizon) to 1080, the three parts side by side, repeating every 2,088 pixels at the camera's speed.
- **A rut** centred on each lane line (y 900, 950, 1000), repeating every 792 pixels. One strip serves any lane spacing.
- **The tents** at their own size with their bottom at y 792, twelve pixels under the horizon so their ground overlaps the road's grass, scrolling at 0.5 of the camera's speed, repeating every 2,784 pixels.
- **The far layer** at three times its size, its row 243 (the horizon) on screen row 575, scrolling at 0.118 of the camera's speed, drawn once. Its last row is stretched down to the horizon; the tents hide that band.
- **The smoke** at three times its size, its bottom centre on the far image's pixels (500, 236) and (640, 238), the second column five frames ahead of the first. It moves with the far layer.

**Faults that remain,** named on the page Ben confirmed:

- **One join in the tents shows more than the others:** 1.8 times the art's own grain near x 2,130 of the loop, inside part 4 (the rest are 0.7 to 1.2).
- **The tents are not all 206 pixels tall:** the rows are 170 to 196 at the median, the tallest tents 196 to 255.
- **The cart in one panel came out faint.**
- **The road repeats every 2,088 pixels, not 2,376,** since each join takes 96 pixels of overlap.
- **Road D has no loop.** Ben's other pick stays a single strip that repeats every 696 pixels: its two extra strips did not match it (one came with a black band along the top, the other as a paler road). A loop for D is another round of 50 to 75 generations.
- **The far layer's pixels are three times the fighters',** by choice (approach 3).

**What the rounds cost:** the probe 173, the candidates 322, the rest of the picks 300: **795 generations** of the range of 800 to 1,500 Ben set ("Run the probe", asked for the probe at up to 250 and this range). 150 of the last round made nothing that is used: steered by the picked strip itself as the style image, the Pro model returned near-copies of it (the same cracks and stones in the same places, a mean difference of 4 to 6 against 17 to 32 between two different roads), which adds no variety to a loop; and D's own words with new seeds returned two roads that do not match D. What worked for more of the same road was the pick's own call again with a new seed, then `strip.py match` for the tone. Steering by the pick did work for the tents, where the layout is spelled out in the words.

## What this round is not

- **Not wired.** The stage still draws its floor and backdrop in code. Laying the strips, the ruts on the lanes, the layers' speeds and the smoke's place are code, and code is Ben's.
- **Not the props.** Barrels in three states, the arena posts and anything Jeanne can break are issue #64's and later.
- **Not the second arena's look.** One camp for the whole level; a change of scenery along the stage is a later choice.
- **Not final.** A placeholder for the first demo, like the footsoldier.

## Ideas since

- **The main menu's background** (Ben, 2026-12-20, an idea and not a decision): "The background art could also make a fine main menu background." The far valley with the village and the tents would sit behind the menu of `scenes/main/`. Nothing built.

## For the meeting

- The place and date (Domrémy, 1428) as the first level's story.
- `docs/art.md`: the floor as painted strips, not 128-pixel tiles, and layers as panels or scaled images, not single 1920 by 1080 pictures (changed there as proposed, with this note).
- The lane spacing, which the ruts follow.
- `assets/backgrounds/<level>/` as the folder for a level's layers, added to `CLAUDE.md` by Ben on 2026-12-20: to tell T and E.
- T's and E's reactions to the candidates page Ben sent them.
