# Co-op over Parsec with two prototype characters: implementation plan

> **For agentic workers:** this plan is carried out piece by piece. Pieces 1 and 2 are built in the main session, in order. Pieces 3 to 6 are each built by a fresh agent in its own worktree cut from piece 2's branch, then stacked in order (3 on 2, 4 on 3, 5 on 4, 6 on 5) by the main session, which resolves what overlaps, wires the heal to the raise, and has a fresh reviewer read each branch. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** three people on one machine, each on their own device and as their own character (Jeanne, a caster, a fast one), play the camp level to its results, with a way back for a downed player and waves that grow.

**Architecture:** a device (the keyboard or one pad) is an input source; the lobby seats the first free device that presses on the lowest free player, through a switchable source per player so replays keep one tape a player. A character is data (`CharacterData`: moves, numbers, colour) and the stage builds each fighter from its player's character. What the two kits need is new fields on `Move`, `HitBox` and `Fighter`, each with a default that changes nothing.

**Tech stack:** Godot 4.7.2, GDScript with static typing, moves and characters as `.tres`, tests as `SceneTree` scripts in `tests/` run by `scripts/test.sh`.

**Spec:** `docs/design/2027-01-01-coop-and-two-characters.md` (proposed; approved by Ben on 2027-01-01 as what to build).

## Global constraints

- One issue, one branch, one pull request a piece: `code/236-any-device-joins`, `code/237-character-per-player`, `code/238-caster`, `code/239-fast-one`, `code/240-raise-downed`, `code/241-waves-grow`. Nothing is pushed and no pull request is opened until Ben says so.
- The three kept replays in `tests/replays/` match **without being blessed** after every piece. A new value enters `StateHash` only when it differs from its default.
- `scripts/test.sh` passes on every branch. After adding a `class_name`, run `godot --headless --path . --import` first.
- GDScript with static typing; files and folders in `snake_case`; a comment says what a thing is for and names its issue, as the code around it does.
- No new art. The two characters are the plain figure; nothing from `local/` or `art/work/` is read by the game.
- Every number of the spec is a starting value, copied as written there.
- Every new field has a default that leaves existing moves, hits and fighters as they are.
- The spec's wording for the two characters in anything a player reads: "Caster" and "Striker" are working labels.

## Review focus

What the spec implies, no single task's happy path exercises, and a player over Parsec is most likely to meet:

1. **A pad held down or leaning when the fight starts** (a stick off centre, a trigger resting): it must not join by itself on tick 1 for ever after, nor move the select's cursor. Test in piece 1: a device whose first sample is already non-zero joins only on a fresh press (a sample of 0 seen first). Piece 2: the same on the select.
2. **A pad that disconnects mid-fight** (Parsec drops a guest): its fighter stands still with no input, no error is printed, and when the pad returns under another id it joins as a new player only if a seat is free. Test in piece 1: a held device whose source starts giving 0 for ever; the stage ticks on.
3. **Two devices pressing on the same tick**: each gets its own seat, lowest device first, never the same one. Test in piece 1.
4. **Everyone down but one, who is being raised as the arena clears, or raised on the tick the last ally falls**: nobody is raised after the fight is over, and a raise and an arena's clear on the same tick give one get-up. Test in piece 5.
5. **A heal, a buff or a pass used by someone playing the same character as another player**: each fighter keeps its own mana refill, buff clock and dash, and a heal reaches both. Tests in pieces 3 and 4 with two players as the same character.

---

### Piece 1 (#236): any device joins as the next free player

**Files:**
- Create: `systems/input/devices.gd`, `tests/devices_test.gd`
- Modify: `systems/input/input_source.gd` (`Device`, new `Seat`, new `Merged`), `systems/input/lobby.gd`, `scenes/levels/poc_stage/poc_stage.gd` (`_ready`, `tick`, `_dialogue_actions`, `_note_device`, help text), `scenes/main/character_select/character_select.gd` (`confirm` records the device), `scenes/hud/motion_prompt.gd` (show keys, a pad's button, or both), `scenes/main/main.gd` (help text)
- Modify tests that name `p1_`/`p2_` actions: `tests/level_dialogue_test.gd`, `tests/hud_test.gd`, `tests/stick_test.gd`, `tests/spells_on_special_test.gd`, `tests/coop_test.gd`

**Interfaces produced:**
- `Devices.KEYBOARD: int = -1`; a pad is its Godot joypad id (0 and up).
- `Devices.connected() -> Array[int]`: the keyboard, then the connected pads in id order.
- `Devices.label(device: int) -> String`: `"keyboard"` or `"pad"` (what the log writes).
- `InputSource.Device.new(device: int)`: reads that one device. Actions are named `Devices.action(device, bit) -> String` (`"kb_light"`, `"pad0_light"`), registered on first use. `Device.stick_bits` is unchanged.
- `InputSource.Merged.new(sources: Array[InputSource])`: the buttons of all of them together (player 1 without the select: keyboard and pad 0).
- `InputSource.Seat.new()`: gives 0 until `sit(source: InputSource)`; then what `source` gives. `device: int` says who sits (`Seat.NOBODY = -2`).
- `Lobby.add(player: int, source: InputSource)` as today; new `Lobby.seat(device: int, source: InputSource) -> int`: sits the device on the lowest waiting player's `Seat` and returns that player, or 0 when none waits or that source is no `Seat`. The player then joins through `Lobby.tick()` as today, when the seat's sample shows a button, with that press swallowed.
- `PocStage.seat_devices: PackedInt32Array` (static, set by the select, read once by `_ready` and cleared): the device of player 1, 2, 3. Empty means player 1 on `Merged(keyboard, pad 0)`.
- `PocStage.device_sources: Dictionary[int, InputSource]` (instance, for tests): when not empty, the devices that exist and their sources, in place of `Devices.connected()`.
- `PocStage.device_of(player: int) -> int`.
- `MotionPrompt.shows: int` with `BOTH`, `KEYS`, `PAD`; the stage sets it from the player's device.

**Behaviour:**
- `_ready`: player 1's source is `Device(seat_devices[0])`, or the merged pair; players 2 and 3 wait in the lobby on a `Seat` each, wrapped by `session.source(index, seat)` so the tape is as today. Players named by `seat_devices[1..]` are seated at once and join on their first press, or (piece 2) are in from the first tick.
- `tick`, when recording, not the boss fight, not `fight_over()`: each device nobody holds is sampled; one that gave 0 since it was first seen and now gives a button is seated with `lobby.seat`. Lowest device id first. Playing a replay, no device is read.
- No join once `fight_over()` (the lobby is not ticked).
- The run's log: `run_log.used(player, Devices.label(device))` when a player is seated; `_note_device` maps an event's device to its player through `device_of`.
- Dialogue: a light or jump press on any held device gives the next line.

- [ ] **Step 1:** write `tests/devices_test.gd` (a `SceneTree` script in the style of `tests/coop_test.gd`), failing: (a) `Device(KEYBOARD)` has key events and no pad event on `kb_light`, `Device(3)` has only pad 3's; (b) `Seat` gives 0, then its source's samples after `sit`; (c) a stage in the melee with `device_sources = {5: Scripted, -1: Scripted}` where pad 5 presses light on tick 10 and the keyboard on tick 20: after tick 12 there are two players and `device_of(2) == 5`, after tick 22 three and `device_of(3) == -1`; the joining press starts no move; (d) Review focus 1, 2 and 3; (e) everyone down, then a press: still the same number of players.
- [ ] **Step 2:** run it: `godot --headless --path . --import && godot --headless --path . -s tests/devices_test.gd --quit-after 8000`. Expected: fails to parse (`Devices` unknown).
- [ ] **Step 3:** `Devices`, `Device(device)`, `Merged`, `Seat`, `Lobby.seat`.
- [ ] **Step 4:** the stage: sources, the device poll in `tick`, `device_of`, the log, the dialogue, the help lines ("Any button on another pad, or the keyboard, joins").
- [ ] **Step 5:** the select's `confirm` writes `PocStage.seat_devices` with the device that confirmed (`event.device` for a pad, `Devices.KEYBOARD` for a key).
- [ ] **Step 6:** `MotionPrompt.shows`, set for every prompt of a player from `device_of`.
- [ ] **Step 7:** adapt the five tests that name `p1_`/`p2_` actions to the new names, changing what they check only where the old check was "the keyboard is player 1's".
- [ ] **Step 8:** `scripts/test.sh`. Expected: every script `all passed`, three replays match. Commit.

### Piece 2 (#237): a character per player

**Files:**
- Create: `systems/characters/roster.gd`, `tests/character_per_player_test.gd`
- Modify: `systems/characters/character_data.gd`, `data/characters/jeanne.tres`, `scenes/fighter/fighter.gd` (`mana_regen_every` as an inert field), `scenes/levels/poc_stage/poc_stage.gd` (`_add_player`, `join`, `_starting_mana`, skin per character, prompts only for moves the character has), `scenes/main/character_select/character_select.gd` (a cursor a seat), `systems/replay/replay.gd` and `replay_session.gd` (`characters`), `scenes/tools/move_preview/move_preview.gd`, `tests/character_select_test.gd`, `tests/pad_in_menus_test.gd`

**Interfaces produced:**
- `CharacterData` gains: `moves: Array[Move]`; `max_health: int = 100`; `max_mana: int = 100`; `mana_regen_every: int = 0`; `starts_full: bool = false`; `max_guard: int = 100`; `taunts: bool = false`; `walk_speed: float = 7.0`; `run_speed: float = 12.0`; `jump_speed: float = 30.0`; `lane_change_ticks: int = 10`; `dodge_ticks: int = 16`; `dodge_invincible_to: int = 11`; `dodge_speed: float = 18.0`; `figure_color: Color`; and `apply(fighter: Fighter) -> void`, which sets all of them on the fighter. Jeanne's file holds today's values, `taunts = true`, and the fifteen moves of `PocStage._player_moves` in the same order.
- `Fighter.mana_regen_every: int = 0` exists and does nothing until piece 3.
- `Roster.ALL: Array[CharacterData]` (Jeanne alone for now), `Roster.by_id(id: StringName) -> CharacterData` (Jeanne for an unknown id), `Roster.first_free(taken: Array[CharacterData]) -> CharacterData` (Jeanne when all are taken).
- `PocStage.seat_characters: Array[CharacterData]` (static, beside `seat_devices`, same length); `PocStage.character_of(player: int) -> CharacterData`.
- `PocStage._add_player(input, fighter, index, start_x, start_lane, character: CharacterData)`; `join(input, character = null)` picks `Roster.first_free` when null.
- `Replay.characters: Dictionary[int, String]` (player to character id), written under `"characters"`, absent in old files; `VERSION` stays 1. Playing, a player's character comes from it.
- The figure: `view.body_color` is the character's `figure_color` leaned to the player's colour by `SKIN_TINT` when another player has the same character; the tag and bars keep the player's colour. A character with no skin folder is the plain figure.

**The select:**
- A press of any button on a device nobody holds seats it (1, 2, 3 in order; one seat only when `PocStage.mode` is the boss fight). The joining press does nothing else. A device already leaning or held when the screen opens must come to rest first (Review focus 1).
- Each seat has a cursor (a frame in the player's colour with `P1` to `P3`; two on a cell sit side by side), moved and confirmed by its own device only; confirm on an unlit cell shakes it. Back on a confirmed seat takes the pick back; back on an unconfirmed seat leaves it; when no seat is left, the menu.
- When every seat has confirmed (at least one): `seat_devices` and `seat_characters` are set and the stage starts. Seats named this way are in the fight from its first tick.
- Help line: "Any button joins. Move, then Enter, Space, J or (A) to pick. Esc or (B): back."

- [ ] **Step 1:** failing test `tests/character_per_player_test.gd`: Jeanne's data equals what the stage gave before (the fifteen move ids in order, 100/100/100, taunts); a stage with `seat_characters` of two test characters made in the test (different `walk_speed`, one move each, no skin) builds two fighters with those numbers and moves, the second not taunting; a mid-fight join gets `Roster.first_free`; a recorded session's `characters` round-trips through `to_text`/`from_text` and a file without the key loads as Jeanne; the spell prompt shows nothing for a character without the prompted moves.
- [ ] **Step 2:** run it, expect a parse failure on `seat_characters`.
- [ ] **Step 3:** `CharacterData` fields and `apply`, Jeanne's file, `Roster`.
- [ ] **Step 4:** the stage builds from characters; prompts and lessons guard on the character's moves; the replay carries characters.
- [ ] **Step 5:** the select as above; rewrite `tests/character_select_test.gd` and the select's part of `tests/pad_in_menus_test.gd` for seats (two made-up pads join, pick the same cell, both confirm, the stage is asked for with two seats; back twice returns to the menu; the boss fight seats one).
- [ ] **Step 6:** the move preview tool: a character is picked (Jeanne first, `Roster.ALL`), its moves are listed from its `moves`, its fighter is built with `apply`. Update `tests/move_preview_test.gd`.
- [ ] **Step 7:** `scripts/test.sh`; the replays match unblessed. Commit.

### Piece 3 (#238): the caster

**Files:** create `data/characters/caster.tres`, `data/moves/caster/{bolt,repel,blast,storm,heal,tempest}.tres`, `tests/caster_test.gd`; modify `systems/combat/hit_box.gd`, `systems/combat/combat.gd`, `systems/combat/move.gd`, `systems/combat/projectiles.gd`, `scenes/fighter/fighter.gd`, `systems/replay/state_hash.gd`, `systems/characters/roster.gd`, `scenes/levels/poc_stage/poc_stage.gd` (`_starting_mana`), the select's second cell.

**Interfaces produced:**
- `HitBox.heals: bool = false`: the hit lands on bodies of its sender's team, the sender included, that are not `DEAD`; it adds `damage` to `health` up to `max_health`, and gives no stun, freeze, push, launch, combo count or shake. (Piece 5 adds the downed.)
- `Fighter.mana_regen_every` takes effect: one point every that many ticks while the fighter is not `DEAD`, up to `max_mana`. Its counter is hashed only when `mana_regen_every > 0`.
- `Move.projectile_step: float = 0.0`: the nth projectile of a move (0 first) leaves `n * projectile_step` pixels further the way the fighter faces.
- `_starting_mana` gives `max_mana` to a character with `starts_full`.
- Move ids: `caster_bolt`, `caster_repel`, `caster_blast`, `caster_storm`, `caster_heal`, `caster_tempest`. The four spells have a cancel window over their wind-up (`on_hit_only = false`) into `caster_repel`.
- Numbers: the spec's table and line of numbers. `figure_color` violet, `display_name = "Caster"`, `playable = true`, second in `Roster.ALL`.

- [ ] Tests first (`tests/caster_test.gd`): the blast hits a body in the air and the lanes beside, not the far lane from a side lane; 60 damage; costs 35 as it leaves and nothing when cut into repel during the wind-up; the storm's five bursts land 170 pixels apart from 250 ahead; the heal gives 35 to an ally and to the caster, never over the maximum, nothing to an enemy; mana refills one point every 5 ticks and starts full in the melee; two casters each keep their own refill (Review focus 5); a solo Jeanne stage hashes the same as before the piece for 600 ticks of a scripted fight.
- [ ] Implement, run `scripts/test.sh`, run `godot --path . -s scenes/stress_test/stage_draw_bench.gd -- 48` with three players casting if the bench can take players (else note it for the main session). Commit.

### Piece 4 (#239): the fast one

**Files:** create `data/characters/striker.tres`, `data/moves/striker/{light_1,light_2,light_3,light_4,heavy,dash_light,air_light,pierce,frenzy}.tres`, `tests/striker_test.gd`; modify `systems/combat/hit_box.gd`, `systems/combat/combat.gd`, `systems/combat/move.gd`, `scenes/fighter/fighter.gd`, `scenes/fighter/fighter_view.gd`, `systems/enemies/crowd_director.gd`, `systems/characters/character_data.gd`, `systems/replay/state_hash.gd`, `systems/characters/roster.gd`, the select's third cell.

**Interfaces produced:**
- `HitBox.max_targets: int = 0`: over 0, the box lands on that many targets at most, the nearest to the attacker along the lane first.
- `CharacterData.dash_hit: HitBox` and `Fighter.dash_hit: HitBox` (null for none), `Fighter.passing() -> bool`: true in a dash's invincible ticks when `dash_hit` is set. While passing, the fighter is no wall to the crowd (`CrowdDirector` holds nobody at it) and each enemy it overlaps in its lane takes `dash_hit` once a dash, credited to the fighter.
- `Move.buff_ticks: int = 0`, `Move.buff_damage: float = 1.0`, `Move.buff_speed: float = 1.0`, started on the move's first frame; `Fighter.buff_left: int`, `Fighter.buff_damage: float`, `Fighter.buff_speed: float`. While `buff_left > 0` the fighter's hits (boxes, projectiles and `dash_hit`) do `damage * buff_damage` rounded, and walk, run and dash speeds are multiplied by `buff_speed`. Hashed only while `buff_left > 0`. `FighterView` draws a glow while it lasts.
- Move ids prefixed `striker_`. Numbers: the spec's table and line. `figure_color` a colour that is none of the players' three nor the tell's red, `display_name = "Striker"`, third in `Roster.ALL`.

- [ ] Tests first (`tests/striker_test.gd`): the heavy hits one of two stacked bodies, the nearer; the string's boxes two of three; a dash through three small fry in a lane ends on their far side, each hit once for 12, and a second dash back hits them again; a Jeanne dash is still held by the same three; the pierce does 90 and breaks a shield from the front, the heavy (36) is held by it; frenzy multiplies a light's damage by 1.6 and the walk by 1.3 for 480 ticks and then stops; two strikers keep separate buffs (Review focus 5); the solo Jeanne hash check as in piece 3.
- [ ] Implement, `scripts/test.sh`, commit.

### Piece 5 (#240): raising the downed

**Files:** create `tests/raise_test.gd`; modify `scenes/fighter/fighter.gd`, `scenes/levels/poc_stage/poc_stage.gd`, `systems/log/run_log.gd`, `systems/replay/state_hash.gd` or the stage's `state_hash`.

**Interfaces produced:**
- `Fighter.raise_up(health: int) -> void`: from `DEAD` only; to the get-up with that much health (at least 1), unhittable until standing as any get-up is.
- `PocStage.RAISE_REACH: float = 90.0`, `RAISE_TICKS: int = 120`, `RAISE_HEALTH_TENTHS: int = 3`; `PocStage.raise_progress(player: int) -> int`.
- Each tick, for each downed player while the fight is not over: a living ally in the same lane within reach, on its feet, holding guard, who took no unblocked hit this tick, adds one tick; no such ally sets it to 0; at `RAISE_TICKS` the player is raised at three tenths. When an arena is cleared, every downed player is raised the same way. Progress is hashed only when over 0.
- A ring over the downed fills with progress; "Hold guard" in the ally's prompt style shows over them while a living ally is in reach and not holding it. `run_log.raise(tick, player, by, how)` with `how` one of `"guard"`, `"arena"`, `"heal"`.

- [ ] Tests first (`tests/raise_test.gd`): two scripted players, one killed; the other holds guard beside for 119 ticks (still down), 120 (getting up, 30 health); letting go at 60 starts over; an unblocked hit on the ally starts over and a blocked one does not; out of reach or another lane does nothing; an arena's clear raises; Review focus 4; a solo run's hash is unchanged.
- [ ] Implement, `scripts/test.sh`, commit.

### Piece 6 (#241): waves that grow

**Files:** create `tests/waves_grow_test.gd`; modify `scenes/levels/wave_data.gd`, `scenes/levels/poc_stage/poc_stage.gd` (`_spawn_level_wave`, `spawn_wave`, `_log_wave`), `systems/enemies/crowd_director.gd` only if it has no way to say how many bodies the pool has free.

**Interfaces produced:**
- `WaveData.grown(factor: float) -> WaveData`: the same kinds, each count times `factor` rounded to the nearest whole (a half rounds up); `factor` 1 returns the wave itself.
- `PocStage.WAVE_FACTORS: Array[float] = [1.0, 1.5, 2.0]` and `wave_factor() -> float` by `players.size()`.
- `_spawn_level_wave` grows a level's wave before it is logged and sent; `spawn_wave` sends no more than the pool has free. The sandbox's F6 wave and a plain count are not grown.

- [ ] Tests first: `grown` on the level's six waves at 1.5 and 2 (10, 12, 12, 15, 14, 20 become 15, 18, 18, 23 or the sum of rounded kinds, 21, 30, and 20, 24, 24, 30, 28, 40: assert per kind, not the total); one player sends the wave as written; three players and a wave of 40 with 44 free spawn 40, with 30 free spawn 30; the log's wave line has the grown counts; a player joining after a wave was sent changes only the next.
- [ ] Implement, `scripts/test.sh`, the replays unblessed, commit.

### After the stack

- [ ] Stack 3 to 6 in order, resolving overlaps (`hit_box.gd`, `combat.gd`, `fighter.gd`, `state_hash.gd`, `roster.gd`, `poc_stage.gd`); on `code/240-raise-downed`, a healing hit that reaches a `DEAD` ally calls `raise_up(hit.damage)` and logs `"heal"`, with its test.
- [ ] `scripts/test.sh` on each branch; `stage_draw_bench` with three players and 48 enemies on the last.
- [ ] Play the level headless with three scripted players as the three characters to its results, and capture a frame of the select and of a fight for Ben.
- [ ] A fresh reviewer reads the whole stack against the spec; fix what it finds on the branch it belongs to.
- [ ] `docs/STATUS.md` on a `docs/` branch on top; ask Ben before any push, pull request, merge or build.
