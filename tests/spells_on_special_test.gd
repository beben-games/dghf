extends SceneTree
## Checks the Special button (issue #96): alone it casts the light form of a
## spell, picked by where the stick is as it goes down; after a spell's motion it
## casts the heavy form. The motions with light and heavy still work.
## Run: godot --headless --path . -s tests/spells_on_special_test.gd
## Exits with 1 if any check fails.

const LANES: PackedFloat32Array = [760.0, 880.0, 1000.0]
const R: int = Buttons.RIGHT
const L: int = Buttons.LEFT
const U: int = Buttons.UP
const D: int = Buttons.DOWN
const A: int = Buttons.LIGHT
const H: int = Buttons.HEAVY
const S: int = Buttons.SPECIAL

var _failures: int = 0
var _combat: Combat
var _projectiles: Projectiles
var _made: Array[Fighter] = []


func _initialize() -> void:
	_test_special_alone_is_the_fireball()
	_test_the_stick_picks_the_spell()
	_test_a_motion_then_special_is_the_heavy_form()
	_test_the_heavy_form_is_paid_for()
	_test_a_heavy_you_cannot_pay_for()
	_test_the_super_may_take_the_ticks_its_move_asks()
	_test_a_motion_that_cast_a_spell_is_used_up()
	_test_walking_then_down_is_the_blast()
	_test_crouching_then_walking_is_the_missiles()
	_test_the_old_ways_still_work()
	_test_special_is_not_an_attack()
	_test_a_special_that_waits()
	_test_special_out_of_a_landed_hit()
	_test_facing_left()
	_test_the_device_has_the_button()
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


## Starts a new fight with nobody in it.
func _clear() -> void:
	_free_all()
	_projectiles = Projectiles.new()
	_combat = Combat.new()
	_combat.projectiles = _projectiles


## A fighter with every move, in the order the stage gives them, and a full mana
## bar. It receives `samples`, one per tick, then nothing.
func _fighter(x: float, team: int, samples: Array = [], player: int = 1) -> Fighter:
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
		load("res://data/moves/poc/air_light.tres"),
		load("res://data/moves/poc/air_heavy.tres"),
		load("res://data/moves/poc/dash_light.tres"),
		load("res://data/moves/poc/dash_heavy.tres"),
	]
	fighter.projectiles = _projectiles
	fighter.setup(PlayerInput.new(player, InputSource.Scripted.new(PackedInt32Array(samples))), LANES, 1, x)
	fighter.mana = fighter.max_mana
	_combat.fighters.append(fighter)
	_made.append(fighter)
	return fighter


## One tick of the stage: everything moves, then hits are resolved.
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


## `ticks` samples of `held`.
func _hold(held: int, ticks: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(ticks)
	out.fill(held)
	return out


## What `fighter` is doing, or "nothing".
func _doing(fighter: Fighter) -> StringName:
	return fighter.move.id if fighter.move != null else &"nothing"


## A lone fighter given `samples`: what it is doing on the tick after the last one.
func _cast(samples: Array, mana: int = 100) -> StringName:
	_clear()
	var caster := _fighter(400.0, 1, samples)
	caster.mana = mana
	_run(samples.size())
	return _doing(caster)


func _test_special_alone_is_the_fireball() -> void:
	var got: StringName = _cast([0, 0, S])
	_check(got == &"fireball", "Special alone casts the light fireball (got %s)" % got)
	_clear()
	var caster := _fighter(400.0, 1, [0, 0, S])
	_run(3)
	_check(caster.mana == 100, "and it is free (mana %d)" % caster.mana)


func _test_the_stick_picks_the_spell() -> void:
	var got: StringName = _cast([0, 0, D, D | S])
	_check(got == &"blast_light", "down with Special casts the light blast (got %s)" % got)
	got = _cast([0, 0, D | S])
	_check(got == &"blast_light", "down and Special on the same tick too (got %s)" % got)
	got = _cast([0, 0, R | S])
	_check(got == &"missiles_light", "forward with Special casts the light missiles (got %s)" % got)
	got = _cast([0, 0, L | S])
	_check(got == &"missiles_light", "and back with Special, before the fighter has turned (got %s)" % got)
	got = _cast(_hold(R, 30) + [R | S])
	_check(got == &"missiles_light", "walking forward and pressing Special is the missiles (got %s)" % got)
	got = _cast([0, 0, D | R | S])
	_check(got == &"blast_light", "down-forward with Special is the blast: down wins (got %s)" % got)
	got = _cast([0, 0, D | L | S])
	_check(got == &"blast_light", "and down-back (got %s)" % got)
	got = _cast([0, 0, U | S])
	_check(got == &"fireball", "up with Special on the same tick is the fireball, not a jump (got %s)" % got)


func _test_a_motion_then_special_is_the_heavy_form() -> void:
	var got: StringName = _cast([0, D, D | R, R, R | S])
	_check(got == &"fireball_heavy", "down, down-forward, forward, Special casts the heavy fireball (got %s)" % got)
	got = _cast([0, R, R, D | R, D | R | S])
	_check(got == &"missiles_heavy", "forward, down-forward, Special casts the heavy missiles (got %s)" % got)
	got = _cast([0, D, D, 0, 0, D, D | S])
	_check(got == &"blast_heavy", "down twice, Special casts the heavy blast (got %s)" % got)
	got = _cast([0, D, D | R, R, D, D | R, R, R | S])
	_check(got == &"super_fireball", "the fireball motion twice, Special casts the super (got %s)" % got)
	got = _cast(_hold(D, 20) + [D | S])
	_check(got == &"blast_light", "holding down is not down twice: the light blast (got %s)" % got)
	got = _cast(_hold(D, 30) + [0, 0, D, D | S])
	_check(got == &"blast_light", "a crouch from before, let go, then one tap of down: still the light blast (got %s)" % got)
	got = _cast(_hold(D, 30) + [0, 0, D, 0, D, D | S])
	_check(got == &"blast_heavy", "and two taps after it the heavy one (got %s)" % got)


func _test_the_heavy_form_is_paid_for() -> void:
	_clear()
	var caster := _fighter(400.0, 1, [0, D, D | R, R, R | S])
	caster.mana = 50
	_run(5)
	_check(_doing(caster) == &"fireball_heavy" and caster.mana == 50, "Special after the motion starts the heavy fireball, with nothing paid yet (mana %d)" % caster.mana)
	_run(24)
	_check(caster.mana == 20, "and it costs what it costs by heavy, as it leaves (mana %d)" % caster.mana)


## Ben's run of 2026-12-31 (19:04): a dozen tries at the super with a full bar, none of them
## cast. The reader cut every motion to 30 ticks, whatever its move asked, and the super asks
## for 40; his hands took 30 to 36. These are his own directions, tick for tick.
func _test_the_super_may_take_the_ticks_its_move_asks() -> void:
	var window: int = (load("res://data/moves/poc/super_fireball.tres") as Move).motion_window
	_check(window == 40, "(the super's double motion may take 40 ticks: %d)" % window)
	_check(window <= CommandReader.LONGEST_WINDOW, "and the reader reads that far back (%d)" % CommandReader.LONGEST_WINDOW)
	_check(PlayerInput.HISTORY >= CommandReader.LONGEST_WINDOW + PlayerInput.PRESS_BUFFER, "with history enough for it and a buffered press")
	# Tick 2285 of his run: 34 ticks from the first down to the press.
	var his_34: Array = _hold(D, 7) + _hold(D | R, 5) + _hold(R, 9) + _hold(D | R, 1) + _hold(D, 7) + _hold(D | R, 3) + _hold(R, 2)
	# Tick 2390: 36 ticks.
	var his_36: Array = _hold(D, 6) + _hold(D | R, 5) + _hold(R, 9) + _hold(0, 1) + _hold(D, 9) + _hold(D | R, 4) + _hold(R, 2)
	for entry: Array in [[his_34, 34], [his_36, 36]]:
		var motion: Array = entry[0]
		_check(_cast([0, 0] + motion + [R | H]) == &"super_fireball", "a double quarter circle over %d ticks, then heavy, is the super (got %s)" % [entry[1], _cast([0, 0] + motion + [R | H])])
		_check(_cast([0, 0] + motion + [R | S]) == &"super_fireball", "and by Special too (got %s)" % _cast([0, 0] + motion + [R | S]))
	# Slower than the move asks is still not the super: the second quarter circle alone is the heavy fireball.
	var slow: Array = _hold(D, 2) + _hold(D | R, 12) + _hold(R, 14) + _hold(D, 6) + _hold(D | R, 4) + _hold(R, 4)
	_check(_cast([0, 0] + slow + [R | H]) == &"fireball_heavy", "with the first down 41 ticks old it is the heavy fireball (got %s)" % _cast([0, 0] + slow + [R | H]))
	# The other motions are as strict as they were.
	var slow_single: Array = _hold(D, 4) + _hold(D | R, 14) + _hold(R, 4)
	_check(_cast([0, 0] + slow_single + [R | H]) != &"fireball_heavy", "a quarter circle whose down is 18 ticks old is still too slow for the heavy fireball's 16 (got %s)" % _cast([0, 0] + slow_single + [R | H]))


## From a review of the longer window: with a full bar, a light fireball and then a heavy one,
## entered one after the other, read as the super's double motion and emptied the bar. A motion
## that has started a move is used up: the next move's motion begins after it.
func _test_a_motion_that_cast_a_spell_is_used_up() -> void:
	for gap: int in [20, 24, 26, 27, 28, 30, 34]:
		_clear()
		var samples: Array = [0, D, D | R, R, R | A, R | A] + _hold(0, gap) + [D, D | R, R] + _hold(R | H, 8)
		var caster := _fighter(400.0, 1, samples)
		caster.mana = 100
		var seen: Array[StringName] = []
		for i in samples.size() + 2:
			_run(1)
			if caster.move != null and not seen.has(caster.move.id):
				seen.append(caster.move.id)
		_check(seen.has(&"fireball") and not seen.has(&"super_fireball"), "a light fireball, then a quarter circle and heavy %d ticks on, is never the super (%s)" % [gap, seen])
	# The light fireball lasts longer than some of those gaps: when the second press comes
	# once she is free, it is the heavy fireball, for 30.
	_clear()
	var free_at: int = (load("res://data/moves/poc/fireball.tres") as Move).total_frames
	var both: Array = [0, D, D | R, R, R | A, R | A] + _hold(0, free_at) + [D, D | R, R, R | H, R | H]
	var caster2 := _fighter(400.0, 1, both)
	caster2.mana = 100
	_run(both.size())
	_check(_doing(caster2) == &"fireball_heavy", "and once she is free it is the heavy fireball (got %s)" % _doing(caster2))
	# A buffered press is still read with the motion that came before it.
	_check(_cast([0, 0] + _hold(D, 3) + _hold(D | R, 3) + _hold(R, 2) + [R | H]) == &"fireball_heavy", "(a quarter circle and heavy is still the heavy fireball)")


func _test_a_heavy_you_cannot_pay_for() -> void:
	_clear()
	var caster := _fighter(400.0, 1, [0, D, D | R, R, R | S])
	caster.mana = 10
	_run(5)
	_check(_doing(caster) == &"fireball", "short of mana, the motion with Special falls back to the light form (got %s)" % _doing(caster))
	_check(caster.mana == 10 and caster.mana_short_ticks > 0, "which is free, and the bar flashes")


## The get-off-me move has to come out of a walk: forward is still held as down
## goes in, which is also the heavy missiles' motion (forward, then down-forward).
func _test_walking_then_down_is_the_blast() -> void:
	var got: StringName = _cast(_hold(R, 30) + [D | R, D | R | S])
	_check(got == &"blast_light", "walking forward, then down with forward still held, Special: the light blast (got %s)" % got)
	got = _cast(_hold(R, 30) + [D | R | S])
	_check(got == &"blast_light", "and with down and Special on the same tick (got %s)" % got)
	got = _cast(_hold(R, 30) + [D | R, D, D | S])
	_check(got == &"blast_light", "and rolling on to plain down (got %s)" % got)
	_clear()
	var caster := _fighter(400.0, 1, _hold(R, 30) + [D | R, D | R | S])
	_run(32)
	_check(caster.mana == 100, "and nothing was spent (mana %d)" % caster.mana)


func _test_crouching_then_walking_is_the_missiles() -> void:
	var got: StringName = _cast(_hold(D, 30) + [D | R, R, R | S])
	_check(got == &"missiles_light", "a long crouch, then walking off and Special: the light missiles, not a heavy fireball (got %s)" % got)


func _test_the_old_ways_still_work() -> void:
	var got: StringName = _cast([0, D, D | R, R, R | A])
	_check(got == &"fireball", "the fireball motion with light is still the light fireball (got %s)" % got)
	got = _cast([0, D, D | R, R, R | H])
	_check(got == &"fireball_heavy", "and with heavy the heavy one (got %s)" % got)
	got = _cast([0, D, D, 0, 0, D, D | A])
	_check(got == &"blast_light", "down twice with light is still the light blast (got %s)" % got)
	got = _cast([0, 0, A])
	_check(got == &"light", "light alone is still a light (got %s)" % got)
	got = _cast([0, 0, H])
	_check(got == &"heavy", "and heavy alone a heavy (got %s)" % got)


func _test_special_is_not_an_attack() -> void:
	# In the air there are no spells: the press does nothing, and is gone by the landing.
	_clear()
	var jumper := _fighter(400.0, 1, [Buttons.JUMP, 0, 0, 0, S])
	_run(5)
	_check(jumper.is_jumping() and jumper.move == null, "Special in a jump starts nothing (got %s)" % _doing(jumper))
	# Light and Special on the same tick: the spell, since spells come first in the list.
	var got: StringName = _cast([0, 0, A | S])
	_check(got == &"fireball", "light and Special together is the spell (got %s)" % got)


## A press that waits gives what it would have given at once (issue #106): the
## stick is read as of the tick Special went down.
func _test_a_special_that_waits() -> void:
	_clear()
	var light: Move = load("res://data/moves/poc/light.tres")
	# A light that hits nothing; down and Special in its last ticks, then the stick let go.
	var samples: Array[int] = [A]
	samples += _hold(0, light.total_frames - 5)
	samples += [D | S, 0, 0, 0, 0, 0, 0]
	var caster := _fighter(400.0, 1, samples)
	_run(samples.size())
	_check(_doing(caster) == &"blast_light", "down with Special pressed before a light ends is the blast when it ends, though down was let go (got %s)" % _doing(caster))


func _test_special_out_of_a_landed_hit() -> void:
	_clear()
	var light: Move = load("res://data/moves/poc/light.tres")
	var lands: int = light.hit_boxes[0].first_frame + 1
	var samples: Array[int] = [A]
	samples += _hold(0, lands)
	samples += [D | S]
	samples += _hold(0, 20)
	var attacker := _fighter(620.0, 1, samples)
	var target := _fighter(800.0, 2)
	_run(lands + light.hit_boxes[0].hitstop + 3)
	_check(target.combo_hits >= 1, "the light landed")
	_check(_doing(attacker) == &"blast_light", "a landed hit frees you into a spell on Special (got %s)" % _doing(attacker))


func _test_facing_left() -> void:
	_clear()
	var caster := _fighter(900.0, 1, _hold(L, 12) + [0, 0, D, D | L, L, L | S], 2)
	_run(18)
	_check(caster.facing == -1, "player 2 has turned to face left")
	_check(_doing(caster) == &"fireball_heavy", "and the fireball motion mirrored, with Special, casts the heavy fireball (got %s)" % _doing(caster))


func _test_the_device_has_the_button() -> void:
	InputSource.Device.new(Devices.KEYBOARD)
	InputSource.Device.new(0)
	_check(InputMap.has_action("kb_special") and InputMap.has_action("pad0_special"), "the keyboard and a pad each have a Special action")
	if not InputMap.has_action("kb_special") or not InputMap.has_action("pad0_special"):
		return
	var has_key: bool = false
	var has_trigger: bool = false
	for event in InputMap.action_get_events("kb_special") + InputMap.action_get_events("pad0_special"):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_I:
			has_key = true
		if event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis == JOY_AXIS_TRIGGER_LEFT:
			has_trigger = true
	_check(has_key, "on the I key")
	_check(has_trigger, "and the left trigger")
	InputSource.Device.new(1)
	var pad_only: bool = true
	for event in InputMap.action_get_events("pad1_special"):
		if event is InputEventKey:
			pad_only = false
	_check(InputMap.has_action("pad1_special") and pad_only, "a second pad has it on that pad only")
