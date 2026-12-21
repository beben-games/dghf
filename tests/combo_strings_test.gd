extends SceneTree
## Checks the combo strings (issue #142, docs/design/2026-12-20-combo-strings.md): a
## follow-up only starts from the move before it, a move can end its string, a hit can
## push away from its attacker, and with those the third light: light, light, light
## floors what stands in front of the fighter and behind, beside light, light, heavy.
## Run: godot --headless --path . -s tests/combo_strings_test.gd --quit-after 8000
## Exits with 1 if any check fails.

const LANES: PackedFloat32Array = [760.0, 880.0, 1000.0]
const SCALES: PackedFloat32Array = [1.0, 1.0, 1.0]
const A: int = Buttons.LIGHT
const H: int = Buttons.HEAVY
const G: int = Buttons.GUARD
const R: int = Buttons.RIGHT
const D: int = Buttons.DOWN
const U: int = Buttons.UP
const X: int = Buttons.DODGE
const Q: int = Buttons.LANE_UP
const S: int = Buttons.SPECIAL

var _failures: int = 0
var _combat: Combat
var _projectiles: Projectiles
var _made: Array[Body] = []
## The buttons each fighter made here holds: a test sets the mask tick by tick.
var _hands: Dictionary[Fighter, InputSource.Held] = {}


func _initialize() -> void:
	_test_a_follow_up_does_not_follow_itself()
	_test_a_hit_behind_pushes_backward()
	_test_a_tie_pushes_the_way_the_attacker_faces()
	_test_a_guard_behind_reads_the_hit_from_its_side()
	_test_the_impact_behind_is_drawn_on_the_side_the_attacker_sees()
	_test_an_ender_refuses_a_light_a_heavy_and_walking_off()
	_test_an_ender_allows_a_dash_a_hop_and_a_jump()
	_test_an_ender_allows_a_listed_spell()
	_test_a_spell_she_cannot_pay_for_falls_back_through_the_window()
	_test_a_landed_light_still_frees_into_a_heavy()
	_test_light_light_light()
	_test_light_light_heavy()
	_test_the_third_light_hits_behind()
	_test_one_hit_a_body()
	_test_the_third_light_pays_no_mana()
	_test_a_missed_third_light_commits()
	_test_a_blocked_third_light_commits()
	_test_mashing_light_at_a_wall_ends()
	_test_the_string_holds_with_a_direction_held()
	_test_a_fresh_direction_still_walks_off()
	_test_mashing_light_with_forward_held_ends()
	_test_the_third_light_does_not_bowl_the_lane()
	_free_all()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _free_all() -> void:
	for body in _made:
		body.free()
	_made.clear()
	_hands.clear()
	if _projectiles != null:
		_projectiles.free()
	_projectiles = null
	_combat = null


## Starts a new fight with nobody in it.
func _clear() -> void:
	_free_all()
	_projectiles = Projectiles.new()
	_combat = Combat.new()
	_combat.projectiles = _projectiles


func _normals() -> Array[Move]:
	return [load("res://data/moves/poc/light_2.tres"), load("res://data/moves/poc/light.tres"), load("res://data/moves/poc/heavy.tres")]


## A fighter at `x` on the middle lane with `moves`, whose buttons the test holds.
func _fighter(x: float, team: int, moves: Array[Move]) -> Fighter:
	var fighter := Fighter.new()
	fighter.team = team
	fighter.bounds = Vector2(120.0, 1800.0)
	fighter.moves = moves
	fighter.projectiles = _projectiles
	var hands := InputSource.Held.new(0)
	fighter.setup(PlayerInput.new(team, hands), LANES, 1, x)
	_hands[fighter] = hands
	_combat.fighters.append(fighter)
	_made.append(fighter)
	return fighter


## A body that stands still at `x` with its back to a wall there, and health to spare.
func _dummy(x: float, health: int = 2000) -> Fighter:
	var dummy := _fighter(x, 2, [])
	dummy.facing = -1
	dummy.bounds = Vector2(120.0, x)
	dummy.max_health = health
	dummy.health = health
	return dummy


## One tick of the stage: everything moves, then hits are resolved.
func _tick() -> void:
	for body in _combat.fighters:
		body.tick()
	_projectiles.tick(_combat.fighters)
	_combat.resolve()


## Runs `ticks` with `fighter` pressing `button` on every tick `wants` says so (a press is
## one tick down, then up), and returns the ids of the moves it started, in order.
func _drive(fighter: Fighter, button: int, ticks: int, wants: Callable) -> Array[StringName]:
	return _drive_buttons(fighter, ticks, func(tick: int) -> int: return button if wants.call(tick) else 0)


## The same, `press` giving the buttons to press on a tick, or 0.
func _drive_buttons(fighter: Fighter, ticks: int, press: Callable) -> Array[StringName]:
	var started: Array[StringName] = []
	var last: Move = fighter.move
	var last_frame: int = fighter.move_frame
	for tick in ticks:
		_hands[fighter].mask = press.call(tick) if _hands[fighter].mask == 0 else 0
		_tick()
		if fighter.move != null and (fighter.move != last or fighter.move_frame < last_frame):
			started.append(fighter.move.id)
		last = fighter.move
		last_frame = fighter.move_frame
	_hands[fighter].mask = 0
	return started


## Runs one tick for each of `masks`, `fighter` holding that tick's buttons, then lets go.
func _feed(fighter: Fighter, masks: Array) -> void:
	for mask: int in masks:
		_hands[fighter].mask = mask
		_tick()
	_hands[fighter].mask = 0


func _repeat(mask: int, ticks: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(ticks)
	out.fill(mask)
	return out


func _move_id(fighter: Fighter) -> StringName:
	return fighter.move.id if fighter.move != null else &"nothing"


func _state(body: Body) -> String:
	return Body.STATE_NAMES[body.state]


## A `press` for _drive_buttons: the first of `buttons` on tick 0, then the next for each swing that has landed.
func _a_string(fighter: Fighter, buttons: Array[int]) -> Callable:
	var landed: Callable = _once_a_landed_swing(fighter, buttons.size())
	var next: Array[int] = [0]
	return func(tick: int) -> int:
		if not landed.call(tick):
			return 0
		next[0] += 1
		return buttons[next[0] - 1]


## The moves every player has in the stage, in the stage's order.
func _player_moves() -> Array[Move]:
	var stage := PocStage.new()
	var moves: Array[Move] = stage._player_moves.duplicate()
	stage.free()
	return moves


## Runs until `body` is in `state`, for `most` ticks at the longest. True when it got there.
func _until(body: Body, state: Body.State, most: int = 200) -> bool:
	for tick in most:
		if body.state == state:
			return true
		_tick()
	return body.state == state


## A `wants` for _drive: a press on tick 0, then one for each swing that has landed, `presses` in all.
func _once_a_landed_swing(fighter: Fighter, presses: int) -> Callable:
	var state: Dictionary = {"left": presses, "answered": null, "frame": -1}
	return func(tick: int) -> bool:
		if state["left"] <= 0:
			return false
		var fresh: bool = fighter.move != state["answered"] or fighter.move_frame < state["frame"]
		state["frame"] = fighter.move_frame
		if tick == 0 or (fighter.swing_landed and fresh and fighter.move != null):
			state["answered"] = fighter.move
			state["left"] -= 1
			return true
		return false


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


## Rule 1. Today's loop of issue #112: the second light landed, light pressed again.
func _test_a_follow_up_does_not_follow_itself() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, _normals())
	_dummy(800.0)
	var started := _drive(attacker, A, 90, _once_a_landed_swing(attacker, 3))
	_check(started.size() == 3 and started[0] == &"light" and started[1] == &"light_2", "light, then the second light from the first one's window (%s)" % [started])
	_check(started.size() == 3 and started[2] != &"light_2", "the second light does not follow itself on a third press (%s)" % [started])


## A light whose box reaches as far behind the fighter as in front, pushing away from it or not.
func _round_light(away: bool) -> Move:
	var move: Move = load("res://data/moves/poc/light.tres").duplicate(true)
	move.id = &"round"
	move.hit_boxes[0].rect = Rect2(-265.0, -210.0, 530.0, 210.0)
	move.hit_boxes[0].away = away
	return move


## Rule 3. A body behind the attacker is pushed backward, not through the attacker.
func _test_a_hit_behind_pushes_backward() -> void:
	_clear()
	var attacker := _fighter(900.0, 1, [_round_light(true)])
	var behind := _fighter(760.0, 2, [])
	var in_front := _fighter(1040.0, 2, [])
	_drive(attacker, A, 40, func(tick: int) -> bool: return tick == 0)
	_check(behind.combo_hits == 1 and behind.x < 760.0, "a hit that pushes away sends a body behind the attacker backward (x %.0f)" % behind.x)
	_check(in_front.combo_hits == 1 and in_front.x > 1040.0, "and a body in front forward (x %.0f)" % in_front.x)
	_clear()
	attacker = _fighter(900.0, 1, [_round_light(false)])
	behind = _fighter(760.0, 2, [])
	_drive(attacker, A, 40, func(tick: int) -> bool: return tick == 0)
	_check(behind.combo_hits == 1 and behind.x > 760.0, "any other hit still pushes the way the attacker faces (x %.0f)" % behind.x)


func _test_a_tie_pushes_the_way_the_attacker_faces() -> void:
	_clear()
	var attacker := _fighter(900.0, 1, [])
	var target := _fighter(900.0, 2, [])
	var box := HitBox.new()
	box.away = true
	attacker.facing = 1
	_check(Combat.push_direction(attacker, target, box) == 1, "a body on the attacker's own x is pushed the way the attacker faces")
	attacker.facing = -1
	_check(Combat.push_direction(attacker, target, box) == -1, "whichever way that is")
	target.x = 899.0
	attacker.facing = 1
	_check(Combat.push_direction(attacker, target, box) == -1, "a body a pixel behind is pushed backward")
	box.away = false
	_check(Combat.push_direction(attacker, target, box) == 1, "and forward by a hit that does not push away")


## A guard stops what comes at its front. Behind the attacker, the guard faces the attacker.
func _test_a_guard_behind_reads_the_hit_from_its_side() -> void:
	_clear()
	var attacker := _fighter(900.0, 1, [_round_light(true)])
	var blocker := _fighter(760.0, 2, [])
	blocker.facing = 1
	_hands[blocker].mask = G
	var health: int = blocker.health
	_tick()
	_hands[attacker].mask = A
	for tick in 30:
		_tick()
		_hands[attacker].mask = 0
	_check(blocker.combo_hits == 0 and blocker.health == health, "a guard behind the attacker, facing it, stops a hit that pushes away")
	_check(not attacker.swing_landed and not attacker.swing_targets.is_empty(), "which has touched and not landed")


## The impact of a hit is drawn on the half of the target that faces the attacker
## (issue #104). For a body behind the attacker that is the half toward the attacker's back.
func _test_the_impact_behind_is_drawn_on_the_side_the_attacker_sees() -> void:
	_clear()
	var attacker := _fighter(900.0, 1, [])
	var behind := _fighter(760.0, 2, [])
	var box := HitBox.new()
	box.rect = Rect2(-200.0, -210.0, 160.0, 210.0)
	box.impact = Vector2(-180.0, -120.0)
	box.away = true
	var hurt: Rect2 = behind.hurt_rect()
	var at: Vector2 = Combat.impact_point(attacker, box, hurt)
	_check(at.x >= hurt.get_center().x and at.x <= hurt.end.x, "the impact on a body behind is on its half toward the attacker (x %.0f, body %.0f to %.0f)" % [at.x, hurt.position.x, hurt.end.x])


## A light that ends its string: once it has touched, its one window lets `into` follow.
func _ender(into: Array[StringName]) -> Move:
	var move: Move = load("res://data/moves/poc/light.tres").duplicate(true)
	move.id = &"ender"
	move.ends_string = true
	var window := CancelWindow.new()
	window.first_frame = 8
	window.last_frame = 20
	window.into = into
	move.cancels = [window]
	return move


## An attacker at 620 whose light is an ender, with the fireballs, and a body at 800 it
## reaches on tick 9. The hit freezes it for 5 ticks, so it acts again on tick 15.
func _ender_lands(into: Array[StringName]) -> Fighter:
	_clear()
	var attacker := _fighter(620.0, 1, [
		load("res://data/moves/poc/fireball_heavy.tres"), load("res://data/moves/poc/fireball.tres"),
		_ender(into), load("res://data/moves/poc/heavy.tres"),
	])
	_dummy(800.0)
	return attacker


const SPELLS: Array[StringName] = [&"jump", &"fireball", &"fireball_heavy"]


## Rule 2. A landed ender frees movement, not another normal: mashing never becomes a stream.
func _test_an_ender_refuses_a_light_a_heavy_and_walking_off() -> void:
	var attacker := _ender_lands(SPELLS)
	_feed(attacker, [A] + _repeat(0, 15) + [A] + _repeat(0, 3))
	_check(attacker.swing_landed and _move_id(attacker) == &"ender" and attacker.move_frame > 8, "a landed ender does not start again on a press of light (%s, frame %d)" % [_move_id(attacker), attacker.move_frame])
	attacker = _ender_lands(SPELLS)
	_feed(attacker, [A] + _repeat(0, 15) + [H] + _repeat(0, 3))
	_check(_move_id(attacker) == &"ender", "nor a heavy (%s)" % _move_id(attacker))
	attacker = _ender_lands(SPELLS)
	_feed(attacker, [A] + _repeat(0, 15) + _repeat(R, 4))
	_check(_move_id(attacker) == &"ender" and attacker.state == Fighter.State.ATTACK, "nor walking off, from which a light would start at once (%s)" % _state(attacker))
	_feed(attacker, _repeat(0, 20) + [A])
	_check(_move_id(attacker) == &"ender" and attacker.move_frame == 0, "once it has played out, light starts it again")


func _test_an_ender_allows_a_dash_a_hop_and_a_jump() -> void:
	var attacker := _ender_lands(SPELLS)
	_feed(attacker, [A] + _repeat(0, 15) + [X | R])
	_check(attacker.state == Fighter.State.DODGE, "a landed ender frees the dash (%s)" % _state(attacker))
	attacker = _ender_lands(SPELLS)
	_feed(attacker, [A] + _repeat(0, 15) + [Q])
	_check(attacker.state == Fighter.State.LANE_CHANGE, "and the hop (%s)" % _state(attacker))
	attacker = _ender_lands(SPELLS)
	_feed(attacker, [A] + _repeat(0, 15) + _repeat(U, 2))
	_check(attacker.state == Fighter.State.JUMP, "and the jump (%s)" % _state(attacker))


func _test_an_ender_allows_a_listed_spell() -> void:
	var attacker := _ender_lands(SPELLS)
	_feed(attacker, [A] + _repeat(0, 15) + [S] + [0])
	_check(_move_id(attacker) == &"fireball", "a landed ender cancels into a spell its window lists (%s)" % _move_id(attacker))
	attacker = _ender_lands([&"jump"])
	_feed(attacker, [A] + _repeat(0, 15) + [S] + [0])
	_check(_move_id(attacker) == &"ender", "and into no spell it does not list (%s)" % _move_id(attacker))


## The heavy fireball costs 30. With an empty bar its light form comes out, if the window lists that too.
func _test_a_spell_she_cannot_pay_for_falls_back_through_the_window() -> void:
	var motion: Array[int] = [D, D | R, R, R | H, 0]
	var attacker := _ender_lands(SPELLS)
	attacker.max_mana = 100
	attacker.mana = 0
	_feed(attacker, [A] + _repeat(0, 15) + motion)
	_check(_move_id(attacker) == &"fireball", "a heavy spell she can't pay for comes out of an ender as its light form (%s)" % _move_id(attacker))
	attacker = _ender_lands([&"jump", &"fireball_heavy"])
	attacker.max_mana = 100
	attacker.mana = 0
	_feed(attacker, [A] + _repeat(0, 15) + motion)
	_check(_move_id(attacker) == &"ender", "but not when the window leaves the light form out (%s)" % _move_id(attacker))


## Issue #80 holds for every other move: a landed light frees a heavy after its window has closed.
func _test_a_landed_light_still_frees_into_a_heavy() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, _normals())
	_dummy(800.0)
	_feed(attacker, [A] + _repeat(0, 26) + [H] + [0])
	_check(_move_id(attacker) == &"heavy", "a landed light still frees a heavy outside its window (%s)" % _move_id(attacker))


## The strings, with the moves every player has. The attacker stands at 620, a body at 800.
func _test_light_light_light() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, _player_moves())
	var target := _dummy(800.0)
	var started := _drive_buttons(attacker, 70, _a_string(attacker, [A, A, A]))
	_check(started == [&"light", &"light_2", &"light_3"], "light, light, light is the two lights and the third (%s)" % [started])
	_check(target.combo_hits == 3 and target.combo_damage == 36, "three hits, 10, 12 and 14 (%d hits, %d damage)" % [target.combo_hits, target.combo_damage])
	_check(_until(target, Body.State.KNOCKDOWN), "and the body ends on the floor (%s)" % _state(target))


func _test_light_light_heavy() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, _player_moves())
	var target := _dummy(800.0)
	var started := _drive_buttons(attacker, 60, _a_string(attacker, [A, A, H]))
	_check(started == [&"light", &"light_2", &"heavy"], "light, light, heavy is the two lights and the launcher (%s)" % [started])
	_check(target.state == Body.State.LAUNCHED and target.height > 60.0, "and the body is in the air (%s, height %.0f)" % [_state(target), target.height])


## A second body stands behind the attacker when the third light comes out.
func _test_the_third_light_hits_behind() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, _player_moves())
	_dummy(800.0)
	var behind := _fighter(530.0, 2, [])
	behind.max_health = 2000
	behind.health = 2000
	_drive_buttons(attacker, 70, _a_string(attacker, [A, A, A]))
	_check(behind.hits_taken == 1 and behind.combo_damage == 14, "the third light hits a body behind her, once (%d hits, %d damage, she is at %.0f)" % [behind.combo_hits, behind.combo_damage, attacker.x])
	_check(behind.x < 530.0, "and pushes it backward (x %.0f)" % behind.x)
	_check(_until(behind, Body.State.KNOCKDOWN), "onto the floor (%s)" % _state(behind))


## A body pinned where both boxes of the third light reach it takes it once.
func _test_one_hit_a_body() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, _player_moves())
	var pinned := _dummy(620.0)
	pinned.bounds = Vector2(620.0, 620.0)
	_drive_buttons(attacker, 70, _a_string(attacker, [A, A, A]))
	var third: Move = load("res://data/moves/poc/light_3.tres")
	var hurt: Rect2 = pinned.hurt_rect()
	var both: bool = attacker.hit_rect(third.hit_boxes[0]).intersects(hurt) and attacker.hit_rect(third.hit_boxes[1]).intersects(hurt)
	_check(both, "the body stands where both boxes reach (she is at %.0f)" % attacker.x)
	_check(pinned.combo_damage == 36, "and is hit once by the third light: 10, 12, 14 (got %d)" % pinned.combo_damage)


func _test_the_third_light_pays_no_mana() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, _player_moves())
	attacker.max_mana = 100
	attacker.mana = 0
	_dummy(800.0)
	_drive_buttons(attacker, 70, _a_string(attacker, [A, A, A]))
	_check(attacker.mana == 16, "the string pays for its two lights and nothing for the third (%d)" % attacker.mana)


## The body is gone when the third light comes out, so it swings at nobody: a whiff commits.
func _test_a_missed_third_light_commits() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, _player_moves())
	var target := _dummy(800.0)
	var string: Callable = _a_string(attacker, [A, A, A])
	var started := _drive_buttons(attacker, 44, func(tick: int) -> int:
		if _move_id(attacker) == &"light_3":
			_combat.fighters.erase(target)
		return string.call(tick))
	_check(started == [&"light", &"light_2", &"light_3"] and not attacker.swing_landed, "the third light comes out at nobody (%s)" % [started])
	var frame: int = attacker.move_frame
	_feed(attacker, [X | R, 0, A, 0, H, 0])
	_check(_move_id(attacker) == &"light_3" and attacker.move_frame > frame, "and neither a dash, a light nor a heavy cuts it short (%s, %s)" % [_move_id(attacker), _state(attacker)])
	_feed(attacker, _repeat(0, 36))
	_check(attacker.state == Fighter.State.IDLE, "it plays out (%s)" % _state(attacker))


func _test_a_blocked_third_light_commits() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, _player_moves())
	var blocker := _dummy(800.0)
	_hands[blocker].mask = G
	_tick()
	var started: Array[StringName] = []
	for press in 3:
		_feed(attacker, [A] + _repeat(0, 13))
		started.append(_move_id(attacker))
	_check(started == [&"light", &"light_2", &"light_3"], "blocked lights still chain through their windows (%s)" % [started])
	_check(blocker.combo_hits == 0, "the guard holds")
	_feed(attacker, _repeat(0, 12) + [X | R, 0, A, 0])
	_check(not attacker.swing_targets.is_empty(), "the third light touches the guard")
	_check(_move_id(attacker) == &"light_3" and not attacker.swing_landed, "a blocked third light frees nothing (%s, %s)" % [_move_id(attacker), _state(attacker)])


## Issue #112: light pressed on a rhythm against a body with its back to a wall. Whatever
## the rhythm, the lights never hold it for more than the string's three hits.
func _test_mashing_light_at_a_wall_ends() -> void:
	for every in range(1, 16):
		_clear()
		var attacker := _fighter(620.0, 1, _player_moves())
		var target := _dummy(800.0)
		var longest: Array[int] = [0]
		_drive(attacker, A, 600, func(tick: int) -> bool:
			longest[0] = maxi(longest[0], target.combo_hits)
			return tick % every == 0)
		_check(longest[0] <= 3 and target.hits_taken > 6, "light every %d ticks: no chain longer than the string (longest %d, %d hits in all)" % [every, longest[0], target.hits_taken])


## Runs `ticks` with `held` down throughout and light pressed on tick 0, then `delay` ticks
## after each swing lands, `presses` times in all. Returns the ids of the moves started.
func _lights_after_each_hit(fighter: Fighter, held: int, delay: int, presses: int, ticks: int) -> Array[StringName]:
	var started: Array[StringName] = []
	var last: Move = null
	var last_frame: int = 0
	var landed_at: int = -1
	var left: int = presses
	for tick in ticks:
		if fighter.swing_landed and landed_at < 0:
			landed_at = tick
		var press: bool = left > 0 and (tick == 0 or (landed_at >= 0 and tick == landed_at + delay))
		if press:
			left -= 1
		_hands[fighter].mask = held | (A if press else 0)
		_tick()
		if fighter.move != null and (fighter.move != last or fighter.move_frame < last_frame):
			started.append(fighter.move.id)
			landed_at = -1
		last = fighter.move
		last_frame = fighter.move_frame
	_hands[fighter].mask = 0
	return started


## The review's finding: a player holds toward the enemy while pressing light. Walking off a
## landed hit (issue #80) must not end the string under a held stick.
func _test_the_string_holds_with_a_direction_held() -> void:
	for delay: int in [0, 4, 6, 9, 11]:
		_clear()
		var attacker := _fighter(620.0, 1, _player_moves())
		_dummy(800.0)
		var started := _lights_after_each_hit(attacker, R, delay, 3, 90)
		_check(started == [&"light", &"light_2", &"light_3"], "forward held, light %d ticks after each hit: still light, light, light (%s)" % [delay, started])


## Issue #80 stays: a direction pressed after the hit walks her off a landed light.
func _test_a_fresh_direction_still_walks_off() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, _player_moves())
	_dummy(800.0)
	_feed(attacker, [A] + _repeat(0, 15) + _repeat(R, 2))
	_check(attacker.state == Fighter.State.WALK, "a direction pressed after a landed light walks her off it (%s)" % _state(attacker))
	_clear()
	attacker = _fighter(620.0, 1, _player_moves())
	_dummy(800.0)
	_feed(attacker, [A | R] + _repeat(R, 30))
	_check(attacker.state == Fighter.State.WALK, "and a held one does once the light's window for the second light has closed (%s)" % _state(attacker))


func _test_mashing_light_with_forward_held_ends() -> void:
	for every in range(2, 19):
		_clear()
		var attacker := _fighter(620.0, 1, _player_moves())
		var target := _dummy(800.0)
		var longest: int = 0
		for tick in 600:
			_hands[attacker].mask = R | (A if tick % every == 0 else 0)
			_tick()
			longest = maxi(longest, target.combo_hits)
		_check(longest <= 3 and target.hits_taken >= 6, "forward held, light every %d ticks: no chain longer than the string (longest %d, %d hits in all)" % [every, longest, target.hits_taken])


## A body sent flying fast enough bowls over the bodies in its way (issue #63). The third
## light makes room where it reaches: it does not clear the lane beyond.
func _test_the_third_light_does_not_bowl_the_lane() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, _player_moves())
	var bodies: Array[Body] = []
	for x: float in [760.0, 520.0]:
		var near := _fighter(x, 2, [])
		near.max_health = 2000
		near.health = 2000
		bodies.append(near)
	for x: float in [1020.0, 1170.0, 270.0]:
		var far := CrowdBody.new()
		far.team = 2
		far.bounds = Vector2(120.0, 1800.0)
		far.revive(LANES, SCALES, 1, x, -1 if x > 620.0 else 1, load("res://data/enemies/small_fry.tres"))
		_combat.fighters.append(far)
		_made.append(far)
		bodies.append(far)
	_drive_buttons(attacker, 140, _a_string(attacker, [A, A, A]))
	_check(bodies[0].hits_taken == 3 and bodies[1].hits_taken == 1, "the bodies in reach are hit: three times in front, once behind (%d, %d)" % [bodies[0].hits_taken, bodies[1].hits_taken])
	_check(bodies[2].hits_taken == 0 and bodies[3].hits_taken == 0 and bodies[4].hits_taken == 0, "the bodies beyond its reach are not (%d, %d and %d hits)" % [bodies[2].hits_taken, bodies[3].hits_taken, bodies[4].hits_taken])
