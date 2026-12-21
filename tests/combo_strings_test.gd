extends SceneTree
## Checks the combo strings (issue #142, docs/design/2026-12-20-combo-strings.md): a
## follow-up only starts from the move before it, a move can end its string, a hit can
## push away from its attacker, and with those the third light: light, light, light
## floors what stands in front of the fighter and behind, beside light, light, heavy.
## Run: godot --headless --path . -s tests/combo_strings_test.gd --quit-after 8000
## Exits with 1 if any check fails.

const LANES: PackedFloat32Array = [760.0, 880.0, 1000.0]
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
	var started: Array[StringName] = []
	var last: Move = fighter.move
	var last_frame: int = fighter.move_frame
	for tick in ticks:
		_hands[fighter].mask = button if _hands[fighter].mask == 0 and wants.call(tick) else 0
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
