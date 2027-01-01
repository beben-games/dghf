extends SceneTree
## Checks mana (issue #60): hits pay, blocked hits don't, light specials are
## free, heavy ones cost and fall back to their light version when the bar
## can't pay, the super costs it all.
## Run: godot --headless --path . -s tests/mana_test.gd
## Exits with 1 if any check fails.

const LANES: PackedFloat32Array = [760.0, 880.0, 1000.0]
const R: int = Buttons.RIGHT
const D: int = Buttons.DOWN
const A: int = Buttons.LIGHT
const H: int = Buttons.HEAVY

var _failures: int = 0
var _combat: Combat
var _projectiles: Projectiles
var _made: Array[Fighter] = []


func _initialize() -> void:
	_test_hits_pay()
	_test_blocked_hits_pay_nothing()
	_test_light_specials_are_free()
	_test_heavy_specials_cost_and_fall_back()
	_test_a_spell_cut_short_costs_nothing()
	_test_super_costs_the_bar()
	_test_the_bar_is_capped()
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


## A fighter with every move and a 100 bar holding `mana`, fed `samples` one per tick.
func _fighter(x: float, team: int, samples: Array = [], mana: int = 0) -> Fighter:
	var fighter := Fighter.new()
	fighter.team = team
	fighter.bounds = Vector2(120.0, 1800.0)
	fighter.max_mana = 100
	fighter.moves = [
		load("res://data/moves/poc/super_fireball.tres"),
		load("res://data/moves/poc/fireball_heavy.tres"),
		load("res://data/moves/poc/fireball.tres"),
		load("res://data/moves/poc/missiles_heavy.tres"),
		load("res://data/moves/poc/missiles_light.tres"),
		load("res://data/moves/poc/blast_heavy.tres"),
		load("res://data/moves/poc/blast_light.tres"),
		load("res://data/moves/poc/light_2.tres"), load("res://data/moves/poc/light.tres"),
		load("res://data/moves/poc/heavy.tres"),
	]
	fighter.projectiles = _projectiles
	fighter.setup(PlayerInput.new(team, InputSource.Scripted.new(PackedInt32Array(samples))), LANES, 1, x)
	fighter.mana = mana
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


func _repeat(mask: int, ticks: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(ticks)
	out.fill(mask)
	return out


## Down, down-forward, forward: the fireball motion, without the button.
func _qcf() -> Array[int]:
	return _repeat(D, 3) + _repeat(D | R, 3) + _repeat(R, 2)


func _test_hits_pay() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, [A])
	var target := _fighter(800.0, 2)
	_run(9)
	_check(attacker.mana == 8 and target.mana == 0, "a light that lands pays its attacker 8 (has %d), and the target nothing" % attacker.mana)
	_clear()
	attacker = _fighter(600.0, 1, [H])
	_fighter(800.0, 2)
	_run(30)
	_check(attacker.mana == 14, "a heavy pays 14 (has %d)" % attacker.mana)
	_clear()
	attacker = _fighter(600.0, 1, [A])
	_run(30)
	_check(attacker.mana == 0, "a swing that misses pays nothing")


func _test_blocked_hits_pay_nothing() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, [A])
	var blocker := _fighter(800.0, 2, _repeat(Buttons.GUARD, 40))
	blocker.facing = -1
	_run(12)
	_check(blocker.state == Fighter.State.BLOCK and blocker.health == blocker.max_health, "the target blocks the light")
	_check(attacker.mana == 0, "a blocked hit pays nothing (has %d)" % attacker.mana)


func _test_light_specials_are_free() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, _qcf() + [R | A], 0)
	var target := _fighter(1100.0, 2)
	_run(9)
	_check(attacker.move != null and attacker.move.id == &"fireball" and attacker.mana == 0, "with an empty bar the light fireball still comes out, for nothing (got %s)" % (attacker.move.id if attacker.move else &"nothing"))
	_check(attacker.mana_short_ticks == 0, "and the bar has nothing to flash about")
	var ticks: int = 0
	while target.combo_hits == 0 and ticks < 120:
		_run(1)
		ticks += 1
	_check(target.combo_hits == 1 and attacker.mana == 2, "its hit pays 2 to the caster (has %d)" % attacker.mana)


func _test_heavy_specials_cost_and_fall_back() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, _qcf() + [R | H], 30)
	var target := _fighter(1100.0, 2)
	_run(9)
	# The mana is paid when the spell leaves her hand, not when she starts it (Ben, 2026-12-31).
	_check(attacker.move != null and attacker.move.id == &"fireball_heavy" and attacker.mana == 30, "with 30 the heavy fireball starts, and its wind-up has taken nothing yet (got %s, %d left)" % [attacker.move.id if attacker.move else &"nothing", attacker.mana])
	_until_released(attacker)
	_check(_projectiles.count() == 1 and attacker.mana == 0, "when it leaves her hand it costs it all (%d flying, %d left)" % [_projectiles.count(), attacker.mana])
	var ticks: int = 0
	while target.combo_hits == 0 and ticks < 120:
		_run(1)
		ticks += 1
	_check(target.combo_hits == 1 and attacker.mana == 3, "its hit pays 3 back (has %d)" % attacker.mana)
	_clear()
	attacker = _fighter(600.0, 1, _qcf() + [R | H], 29)
	_run(9)
	_check(attacker.move != null and attacker.move.id == &"fireball" and attacker.mana == 29, "with 29 the heavy's motion gives the light fireball, and takes nothing (got %s, %d left)" % [attacker.move.id if attacker.move else &"nothing", attacker.mana])
	_check(attacker.mana_short_ticks > 0, "and the bar flashes to say so")
	_run(30)
	_check(attacker.mana_short_ticks == 0, "for a moment only")


## Ben's run of 2026-12-31: the one heavy fireball he cast was cut short by a hit on tick 19
## of its 22, with its 30 mana paid and no sword to show for it. His rule: pay on release.
func _test_a_spell_cut_short_costs_nothing() -> void:
	_clear()
	var attacker := _fighter(600.0, 1, _qcf() + [R | H], 30)
	# A man in her face, who swings a light while she winds up.
	var enemy := _fighter(760.0, 2, _repeat(0, 14) + [A])
	enemy.facing = -1
	var started: bool = false
	var cut_at: int = -1
	var flagged_at_cut: bool = false
	for i in 60:
		_run(1)
		started = started or (attacker.move != null and attacker.move.id == &"fireball_heavy")
		if started and cut_at < 0 and attacker.state == Fighter.State.HITSTUN:
			cut_at = attacker.move_frame
			flagged_at_cut = attacker.spell_cut_ticks > 0
	_check(started and cut_at >= 0 and cut_at < 22, "(she started the heavy fireball and was hit out of its wind-up, on frame %d)" % cut_at)
	_check(_projectiles.count() == 0, "nothing left her hand")
	_check(flagged_at_cut, "and she is marked as cut short, for the stage to say so")
	_check(attacker.mana == 30, "and it cost her nothing (%d left)" % attacker.mana)
	_run(120)
	_check(attacker.mana == 30, "nor later (%d left)" % attacker.mana)
	_check(attacker.spell_cut_ticks == 0, "and the mark has gone")
	# Hit after the sword has left, or out of a swing of the spear, is not a spell cut short.
	_clear()
	attacker = _fighter(600.0, 1, _qcf() + [R | H], 30)
	_run(9)
	_until_released(attacker)
	attacker.take_hit(HitBox.new(), -1)
	_check(attacker.spell_cut_ticks == 0, "a hit once the spell has left marks nothing")
	_clear()
	attacker = _fighter(600.0, 1, [0, H])
	_run(6)
	_check(attacker.move != null and attacker.move.id == &"heavy", "(she swings the heavy)")
	attacker.take_hit(HitBox.new(), -1)
	_check(attacker.spell_cut_ticks == 0, "nor a hit out of a swing")
	# The tick before the sword would leave is still the wind-up: nothing leaves, nothing is paid.
	_clear()
	var heavy_fireball: Move = load("res://data/moves/poc/fireball_heavy.tres")
	attacker = _fighter(600.0, 1, [], 30)
	_check(attacker.start_move(heavy_fireball), "(she casts the heavy fireball)")
	_run(heavy_fireball.projectile_frame)
	_check(attacker.move_frame == heavy_fireball.projectile_frame and _projectiles.count() == 0, "(on the tick before it leaves, frame %d)" % attacker.move_frame)
	attacker.take_hit(HitBox.new(), -1)
	_run(3)
	_check(attacker.spell_cut_ticks > 0 and _projectiles.count() == 0 and attacker.mana == 30, "a hit then cuts it short: marked, nothing sent, nothing paid (%d left)" % attacker.mana)
	# Three missiles stopped after the first are a spell cut short too.
	_clear()
	var missiles_cut: Move = load("res://data/moves/poc/missiles_heavy.tres")
	attacker = _fighter(600.0, 1, [], 100)
	_check(attacker.start_move(missiles_cut), "(she casts the heavy missiles)")
	_run(missiles_cut.projectile_frame + 2)
	_check(_projectiles.count() == 1, "(one missile out of three has left)")
	attacker.take_hit(HitBox.new(), -1)
	_check(attacker.spell_cut_ticks > 0, "a hit between the first missile and the last marks her")
	_clear()
	attacker = _fighter(600.0, 1, [], 100)
	_check(attacker.start_move(missiles_cut), "(and again)")
	_run(missiles_cut.projectile_frame + missiles_cut.projectile_interval * 2 + 2)
	_check(_projectiles.count() == 3, "(all three have left)")
	attacker.take_hit(HitBox.new(), -1)
	_check(attacker.spell_cut_ticks == 0, "a hit after the last marks nothing")
	# A telegraphed shot (the boss's) keeps its sound on the wind-up: it is the warning.
	_clear()
	var warned := Sounds.new()
	Sounds._instance = warned
	var boss_shot: Move = load("res://data/moves/boss/boss_shot.tres")
	attacker = _fighter(600.0, 1, [], 0)
	attacker.max_mana = 0
	_check(boss_shot.telegraphed and attacker.start_move(boss_shot), "(a telegraphed shot starts)")
	_check(warned.played.has(&"fireball"), "a telegraphed shot is heard as it starts (%s)" % [warned.played])
	_run(boss_shot.projectile_frame + 2)
	_check(warned.played.count(&"fireball") == 1, "and once only (%s)" % [warned.played])
	Sounds._instance = null
	warned.free()
	# The cast's sound comes with the sword, not with the wind-up: a cast cut short is not heard as one.
	_clear()
	var ear := Sounds.new()
	Sounds._instance = ear
	attacker = _fighter(600.0, 1, _qcf() + [R | H], 30)
	_run(9)
	_check(attacker.move != null and attacker.move.id == &"fireball_heavy" and not ear.played.has(&"fireball"), "the wind-up does not sound like a cast (%s)" % [ear.played])
	_until_released(attacker)
	_check(ear.played.has(&"fireball"), "the cast is heard as the sword leaves (%s)" % [ear.played])
	Sounds._instance = null
	ear.free()
	# Three missiles are one spell: paid for once, when the first leaves, whatever comes after.
	_clear()
	var missiles: Move = load("res://data/moves/poc/missiles_heavy.tres")
	attacker = _fighter(600.0, 1, [], 100)
	_check(attacker.start_move(missiles) and missiles.projectile_count == 3, "(she casts the heavy missiles, three of them)")
	_run(missiles.projectile_frame)
	_check(attacker.mana == 100 and _projectiles.count() == 0, "nothing paid before the first missile (%d)" % attacker.mana)
	_run(1)
	_check(attacker.mana == 100 - missiles.mana_cost and _projectiles.count() == 1, "the first missile takes the spell's price (%d left, %d flying)" % [attacker.mana, _projectiles.count()])
	_run(missiles.projectile_interval * 2 + 2)
	_check(attacker.mana == 100 - missiles.mana_cost, "and the two after it take nothing more (%d left)" % attacker.mana)
	# What the bar could not pay for when she started still does not start.
	_clear()
	attacker = _fighter(600.0, 1, _qcf() + [R | H] + _repeat(0, 40) + _qcf() + [R | H], 30)
	_run(9)
	_until_released(attacker)
	_check(attacker.mana == 0, "(a heavy fireball sent, the bar is empty)")
	var second: Array[StringName] = []
	for i in 80:
		_run(1)
		if attacker.move != null and not second.has(attacker.move.id):
			second.append(attacker.move.id)
	_check(second.has(&"fireball") and attacker.mana == 0, "the same motion on an empty bar gives the light fireball, as before (%s)" % [second])


## Runs until the spell `fighter` is casting has left her hand, 80 ticks at the most.
func _until_released(fighter: Fighter) -> void:
	for i in 80:
		if fighter.move == null or fighter.move_frame > fighter.move.projectile_frame:
			return
		_run(1)


func _test_super_costs_the_bar() -> void:
	_clear()
	var attacker := _fighter(400.0, 1, _qcf() + _qcf() + [R | H], 99)
	_run(18)
	_check(attacker.move != null and attacker.move.id == &"fireball_heavy", "at 99 the super's motion gives the heavy fireball (got %s)" % [attacker.move.id if attacker.move else &"nothing"])
	_until_released(attacker)
	_check(attacker.mana == 69, "for 30, once it has left (%d left)" % attacker.mana)
	_clear()
	attacker = _fighter(400.0, 1, _qcf() + _qcf() + [R | H], 10)
	_run(18)
	_check(attacker.move != null and attacker.move.id == &"fireball" and attacker.mana == 10, "at 10 it gives the light fireball, through the heavy's fall-back (got %s, %d left)" % [attacker.move.id if attacker.move else &"nothing", attacker.mana])
	_clear()
	attacker = _fighter(400.0, 1, _qcf() + _qcf() + [R | H], 100)
	var target := _fighter(900.0, 2)
	_run(18)
	_check(attacker.move != null and attacker.move.id == &"super_fireball" and attacker.mana == 100, "at 100 the super starts, with the bar still full (got %s, %d left)" % [attacker.move.id if attacker.move else &"nothing", attacker.mana])
	_until_released(attacker)
	_check(attacker.mana == 0, "and empties the bar as it leaves (%d left)" % attacker.mana)
	_run(200)
	_check(target.combo_hits == 1 and attacker.mana == 0, "the super's hit pays nothing back")


func _test_the_bar_is_capped() -> void:
	_clear()
	var fighter := _fighter(600.0, 1, [], 95)
	fighter.gain_mana(50)
	_check(fighter.mana == 100, "mana never goes past the bar")
	var enemy := _fighter(800.0, 2)
	enemy.max_mana = 0
	enemy.mana = 0
	enemy.gain_mana(50)
	_check(enemy.mana == 0, "a body with no bar gains nothing")
