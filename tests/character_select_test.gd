extends SceneTree
## Checks the character select (issue #175): the menu leads to a grid of six portraits, only
## Jeanne's is lit and can be picked, and picking her starts the fight in her skin.
## Run: godot --headless --path . -s tests/character_select_test.gd
## Exits with 1 if any check fails.

const MENU: String = "res://scenes/main/main.tscn"
const SELECT: String = "res://scenes/main/character_select/character_select.tscn"
const JEANNE_SKIN: String = "res://assets/sprites/jeanne/auburn_lys"

var _failures: int = 0


func _initialize() -> void:
	_tests()


func _tests() -> void:
	await process_frame
	PocStage.log_runs = false
	PocStage.mode = PocStage.Mode.SANDBOX
	_test_the_grid()
	_test_the_cursor()
	await _test_a_black_cell_starts_nothing()
	await _test_jeanne_starts_the_fight()
	await _test_esc_goes_back_to_the_menu()
	await _test_the_keys()
	await _test_the_debug_skin_screen_starts_the_level()
	await _test_the_menu_leads_to_the_grid()
	PocStage.log_runs = false
	PocStage.skin_choice = ""
	PocStage.story = false
	PocStage.solo = false
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


## The select with the keyboard seated: a first key, which takes a seat and does nothing else
## (issue #237).
func _select() -> CharacterSelect:
	var select: CharacterSelect = (load(SELECT) as PackedScene).instantiate()
	root.add_child(select)
	select._unhandled_input(_key(KEY_K))
	return select


## Lets a change of scene happen, says which scene is there now, and closes it.
func _scene_after() -> String:
	await process_frame
	await process_frame
	var path: String = current_scene.scene_file_path if current_scene != null else ""
	if current_scene != null:
		current_scene.free()
	return path


func _test_the_grid() -> void:
	var select: CharacterSelect = _select()
	_check(CharacterSelect.SLOTS == 6 and CharacterSelect.COLUMNS == 3, "six cells, three by two")
	var jeanne: CharacterData = select.character_at(0)
	_check(jeanne != null and jeanne.id == &"jeanne" and jeanne.display_name == "Jeanne" and jeanne.playable, "the first cell is Jeanne's")
	_check(jeanne != null and jeanne.skin == JEANNE_SKIN, "in the game's default skin (%s)" % (jeanne.skin if jeanne != null else ""))
	_check(jeanne != null and jeanne.portrait != null and jeanne.portrait.get_size() == Vector2(256.0, 256.0), "with a portrait of 256 by 256")
	_check(select.is_lit(0), "her cell is lit")
	# After her, the roster's prototypes (issue #238), each lit in its cell; the rest are black.
	for slot in range(1, Roster.ALL.size()):
		_check(select.character_at(slot) == Roster.ALL[slot] and select.is_lit(slot), "cell %d is the roster's next fighter" % (slot + 1))
	for slot in range(Roster.ALL.size(), CharacterSelect.SLOTS):
		_check(select.character_at(slot) == null and not select.is_lit(slot), "cell %d is blacked out" % (slot + 1))
	_check(CharacterSelect.UNKNOWN != null and CharacterSelect.UNKNOWN.get_size() == Vector2(256.0, 256.0), "the black bust is 256 by 256 too")
	# Six cells that do not overlap, all on the screen.
	var cells: Array[Rect2] = []
	for slot in CharacterSelect.SLOTS:
		cells.append(select.cell_rect(slot))
	var apart: bool = true
	for a in cells.size():
		apart = apart and Rect2(Vector2.ZERO, Vector2(1920.0, 1080.0)).encloses(cells[a]) and cells[a].size.x >= 256.0 and cells[a].size.y >= 256.0
		for b in range(a + 1, cells.size()):
			apart = apart and not cells[a].intersects(cells[b])
	_check(apart, "the six cells are on the screen, each at least a portrait's size, none over another")
	_check(cells[1].position.x > cells[0].position.x and cells[3].position.y > cells[0].position.y and is_equal_approx(cells[3].position.x, cells[0].position.x), "three in a row, the fourth under the first")
	select.free()


func _test_the_cursor() -> void:
	var select: CharacterSelect = _select()
	_check(select.cursor == 0 and select.name_shown() == "Jeanne", "the cursor starts on Jeanne, and her name shows")
	select.move(0, 1)
	_check(select.cursor == 3 and select.name_shown() == "???", "a black cell has no name (%s)" % select.name_shown())
	select.move(0, -1)
	select.move(1, 0)
	_check(select.cursor == 1, "right goes to the next cell")
	select.move(1, 0)
	select.move(1, 0)
	_check(select.cursor == 0, "right wraps along the row")
	select.move(0, 1)
	_check(select.cursor == 3, "down goes to the cell under")
	_check(select.name_shown() == "???", "a black cell has no name (%s)" % select.name_shown())
	select.move(-1, 0)
	_check(select.cursor == 5, "left wraps along the row")
	select.move(0, 1)
	_check(select.cursor == 2, "down wraps to the top")
	select.move(0, -1)
	_check(select.cursor == 5, "and up to the bottom")
	select.free()


func _test_a_black_cell_starts_nothing() -> void:
	var select: CharacterSelect = _select()
	PocStage.skin_choice = "before"
	select.move(0, 1)
	_check(not select.confirm(), "confirming on a black cell starts nothing")
	_check(PocStage.skin_choice == "before" and select.shaking(), "it only shakes the cell")
	await process_frame
	await process_frame
	_check(current_scene == null and is_instance_valid(select), "and the grid stays")
	select.free()


func _test_jeanne_starts_the_fight() -> void:
	var select: CharacterSelect = _select()
	PocStage.skin_choice = PocStage.NO_SKIN
	PocStage.story = false
	_check(select.confirm(), "confirming on Jeanne starts the fight")
	_check(PocStage.skin_choice == JEANNE_SKIN, "in her skin, whatever was worn before (%s)" % PocStage.skin_choice)
	_check(PocStage.story, "and the level tells its story")
	select.free()
	_check((await _scene_after()).ends_with("poc_stage.tscn"), "the fight's scene opens")


func _test_esc_goes_back_to_the_menu() -> void:
	var select: CharacterSelect = _select()
	select.back()
	select.free()
	_check((await _scene_after()).ends_with("main.tscn"), "Esc goes back to the menu")


## Last: the menu asks for a log, so nothing may start a fight after it here.
func _test_the_menu_leads_to_the_grid() -> void:
	var menu: Node = (load(MENU) as PackedScene).instantiate()
	root.add_child(menu)
	menu.call("_pick")  # the list of Solo (issue #261)
	menu.call("_start")
	menu.free()
	_check((await _scene_after()) == SELECT, "the menu's start goes to the grid")


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	return event


## The keys themselves, as the screen reads them.
func _test_the_keys() -> void:
	var select: CharacterSelect = _select()
	select._unhandled_input(_key(KEY_RIGHT))
	_check(select.cursor == 1, "right moves right")
	select._unhandled_input(_key(KEY_DOWN))
	_check(select.cursor == 4, "down moves down")
	select._unhandled_input(_key(KEY_A))
	_check(select.cursor == 3, "A moves left")
	select._unhandled_input(_key(KEY_W))
	_check(select.cursor == 0, "W moves up")
	var held := _key(KEY_RIGHT)
	held.echo = true
	select._unhandled_input(held)
	var up := _key(KEY_RIGHT)
	up.pressed = false
	select._unhandled_input(up)
	_check(select.cursor == 0, "a key held down or let go moves nothing")
	select._unhandled_input(_key(KEY_LEFT))
	_check(select.cursor == 2, "left wraps")
	PocStage.story = false
	select._unhandled_input(_key(KEY_DOWN))  # the second row: black while the roster fills the first
	select._unhandled_input(_key(KEY_ENTER))
	_check(select.shaking() and not PocStage.story, "Enter on a black cell only shakes it")
	select._unhandled_input(_key(KEY_UP))
	select._unhandled_input(_key(KEY_RIGHT))
	for confirm: Key in [KEY_ENTER, KEY_SPACE, KEY_J]:
		PocStage.story = false
		select._unhandled_input(_key(confirm))
		_check(PocStage.story, "%s on Jeanne starts the fight" % OS.get_keycode_string(confirm))
	select.free()
	_check((await _scene_after()).ends_with("poc_stage.tscn"), "the fight's scene opens")
	select = _select()
	select._unhandled_input(_key(KEY_ESCAPE))
	select.free()
	_check((await _scene_after()).ends_with("main.tscn"), "Esc goes back to the menu")
	PocStage.story = false


## Run by hand, the debug skin screen (issue #104) starts the level in the skin it shows,
## whatever mode the stage was last in, and without the level's story.
func _test_the_debug_skin_screen_starts_the_level() -> void:
	PocStage.mode = PocStage.Mode.BOSS_FIGHT
	PocStage.story = false
	PocStage.skin_choice = ""
	var screen: Node = (load("res://scenes/tools/skin_select/skin_select.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	screen.call("_unhandled_input", _key(KEY_ENTER))
	_check(PocStage.mode == PocStage.Mode.MELEE and PocStage.skin_choice != "" and not PocStage.story, "the level, in the skin shown, with nobody speaking (mode %d, skin %s)" % [PocStage.mode, PocStage.skin_choice])
	screen.free()
	_check((await _scene_after()).ends_with("poc_stage.tscn"), "and the fight's scene opens")
	PocStage.skin_choice = ""
	PocStage.mode = PocStage.Mode.SANDBOX
