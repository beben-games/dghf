class_name MenuInput
extends RefCounted
## What a menu reads (issue #181): a key, or a pad's press as the key that does the same
## thing, so a screen written for the keyboard is driven by a pad without a second set of
## rules. Any pad counts, whoever holds it: a menu has no player yet. A fight never reads
## this; its buttons go through a player's `InputSource`.

## How far the left stick leans to press, and how far back it comes before it can press
## again: the gap keeps a stick that wobbles on its edge from pressing twice.
const STICK_PRESS: float = 0.6
const STICK_REST: float = 0.3

const PAD_KEYS: Dictionary[JoyButton, Key] = {
	JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN,
	JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT,
	JOY_BUTTON_A: KEY_ENTER, JOY_BUTTON_START: KEY_ENTER, JOY_BUTTON_B: KEY_ESCAPE,
}
## The left stick's axes, and the keys of their negative and positive ends.
const STICK_KEYS: Dictionary[JoyAxis, Array] = {
	JOY_AXIS_LEFT_X: [KEY_LEFT, KEY_RIGHT], JOY_AXIS_LEFT_Y: [KEY_UP, KEY_DOWN],
}

## The side each stick axis is pressed to, by (pad, axis): -1, 1, or 0 at rest.
var _leaning: Dictionary[Vector2i, int] = {}


## The key this event presses, or KEY_NONE: a key going down (not its repeats), a pad's
## button going down, or the left stick reaching an end, from rest or thrown straight from
## the other end.
func key(event: InputEvent) -> Key:
	if event is InputEventKey:
		var pressed: InputEventKey = event
		return pressed.keycode if pressed.pressed and not pressed.echo else KEY_NONE
	if event is InputEventJoypadButton:
		var button: InputEventJoypadButton = event
		return PAD_KEYS.get(button.button_index, KEY_NONE) if button.pressed else KEY_NONE
	if event is InputEventJoypadMotion:
		return _stick(event)
	return KEY_NONE


## A reader starts from where the sticks are, so a stick still pushed when its screen opens
## (down on the menu, then A) is not taken for a push on its way back to rest.
func _init() -> void:
	read_sticks(Input.get_connected_joypads())


## Takes each of `pads`' left stick as it is now: pushed to an end, or at rest.
func read_sticks(pads: Array[int]) -> void:
	for pad in pads:
		for axis: JoyAxis in STICK_KEYS:
			var value: float = Input.get_joy_axis(pad, axis)
			_leaning[Vector2i(pad, axis)] = 0 if absf(value) < STICK_PRESS else (1 if value > 0.0 else -1)


func _stick(motion: InputEventJoypadMotion) -> Key:
	if not STICK_KEYS.has(motion.axis):
		return KEY_NONE
	var which := Vector2i(motion.device, motion.axis)
	var was: int = _leaning.get(which, 0)
	var side: int = was
	if absf(motion.axis_value) >= STICK_PRESS:
		side = 1 if motion.axis_value > 0.0 else -1
	elif absf(motion.axis_value) <= STICK_REST:
		side = 0
	_leaning[which] = side
	if side == 0 or side == was:
		return KEY_NONE
	return STICK_KEYS[motion.axis][0 if side < 0 else 1]
