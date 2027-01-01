extends Node2D
## The sandbox's menu (issue #54): pick the level, the boss fight or the sandbox. The game
## opens here, on the level (Ben, 2026-12-30). Keys read directly on purpose: it is a menu,
## not a player's input.

const CHARACTER_SELECT: String = "res://scenes/main/character_select/character_select.tscn"
const SCREEN := Vector2(1920.0, 1080.0)

const CHOICES: Array[String] = ["Test Level 1 - Domrémy", "Boss fight", "Sandbox"]
## What each choice starts, in the same order.
const MODES: Array[PocStage.Mode] = [PocStage.Mode.MELEE, PocStage.Mode.BOSS_FIGHT, PocStage.Mode.SANDBOX]

var _choice: int = 0  # index into CHOICES
var _labels: Array[Label] = []
## Reads the keyboard and any pad as keys (issue #181).
var _input_read: MenuInput = MenuInput.new()


func _ready() -> void:
	var title := _text(Vector2(0.0, 240.0), 84, "Hundred Years' War sandbox")
	title.size.x = SCREEN.x
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in CHOICES.size():
		_labels.append(_text(Vector2(0.0, 460.0 + 90.0 * i), 56, CHOICES[i]))
	for label in _labels:
		label.size.x = SCREEN.x
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var help := _text(Vector2(0.0, 760.0), 28, "Up and down, then Enter or Space; on a pad, the d-pad or the stick, then (A).    In the fight, Tab or (Start) opens the pause menu with every key.")
	help.size.x = SCREEN.x
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var what := _text(Vector2(0.0, 820.0), 24, "Test Level 1: the English camp at Domrémy, three arenas of waves along a stage nearly five screens wide, with results at the end.    Boss fight: the Captain, with strings, tells and a grab, under a fighting-game camera that zooms on the two of you.\nSandbox: an empty stage that scrolls freely; add the enemies you want, and they stand still until told.\nIn the level and the sandbox, any button on another gamepad, or on the keyboard, joins a player.")
	what.size.x = SCREEN.x
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_show_choice()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.15, 0.165, 0.21))


## A key, or a pad's press read as one (issue #181).
func _unhandled_input(event: InputEvent) -> void:
	match _input_read.key(event):
		KEY_UP, KEY_W:
			_choice = posmod(_choice - 1, CHOICES.size())
			_show_choice()
		KEY_DOWN, KEY_S:
			_choice = posmod(_choice + 1, CHOICES.size())
			_show_choice()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
			_start(Devices.of_event(event))
		KEY_1:
			_choice = 0
			_start(Devices.of_event(event))
		KEY_2:
			_choice = 1
			_start(Devices.of_event(event))
		KEY_3:
			_choice = 2
			_start(Devices.of_event(event))


## `device` is what chose: it holds the first seat of the character select (issue #237).
func _start(device: int = Devices.NONE) -> void:
	PocStage.mode = MODES[_choice]
	CharacterSelect.opener = device
	# The character select comes first (issue #175), and starts the fight.
	get_tree().change_scene_to_file(CHARACTER_SELECT)
	# A run started here writes its log and counts in the profile (issue #172).
	PocStage.log_runs = true


func _show_choice() -> void:
	for i in _labels.size():
		_labels[i].text = ("> %s <" if i == _choice else "%s") % CHOICES[i]
		_labels[i].add_theme_color_override("font_color", Color(1.0, 0.85, 0.3) if i == _choice else Color.WHITE)


func _text(at: Vector2, size: int, text: String) -> Label:
	var label := Label.new()
	label.position = at
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	add_child(label)
	return label
