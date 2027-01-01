class_name CharacterSelect
extends Node2D
## The character select (issue #175): a grid of six portraits between the menu and the
## fight. Only the fighters in ROSTER are lit and can be picked; every other cell is the same
## black bust with no name. Player 1 picks, and every player wears that fighter's skin.
## Keys read directly on purpose, as in the menu.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const MENU: String = "res://scenes/main/main.tscn"
const SCREEN := Vector2(1920.0, 1080.0)

const SLOTS: int = 6
const COLUMNS: int = 3
## The fighters who can be picked, in the order of their cells. The rest of the grid is UNKNOWN.
const ROSTER: Array[CharacterData] = [preload("res://data/characters/jeanne.tres")]
const UNKNOWN: Texture2D = preload("res://assets/ui/portraits/unknown_portrait.png")
const UNKNOWN_NAME: String = "???"

## A portrait is drawn at its own size, never scaled, inside a frame this thick.
const PORTRAIT := Vector2(256.0, 256.0)
const FRAME: float = 8.0
const GAP: float = 40.0
const GRID_TOP: float = 240.0
## A cell that cannot be picked shakes this many ticks, this far, when it is confirmed.
const SHAKE_TICKS: int = 14
const SHAKE_REACH: float = 10.0

const BACKGROUND := Color(0.15, 0.165, 0.21)
const PANEL := Color(0.07, 0.08, 0.11)
const LIT_PANEL := Color(0.2, 0.24, 0.36)
const FRAME_COLOR := Color(0.32, 0.34, 0.42)
const CURSOR_COLOR := Color(1.0, 0.85, 0.3)

var cursor: int = 0
var _shake: int = 0  # ticks of shaking left, on the cursor's cell
var _name: Label
## Reads the keyboard and any pad as keys (issue #181).
var _input_read: MenuInput = MenuInput.new()


func _ready() -> void:
	var title := _text(Vector2(0.0, 100.0), 72, "CHOOSE YOUR FIGHTER")
	title.add_theme_color_override("font_color", Color.WHITE)
	_name = _text(Vector2(0.0, cell_rect(SLOTS - 1).end.y + 36.0), 64, "")
	_text(Vector2(0.0, 990.0), 28, "Arrows, the d-pad or the stick: move.    Enter, Space, J or (A): fight.    Esc or (B): back to the menu.")
	_show_cursor()


func _physics_process(_delta: float) -> void:
	if _shake > 0:
		_shake -= 1
		queue_redraw()


## The fighter in a cell, or null for a cell nobody can pick yet.
func character_at(slot: int) -> CharacterData:
	return ROSTER[slot] if slot >= 0 and slot < ROSTER.size() else null


func is_lit(slot: int) -> bool:
	var character: CharacterData = character_at(slot)
	return character != null and character.playable


## The name under the grid: the fighter's under the cursor, or no name at all.
func name_shown() -> String:
	return character_at(cursor).display_name if is_lit(cursor) else UNKNOWN_NAME


func shaking() -> bool:
	return _shake > 0


## A cell's frame on the screen: three in a row, centred, the fourth under the first.
func cell_rect(slot: int) -> Rect2:
	var cell: Vector2 = PORTRAIT + Vector2(FRAME, FRAME) * 2.0
	var width: float = cell.x * COLUMNS + GAP * (COLUMNS - 1)
	var column: int = slot % COLUMNS
	@warning_ignore("integer_division")
	var row: int = slot / COLUMNS
	return Rect2(Vector2((SCREEN.x - width) * 0.5 + (cell.x + GAP) * column, GRID_TOP + (cell.y + GAP) * row), cell)


## Moves the cursor a cell across or down, wrapping within its row or its column.
func move(across: int, down: int) -> void:
	@warning_ignore("integer_division")
	var rows: int = SLOTS / COLUMNS
	@warning_ignore("integer_division")
	var row: int = posmod(cursor / COLUMNS + down, rows)
	cursor = row * COLUMNS + posmod(cursor % COLUMNS + across, COLUMNS)
	_shake = 0
	_show_cursor()


## Starts the fight as the fighter under the cursor. A cell nobody can pick only shakes.
func confirm(device: int = Devices.NONE) -> bool:
	if not is_lit(cursor):
		_shake = SHAKE_TICKS
		queue_redraw()
		return false
	# Whoever picks is player 1, on the device they picked with (issue #236).
	PocStage.seat_devices = PackedInt32Array([device]) if device != Devices.NONE else PackedInt32Array()
	PocStage.skin_choice = character_at(cursor).skin
	PocStage.story = true
	get_tree().change_scene_to_file(STAGE)
	return true


func back() -> void:
	get_tree().change_scene_to_file(MENU)


## A key, or a pad's press read as one (issue #181): the d-pad or the stick moves, A or
## Start picks, B goes back.
func _unhandled_input(event: InputEvent) -> void:
	match _input_read.key(event):
		KEY_LEFT, KEY_A:
			move(-1, 0)
		KEY_RIGHT, KEY_D:
			move(1, 0)
		KEY_UP, KEY_W:
			move(0, -1)
		KEY_DOWN, KEY_S:
			move(0, 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
			confirm(Devices.of_event(event))
		KEY_ESCAPE:
			back()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), BACKGROUND)
	for slot in SLOTS:
		var cell: Rect2 = cell_rect(slot)
		if slot == cursor and _shake > 0:
			cell.position.x += SHAKE_REACH * sin(float(_shake) * 1.9) * float(_shake) / float(SHAKE_TICKS)
		var lit: bool = is_lit(slot)
		draw_rect(cell, CURSOR_COLOR if slot == cursor else FRAME_COLOR)
		var inside := Rect2(cell.position + Vector2(FRAME, FRAME), PORTRAIT)
		draw_rect(inside, LIT_PANEL if lit else PANEL)
		draw_texture_rect(character_at(slot).portrait if lit else UNKNOWN, inside, false)


func _show_cursor() -> void:
	_name.text = name_shown()
	_name.add_theme_color_override("font_color", CURSOR_COLOR if is_lit(cursor) else Color(0.5, 0.52, 0.6))
	queue_redraw()


func _text(at: Vector2, size: int, text: String) -> Label:
	var label := Label.new()
	label.position = at
	label.size.x = SCREEN.x
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	add_child(label)
	return label
