# Effects wired: implementation plan

**Goal:** Jeanne's spells, impacts and taunt aura are drawn from the sheets in `assets/vfx/`, with no change to the fight.

**Architecture:** A static registry (`Vfx`) loads a sheet by name from PixelLab's own data file. Moves and hit boxes name their art as data. The two pooled systems that already draw projectiles and one-shot effects draw from sheets when one is named, and as before when none is.

**Tech stack:** Godot 4.7.2, GDScript with static typing, headless `SceneTree` tests run by `scripts/test.sh`.

**Spec:** `docs/design/2026-12-30-effects-wired.md`

## Global constraints

- Only drawing changes: no test of the fight changes its expected numbers.
- No node per effect; one drawing site per system.
- A move that names no art draws as today (the rock, the Captain's shot).
- An unknown art name loads nothing and prints no engine error (`scripts/test.sh` fails on `ERROR`).
- A built game has no PNG files: textures load through `FighterSkin.load_texture`.

## Review focus

- A sheet name that does not exist, in a move or a hit: nothing drawn from it, the fallback drawn, no error.
- A projectile flying left, and a missile flying up-left: the art points the way it flies.
- The pool full (64 effects): a new impact is dropped, nothing crashes.
- A hit on a barrel: no blood.
- A fight with no `Effects` given to `Combat` (most tests): sparks as before.

---

### Task 1: sheets from PixelLab's grid data

**Files:** create `systems/combat/vfx.gd`; modify `systems/combat/effect_sheet.gd`, `systems/combat/effects.gd`; test `tests/vfx_test.gd` (new).

**Interfaces, produces:**
- `EffectSheet.columns: int` (0 means one row), `EffectSheet.loop: bool`, `EffectSheet.region(frame: int) -> Rect2`, `EffectSheet.frame_at(age: int) -> int` (loops or holds the last frame), `static EffectSheet.from_vfx(path: String) -> EffectSheet` (`path` without extension; null if either file is missing or unreadable).
- `Vfx.FOLDER = "res://assets/vfx"`, `static Vfx.sheet(name: StringName) -> EffectSheet` (cached, null for `&""` and for unknown names).
- `Effects.region_of(i: int) -> Rect2`.

**Tests:** each of the ten names loads with its frame count, cell and anchor from its JSON (`jeanne_sun`: 16 frames, cell 512, 4 columns, anchor (256, 256), 3 ticks a frame from 50 ms; `jeanne_flame_sword`: 8 frames, cell 256 by 128, 4 ticks from 63 ms); `region(5)` of the sun is `Rect2(512, 512, 512, 512)`; a one-row sheet's `region(2)` is `Rect2(2 * cell.x, 0, cell)`; `Vfx.sheet(&"no_such")` is null twice with no error; `Effects.region_of` follows the age.

### Task 2: projectiles drawn from the art their move names

**Files:** modify `systems/combat/move.gd`, `systems/combat/projectiles.gd`; test `tests/vfx_test.gd`.

**Interfaces, produces:** `Move.projectile_art: StringName`, `Move.projectile_art_scale: float = 1.0`; `Projectiles.spawn(..., art: EffectSheet = null, art_scale: float = 1.0)` as the last two parameters; `Projectiles.lane_ys: PackedFloat32Array` (the stage's lanes; empty draws an every-lane fireball once); `Projectiles.art_of(i) -> EffectSheet`, `Projectiles.art_frame(i) -> int`, `Projectiles.art_rects(i) -> Array[Rect2]` (where its sheet is drawn, one per lane for an every-lane fireball, negative width when it flies left), `Projectiles.art_angle(i) -> float` (a missile's turn, 0 for the rest).

**Tests:** a move naming `jeanne_flame_sword` spawns a projectile with that sheet, and one naming nothing has none; a fireball's frame loops, a burst's spreads over its life and holds the last; a fireball flying left has a mirrored rectangle around the same centre; an every-lane fireball with three lanes has three rectangles on the lanes' offsets and one without `lane_ys`; a missile flying up-right is turned by its flight's angle.

### Task 3: impacts and the blood death

**Files:** modify `systems/combat/hit_box.gd`, `systems/combat/combat.gd`; test `tests/vfx_test.gd`.

**Interfaces, produces:** `HitBox.impact_art: StringName`; `Combat.impacts: Effects` (null plays the sparks as before); `Combat.HIT_ART = &"hit_blood"`, `BLOCK_ART = &"hit_block"`, `DEATH_ART = &"death_blood"`.

**Tests:** with `impacts` set, a landed hit on a fighter starts one effect from the blood sheet and no spark; a hit naming `jeanne_fire_hit` starts that sheet; a blocked hit starts the block sheet; the blow that kills starts the death sheet, not the burst; a hit on a body that does not fight starts a spark and no effect; with `impacts` null the spark count is as before.

### Task 4: the taunt's aura

**Done in a second pull request (2026-12-30), not as planned here.** The sheet first committed had a knight drawn into every frame; PixelLab's pack had the aura alone in two layers, which replaced it. The view has `aura_behind` and `aura_front`, `shows_aura()`, `tick_aura()`, `aura_frame(sheet)` and `aura_rect(sheet)`; the spec's "The aura, wired after all" has the rest.

**Files:** modify `scenes/fighter/fighter_view.gd`; test `tests/vfx_test.gd`.

**Interfaces, produces:** `FighterView.aura: EffectSheet`, `FighterView.aura_rect() -> Rect2` (in the view's space, the sheet's anchor on the feet), `FighterView.shows_aura() -> bool`.

**Tests:** no aura shows while idle or without a sheet; it shows while the fighter taunts; the rectangle puts the anchor on the feet.

### Task 5: the stage and Jeanne's moves

**Files:** modify `scenes/levels/poc_stage/poc_stage.gd`, the seven spell files in `data/moves/poc/`; tests `tests/vfx_test.gd`, `tests/poc_player_test.gd` if a count changes.

**Does:** the stage gives `Combat` its `Effects`, gives `Projectiles` the lanes, and gives the tank its aura. The fireballs name `jeanne_flame_sword` with `jeanne_fire_hit`, the super `jeanne_super_sword` with `jeanne_fire_hit`, the missiles `jeanne_light_dart` with `jeanne_light_hit`, the blasts `jeanne_sun` with `jeanne_fire_hit`.

**Tests:** every move in `data/moves/poc/` with a projectile names art that loads and an impact that loads; `rock.tres` and `boss_shot.tres` name none; the stage's combat has its impacts and its tank's view has its aura.

**Rulings while building:** a kill by a hit with its own impact plays that impact and the blood death (the spec had the death replace the burst; a fire kill would have shown no death). Added: `Projectiles.lane_scales`, so each lane's sword is its lane's size; `Vfx.names_of`, `warm`, `is_read` and `forget`, and the stage reading its sheets when built, since the sun takes 25 ms to read; `Effects.CAPACITY` 128. No aura on the tank's view (Task 4).

### Task 6: sizes on the stage, captures, frame cost

Play the melee in a window with a script, cast each spell, save frames, set each `projectile_art_scale` by eye, and measure a frame with `scenes/stress_test/stage_draw_bench.gd` at 48 bodies before and after. Report the captures and numbers.

### Task 7: docs

`docs/STATUS.md` (the effects are wired; twenty-eight test scripts; step 2 of the slice), `docs/design/2026-10-25-jeanne-effects.md` (its "left to the next step" is done), the slice plan's table.
