# The small fry are drawn from a sheet: one shared renderer per lane

**Date:** 2026-12-20. **Issue:** #132. **Written by:** Ben's Claude, from a design Ben approved the same day.

**Status: proposed.** It changes no rule of the fight: only what is drawn. The sprite size and the art direction it shows are already on the meeting's list through `docs/design/2026-11-09-jeanne-paladin-and-generated-skins.md`.

## Intent

The first enemy has a sheet (`docs/design/2026-12-20-footsoldier-warrior.md`, issue #4) and the game still draws the small fry as rectangles. This puts him in the running game, so the slice Ben shows T and E is Jeanne against footsoldiers.

The crowd is the core of the game, so it must stay cheap to draw. Today each of the 48 pooled bodies is a node with its own material that redraws itself every tick (`scenes/enemies/crowd_body.gd`). That costs nothing with rectangles, and the review of 2026-12-20 named it as what stops sprites sharing one draw batch.

## Goals

- The footsoldier's nine animations play on the small fry, in the melee and the sandbox, facing both ways, in every lane.
- Every sign the rectangles give today still shows: the shadow, the telegraph's red mark, the white hit flash, the back lanes' shade, the fade of a dead body.
- One texture and no material of its own per body, so a lane's crowd can be drawn in one batch.
- A built game shows him too.

## Not in this change

- **The burning deaths**, and choosing a death by what killed the body: issue #63. The renderer plays an animation by name, which is all they will need.
- **A dented or broken shield on the sprite.** The rectangle's shield shrinks as it drains; the sheet has one shield. A shielded footsoldier whose shield broke still shows it.
- **Frame pacing** (a 60 frames a second cap, or interpolation): Ben's call, from the review. The renderer draws on the tick, like everything else today.
- **The camp's art in the stage** (#5), and Jeanne's effects (#63).

## What must not happen

- The fight changes. A skin changes only what is drawn: the tests, the state hashes of `crowd_director_bench.gd` and any replay stay as they are.
- A kind without art stops drawing. The game always runs with no art at all.

## Approaches

1. **Each body keeps drawing itself, from the sheet.** The least code: `CrowdBody._draw` draws one region. It keeps a canvas item and a material per body, which is the batching problem the review named.
2. **One renderer per lane (picked).** A node per lane that draws every crowd body standing in it, the way `Projectiles` and `HitSparks` draw their pools. Bodies become logic only. One node per lane and not one for the stage, because front lanes draw over back ones and players stand in lanes too (`z_index = lane`).
3. **A MultiMesh per lane and sheet.** The fastest in the thousands, and the alternative `docs/architecture.md` section 6 keeps in reserve. Awkward for mixed kinds, a per-body flash and a fade, and more than 30 to 50 bodies on screen need.

Ben approved the second on 2026-12-20. It stays node-based for the fight (his choice of 2026-10-13) and moves only the drawing.

## The design

- **`CrowdRenderer`** (`scenes/enemies/crowd_renderer.gd`), one per lane, children of the director, each with its lane's `z_index`. On every tick it asks to be redrawn; in its draw it goes through the director's living bodies in its lane, in the order they are ticked: all the shadows first, then the bodies, then the red marks. A body changing lanes is drawn by the lane it is counted in, as today.
- **The shadows** are drawn from one shared disc texture, not as circles: a circle is a draw call per body, which the benchmark showed (505 draw calls and 23 ms a frame at 500 bodies, against 8 and 10 ms).
- **A body with a skin** is one `draw_texture_rect_region` from its kind's sheet, scaled by its depth, mirrored by its facing, with the feet pixel on its position. Its colour carries the lane's shade and the dead body's fade.
- **A body without a skin**, or whose skin lacks the animation asked for, is the rectangle figure of today, moved into the renderer as it is.
- **The flash** is a second node under each renderer, with the white-flash shader always on, that draws again only the bodies whose flash is running. So the main pass needs no shader and no value set per body.
- **Which animation:** idle and walk by state; an attack by its move's `animation`, by progress through the move, so the sheet's retimed frames land on the hit tick; `hurt` in hitstun; `launched` in the air; `knockdown` on the ground and dead; `getup` by progress through the get-up. `block` shows while a blocked hit freezes the body (Claude's call).
- **A kind names its skin:** `CrowdKind.skin`, a folder with a `skin.json`, empty for none. Skins are loaded once and shared by every body of the kind (`FighterSkin`, the player's format, unchanged).
- **Who wears him (Ben, 2026-12-20, one line of data each):** only `shielded` names `res://assets/sprites/footsoldier/axe`. `small_fry`, `fast` and `thrower` name nothing and stay rectangles until they have their own art (the plain small fry got his the same evening, on issue #4: `assets/sprites/footsoldier/hood`). The design Ben first approved had the plain small fry wear him too; seeing what that meant (two kinds that look alike, and a shield that does not block), he took it off the plain one.
- **Built games:** `FighterSkin.load_from` reads the sheet's PNG as today when the file is there, so a sheet baked again shows at the next run, and loads what Godot's importer made of it when there is no file, which is the case of the project's own art in a built game. The export presets need no change: Godot packs `skin.json` as it is, since it counts JSON files as resources (checked by loading the skin from an exported pack).

## Checked how

- A test, `tests/crowd_renderer_test.gd`: the animation and frame chosen for each state, the fall back to the rectangle figure, one skin shared by a kind, and a fight's state hash equal with and without skins.
- `scripts/test.sh`, and the hashes of `crowd_director_bench.gd` unchanged.
- A windowed benchmark of the real director with drawn sheets at 48, 100, 200 and 500 bodies, its table posted on the issue.
- Ben plays it on the branch.

## What was built (2026-12-20)

As designed, with three calls by Claude to change if they look wrong:

- An attack's frame is read at the middle of its tick, so a rounding error can't show the frame before the hit tick's. The player's view (`FighterView`) still divides the tick by the move's length, which is one frame early on some move lengths (tick 15 of a 44-tick move, for one).
- A dead body holds the last frame of `knockdown`: its ticks start again when it dies, and the fall would play twice.
- The shadow no longer turns white with the body when a hit flashes, and the plain figure's red mark is not darkened in the back lanes.

Measured on an Apple M4 (the tables are on issue #132): a tick played and drawn takes 3 ms at 48 bodies and 10 ms at 500, in 8 draw calls at any size; `main`, with each body drawing its own rectangles, takes 21 ms and 1,001 draw calls at 500. That holds for a crowd that wears one sheet. With the four kinds mixed, as the melee's waves are, three of them are still plain figures and the draw calls grow with the crowd again (57 at 48 bodies, 554 at 500, 13.9 ms a frame): a lane's bodies are drawn in the order they are ticked, so the sheet and the figures alternate, and the thrower's rock is a circle. No harm at the sizes wanted, and still under `main`. When a second sheet lands, group a lane's bodies by skin. The fight's state hashes are unchanged.

A fresh reviewer read the whole branch. Its one finding that mattered: the first version loaded a sheet through the importer whenever it had been imported, so a sheet baked again kept showing the old import. The PNG is read first now, and the import is for a built game. Left as they are, on its list: a dead body's last frame relies on `knockdown` not looping in `skin.json`; the white flash of a body is drawn over the whole lane, so over a neighbour standing in front of it; bodies still switch `visible` though they draw nothing; the mirroring of a cell is written twice, here and in `FighterView`; the fight's hash test does not run the drawing.

## Left to the builder

The exact frame shown in `hurt` when a stun is shorter or longer than the animation; whether the benchmark is a mode of `crowd_director_bench.gd` or its own scene; how the debug boxes (F1) are drawn for crowd bodies, kept as they are today.
