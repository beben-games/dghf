extends Node2D
## The sandbox's menu (issue #54). The game opens here, on Solo and Co-op (issue #261; Ben,
## 2027-01-01: "I don't want solo testers to play something other than Jeanne"), and the one
## picked lists what it can start, the level first (Ben, 2026-12-30): Solo the level, the boss
## fight and the sandbox, for one player as Jeanne; Co-op the level and the sandbox, with
## every character of the roster and players joining. Keys read directly on purpose: it is a
## menu, not a player's input.

const CHARACTER_SELECT: String = "res://scenes/main/character_select/character_select.tscn"
const SCREEN := Vector2(1920.0, 1080.0)

const SOLO: int = 0
const COOP: int = 1
const PARTIES: Array[String] = ["Solo", "Co-op"]
const CHOICES: Array[String] = ["Test Level 1 - Domrémy", "Boss fight", "Sandbox"]
## What each choice starts, in the same order.
const MODES: Array[PocStage.Mode] = [PocStage.Mode.MELEE, PocStage.Mode.BOSS_FIGHT, PocStage.Mode.SANDBOX]
## What Co-op lists, as indexes into CHOICES: not the boss fight, which seats one player.
const COOP_CHOICES: Array[int] = [0, 2]

## What each choice is, in the same order: the lines under the list of a party.
const WHAT: Array[String] = [
	"Test Level 1: the English camp at Domrémy, three arenas of waves along a stage nearly five screens wide, with results at the end.",
	"Boss fight: the Captain, with strings, tells and a grab, under a fighting-game camera that zooms on the two of you.",
	"Sandbox: an empty stage that scrolls freely; add the enemies you want, and they stand still until told.",
]
const PARTY_WHAT: String = "Solo: one player, as Jeanne.\nCo-op: up to three players, on this machine or over Parsec, each as the character they pick. The caster and the fast one are prototypes."
const JOIN_WHAT: String = "On the next screen, and in the fight, any button on another gamepad, or on the keyboard, joins a player."
const HELP: String = "Up and down, then Enter or Space; on a pad, the d-pad or the stick, then (A)."
const BACK_HELP: String = "    Esc or (B): back."
const FIGHT_HELP: String = "In the fight, Tab or (Start) opens the pause menu with every key."
## The lines of text under the lists keep this far from the screen's sides, and wrap.
const MARGIN: float = 80.0

## The party picked last, SOLO or COOP: where the menu's first list opens, so players back
## from a co-op game are on Co-op. Solo when the game opens.
static var party: int = SOLO

var _picking_party: bool = true  # the first list, Solo and Co-op; then the party's levels
var _choice: int = 0  # the line selected in the list shown
var _labels: Array[Label] = []
var _help: Label
var _what: Label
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
	_help = _wrapped(_text(Vector2(MARGIN, 750.0), 28, ""))
	_what = _wrapped(_text(Vector2(MARGIN, 850.0), 24, ""))
	_choice = party
	_show_choice()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.15, 0.165, 0.21))


## A key, or a pad's press read as one (issue #181).
func _unhandled_input(event: InputEvent) -> void:
	match _input_read.key(event):
		KEY_UP, KEY_W:
			_choice = posmod(_choice - 1, _lines().size())
			_show_choice()
		KEY_DOWN, KEY_S:
			_choice = posmod(_choice + 1, _lines().size())
			_show_choice()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
			_pick()
		KEY_ESCAPE:
			_back()
		KEY_1:
			_pick_line(0)
		KEY_2:
			_pick_line(1)
		KEY_3:
			_pick_line(2)


## The list shown: the two parties, or what the party picked can start.
func _lines() -> Array[String]:
	if _picking_party:
		return PARTIES
	var lines: Array[String] = []
	for choice in _modes():
		lines.append(CHOICES[choice])
	return lines


## What the party picked can start, as indexes into CHOICES and MODES.
func _modes() -> Array[int]:
	if party == COOP:
		return COOP_CHOICES
	var all: Array[int] = []
	for i in CHOICES.size():
		all.append(i)
	return all


## A number key picks its line, when the list has one.
func _pick_line(line: int) -> void:
	if line < _lines().size():
		_choice = line
		_pick()


## The line selected is picked: a party opens its list, on its first line; a level starts.
func _pick() -> void:
	if not _picking_party:
		_start()
		return
	party = _choice
	_picking_party = false
	_choice = 0
	_show_choice()


## From a party's list, back to the two parties, on the one it came from.
func _back() -> void:
	if _picking_party:
		return
	_picking_party = true
	_choice = party
	_show_choice()


## Starts the line selected in the list of the party picked.
func _start() -> void:
	PocStage.mode = MODES[_modes()[_choice]]
	PocStage.solo = party == SOLO
	# The character select comes first (issue #175), and starts the fight.
	get_tree().change_scene_to_file(CHARACTER_SELECT)
	# A run started here writes its log and counts in the profile (issue #172).
	PocStage.log_runs = true


func _show_choice() -> void:
	var lines: Array[String] = _lines()
	for i in _labels.size():
		_labels[i].visible = i < lines.size()
		if i < lines.size():
			_labels[i].text = ("> %s <" if i == _choice else "%s") % lines[i]
		_labels[i].add_theme_color_override("font_color", Color(1.0, 0.85, 0.3) if i == _choice else Color.WHITE)
	_help.text = HELP + ("" if _picking_party else BACK_HELP) + "\n" + FIGHT_HELP
	_what.text = PARTY_WHAT if _picking_party else _what_of_the_list()


## What each line of the party's list is, and for Co-op how players join.
func _what_of_the_list() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for choice in _modes():
		lines.append(WHAT[choice])
	if party == COOP:
		lines.append(JOIN_WHAT)
	return "\n".join(lines)


## A label kept between the screen's margins: centred, its long lines wrapped, not run off
## the right edge as the menu's were.
func _wrapped(label: Label) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size.x = SCREEN.x - 2.0 * MARGIN
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _text(at: Vector2, size: int, text: String) -> Label:
	var label := Label.new()
	label.position = at
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	add_child(label)
	return label
