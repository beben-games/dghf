class_name DialogueBox
extends Node2D
## The box a dialogue is read in (issue #176): one line at a time, the speaker's portrait at
## its own size beside the text, on the left for a player and on the right for anyone else,
## with the speaker's name over the line. It only shows and counts lines: whoever owns it
## holds the fight while `showing`, and reads the buttons.
##
## It sits at the top of the screen: the fighters stand on the lanes, in the bottom third.

signal finished

## The whole width of the screen, so the bars, the help line and the wave's count are under
## it while it shows, not peeking round it.
const BOX := Rect2(16.0, 12.0, 1888.0, 296.0)
const PORTRAIT := Vector2(256.0, 256.0)
const FRAME: float = 8.0
const PAD: float = 28.0
const NAME_HEIGHT: float = 52.0
const HINT: String = "J or Space: next        Esc: skip"

const PANEL := Color(0.05, 0.06, 0.09, 0.92)
const EDGE := Color(0.32, 0.34, 0.42)
const FACE_PANEL := Color(0.2, 0.24, 0.36)
const PLAYER_NAME := Color(1.0, 0.85, 0.3)
const OTHER_NAME := Color(0.95, 0.55, 0.45)

var dialogue: Dialogue
var index: int = 0
var showing: bool = false
var _name: Label
var _text: Label
var _hint: Label


func _ready() -> void:
	visible = false
	_name = _label(36)
	_text = _label(40)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint = _label(22)
	_hint.text = HINT
	_hint.add_theme_color_override("font_color", Color(0.7, 0.72, 0.8))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## Shows `given` from its first line. A dialogue with no line shows nothing.
func start(given: Dialogue) -> void:
	if given == null or given.size() == 0:
		return
	dialogue = given
	index = 0
	showing = true
	_show()


## The next line, or the end after the last one.
func advance() -> void:
	if not showing:
		return
	index += 1
	if index >= dialogue.size():
		_close()
	else:
		_show()


## Every line left is dismissed.
func skip() -> void:
	if showing:
		_close()


func speaker() -> CharacterData:
	return dialogue.speaker_at(index) if dialogue != null else null


func line() -> String:
	return dialogue.line_at(index) if dialogue != null else ""


## A player's portrait is on the left of the box, anyone else's on the right.
func on_left() -> bool:
	var who: CharacterData = speaker()
	return who != null and who.playable


func portrait_rect() -> Rect2:
	var top: float = BOX.position.y + (BOX.size.y - PORTRAIT.y) * 0.5
	var inset: float = (BOX.size.y - PORTRAIT.y) * 0.5
	return Rect2(Vector2(BOX.position.x + inset if on_left() else BOX.end.x - inset - PORTRAIT.x, top), PORTRAIT)


func text_rect() -> Rect2:
	var face: Rect2 = portrait_rect()
	var left: float = face.end.x + PAD if on_left() else BOX.position.x + PAD
	var right: float = BOX.end.x - PAD if on_left() else face.position.x - PAD
	return Rect2(left, BOX.position.y + PAD * 0.5, right - left, BOX.size.y - PAD)


func _close() -> void:
	showing = false
	visible = false
	finished.emit()


func _show() -> void:
	visible = true
	var who: CharacterData = speaker()
	var area: Rect2 = text_rect()
	_name.text = who.display_name.to_upper() if who != null else ""
	_name.add_theme_color_override("font_color", PLAYER_NAME if on_left() else OTHER_NAME)
	_name.position = area.position
	_name.size = Vector2(area.size.x, NAME_HEIGHT)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if on_left() else HORIZONTAL_ALIGNMENT_RIGHT
	_text.text = line()
	_text.position = area.position + Vector2(0.0, NAME_HEIGHT)
	_text.size = Vector2(area.size.x, area.size.y - NAME_HEIGHT - 34.0)
	_hint.position = Vector2(area.position.x, area.end.y - 34.0)
	_hint.size = Vector2(area.size.x, 30.0)
	queue_redraw()


func _draw() -> void:
	if not showing:
		return
	draw_rect(BOX.grow(4.0), EDGE)
	draw_rect(BOX, PANEL)
	var face: Rect2 = portrait_rect()
	draw_rect(face.grow(FRAME), EDGE)
	draw_rect(face, FACE_PANEL)
	var who: CharacterData = speaker()
	if who != null and who.portrait != null:
		draw_texture_rect(who.portrait, face, false)


func _label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	add_child(label)
	return label
