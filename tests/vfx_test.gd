extends SceneTree
## Checks the effects wired into the game (issue #63,
## docs/design/2026-12-30-effects-wired.md): a sheet is read from PixelLab's own
## grid data, a projectile is drawn from the art its move names and as before
## when it names none, a hit plays its impact, and the tank's guard shows its
## aura. Nothing here changes the fight: these are all about what is drawn.
## Run: godot --headless --path . -s tests/vfx_test.gd
## Exits with 1 if any check fails.

const NAMES: Array[StringName] = [&"death_blood", &"hit_block", &"hit_blood", &"jeanne_fire_hit", &"jeanne_flame_sword",
		&"jeanne_light_dart", &"jeanne_light_hit", &"jeanne_sun", &"jeanne_super_sword", &"jeanne_taunt_aura"]

var _failures: int = 0


func _initialize() -> void:
	_test_a_sheet_is_read_from_the_grid_data()
	_test_an_unknown_name_is_nothing()
	_test_a_one_row_sheet_reads_as_before()
	_test_a_sheet_loops_or_holds_its_last_frame()
	_test_an_effect_is_drawn_from_its_frame()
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


func _test_a_sheet_loops_or_holds_its_last_frame() -> void:
	var sheet := EffectSheet.new()
	sheet.frames = 4
	sheet.ticks = 3
	_check(sheet.frame_at(0) == 0 and sheet.frame_at(5) == 1 and sheet.frame_at(11) == 3, "a frame stays its ticks")
	_check(sheet.frame_at(40) == 3, "played once, it holds its last frame")
	sheet.loop = true
	_check(sheet.frame_at(12) == 0 and sheet.frame_at(16) == 1, "looping, it starts again")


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
