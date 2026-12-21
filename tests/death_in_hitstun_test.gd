extends SceneTree
## Checks that the killing blow sends a body flying whatever it was doing (issue
## #113): a body killed while still reeling from the hit before used to stay on
## its feet at 0 health, and to be hit for as long as the chain went on.
## Run: godot --headless --path . -s tests/death_in_hitstun_test.gd
## Exits with 1 if any check fails.

const LANES: PackedFloat32Array = [760.0, 880.0, 1000.0]
const A: int = Buttons.LIGHT

var _failures: int = 0
var _combat: Combat
var _projectiles: Projectiles
var _made: Array[Fighter] = []


func _initialize() -> void:
	_test_a_killing_blow_on_a_standing_body()
	_test_a_killing_blow_in_hitstun()
	_test_a_hit_in_hitstun_that_does_not_kill()
	_test_a_killing_blow_in_the_air()
	_test_a_body_too_heavy_to_lift_still_flies_when_killed()
	_test_a_chain_at_a_wall_ends_with_the_death()
	_free_all()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _free_all() -> void:
	for fighter in _made:
		fighter.free()
	_made.clear()
	if _projectiles != null:
		_projectiles.free()
	_projectiles = null
	_combat = null


func _clear() -> void:
	_free_all()
	_projectiles = Projectiles.new()
	_combat = Combat.new()
	_combat.projectiles = _projectiles


## A fighter with the knight's ground moves and `health`; it receives `samples`, one per tick.
func _fighter(x: float, team: int, health: int, samples: Array = []) -> Fighter:
	var fighter := Fighter.new()
	fighter.team = team
	fighter.bounds = Vector2(120.0, 1800.0)
	fighter.max_health = health
	fighter.health = health
	fighter.moves = [
		load("res://data/moves/poc/light_2.tres"), load("res://data/moves/poc/light.tres"),
		load("res://data/moves/poc/heavy.tres"),
	]
	fighter.projectiles = _projectiles
	fighter.setup(PlayerInput.new(team, InputSource.Scripted.new(PackedInt32Array(samples))), LANES, 1, x)
	fighter.health = health
	_combat.fighters.append(fighter)
	_made.append(fighter)
	return fighter


func _run(ticks: int) -> void:
	for i in ticks:
		for fighter in _combat.fighters:
			fighter.tick()
		_projectiles.tick(_combat.fighters)
		_combat.resolve()


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


## A hit that pushes and does not launch, like a light.
func _jab(damage: int) -> HitBox:
	var hit := HitBox.new()
	hit.damage = damage
	hit.hitstun = 18
	hit.hitstop = 0
	hit.knockback = 6.0
	hit.launch = 0.0
	return hit


func _state(body: Body) -> String:
	return Body.STATE_NAMES[body.state]


func _test_a_killing_blow_on_a_standing_body() -> void:
	_clear()
	var target := _fighter(800.0, 2, 10)
	target.take_hit(_jab(10), 1)
	_check(target.state == Body.State.LAUNCHED and target.vertical_speed == target.death_launch, "a killing blow on a standing body sends it flying, as before (%s)" % _state(target))


func _test_a_killing_blow_in_hitstun() -> void:
	_clear()
	var target := _fighter(800.0, 2, 20)
	target.take_hit(_jab(10), 1)
	_check(target.state == Body.State.HITSTUN and not target.is_dying(), "the first jab leaves it reeling, alive")
	_run(5)
	target.take_hit(_jab(10), 1)
	_check(target.is_dying(), "the second kills it")
	_check(target.state == Body.State.LAUNCHED and target.vertical_speed == target.death_launch, "and sends it flying, though it was still reeling (%s)" % _state(target))
	_check(target.combo_hits == 2, "the two hits are one combo (%d)" % target.combo_hits)
	var ticks: int = 0
	while target.state != Body.State.DEAD and ticks < 300:
		_run(1)
		ticks += 1
	_check(target.state == Body.State.DEAD, "it lands, lies and is dead (after %d ticks, %s)" % [ticks, _state(target)])


func _test_a_hit_in_hitstun_that_does_not_kill() -> void:
	_clear()
	var target := _fighter(800.0, 2, 100)
	target.take_hit(_jab(10), 1)
	_run(5)
	target.take_hit(_jab(10), 1)
	_check(target.state == Body.State.HITSTUN and target.height == 0.0, "a hit in hitstun that does not kill keeps the body on its feet (%s)" % _state(target))


func _test_a_killing_blow_in_the_air() -> void:
	_clear()
	var target := _fighter(800.0, 2, 20)
	var launcher := _jab(10)
	launcher.launch = 20.0
	target.take_hit(launcher, 1)
	_run(5)
	target.take_hit(_jab(10), 1)
	_check(target.is_dying() and target.state == Body.State.LAUNCHED, "a killing blow on a launched body keeps it in the air")
	_check(target.vertical_speed == target.air_hit_pop and target.juggle_hits == 1, "with the pop of a juggle, not a second death launch (speed %.1f)" % target.vertical_speed)


func _test_a_body_too_heavy_to_lift_still_flies_when_killed() -> void:
	_clear()
	var target := _fighter(800.0, 2, 20)
	target.launch_resist = 30.0
	target.take_hit(_jab(10), 1)
	_run(5)
	target.take_hit(_jab(10), 1)
	_check(target.state == Body.State.LAUNCHED, "a boss that no hit lifts is still sent flying by the blow that kills it in hitstun (%s)" % _state(target))


## The loop of issue #112, with a target that can die: the chain must not outlive it.
## The attacker mashes light for the whole run, so nothing but the death ends it.
func _test_a_chain_at_a_wall_ends_with_the_death() -> void:
	_clear()
	var presses: Array[int] = []
	for i in 600:
		presses.append(A if i % 2 == 0 else 0)
	_fighter(1620.0, 1, 0, presses)
	var target := _fighter(1800.0, 2, 30)
	var reeling_at_zero: int = 0
	var died_on: int = -1
	var dead_on: int = -1
	var taken_at_death: int = 0
	for tick in 600:
		_run(1)
		if target.is_dying() and died_on < 0:
			died_on = tick
			taken_at_death = target.hits_taken
		if target.is_dying() and target.state == Body.State.HITSTUN:
			reeling_at_zero += 1
		if target.state == Body.State.DEAD:
			dead_on = tick
			break
	_check(died_on >= 0, "mashing light at a wall kills a body with 30 health")
	_check(reeling_at_zero == 0, "which never stands reeling at 0 health (%d ticks)" % reeling_at_zero)
	# The body can be juggled as it falls, like any launched body; the juggle ends by its own
	# growing gravity, and then nothing can hit it.
	_check(dead_on >= 0, "and is dead while the mashing goes on (%s after 600 ticks, %d hits after the killing blow)" % [_state(target), target.hits_taken - taken_at_death])
	if dead_on >= 0:
		_check(dead_on - died_on <= 240, "within four seconds of the killing blow (%d ticks, %d hits in the air)" % [dead_on - died_on, target.hits_taken - taken_at_death])
		var taken: int = target.hits_taken
		_run(120)
		_check(target.hits_taken == taken and target.state == Body.State.DEAD, "and takes no hit after that")
