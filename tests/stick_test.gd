extends SceneTree
## Checks how a pad's left stick becomes directions (issue #182): eight ways of 45 degrees
## each, at any push past the dead zone, so a motion's diagonal is as wide on the stick as its
## straight directions. Before, each direction counted past half of its own axis, which left a
## diagonal 30 degrees wide at full push and about 6 at three-quarters.
## Run: godot --headless --path . -s tests/stick_test.gd
## Exits with 1 if any check fails.

var _failures: int = 0


func _initialize() -> void:
	_test_the_four_straight_directions()
	_test_a_diagonal_is_as_wide_as_a_straight_direction()
	_test_a_diagonal_does_not_need_a_full_push()
	_test_the_dead_zone_is_a_circle()
	_test_a_quarter_circle_passes_through_its_diagonal()
	_test_the_stick_is_read_once()
	_test_a_pad_gives_its_stick_and_its_buttons()
	_test_each_pad_is_its_own_players()
	_test_a_walk_keeps_a_straight_band()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


## The stick pushed `push` of the way, `degrees` round from right towards down.
func _at(degrees: float, push: float = 1.0) -> int:
	return InputSource.Device.stick_bits(Vector2.from_angle(deg_to_rad(degrees)) * push)


func _test_the_four_straight_directions() -> void:
	_check(_at(0.0) == Buttons.RIGHT, "pushed right, it is right (%d)" % _at(0.0))
	_check(_at(90.0) == Buttons.DOWN, "pushed down, down (%d)" % _at(90.0))
	_check(_at(180.0) == Buttons.LEFT, "pushed left, left (%d)" % _at(180.0))
	_check(_at(270.0) == Buttons.UP, "pushed up, up (%d)" % _at(270.0))


func _test_a_diagonal_is_as_wide_as_a_straight_direction() -> void:
	_check(_at(45.0) == Buttons.RIGHT | Buttons.DOWN, "pushed down and right, it is both (%d)" % _at(45.0))
	_check(_at(20.0) == Buttons.RIGHT, "20 degrees off right is still right (%d)" % _at(20.0))
	_check(_at(25.0) == Buttons.RIGHT | Buttons.DOWN, "25 degrees off is the diagonal (%d)" % _at(25.0))
	_check(_at(65.0) == Buttons.RIGHT | Buttons.DOWN, "and so is 65 (%d)" % _at(65.0))
	_check(_at(70.0) == Buttons.DOWN, "70 is down (%d)" % _at(70.0))
	_check(_at(135.0) == Buttons.LEFT | Buttons.DOWN, "down and left (%d)" % _at(135.0))
	_check(_at(225.0) == Buttons.LEFT | Buttons.UP, "up and left (%d)" % _at(225.0))
	_check(_at(315.0) == Buttons.RIGHT | Buttons.UP, "up and right (%d)" % _at(315.0))
	_check(_at(340.0) == Buttons.RIGHT, "20 degrees above right is right (%d)" % _at(340.0))


func _test_a_diagonal_does_not_need_a_full_push() -> void:
	_check(_at(30.0, 0.75) == Buttons.RIGHT | Buttons.DOWN, "at three-quarters push, 30 degrees off right is the diagonal (%d)" % _at(30.0, 0.75))
	_check(_at(60.0, 0.75) == Buttons.RIGHT | Buttons.DOWN, "and 60 degrees too (%d)" % _at(60.0, 0.75))
	_check(_at(45.0, 0.55) == Buttons.RIGHT | Buttons.DOWN, "a diagonal just past the dead zone is a diagonal (%d)" % _at(45.0, 0.55))


func _test_the_dead_zone_is_a_circle() -> void:
	_check(_at(0.0, 0.45) == 0, "a stick that leans less than half way gives nothing (%d)" % _at(0.0, 0.45))
	_check(_at(45.0, 0.45) == 0, "in a diagonal as well (%d)" % _at(45.0, 0.45))
	_check(_at(0.0, 0.5) == Buttons.RIGHT, "half way to the right is right, as before (%d)" % _at(0.0, 0.5))
	_check(InputSource.Device.stick_bits(Vector2.ZERO) == 0, "at rest, nothing")


## Down, down-forward, forward: the fireball's motion, swept in steps of 5 degrees.
func _test_a_quarter_circle_passes_through_its_diagonal() -> void:
	for push: float in [1.0, 0.75, 0.55]:
		var seen: Array[int] = []
		var diagonal_steps: int = 0
		for step in 19:
			var bits: int = _at(90.0 - 5.0 * step, push)
			if seen.is_empty() or seen[-1] != bits:
				seen.append(bits)
			if bits == Buttons.RIGHT | Buttons.DOWN:
				diagonal_steps += 1
		_check(seen == [Buttons.DOWN, Buttons.RIGHT | Buttons.DOWN, Buttons.RIGHT], "at %d%% push the sweep reads down, down-right, right (%s)" % [roundi(push * 100.0), seen])
		_check(diagonal_steps >= 8, "and the diagonal lasts for 40 of its 90 degrees or more (%d steps of 5)" % diagonal_steps)


## The stick is no longer among the actions' events, or it would be read twice, the old way too.
func _test_the_stick_is_read_once() -> void:
	InputSource.Device.new(0)
	for direction: String in ["left", "right", "up", "down"]:
		var action: String = "pad0_%s" % direction
		var motions: int = 0
		var pad_buttons: int = 0
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion:
				motions += 1
			if event is InputEventJoypadButton:
				pad_buttons += 1
		_check(motions == 0, "%s has no stick axis of its own (%d)" % [action, motions])
		_check(pad_buttons == 1, "and keeps the d-pad (%d)" % pad_buttons)
	var triggers: int = 0
	for event in InputMap.action_get_events("pad0_special"):
		if event is InputEventJoypadMotion:
			triggers += 1
	_check(triggers == 1, "Special keeps its trigger (%d)" % triggers)


## A pad whose stick is where the test says.
class FakeStick:
	extends InputSource.Device

	var stick: Vector2 = Vector2.ZERO

	func _stick(_pad: int) -> Vector2:
		return stick


func _test_a_pad_gives_its_stick_and_its_buttons() -> void:
	var source := FakeStick.new(0)
	_check(source.sample(1) == 0, "nothing held, nothing read (%d)" % source.sample(1))
	source.stick = Vector2(0.6, 0.6)
	_check(source.sample(1) == Buttons.RIGHT | Buttons.DOWN, "the stick's directions are in the sample (%d)" % source.sample(1))
	Input.action_press("pad0_light")
	_check(source.sample(1) == Buttons.RIGHT | Buttons.DOWN | Buttons.LIGHT, "with the buttons held (%d)" % source.sample(1))
	Input.action_release("pad0_light")


## The pad's own axes, as the engine hands them over: each pad is read by its own source,
## X is left and right, Y up and down, and the right stick is nobody's direction.
func _push(pad: int, axis: JoyAxis, value: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.device = pad
	motion.axis = axis
	motion.axis_value = value
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func _test_each_pad_is_its_own_players() -> void:
	var one := InputSource.Device.new(0)
	var two := InputSource.Device.new(1)
	_push(0, JOY_AXIS_LEFT_X, 0.9)
	_check(one.sample(1) == Buttons.RIGHT, "the first pad's stick pushed right is player 1's right (%d)" % one.sample(1))
	_check(two.sample(2) == 0, "and nothing of player 2's (%d)" % two.sample(2))
	_push(1, JOY_AXIS_LEFT_Y, 0.9)
	_check(two.sample(2) == Buttons.DOWN, "the second pad's pushed down is player 2's down (%d)" % two.sample(2))
	_push(0, JOY_AXIS_LEFT_Y, -0.9)
	_check(one.sample(1) == Buttons.RIGHT | Buttons.UP, "player 1's, pushed up as well, is up and right (%d)" % one.sample(1))
	_push(0, JOY_AXIS_LEFT_X, 0.0)
	_push(0, JOY_AXIS_LEFT_Y, 0.0)
	_push(1, JOY_AXIS_LEFT_Y, 0.0)
	_push(0, JOY_AXIS_RIGHT_X, 0.9)
	_check(one.sample(1) == 0, "the right stick gives no direction (%d)" % one.sample(1))
	_push(0, JOY_AXIS_RIGHT_X, 0.0)


## What the eight ways cost: up is jump and down is crouch, so a walk has to stay within 22.5
## degrees of level, where at full push it had 30. Written down so a change to it is seen.
func _test_a_walk_keeps_a_straight_band() -> void:
	_check(_at(20.0) == Buttons.RIGHT and _at(-20.0) == Buttons.RIGHT, "a walk 20 degrees off level, low or high, is still a walk")
	_check(_at(160.0) == Buttons.LEFT and _at(200.0) == Buttons.LEFT, "to the left as well")
	_check(_at(25.0) & Buttons.DOWN != 0 and _at(-25.0) & Buttons.UP != 0, "at 25 degrees it crouches or jumps, where it walked before at full push")

