extends SceneTree
## Checks what a blocked swing leaves its attacker (issue #105). A landed hit
## frees you and a whiff commits you (issue #80); a swing the target blocks has
## touched it, so it uses its one hit and keeps its move's own cancel windows,
## but it has not landed: no dash, hop, walk, jump or late move out of it. A
## guard, a shield from the front and a boss's string are checked, and that a
## blocked hit that leaves the bar low is still a block for the pay.
## Run: godot --headless --path . -s tests/blocked_swing_test.gd --quit-after 8000
## Exits with 1 if any check fails.

const LANES: PackedFloat32Array = [760.0, 880.0, 1000.0]
const SCALES: PackedFloat32Array = [1.0, 1.0, 1.0]
const R: int = Buttons.RIGHT
const U: int = Buttons.UP
const A: int = Buttons.LIGHT
const H: int = Buttons.HEAVY
const G: int = Buttons.GUARD
const X: int = Buttons.DODGE
const Q: int = Buttons.LANE_UP

var _failures: int = 0
var _combat: Combat
var _projectiles: Projectiles
var _made: Array[Body] = []


func _initialize() -> void:
	_test_a_clean_light_frees_the_attacker()
	_test_a_blocked_light_does_not_free_the_attacker()
	_test_a_blocked_light_keeps_its_cancel_windows()
	_test_a_whiff_commits()
	_test_one_clean_hit_among_blocks_frees()
	_test_a_guard_break_frees()
	_test_a_block_that_leaves_the_bar_low_is_still_a_block()
	_test_a_shield_from_the_front_is_a_block()
	_test_a_boss_string_on_a_guard()
	_free_all()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _free_all() -> void:
	for body in _made:
		body.free()
	_made.clear()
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


## A fighter with the knight's normals, fed `samples`, one per tick, then nothing.
func _fighter(x: float, team: int, samples: Array = []) -> Fighter:
	var fighter := Fighter.new()
	fighter.team = team
	fighter.bounds = Vector2(120.0, 1800.0)
	fighter.moves = [
		load("res://data/moves/poc/light_2.tres"), load("res://data/moves/poc/light.tres"),
		load("res://data/moves/poc/heavy.tres"),
		load("res://data/moves/poc/dash_light.tres"),
		load("res://data/moves/poc/dash_heavy.tres"),
	]
	fighter.projectiles = _projectiles
	fighter.setup(PlayerInput.new(team, InputSource.Scripted.new(PackedInt32Array(samples))), LANES, 1, x)
	_combat.fighters.append(fighter)
	_made.append(fighter)
	return fighter


## The attacker: at 620 facing right, so its light reaches a body at 800 on tick 9.
func _attacker(samples: Array) -> Fighter:
	return _fighter(620.0, 1, samples)


## A fighter at 800 holding its guard toward the attacker, with no bar unless given one.
func _blocker(bar: int = 0, guard: int = -1) -> Fighter:
	var blocker := _fighter(800.0, 2, _repeat(G, 400))
	blocker.facing = -1
	blocker.max_guard = bar
	blocker.guard = bar if guard < 0 else guard
	return blocker


## A shielded small fry at `x` facing `face`, standing still: nobody tells it to do anything.
func _shielded(x: float, face: int) -> CrowdBody:
	var body := CrowdBody.new()
	body.team = 2
	body.bounds = Vector2(120.0, 1800.0)
	body.revive(LANES, SCALES, 1, x, face, load("res://data/enemies/shielded.tres"))
	_combat.fighters.append(body)
	_made.append(body)
	return body


## One tick of the stage: everything moves, then hits are resolved.
func _run(ticks: int) -> void:
	for i in ticks:
		for body in _combat.fighters:
			body.tick()
		_projectiles.tick(_combat.fighters)
		_combat.resolve()


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _repeat(mask: int, ticks: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(ticks)
	out.fill(mask)
	return out


func _state(body: Body) -> String:
	return Body.STATE_NAMES[body.state]


func _move_id(fighter: Fighter) -> StringName:
	return fighter.move.id if fighter.move != null else &"nothing"


# The light's box is out on tick 9. A clean hit freezes the attacker for 5 ticks, so it
# acts again on tick 15; a blocked one for 2, so it acts again on tick 12. A press made
# during the freeze waits for it.


## A landed hit frees you (issue #80): the dash, a hop, a jump, walking off, or any
## move, at once and outside the light's own window.
func _test_a_clean_light_frees_the_attacker() -> void:
	_clear()
	var attacker := _attacker([A] + _repeat(0, 10) + [X | R])
	var target := _fighter(800.0, 2)
	_run(9)
	_check(target.combo_hits == 1 and attacker.hitstop == 5, "the light lands clean")
	_check(attacker.swing_landed, "and the swing knows it has landed")
	_run(6)
	_check(attacker.state == Fighter.State.DODGE, "a landed light frees the dash at once, on the first tick after the freeze (%s)" % _state(attacker))
	_run(2)
	_check(attacker.is_invincible(), "with its invincible ticks")
	_clear()
	attacker = _attacker([A] + _repeat(0, 10) + [Q])
	_fighter(800.0, 2)
	_run(15)
	_check(attacker.state == Fighter.State.LANE_CHANGE and attacker.lane == 0, "a landed light frees the hop at once (%s)" % _state(attacker))
	_clear()
	attacker = _attacker([A] + _repeat(0, 10) + _repeat(U, 6))
	_fighter(800.0, 2)
	_run(15)
	_check(attacker.state == Fighter.State.JUMP, "a landed light frees the jump, which is not in its windows (%s)" % _state(attacker))
	_clear()
	attacker = _attacker([A] + _repeat(0, 10) + _repeat(R, 8))
	_fighter(800.0, 2)
	_run(15)
	_check(attacker.state == Fighter.State.WALK, "a landed light frees walking off (%s)" % _state(attacker))
	# The light's window closes on its frame 20, tick 26 after a clean hit. A heavy pressed on tick 28 is outside it.
	_clear()
	attacker = _attacker([A] + _repeat(0, 26) + [H])
	_fighter(800.0, 2)
	_run(28)
	_check(_move_id(attacker) == &"heavy", "a landed light frees another move after its window has closed (%s)" % _move_id(attacker))


## The issue: a blocked swing must not free the attacker as a landed hit does.
func _test_a_blocked_light_does_not_free_the_attacker() -> void:
	_clear()
	var attacker := _attacker([A] + _repeat(0, 10) + [X | R])
	var blocker := _blocker()
	_run(9)
	_check(blocker.state == Fighter.State.BLOCK and blocker.combo_hits == 0 and attacker.hitstop == 2, "the light is blocked")
	_check(attacker.swing_targets.has(blocker), "the swing has touched the blocker: its one hit is used")
	_check(not attacker.swing_landed, "but it has not landed")
	_run(6)
	_check(attacker.state == Fighter.State.ATTACK and _move_id(attacker) == &"light", "a blocked light does not free the dash (%s)" % _state(attacker))
	_run(2)
	_check(not attacker.is_invincible(), "so no invincible ticks out of a blocked swing")
	_clear()
	attacker = _attacker([A] + _repeat(0, 10) + [Q])
	_blocker()
	_run(15)
	_check(attacker.state == Fighter.State.ATTACK and attacker.lane == 1, "a blocked light does not free the hop (%s, lane %d)" % [_state(attacker), attacker.lane])
	_clear()
	attacker = _attacker([A] + _repeat(0, 10) + _repeat(U, 6))
	_blocker()
	_run(15)
	_check(attacker.state == Fighter.State.ATTACK and attacker.height == 0.0, "a blocked light does not free the jump, which is not in its windows (%s)" % _state(attacker))
	_clear()
	attacker = _attacker([A] + _repeat(0, 10) + _repeat(R, 8))
	_blocker()
	_run(15)
	_check(attacker.state == Fighter.State.ATTACK, "a blocked light does not free walking off (%s)" % _state(attacker))
	# After a block the light's window closes on tick 24 (2 ticks of freeze). A heavy pressed on tick 25 is outside it.
	_clear()
	attacker = _attacker([A] + _repeat(0, 23) + [H])
	_blocker()
	_run(28)
	_check(_move_id(attacker) == &"light", "a blocked light does not free a move after its window has closed (%s)" % _move_id(attacker))


## What a blocked swing keeps: its move's own cancel windows, as before the free rule.
## Light, second light, heavy on a guard is still a string, each blocked in turn.
func _test_a_blocked_light_keeps_its_cancel_windows() -> void:
	_clear()
	var attacker := _attacker([A] + _repeat(0, 9) + [A] + _repeat(0, 8) + [H])
	var blocker := _blocker(300)
	_run(12)
	_check(_move_id(attacker) == &"light_2" and attacker.move_frame == 0, "a blocked light is still cut short by its follow-up, inside its window (%s)" % _move_id(attacker))
	_run(10)
	_check(_move_id(attacker) == &"heavy", "and the blocked second light by the heavy (%s)" % _move_id(attacker))
	_run(18)
	_check(blocker.state == Fighter.State.BLOCK and blocker.health == blocker.max_health and blocker.guard == 300 - 10 - 12 - 22, "all three are blocked and drain the bar (bar at %d, %s)" % [blocker.guard, _state(blocker)])
	_check(not attacker.swing_landed and _combat.combo_of(attacker) == 0, "and none of it counts as landed")
	# The heavy's own window lets a jump cut it short once it has touched: on a block too.
	_clear()
	attacker = _attacker([H] + _repeat(0, 14) + _repeat(U, 10))
	blocker = _blocker()
	_run(13)
	_check(blocker.state == Fighter.State.BLOCK and attacker.hitstop == 4, "the heavy is blocked")
	_run(5)
	_check(attacker.state == Fighter.State.JUMP, "a blocked heavy keeps the jump its own window lists (%s)" % _state(attacker))
	# But not the dash, which no window lists.
	_clear()
	attacker = _attacker([H] + _repeat(0, 14) + [X | R])
	_blocker()
	_run(20)
	_check(attacker.state == Fighter.State.ATTACK and _move_id(attacker) == &"heavy", "and nothing else: no dash out of a blocked heavy (%s)" % _state(attacker))


## A whiff commits you, as before.
func _test_a_whiff_commits() -> void:
	_clear()
	var attacker := _attacker([A] + _repeat(0, 10) + [X | R])
	_run(15)
	_check(attacker.swing_targets.is_empty() and not attacker.swing_landed, "a light that hits nothing has touched nobody")
	_check(attacker.state == Fighter.State.ATTACK, "a whiffed light does not free the dash (%s)" % _state(attacker))
	_clear()
	attacker = _attacker([A] + _repeat(0, 10) + [Q])
	_run(15)
	_check(attacker.state == Fighter.State.ATTACK and attacker.lane == 1, "nor the hop (%s)" % _state(attacker))
	_clear()
	attacker = _attacker([A] + _repeat(0, 9) + [A])
	_run(20)
	_check(_move_id(attacker) == &"light" and attacker.move_frame == 19, "nor its follow-up, even inside the window (%s)" % _move_id(attacker))
	_clear()
	attacker = _attacker([A] + _repeat(0, 21) + [H])
	_run(26)
	_check(_move_id(attacker) == &"light", "nor a move after the window has closed (%s)" % _move_id(attacker))


## One swing through a blocker and someone who takes it clean has landed.
func _test_one_clean_hit_among_blocks_frees() -> void:
	_clear()
	var attacker := _attacker([A] + _repeat(0, 10) + [X | R])
	var blocker := _blocker()
	var open := _fighter(820.0, 2)
	_run(9)
	_check(blocker.state == Fighter.State.BLOCK and open.combo_hits == 1, "one blocks, the other is hit")
	_run(6)
	_check(attacker.state == Fighter.State.DODGE, "a swing that landed on anyone frees the attacker (%s)" % _state(attacker))


## The hit that empties the bar is not a block: it lands in full, so it frees.
func _test_a_guard_break_frees() -> void:
	_clear()
	var attacker := _attacker([A] + _repeat(0, 10) + [X | R])
	var blocker := _blocker(100)
	_run(3)
	_check(blocker.state == Fighter.State.BLOCK, "the guard is up")
	blocker.guard = 10
	_run(6)
	_check(blocker.state == Fighter.State.LAUNCHED and blocker.just_broke, "the light breaks a guard that can't take it (%s)" % _state(blocker))
	_check(attacker.swing_landed, "which is a hit that landed")
	_run(6)
	_check(attacker.state == Fighter.State.DODGE, "so the break frees the attacker (%s)" % _state(attacker))


## A block that leaves the bar with less than the hit's damage is still a block:
## no pay, no combo count, nothing freed.
func _test_a_block_that_leaves_the_bar_low_is_still_a_block() -> void:
	_clear()
	var attacker := _attacker([H] + _repeat(0, 14) + [X | R])
	attacker.max_mana = 100
	attacker.mana = 0
	attacker.max_guard = 100
	attacker.guard = 50
	# 25 holds a heavy's 22 and is left with 3.
	var blocker := _blocker(100, 25)
	blocker.max_health = 100
	blocker.health = 100
	_run(13)
	_check(blocker.state == Fighter.State.BLOCK and blocker.health == 100 and blocker.guard == 3, "the heavy is blocked, leaving 3 (bar at %d, %s)" % [blocker.guard, _state(blocker)])
	_check(attacker.mana == 0 and attacker.guard == 50, "a blocked hit pays nothing, however little the bar is left with (mana %d, guard %d)" % [attacker.mana, attacker.guard])
	_check(_combat.combo_of(attacker) == 0, "and does not count for the combo (%d)" % _combat.combo_of(attacker))
	_check(not attacker.swing_landed, "and has not landed")
	_run(7)
	_check(attacker.state == Fighter.State.ATTACK, "so the dash does not come out (%s)" % _state(attacker))


## A shield bearer's shield from the front is a block like a guard; from behind the hit lands.
func _test_a_shield_from_the_front_is_a_block() -> void:
	_clear()
	var attacker := _attacker([A] + _repeat(0, 10) + [X | R])
	var shielded := _shielded(800.0, -1)
	_run(9)
	_check(shielded.health == 40 and shielded.shield == 30, "the shield takes the light from the front (health %d, shield %d)" % [shielded.health, shielded.shield])
	_check(attacker.swing_targets.has(shielded) and not attacker.swing_landed, "touched, not landed")
	_run(6)
	_check(attacker.state == Fighter.State.ATTACK, "a light on a shield does not free the dash (%s)" % _state(attacker))
	# Three lights leave the shield at 10, which is not more than a light's 10: still a block.
	_clear()
	attacker = _attacker([A] + _repeat(0, 10) + [X | R])
	shielded = _shielded(800.0, -1)
	shielded.shield = 20
	_run(9)
	_check(shielded.health == 40 and shielded.shield == 10 and not attacker.swing_landed, "a shield left at 10 has still blocked (health %d, shield %d)" % [shielded.health, shielded.shield])
	_check(_combat.combo_of(attacker) == 0, "with no combo count (%d)" % _combat.combo_of(attacker))
	_run(6)
	_check(attacker.state == Fighter.State.ATTACK, "and no dash (%s)" % _state(attacker))
	# From behind: the bearer faces away.
	_clear()
	attacker = _attacker([A] + _repeat(0, 10) + [X | R])
	shielded = _shielded(800.0, 1)
	_run(9)
	_check(shielded.health == 30 and shielded.shield == 40 and attacker.swing_landed, "from behind the light lands (health %d, shield %d)" % [shielded.health, shielded.shield])
	_run(6)
	_check(attacker.state == Fighter.State.DODGE, "and frees the dash (%s)" % _state(attacker))


## A boss's string on a raised guard (start_move, the brain's way in): a blocked step
## chains through its move's own windows, and no further.
func _test_a_boss_string_on_a_guard() -> void:
	_clear()
	var kind: BossKind = load("res://data/bosses/captain.tres")
	var boss := Fighter.new()
	boss.team = 1
	boss.moves = kind.moves
	boss.bounds = Vector2(120.0, 1800.0)
	boss.projectiles = _projectiles
	boss.setup(PlayerInput.new(0, InputSource.new()), LANES, 1, 620.0)
	_combat.fighters.append(boss)
	_made.append(boss)
	var blocker := _blocker()
	_run(2)
	boss.start_move(boss.move_by_id(&"boss_light"))
	var ticks: int = 0
	while boss.swing_targets.is_empty() and ticks < 40:
		_run(1)
		ticks += 1
	_check(blocker.state == Fighter.State.BLOCK and blocker.combo_hits == 0 and boss.swing_targets.has(blocker), "the boss's light is blocked")
	# The light's window runs to its frame 24 and lists the heavy; past it, only a landed hit would free the boss.
	while boss.move != null and boss.move_frame <= 24:
		_run(1)
	_check(_move_id(boss) == &"boss_light" and not boss.start_move(boss.move_by_id(&"boss_heavy")), "past its window a blocked light does not chain (frame %d)" % boss.move_frame)
	_clear()
	boss = Fighter.new()
	boss.team = 1
	boss.moves = kind.moves
	boss.bounds = Vector2(120.0, 1800.0)
	boss.projectiles = _projectiles
	boss.setup(PlayerInput.new(0, InputSource.new()), LANES, 1, 620.0)
	_combat.fighters.append(boss)
	_made.append(boss)
	blocker = _blocker()
	_run(2)
	boss.start_move(boss.move_by_id(&"boss_light"))
	ticks = 0
	while boss.swing_targets.is_empty() and ticks < 40:
		_run(1)
		ticks += 1
	_run(boss.hitstop + 1)
	_check(boss.start_move(boss.move_by_id(&"boss_heavy")) and _move_id(boss) == &"boss_heavy", "inside its window a blocked light still chains into the heavy it lists")
