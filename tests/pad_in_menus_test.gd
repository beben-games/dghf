extends SceneTree
## Checks that a pad alone drives the screens around a fight (issue #181): the main menu, the
## character select, the pause menu and the end screens. A pad's press is read as the key that
## does the same thing (`MenuInput`), from any pad.
## Run: godot --headless --path . -s tests/pad_in_menus_test.gd
## Exits with 1 if any check fails.

const MENU: String = "res://scenes/main/main.tscn"
const SELECT: String = "res://scenes/main/character_select/character_select.tscn"
const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"

var _failures: int = 0


func _initialize() -> void:
	_tests()


func _tests() -> void:
	await process_frame
	PocStage.log_runs = false
	PocStage.story = false
	PocStage.mode = PocStage.Mode.SANDBOX
	_test_a_key_is_itself()
	_test_a_pad_button_is_a_key()
	_test_the_stick_presses_once()
	_test_the_stick_of_each_pad_is_its_own()
	_test_a_stick_held_from_the_screen_before_does_not_press()
	_test_the_menu_takes_a_pad()
	await _test_the_menu_starts_from_a_pad()
	_test_the_select_takes_a_pad()
	await _test_the_select_goes_back_from_a_pad()
	await _test_start_pauses_the_fight()
	await _test_back_leaves_only_from_the_pause_menu()
	await _test_start_goes_again_on_an_end_screen()
	await _test_start_closes_a_pause_menu_opened_on_an_end_screen()
	_test_the_screens_name_the_pad_buttons()
	PocStage.log_runs = false
	PocStage.skin_choice = ""
	PocStage.story = false
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _button(index: JoyButton, device: int = 0, pressed: bool = true) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = index
	event.pressed = pressed
	return event


func _stick(axis: JoyAxis, value: float, device: int = 0) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	return event


func _key(code: Key, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	event.echo = echo
	return event


## Lets a change of scene happen, says which scene is there now, and closes it.
func _scene_after() -> String:
	await process_frame
	await process_frame
	var path: String = current_scene.scene_file_path if current_scene != null else ""
	if current_scene != null:
		current_scene.free()
	return path


func _stage() -> PocStage:
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	return stage


func _test_a_key_is_itself() -> void:
	var input := MenuInput.new()
	_check(input.key(_key(KEY_DOWN)) == KEY_DOWN, "a key pressed is that key")
	_check(input.key(_key(KEY_DOWN, false)) == KEY_NONE, "a key let go is nothing")
	_check(input.key(_key(KEY_DOWN, true, true)) == KEY_NONE, "a key held, repeating, is nothing")
	_check(input.key(InputEventMouseMotion.new()) == KEY_NONE, "and neither is the mouse")


func _test_a_pad_button_is_a_key() -> void:
	var input := MenuInput.new()
	_check(input.key(_button(JOY_BUTTON_DPAD_UP)) == KEY_UP, "the d-pad's up is the up arrow")
	_check(input.key(_button(JOY_BUTTON_DPAD_DOWN)) == KEY_DOWN, "its down the down arrow")
	_check(input.key(_button(JOY_BUTTON_DPAD_LEFT)) == KEY_LEFT, "its left the left arrow")
	_check(input.key(_button(JOY_BUTTON_DPAD_RIGHT)) == KEY_RIGHT, "its right the right arrow")
	_check(input.key(_button(JOY_BUTTON_A)) == KEY_ENTER, "A is Enter")
	_check(input.key(_button(JOY_BUTTON_START)) == KEY_ENTER, "and so is Start")
	_check(input.key(_button(JOY_BUTTON_B)) == KEY_ESCAPE, "B is Esc")
	_check(input.key(_button(JOY_BUTTON_A, 0, false)) == KEY_NONE, "a button let go is nothing")
	_check(input.key(_button(JOY_BUTTON_A, 2)) == KEY_ENTER, "any pad's A is Enter, the third's too")
	_check(input.key(_button(JOY_BUTTON_RIGHT_STICK)) == KEY_NONE, "a button no menu uses is nothing")


func _test_the_stick_presses_once() -> void:
	var input := MenuInput.new()
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 0.2)) == KEY_NONE, "a stick that barely leans presses nothing")
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 0.9)) == KEY_DOWN, "pushed down, it is the down arrow")
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 1.0)) == KEY_NONE, "held there, it does not press again")
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 0.5)) == KEY_NONE, "nor while it wobbles on the way back")
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 0.9)) == KEY_NONE, "nor pushed again before it came to rest")
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 0.0)) == KEY_NONE, "at rest it presses nothing")
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 0.9)) == KEY_DOWN, "and pushed again from rest it presses again")
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, -0.9)) == KEY_UP, "thrown straight to the other side, it is the up arrow")
	_check(input.key(_stick(JOY_AXIS_LEFT_X, -0.9)) == KEY_LEFT, "pushed left, the left arrow")
	_check(input.key(_stick(JOY_AXIS_LEFT_X, 0.0)) == KEY_NONE, "back at rest")
	_check(input.key(_stick(JOY_AXIS_LEFT_X, 0.9)) == KEY_RIGHT, "pushed right, the right arrow")
	_check(input.key(_stick(JOY_AXIS_RIGHT_Y, 0.9)) == KEY_NONE, "the right stick is not read")
	_check(input.key(_stick(JOY_AXIS_TRIGGER_LEFT, 1.0)) == KEY_NONE, "nor a trigger")


## A screen opened with the stick still pushed (down on the menu, then A) must not take the
## stick's way back to rest for a push: the new screen's reader starts from where the stick is.
func _test_a_stick_held_from_the_screen_before_does_not_press() -> void:
	Input.parse_input_event(_stick(JOY_AXIS_LEFT_Y, 0.9))
	Input.flush_buffered_events()
	var input := MenuInput.new()
	input.read_sticks([0])
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 0.8)) == KEY_NONE, "a stick already pushed when the screen opens presses nothing as it eases")
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 0.4)) == KEY_NONE, "nor on its way back")
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 0.0)) == KEY_NONE, "nor at rest")
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 0.9)) == KEY_DOWN, "and pushed again from rest it presses")
	_check(input.key(_stick(JOY_AXIS_LEFT_X, 0.9)) == KEY_RIGHT, "the axis that was at rest presses as ever")
	Input.parse_input_event(_stick(JOY_AXIS_LEFT_Y, 0.0))
	Input.flush_buffered_events()
	var rested := MenuInput.new()
	rested.read_sticks([0])
	_check(rested.key(_stick(JOY_AXIS_LEFT_Y, 0.9)) == KEY_DOWN, "a reader made with the stick at rest takes its first push")


func _test_the_stick_of_each_pad_is_its_own() -> void:
	var input := MenuInput.new()
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 0.9, 0)) == KEY_DOWN, "the first pad's stick pushed down presses")
	_check(input.key(_stick(JOY_AXIS_LEFT_Y, 0.9, 1)) == KEY_DOWN, "and the second pad's presses too, while the first is held")


func _test_the_menu_takes_a_pad() -> void:
	var menu: Node = (load(MENU) as PackedScene).instantiate()
	root.add_child(menu)
	# Solo first (issue #261): its list has the three lines.
	menu._unhandled_input(_button(JOY_BUTTON_A))
	_check(menu._choice == 0 and menu._labels[2].visible, "A on Solo opens its list of three, on the first")
	menu._unhandled_input(_button(JOY_BUTTON_DPAD_DOWN))
	_check(menu._choice == 1, "the d-pad's down moves the menu to its second choice (%d)" % menu._choice)
	menu._unhandled_input(_stick(JOY_AXIS_LEFT_Y, 1.0))
	_check(menu._choice == 2, "the stick pushed down to its third (%d)" % menu._choice)
	menu._unhandled_input(_stick(JOY_AXIS_LEFT_Y, 1.0))
	_check(menu._choice == 2, "and held there it stays on it (%d)" % menu._choice)
	menu._unhandled_input(_button(JOY_BUTTON_DPAD_UP, 1))
	_check(menu._choice == 1, "a second pad's up moves it back (%d)" % menu._choice)
	menu._unhandled_input(_button(JOY_BUTTON_B))
	_check(menu._labels[0].text == "> Solo <" and not menu._labels[2].visible, "B goes back to Solo and Co-op (%s)" % menu._labels[0].text)
	menu.free()


func _test_the_menu_starts_from_a_pad() -> void:
	var menu: Node = (load(MENU) as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	menu._unhandled_input(_button(JOY_BUTTON_A))
	_check(current_scene == menu, "A on Solo opens its list, and starts nothing")
	menu._unhandled_input(_button(JOY_BUTTON_A))
	var after: String = await _scene_after()
	_check(after == SELECT, "A on the level opens the character select (%s)" % after)
	PocStage.log_runs = false
	PocStage.solo = false


func _test_the_select_takes_a_pad() -> void:
	var select: CharacterSelect = (load(SELECT) as PackedScene).instantiate()
	root.add_child(select)
	_check(select.cursor == 0, "the cursor starts on the first cell")
	# A pad's first press takes its seat and does nothing else (issue #237).
	select._unhandled_input(_button(JOY_BUTTON_DPAD_RIGHT))
	_check(select.seats.size() == 1 and select.cursor == 0, "a pad's first press sits it down, and moves nothing")
	select._unhandled_input(_button(JOY_BUTTON_DPAD_RIGHT))
	_check(select.cursor == 1, "the d-pad's right moves the cursor one cell right (%d)" % select.cursor)
	select._unhandled_input(_stick(JOY_AXIS_LEFT_Y, 1.0))
	_check(select.cursor == 4, "the stick pushed down one cell down (%d)" % select.cursor)
	select._unhandled_input(_button(JOY_BUTTON_DPAD_LEFT))
	select._unhandled_input(_button(JOY_BUTTON_DPAD_UP))
	_check(select.cursor == 0, "left and up bring it back (%d)" % select.cursor)
	select._unhandled_input(_button(JOY_BUTTON_DPAD_DOWN))
	select._unhandled_input(_button(JOY_BUTTON_A))
	_check(select.shaking(), "A on a cell nobody can pick only shakes it")
	select.free()


func _test_the_select_goes_back_from_a_pad() -> void:
	var select: CharacterSelect = (load(SELECT) as PackedScene).instantiate()
	root.add_child(select)
	current_scene = select
	select._unhandled_input(_button(JOY_BUTTON_B))
	var after: String = await _scene_after()
	_check(after == MENU, "B on the character select goes back to the menu (%s)" % after)


func _test_start_pauses_the_fight() -> void:
	var stage: PocStage = _stage()
	await process_frame
	stage._unhandled_input(_button(JOY_BUTTON_START))
	_check(stage._paused, "Start in a fight opens the pause menu")
	stage._unhandled_input(_button(JOY_BUTTON_START, 0, false))
	_check(stage._paused, "letting it go leaves it open")
	stage._unhandled_input(_button(JOY_BUTTON_START, 1))
	_check(not stage._paused, "and Start again, on any pad, closes it")
	stage.free()


func _test_back_leaves_only_from_the_pause_menu() -> void:
	var stage: PocStage = _stage()
	current_scene = stage
	await process_frame
	stage._unhandled_input(_button(JOY_BUTTON_BACK))
	await process_frame
	await process_frame
	_check(current_scene == stage, "Back in a fight does not leave it")
	stage._unhandled_input(_button(JOY_BUTTON_START))
	stage._unhandled_input(_button(JOY_BUTTON_BACK))
	var after: String = await _scene_after()
	_check(after == MENU, "Back under the pause menu goes to the main menu (%s)" % after)


func _test_start_goes_again_on_an_end_screen() -> void:
	var stage: PocStage = _stage()
	await process_frame
	for player in stage.players:
		player.health = 0
		player.state = Fighter.State.DEAD
	_check(stage.fight_over(), "with everyone down the fight is over")
	stage._unhandled_input(_button(JOY_BUTTON_START))
	_check(not stage.fight_over(), "Start on the end screen starts over")
	_check(not stage._paused, "and does not open the pause menu")
	stage.free()


## The pause menu says "(Start): back to the fight", on an end screen too (Tab opens it there).
func _test_start_closes_a_pause_menu_opened_on_an_end_screen() -> void:
	var stage: PocStage = _stage()
	await process_frame
	for player in stage.players:
		player.health = 0
		player.state = Fighter.State.DEAD
	stage.debug_key(KEY_TAB)
	_check(stage._paused and stage.fight_over(), "Tab opens the pause menu on an end screen")
	stage._unhandled_input(_button(JOY_BUTTON_START))
	_check(not stage._paused, "Start closes it")
	_check(stage.fight_over(), "and does not start over under it")
	stage.free()


func _test_the_screens_name_the_pad_buttons() -> void:
	_check("Start" in PocStage.PAUSE_HELP and "Back" in PocStage.PAUSE_HELP, "the pause menu names Start and Back")
	_check("Start" in PocStage.HELP, "the line under a fight names Start for the pause menu")
