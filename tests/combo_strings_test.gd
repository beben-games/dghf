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

var _failures: int = 0
var _combat: Combat
var _projectiles: Projectiles
var _made: Array[Body] = []
## The buttons each fighter made here holds: a test sets the mask tick by tick.
var _hands: Dictionary[Fighter, InputSource.Held] = {}


func _initialize() -> void:
	_test_a_follow_up_does_not_follow_itself()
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
