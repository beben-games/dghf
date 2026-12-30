# Combo strings implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Light, light, light ends in a third light that hits behind and in front and floors what it touches, beside light, light, heavy, and a light can no longer follow itself.

**Architecture:** Three small rules, each a field read in one place: `Fighter._can_start` stops giving follow-ups the freedom of a landed hit, `Move.ends_string` keeps that freedom to movement, and `HitBox.away` makes `Combat` push a target away from the attacker. The third light is then a move file, `data/moves/poc/light_3.tres`, and one animation on Jeanne's sheet.

**Tech stack:** Godot 4.7.2, GDScript with static typing, headless `SceneTree` test scripts run by `scripts/test.sh`; `tools/art/gen.py` and `tools/art/skin.py` for the animation.

**Spec:** `docs/design/2026-12-20-combo-strings.md` (issue #142).

## Global constraints

- Static typing everywhere; `snake_case` files; one commit per task, message ending `(#142)`.
- Godot exits 0 on errors: read the output for `ERROR` and `all passed`. After adding a `class_name` or a new exported field used by a `.tres`, run the import that `scripts/test.sh` does first.
- Everything stays **proposed** in the docs. Nothing is marked Decided.
- Only `light_3` uses the new fields. `light`, `light_2`, `heavy`, the spells, the dash moves and the Captain's moves keep their numbers.
- The hit stays on the attacker's lane.
- The animation follows `docs/art-rules.md`: the point forward in every frame (rule 11), the body described and never the force (rule 17), measured with `skin.py check` before it is shown (rule 18). No more than 8 PixelLab generations are spent on it without asking Ben.
- `local/`, `art/work/`, `art/raw/` and `reports/` are never committed.

## Review focus

1. **A light pressed late in `light_2`, after its own window would have closed:** it is `light_3` or nothing, never a fresh `light` that restarts the string on a standing body. Test in Task 5 (presses every 1 to 15 ticks at a wall: no chain of lights longer than three hits).
2. **A third light that is blocked or whiffs:** no freedom at all; the move plays out, or cancels only through its window once it has touched. Test in Task 5.
3. **A body standing exactly on the attacker's x, or reached by both boxes:** pushed the way the attacker faces, and hit once. Tests in Task 2 (the tie) and Task 5 (once).
4. **A heavy spell she can't pay for, asked out of a landed third light:** the light form comes out only if the window lists it. Test in Task 3.
5. **A skin without `light_3`** (the other Jeanne versions, the private placeholder): the plain figure for that move and no error. Checked in Task 6 by running the melee with such a skin.

---

### Task 1: A follow-up only starts from the move before it

**Files:**
- Modify: `scenes/fighter/fighter.gd` (`_can_start`)
- Test: `tests/combo_strings_test.gd` (new; set up like `tests/blocked_swing_test.gd`: `Combat`, `Projectiles`, scripted fighters, `_run`, `_check`)

**Interfaces:**
- Produces: `Fighter._can_start(candidate: Move, free: bool = false) -> bool` returns, for a `candidate.follow_up`, only `move != null and move.can_cancel_into(candidate, move_frame, _swing_touched())`; `free` no longer applies to it.

- [ ] **Step 1: Write the failing test** `_test_a_follow_up_does_not_follow_itself`: an attacker with `[light_2, light, heavy]` at 620 and a target at 800 with its back to a bound; light pressed on tick 0, again once `light` has landed, again once `light_2` has landed. Assert the moves started were `light`, `light_2`, and that the third press did not start `light_2` (`fighter.move.id != &"light_2"` with `move_frame` below the frame it had before the press).
- [ ] **Step 2: Run** `scripts/test.sh combo_strings`. Expected: FAIL on that check (the third press restarts `light_2`).
- [ ] **Step 3: Implement** the rule in `_can_start`.
- [ ] **Step 4: Run** `scripts/test.sh combo_strings`, then `scripts/test.sh`. Expected: all pass. A test elsewhere that relied on `light_2` following itself is changed to say what the rule now gives, and named in the commit.
- [ ] **Step 5: Commit.**

### Task 2: A hit that pushes away from the attacker

**Files:**
- Modify: `systems/combat/hit_box.gd`, `systems/combat/combat.gd` (the melee part of `resolve`)
- Test: `tests/combo_strings_test.gd`

**Interfaces:**
- Produces: `@export var away: bool = false` on `HitBox` ("The push goes away from the attacker, whichever way the attacker faces"); `static func Combat.push_direction(attacker: Body, target: Body, box: HitBox) -> int` = `attacker.facing` unless `box.away`, then `1` if `target.x > attacker.x`, `-1` if less, `attacker.facing` on a tie. `resolve` uses it wherever it passed `attackers[i].facing` for a melee hit (the block test, the freeze, `_land`).

- [ ] **Step 1: Write the failing tests** with a move built in the test (a copy of `light.tres` whose box is `Rect2(-265, -210, 530, 210)`): `_test_a_hit_behind_pushes_backward` (attacker at 900 facing right, target at 760: with `away` the target ends left of 760; without it, right of 760, pinning today's behaviour); `_test_a_tie_pushes_the_way_the_attacker_faces` (`push_direction` with equal x returns `facing`, for both facings); `_test_a_guard_behind_reads_the_hit_from_its_side` (a blocker at 760 facing right with a bar blocks the `away` hit).
- [ ] **Step 2: Run.** Expected: FAIL, `away` and `push_direction` not found.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `scripts/test.sh combo_strings`, then `scripts/test.sh`. Expected: all pass.
- [ ] **Step 5: Commit.**

### Task 3: A move that ends its string

**Files:**
- Modify: `systems/combat/move.gd`, `scenes/fighter/fighter.gd` (`_tick_attack`, `start_move`), `scenes/tools/move_preview/move_preview.gd` (the line that shows "follow-up" also shows "ends its string")
- Test: `tests/combo_strings_test.gd`

**Interfaces:**
- Produces: `@export var ends_string: bool = false` on `Move` ("A landed hit of this move frees the fighter into movement, not into another move: moves go through its cancel windows"). In `Fighter`, the freedom handed to `_try_moves` and to `_can_start` from `start_move` is `swing_landed and not move.ends_string`; the jump, the hop, the dash and the dodge keep `swing_landed`.

- [ ] **Step 1: Write the failing tests** with an ender built in the test (a copy of `light.tres` with `ends_string = true` and one window, on hit, frames 8 to 20, into `[&"jump", &"fireball", &"fireball_heavy"]`), the fighter's list being that move, `light`, `heavy`, `fireball_heavy`, `fireball`: after it lands, `_test_an_ender_refuses_a_light_and_a_heavy`, `_test_an_ender_allows_a_dash_and_a_jump`, `_test_an_ender_allows_a_listed_spell`, `_test_a_spell_she_cannot_pay_for_falls_back_through_the_window` (mana 0, the heavy fireball's motion: `fireball` starts), and `_test_a_landed_light_still_frees_into_a_heavy` (pins #80 for a move that is not an ender).
- [ ] **Step 2: Run.** Expected: FAIL, `ends_string` not found.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `scripts/test.sh combo_strings`, then `scripts/test.sh`. Expected: all pass.
- [ ] **Step 5: Commit.**

### Task 4: Jeanne's third light

**Files:**
- Modify: `art/skins/jeanne.json` (the `light_3` animation), `art/jobs/skin_jeanne.json` or a new job beside it, `art/ledger.jsonl`, `assets/sprites/jeanne/auburn_lys/` (rebaked)
- Test: `tests/poc_player_test.gd` (`_test_the_default_skin`)

**Interfaces:**
- Produces: the animation `light_3` on `res://assets/sprites/jeanne/auburn_lys`, timed for a move of 36 ticks whose boxes are out on ticks 6 to 10 (behind) and 12 to 18 (in front).

- [ ] **Step 1: Write the failing check:** in `_test_the_default_skin`, `skin.has(&"light_3")`. Run `scripts/test.sh poc_player`. Expected: FAIL on it.
- [ ] **Step 2: Read** how `light_2` and `heavy` are written in the recipe and the job (motion words, frames, `use`, `hit`, `room`, seed), and `docs/art-rules.md` rules 11 to 18.
- [ ] **Step 3: Add `light_3`** with a motion that names only the body: the butt of the shaft driven straight back past her hip, then the blade swept level across in front at chest height, the point forward throughout, feet planted. Run `skin.py plan` and read the cost before `gen.py run`.
- [ ] **Step 4: Look at every frame** of each take, pick one, bake `auburn_lys`, run `skin.py check` and `skin.py review`. A take that reverses the spear, bends the shaft or draws an effect is not used. If no take within the budget draws the motion, stop spending: build `light_3` from frames already on the sheet through the recipe's `use`/`from`, ledger the ruling, and say so in the pull request.
- [ ] **Step 5: Run** `scripts/test.sh poc_player`. Expected: pass.
- [ ] **Step 6: Commit** the recipe, the job, the ledger and the rebaked folder.

### Task 5: The third light and its strings

**Files:**
- Create: `data/moves/poc/light_3.tres`
- Modify: `data/moves/poc/light_2.tres` (its window lists `light_3` and runs to the move's last frame), `scenes/levels/poc_stage/poc_stage.gd` (`_player_moves`: `light_3` before `light_2`), any other list that names `light_2` for a player
- Test: `tests/combo_strings_test.gd`

**Interfaces:**
- Consumes: `HitBox.away` (Task 2), `Move.ends_string` (Task 3), the follow-up rule (Task 1), the animation (Task 4).
- Produces: the move `light_3` with the spec's numbers: `follow_up`, `ends_string`, 36 frames, button light, animation `light_3`; a box behind `Rect2(-200, -210, 160, 210)` on frames 6 to 10 and a box in front `Rect2(40, -210, 250, 210)` on frames 12 to 18, both group 0, `away`, damage 14, mana 0, hitstun 20, hitstop 8, blockstun 12, knockback 12, launch 12, shake 6; one window on hit, frames 12 to 26, into the jump and the seven spells' ids.

- [ ] **Step 1: Write the failing tests**, each with the player's real list from `PocStage`: `_test_light_light_light` (the moves started are `light`, `light_2`, `light_3`; the target ends in `KNOCKDOWN`); `_test_light_light_heavy` (`light`, `light_2`, `heavy`; the target is `LAUNCHED`); `_test_the_third_light_hits_behind` (a second body behind her is hit, pushed backward and floored); `_test_one_hit_a_body` (a body within both boxes loses 14 health, not 28); `_test_the_third_light_pays_no_mana` (mana after the string on one body is 16); `_test_a_blocked_or_missed_third_light_commits` (against a guard, and with nobody there: a light or a dash pressed does nothing until the move ends); `_test_mashing_light_at_a_wall_ends` (a target with 2,000 health and its back to a bound, light pressed every N ticks for 600 ticks, for N from 1 to 15: the longest run of hits with no tick on which the target could act is 3).
- [ ] **Step 2: Run.** Expected: FAIL, the third press is not `light_3`.
- [ ] **Step 3: Write the move file and the two list changes.**
- [ ] **Step 4: Run** `scripts/test.sh combo_strings`, then `scripts/test.sh`. Expected: all pass. If the wall test finds a chain longer than 3 for some N, that is a finding about the rules, not the test: fix the window or the rule, and ledger it.
- [ ] **Step 5: Commit.**

### Task 6: Frame cost, the game's own text, and a look at it

**Files:**
- Modify: `scenes/levels/poc_stage/poc_stage.gd` (the controls text), the pause menu's list of controls if it names the lights
- Test: none new; `scripts/test.sh`

- [ ] **Step 1: Frame cost.** Run the crowd stress test on `main` and on the branch with a packed lane and the third light mashed, two runs each, and record milliseconds a frame. Expected: within the run-to-run spread.
- [ ] **Step 2: The controls text** says light, light, light and light, light, heavy in a line each.
- [ ] **Step 3: Capture the melee** in a window with scripted input: both strings, the bodies behind pushed backward, the animation on its ticks. Then once with `--skin=art/work/skins/jeanne/black_lys`: the plain figure for the third light, no error in the output.
- [ ] **Step 4: Run** `scripts/test.sh`. Expected: all pass.
- [ ] **Step 5: Commit.**

### Task 7: The docs

**Files:**
- Modify: `docs/STATUS.md`, `docs/design/2026-10-04-hits-landing.md` ("Cancels between moves"), `docs/design/2026-10-17-combat-feel.md`, `docs/design/2026-10-17-mana.md` (the third light pays nothing), `docs/design/2026-12-20-combo-strings.md` (what was built, what differs)

- [ ] **Step 1: Update each**, keeping every point proposed, with what was measured in Task 6 and what Ben has not played.
- [ ] **Step 2: Run** `scripts/test.sh`. Expected: all pass.
- [ ] **Step 3: Commit.** The push, the pull request (`Closes #142`, with the tool and the prompt of the animation), the note on #112 and the board move come after the final review.
