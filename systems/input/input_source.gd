class_name InputSource
extends RefCounted
## Where a player's inputs come from. One sample per tick, as Buttons bits.
## The game only ever sees this, never a device.


func sample(_player: int) -> int:
	return 0


## Reads the keyboard and one gamepad through input actions named "p<player>_<button>".
class Device:
	extends InputSource

	## How far the left stick leans before it counts, in any direction.
	const STICK_DEAD_ZONE: float = 0.5
	## The eight ways, clockwise on the screen from right: an axis' positive end is right, or down.
	const STICK_WAYS: Array[int] = [
		Buttons.RIGHT, Buttons.RIGHT | Buttons.DOWN, Buttons.DOWN, Buttons.DOWN | Buttons.LEFT,
		Buttons.LEFT, Buttons.LEFT | Buttons.UP, Buttons.UP, Buttons.UP | Buttons.RIGHT,
	]

	func _init(player: int) -> void:
		_register(player)

	func sample(player: int) -> int:
		var mask: int = 0
		for bit: int in Buttons.NAMES:
			if Input.is_action_pressed("p%d_%s" % [player, Buttons.NAMES[bit]]):
				mask |= bit
		# The stick is read whole, not as four actions: see `stick_bits`.
		return mask | stick_bits(_stick(player - 1))

	## The directions the left stick gives at `stick_at` (issue #182): none inside the dead
	## zone, a circle; past it, one of eight ways of 45 degrees each, whatever the push. Read
	## axis by axis, as it was, a diagonal needed both axes past half: 30 degrees wide at full
	## push and about 6 at three-quarters, so a motion on the stick could miss its diagonal.
	static func stick_bits(stick_at: Vector2) -> int:
		if stick_at.length() < STICK_DEAD_ZONE:
			return 0
		return STICK_WAYS[posmod(roundi(stick_at.angle() / (PI / 4.0)), 8)]

	## Where pad `pad`'s left stick is. A test gives its own.
	func _stick(pad: int) -> Vector2:
		return Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))

	## Gamepad number player - 1, and for player 1 the keyboard as well.
	static func _register(player: int) -> void:
		var pad: int = player - 1
		var keys: Dictionary[int, Array] = {
			Buttons.LEFT: [KEY_A, KEY_LEFT], Buttons.RIGHT: [KEY_D, KEY_RIGHT],
			Buttons.UP: [KEY_W, KEY_UP], Buttons.DOWN: [KEY_S, KEY_DOWN],
			Buttons.LIGHT: [KEY_J], Buttons.HEAVY: [KEY_L], Buttons.SPECIAL: [KEY_I], Buttons.GUARD: [KEY_K], Buttons.DODGE: [KEY_SHIFT], Buttons.JUMP: [KEY_SPACE],
			Buttons.LANE_UP: [KEY_Q], Buttons.LANE_DOWN: [KEY_E],
		}
		var pad_buttons: Dictionary[int, JoyButton] = {
			Buttons.LEFT: JOY_BUTTON_DPAD_LEFT, Buttons.RIGHT: JOY_BUTTON_DPAD_RIGHT,
			Buttons.UP: JOY_BUTTON_DPAD_UP, Buttons.DOWN: JOY_BUTTON_DPAD_DOWN,
			Buttons.LIGHT: JOY_BUTTON_X, Buttons.HEAVY: JOY_BUTTON_Y, Buttons.GUARD: JOY_BUTTON_B, Buttons.JUMP: JOY_BUTTON_A,
			Buttons.LANE_UP: JOY_BUTTON_LEFT_SHOULDER, Buttons.LANE_DOWN: JOY_BUTTON_RIGHT_SHOULDER,
		}
		# Axes: the right trigger for dodge and the left one for Special (issue #96); the value
		# that counts as pressed. The left stick is not here: `sample` reads it whole (issue #182).
		var triggers: Dictionary[int, Vector2i] = {
			Buttons.DODGE: Vector2i(JOY_AXIS_TRIGGER_RIGHT, 1), Buttons.SPECIAL: Vector2i(JOY_AXIS_TRIGGER_LEFT, 1),
		}
		for bit: int in Buttons.NAMES:
			var action: String = "p%d_%s" % [player, Buttons.NAMES[bit]]
			if InputMap.has_action(action):
				continue
			InputMap.add_action(action, 0.5)
			if pad_buttons.has(bit):
				var button := InputEventJoypadButton.new()
				button.device = pad
				button.button_index = pad_buttons[bit]
				InputMap.action_add_event(action, button)
			if triggers.has(bit):
				var motion := InputEventJoypadMotion.new()
				motion.device = pad
				motion.axis = triggers[bit].x as JoyAxis
				motion.axis_value = triggers[bit].y
				InputMap.action_add_event(action, motion)
			if player == 1:
				for keycode: Key in keys[bit]:
					var key := InputEventKey.new()
					key.physical_keycode = keycode
					InputMap.action_add_event(action, key)


## Holds the same buttons forever. For a training dummy told to guard.
class Held:
	extends InputSource

	var mask: int = 0

	func _init(held_mask: int) -> void:
		mask = held_mask

	func sample(_player: int) -> int:
		return mask


## Plays back a fixed list of samples, one per tick. For tests and replays.
class Scripted:
	extends InputSource

	var samples: PackedInt32Array = PackedInt32Array()
	var _next: int = 0

	func _init(script_samples: PackedInt32Array = PackedInt32Array()) -> void:
		samples = script_samples

	func sample(_player: int) -> int:
		var mask: int = samples[_next] if _next < samples.size() else 0
		_next += 1
		return mask
