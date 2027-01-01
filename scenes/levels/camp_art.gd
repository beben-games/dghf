class_name CampArt
extends Node2D
## The camp's floor and backdrop as art (issue #139): the mud road with a rut
## on each lane, the tents, and the far valley with the village's smoke. Where
## each piece goes is docs/design/2026-12-20-camp-stage.md, "How the mock-up
## lays them", and every number here is that note's: proposed.
##
## Three layers, each one node that draws a list of textured rectangles laid
## once for the whole stage, and a fourth for the smoke. A layer slower than
## the camera is moved, not redrawn: the stage calls follow() once a tick.
## Only the smoke redraws, when its frame changes. A piece whose image is
## missing is left out, and the stage draws its plain ground if there is no
## road.

const SCREEN := Vector2(1920.0, 1080.0)
const TICKS_A_SECOND: int = 60
## Every layer goes on this far past what the camera can show, so a shake never shows an edge.
const BLEED: float = 64.0
## What stands in for the far layer when its image is missing.
const SKY := Color(0.54, 0.576, 0.65)

## The road: three strips, in their order, from the horizon down, at the camera's speed.
const ROAD_TOP: float = 780.0
const ROAD_PARTS: int = 3
const ROAD_PERIOD: float = 2088.0
## A rut is centred on each lane line and repeats on its own.
const RUT_PERIOD: float = 792.0
## The tents: four panels, in their order, twelve pixels under the horizon so
## their ground overlaps the road's grass.
const TENTS_BOTTOM: float = 792.0
const TENTS_PARTS: int = 4
const TENTS_PERIOD: float = 2784.0
const TENTS_SPEED: float = 0.5
## The far layer, drawn once: at this speed its 2,376 pixels last three screens of stage. A
## longer stage slows it so that they last to its end (issue #62): see `_far_speed`.
const FAR_SCALE: float = 3.0
const FAR_HORIZON_ROW: float = 243.0
const FAR_HORIZON_Y: float = 575.0
const FAR_SPEED: float = 0.118
## The smoke's columns: the bottom centre of each, in the far image's pixels.
## Each is this many frames ahead of the one before. The sheet's numbers are
## camp_smoke.json's.
const SMOKE_AT: Array[Vector2] = [Vector2(500.0, 236.0), Vector2(640.0, 238.0)]
const SMOKE_AHEAD: int = 5
const SMOKE_CELL := Vector2(96.0, 192.0)
const SMOKE_FRAMES: int = 16
const SMOKE_COLUMNS: int = 4
const SMOKE_FPS: int = 8

## Where the images are read from.
static var tiles: String = "res://assets/tiles/camp"
static var backgrounds: String = "res://assets/backgrounds/camp"

## Back to front. The smoke is the far layer's child, so it moves with it.
var far: Layer = Layer.new()
var tents: Layer = Layer.new()
var ground: Layer = Layer.new()
var smoke: Smoke = Smoke.new()

var _width: float = SCREEN.x
var _rut: Texture2D
## How many of the ground's pieces are the road; the ruts come after.
var _road_pieces: int = 0


func _init() -> void:
	# Under the stage's own lines and everything that fights.
	z_index = -1
	far.speed = FAR_SPEED
	tents.speed = TENTS_SPEED
	add_child(far)
	far.add_child(smoke)
	add_child(tents)
	add_child(ground)


## Lays every layer for a stage `width` wide, with a rut on each of `lanes`.
func setup(width: float, lanes: PackedFloat32Array) -> void:
	_width = width
	far.speed = _far_speed()
	_lay_far()
	tents.pieces.clear()
	var panels: Array[Texture2D] = _parts(backgrounds.path_join("camp_tents_%d.png"), TENTS_PARTS)
	if not panels.is_empty():
		_lay_loop(tents, panels, TENTS_PERIOD, TENTS_BOTTOM - panels[0].get_height(), _reach(TENTS_SPEED))
	tents.queue_redraw()
	ground.pieces.clear()
	var strips: Array[Texture2D] = _parts(tiles.path_join("camp_road_%d.png"), ROAD_PARTS)
	if not strips.is_empty():
		_lay_loop(ground, strips, ROAD_PERIOD, ROAD_TOP, _reach(1.0))
		# The last row again under the screen, for a shake that lifts the view.
		for i in ground.pieces.size():
			var strip: Piece = ground.pieces[i]
			ground.pieces.append(Piece.new(strip.texture, Rect2(strip.rect.position.x, strip.rect.end.y, strip.rect.size.x, BLEED), Rect2(0.0, strip.region.size.y - 1.0, strip.region.size.x, 1.0)))
	_road_pieces = ground.pieces.size()
	_rut = _texture(tiles.path_join("camp_rut.png"))
	set_lanes(lanes)


## Moves the ruts to `lanes`, the stage's lane lines. A lane that is not on the road has none.
func set_lanes(lanes: PackedFloat32Array) -> void:
	ground.pieces.resize(_road_pieces)
	if _rut != null:
		var size: Vector2 = _rut.get_size()
		var half: float = roundf(size.y / 2.0)
		for y in lanes:
			if y - half < ROAD_TOP or y - half + size.y > SCREEN.y:
				continue
			var x: float = floorf(-BLEED / RUT_PERIOD) * RUT_PERIOD
			while x < _reach(1.0):
				ground.pieces.append(Piece.new(_rut, Rect2(x, y - half, size.x, size.y), Rect2(Vector2.ZERO, size)))
				x += RUT_PERIOD
	ground.queue_redraw()


## Whether the road is drawn. Without it the stage draws its plain ground.
func has_floor() -> bool:
	return _road_pieces > 0


## Once a tick, after the camera moved: `camera_x` is the centre of its view
## before the shake. A layer's place on screen is its speed times the view's
## left edge, as on the mock-up; counting from the view's centre keeps that
## true when the boss fight's camera comes closer.
func follow(camera_x: float, tick: int) -> void:
	for layer: Layer in [far, tents, ground]:
		layer.position.x = (camera_x - SCREEN.x / 2.0) * (1.0 - layer.speed)
	smoke.play(tick)


## The frame of the smoke's sheet that column `column` shows on `tick`.
static func smoke_frame(tick: int, column: int) -> int:
	@warning_ignore("integer_division")
	return (tick * SMOKE_FPS / TICKS_A_SECOND + column * SMOKE_AHEAD) % SMOKE_FRAMES


## Where `frame` is on the smoke's sheet.
static func smoke_region(frame: int) -> Rect2:
	@warning_ignore("integer_division")
	return Rect2(Vector2(frame % SMOKE_COLUMNS, frame / SMOKE_COLUMNS) * SMOKE_CELL, SMOKE_CELL)


## How far right a layer of `speed` is ever seen: the view's right edge at the stage's end, and the bleed.
func _reach(speed: float) -> float:
	return (_width - SCREEN.x) * speed + SCREEN.x + BLEED


## The far layer's speed for this stage: the note's, or slower on a stage so long that the
## image would run out before its end and show its stretched edge.
func _far_speed() -> float:
	var image: Texture2D = _texture(backgrounds.path_join("camp_far.png"))
	if image == null or _width <= SCREEN.x:
		return FAR_SPEED
	return minf(FAR_SPEED, (image.get_width() * FAR_SCALE - SCREEN.x) / (_width - SCREEN.x))


## The far image once, three times its size, its edge columns stretched into
## the bleed, and the smoke standing on it. A plain sky if there is no image.
func _lay_far() -> void:
	far.pieces.clear()
	far.backing = Rect2()
	smoke.columns.clear()
	smoke.texture = null
	var image: Texture2D = _texture(backgrounds.path_join("camp_far.png"))
	if image == null:
		far.backing = Rect2(-BLEED, -BLEED, _reach(FAR_SPEED) + BLEED, SCREEN.y + BLEED * 2.0)
	else:
		var size: Vector2 = image.get_size()
		var top: float = FAR_HORIZON_Y - FAR_HORIZON_ROW * FAR_SCALE
		var shown := Rect2(0.0, top, size.x * FAR_SCALE, size.y * FAR_SCALE)
		far.pieces.append(Piece.new(image, shown, Rect2(Vector2.ZERO, size)))
		far.pieces.append(Piece.new(image, Rect2(-BLEED, top, BLEED, shown.size.y), Rect2(0.0, 0.0, 1.0, size.y)))
		far.pieces.append(Piece.new(image, Rect2(shown.end.x, top, maxf(_reach(FAR_SPEED) - shown.end.x, BLEED), shown.size.y), Rect2(size.x - 1.0, 0.0, 1.0, size.y)))
		smoke.texture = _texture(backgrounds.path_join("camp_smoke.png"))
		if smoke.texture != null:
			var column: Vector2 = SMOKE_CELL * FAR_SCALE
			for at in SMOKE_AT:
				smoke.columns.append(Rect2(at.x * FAR_SCALE - column.x / 2.0, top + at.y * FAR_SCALE - column.y, column.x, column.y))
	far.queue_redraw()
	smoke.queue_redraw()


## Lays `parts` side by side in their order, again and again, with part 1's
## left edge on the stage's start, from the bleed on the left to `to`.
func _lay_loop(layer: Layer, parts: Array[Texture2D], period: float, top: float, to: float) -> void:
	var step: float = period / parts.size()
	var index: int = floori(-BLEED / step)
	while index * step < to:
		var part: Texture2D = parts[posmod(index, parts.size())]
		layer.pieces.append(Piece.new(part, Rect2(Vector2(index * step, top), part.get_size()), Rect2(Vector2.ZERO, part.get_size())))
		index += 1


## The `count` images of a loop, `pattern` with 1 to `count`. None if one is missing: a loop joins only whole.
static func _parts(pattern: String, count: int) -> Array[Texture2D]:
	var parts: Array[Texture2D] = []
	for i in count:
		var part: Texture2D = _texture(pattern % (i + 1))
		if part == null:
			return []
		parts.append(part)
	return parts


## The imported image at `path`, or null. A built game has only the import, so the file is never read.
static func _texture(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null


## One textured rectangle: the part `region` of `texture`, drawn over `rect` of its layer.
class Piece:
	extends RefCounted

	var texture: Texture2D
	var rect: Rect2
	var region: Rect2

	func _init(of: Texture2D, at: Rect2, from: Rect2) -> void:
		texture = of
		rect = at
		region = from


## A layer: its pieces, drawn once, and its share of the camera's speed.
class Layer:
	extends Node2D

	var speed: float = 1.0
	var pieces: Array[Piece] = []
	## Filled with the sky's colour under the pieces, when it has an area.
	var backing: Rect2

	func _draw() -> void:
		if backing.has_area():
			draw_rect(backing, CampArt.SKY)
		for piece in pieces:
			draw_texture_rect_region(piece.texture, piece.rect, piece.region)


## The village's smoke: the same sheet at each column, each on its own frame.
class Smoke:
	extends Node2D

	var texture: Texture2D
	## Where each column is drawn, in the far layer.
	var columns: Array[Rect2] = []
	## The first column's frame.
	var frame: int = 0
	var _tick: int = 0

	## Shows `tick`'s frames, and redraws only when they changed.
	func play(tick: int) -> void:
		_tick = tick
		var now: int = CampArt.smoke_frame(tick, 0)
		if now != frame:
			frame = now
			queue_redraw()

	func _draw() -> void:
		for i in columns.size():
			draw_texture_rect_region(texture, columns[i], CampArt.smoke_region(CampArt.smoke_frame(_tick, i)))
