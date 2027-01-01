extends SceneTree
## Checks that a spell's motion is read back from the tick its button went down
## (issue #106), so a press that waits is never a dropped input: held through the
## hitstop of a landed heavy, or in the press buffer before a move ends. The
## timings come from the moves' data, so retuning them moves the test with them.
## Run: godot --headless --path . -s tests/motion_in_hitstop_test.gd
## Exits with 1 if any check fails.

const LANES: PackedFloat32Array = [760.0, 880.0, 1000.0]
const R: int = Buttons.RIGHT
const L: int = Buttons.LEFT
const D: int = Buttons.DOWN
const A: int = Buttons.LIGHT
const H: int = Buttons.HEAVY

var _failures: int = 0
var _combat: Combat
var _projectiles: Projectiles
var _made: Array[Fighter] = []

var _heavy: Move = load("res://data/moves/poc/heavy.tres")
var _spell: Move = load("res://data/moves/poc/fireball_heavy.tres")
## The tick the plain heavy lands on, when it was pressed on tick 1.
var _land: int = _heavy.hit_boxes[0].first_frame + 1
## Ticks the attacker then spends frozen, and the tick it acts again.
var _freeze: int = _heavy.hit_boxes[0].hitstop
var _thaw: int = _land + _freeze + 1
## The longest the heavy fireball's motion may take: from its first down to the press.
var _widest: int = _spell.motion_window - 1


func _initialize() -> void:
	_test_the_heavy_lands_and_freezes()
	_test_a_motion_begun_in_the_freeze()
	_test_a_motion_finished_just_before_the_hit()
	_test_a_motion_across_the_hit()
	_test_every_timing_around_the_freeze()
	_test_the_other_heavy_spells()
	_test_the_spell_is_paid_for()
	_test_the_window_outside_a_freeze()
	_test_a_plain_heavy_stays_plain()
	_test_an_old_motion_does_not_cast()
	_test_a_freeze_does_not_widen_the_window()
	_test_a_press_before_the_motion_is_done()
	_test_the_press_buffer_before_a_move_ends()
	_test_each_player_keeps_their_own()
	_test_the_same_inputs_give_the_same_fight()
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


## A fighter with every move, in the order the fighter tries them, and a full mana
## bar, so the cost is never why a spell does not come out. It is `player`'s, and
## receives `samples`, one per tick, then nothing.
func _fighter(x: float, team: int, samples: Array = [], lane: int = 1, player: int = 1) -> Fighter:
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
	fighter.setup(PlayerInput.new(player, InputSource.Scripted.new(PackedInt32Array(samples))), LANES, lane, x)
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


## `ticks` samples of nothing. Sample i is read on tick i + 1.
func _nothing(ticks: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(ticks)
	out.fill(0)
	return out


## Writes the fireball motion into `samples`: down on tick `down_tick` and no
## longer, so the motion is exactly `press_tick - down_tick` ticks old at the press
## (the reader counts from the last tick the stick was on down), then down-forward
## and forward, half the time each, and forward with `button` on tick `press_tick`.
## `forward` is the direction the fighter faces.
func _fireball(samples: Array[int], down_tick: int, press_tick: int, button: int = H, forward: int = R) -> void:
	var span: int = press_tick - down_tick
	samples[down_tick - 1] = D
	for i in range(1, span):
		samples[down_tick - 1 + i] = D | forward if i <= span / 2 else forward
	samples[press_tick - 1] = forward | button


## A plain heavy pressed on tick 1, then nothing, for `ticks` ticks.
func _heavy_then_nothing(ticks: int = 0) -> Array[int]:
	var samples: Array[int] = _nothing(maxi(ticks, _thaw + 8))
	samples[0] = H
	return samples


## What `fighter` started on this very tick, or "nothing".
func _started(fighter: Fighter) -> StringName:
	return fighter.move.id if fighter.move != null and fighter.move_frame == 0 else &"nothing"


## Lands a heavy on a target with `samples`, and says what the attacker starts on
## the tick the freeze ends.
func _after_the_freeze(samples: Array[int]) -> StringName:
	_clear()
	var attacker := _fighter(620.0, 1, samples)
	_fighter(800.0, 2)
	_run(_thaw)
	return _started(attacker)


## The same, with the heavy fireball's motion from `down_tick` to `press_tick`.
func _fireball_after_the_freeze(down_tick: int, press_tick: int) -> StringName:
	var samples: Array[int] = _heavy_then_nothing()
	_fireball(samples, down_tick, press_tick)
	return _after_the_freeze(samples)


## The ground the other tests stand on: when the heavy lands, and how long the freeze is.
func _test_the_heavy_lands_and_freezes() -> void:
	_clear()
	var attacker := _fighter(620.0, 1, _heavy_then_nothing())
	var target := _fighter(800.0, 2)
	_run(_land - 1)
	_check(target.combo_hits == 0, "the heavy has not landed the tick before")
	_run(1)
	_check(target.combo_hits == 1 and attacker.hitstop == _freeze, "the heavy lands on tick %d and freezes the attacker for %d" % [_land, _freeze])
	var frame: int = attacker.move_frame
	_run(_freeze)
	_check(attacker.hitstop == 0 and attacker.move_frame == frame, "the attacker stands frozen until tick %d" % (_thaw - 1))
	_run(1)
	_check(attacker.move != null and attacker.move.id == &"heavy" and attacker.move_frame == frame + 1, "and with nothing pressed the heavy carries on from tick %d" % _thaw)
	_check(_spell.motion_window > _freeze, "the heavy fireball's window is longer than the freeze, as these tests suppose")


func _test_a_motion_begun_in_the_freeze() -> void:
	var first: int = _land + 1  # the first frozen tick
	var last: int = _thaw - 1  # the last
	var middle: int = _land + _freeze / 2
	var got: StringName = _fireball_after_the_freeze(first, first + 3)
	_check(got == &"fireball_heavy", "a quick motion begun on the first tick of the freeze casts when it ends (got %s)" % got)
	got = _fireball_after_the_freeze(first, last)
	_check(got == &"fireball_heavy", "a motion that takes the whole freeze casts when it ends (got %s)" % got)
	got = _fireball_after_the_freeze(middle, middle + 3)
	_check(got == &"fireball_heavy", "a motion in the middle of the freeze casts when it ends (got %s)" % got)
	got = _fireball_after_the_freeze(last - 3, last)
	_check(got == &"fireball_heavy", "a motion in the last ticks of the freeze casts when it ends (got %s)" % got)


func _test_a_motion_finished_just_before_the_hit() -> void:
	var got: StringName = _fireball_after_the_freeze(_land - 1 - 8, _land - 1)
	_check(got == &"fireball_heavy", "a motion of 8 ticks pressed the tick before the heavy lands casts when the freeze ends (got %s)" % got)
	got = _fireball_after_the_freeze(_land - 8, _land)
	_check(got == &"fireball_heavy", "and pressed on the tick it lands (got %s)" % got)


func _test_a_motion_across_the_hit() -> void:
	var got: StringName = _fireball_after_the_freeze(_land - 7, _land + 5)
	_check(got == &"fireball_heavy", "a motion of 12 ticks begun before the hit and pressed in the freeze casts when it ends (got %s)" % got)
	got = _fireball_after_the_freeze(_thaw - 1 - _widest, _thaw - 1)
	_check(got == &"fireball_heavy", "a motion that only just fits its window, pressed on the last frozen tick, casts (got %s)" % got)


## Every press the freeze keeps, with motions from quick to as slow as the window lets.
func _test_every_timing_around_the_freeze() -> void:
	var dropped: Array[String] = []
	var tried: int = 0
	# The oldest press still in the buffer when the freeze ends: the frozen ticks don't age it.
	var earliest: int = _land - (PlayerInput.PRESS_BUFFER - 2)
	for press in range(earliest, _thaw):
		for span: int in [3, 6, 9, 12, _widest]:
			var down: int = press - span
			if down < 2:
				continue  # tick 1 is the plain heavy's own press
			tried += 1
			var got: StringName = _fireball_after_the_freeze(down, press)
			if got != &"fireball_heavy":
				dropped.append("press %+d, %d ticks: %s" % [press - _land, span, got])
	_check(tried > 40, "the sweep tries enough timings (%d)" % tried)
	_check(dropped.is_empty(), "no motion of the heavy fireball is dropped around a landed heavy; dropped %d of %d (press relative to the tick the heavy lands, ticks from down to press: what came out): %s" % [dropped.size(), tried, "; ".join(dropped)])


func _test_the_other_heavy_spells() -> void:
	# Two taps of down as the heavy winds up, then heavy the tick before it lands: the heavy blast.
	var samples: Array[int] = _heavy_then_nothing()
	samples[1] = D
	samples[3] = D
	samples[_land - 2] = H
	var got: StringName = _after_the_freeze(samples)
	_check(got == &"blast_heavy", "the heavy blast entered while the heavy winds up casts when the freeze ends (got %s)" % got)
	# Forward, then down-forward, then heavy: the heavy missiles.
	samples = _heavy_then_nothing()
	samples[1] = R
	samples[2] = R
	samples[3] = D | R
	samples[4] = D | R
	samples[_land - 2] = H
	got = _after_the_freeze(samples)
	_check(got == &"missiles_heavy", "the heavy missiles entered while the heavy winds up cast when the freeze ends (got %s)" % got)


func _test_the_spell_is_paid_for() -> void:
	_clear()
	var samples: Array[int] = _heavy_then_nothing()
	_fireball(samples, _land + 1, _land + 4)
	var attacker := _fighter(620.0, 1, samples)
	_fighter(800.0, 2)
	_run(_thaw)
	_check(_started(attacker) == &"fireball_heavy" and attacker.mana == attacker.max_mana, "the spell held through the freeze starts, with nothing paid during its wind-up (%d left)" % attacker.mana)
	_run(_spell.projectile_frame + 1)
	_check(_projectiles.count() == 1, "and its fireball leaves (%d)" % _projectiles.count())
	_check(attacker.mana == attacker.max_mana - _spell.mana_cost, "costing its mana once, as it leaves (%d left)" % attacker.mana)


## With no hit and no freeze: the window is counted from the first down to the press.
func _test_the_window_outside_a_freeze() -> void:
	_clear()
	var samples: Array[int] = _nothing(40)
	_fireball(samples, 1, 1 + _widest)
	var caster := _fighter(620.0, 1, samples)
	_run(1 + _widest)
	_check(_started(caster) == &"fireball_heavy", "a motion at the edge of its window casts the heavy fireball (got %s)" % _started(caster))
	_clear()
	samples = _nothing(40)
	_fireball(samples, 1, 2 + _widest)
	caster = _fighter(620.0, 1, samples)
	_run(2 + _widest)
	_check(_started(caster) == &"heavy", "one tick slower is the plain heavy (got %s)" % _started(caster))


func _test_a_plain_heavy_stays_plain() -> void:
	_clear()
	var fighter := _fighter(620.0, 1, [H])
	_run(1)
	_check(_started(fighter) == &"heavy", "heavy with no motion is the plain heavy (got %s)" % _started(fighter))
	var samples: Array[int] = _heavy_then_nothing()
	samples[_land + 3] = H
	var got: StringName = _after_the_freeze(samples)
	_check(got == &"heavy", "and so is heavy alone pressed in the freeze of a landed heavy (got %s)" % got)


func _test_an_old_motion_does_not_cast() -> void:
	# A quick motion, then nothing for longer than any window, then heavy.
	_clear()
	var samples: Array[int] = _nothing(60)
	samples[0] = D
	samples[1] = D | R
	samples[2] = R
	samples[3 + CommandReader.DEFAULT_WINDOW] = H
	var fighter := _fighter(620.0, 1, samples)
	_run(4 + CommandReader.DEFAULT_WINDOW)
	_check(_started(fighter) == &"heavy", "a motion long gone with heavy is the plain heavy (got %s)" % _started(fighter))
	# The same with light, which has the longest window of the fireballs.
	_clear()
	samples[3 + CommandReader.DEFAULT_WINDOW] = A
	fighter = _fighter(620.0, 1, samples)
	_run(4 + CommandReader.DEFAULT_WINDOW)
	_check(_started(fighter) == &"light", "and with light the plain light (got %s)" % _started(fighter))


## Held presses must not make old motions cast: the window still ends at the press.
func _test_a_freeze_does_not_widen_the_window() -> void:
	# The motion while the heavy winds up, no button; heavy alone on the last frozen tick.
	var samples: Array[int] = _heavy_then_nothing()
	samples[1] = D
	samples[2] = D | R
	samples[3] = R
	samples[_thaw - 2] = H
	_check(_thaw - 1 - 2 > _widest, "the motion is older than the window by the press")
	var got: StringName = _after_the_freeze(samples)
	_check(got == &"heavy", "a motion too old by the press does not cast after a freeze (got %s)" % got)
	# One tick too slow, pressed on the last frozen tick.
	got = _fireball_after_the_freeze(_thaw - 2 - _widest, _thaw - 1)
	_check(got == &"heavy", "a motion one tick too slow is the plain heavy after a freeze too (got %s)" % got)
	# The longest wait there is: the oldest press the buffer keeps, held through the whole
	# freeze. Its motion began before the plain heavy was pressed, so that heavy goes
	# down on the diagonal, where it is still only a heavy.
	var earliest: int = _land - (PlayerInput.PRESS_BUFFER - 2)  # with the plain heavy on tick 1
	var heavy_tick: int = _widest + 4 - earliest
	var press: int = heavy_tick - 1 + earliest
	for too_slow: int in [0, 1]:
		samples = _nothing(heavy_tick + _thaw + 8)
		_fireball(samples, press - _widest - too_slow, press)
		for tick in range(press - _widest + 1, press - 2):
			samples[tick - 1] = D | R
		samples[heavy_tick - 1] |= H
		_clear()
		var attacker := _fighter(620.0, 1, samples)
		_fighter(800.0, 2)
		_run(heavy_tick)
		_check(_started(attacker) == &"heavy", "heavy on the diagonal of a motion not yet finished is the plain heavy (got %s)" % _started(attacker))
		_run(_thaw - 1)
		if too_slow == 0:
			_check(_started(attacker) == &"fireball_heavy", "the oldest press the buffer keeps, its motion just inside the window, casts after the freeze (got %s)" % _started(attacker))
		else:
			_check(_started(attacker) == &"heavy", "and with a motion one tick too slow it is the plain heavy (got %s)" % _started(attacker))


## A button that goes down before the stick has finished is the plain move, as it
## is with no freeze: what the stick does after the press does not count.
func _test_a_press_before_the_motion_is_done() -> void:
	_clear()
	var fighter := _fighter(620.0, 1, [D, D | R, D | R | H, R])
	_run(3)
	_check(_started(fighter) == &"heavy", "heavy pressed on the diagonal, before forward, is the plain heavy (got %s)" % _started(fighter))
	var samples: Array[int] = _heavy_then_nothing()
	samples[_land] = D
	samples[_land + 1] = D | R
	samples[_land + 2] = D | R | H
	samples[_land + 3] = R
	var got: StringName = _after_the_freeze(samples)
	_check(got == &"heavy", "and the same inputs in a freeze give the same plain heavy (got %s)" % got)
	# Heavy alone, then forward and down-forward while it waits: not the missiles.
	samples = _heavy_then_nothing()
	samples[_land] = H
	samples[_land + 1] = R
	samples[_land + 2] = R
	samples[_land + 3] = D | R
	got = _after_the_freeze(samples)
	_check(got == &"heavy", "a plain heavy held through the freeze is not turned into a spell by the stick moving after it (got %s)" % got)


## The other way a press waits: in the buffer, for a move that hit nothing to end.
func _test_the_press_buffer_before_a_move_ends() -> void:
	var free_tick: int = _heavy.total_frames + 2  # the first tick the fighter can act after a heavy that missed
	_clear()
	var fighter := _fighter(620.0, 1, _heavy_then_nothing(free_tick + 4))
	_run(free_tick - 1)
	_check(fighter.move == null and fighter.state == Fighter.State.IDLE, "a heavy that hits nothing ends on tick %d" % (free_tick - 1))
	# The oldest press the buffer keeps, after a motion of 12 ticks.
	var press: int = free_tick - (PlayerInput.PRESS_BUFFER - 1)
	var samples: Array[int] = _heavy_then_nothing(free_tick + 4)
	_fireball(samples, press - 12, press)
	_clear()
	fighter = _fighter(620.0, 1, samples)
	_run(free_tick - 1)
	_check(fighter.move == null, "the press waits for the heavy to end")
	_run(1)
	_check(_started(fighter) == &"fireball_heavy", "a motion buffered before a move ends casts when it ends (got %s)" % _started(fighter))
	# One tick older and the press itself is gone: nothing comes out, spell or heavy.
	samples = _heavy_then_nothing(free_tick + 4)
	_fireball(samples, press - 13, press - 1)
	_clear()
	fighter = _fighter(620.0, 1, samples)
	_run(free_tick)
	_check(fighter.move == null, "a press older than the buffer is still forgotten")


## Two players at once, each with their own stick and their own held press.
func _test_each_player_keeps_their_own() -> void:
	_clear()
	# Player 1 finishes the motion before the hit; player 2 presses heavy alone in the freeze.
	var one: Array[int] = _heavy_then_nothing()
	_fireball(one, _land - 9, _land - 1)
	var two: Array[int] = _heavy_then_nothing()
	two[_land + 3] = H
	var first := _fighter(620.0, 1, one, 0, 1)
	var second := _fighter(620.0, 1, two, 2, 2)
	_fighter(800.0, 2, [], 0, 0)
	_fighter(800.0, 2, [], 2, 0)
	_run(_thaw)
	_check(_started(first) == &"fireball_heavy", "player 1's motion casts (got %s)" % _started(first))
	_check(_started(second) == &"heavy", "while player 2, who entered none, gets a plain heavy (got %s)" % _started(second))
	# The other way round, player 2 facing left: the motion is read the way each one faces.
	_clear()
	two = _heavy_then_nothing()
	_fireball(two, _land - 9, _land - 1, H, L)
	one = _heavy_then_nothing()
	one[_land + 3] = H
	first = _fighter(620.0, 1, one, 0, 1)
	second = _fighter(980.0, 1, two, 2, 2)
	second.facing = -1
	_fighter(800.0, 2, [], 0, 0)
	_fighter(800.0, 2, [], 2, 0)
	_run(_thaw)
	_check(_started(first) == &"heavy", "player 1, who entered none, gets a plain heavy (got %s)" % _started(first))
	_check(_started(second) == &"fireball_heavy" and second.facing == -1, "while player 2's motion, facing left, casts (got %s)" % _started(second))


## No clock and no dice: the same samples play out the same way twice.
func _test_the_same_inputs_give_the_same_fight() -> void:
	var traces: Array[String] = []
	for i in 2:
		_clear()
		var samples: Array[int] = _heavy_then_nothing(90)
		_fireball(samples, _land - 7, _land + 5)
		var attacker := _fighter(620.0, 1, samples)
		var target := _fighter(800.0, 2)
		var trace: String = ""
		for tick in 90:
			_run(1)
			trace += "%d:%s:%d:%d:%.2f:%.2f|" % [attacker.state, attacker.move.id if attacker.move != null else &"", attacker.move_frame, attacker.mana, target.x, target.height]
		traces.append(trace)
	_check(traces[0] == traces[1], "the same inputs give the same fight, tick for tick")
	_check(traces[0].contains("fireball_heavy"), "and the fight is the one with the spell in it")
