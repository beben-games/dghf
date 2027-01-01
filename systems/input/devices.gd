class_name Devices
extends RefCounted
## What a player can hold (issue #236): the keyboard, or one gamepad. A device is a number:
## KEYBOARD, or a pad's own id as the engine gives it (0 and up). Over Parsec the guests' pads
## reach the host as extra pads in no fixed order, so nothing here ties a pad's id to a player:
## the lobby seats a device on the next free player when it first presses a button.

const KEYBOARD: int = -1
## No one device: nobody sits there yet, or the player holds several (the keyboard and the
## first pad together, on a stage nobody entered from the select).
const NONE: int = -2
## How many pads are looked at when a screen asks "any device".
const MAX_PADS: int = 8


## Every device there is now: the keyboard, then the connected pads, lowest id first.
static func connected() -> Array[int]:
	var devices: Array[int] = [KEYBOARD]
	var pads: Array[int] = Input.get_connected_joypads()
	pads.sort()
	devices.append_array(pads)
	return devices


## What the run's log calls a device.
static func label(device: int) -> String:
	return "keyboard" if device == KEYBOARD else "pad"


## The name of the input action for one of a device's buttons ("kb_light", "pad2_light").
static func action(device: int, bit: int) -> String:
	return ("kb_%s" if device == KEYBOARD else "pad%d_%%s" % device) % Buttons.NAMES[bit]


## The device an event comes from, or NONE for one that is neither a key nor a pad's.
static func of_event(event: InputEvent) -> int:
	if event is InputEventKey:
		return KEYBOARD
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return event.device
	return NONE
