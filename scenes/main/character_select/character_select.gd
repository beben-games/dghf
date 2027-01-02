class_name CharacterSelect
extends Node2D
## The character select (issue #175): a grid of six portraits between the menu and the
## fight. Only the fighters of the roster are lit and can be picked; every other cell is the
## same black bust with no name.
##
## It is also where players sit down (issue #237). Nobody is seated when it opens. Any button
## on a device, a pad or the keyboard, takes the next seat, and does nothing else: a cursor in
## that player's colour, moved and confirmed by that device alone. So one player sits on the
## device they will play with, whatever they chose with on the menu, and nobody's first press
## starts the fight before the others have sat. Two players may pick the same fighter. The
## fight starts when everyone seated has confirmed, with each player on their device as their
## fighter. Keys read directly on purpose, as in the menu.
##
## In a solo game (issue #261) one player sits and only Jeanne is lit: the other fighters of
## the roster are black busts with no name, like the cells nobody fills yet, until they are
## polished enough for someone testing alone (Ben, 2027-01-01).

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const MENU: String = "res://scenes/main/main.tscn"
const SCREEN := Vector2(1920.0, 1080.0)

const SLOTS: int = 6
const COLUMNS: int = 3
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
## Each further cursor on a cell is drawn this much inside the one before.
const CURSOR_STEP: float = 7.0

const BACKGROUND := Color(0.15, 0.165, 0.21)
const PANEL := Color(0.07, 0.08, 0.11)
const LIT_PANEL := Color(0.2, 0.24, 0.36)
const FRAME_COLOR := Color(0.32, 0.34, 0.42)
const CURSOR_COLOR := Color(1.0, 0.85, 0.3)
const HELP: String = "Arrows, d-pad or stick: move.    Enter, Space, J or (A): pick.    Esc or (B): back."
const JOIN_HELP: String = "Any button on a gamepad or the keyboard joins.    "
## In a solo game (issue #261) nobody joins: the one player sits on the device they play with.
const SOLO_HELP: String = "Any button on the gamepad or the keyboard you play with sits you down.    "
const JOIN: String = "Press any button to join"
const SOLO_JOIN: String = "Press any button to start"

## One player at the select: the device that holds the seat (Devices.NONE for a seat made by
## code, a tool's or a test's), where its cursor is, and whether it has confirmed.
class Picker:
	var device: int = Devices.NONE
	var cursor: int = 0
	var confirmed: bool = false
	var shake: int = 0


var seats: Array[Picker] = []
## The first seat's cursor: what one player alone moves.
var cursor: int:
	get:
		return seats[0].cursor if not seats.is_empty() else 0
	set(value):
		if not seats.is_empty():
			seats[0].cursor = value
var _named: int = 0  # the seat whose fighter's name is shown: the last that moved
var _name: Label
var _ready_line: Label
var _help: Label
## Reads the keyboard and any pad as keys (issue #181).
var _input_read: MenuInput = MenuInput.new()


func _ready() -> void:
	var title := _text(Vector2(0.0, 100.0), 72, "CHOOSE YOUR FIGHTER")
	title.add_theme_color_override("font_color", Color.WHITE)
	_name = _text(Vector2(0.0, cell_rect(SLOTS - 1).end.y + 36.0), 64, "")
	_ready_line = _text(Vector2(0.0, cell_rect(SLOTS - 1).end.y + 120.0), 30, "")
	_help = _text(Vector2(0.0, 990.0), 28, (SOLO_HELP if PocStage.solo else JOIN_HELP) + HELP)
	_show_cursor()


func _physics_process(_delta: float) -> void:
	for seat in seats:
		if seat.shake > 0:
			seat.shake -= 1
			queue_redraw()


## How many players can sit: one in the boss fight, which stays one player, and in a solo game.
func max_seats() -> int:
	return 1 if PocStage.mode == PocStage.Mode.BOSS_FIGHT or PocStage.solo else PocStage.MAX_PLAYERS


## The fighter in a cell, or null for a cell nobody can pick yet.
func character_at(slot: int) -> CharacterData:
	return Roster.ALL[slot] if slot >= 0 and slot < Roster.ALL.size() else null


func is_lit(slot: int) -> bool:
	var character: CharacterData = character_at(slot)
	if character == null or not character.playable:
		return false
	return character == Roster.JEANNE or not PocStage.solo


## The name under the grid: the fighter's under the cursor that moved last, or no name at all.
func name_shown() -> String:
	var at: int = seats[_named].cursor if _named < seats.size() else cursor
	return character_at(at).display_name if is_lit(at) else UNKNOWN_NAME


func shaking() -> bool:
	for seat in seats:
		if seat.shake > 0:
			return true
	return false


## The seat a device holds, or -1.
func seat_of(device: int) -> int:
	for i in seats.size():
		if seats[i].device == device:
			return i
	return -1


## A cell's frame on the screen: three in a row, centred, the fourth under the first.
func cell_rect(slot: int) -> Rect2:
	var cell: Vector2 = PORTRAIT + Vector2(FRAME, FRAME) * 2.0
	var width: float = cell.x * COLUMNS + GAP * (COLUMNS - 1)
	var column: int = slot % COLUMNS
	@warning_ignore("integer_division")
	var row: int = slot / COLUMNS
	return Rect2(Vector2((SCREEN.x - width) * 0.5 + (cell.x + GAP) * column, GRID_TOP + (cell.y + GAP) * row), cell)


## Moves a seat's cursor a cell across or down, wrapping within its row or its column. A seat
## that has confirmed stays where it is.
func move(across: int, down: int, seat: int = 0) -> void:
	_seat_for_code()
	if seat >= seats.size() or seats[seat].confirmed:
		return
	var picker: Picker = seats[seat]
	@warning_ignore("integer_division")
	var rows: int = SLOTS / COLUMNS
	@warning_ignore("integer_division")
	var row: int = posmod(picker.cursor / COLUMNS + down, rows)
	picker.cursor = row * COLUMNS + posmod(picker.cursor % COLUMNS + across, COLUMNS)
	picker.shake = 0
	_named = seat
	_show_cursor()


## A seat picks the fighter under its cursor; a cell nobody can pick only shakes. When
## everyone seated has picked, the fight starts. Returns whether it started.
func confirm(seat: int = 0) -> bool:
	_seat_for_code()
	if seat >= seats.size():
		return false
	var picker: Picker = seats[seat]
	if not is_lit(picker.cursor):
		picker.shake = SHAKE_TICKS
		queue_redraw()
		return false
	picker.confirmed = true
	_named = seat
	_show_cursor()
	for other in seats:
		if not other.confirmed:
			return false
	_start()
	return true


## Everyone has picked: each player on their device as their fighter (issues #236, #237).
func _start() -> void:
	var devices: PackedInt32Array = PackedInt32Array()
	var picks: Array[CharacterData] = []
	for seat in seats:
		devices.append(seat.device)
		picks.append(character_at(seat.cursor))
	# A lone first seat nobody claimed (the screen opened by a tool, confirmed by code): the
	# stage gives its player the keyboard and the first pad, as it does without a select.
	PocStage.seat_devices = devices if devices != PackedInt32Array([Devices.NONE]) else PackedInt32Array()
	PocStage.seat_characters = picks
	# Each fighter wears its own character's skin (issue #255), and Jeanne the game's own,
	# whatever a tool left chosen.
	PocStage.skin_choice = PocStage.DEFAULT_SKIN
	PocStage.story = true
	get_tree().change_scene_to_file(STAGE)


## A first seat held by no device, for a call made by code while nobody has sat: a tool or a
## test moves and picks as one player without a device.
func _seat_for_code() -> void:
	if seats.is_empty():
		seats.append(Picker.new())


## A seat goes back: a pick is taken back; a seat with no pick is left; and when the last
## seat is left, or nobody had sat, the menu returns.
func back(seat: int = 0) -> void:
	if seat < seats.size() and seats[seat].confirmed:
		seats[seat].confirmed = false
		_show_cursor()
		return
	if seat < seats.size():
		seats.remove_at(seat)
	_named = 0
	if seats.is_empty():
		get_tree().change_scene_to_file(MENU)
		return
	_show_cursor()


## A key, or a pad's press read as one (issue #181): the d-pad or the stick moves, A or
## Start picks, B goes back, each for the seat of the device it came from. A press from a
## device that holds no seat takes one (issue #237), and does nothing else: the first seat
## too, so a first press of A starts no fight while the others have yet to sit. Back from a
## device that holds no seat returns to the menu when nobody has sat, and is nothing otherwise.
func _unhandled_input(event: InputEvent) -> void:
	var device: int = Devices.of_event(event)
	if device == Devices.NONE:
		return
	var key: Key = _input_read.key(event)
	var is_key_down: bool = event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo
	var is_button_down: bool = event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed
	if key == KEY_NONE and not is_key_down and not is_button_down:
		return
	var seat: int = seat_of(device)
	if seat < 0:
		if key == KEY_ESCAPE:
			if seats.is_empty():
				back()
			return  # back, from someone who is not in: nothing to go back from
		if seats.size() >= max_seats():
			return
		var joined := Picker.new()
		joined.device = device
		seats.append(joined)
		_named = seats.size() - 1
		_show_cursor()
		return
	match key:
		KEY_LEFT, KEY_A:
			move(-1, 0, seat)
		KEY_RIGHT, KEY_D:
			move(1, 0, seat)
		KEY_UP, KEY_W:
			move(0, -1, seat)
		KEY_DOWN, KEY_S:
			move(0, 1, seat)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
			confirm(seat)
		KEY_ESCAPE:
			back(seat)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), BACKGROUND)
	var font: Font = ThemeDB.fallback_font
	for slot in SLOTS:
		var cell: Rect2 = cell_rect(slot)
		var here: Array[int] = []
		for i in seats.size():
			if seats[i].cursor == slot:
				here.append(i)
				if seats[i].shake > 0:
					cell.position.x += SHAKE_REACH * sin(float(seats[i].shake) * 1.9) * float(seats[i].shake) / float(SHAKE_TICKS)
		var lit: bool = is_lit(slot)
		draw_rect(cell, FRAME_COLOR)
		var inside := Rect2(cell.position + Vector2(FRAME, FRAME), PORTRAIT)
		draw_rect(inside, LIT_PANEL if lit else PANEL)
		var character: CharacterData = character_at(slot)
		if lit and character.portrait != null:
			draw_texture_rect(character.portrait, inside, false)
		elif lit:
			_draw_bust(inside, character)
		else:
			draw_texture_rect(UNKNOWN, inside, false)
		# Each player's cursor: a frame in their colour, one inside the other, with their tag
		# over the cell, filled once they have picked.
		for n in here.size():
			var seat: int = here[n]
			var color: Color = seat_color(seat)
			var ring: Rect2 = cell.grow(-CURSOR_STEP * n)
			draw_rect(ring, color, false, FRAME)
			var tag := Rect2(cell.position + Vector2(8.0 + 84.0 * n, -34.0), Vector2(76.0, 30.0))
			draw_rect(tag, color if seats[seat].confirmed else PANEL)
			draw_rect(tag, color, false, 3.0)
			draw_string(font, tag.position + Vector2(0.0, 23.0), "P%d" % (seat + 1), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 22, PANEL if seats[seat].confirmed else color)


## A fighter with no portrait yet (a prototype): a plain bust in its figure's colour, with its
## working label, so it is told from a cell nobody can pick.
func _draw_bust(inside: Rect2, character: CharacterData) -> void:
	var color: Color = character.figure_color if character.figure_color.a > 0.0 else FRAME_COLOR
	var middle: float = inside.position.x + inside.size.x * 0.5
	draw_rect(Rect2(middle - 44.0, inside.position.y + 48.0, 88.0, 88.0), color.lightened(0.15))
	draw_rect(Rect2(middle - 84.0, inside.position.y + 146.0, 168.0, inside.size.y - 146.0), color)
	draw_string(ThemeDB.fallback_font, Vector2(inside.position.x, inside.end.y - 14.0), character.display_name, HORIZONTAL_ALIGNMENT_CENTER, inside.size.x, 26, Color.WHITE)


## A seat's colour: its player's. One player alone keeps the select's own gold.
func seat_color(seat: int) -> Color:
	if seats.size() == 1:
		return CURSOR_COLOR
	return PocStage.PLAYER_COLORS[seat % PocStage.PLAYER_COLORS.size()].lightened(0.2)


func _show_cursor() -> void:
	if seats.is_empty():
		_name.text = SOLO_JOIN if PocStage.solo else JOIN
		_name.add_theme_color_override("font_color", Color.WHITE)
		_ready_line.text = ""
		queue_redraw()
		return
	_name.text = name_shown()
	var at: int = seats[_named].cursor if _named < seats.size() else cursor
	_name.add_theme_color_override("font_color", seat_color(mini(_named, seats.size() - 1)) if is_lit(at) else Color(0.5, 0.52, 0.6))
	var waiting: int = 0
	for seat in seats:
		if not seat.confirmed:
			waiting += 1
	# With more than one player, who sits where: a device that joined by mistake is seen, and
	# leaves with back.
	var who: PackedStringArray = PackedStringArray()
	for i in seats.size():
		who.append("P%d: %s" % [i + 1, Devices.label(seats[i].device)])
	_ready_line.text = "" if seats.size() < 2 else ("%s     %d of %d have picked" % ["   ".join(who), seats.size() - waiting, seats.size()])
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
