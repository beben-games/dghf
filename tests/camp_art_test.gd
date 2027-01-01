extends SceneTree
## Checks the camp's art in the stage (issue #139,
## docs/design/2026-12-20-camp-stage.md): every loop repeats at its stated
## period and leaves no gap anywhere the camera goes, the layers scroll at their
## stated fractions of the camera, the ruts follow the stage's lanes, the smoke
## plays where and when the note says, and the stage still builds with no art.
## Run: godot --headless --path . -s tests/camp_art_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const W: float = 1920.0
const MELEE_WIDTH: float = 5760.0
const LANES: PackedFloat32Array = [900.0, 950.0, 1000.0]
## The strongest shake a hit asks for today (the super fireball's), which moves the view sideways.
const SHAKE: float = 16.0

var _failures: int = 0
var _made: Array[Node] = []


func _initialize() -> void:
	_test_the_numbers_are_the_notes()
	_test_the_road_repeats_every_2088()
	_test_the_tents_repeat_every_2784()
	_test_the_far_layer_is_drawn_once_at_three_times()
	_test_the_ruts_sit_on_the_lanes()
	_test_the_smoke()
	_test_no_layer_shows_a_gap()
	_test_it_is_a_few_rectangles()
	_test_the_textures_come_from_the_import()
	_stage_tests()


## The stage needs the tree running for its _ready, so this waits for the first frame.
func _stage_tests() -> void:
	await process_frame
	_test_the_layers_scroll_at_their_fractions()
	_test_the_ruts_follow_the_depth_preset()
	_test_the_boss_fight_and_the_sandbox_draw_it_too()
	_test_the_stage_builds_without_the_art()
	for node in _made:
		node.free()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


## The camp's art laid for a stage `width` wide, outside any stage.
func _art(width: float = MELEE_WIDTH) -> CampArt:
	var art := CampArt.new()
	art.setup(width, LANES)
	_made.append(art)
	return art


func _stage(mode: PocStage.Mode) -> PocStage:
	PocStage.mode = mode
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	_made.append(stage)
	return stage


## The pieces of `layer` in rows `top` to `bottom`, left to right.
func _row(layer: CampArt.Layer, top: float, bottom: float) -> Array[CampArt.Piece]:
	var row: Array[CampArt.Piece] = []
	for piece in layer.pieces:
		if piece.rect.position.y == top and piece.rect.end.y == bottom:
			row.append(piece)
	row.sort_custom(func(a: CampArt.Piece, b: CampArt.Piece) -> bool: return a.rect.position.x < b.rect.position.x)
	return row


## Whether `row` is a loop of `period` pixels of `parts` textures in their order, joined without a gap.
func _loops(row: Array[CampArt.Piece], period: float, parts: int, what: String) -> void:
	_check(row.size() > parts, "%s: more than one turn of the loop is laid (%d pieces)" % [what, row.size()])
	var seen: Dictionary = {}
	for i in row.size():
		var piece: CampArt.Piece = row[i]
		seen[piece.texture] = true
		_check(piece.rect.size == piece.texture.get_size() and piece.region.size == piece.rect.size, "%s: piece %d is drawn at its own size" % [what, i])
		if i > 0:
			_check(piece.rect.position.x == row[i - 1].rect.end.x, "%s: piece %d starts where the one before ends (%.0f after %.0f)" % [what, i, piece.rect.position.x, row[i - 1].rect.end.x])
		if i >= parts:
			var back: CampArt.Piece = row[i - parts]
			_check(piece.texture == back.texture and piece.rect.position.x - back.rect.position.x == period, "%s: piece %d is piece %d again, %.0f pixels on" % [what, i, i - parts, period])
		# The loop starts at the stage's start: part 1 sits at 0, at one period, at two.
		var part: int = posmod(roundi(piece.rect.position.x / (period / parts)), parts)
		_check(piece.texture.resource_path.ends_with("_%d.png" % (part + 1)), "%s: the piece at %.0f is part %d (%s)" % [what, piece.rect.position.x, part + 1, piece.texture.resource_path.get_file()])
	_check(seen.size() == parts, "%s: the loop has %d parts (%d seen)" % [what, parts, seen.size()])


func _test_the_numbers_are_the_notes() -> void:
	_check(CampArt.ROAD_TOP == 780.0 and CampArt.ROAD_PERIOD == 2088.0, "the road starts at y 780 and repeats every 2,088 pixels")
	_check(CampArt.RUT_PERIOD == 792.0, "a rut repeats every 792 pixels")
	_check(CampArt.TENTS_BOTTOM == 792.0 and CampArt.TENTS_SPEED == 0.5 and CampArt.TENTS_PERIOD == 2784.0, "the tents stand on y 792, at half the camera's speed, every 2,784 pixels")
	_check(CampArt.FAR_SCALE == 3.0 and CampArt.FAR_HORIZON_ROW == 243.0 and CampArt.FAR_HORIZON_Y == 575.0 and CampArt.FAR_SPEED == 0.118, "the far layer is three times its size, its row 243 on row 575, at 0.118 of the camera's speed")
	_check(CampArt.SMOKE_AT == [Vector2(500.0, 236.0), Vector2(640.0, 238.0)] and CampArt.SMOKE_AHEAD == 5, "two smoke columns on the far image, the second five frames ahead")
	# The smoke's own numbers are the sheet's, as its JSON gives them.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/backgrounds/camp/camp_smoke.json"))
	var frames: Array = data["frames"]
	_check(CampArt.SMOKE_FRAMES == frames.size(), "the smoke has the sheet's %d frames" % frames.size())
	_check(CampArt.SMOKE_CELL == Vector2(frames[0]["frame"]["w"], frames[0]["frame"]["h"]), "its cell is the sheet's")
	_check(CampArt.SMOKE_COLUMNS == int(data["meta"]["size"]["w"]) / int(CampArt.SMOKE_CELL.x), "its sheet is that many cells wide")
	_check(CampArt.SMOKE_FPS == int(data["source"]["fps"]) and 1000 / CampArt.SMOKE_FPS == int(frames[0]["duration"]), "it plays at the sheet's 8 frames a second")


func _test_the_road_repeats_every_2088() -> void:
	var art := _art()
	_check(art.has_floor(), "the road's strips are found")
	var road: Array[CampArt.Piece] = _row(art.ground, 780.0, 1080.0)
	_loops(road, 2088.0, 3, "the road")
	_check(art.ground.speed == 1.0, "the road moves with the stage")


func _test_the_tents_repeat_every_2784() -> void:
	var art := _art()
	var tents: Array[CampArt.Piece] = _row(art.tents, 492.0, 792.0)
	_loops(tents, 2784.0, 4, "the tents")
	_check(art.tents.speed == 0.5, "the tents scroll at half the camera's speed")


func _test_the_far_layer_is_drawn_once_at_three_times() -> void:
	var art := _art()
	var whole: Array[CampArt.Piece] = []
	for piece in art.far.pieces:
		if piece.region.size == piece.texture.get_size():
			whole.append(piece)
	_check(whole.size() == 1, "the far image is drawn once (%d times)" % whole.size())
	if whole.size() != 1:
		return
	var far: CampArt.Piece = whole[0]
	_check(far.rect.size == Vector2(2376.0, 1008.0), "at three times its 792 by 336 (%s)" % far.rect.size)
	_check(far.rect.position.x == 0.0 and far.rect.position.y + 243.0 * 3.0 == 575.0, "its row 243 on screen row 575, its left edge on the stage's start (%s)" % far.rect.position)
	_check(far.rect.end.y >= CampArt.ROAD_TOP, "it reaches down to the road, so nothing shows between them")
	_check(art.far.speed == 0.118, "the far layer scrolls at 0.118 of the camera's speed")
	# A longer stage (issue #62): the far image is still drawn once and lasts to the stage's end,
	# so it drifts slower; a stage of three screens or fewer keeps the note's speed.
	var long_art := CampArt.new()
	long_art.setup(9120.0, LANES)
	var seen: float = (9120.0 - CampArt.SCREEN.x) * long_art.far.speed + CampArt.SCREEN.x
	_check(long_art.far.speed < 0.118 and long_art.far.speed > 0.05, "on a stage of 9,120 pixels the far layer drifts slower (%.4f)" % long_art.far.speed)
	_check(seen <= 2376.0 + 0.01 and seen >= 2376.0 - 2.0, "so that its right edge comes to the view's at the stage's end (%.1f of 2,376)" % seen)
	long_art.free()
	var short_art := CampArt.new()
	short_art.setup(CampArt.SCREEN.x, LANES)
	_check(short_art.far.speed == 0.118, "a stage one screen wide keeps 0.118")
	short_art.free()


func _test_the_ruts_sit_on_the_lanes() -> void:
	var art := _art()
	for y in LANES:
		var row: Array[CampArt.Piece] = _row(art.ground, y - 8.0, y + 8.0)
		_check(row.size() >= 2, "the lane at %.0f has its rut, centred on it (%d pieces)" % [y, row.size()])
		for i in range(1, row.size()):
			_check(row[i].rect.position.x - row[i - 1].rect.position.x == 792.0 and row[i].texture == row[0].texture, "the rut at %.0f repeats every 792 pixels" % y)
		if not row.is_empty():
			_check(row[0].rect.position.x <= -SHAKE and row[-1].rect.end.x >= MELEE_WIDTH + SHAKE, "and runs the whole stage (%.0f to %.0f)" % [row[0].rect.position.x, row[-1].rect.end.x])
	# The ruts are laid after the road, so they are drawn over it.
	var first_rut: int = -1
	var last_road: int = -1
	for i in art.ground.pieces.size():
		var piece: CampArt.Piece = art.ground.pieces[i]
		if piece.rect.size.y == 16.0 and first_rut < 0:
			first_rut = i
		if piece.rect.position.y == 780.0:
			last_road = i
	_check(first_rut > last_road and last_road >= 0, "the ruts are drawn over the road")
	# A lane that is not on the road has no rut: the widest preset's back lane is above it.
	art.set_lanes(PackedFloat32Array([760.0, 880.0, 1000.0]))
	_check(_row(art.ground, 752.0, 768.0).is_empty() and not _row(art.ground, 872.0, 888.0).is_empty() and _row(art.ground, 892.0, 908.0).is_empty(), "moved lanes move the ruts, and a lane above the road has none")


func _test_the_smoke() -> void:
	var art := _art()
	var smoke: CampArt.Smoke = art.smoke
	_check(smoke.get_parent() == art.far, "the smoke moves with the far layer")
	var far_top: float = 575.0 - 243.0 * 3.0
	_check(smoke.columns.size() == 2, "two columns of smoke (%d)" % smoke.columns.size())
	if smoke.columns.size() == 2:
		_check(smoke.columns[0] == Rect2(500.0 * 3.0 - 144.0, far_top + 236.0 * 3.0 - 576.0, 288.0, 576.0), "the first stands on the far image's pixel (500, 236), at three times its size (%s)" % smoke.columns[0])
		_check(smoke.columns[1] == Rect2(640.0 * 3.0 - 144.0, far_top + 238.0 * 3.0 - 576.0, 288.0, 576.0), "the second on (640, 238) (%s)" % smoke.columns[1])
	_check(CampArt.smoke_frame(0, 0) == 0 and CampArt.smoke_frame(7, 0) == 0 and CampArt.smoke_frame(8, 0) == 1 and CampArt.smoke_frame(15, 0) == 2, "at 60 ticks a second a frame lasts seven or eight ticks: 8 frames a second")
	for tick in [0, 33, 119, 4000]:
		_check(CampArt.smoke_frame(tick, 1) == (CampArt.smoke_frame(tick, 0) + 5) % 16, "the second column is five frames ahead at tick %d" % tick)
		_check(CampArt.smoke_frame(tick + 120, 0) == CampArt.smoke_frame(tick, 0), "the loop is 16 frames, two seconds, from tick %d" % tick)
	_check(CampArt.smoke_region(0) == Rect2(0.0, 0.0, 96.0, 192.0) and CampArt.smoke_region(5) == Rect2(96.0, 192.0, 96.0, 192.0) and CampArt.smoke_region(15) == Rect2(288.0, 576.0, 96.0, 192.0), "a frame is its cell of the sheet, four to a row")
	art.follow(960.0, 0)
	_check(smoke.frame == 0, "the smoke starts on its first frame")
	art.follow(960.0, 16)
	_check(smoke.frame == 2, "and plays with the stage's ticks (frame %d at tick 16)" % smoke.frame)


## The x range of the stage that `layer`'s pieces in rows `top` to `bottom` cover, with the camera centred on `camera_x`.
func _covers(art: CampArt, layer: CampArt.Layer, top: float, bottom: float, camera_x: float, half_view: float) -> bool:
	art.follow(camera_x, 0)
	var left: float = camera_x - half_view - SHAKE
	var right: float = camera_x + half_view + SHAKE
	var reached: float = left
	# Pieces left to right: each must start at or before what is covered so far.
	var row: Array[CampArt.Piece] = []
	for piece in layer.pieces:
		if piece.rect.position.y <= top and piece.rect.end.y >= bottom:
			row.append(piece)
	row.sort_custom(func(a: CampArt.Piece, b: CampArt.Piece) -> bool: return a.rect.position.x < b.rect.position.x)
	for piece in row:
		var from: float = layer.position.x + piece.rect.position.x
		var to: float = layer.position.x + piece.rect.end.x
		if from <= reached and to > reached:
			reached = to
	return reached >= right


func _test_no_layer_shows_a_gap() -> void:
	# The melee and the sandbox: the camera anywhere along three screens, with the strongest shake.
	var art := _art()
	var gaps: Array[String] = []
	var x: float = W / 2.0
	while x <= MELEE_WIDTH - W / 2.0:
		if not _covers(art, art.ground, 780.0, 1080.0, x, W / 2.0):
			gaps.append("road at %.0f" % x)
		if not _covers(art, art.tents, 492.0, 792.0, x, W / 2.0):
			gaps.append("tents at %.0f" % x)
		if not _covers(art, art.far, 0.0, 780.0, x, W / 2.0):
			gaps.append("far at %.0f" % x)
		x += 96.0
	_check(gaps.is_empty(), "along the melee's stage every layer fills the view (%s)" % ", ".join(gaps))
	# The boss fight: one screen, and a camera that comes as close as 1.6 and pans.
	var one := _art(W)
	gaps.clear()
	for zoom: float in [1.0, 1.3, 1.6]:
		var half: float = W / 2.0 / zoom
		for centre: float in [half, W / 2.0, W - half]:
			if not _covers(one, one.ground, 780.0, 1080.0, centre, half):
				gaps.append("road at %.0f, zoom %.1f" % [centre, zoom])
			if not _covers(one, one.tents, 492.0, 792.0, centre, half):
				gaps.append("tents at %.0f, zoom %.1f" % [centre, zoom])
			if not _covers(one, one.far, 0.0, 780.0, centre, half):
				gaps.append("far at %.0f, zoom %.1f" % [centre, zoom])
	_check(gaps.is_empty(), "and on the boss fight's one screen, at any zoom (%s)" % ", ".join(gaps))
	# Under the road, for a shake that lifts the view.
	_check(_covers(art, art.ground, 1080.0, 1080.0 + SHAKE, 960.0, W / 2.0), "the road goes on a little under the screen, for a shake")


func _test_it_is_a_few_rectangles() -> void:
	var art := _art()
	var nodes: int = art.find_children("*", "", true, false).size()
	var pieces: int = art.far.pieces.size() + art.tents.pieces.size() + art.ground.pieces.size() + art.smoke.columns.size()
	_check(nodes <= 4, "the art is a node a layer and one for the smoke, not a node a tile (%d nodes)" % nodes)
	_check(pieces <= 80, "three screens of stage are under 80 rectangles (%d)" % pieces)
	var textures: Dictionary = {}
	for layer: CampArt.Layer in [art.far, art.tents, art.ground]:
		for piece in layer.pieces:
			textures[piece.texture] = true
	_check(textures.size() == 9, "from the nine images (%d)" % textures.size())


func _test_the_textures_come_from_the_import() -> void:
	# A built game has no PNG, only what Godot imported: the art must come through the resource loader.
	var art := _art()
	var road: Array[CampArt.Piece] = _row(art.ground, 780.0, 1080.0)
	_check(not road.is_empty() and road[0].texture.resource_path.begins_with("res://assets/tiles/camp/camp_road_"), "the road's texture is the imported resource")
	_check(art.smoke.texture != null and art.smoke.texture.resource_path == "res://assets/backgrounds/camp/camp_smoke.png", "and so is the smoke's sheet")


func _test_the_layers_scroll_at_their_fractions() -> void:
	var stage := _stage(PocStage.Mode.MELEE)
	var art: CampArt = stage.art
	_check(art != null and art.get_parent() == stage, "the melee's stage has the camp's art")
	if art == null:
		return
	_check(stage.camera.left() == 0.0 and art.ground.position.x == 0.0 and art.tents.position.x == 0.0 and art.far.position.x == 0.0, "at the stage's start every layer starts at the view's left edge")
	var before: Dictionary = {"road": art.ground.global_position.x - stage.camera.left(), "tents": art.tents.global_position.x - stage.camera.left(), "far": art.far.global_position.x - stage.camera.left()}
	# Walk right until the camera has moved; the first arena holds it inside 2,400 pixels.
	stage.crowd.passive = true
	stage.players[0].input.source = InputSource.Held.new(Buttons.RIGHT)
	for i in 200:
		stage.tick()
	var moved: float = stage.camera.left()
	_check(moved > 200.0, "the camera follows the knight to the right (%.0f)" % moved)
	_check(is_equal_approx(art.ground.global_position.x - stage.camera.left(), before["road"] - moved), "on screen the road moved as far as the camera, the other way")
	_check(absf((art.tents.global_position.x - stage.camera.left()) - (before["tents"] - moved * 0.5)) < 0.01, "the tents half as far (%.2f for %.2f)" % [art.tents.global_position.x - stage.camera.left(), moved])
	_check(absf((art.far.global_position.x - stage.camera.left()) - (before["far"] - moved * art.far.speed)) < 0.01, "the far layer its own share of it, less than 0.118 on this long stage (%.2f for %.2f)" % [art.far.global_position.x - stage.camera.left(), moved])
	_check(art.smoke.frame == CampArt.smoke_frame(200, 0), "and the smoke is on the frame of the stage's tick (%d)" % art.smoke.frame)
	# Drawn under everything that fights: the fighters, the crowd and the stage's own lines.
	_check(art.z_index < 0 and art.far.get_index() < art.tents.get_index() and art.tents.get_index() < art.ground.get_index(), "the art is behind the stage, far layer first, then the tents, then the road")
	_check(stage.find_children("*", "Parallax2D", true, false).is_empty(), "and the placeholder layers are gone")
	# The ruts mark the lanes (Ben, 2026-12-20: "Ruts only"): no line is drawn over the road.
	_check(not stage.draws_lane_lines(), "over the road's art the stage draws no lane lines")
	# Nor the grey-box posts at the arenas' walls (Ben, 2026-12-31: "weird black lines (poles)
	# a couple times on the stage... not sure what they're supposed to be").
	_check(not stage.draws_posts() and stage.posts().is_empty(), "nor a post at each arena's wall (%d)" % stage.posts().size())
	# Starting over puts the view, and the layers, back.
	stage.debug_key(KEY_R)
	_check(art.tents.position.x == 0.0 and art.far.position.x == 0.0, "R brings the layers back with the view")


func _test_the_ruts_follow_the_depth_preset() -> void:
	var stage := _stage(PocStage.Mode.SANDBOX)
	var art: CampArt = stage.art
	if art == null:
		_check(false, "the sandbox's stage has the camp's art")
		return
	for press in PocStage.PRESETS.size():
		for y in stage.lanes():
			var on_road: bool = y - 8.0 >= CampArt.ROAD_TOP
			_check(_row(art.ground, y - 8.0, y + 8.0).is_empty() != on_road, "preset %d: the lane at %.0f %s" % [press, y, "has its rut" if on_road else "is above the road and has none"])
		var ruts: int = 0
		for piece in art.ground.pieces:
			if piece.rect.size.y == 16.0:
				ruts += 1
		var lanes_on_road: int = 0
		for y in stage.lanes():
			lanes_on_road += 1 if y - 8.0 >= CampArt.ROAD_TOP else 0
		_check(ruts == lanes_on_road * _row(art.ground, 992.0, 1008.0).size(), "preset %d: no rut is left where a lane was" % press)
		stage.debug_key(KEY_F2)


func _test_the_boss_fight_and_the_sandbox_draw_it_too() -> void:
	var boss := _stage(PocStage.Mode.BOSS_FIGHT)
	_check(boss.art != null and boss.art.has_floor() and not boss.art.tents.pieces.is_empty() and not boss.art.far.pieces.is_empty(), "the boss fight is in the camp")
	if boss.art != null:
		for i in 240:
			boss.tick()
		# The fighting-game camera comes closer and pans: the layers must still fill what it shows.
		var half: float = (boss.camera.right() - boss.camera.left()) / 2.0
		var layers: Array = [[boss.art.ground, 780.0, 1080.0], [boss.art.tents, 492.0, 792.0], [boss.art.far, 0.0, 780.0]]
		for entry: Array in layers:
			var layer: CampArt.Layer = entry[0]
			var reached: float = boss.camera.left()
			var row: Array[CampArt.Piece] = []
			for piece in layer.pieces:
				if piece.rect.position.y <= entry[1] and piece.rect.end.y >= entry[2]:
					row.append(piece)
			row.sort_custom(func(a: CampArt.Piece, b: CampArt.Piece) -> bool: return a.rect.position.x < b.rect.position.x)
			for piece in row:
				if layer.position.x + piece.rect.position.x <= reached and layer.position.x + piece.rect.end.x > reached:
					reached = layer.position.x + piece.rect.end.x
			_check(reached >= boss.camera.right(), "after four seconds of the boss fight the view (%.0f wide) is filled" % (half * 2.0))
		for y in boss.lanes():
			_check(not _row(boss.art.ground, y - 8.0, y + 8.0).is_empty(), "the boss fight's lane at %.0f has its rut" % y)


func _test_the_stage_builds_without_the_art() -> void:
	var tiles: String = CampArt.tiles
	var backgrounds: String = CampArt.backgrounds
	CampArt.tiles = "res://no/such/tiles"
	CampArt.backgrounds = "res://no/such/backgrounds"
	var stage := _stage(PocStage.Mode.MELEE)
	CampArt.tiles = tiles
	CampArt.backgrounds = backgrounds
	var art: CampArt = stage.art
	_check(art != null and not art.has_floor(), "with no art the stage has no drawn floor")
	if art == null:
		return
	_check(art.ground.pieces.is_empty() and art.tents.pieces.is_empty() and art.far.pieces.is_empty() and art.smoke.texture == null, "and nothing to draw from")
	_check(stage.draws_lane_lines(), "and the plain ground keeps its lane lines")
	_check(stage.draws_posts() and stage.posts().size() == 4, "and its posts, one inside each wall that is not the stage's end (%d)" % stage.posts().size())
	_check(art.far.backing.has_area() and art.far.backing.position.y <= 0.0 and art.far.backing.end.y >= 1080.0, "a plain sky stands in for the far layer")
	stage.players[0].input.source = InputSource.Held.new(Buttons.RIGHT)
	for i in 120:
		stage.tick()
	stage.debug_key(KEY_F2)
	_check(stage.players[0].x > W / 2.0 and stage.crowd.count() > 0, "and the fight goes on: the knight walks and the first wave is in")
	# With the art back, a new stage finds it again.
	var again := _stage(PocStage.Mode.MELEE)
	_check(again.art != null and again.art.has_floor(), "the next stage finds the art again")
