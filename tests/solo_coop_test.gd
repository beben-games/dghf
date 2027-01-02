extends SceneTree
## Checks the menu's two parties (issue #261): Solo, where a player alone plays Jeanne and
## nobody joins the fight, and Co-op, which has the select and the joining of issue #237 and
## which one player may start alone.
## Run: godot --headless --path . -s tests/solo_coop_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const SELECT: String = "res://scenes/main/character_select/character_select.tscn"
const MENU: String = "res://scenes/main/main.tscn"
const LEVEL_NAME: String = "Test Level 1 - Domrémy"
const A: int = Buttons.LIGHT
const R: int = Buttons.RIGHT

var _failures: int = 0


func _initialize() -> void:
	_tests()


func _tests() -> void:
	await process_frame
	PocStage.log_runs = false
	PocStage.story = false
	await _test_the_menu_opens_on_the_two_parties()
	await _test_solo_lists_three_and_starts_a_solo_game()
	await _test_coop_lists_two_and_starts_a_coop_game()
	_test_back_returns_to_the_parties()
	_test_the_menu_opens_on_the_party_played_last()
	_test_a_player_alone_has_jeanne_only()
	await _test_one_player_starts_a_coop_game_as_another()
	_test_nobody_joins_a_solo_fight()
	_test_a_lost_pad_comes_back_in_a_solo_fight()
	_test_a_replay_seats_whoever_it_recorded()
	PocStage.log_runs = false
	PocStage.solo = false
	PocStage.story = false
	PocStage.skin_choice = ""
	PocStage.mode = PocStage.Mode.BOSS_FIGHT
	PocStage.seat_devices = PackedInt32Array()
	PocStage.seat_characters = []
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	return event


func _button(device: int, button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = true
	return event


func _scripted(samples: Array) -> InputSource:
	return InputSource.Scripted.new(PackedInt32Array(samples))


## The menu as the game opens it, with no party played before.
func _menu() -> Node:
	var script: GDScript = load("res://scenes/main/main.gd")
	script.set("party", 0)
	var menu: Node = (load(MENU) as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	return menu


## The lines the menu offers, without the marks around the one selected.
func _offered(menu: Node) -> Array[String]:
	var lines: Array[String] = []
	for label: Label in menu._labels:
		if label.visible:
			lines.append(label.text.trim_prefix("> ").trim_suffix(" <"))
	return lines


## Lets a change of scene happen, says which scene is there now, and closes it.
func _scene_after() -> String:
	await process_frame
	await process_frame
	var path: String = current_scene.scene_file_path if current_scene != null else ""
	if current_scene != null:
		current_scene.free()
	return path


func _select(solo: bool, mode: PocStage.Mode = PocStage.Mode.MELEE) -> CharacterSelect:
	PocStage.solo = solo
	PocStage.mode = mode
	var select: CharacterSelect = (load(SELECT) as PackedScene).instantiate()
	root.add_child(select)
	current_scene = select
	return select


func _stage(solo: bool, seated: Array[int], devices: Dictionary[int, InputSource]) -> PocStage:
	PocStage.solo = solo
	PocStage.mode = PocStage.Mode.MELEE
	PocStage.story = false
	PocStage.seat_devices = PackedInt32Array(seated)
	var who: Array[CharacterData] = []
	for i in seated.size():
		who.append(Roster.JEANNE)
	PocStage.seat_characters = who
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	stage.device_sources = devices
	root.add_child(stage)
	return stage


func _test_the_menu_opens_on_the_two_parties() -> void:
	var menu: Node = _menu()
	_check(_offered(menu) == (["Solo", "Co-op"] as Array[String]), "the menu opens on Solo and Co-op (%s)" % [_offered(menu)])
	_check(menu._labels[0].text == "> Solo <", "with Solo the one selected (%s)" % menu._labels[0].text)
	menu._unhandled_input(_key(KEY_DOWN))
	_check(menu._labels[1].text == "> Co-op <" and menu._labels[0].text == "Solo", "down moves to Co-op")
	menu._unhandled_input(_key(KEY_DOWN))
	_check(menu._labels[0].text == "> Solo <", "and down again comes round to Solo")
	# No line of the menu's text runs off the screen, on any of its three lists.
	var lists: Array[String] = ["the first list", "Solo's list", "Co-op's list"]
	for i in lists.size():
		if i == 1:
			menu._unhandled_input(_key(KEY_ENTER))
		elif i == 2:
			menu._unhandled_input(_key(KEY_ESCAPE))
			menu._unhandled_input(_key(KEY_DOWN))
			menu._unhandled_input(_key(KEY_ENTER))
		# A label takes the height of its wrapped text a frame after the text is set.
		await process_frame
		await process_frame
		for child in menu.get_children():
			var label := child as Label
			if label == null or not label.visible:
				continue
			var box := Rect2(label.position, label.size)
			_check(box.position.x >= 0.0 and box.end.x <= 1920.0 and box.end.y <= 1080.0, "on %s, a line of text stays on the screen (%s: %s)" % [lists[i], box, label.text.left(40)])
		_check(menu._help.size.y > 40.0 and menu._what.size.y > 40.0, "(each block of text has the height of its two lines or more: %.0f, %.0f)" % [menu._help.size.y, menu._what.size.y])
		_check(menu._what.get_rect().position.y >= menu._help.get_rect().end.y, "on %s, the two blocks of text do not overlap (%s, %s)" % [lists[i], menu._help.get_rect(), menu._what.get_rect()])
	menu.free()


func _test_solo_lists_three_and_starts_a_solo_game() -> void:
	var menu: Node = _menu()
	PocStage.solo = false
	PocStage.mode = PocStage.Mode.SANDBOX
	menu._unhandled_input(_key(KEY_ENTER))
	_check(current_scene == menu, "Enter on Solo starts nothing yet")
	_check(_offered(menu) == ([LEVEL_NAME, "Boss fight", "Sandbox"] as Array[String]), "it lists the level, the boss fight and the sandbox (%s)" % [_offered(menu)])
	_check(menu._labels[0].text == "> %s <" % LEVEL_NAME, "with the level the one selected (%s)" % menu._labels[0].text)
	menu._unhandled_input(_key(KEY_ENTER))
	_check(PocStage.solo and PocStage.mode == PocStage.Mode.MELEE and PocStage.log_runs, "Enter on the level asks for the level, solo, with its log")
	_check((await _scene_after()) == SELECT, "and opens the character select")
	PocStage.log_runs = false
	# The boss fight, the second of the three, is a solo game too.
	menu = _menu()
	menu._unhandled_input(_key(KEY_ENTER))
	menu._unhandled_input(_key(KEY_DOWN))
	menu._unhandled_input(_key(KEY_ENTER))
	_check(PocStage.solo and PocStage.mode == PocStage.Mode.BOSS_FIGHT, "the second line of Solo is the boss fight")
	await _scene_after()
	PocStage.log_runs = false


func _test_coop_lists_two_and_starts_a_coop_game() -> void:
	var menu: Node = _menu()
	PocStage.solo = true
	PocStage.mode = PocStage.Mode.BOSS_FIGHT
	menu._unhandled_input(_key(KEY_DOWN))
	menu._unhandled_input(_key(KEY_ENTER))
	_check(_offered(menu) == ([LEVEL_NAME, "Sandbox"] as Array[String]), "Co-op lists the level and the sandbox, not the boss fight, which seats one (%s)" % [_offered(menu)])
	menu._unhandled_input(_key(KEY_DOWN))
	menu._unhandled_input(_key(KEY_DOWN))
	_check(menu._labels[0].text == "> %s <" % LEVEL_NAME, "down twice comes round its two lines")
	menu._unhandled_input(_key(KEY_DOWN))
	menu._unhandled_input(_key(KEY_ENTER))
	_check(not PocStage.solo and PocStage.mode == PocStage.Mode.SANDBOX and PocStage.log_runs, "Enter on its second line asks for the sandbox, not solo")
	_check((await _scene_after()) == SELECT, "and opens the character select")
	PocStage.log_runs = false
	# A pad picks as a key does.
	menu = _menu()
	menu._unhandled_input(_button(0, JOY_BUTTON_DPAD_DOWN))
	menu._unhandled_input(_button(0, JOY_BUTTON_A))
	menu._unhandled_input(_button(0, JOY_BUTTON_A))
	_check(not PocStage.solo and PocStage.mode == PocStage.Mode.MELEE, "a pad's down, (A), (A) starts the level in co-op")
	await _scene_after()
	PocStage.log_runs = false


func _test_back_returns_to_the_parties() -> void:
	var menu: Node = _menu()
	menu._unhandled_input(_key(KEY_DOWN))
	menu._unhandled_input(_key(KEY_ENTER))
	menu._unhandled_input(_key(KEY_DOWN))
	menu._unhandled_input(_key(KEY_ESCAPE))
	_check(_offered(menu) == (["Solo", "Co-op"] as Array[String]), "Esc on the levels goes back to Solo and Co-op (%s)" % [_offered(menu)])
	_check(menu._labels[1].text == "> Co-op <", "on the one it came from")
	menu._unhandled_input(_key(KEY_ESCAPE))
	_check(current_scene == menu and _offered(menu) == (["Solo", "Co-op"] as Array[String]), "Esc there does nothing")
	menu._unhandled_input(_key(KEY_UP))
	menu._unhandled_input(_key(KEY_ENTER))
	_check(menu._labels[0].text == "> %s <" % LEVEL_NAME, "a list opens on its first line, whatever line the other was left on")
	menu.free()
	PocStage.log_runs = false


func _test_the_menu_opens_on_the_party_played_last() -> void:
	var menu: Node = _menu()
	menu._unhandled_input(_key(KEY_DOWN))
	menu._unhandled_input(_key(KEY_ENTER))
	menu.free()
	var again: Node = (load(MENU) as PackedScene).instantiate()
	root.add_child(again)
	_check(_offered(again) == (["Solo", "Co-op"] as Array[String]) and again._labels[1].text == "> Co-op <", "opened again after Co-op was picked, as back from a co-op game, the menu is on Co-op (%s)" % again._labels[1].text)
	again.free()
	_menu().free()


func _test_a_player_alone_has_jeanne_only() -> void:
	var select: CharacterSelect = _select(true)
	_check(select.max_seats() == 1, "one seat in a solo game (%d)" % select.max_seats())
	_check(select.seats.is_empty() and not select._name.text.contains("join") and select._name.text != "", "before the player sits, the screen asks for a button without speaking of joining (%s)" % select._name.text)
	select._unhandled_input(_key(KEY_K))
	_check(select.seats.size() == 1, "(the keyboard sits)")
	_check(select.is_lit(0) and select.character_at(0) == Roster.JEANNE, "Jeanne is lit")
	_check(not select.is_lit(1) and not select.is_lit(2), "the caster and the fast one are not")
	select._unhandled_input(_key(KEY_RIGHT))
	_check(select.cursor == 1 and select.name_shown() == CharacterSelect.UNKNOWN_NAME, "their cells have no name (%s)" % select.name_shown())
	PocStage.seat_characters = []
	select._unhandled_input(_key(KEY_ENTER))
	_check(select.shaking() and current_scene == select and PocStage.seat_characters.is_empty(), "and picking one only shakes the cell")
	select._unhandled_input(_button(1, JOY_BUTTON_A))
	_check(select.seats.size() == 1, "a second device does not sit down")
	_check(not select._help.text.contains("joins"), "and the line under the grid does not say a device joins (%s)" % select._help.text)
	select.free()
	# The three are lit in a co-op game, with its three seats.
	select = _select(false)
	_check(select.max_seats() == PocStage.MAX_PLAYERS and select.is_lit(0) and select.is_lit(1) and select.is_lit(2), "in co-op the three are lit, for three seats")
	_check(select._help.text.contains("joins"), "and the line under the grid says any button joins")
	select.free()
	select = _select(false, PocStage.Mode.BOSS_FIGHT)
	_check(select.max_seats() == 1, "(the boss fight still seats one)")
	select.free()


## Ben, 2027-01-01: "One can start it".
func _test_one_player_starts_a_coop_game_as_another() -> void:
	var select: CharacterSelect = _select(false)
	select._unhandled_input(_button(0, JOY_BUTTON_A))
	select._unhandled_input(_button(0, JOY_BUTTON_DPAD_RIGHT))
	select._unhandled_input(_button(0, JOY_BUTTON_A))
	_check(PocStage.seat_characters == ([Roster.CASTER] as Array[CharacterData]) and PocStage.seat_devices == PackedInt32Array([0]), "one player alone in co-op picks the caster and is seated as it")
	_check((await _scene_after()) == STAGE, "and the fight starts")


func _test_nobody_joins_a_solo_fight() -> void:
	var stage: PocStage = _stage(true, [7], {7: _scripted([]), 3: _scripted([0, A, 0, 0, A, 0])})
	for i in 8:
		stage.tick()
	_check(stage.players.size() == 1, "a second device that presses in a solo fight joins nobody (%d players)" % stage.players.size())
	_check(stage.device_of(2) == Devices.NONE and stage.lobby.waiting().size() == PocStage.MAX_PLAYERS - 1, "and holds no seat")
	stage._update_readout()
	_check(not stage._label.text.contains("joins"), "the line under the fight does not say a device can join (%s)" % stage._label.text)
	_check(not stage._pause_label.text.contains("joins") and stage._pause_label.text.contains("F12"), "nor does the pause menu, which keeps its keys")
	stage.free()
	# The same presses in a co-op game one player started alone.
	stage = _stage(false, [7], {7: _scripted([]), 3: _scripted([0, A, 0, 0, A, 0])})
	for i in 8:
		stage.tick()
	_check(stage.players.size() == 2 and stage.device_of(2) == 3, "in a co-op fight the same press joins (%d players)" % stage.players.size())
	stage._update_readout()
	_check(stage._label.text.contains("joins"), "and the line says so while a seat is free")
	_check(stage._pause_label.text.contains("joins"), "as the pause menu does")
	stage.free()


func _test_a_lost_pad_comes_back_in_a_solo_fight() -> void:
	# A second device at rest stays throughout: with none, the stage would read the machine's own.
	var stage: PocStage = _stage(true, [3], {3: _scripted([0, 0, R, R]), 12: _scripted([])})
	for i in 5:
		stage.tick()
	_check(stage.players.size() == 1 and stage.device_of(1) == 3, "(one player on a pad)")
	stage.device_sources.erase(3)
	for i in 5:
		stage.tick()
	_check(stage.device_of(1) == Devices.NONE and stage._lost == ([1] as Array[int]), "(whose pad is gone)")
	var was_x: float = stage.players[0].x
	stage.device_sources[9] = _scripted([0, R, R, R, R, R, R])
	for i in 6:
		stage.tick()
	_check(stage.players.size() == 1 and stage.device_of(1) == 9 and stage._lost.is_empty(), "in a solo fight the next pad that presses is the player's again (device %d)" % stage.device_of(1))
	_check(stage.players[0].x > was_x, "and moves their fighter")
	stage.free()


## A replay plays who it recorded, whatever the menu last asked for.
func _test_a_replay_seats_whoever_it_recorded() -> void:
	var replay := Replay.new()
	replay.mode = PocStage.Mode.MELEE
	replay.ticks = 6
	replay.inputs = {1: PackedInt32Array([0, 0, 0, 0, 0, 0]), 2: PackedInt32Array([0, A, 0, 0, 0, 0])}
	PocStage.replay = replay
	PocStage.solo = true
	PocStage.mode = PocStage.Mode.MELEE
	PocStage.story = false
	PocStage.seat_devices = PackedInt32Array()
	PocStage.seat_characters = []
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	for i in 5:
		stage.tick()
	_check(stage.players.size() == 2, "a replay in which a second player joined plays the join, after a solo game too (%d players)" % stage.players.size())
	stage.free()
	PocStage.replay = null
