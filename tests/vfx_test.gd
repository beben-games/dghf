extends SceneTree
## Checks the effects wired into the game (issue #63,
## docs/design/2026-12-30-effects-wired.md): a sheet is read from PixelLab's own
## grid data, a projectile is drawn from the art its move names and as before
## when it names none, a hit plays its impact, and a guard that taunts shows its
## taunt's effect in front of the fighter. Nothing here changes the fight: these
## are all about what is drawn.
## Run: godot --headless --path . -s tests/vfx_test.gd
## Exits with 1 if any check fails.

const NAMES: Array[StringName] = [&"death_blood", &"hit_block", &"hit_blood", &"jeanne_blast", &"jeanne_fire_hit", &"jeanne_flame_sword",
		&"jeanne_light_dart", &"jeanne_light_hit", &"jeanne_sun", &"jeanne_super_sword", &"jeanne_taunt_mark", &"jeanne_taunt_pull", &"rock"]

const LANES: PackedFloat32Array = [900.0, 950.0, 1000.0]
const SCALES: PackedFloat32Array = [0.9, 0.95, 1.0]

var _failures: int = 0
var _combat: Combat
var _projectiles: Projectiles
var _sparks: HitSparks
var _impacts: Effects
var _props: Props
var _made: Array[Node] = []


func _initialize() -> void:
	_test_a_sheet_is_read_from_the_grid_data()
	_test_an_unknown_name_is_nothing()
	_test_a_one_row_sheet_reads_as_before()
	_test_a_sheet_holds_its_last_frame()
	_test_an_effect_is_drawn_from_its_frame()
	_test_a_projectile_is_drawn_from_the_art_its_move_names()
	_test_a_fireball_loops_and_a_burst_plays_once_over_its_life()
	_test_a_fireball_flying_left_is_mirrored()
	_test_an_every_lane_fireball_is_drawn_once_per_lane()
	_test_a_flat_burst_lies_over_the_lanes_it_reaches()
	_test_a_flat_burst_keeps_lying_when_the_pool_is_reshuffled()
	_test_the_blasts_are_one_sheet_laid_on_the_ground()
	_test_a_missile_is_turned_along_its_flight()
	_test_a_projectile_that_hits_at_once_is_still_seen()
	_test_a_sword_spent_flying_left_is_drawn_mirrored()
	_test_a_landed_blow_plays_the_blood_burst()
	_test_a_hit_plays_the_impact_it_names()
	_test_a_blocked_hit_plays_the_clang()
	_test_the_killing_blow_plays_the_blood_death()
	_test_a_kill_by_fire_burns_a_body_that_has_a_burning_death()
	_test_a_barrel_does_not_bleed()
	_test_a_fight_with_no_impacts_keeps_its_sparks()
	_test_a_full_pool_drops_the_impact()
	_test_a_body_bowled_over_bleeds_and_one_killed_by_it_dies_in_blood()
	_end_fight()
	_test_jeannes_spells_name_their_art()
	_test_the_thrower_s_rock_is_drawn()
	_test_the_sheets_a_set_of_moves_can_show()
	_test_the_taunt_sheets_have_no_figure_in_them()
	_test_a_guard_that_taunts_shows_its_effect()
	_stage_tests()


## The stage needs the tree running for its _ready, so this waits for the first frame.
func _stage_tests() -> void:
	await process_frame
	_test_the_stage_wires_the_effects()
	_end_fight()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAILED: ", what)


func _test_a_sheet_is_read_from_the_grid_data() -> void:
	for name in NAMES:
		var sheet: EffectSheet = Vfx.sheet(name)
		_check(sheet != null and sheet.texture != null and sheet.frames > 1 and sheet.columns > 0, "%s loads from assets/vfx" % name)
	var sun: EffectSheet = Vfx.sheet(&"jeanne_sun")
	_check(sun.frames == 16 and sun.cell == Vector2(512.0, 512.0) and sun.columns == 4, "the sun is 16 frames of 512 in rows of 4 (%d, %s, %d)" % [sun.frames, sun.cell, sun.columns])
	_check(sun.anchor == Vector2(256.0, 256.0), "its anchor is the data's (%s)" % sun.anchor)
	_check(sun.ticks == 3, "50 ms a frame is 3 ticks (%d)" % sun.ticks)
	_check(sun.region(5) == Rect2(512.0, 512.0, 512.0, 512.0), "its sixth frame is the second of the second row (%s)" % sun.region(5))
	var sword: EffectSheet = Vfx.sheet(&"jeanne_flame_sword")
	_check(sword.frames == 8 and sword.cell == Vector2(256.0, 128.0) and sword.ticks == 4, "the sword of flame is 8 frames of 256 by 128, 63 ms each, so 4 ticks (%d, %s, %d)" % [sword.frames, sword.cell, sword.ticks])
	_check(Vfx.sheet(&"jeanne_sun") == sun, "a sheet is read once and kept")


func _test_an_unknown_name_is_nothing() -> void:
	# An engine error here would fail the run: scripts/test.sh reads the output for them.
	_check(Vfx.sheet(&"no_such_effect") == null and Vfx.sheet(&"no_such_effect") == null, "an unknown name gives no sheet, asked twice")
	_check(Vfx.sheet(&"") == null, "and so does no name")


func _test_a_one_row_sheet_reads_as_before() -> void:
	var sheet := EffectSheet.new()
	sheet.cell = Vector2(64.0, 32.0)
	sheet.frames = 4
	_check(sheet.region(2) == Rect2(128.0, 0.0, 64.0, 32.0), "a sheet with no columns is one row (%s)" % sheet.region(2))


func _test_a_sheet_holds_its_last_frame() -> void:
	var sheet := EffectSheet.new()
	sheet.frames = 4
	sheet.ticks = 3
	_check(sheet.frame_at(0) == 0 and sheet.frame_at(5) == 1 and sheet.frame_at(11) == 3, "a frame stays its ticks")
	_check(sheet.frame_at(40) == 3, "played once, it holds its last frame")


func _test_an_effect_is_drawn_from_its_frame() -> void:
	var effects := Effects.new()
	var blood: EffectSheet = Vfx.sheet(&"hit_blood")
	effects.spawn(blood, Vector2(500.0, 300.0), 1)
	_check(effects.region_of(0) == blood.region(0), "a fresh effect shows its first frame")
	for i in blood.ticks * 4:
		effects.tick()
	_check(effects.region_of(0) == blood.region(4) and blood.region(4).position.y > 0.0, "and later a frame from a lower row (%s)" % effects.region_of(0))
	_check(effects.rect_of(0) == Rect2(Vector2(500.0, 300.0) - blood.anchor, blood.cell), "drawn with its anchor where it was started")
	effects.free()


func _spell(art: StringName, kind: Projectiles.Kind = Projectiles.Kind.FIREBALL) -> Move:
	var move := Move.new()
	move.projectile_frame = 0
	move.projectile_speed = 10.0
	move.projectile_kind = kind
	move.projectile_art = art
	return move


func _test_a_projectile_is_drawn_from_the_art_its_move_names() -> void:
	var projectiles := Projectiles.new()
	projectiles.spawn_from(_spell(&"jeanne_flame_sword"), Vector2(400.0, 700.0), 1, 0, 1, 1.0)
	projectiles.spawn_from(_spell(&""), Vector2(400.0, 700.0), 1, 0, 1, 1.0)
	projectiles.spawn_from(_spell(&"no_such_effect"), Vector2(400.0, 700.0), 1, 0, 1, 1.0)
	_check(projectiles.art_of(0) == Vfx.sheet(&"jeanne_flame_sword"), "a move that names the sword of flame sends one out")
	_check(projectiles.art_of(1) == null, "a move that names nothing sends out the plain shape")
	_check(projectiles.art_of(2) == null, "and so does one that names art that is not there")
	var sword: EffectSheet = Vfx.sheet(&"jeanne_flame_sword")
	_check(projectiles.art_rects(0) == [Rect2(Vector2(400.0, 700.0) - sword.anchor, sword.cell)], "at scale 1 the sheet is drawn at its own size, its anchor on the projectile (%s)" % [projectiles.art_rects(0)])
	var big: Move = _spell(&"jeanne_flame_sword")
	big.projectile_art_scale = 2.0
	projectiles.spawn_from(big, Vector2(400.0, 700.0), 1, 0, 1, 0.9)
	var rects: Array[Rect2] = projectiles.art_rects(3)
	_check(rects[0].size.is_equal_approx(sword.cell * 1.8) and rects[0].get_center().is_equal_approx(Vector2(400.0, 700.0)), "the move's art scale times the lane's depth sizes it (%s)" % [rects])
	projectiles.free()
	# Removing one keeps each of the others' art and size with it: the last takes the hole.
	projectiles = Projectiles.new()
	var dart: Move = _spell(&"jeanne_light_dart")
	dart.projectile_art_scale = 3.0
	projectiles.spawn_from(_spell(&"jeanne_flame_sword"), Vector2(400.0, 700.0), 1, 0, 1, 1.0)
	projectiles.spawn_from(_spell(&""), Vector2(400.0, 700.0), 1, 0, 1, 1.0)
	projectiles.spawn_from(dart, Vector2(400.0, 700.0), 1, 0, 1, 1.0)
	projectiles.remove(0)
	_check(projectiles.count() == 2 and projectiles.art_of(0) == Vfx.sheet(&"jeanne_light_dart") and projectiles.art_of(1) == null, "a projectile keeps its art when another goes")
	_check(projectiles.art_rects(0)[0].size.is_equal_approx(Vfx.sheet(&"jeanne_light_dart").cell * 3.0), "and its size (%s)" % projectiles.art_rects(0)[0].size)
	projectiles.free()


func _test_a_fireball_loops_and_a_burst_plays_once_over_its_life() -> void:
	var projectiles := Projectiles.new()
	projectiles.bounds = Vector2(-100000.0, 100000.0)
	var sword: EffectSheet = Vfx.sheet(&"jeanne_flame_sword")
	projectiles.spawn_from(_spell(&"jeanne_flame_sword"), Vector2(400.0, 700.0), 1, 0, 1, 1.0)
	var burst: Move = _spell(&"jeanne_sun", Projectiles.Kind.BURST)
	burst.projectile_speed = 0.0
	burst.projectile_lifetime = 24
	projectiles.spawn_from(burst, Vector2(400.0, 700.0), 1, 0, 1, 1.0)
	_check(projectiles.art_frame(0) == 0 and projectiles.art_frame(1) == 0, "both start on their first frame")
	for i in 12:
		projectiles.tick()
	_check(projectiles.art_frame(0) == 12 / sword.ticks, "the sword's frames follow its ticks (%d)" % projectiles.art_frame(0))
	_check(projectiles.art_frame(1) == 8, "halfway through its life the sun is halfway through its 16 frames (%d)" % projectiles.art_frame(1))
	for i in 11:
		projectiles.tick()
	_check(projectiles.art_frame(1) == 15, "on its last tick the sun is on its last frame (%d)" % projectiles.art_frame(1))
	for i in sword.duration():
		projectiles.tick()
	_check(projectiles.count() == 1 and projectiles.art_frame(0) == ((23 + sword.duration()) / sword.ticks) % sword.frames, "the sword's sheet starts again as it flies on (%d)" % projectiles.art_frame(0))
	projectiles.free()


func _test_a_fireball_flying_left_is_mirrored() -> void:
	var projectiles := Projectiles.new()
	var sword: EffectSheet = Vfx.sheet(&"jeanne_super_sword")
	projectiles.spawn_from(_spell(&"jeanne_super_sword"), Vector2(900.0, 700.0), 1, 0, -1, 1.0)
	var rect: Rect2 = projectiles.art_rects(0)[0]
	_check(rect.size == Vector2(-sword.cell.x, sword.cell.y), "flying left, its rectangle has a negative width, which draws it mirrored (%s)" % rect.size)
	_check(rect.position == Vector2(900.0 - (sword.cell.x - sword.anchor.x), 700.0 - sword.anchor.y), "around the same point (%s)" % rect.position)
	projectiles.free()


func _test_an_every_lane_fireball_is_drawn_once_per_lane() -> void:
	var projectiles := Projectiles.new()
	var sword: EffectSheet = Vfx.sheet(&"jeanne_super_sword")
	var move: Move = _spell(&"jeanne_super_sword")
	move.projectile_all_lanes = true
	projectiles.spawn_from(move, Vector2(900.0, 800.0), 1, 0, 1, 1.0)
	_check(projectiles.art_rects(0).size() == 1, "without the stage's lanes it is drawn once")
	projectiles.lane_ys = PackedFloat32Array([900.0, 950.0, 1000.0])
	var rects: Array[Rect2] = projectiles.art_rects(0)
	_check(rects.size() == 3, "with them, once per lane (%d)" % rects.size())
	_check(rects.size() == 3 and rects[0].position.y == 750.0 - sword.anchor.y and rects[1].position.y == 800.0 - sword.anchor.y and rects[2].position.y == 850.0 - sword.anchor.y, "each as far from its own lane as the one it was cast in (%s)" % [rects])
	# Each lane's sword is the size of its lane, against the lane it was cast in.
	projectiles.lane_scales = PackedFloat32Array([0.8, 1.0, 1.2])
	rects = projectiles.art_rects(0)
	_check(rects[0].size.is_equal_approx(sword.cell * 0.8) and rects[1].size.is_equal_approx(sword.cell) and rects[2].size.is_equal_approx(sword.cell * 1.2), "each at the size of its own lane (%s)" % [rects])
	_check(is_equal_approx(rects[0].position.y, 750.0 - sword.anchor.y * 0.8) and is_equal_approx(rects[2].position.y, 850.0 - sword.anchor.y * 1.2), "its anchor still on its lane's line (%s)" % [rects])
	# A missile hits in every lane too, and is one dart.
	var dart: Move = _spell(&"jeanne_light_dart", Projectiles.Kind.MISSILE)
	dart.projectile_all_lanes = true
	projectiles.spawn_from(dart, Vector2(900.0, 800.0), 1, 0, 1, 1.0)
	_check(projectiles.art_rects(1).size() == 1, "a missile is drawn once however many lanes it reaches")
	projectiles.free()


const LANE_YS: PackedFloat32Array = [900.0, 950.0, 1000.0]
const LANE_SCALES: PackedFloat32Array = [0.8, 1.0, 1.2]


## A burst of 24 ticks that reaches a lane to each side, as the blasts do.
func _ring() -> Move:
	var burst: Move = _spell(&"jeanne_sun", Projectiles.Kind.BURST)
	burst.projectile_speed = 0.0
	burst.projectile_lifetime = 24
	burst.projectile_size = 7.0
	burst.projectile_lane_reach = 1
	return burst


func _with_lanes() -> Projectiles:
	var projectiles := Projectiles.new()
	projectiles.bounds = Vector2(-100000.0, 100000.0)
	projectiles.lane_ys = LANE_YS
	projectiles.lane_scales = LANE_SCALES
	return projectiles


## A burst whose move says so is laid on the ground (issue #227): as wide as it is upright and
## only as deep as the lanes it reaches, so it is not drawn over a lane it does not hit.
func _test_a_flat_burst_lies_over_the_lanes_it_reaches() -> void:
	var projectiles: Projectiles = _with_lanes()
	var sun: EffectSheet = Vfx.sheet(&"jeanne_sun")
	var burst: Move = _ring()
	projectiles.spawn_from(burst, Vector2(400.0, 870.0), 1, 0, 1, 1.0)
	_check(projectiles.art_rects(0) == [Rect2(Vector2(400.0, 870.0) - sun.anchor, sun.cell)], "a burst that does not say so is drawn upright, as before")
	burst.projectile_art_flat = 0.74
	burst.projectile_art_scale = 1.5
	# Lanes 50 apart, as in the level, and 70 apart: half a lane is 25 and 35.
	for lanes: PackedFloat32Array in [LANE_YS, PackedFloat32Array([860.0, 930.0, 1000.0])]:
		projectiles.lane_ys = lanes
		var half: float = (lanes[1] - lanes[0]) / 2.0
		# [the lane it is cast from, the first lane it reaches, the last one]
		for span: Array in [[0, 0, 1], [1, 0, 2], [2, 1, 2]]:
			projectiles.spawn_from(burst, Vector2(400.0, lanes[span[0]] - 130.0), span[0], 0, 1, LANE_SCALES[span[0]])
			var rects: Array[Rect2] = projectiles.art_rects(projectiles.count() - 1)
			var rect: Rect2 = rects[0]
			var ring: float = rect.size.y * 0.74 / 2.0
			_check(rects.size() == 1 and is_equal_approx(rect.size.x, sun.cell.x * 1.5 * LANE_SCALES[span[0]]) and is_equal_approx(rect.get_center().x, 400.0), "cast from lane %d it is as wide as upright, at the move's size and its lane's, around its caster (%s)" % [span[0], rect])
			_check(is_equal_approx(rect.get_center().y - ring, lanes[span[1]] - half) and is_equal_approx(rect.get_center().y + ring, lanes[span[2]] + half), "and with lanes %d apart its ring goes from half a lane behind lane %d to half a lane in front of lane %d (%.1f to %.1f)" % [int(half * 2.0), span[1], span[2], rect.get_center().y - ring, rect.get_center().y + ring])
	projectiles.lane_ys = LANE_YS
	var all: Move = _ring()
	all.projectile_art_flat = 0.74
	all.projectile_all_lanes = true
	projectiles.spawn_from(all, Vector2(400.0, 870.0), 2, 0, 1, 1.0)
	var whole: Rect2 = projectiles.art_rects(projectiles.count() - 1)[0]
	_check(is_equal_approx(whole.get_center().y, 950.0) and is_equal_approx(whole.size.y * 0.74, 150.0), "one that hits every lane lies over all three, from any of them (%s)" % whole)
	# What lies on the ground is drawn under every body (Ben, 2027-01-01, on her kneeling cast
	# hidden by the fire: "Fire under fighters"); what stands or flies is drawn over them.
	var lying: int = projectiles.count() - 1
	_check(projectiles.lies_on_the_ground(lying) and not projectiles.lies_on_the_ground(0), "a flat burst in the stage's lanes lies on the ground, an upright one does not")
	_check(projectiles.ground != null and projectiles.ground.get_parent() == projectiles and not projectiles.ground.z_as_relative and projectiles.ground.z_index == 0, "the ground's layer is the projectiles' own, at the height of the stage's own drawing")
	# Only a burst lies down: a fireball whose move said so flies upright.
	var sword: Move = _spell(&"jeanne_flame_sword")
	projectiles.spawn_from(sword, Vector2(400.0, 820.0), 1, 0, 1, 1.0)
	sword.projectile_art_flat = 0.74
	projectiles.spawn_from(sword, Vector2(400.0, 820.0), 1, 0, 1, 1.0)
	_check(projectiles.art_rects(projectiles.count() - 1) == projectiles.art_rects(projectiles.count() - 2) and not projectiles.lies_on_the_ground(projectiles.count() - 1), "a fireball is drawn upright, over the bodies, whatever its move says")
	# What lies on the ground is around the sheet's anchor: a sheet whose anchor is off its
	# middle (the taunt's pull, at 16 by 91 of its 387 by 192) is placed by it, both ways.
	var off: Move = _ring()
	off.projectile_art = &"jeanne_taunt_pull"
	off.projectile_art_flat = 0.5
	projectiles.spawn_from(off, Vector2(400.0, 820.0), 1, 0, 1, 1.0)
	var placed: Rect2 = projectiles.art_rects(projectiles.count() - 1)[0]
	var pull: EffectSheet = Vfx.sheet(&"jeanne_taunt_pull")
	_check(is_equal_approx(placed.size.y, 300.0) and is_equal_approx(placed.position.x + pull.anchor.x, 400.0) and is_equal_approx(placed.position.y + placed.size.y * pull.anchor.y / pull.cell.y, 950.0), "a flat sheet's anchor is on its caster and on the middle of its lanes (%s)" % placed)
	var nowhere := Projectiles.new()
	nowhere.spawn_from(burst, Vector2(400.0, 870.0), 1, 0, 1, 1.0)
	_check(nowhere.art_rects(0) == [Rect2(Vector2(400.0, 870.0) - sun.anchor * 1.5, sun.cell * 1.5)] and not nowhere.lies_on_the_ground(0), "without the stage's lanes it is drawn upright, over the bodies")
	nowhere.free()
	projectiles.free()


## One moved into another's place in the pool keeps its own drawing (issue #227).
func _test_a_flat_burst_keeps_lying_when_the_pool_is_reshuffled() -> void:
	var projectiles: Projectiles = _with_lanes()
	var flat: Move = _ring()
	flat.projectile_art_flat = 0.74
	projectiles.spawn_from(_ring(), Vector2(400.0, 820.0), 1, 0, 1, 1.0)
	projectiles.spawn_from(flat, Vector2(400.0, 820.0), 1, 0, 1, 1.0)
	projectiles.remove(0)
	var moved: Rect2 = projectiles.art_rects(0)[0]
	_check(projectiles.count() == 1 and is_equal_approx(moved.size.y * 0.74, 150.0), "a flat burst moved into an upright one's place still lies over its lanes (%s)" % moved)
	projectiles.spawn_from(_ring(), Vector2(400.0, 820.0), 1, 0, 1, 1.0)
	projectiles.remove(0)
	var upright: Rect2 = projectiles.art_rects(0)[0]
	_check(projectiles.count() == 1 and upright.size.y == upright.size.x, "and an upright one moved into its place is upright")
	projectiles.free()


## The blasts' own drawing (issue #227): one sheet, laid on the ground over the lanes each
## reaches. Ben, 2027-01-01: "It's a single fireblast expanding outward".
func _test_the_blasts_are_one_sheet_laid_on_the_ground() -> void:
	for id: String in ["blast_light", "blast_heavy"]:
		var move: Move = load("res://data/moves/poc/%s.tres" % id)
		var flat: float = move.get("projectile_art_flat")
		_check(Vfx.sheet(move.projectile_art) != null and flat > 0.0 and flat <= 1.0, "%s is drawn from one sheet, laid on the ground (%s, %.2f)" % [id, move.projectile_art, flat])
		_check(move.projectile_count <= 1 and move.projectile_lane_reach == 1, "and sends one thing out, to its lane and the lanes beside it")
	# The sheet is whole (Ben: "make sure it doesn't get trimmed on its bigger size"): no frame's
	# fire reaches the edge of its cell, where the canvas would have cut it.
	var sheet: EffectSheet = Vfx.sheet(&"jeanne_blast")
	var image: Image = sheet.texture.get_image()
	var widest: int = 0
	var deepest: int = 0
	var cut: int = -1
	for frame in sheet.frames:
		var cell: Rect2i = Rect2i(sheet.region(frame))
		var used: Rect2i = image.get_region(cell).get_used_rect()
		widest = maxi(widest, used.size.x)
		deepest = maxi(deepest, used.size.y)
		if used.size.x > 0 and (used.position.x < 4 or used.position.y < 4 or used.end.x > cell.size.x - 4 or used.end.y > cell.size.y - 4):
			cut = frame
	_check(cut == -1 and widest > 400, "no frame of the blast's sheet comes within 4 pixels of its cell's edge (frame %d, widest %d)" % [cut, widest])
	for id: String in ["blast_light", "blast_heavy"]:
		var move: Move = load("res://data/moves/poc/%s.tres" % id)
		var hits: float = Projectiles.RADIUS * move.projectile_size * 2.0
		_check(absf(widest * move.projectile_art_scale - hits) < 20.0, "%s's fire is drawn as wide as it hits (%d against %d)" % [id, int(widest * move.projectile_art_scale), int(hits)])
		_check(absf(move.get("projectile_art_flat") - float(deepest) / sheet.cell.y) < 0.02, "and its move gives the share of the cell its fire fills (%.3f against %.3f)" % [move.get("projectile_art_flat"), float(deepest) / sheet.cell.y])
	var light: Move = load("res://data/moves/poc/blast_light.tres")
	var heavy: Move = load("res://data/moves/poc/blast_heavy.tres")
	_check(heavy.projectile_art_scale > light.projectile_art_scale, "the heavy blast is drawn the larger")
	# The fire is where the hit is (Ben, 2027-01-01: "Speed up the fire"): the sheet is on its
	# widest frame by the tick the blast's hit is at its full size, and no sooner than 4 ticks
	# after it appears, so it is still seen to spread. Then it plays on to its last frame.
	for id: String in ["blast_light", "blast_heavy"]:
		var move: Move = load("res://data/moves/poc/%s.tres" % id)
		var full: int = move.get("projectile_art_full_frame")
		var used: int = image.get_region(Rect2i(sheet.region(full))).get_used_rect().size.x
		_check(full > 0 and used >= widest - 8, "%s names the frame where its fire is at its widest (frame %d, %d of %d)" % [id, full, used, widest])
		var projectiles: Projectiles = _with_lanes()
		projectiles.spawn_from(move, Vector2(400.0, 820.0), 1, 0, 1, 1.0)
		var reach: float = Projectiles.RADIUS * move.projectile_size
		var hit_full_on: int = -1
		var fire_full_on: int = -1
		var last: int = -1
		var forward: bool = true
		var shown: Array[int] = []
		for tick in move.projectile_lifetime:
			if hit_full_on < 0 and is_equal_approx(projectiles.radius(0), reach):
				hit_full_on = tick
			var frame: int = projectiles.art_frame(0)
			if fire_full_on < 0 and frame >= full:
				fire_full_on = tick
			forward = forward and frame >= last
			last = frame
			shown.append(frame)
			projectiles.tick([])
		_check(fire_full_on >= 0 and fire_full_on <= maxi(hit_full_on, 4), "%s's fire is at its widest by the tick its hit is, or 4 ticks in (fire on %d, hit on %d)" % [id, fire_full_on, hit_full_on])
		_check(fire_full_on >= 3 and shown[0] == 0 and shown[1] > 0 and shown[1] < full, "it is still seen to spread: from its first frame, through frames between (%s)" % str(shown.slice(0, 6)))
		_check(forward and last == sheet.frames - 1, "and it plays forward to its last frame by the end of its life (%d)" % last)
		projectiles.free()
	var slow: Move = _ring()
	var slow_pool: Projectiles = _with_lanes()
	slow_pool.spawn_from(slow, Vector2(400.0, 820.0), 1, 0, 1, 1.0)
	for tick in 12:
		slow_pool.tick([])
	_check(slow_pool.art_frame(0) == 8, "a burst that names no such frame spreads its sheet evenly over its life, as before (%d)" % slow_pool.art_frame(0))
	# One moved into another's place in the pool keeps its own timing.
	var quick: Move = _ring()
	quick.set("projectile_art_full_frame", 10)
	quick.projectile_grow = 1
	slow_pool.spawn_from(quick, Vector2(400.0, 820.0), 1, 0, 1, 1.0)
	for tick in 4:
		slow_pool.tick([])
	slow_pool.remove(0)
	_check(slow_pool.count() == 1 and slow_pool.art_frame(0) == 10, "a quick one moved into a slow one's place in the pool keeps its own timing (%d)" % slow_pool.art_frame(0))
	slow_pool.free()
	var sweep: Move = load("res://data/moves/poc/super_fireball.tres")
	_check(sweep.get("projectile_art_flat") == 0.0, "the super is drawn as it was")


func _test_a_missile_is_turned_along_its_flight() -> void:
	var projectiles := Projectiles.new()
	var dart: EffectSheet = Vfx.sheet(&"jeanne_light_dart")
	projectiles.spawn(Vector2(500.0, 500.0), 10.0, 1, 0, null, 1.0, false, Projectiles.Kind.MISSILE, 0, false, 0.0, -10.0, 0, null, 0, dart)
	projectiles.spawn(Vector2(500.0, 500.0), -10.0, 1, 0, null, 1.0, false, Projectiles.Kind.MISSILE, 0, false, 0.0, -10.0, 0, null, 0, dart)
	projectiles.spawn(Vector2(500.0, 500.0), 10.0, 1, 0, null, 1.0, false, Projectiles.Kind.FIREBALL, 0, false, 0.0, -10.0, 0, null, 0, dart)
	_check(is_equal_approx(projectiles.art_angle(0), -PI / 4.0), "flying up and right, it is turned an eighth of a turn up (%f)" % projectiles.art_angle(0))
	_check(is_equal_approx(projectiles.art_angle(1), PI / 4.0) and projectiles.art_rects(1)[0].size.x < 0.0, "flying up and left, it is mirrored and turned the other way, so it is never upside down (%f)" % projectiles.art_angle(1))
	_check(projectiles.art_angle(2) == 0.0, "a fireball is never turned")
	# Turned art is drawn around the projectile itself.
	_check(projectiles.art_rects(0)[0] == Rect2(-dart.anchor, dart.cell), "a turned sheet's rectangle is around the origin, which the drawing moves to the dart (%s)" % [projectiles.art_rects(0)])
	projectiles.free()


func _end_fight() -> void:
	for node in _made:
		node.free()
	_made.clear()
	_combat = null


## Ben, 2026-12-31: "the sword should always render if it's hitting enemies". In his run of
## that evening 15 of his 19 projectile hits (every missile, two light swords) came from a
## projectile that hit on the tick it appeared and was removed before it was ever drawn.
## Spent flying left, it is drawn mirrored, as it was in flight.
func _test_a_sword_spent_flying_left_is_drawn_mirrored() -> void:
	_fight()
	var target := _target()
	var sword: Move = _spell(&"jeanne_flame_sword")
	sword.projectile_hit = _blow()
	_projectiles.spawn_from(sword, target.hurt_rect().get_center(), target.lane, 0, -1, 1.0)
	_combat.resolve()
	_check(target.hits_taken == 1 and _projectiles.shown_count() == 1, "(a sword sent left into a body is spent and shown: %d hits, %d shown)" % [target.hits_taken, _projectiles.shown_count()])
	if _projectiles.shown_count() == 1:
		var rect: Rect2 = _projectiles.shown_rects(0)[0]
		_check(rect.size.x < 0.0, "a sword spent flying left is drawn mirrored (%s)" % rect)
		var before: float = rect.position.x
		_projectiles.tick()
		_check(_projectiles.shown_count() == 1 and _projectiles.shown_rects(0)[0].position.x < before, "and goes on to the left")


func _test_a_projectile_that_hits_at_once_is_still_seen() -> void:
	_fight()
	var target := _target()
	var sword: Move = _spell(&"jeanne_flame_sword")
	sword.projectile_hit = _blow()
	var at: Vector2 = target.hurt_rect().get_center()
	_projectiles.spawn_from(sword, at, target.lane, 0, 1, 1.0)
	_combat.resolve()
	_check(target.hits_taken == 1 and _projectiles.count() == 0, "(a sword sent into a body hits it at once and is spent: %d hits, %d flying)" % [target.hits_taken, _projectiles.count()])
	_check(_projectiles.shown_count() == 1, "it is still there to be drawn (%d)" % _projectiles.shown_count())
	var hash_shown: int = StateHash.of(_combat.fighters, _projectiles)
	if _projectiles.shown_count() == 1:
		_check(_projectiles.shown_art(0) == Vfx.sheet(&"jeanne_flame_sword"), "from its own sheet")
		_check(_projectiles.shown_rects(0)[0].has_point(at), "where it struck (%s)" % [_projectiles.shown_rects(0)])
		_check(is_equal_approx(_projectiles.shown_alpha(0), 1.0), "whole at first (%.2f)" % _projectiles.shown_alpha(0))
		var first_x: float = _projectiles.shown_rects(0)[0].position.x
		for i in Projectiles.SHOWN_AT_LEAST - 2:
			_projectiles.tick()
		_check(_projectiles.shown_count() == 1 and _projectiles.shown_rects(0)[0].position.x > first_x, "it flies on through for a moment")
		_check(_projectiles.shown_alpha(0) < 1.0 and _projectiles.shown_alpha(0) > 0.0, "fading (%.2f)" % _projectiles.shown_alpha(0))
		_projectiles.tick()
		_projectiles.tick()
		_check(_projectiles.shown_count() == 0, "and is gone after %d ticks in all" % Projectiles.SHOWN_AT_LEAST)
	_check(StateHash.of(_combat.fighters, _projectiles) == hash_shown, "the fight's state, which a replay checks, is the same with it drawn and without")
	# What is only shown is not in the fight: it hits nothing more and the fight's state does not hold it.
	_fight()
	target = _target()
	var other := _target()
	other.x = target.x + 60.0
	_projectiles.spawn_from(sword, target.hurt_rect().get_center(), target.lane, 0, 1, 1.0)
	_combat.resolve()
	for i in 6:
		_projectiles.tick()
		_combat.resolve()
	_check(_projectiles.shown_count() == 1 and target.hits_taken + other.hits_taken == 1, "what is only shown hits nobody else (%d hits)" % (target.hits_taken + other.hits_taken))
	_check(_projectiles.count() == 0, "and is not counted among what flies, which is what a replay checks")
	# One that had flown long enough to be seen leaves nothing behind.
	_fight()
	target = _target()
	_projectiles.spawn_from(sword, target.hurt_rect().get_center() - Vector2(400.0, 0.0), target.lane, 0, 1, 1.0)
	var flew: int = 0
	while target.hits_taken == 0 and flew < 60:
		_projectiles.tick()
		_combat.resolve()
		flew += 1
	_check(target.hits_taken == 1 and flew >= Projectiles.SHOWN_AT_LEAST and _projectiles.shown_count() == 0, "a sword seen for %d ticks before it hits leaves nothing behind (%d)" % [flew, _projectiles.shown_count()])
	# One seen for a few ticks is shown for the rest.
	_fight()
	target = _target()
	_projectiles.spawn_from(sword, target.hurt_rect().get_center() - Vector2(target.hurt_rect().size.x / 2.0 + 35.0, 0.0), target.lane, 0, 1, 1.0)
	flew = 0
	while target.hits_taken == 0 and flew < 60:
		_projectiles.tick()
		_combat.resolve()
		flew += 1
	_check(flew > 0 and flew < Projectiles.SHOWN_AT_LEAST and _projectiles.shown_count() == 1, "one that hits after %d ticks is shown for the rest (%d)" % [flew, _projectiles.shown_count()])
	var rest: int = 0
	while _projectiles.shown_count() > 0 and rest < 60:
		_projectiles.tick()
		rest += 1
	_check(flew + rest == Projectiles.SHOWN_AT_LEAST, "%d ticks in all (%d and %d)" % [Projectiles.SHOWN_AT_LEAST, flew, rest])
	# A missile too, and one with no sheet.
	_fight()
	target = _target()
	var dart: Move = _spell(&"jeanne_light_dart", Projectiles.Kind.MISSILE)
	dart.projectile_hit = _blow()
	_projectiles.spawn_from(dart, target.hurt_rect().get_center(), target.lane, 0, 1, 1.0)
	var plain: Move = _spell(&"")
	plain.projectile_hit = _blow()
	_combat.resolve()
	_check(_projectiles.shown_count() == 1 and _projectiles.shown_art(0) == Vfx.sheet(&"jeanne_light_dart"), "a missile that hits at once is shown too")
	target.hitstop = 0
	target.state = Body.State.IDLE
	_projectiles.spawn_from(plain, target.hurt_rect().get_center(), target.lane, 0, 1, 1.0)
	_combat.resolve()
	_check(_projectiles.shown_count() == 2 and _projectiles.shown_art(1) == null, "and one with no sheet, as its plain shape (%d)" % _projectiles.shown_count())
	# A piercing one goes on as itself.
	_fight()
	target = _target()
	var through: Move = _spell(&"jeanne_flame_sword")
	through.projectile_hit = _blow()
	through.projectile_pierce = true
	_projectiles.spawn_from(through, target.hurt_rect().get_center(), target.lane, 0, 1, 1.0)
	_combat.resolve()
	_check(_projectiles.count() == 1 and _projectiles.shown_count() == 0, "one that goes through what it hits flies on as itself")


## A new fight with nobody in it, its sparks and, unless `with_impacts` is false, its impacts.
func _fight(with_impacts: bool = true) -> void:
	_end_fight()
	_projectiles = Projectiles.new()
	_sparks = HitSparks.new()
	_impacts = Effects.new()
	_made.append_array([_projectiles, _sparks, _impacts])
	_combat = Combat.new()
	_combat.projectiles = _projectiles
	_combat.sparks = _sparks
	if with_impacts:
		_combat.impacts = _impacts


## A fighter of team 1 with 100 health, standing in `lane` and facing left.
func _target(lane: int = 1) -> Fighter:
	var fighter := Fighter.new()
	fighter.team = 1
	fighter.max_health = 100
	fighter.setup(PlayerInput.new(1, InputSource.Scripted.new(PackedInt32Array())), LANES, lane, 800.0)
	fighter.health = 100
	fighter.facing = -1
	fighter.depth_scale = SCALES[lane]
	_combat.fighters.append(fighter)
	_made.append(fighter)
	return fighter


## Team 0's projectile lands `hit` on `target` this tick.
func _strike(target: Body, hit: HitBox) -> void:
	_projectiles.spawn(target.hurt_rect().get_center(), 1.0, target.lane, 0, hit)
	_combat.resolve()


func _blow(damage: int = 10) -> HitBox:
	var hit := HitBox.new()
	hit.damage = damage
	hit.hitstun = 10
	return hit


func _test_a_landed_blow_plays_the_blood_burst() -> void:
	_fight()
	var target: Fighter = _target(0)
	var at: Vector2 = target.hurt_rect().get_center()
	_strike(target, _blow())
	_check(target.health == 90, "the blow landed (%d)" % target.health)
	_check(_impacts.count() == 1 and _impacts.sheet_of(0) == Vfx.sheet(Combat.HIT_ART), "a landed blow starts the blood burst (%d)" % _impacts.count())
	_check(_sparks.count() == 0, "in place of the drawn spark (%d)" % _sparks.count())
	var blood: EffectSheet = Vfx.sheet(Combat.HIT_ART)
	var rect: Rect2 = _impacts.rect_of(0)
	_check(rect.get_center().distance_to(at) < 2.0, "where the hit landed (%s against %s)" % [rect.get_center(), at])
	_check(rect.size.is_equal_approx(blood.cell * SCALES[0]), "at the size of the target's lane (%s)" % rect.size)


func _test_a_hit_plays_the_impact_it_names() -> void:
	_fight()
	var target: Fighter = _target()
	var hit: HitBox = _blow()
	hit.impact_art = &"jeanne_fire_hit"
	_strike(target, hit)
	_check(_impacts.count() == 1 and _impacts.sheet_of(0) == Vfx.sheet(&"jeanne_fire_hit"), "a hit that names the fire impact starts it, and no blood")
	_fight()
	target = _target()
	hit = _blow()
	hit.impact_art = &"no_such_effect"
	_strike(target, hit)
	_check(_impacts.count() == 1 and _impacts.sheet_of(0) == Vfx.sheet(Combat.HIT_ART), "one that names art that is not there plays the blood burst")


func _test_a_blocked_hit_plays_the_clang() -> void:
	_fight()
	var target: Fighter = _target()
	target.state = Fighter.State.BLOCK
	var hit: HitBox = _blow()
	hit.impact_art = &"jeanne_fire_hit"
	_strike(target, hit)
	_check(target.health == 100, "the guard stopped it")
	_check(_impacts.count() == 1 and _impacts.sheet_of(0) == Vfx.sheet(Combat.BLOCK_ART), "a blocked hit starts the block's clang, whatever the hit names")
	_check(_sparks.count() == 0, "and no drawn spark")


func _test_the_killing_blow_plays_the_blood_death() -> void:
	_fight()
	var target: Fighter = _target()
	_strike(target, _blow(100))
	_check(target.is_dying(), "the blow killed")
	_check(_impacts.count() == 1 and _impacts.sheet_of(0) == Vfx.sheet(Combat.DEATH_ART), "the blow that kills starts the blood death in place of the burst (%d)" % _impacts.count())
	# A body already dying is not killed twice.
	_fight()
	target = _target()
	target.health = 0
	_strike(target, _blow(10))
	_check(_impacts.count() == 1 and _impacts.sheet_of(0) == Vfx.sheet(Combat.HIT_ART), "a blow on a body already dying is a plain blow")
	# A kill by a hit with its own impact shows both: the fire, and the death.
	_fight()
	target = _target()
	var fire: HitBox = _blow(100)
	fire.impact_art = &"jeanne_fire_hit"
	_strike(target, fire)
	var sheets: Array[EffectSheet] = []
	for i in _impacts.count():
		sheets.append(_impacts.sheet_of(i))
	_check(sheets.size() == 2 and sheets.has(Vfx.sheet(&"jeanne_fire_hit")) and sheets.has(Vfx.sheet(Combat.DEATH_ART)), "a kill by fire shows the fire's impact and the death (%d)" % sheets.size())


## A hit that burns sets the body it kills on fire when the body's skin has a burning death
## (issue #63): the renderer then plays it, and the blood death stays out. A body with no
## such art dies in blood as before.
func _test_a_kill_by_fire_burns_a_body_that_has_a_burning_death() -> void:
	_fight()
	var fire: HitBox = _blow(100)
	fire.burns = true
	fire.impact_art = &"jeanne_fire_hit"
	var body: CrowdBody = _small_fry(800.0, 30)
	_check(not body.is_burning(), "a body is not on fire to begin with")
	_strike(body, fire)
	_check(body.is_dying() and body.is_burning(), "a kill by fire sets a body with a burning death on fire")
	_check(_impacts.count() == 1 and _impacts.sheet_of(0) == Vfx.sheet(&"jeanne_fire_hit"), "and shows the fire's impact without the blood death (%d)" % _impacts.count())
	var ticks: int = body.burn_ticks
	_combat.fighters.erase(body)
	for i in body.hitstop + 2:
		body.tick()
	_check(body.burn_ticks > ticks, "the fire's ticks run on")
	body.revive(LANES, SCALES, 1, 800.0, -1, load("res://data/enemies/small_fry.tres"))
	_check(not body.is_burning(), "a body back from the pool is not on fire")
	# Fire that does not kill only hurts.
	_fight()
	body = _small_fry(800.0, 30)
	var singe: HitBox = _blow(10)
	singe.burns = true
	_strike(body, singe)
	_check(not body.is_dying() and not body.is_burning(), "fire that does not kill sets nothing on fire")
	# A body killed a moment before, by a blow or by a body thrown into it, burns when the fire
	# reaches it: in a crowd the first one burning bowls the next over before the fire gets there.
	_fight()
	body = _small_fry(800.0, 30)
	_strike(body, _blow(100))
	_check(body.is_dying() and not body.is_burning() and body.can_be_hit(), "killed by a blow, it flies and is not on fire")
	_strike(body, fire)
	_check(body.is_burning(), "fire that reaches a dying body in the air sets it on fire")
	body.burn_ticks = 9
	_strike(body, fire)
	_check(body.burn_ticks == 9, "and fire on a body already burning does not light it again")
	# A plain blow that kills is the blood death as before.
	_fight()
	body = _small_fry(800.0, 30)
	_strike(body, _blow(100))
	_check(body.is_dying() and not body.is_burning(), "a kill by a plain blow sets nothing on fire")
	_check(_impacts.count() == 1 and _impacts.sheet_of(0) == Vfx.sheet(Combat.DEATH_ART), "and is the blood death")
	# A kind with no burning death in its art dies in blood, with the fire's impact.
	_fight()
	body = _small_fry(800.0, 30)
	var bare: CrowdKind = load("res://data/enemies/small_fry.tres").duplicate()
	bare.skin = ""
	body.revive(LANES, SCALES, 1, 800.0, -1, bare)
	body.health = 30
	_strike(body, fire)
	_check(body.is_dying() and not body.is_burning(), "a body with no burning death in its art is not set on fire")
	_check(_impacts.count() == 2, "and shows the fire's impact and the blood death (%d)" % _impacts.count())
	# So does a fighter, who has none.
	_fight()
	var fighter: Fighter = _target()
	_strike(fighter, fire)
	_check(fighter.is_dying() and not fighter.is_burning() and _impacts.count() == 2, "a fighter killed by fire dies in blood too (%d)" % _impacts.count())


func _test_a_barrel_does_not_bleed() -> void:
	_fight()
	_props = Props.new()
	_made.append(_props)
	_props.setup(LANES, SCALES)
	var barrel: Prop = _props.spawn(Prop.Kind.BARREL, 1, 800.0)
	_combat.fighters.append(barrel)
	_strike(barrel, _blow())
	_check(_impacts.count() == 0 and _sparks.count() == 1, "a hit on a barrel is the drawn spark, and no blood (%d, %d)" % [_impacts.count(), _sparks.count()])
	var fire: HitBox = _blow()
	fire.impact_art = &"jeanne_fire_hit"
	_strike(barrel, fire)
	_check(_impacts.count() == 1 and _impacts.sheet_of(0) == Vfx.sheet(&"jeanne_fire_hit"), "but a hit with its own impact shows it on a barrel too")


func _test_a_fight_with_no_impacts_keeps_its_sparks() -> void:
	_fight(false)
	var target: Fighter = _target()
	_strike(target, _blow())
	_check(_sparks.count() == 1 and _impacts.count() == 0, "with no impacts given, a landed blow is the drawn spark as before")
	target.state = Fighter.State.BLOCK
	_strike(target, _blow())
	_check(_sparks.count() == 2, "and so is a blocked one")


## A small fry of the crowd's team in the middle lane at `x`, with `health` left.
func _small_fry(x: float, health: int) -> CrowdBody:
	var body := CrowdBody.new()
	body.team = 1
	body.bounds = Vector2(-1.0e9, 1.0e9)
	body.revive(LANES, SCALES, 1, x, -1, load("res://data/enemies/small_fry.tres"))
	body.health = health
	_combat.fighters.append(body)
	_made.append(body)
	return body


func _test_a_body_bowled_over_bleeds_and_one_killed_by_it_dies_in_blood() -> void:
	for dies: bool in [false, true]:
		_fight()
		var flier: CrowdBody = _small_fry(700.0, 1000)
		# The carry does a jab's damage, 5.
		var bowled: CrowdBody = _small_fry(790.0, 5 if dies else 1000)
		var launcher: HitBox = _blow(1)
		launcher.launch = 14.0
		launcher.knockback = 16.0
		_strike(flier, launcher)
		# The flier may bowl its neighbour over in the very tick it is launched.
		_check(_impacts.count() >= 1 and _impacts.sheet_of(0) == Vfx.sheet(Combat.HIT_ART), "the launching blow bleeds (%d)" % _impacts.count())
		for i in 40:
			if not flier.carried.is_empty():
				break
			flier.tick()
			bowled.tick()
			_combat.resolve()
		_check(flier.carried.has(bowled), "the flier bowled the body ahead over")
		var last: EffectSheet = _impacts.sheet_of(_impacts.count() - 1) if _impacts.count() > 0 else null
		_check(_impacts.count() == 2 and last == Vfx.sheet(Combat.DEATH_ART if dies else Combat.HIT_ART), "a body bowled over %s (%d)" % ["and killed by it dies in blood" if dies else "bleeds", _impacts.count()])
		_check(_sparks.count() == 0, "with no drawn spark")


func _test_a_full_pool_drops_the_impact() -> void:
	_fight()
	var blood: EffectSheet = Vfx.sheet(Combat.HIT_ART)
	for i in Effects.CAPACITY:
		_impacts.spawn(blood, Vector2.ZERO, 1)
	var target: Fighter = _target()
	_strike(target, _blow())
	_check(target.health == 90 and _impacts.count() == Effects.CAPACITY, "with the pool full the blow still lands and its impact is dropped")


const SPELLS: Dictionary[String, Array] = {
	"fireball": [&"jeanne_flame_sword", &"jeanne_fire_hit"],
	"fireball_heavy": [&"jeanne_flame_sword", &"jeanne_fire_hit"],
	"super_fireball": [&"jeanne_super_sword", &"jeanne_fire_hit"],
	"missiles_light": [&"jeanne_light_dart", &"jeanne_light_hit"],
	"missiles_heavy": [&"jeanne_light_dart", &"jeanne_light_hit"],
	"blast_light": [&"jeanne_blast", &"jeanne_fire_hit"],
	"blast_heavy": [&"jeanne_blast", &"jeanne_fire_hit"],
}


func _test_jeannes_spells_name_their_art() -> void:
	for id: String in SPELLS:
		var move: Move = load("res://data/moves/poc/%s.tres" % id)
		_check(move.projectile_art == SPELLS[id][0] and Vfx.sheet(move.projectile_art) != null, "%s is drawn from %s (%s)" % [id, SPELLS[id][0], move.projectile_art])
		_check(move.projectile_hit.impact_art == SPELLS[id][1] and Vfx.sheet(move.projectile_hit.impact_art) != null, "and lands with %s (%s)" % [SPELLS[id][1], move.projectile_hit.impact_art])
		_check(move.projectile_art_scale > 0.0, "%s has a size to be drawn at" % id)
		var of_fire: bool = SPELLS[id][1] == &"jeanne_fire_hit"
		_check(move.projectile_hit.burns == of_fire, "%s %s what it kills" % [id, "burns" if of_fire else "does not burn"])
	# Every move of hers that sends something out is in the list above.
	for file in DirAccess.get_files_at("res://data/moves/poc"):
		if not file.ends_with(".tres"):
			continue
		var move: Move = load("res://data/moves/poc".path_join(file))
		_check(move.projectile_frame < 0 or SPELLS.has(file.get_basename()), "%s sends something out and is checked here" % file)
	var light: Move = load("res://data/moves/poc/fireball.tres")
	var heavy: Move = load("res://data/moves/poc/fireball_heavy.tres")
	_check(heavy.projectile_art_scale > light.projectile_art_scale, "the heavy sword of flame is the larger one")
	light = load("res://data/moves/poc/blast_light.tres")
	heavy = load("res://data/moves/poc/blast_heavy.tres")
	_check(heavy.projectile_art_scale > light.projectile_art_scale, "and the heavy blast's fire the larger one")


## The thrower's rock has a sprite of its own (issue #4): a grey stone turning as it flies. It names
## no impact, so it bleeds like any blow. The boss's shot still has none.
func _test_the_thrower_s_rock_is_drawn() -> void:
	var shot: Move = load("res://data/moves/boss/boss_shot.tres")
	_check(shot.projectile_frame >= 0 and shot.projectile_art == &"" and shot.projectile_hit.impact_art == &"", "the boss's shot keeps its plain shape until it has art of its own")
	var rock: Move = load("res://data/moves/crowd/rock.tres")
	_check(rock.projectile_art == &"rock" and rock.projectile_hit.impact_art == &"", "the rock names its sprite and no impact of its own")
	var sheet: EffectSheet = Vfx.sheet(&"rock")
	_check(sheet != null and sheet.frames == 8 and sheet.columns == 3 and sheet.cell == Vector2(32.0, 32.0) and sheet.ticks == 5, "the rock is 8 frames of 32 by 32 in rows of 3, 83 ms each")
	_check(sheet != null and sheet.anchor == Vector2(16.0, 16.0), "anchored on its middle")
	# Its box is 0.55 of a projectile's 34 pixel radius, about 37 across; the stone is drawn 26 across.
	_check(is_equal_approx(rock.projectile_art_scale, 1.5), "drawn at one and a half times, so the stone fills its box (%s)" % rock.projectile_art_scale)
	# In the frame the bake shows on that tick his open hand is 158 pixels in front of his feet and 175 above.
	_check(rock.projectile_frame == 20 and rock.projectile_offset == Vector2(150.0, -175.0), "it leaves from his open hand, on the tick his arm is out (%s)" % rock.projectile_offset)
	var projectiles := Projectiles.new()
	projectiles.spawn_from(rock, Vector2(400.0, 700.0), 1, 0, 1, 1.0)
	_check(projectiles.art_of(0) == sheet, "a thrown rock is drawn from it")
	_check(projectiles.art_frame(0) == 0, "from its first frame")
	for i in sheet.ticks * 9:
		projectiles.tick([])
	_check(projectiles.count() == 1 and projectiles.art_frame(0) == 1, "and it turns round and round for as long as it flies (%d)" % projectiles.art_frame(0))
	projectiles.free()


func _test_the_sheets_a_set_of_moves_can_show() -> void:
	var moves: Array[Move] = [load("res://data/moves/poc/fireball.tres"), load("res://data/moves/poc/fireball_heavy.tres"),
			load("res://data/moves/poc/missiles_light.tres"), load("res://data/moves/poc/light.tres")]
	var swing := Move.new()
	var box := HitBox.new()
	box.impact_art = &"hit_block"
	swing.hit_boxes = [box]
	moves.append(swing)
	# As text: names of this kind do not sort by their letters.
	var names: Array[String] = []
	for name in Vfx.names_of(moves):
		names.append(String(name))
	names.sort()
	_check(names == ["hit_block", "jeanne_fire_hit", "jeanne_flame_sword", "jeanne_light_dart", "jeanne_light_hit"], "the projectiles' art and the hits' impacts, a swing's included, each once (%s)" % [names])


## An effect PixelLab builds around a figure has him in its main sheet (the first aura did);
## the pack's own layer is the effect alone, and these are that. Her armour is steel: grey
## pixels of middling brightness, of which fire and light have none.
func _test_the_taunt_sheets_have_no_figure_in_them() -> void:
	for name: StringName in [&"jeanne_taunt_pull"]:
		var sheet: EffectSheet = Vfx.sheet(name)
		_check(sheet != null and sheet.frames == 12 and sheet.columns == 4 and sheet.ticks == 5, "%s is 12 frames in rows of 4, 83 ms each" % name)
		if sheet == null:
			continue
		var image: Image = sheet.texture.get_image()
		var greys: int = 0
		var drawn: int = 0
		for y in range(0, image.get_height(), 2):
			for x in range(0, image.get_width(), 2):
				var c: Color = image.get_pixel(x, y)
				if c.a8 == 0:
					continue
				drawn += 1
				var most: int = maxi(c.r8, maxi(c.g8, c.b8))
				if most - mini(c.r8, mini(c.g8, c.b8)) < 24 and most > 60 and most < 200:
					greys += 1
		_check(drawn > 1000 and greys == 0, "%s has no steel in it: no figure (%d grey of %d)" % [name, greys, drawn])
		# One-sided: the anchor is at the sheet's near end, so nearly all of it is in front of her.
		_check(sheet.anchor.x <= 20.0 and sheet.cell.x >= 300.0, "%s reaches forward from its anchor, not round it (anchor %s of %s)" % [name, sheet.anchor, sheet.cell])
	_check(Vfx.sheet(&"jeanne_taunt_pull").anchor == Vector2(16.0, 91.0), "the pull's anchor is where its ribbons meet, on her shield")
	for old in ["jeanne_taunt_aura", "jeanne_taunt_aura_behind", "jeanne_taunt_aura_front"]:
		_check(not FileAccess.file_exists("res://assets/vfx/%s.png" % old), "the ring all round her is gone (%s)" % old)
	# Ben, 2026-12-31, of his two picks: "Let's do P1". The other, the glare, is gone.
	_check(not FileAccess.file_exists("res://assets/vfx/jeanne_taunt_glare.png") and not FileAccess.file_exists("res://assets/vfx/jeanne_taunt_glare.json"), "the glare, the pick not kept, is gone")


func _test_a_guard_that_taunts_shows_its_effect() -> void:
	_fight()
	var fighter: Fighter = _target()
	fighter.facing = 1
	var view := FighterView.new()
	fighter.add_child(view)
	view._fighter = fighter  # the test runs outside the tree, where the view would find it itself
	var pull: EffectSheet = Vfx.sheet(&"jeanne_taunt_pull")
	view.taunt_effect = pull
	view.taunt_at = Vector2(110.0, -146.0)
	fighter.taunts = true
	_check(not view.shows_taunt(), "standing, there is no effect")
	fighter.state = Fighter.State.BLOCK
	_check(view.shows_taunt(), "holding a guard that taunts, there is")
	fighter.taunts = false
	_check(not view.shows_taunt(), "a guard that does not taunt shows none")
	fighter.taunts = true
	# Its anchor on her shield, the rest reaching forward: nothing of it behind her (issue #63).
	var rect: Rect2 = view.taunt_rect()
	_check(rect == Rect2(110.0 - 16.0, -146.0 - 91.0, 387.0, 192.0), "its anchor is on her shield and it reaches forward from there (%s)" % rect)
	_check(rect.position.x > 0.0, "all of it in front of her feet")
	_check(view.taunt_frame() == 0, "from its first frame")
	for i in pull.ticks * 3:
		view.tick_taunt()
	_check(view.taunt_frame() == 3, "a frame every five ticks (%d)" % view.taunt_frame())
	for i in pull.ticks * 10:
		view.tick_taunt()
	_check(view.taunt_frame() == 1, "and round again after its twelve (%d)" % view.taunt_frame())
	fighter.facing = -1
	rect = view.taunt_rect()
	_check(rect == Rect2(-(110.0 - 16.0) - 387.0, -146.0 - 91.0, -387.0, 192.0), "facing left it is mirrored about her feet (%s)" % rect)
	_check(rect.position.x + absf(rect.size.x) < 0.0, "in front of her again, which is now to the left")
	fighter.state = Fighter.State.IDLE
	view.tick_taunt()
	fighter.state = Fighter.State.BLOCK
	_check(view.taunt_frame() == 0, "a guard raised again starts it again")
	view.taunt_effect = null
	_check(not view.shows_taunt(), "and a view with no effect shows none")


func _test_the_stage_wires_the_effects() -> void:
	# Read at the start, not at the first cast: a large sheet alone takes over a frame to read.
	Vfx.forget()
	_check(not Vfx.is_read(&"jeanne_sun"), "forgotten, no sheet is kept")
	PocStage.mode = PocStage.Mode.MELEE
	var stage: PocStage = (load("res://scenes/levels/poc_stage/poc_stage.tscn") as PackedScene).instantiate()
	root.add_child(stage)
	_made.append(stage)
	_check(stage._combat.impacts != null and stage._combat.impacts == stage._effects, "the stage's fight plays its impacts through the stage's effects")
	_check(stage._projectiles.lane_ys == stage.lanes() and stage._projectiles.lane_scales == stage.scales(), "its projectiles know the lanes (%s)" % stage._projectiles.lane_ys)
	stage.debug_key(KEY_F2)
	_check(stage._projectiles.lane_ys == stage.lanes() and stage._projectiles.lane_scales == stage.scales(), "and follow them when the depth preset changes (%s)" % stage._projectiles.lane_ys)
	# What lies on the ground is under everything that fights, in any lane, and over the ground,
	# whether that is the camp's art (lower) or the stage's own plain ground and lines (the
	# stage's own drawing, which comes before any child's): its layer is at height 0 and the
	# projectiles are the stage's first child, before the scene's player, the props and the crowd.
	var layer: Node2D = stage._projectiles.ground
	var under: bool = layer.z_index == 0 and stage.z_index == 0 and stage._projectiles.get_index() == 0
	for node: Node2D in [stage.crowd, stage.props]:
		under = under and node.z_index >= 0 and node.get_index() > 0
	for fighter in stage.players:
		fighter.lane = 0
		fighter.tick()
		under = under and fighter.z_index == 0 and fighter.get_index() > 0
	_check(under and stage._projectiles.z_index == 3, "the stage draws what lies on the ground under its bodies, even a player in the back lane, and the rest over them")
	_check(stage.art.z_index < layer.z_index, "and over the camp's ground art, which is lower")
	# The boss fight has lanes of its own, set after the stage is built.
	PocStage.mode = PocStage.Mode.BOSS_FIGHT
	var boss_stage: PocStage = (load("res://scenes/levels/poc_stage/poc_stage.tscn") as PackedScene).instantiate()
	root.add_child(boss_stage)
	_made.append(boss_stage)
	_check(boss_stage._projectiles.lane_ys == boss_stage.lanes() and boss_stage._projectiles.lane_scales == boss_stage.scales(), "the boss fight's projectiles know its lanes (%s against %s)" % [boss_stage._projectiles.lane_ys, boss_stage.lanes()])
	var view: FighterView = stage.views[0]
	_check(view.taunt_layer != null and view.taunt_layer.get_parent() == view and stage.players[0].z_index + view.taunt_layer.z_index > 2 + stage._effects.z_index, "the taunt's effect is drawn on a layer over every lane's bodies and the effects (%d)" % view.taunt_layer.z_index)
	_check(stage.players[0].taunts and view.taunt_effect != null and view.taunt_effect == Vfx.sheet(PocStage.TAUNT_EFFECT) and view.taunt_at == PocStage.TAUNT_AT, "the stage gives the view of a player whose guard taunts its effect, and where her shield is")
	_check(PocStage.TAUNT_EFFECT == &"jeanne_taunt_pull" and stage.crowd.taunt_mark != null and stage.crowd.taunt_mark == Vfx.sheet(PocStage.TAUNT_MARK), "and gives the crowd the mark its caught bodies wear")
	for name: StringName in [&"jeanne_blast", &"jeanne_flame_sword", &"jeanne_super_sword", &"jeanne_light_dart", &"jeanne_fire_hit", &"jeanne_light_hit", Combat.HIT_ART, Combat.BLOCK_ART, Combat.DEATH_ART, PocStage.TAUNT_EFFECT, PocStage.TAUNT_MARK, &"rock"]:
		_check(Vfx.is_read(name), "the stage has read %s before the fight starts" % name)
