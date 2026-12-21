class_name InputStrip
extends Node2D
## The input history (issue #122): for each player, the last inputs the game
## read, newest on top, each with the ticks it was held. A debug view: it reads
## PlayerInput after the fighters have, changes nothing, and shows a replay's
## inputs as well as a pad's.
##
## One column per player, in the order the stage's players are. A row is the
## stick as it was pushed, the buttons held with it, and for how many ticks.

## Rows kept and shown per player.
const ROWS: int = 14
const ROW_HEIGHT: float = 34.0
const COLUMN_GAP: float = 440.0  # the players' bars are this far apart
const WIDTH: float = 250.0
const FONT_SIZE: int = 20
const DIRECTIONS: int = Buttons.LEFT | Buttons.RIGHT | Buttons.UP | Buttons.DOWN

var _rows: Array[Array] = []  # per column: [[mask, ticks], ...], newest first


## Reads every fighter's input of this tick. Call once a tick, after they ticked.
func tick(fighters: Array[Fighter]) -> void:
	for i in fighters.size():
		read(i, fighters[i].input.mask())


## One tick of `mask` for column `column`.
func read(column: int, mask: int) -> void:
	while _rows.size() <= column:
		_rows.append([])
	var rows: Array = _rows[column]
	if not rows.is_empty() and rows[0][0] == mask:
		rows[0][1] += 1
	else:
		rows.push_front([mask, 1])
		if rows.size() > ROWS:
			rows.resize(ROWS)
	if visible:
		queue_redraw()


func columns() -> int:
	return _rows.size()


## Column `column`'s rows, newest first: each the mask and the ticks it was held.
func rows(column: int) -> Array:
	return _rows[column].duplicate(true)


func clear() -> void:
	_rows.clear()
	queue_redraw()


## Where the stick was pushed, as on screen: x -1 left to 1 right, y -1 up to 1 down.
static func arrow(mask: int) -> Vector2i:
	return Vector2i(
		int(mask & Buttons.RIGHT != 0) - int(mask & Buttons.LEFT != 0),
		int(mask & Buttons.DOWN != 0) - int(mask & Buttons.UP != 0))


## A short label for each button held in `mask`, in the order of Buttons.NAMES: the
## initials of its name (light L, heavy H, guard G, lane_up LU), with dodge as D for dash.
static func buttons(mask: int) -> PackedStringArray:
	var labels: PackedStringArray = PackedStringArray()
	for bit: int in Buttons.NAMES:
		if bit & DIRECTIONS or mask & bit == 0:
			continue
		var label: String = ""
		for word in Buttons.NAMES[bit].split("_", false):
			label += word[0].to_upper()
		labels.append(label)
	return labels


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	for column in _rows.size():
		var rows: Array = _rows[column]
		if rows.is_empty():
			continue
		var left: float = COLUMN_GAP * column
		draw_rect(Rect2(left, 0.0, WIDTH, ROW_HEIGHT * rows.size() + 8.0), Color(0.05, 0.05, 0.07, 0.6))
		for i in rows.size():
			var mask: int = rows[i][0]
			var top: float = 4.0 + ROW_HEIGHT * i
			# Older rows fade, so the eye starts at the top.
			var ink := Color(1.0, 1.0, 1.0, 1.0 - 0.045 * i)
			_draw_stick(Vector2(left + 22.0, top + ROW_HEIGHT * 0.5), arrow(mask), ink)
			var x: float = left + 46.0
			for label in buttons(mask):
				var wide: float = maxf(26.0, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 12.0)
				draw_rect(Rect2(x, top + 3.0, wide, ROW_HEIGHT - 8.0), Color(0.85, 0.7, 0.25, ink.a))
				draw_string(font, Vector2(x, top + ROW_HEIGHT - 11.0), label, HORIZONTAL_ALIGNMENT_CENTER, wide, FONT_SIZE, Color(0.08, 0.08, 0.1, ink.a))
				x += wide + 4.0
			var ticks: int = rows[i][1]
			draw_string(font, Vector2(left, top + ROW_HEIGHT - 11.0), str(ticks) if ticks < 1000 else "999+", HORIZONTAL_ALIGNMENT_RIGHT, WIDTH - 8.0, FONT_SIZE, Color(ink.r, ink.g, ink.b, ink.a * 0.75))


## The stick at `centre`: a dot at rest, or an arrow the way it was pushed.
func _draw_stick(centre: Vector2, way: Vector2i, ink: Color) -> void:
	if way == Vector2i.ZERO:
		draw_circle(centre, 3.0, Color(ink.r, ink.g, ink.b, ink.a * 0.5))
		return
	var along: Vector2 = Vector2(way).normalized()
	var tip: Vector2 = centre + along * 11.0
	var across: Vector2 = along.orthogonal()
	draw_line(centre - along * 11.0, tip - along * 4.0, ink, 4.0)
	draw_colored_polygon(PackedVector2Array([tip, tip - along * 10.0 + across * 7.0, tip - along * 10.0 - across * 7.0]), ink)
