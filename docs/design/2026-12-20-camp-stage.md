# The camp: the first stage's art

**Date:** 2026-12-20. **Issue:** #5. **Written by:** Ben's Claude, from a brainstorm with Ben on 2026-12-20 and a probe of PixelLab the same day. **Status: proposed.** Ben set what the camp is and picked from the probe; the art is a placeholder for the first demo, for T and E to react to. The place and date are story, which is the team's to write: they go to the weekly meeting before they count as decided. The 1080p direction this is drawn for is already on the meeting's list through `docs/design/2026-11-09-jeanne-paladin-and-generated-skins.md`.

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
2. *Strips painted at the game's angle, joined end to end* (chosen: mock-ups 1 and 2 are what Ben liked). The right perspective at the fighters' pixel size. The joins are the work: a cross-fade over the overlap first, which costs nothing, and PixelLab's inpainting over a join only where the fade shows.
3. *The side-scroller tile maker.* Ruled out before the probe: its tiles stop at 32 pixels.

**The backdrop.**

1. *One image a layer, scaled up three times.* Cheap and coherent, pixels three times the fighters'.
2. *Panels at the fighters' pixel size, joined.* Matches the sprites; more calls, and joins to repair.
3. *A mix* (chosen, as the probe's mock-ups 1 and 2): the sky and the far valley are one image scaled three times, soft and distant, where bigger pixels read as haze; the tents are panels at the fighters' pixel size.
4. *Another generator, pixelated afterwards.* Not needed: PixelLab's Pro image model did both layers.

**The fast model** costs a twenty-fifth of the Pro one and ignored the brief every time (suns, fires, outlines, a wall for a floor). Not used for this stage.

## What gets made

Everything as game-ready PNG, with its job file and ledger lines:

| Piece | Size | Where |
|---|---|---|
| The road: three strips that join into one loop | 792 by 300 each, 2,376 in all | `assets/tiles/camp/camp_road_1.png` to `_3.png` |
| The rut: a see-through strip for one lane | 792 wide, about 40 tall | `assets/tiles/camp/camp_rut.png` |
| The far layer: sky, hills and the village, no smoke | 792 by 336, shown at three times | `assets/backgrounds/camp/camp_far.png` |
| The tents: four panels that join into one loop | 792 by 336 each, 3,168 in all | `assets/backgrounds/camp/camp_tents_1.png` to `_4.png` |
| The smoke: a looping column, as a sheet with its timings | set by the effects artist | `assets/backgrounds/camp/camp_smoke.png` and `.json` |

`assets/backgrounds/` is new: `CLAUDE.md` lists `assets/tiles/` and has no folder for layers. **Proposed**, for Ben to confirm.

In order, Ben picking at each step from the 1080p mock-up (`tools/art/stage_mock.py`):

1. **Candidates** (about 350 generations): three or four road strips, less saturated than the probe's; two rut strips; three far images asked for at eye level with a low horizon; four tents panels at the new size, two standing on nothing and two on their own strip of grass (Ben liked both); two or three smoke columns.
2. **The rest of each pick** (about 250 to 400): the two other road strips and the three other tents panels, steered by the pick so they match, then the joins.
3. **Measured before it is shown:** every join (the ends against the inside), the edge lines, the pixel size against the fighters', and the tone against Jeanne's still. Faults that remain are named beside the mock-up.

**Budget range:** 800 to 1,500 generations for the whole issue, the probe's 173 included (Ben: "Run the probe", asked for the probe at up to 250 and this range). 7,170 of the project's share were left after the probe, and they expire on 2026-12-27.

## What this round is not

- **Not wired.** The stage still draws its floor and backdrop in code. Laying the strips, the ruts on the lanes, the layers' speeds and the smoke's place are code, and code is Ben's.
- **Not the props.** Barrels in three states, the arena posts and anything Jeanne can break are issue #64's and later.
- **Not the second arena's look.** One camp for the whole level; a change of scenery along the stage is a later choice.
- **Not final.** A placeholder for the first demo, like the footsoldier.

## For the meeting

- The place and date (Domrémy, 1428) as the first level's story.
- `docs/art.md`: the floor as painted strips, not 128-pixel tiles, and layers as panels or scaled images, not single 1920 by 1080 pictures (changed there as proposed, with this note).
- The lane spacing, which the ruts follow.
