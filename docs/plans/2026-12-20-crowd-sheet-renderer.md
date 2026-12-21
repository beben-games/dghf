# Crowd sheet renderer implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The small fry are drawn from their kind's sprite sheet by one renderer per lane, so the footsoldier replaces the rectangles without a material or a draw of its own per body.

**Architecture:** `CrowdBody` keeps the fight and stops drawing. The director owns, per lane, a `CrowdRenderer` and a second one in flash mode under it; each draws the living bodies of its lane from `FighterSkin`s shared per kind, and falls back to the rectangle figure. A kind names its skin folder as data.

**Tech stack:** Godot 4.7.2, GDScript with static typing, headless `SceneTree` test scripts run by `scripts/test.sh`.

**Spec:** `docs/design/2026-12-20-crowd-sheet-renderer.md` (issue #132).

## Global constraints

- Nothing in the fight changes: no field read by `StateHash.of` or by `crowd_director_bench.gd`'s `_fold` is written by this work. The benchmark's hashes are compared before and after.
- A kind with no skin, a skin that can't be read, or a skin without the animation asked for draws the rectangle figure of today.
- Static typing everywhere; `snake_case` files; one commit per task, message ending `(#132)`.
- After adding a `class_name`, run `godot --headless --path . --import` before a test.
- Godot exits 0 on errors: read the output for `ERROR` and `all passed`.

## Review focus

1. **A skin folder that is missing or unreadable** (a typo in a `.tres`, a fresh clone before import): the body draws as the rectangle figure, with one warning, not one a tick. Test in Task 1 (`shared` caches a miss).
2. **A skin without the animation a move asks for** (the thrower's `rock` on the axe man): the rectangle figure for that body, no error. Test in Task 3.
3. **A pooled body revived as another kind** (skinned, then unskinned): it draws as its new kind on the next draw. Test in Task 3 (`skin_of` follows `kind`).
4. **Lanes changed after setup** (F2's presets, a level with another count of lanes): every living body is still drawn by exactly one renderer. Test in Task 3 (`set_lanes` with a different count rebuilds the renderers).
5. **An attack on its last frame, and a get-up or a stun longer than its animation:** the frame index never runs past the animation. Test in Task 3 (progress 1.0 and long `state_ticks`).

---

### Task 1: A skin loads from imported art, once per folder

**Files:**
- Modify: `scenes/fighter/fighter_skin.gd`, `systems/combat/effect_sheet.gd`, `export_presets.cfg`
- Test: `tests/crowd_renderer_test.gd` (new)

**Interfaces:**
- Produces: `static func FighterSkin.shared(folder: String) -> FighterSkin` (null for `""` or a folder with no readable skin; the same instance for the same folder; a miss is remembered too). `FighterSkin.load_from` unchanged in signature.

- [ ] **Step 1: Write the failing test** `_test_a_skin_is_loaded_once`: `FighterSkin.shared("res://assets/sprites/footsoldier/axe")` is not null, has `&"idle"` and `&"shield_bash"`, `cell == Vector2(288, 256)`, `feet == Vector2(124, 245)`; a second call returns the same object; `shared("")` and `shared("res://no/such/folder")` are null, and the second miss prints no second warning (call it twice; the test only checks null).
- [ ] **Step 2: Run** `scripts/test.sh crowd_renderer`: FAIL, `shared` not found.
- [ ] **Step 3: Implement.** A private `static func _texture(path: String) -> Texture2D` used by both loaders: `load(path)` when `ResourceLoader.exists(path)` and the path starts with `res://`, else the PNG's bytes as today. `shared` keeps a `static var _shared: Dictionary[String, FighterSkin]`. In both presets of `export_presets.cfg`: `include_filter="assets/*.json"`.
- [ ] **Step 4: Run** `scripts/test.sh crowd_renderer poc_player replay`: all pass.
- [ ] **Step 5: Commit.**

### Task 2: A kind names its skin

**Files:**
- Modify: `systems/enemies/crowd_kind.gd`, `data/enemies/shielded.tres`, `data/enemies/small_fry.tres`
- Test: `tests/crowd_renderer_test.gd`

**Interfaces:**
- Produces: `@export_dir var skin: String = ""` on `CrowdKind`.

- [ ] **Step 1: Failing test** `_test_the_kinds_name_their_skins`: `shielded` and `small_fry` have `skin == "res://assets/sprites/footsoldier/axe"`; `fast` and `thrower` have `""`.
- [ ] **Step 2: Run:** FAIL.
- [ ] **Step 3: Implement** the field and the two lines of data.
- [ ] **Step 4: Run:** pass.
- [ ] **Step 5: Commit.**

### Task 3: The renderer, and bodies that no longer draw

**Files:**
- Create: `scenes/enemies/crowd_renderer.gd`
- Modify: `scenes/enemies/crowd_body.gd` (remove `_ready`, `_physics_process`, `_draw`, `_faced_rect`, `_flash_shader`, the colour constants; `set_shade` only stores), `systems/enemies/crowd_director.gd` (`setup`, `set_lanes`), `scenes/levels/poc_stage/poc_stage.gd` only if it reads anything removed
- Test: `tests/crowd_renderer_test.gd`

**Interfaces:**
- Consumes: `FighterSkin.shared`, `CrowdKind.skin`.
- Produces:
  - `class_name CrowdRenderer extends Node2D` with `var director: CrowdDirector`, `var lane: int`, `var flash_pass: bool`.
  - `static func skin_of(body: CrowdBody) -> FighterSkin`: its kind's shared skin, or null.
  - `static func animation_of(body: CrowdBody) -> StringName`: `idle`, `walk`, the move's `animation` in an attack, `hurt` (hitstun), `launched`, `knockdown` (knockdown and dead), `getup`; `block` while `hitstop > 0` in idle or walk with the shield up.
  - `static func region_of(body: CrowdBody, skin: FighterSkin) -> Rect2`: by progress (`move_frame / total_frames`) in an attack and (`state_ticks / getup_ticks`) in a get-up, by `state_ticks` otherwise; a zero-size `Rect2()` when the skin lacks the animation.
  - `static func fade_of(body: CrowdBody) -> float`: 1, falling to 0 over the second half of a dead body's `knockdown_ticks` (today's formula).
  - `CrowdBody.shade: float` (public, written by `set_shade`).
  - `CrowdDirector.renderers: Array[CrowdRenderer]` (the main passes, one per lane, `z_index` the lane; each has one child in flash mode with the `FighterView.FLASH_SHADER` material at `flash = 1`).

- [ ] **Step 1: Failing tests**, on a director with one body spawned per case:
  - `_test_the_animation_follows_the_state`: each state above gives its name; a jab at `move_frame = 16` gives region `Rect2(1440, 512, 288, 256)` (cell 21 of 8 columns); at `move_frame = 33` the last cell (28); a get-up at `state_ticks = getup_ticks` and a hurt at `state_ticks = 500` stay inside the animation.
  - `_test_a_kind_without_art_keeps_the_figure`: `skin_of` is null for `fast`; a `shielded` body made to play `rock.tres` gives a zero-size region; a body revived from `shielded` as `fast` has no skin.
  - `_test_one_renderer_per_lane`: after `setup` with three lanes, `renderers.size() == 3`, lanes 0 to 2, each with a flash child; after `set_lanes` with two lanes, 2.
  - `_test_the_fade`: 1.0 alive and at the start of dead, 0.0 at `knockdown_ticks`.
  - `_test_the_fight_is_the_same_without_skins`: two fights of 400 ticks (a scripted player as in `crowd_test.gd`, 12 bodies of the four kinds), one with every kind duplicated and its `skin` cleared; `StateHash.of` equal on every tick.
- [ ] **Step 2: Run:** FAIL.
- [ ] **Step 3: Implement.** `_physics_process` only calls `queue_redraw()`. `_draw` walks `director.alive()` for bodies with `body.lane == lane`: in the main pass the shadows, then each body (a region from the sheet at `body.position`, `body.depth_scale` and the kind's `scale`, mirrored as `FighterView._draw_skin` does, modulate `shade` and `fade_of`; or the figure moved here from `CrowdBody._draw` unchanged, under `draw_set_transform`), then the red marks; in the flash pass only the bodies with `flash_ticks > 0`. Bodies keep their `position` and `scale` (the hit boxes use them) and draw nothing.
- [ ] **Step 4: Run** `scripts/test.sh`: every test passes. Run `crowd_director_bench.gd` on `main` and on the branch with `-- 48 200 --seed=0` and `--seed=3`: the hashes match.
- [ ] **Step 5: Look at it.** `scripts/run.sh`, the sandbox: 2, 4 (a shielded one), 3 (a fast one), F5, F6, F1, F3. Capture a frame with a windowed `SceneTree` script (STATUS, "Things that have bitten us") and read it.
- [ ] **Step 6: Commit.**

### Task 4: The frame rate with a drawn crowd

**Files:**
- Create: `scenes/stress_test/crowd_draw_bench.gd`

**Interfaces:**
- Consumes: `CrowdDirector` with its renderers.

- [ ] **Step 1: Write** a windowed `SceneTree` script: `godot --path . -s scenes/stress_test/crowd_draw_bench.gd -- 48 100 200 500 [--figures]`. For each count: the real director, one scripted knight (seed 0 of `crowd_director_bench.gd`), bodies of the skinned kinds spread over a 1920-wide stage so all are on screen, vertical sync off, 120 frames of warm-up then 600 measured. Prints a table: bodies, frames a second, average and worst frame in ms, draw calls in a frame (`Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME`), machine. `--figures` clears the kinds' skins for the rectangles' numbers.
- [ ] **Step 2: Run** both ways on this Mac; post the two tables on issue #132 with the processor and the graphics card.
- [ ] **Step 3: Commit.**

### Task 5: The build, the docs, the pull request

**Files:**
- Modify: `docs/STATUS.md`, `docs/design/2026-12-20-footsoldier-warrior.md` ("Not wired"), `docs/architecture.md` (section 6, one proposed line that links the spec), `README.md` if "Try it" describes the small fry as rectangles

- [ ] **Step 1: Build** with `scripts/build.sh` if the export templates are installed, and check that the Linux `.pck` names `assets/sprites/footsoldier/axe/skin.json` and the imported sheet (`strings` on the pack). If the templates are missing, say so in the pull request.
- [ ] **Step 2: Update the docs.** Nothing is marked decided.
- [ ] **Step 3: Run** `scripts/test.sh`, push, open the pull request with `Closes #132`, move the issue to In review.
