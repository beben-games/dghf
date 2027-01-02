extends SceneTree
## Checks that a character is its own moves and numbers and that each player picks one
## (issue #237): Jeanne's file holds what every player had, the stage builds each fighter from
## its player's character, the select seats a cursor a device, and a replay keeps who was who.
## Run: godot --headless --path . -s tests/character_per_player_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const SELECT: String = "res://scenes/main/character_select/character_select.tscn"
const MENU: String = "res://scenes/main/main.tscn"
const A: int = Buttons.LIGHT
const JEANNE_MOVES: Array[StringName] = [
	&"super_fireball", &"fireball_heavy", &"fireball", &"missiles_heavy", &"missiles_light", &"blast_heavy", &"blast_light",
	&"light_3", &"light_2", &"light", &"heavy", &"air_light", &"air_heavy", &"dash_light", &"dash_heavy",
]

var _failures: int = 0


func _initialize() -> void:
	_tests()


func _tests() -> void:
	await process_frame
	PocStage.log_runs = false
	_test_jeanne_is_what_every_player_was()
	_test_the_roster()
	_test_the_stage_builds_each_fighter_from_its_character()
	_test_a_late_joiner_is_the_first_free_character()
	_test_each_character_wears_its_own_skin()
	_test_a_replay_keeps_who_was_who()
	_test_a_replay_seats_its_players()
	_test_two_pads_pick_and_start()
	_test_one_player_picks_with_the_device_they_play_on()
	await _test_back_leaves_a_seat_then_the_menu()
	_test_the_boss_fight_seats_one()
	PocStage.mode = PocStage.Mode.BOSS_FIGHT
	PocStage.story = false
	PocStage.skin_choice = ""
	PocStage.seat_devices = PackedInt32Array()
	PocStage.seat_characters = []
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _scripted(samples: Array) -> InputSource:
	return InputSource.Scripted.new(PackedInt32Array(samples))


## A character made for the test: one move, its own speed and colour, no skin.
func _character(id: StringName, walk: float, move: String, color: Color) -> CharacterData:
	var who := CharacterData.new()
	who.id = id
	who.display_name = String(id)
	who.playable = true
	who.moves = [load("res://data/moves/poc/%s.tres" % move) as Move]
	who.walk_speed = walk
	who.max_health = 70
	who.max_guard = 60
	who.lane_change_ticks = 4
	who.figure_color = color
	return who


func _stage(mode: PocStage.Mode, devices: Dictionary[int, InputSource] = {}) -> PocStage:
	PocStage.mode = mode
	PocStage.story = false
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	stage.device_sources = devices
	root.add_child(stage)
	return stage


func _test_jeanne_is_what_every_player_was() -> void:
	var jeanne: CharacterData = Roster.JEANNE
	var ids: Array[StringName] = []
	for move in jeanne.moves:
		ids.append(move.id)
	_check(ids == JEANNE_MOVES, "Jeanne's moves are the fifteen every player had, in the same order (%s)" % [ids])
	_check(jeanne.max_health == 100 and jeanne.max_mana == 100 and jeanne.max_guard == PocStage.GUARD_BAR and jeanne.taunts, "with her health, mana and guard bar, and a guard that taunts")
	var fresh := Fighter.new()
	var given := Fighter.new()
	jeanne.apply(given)
	_check(given.walk_speed == fresh.walk_speed and given.run_speed == fresh.run_speed and given.jump_speed == fresh.jump_speed and given.lane_change_ticks == fresh.lane_change_ticks, "her speeds are a fighter's own")
	_check(given.dodge_ticks == fresh.dodge_ticks and given.dodge_invincible_to == fresh.dodge_invincible_to and given.dodge_speed == fresh.dodge_speed and given.mana_regen_every == 0, "and her dash, with no mana that fills by itself")
	fresh.free()
	given.free()
	var stage := _stage(PocStage.Mode.MELEE)
	var one: Fighter = stage.players[0]
	_check(stage.character_of(1) == jeanne and one.moves == jeanne.moves and one.taunts and one.max_health == 100, "a stage nobody seated has Jeanne as player 1")
	_check(stage.views[0].skin != null, "in her skin")
	stage.free()


func _test_the_roster() -> void:
	_check(Roster.ALL[0] == Roster.JEANNE and Roster.by_id(&"jeanne") == Roster.JEANNE, "Jeanne is first in the roster")
	_check(Roster.by_id(&"nobody") == Roster.JEANNE, "an id nobody knows is Jeanne")
	_check(Roster.first_free([]) == Roster.JEANNE, "the first free character of an empty fight is the first of the roster")
	var all: Array[CharacterData] = []
	all.assign(Roster.ALL)
	_check(Roster.first_free(all) == Roster.JEANNE, "and Jeanne when every one is taken")


func _test_the_stage_builds_each_fighter_from_its_character() -> void:
	var slow := _character(&"slow", 5.5, "light", Color(0.6, 0.45, 0.85))
	var quick := _character(&"quick", 9.0, "heavy", Color(0.85, 0.5, 0.3))
	PocStage.seat_devices = PackedInt32Array([7, 8, 9])
	PocStage.seat_characters = [slow, quick, quick]
	var stage := _stage(PocStage.Mode.MELEE, {7: _scripted([]), 8: _scripted([]), 9: _scripted([])})
	_check(stage.players.size() == 3, "everyone seated on the select is in from the first tick (%d)" % stage.players.size())
	if stage.players.size() < 3:
		stage.free()
		return
	_check(PocStage.seat_characters.is_empty() and PocStage.seat_devices.is_empty(), "the seats are used once")
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	_check(one.walk_speed == 5.5 and two.walk_speed == 9.0, "each with its character's speed (%.1f, %.1f)" % [one.walk_speed, two.walk_speed])
	_check(one.moves == slow.moves and two.moves == quick.moves and one.moves != two.moves, "its moves")
	_check(one.max_health == 70 and one.health == 70 and one.max_guard == 60 and one.guard == 60 and one.lane_change_ticks == 4, "its health, guard bar and lane change")
	_check(not one.taunts and not two.taunts, "and no taunt, which is Jeanne's")
	_check(stage.character_of(1) == slow and stage.character_of(2) == quick and stage.character_of(3) == quick, "the stage knows who each player is")
	_check(stage.device_of(1) == 7 and stage.device_of(2) == 8 and stage.device_of(3) == 9, "and each holds the device they sat with")
	_check(stage.views[0].skin == null and stage.views[1].skin == null, "a character with no skin is the plain figure")
	_check(stage.views[0].body_color == slow.figure_color, "in its own colour (%s)" % stage.views[0].body_color)
	_check(stage.views[1].body_color == quick.figure_color and stage.views[2].body_color != quick.figure_color, "a second player as the same character leans to their own colour")
	_check(stage.views[1].tag_color == PocStage.PLAYER_COLORS[1], "and the tag keeps the player's colour")
	_check(absf(one.x - two.x) == PocStage.START_GAP and absf(two.x - stage.players[2].x) == PocStage.START_GAP, "they start spread around the middle")
	_check(one.mana == 0, "a bar that hits fill starts the level empty")
	# A character with no priced spell is shown no spell prompt, however full its bar.
	one.mana = one.max_mana
	stage.tick()
	_check(not stage.mana_prompts[0].visible, "no spell prompt for a character that has no spell to show")
	stage.free()
	var full := _character(&"full", 6.0, "light", Color(0.6, 0.45, 0.85))
	full.starts_full = true
	PocStage.seat_devices = PackedInt32Array([7])
	PocStage.seat_characters = [full]
	stage = _stage(PocStage.Mode.MELEE, {7: _scripted([])})
	_check(stage.players[0].mana == stage.players[0].max_mana, "a character whose bar fills by itself starts full")
	stage.debug_key(KEY_R)
	_check(stage.players[0].mana == stage.players[0].max_mana and stage.character_of(1) == full, "and again after a restart, as the same character")
	stage.free()


func _test_a_late_joiner_is_the_first_free_character() -> void:
	var other := _character(&"other", 6.0, "light", Color(0.6, 0.45, 0.85))
	PocStage.seat_devices = PackedInt32Array([7])
	PocStage.seat_characters = [other]
	var stage := _stage(PocStage.Mode.SANDBOX, {7: _scripted([]), 3: _scripted([0, A, 0])})
	for i in 3:
		stage.tick()
	_check(stage.players.size() == 2 and stage.character_of(2) == Roster.JEANNE, "a device that joins mid-fight is the first character nobody plays: Jeanne")
	_check(stage.players[1].taunts and stage.views[1].skin != null, "with her taunt and her skin")
	stage.free()


## Issue #255: the stage had one skin, the player's, for every character that names a folder.
func _test_each_character_wears_its_own_skin() -> void:
	var trio: Array[CharacterData] = [Roster.CASTER, Roster.JEANNE, Roster.STRIKER]
	PocStage.seat_devices = PackedInt32Array([7, 8, 9])
	PocStage.seat_characters = trio
	PocStage.skin_choice = ""
	var stage := _stage(PocStage.Mode.MELEE, {7: _scripted([]), 8: _scripted([]), 9: _scripted([])})
	var worn: Array[FighterSkin] = [stage.views[0].skin, stage.views[1].skin, stage.views[2].skin]
	_check(worn[0] != null and worn[0] == FighterSkin.shared(Roster.CASTER.skin), "the caster as player 1 wears the caster's skin")
	_check(worn[1] != null and worn[1] == FighterSkin.shared(PocStage.DEFAULT_SKIN), "Jeanne beside them wears hers, not the first player's")
	_check(worn[2] != null and worn[2] == FighterSkin.shared(Roster.STRIKER.skin), "and the fast one wears the fast one's")
	_check(worn[0] != worn[1] and worn[1] != worn[2] and worn[0] != worn[2], "three skins for three characters")
	stage.free()
	# A skin the game is given stands in for Jeanne's alone.
	var other: String = "res://assets/sprites/footsoldier/axe"
	PocStage.seat_devices = PackedInt32Array([7, 8, 9])
	PocStage.seat_characters = trio
	PocStage.skin_choice = other
	stage = _stage(PocStage.Mode.MELEE, {7: _scripted([]), 8: _scripted([]), 9: _scripted([])})
	_check(stage.views[1].skin != null and stage.views[1].skin != FighterSkin.shared(PocStage.DEFAULT_SKIN), "a skin picked on the debug screen replaces Jeanne's")
	_check(stage.views[0].skin == FighterSkin.shared(Roster.CASTER.skin) and stage.views[2].skin == FighterSkin.shared(Roster.STRIKER.skin), "and leaves the other two in their own")
	stage.free()
	# The plain figure is for everyone.
	PocStage.seat_devices = PackedInt32Array([7, 8, 9])
	PocStage.seat_characters = trio
	PocStage.skin_choice = PocStage.NO_SKIN
	stage = _stage(PocStage.Mode.MELEE, {7: _scripted([]), 8: _scripted([]), 9: _scripted([])})
	_check(stage.views[0].skin == null and stage.views[1].skin == null and stage.views[2].skin == null, "the plain figure, picked, is drawn for all three")
	stage.free()
	PocStage.skin_choice = ""


func _test_a_replay_keeps_who_was_who() -> void:
	var replay := Replay.new()
	replay.mode = PocStage.Mode.MELEE
	replay.ticks = 4
	replay.seated = 2
	replay.characters = {2: "caster"}
	replay.inputs = {1: PackedInt32Array([0, 0, 0, 0]), 2: PackedInt32Array([0, A, 0, 0])}
	var why: Array = []
	var back: Replay = Replay.from_text(replay.to_text(), why)
	_check(back != null and back.seated == 2 and back.characters == replay.characters, "a replay keeps who was seated and as whom (%s)" % [why])
	var plain := Replay.new()
	plain.mode = PocStage.Mode.MELEE
	plain.inputs = {1: PackedInt32Array([0])}
	_check(not plain.to_text().contains("characters") and not plain.to_text().contains("seated"), "one Jeanne alone is written as before")
	back = Replay.from_text(plain.to_text(), why)
	_check(back != null and back.seated == 1 and back.characters.is_empty(), "and a file that names nobody is read as one Jeanne")


func _test_a_replay_seats_its_players() -> void:
	# Recorded: two seated players as made-up characters. What is kept is their ids.
	var slow := _character(&"slow", 5.5, "light", Color(0.6, 0.45, 0.85))
	PocStage.seat_devices = PackedInt32Array([7, 8])
	PocStage.seat_characters = [Roster.JEANNE, slow]
	var stage := _stage(PocStage.Mode.SANDBOX, {7: _scripted([0, 0, A]), 8: _scripted([0, 0, 0, A])})
	for i in 30:
		stage.tick()
	var recorded: Replay = stage.recorded()
	stage.free()
	_check(recorded.seated == 2 and recorded.characters == {2: "slow"} and recorded.inputs.has(2), "a session records its seats, and who is not Jeanne (%s)" % [recorded.characters])
	PocStage.replay = Replay.from_text(recorded.to_text())
	stage = _stage(PocStage.Mode.SANDBOX)
	_check(stage.players.size() == 2, "played back, both are in from the first tick (%d)" % stage.players.size())
	# "slow" is in no roster: played back it is Jeanne, as an id from another build would be.
	_check(stage.character_of(2) == Roster.JEANNE, "and an id the roster does not know is Jeanne")
	stage.free()
	PocStage.replay = null


func _button(device: int, button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = true
	return event


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event


## The select, with its first seat taken by `first`: a first press, which only sits.
func _select(first: int) -> CharacterSelect:
	var select: CharacterSelect = (load(SELECT) as PackedScene).instantiate()
	root.add_child(select)
	current_scene = select
	_check(select.seats.is_empty() and select._name.text == CharacterSelect.JOIN, "nobody is seated until they press, and the screen says how")
	if first == Devices.KEYBOARD:
		select._unhandled_input(_key(KEY_K))
	else:
		select._unhandled_input(_button(first, JOY_BUTTON_Y))
	return select


func _test_two_pads_pick_and_start() -> void:
	PocStage.mode = PocStage.Mode.MELEE
	var select := _select(4)
	_check(select.seats.size() == 1 and select.seats[0].device == 4 and not select.seats[0].confirmed, "the first device that presses holds the first seat")
	select._unhandled_input(_button(6, JOY_BUTTON_X))
	_check(select.seats.size() == 2 and select.seats[1].device == 6 and select.seats[1].cursor == 0 and not select.seats[1].confirmed, "any button on another pad takes the next seat, and does nothing else")
	# Down, to the second row: black until the roster has more than three (issue #238 lit the second cell).
	select._unhandled_input(_button(6, JOY_BUTTON_DPAD_DOWN))
	_check(select.seats[1].cursor == 3 and select.seats[0].cursor == 0, "each device moves its own cursor only")
	select._unhandled_input(_button(6, JOY_BUTTON_A))
	_check(select.shaking() and not select.seats[1].confirmed, "a cell nobody can pick shakes, and is no pick")
	select._unhandled_input(_button(4, JOY_BUTTON_A))
	_check(select.seats[0].confirmed and PocStage.seat_devices.is_empty(), "one pick does not start the fight while another player has none")
	select._unhandled_input(_button(4, JOY_BUTTON_DPAD_RIGHT))
	_check(select.seats[0].cursor == 0, "a player who has picked no longer moves")
	select._unhandled_input(_key(KEY_K))
	_check(select.seats.size() == 3 and select.seats[2].device == Devices.KEYBOARD, "the keyboard takes a seat like any device")
	select._unhandled_input(_key(KEY_K))
	_check(select.seats.size() == 3, "and a fourth press adds nobody")
	select._unhandled_input(_button(9, JOY_BUTTON_A))
	_check(select.seats.size() == 3 and select.seat_of(9) == -1, "with three seated, a further device finds no seat")
	select._unhandled_input(_key(KEY_ENTER))
	select._unhandled_input(_button(6, JOY_BUTTON_DPAD_UP))
	select._unhandled_input(_button(6, JOY_BUTTON_A))
	_check(PocStage.seat_devices == PackedInt32Array([4, 6, Devices.KEYBOARD]), "when everyone has picked, the fight is asked for with each player's device (%s)" % [PocStage.seat_devices])
	_check(PocStage.seat_characters == ([Roster.JEANNE, Roster.JEANNE, Roster.JEANNE] as Array[CharacterData]) and PocStage.story, "and each player's fighter: two may pick the same")
	PocStage.seat_devices = PackedInt32Array()
	PocStage.seat_characters = []
	current_scene = null
	select.free()


func _test_back_leaves_a_seat_then_the_menu() -> void:
	PocStage.mode = PocStage.Mode.MELEE
	var select := _select(Devices.KEYBOARD)
	select._unhandled_input(_button(2, JOY_BUTTON_A))
	select._unhandled_input(_button(2, JOY_BUTTON_A))
	_check(select.seats.size() == 2 and select.seats[1].confirmed, "a second player sits and picks")
	select._unhandled_input(_button(2, JOY_BUTTON_B))
	_check(select.seats.size() == 2 and not select.seats[1].confirmed, "back takes the pick back")
	select._unhandled_input(_button(2, JOY_BUTTON_B))
	_check(select.seats.size() == 1 and select.seat_of(2) == -1, "back again leaves the seat")
	select._unhandled_input(_button(2, JOY_BUTTON_B))
	_check(select.seats.size() == 1, "back from someone who is not seated does nothing")
	select._unhandled_input(_key(KEY_ESCAPE))
	await process_frame
	await process_frame
	var after: String = current_scene.scene_file_path if current_scene != null else ""
	_check(after == MENU, "when the last player leaves, the menu returns (%s)" % after)
	if current_scene != null:
		current_scene.free()


func _test_the_boss_fight_seats_one() -> void:
	PocStage.mode = PocStage.Mode.BOSS_FIGHT
	var select := _select(Devices.KEYBOARD)
	select._unhandled_input(_button(2, JOY_BUTTON_A))
	_check(select.seats.size() == 1, "the boss fight stays one player: a second device finds no seat")
	current_scene = null
	select.free()
	PocStage.seat_devices = PackedInt32Array([7, 8])
	PocStage.seat_characters = [Roster.JEANNE, Roster.JEANNE]
	var stage := _stage(PocStage.Mode.BOSS_FIGHT, {7: _scripted([0, 0, A]), 8: _scripted([]), Devices.KEYBOARD: _scripted([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, A])})
	_check(stage.players.size() == 1, "and a boss fight given two seats has one player")
	# Its one player holds the keyboard with the pad they sat with, as a lone player did before.
	var from_pad: bool = false
	var from_keys: bool = false
	for tick in 50:
		stage.tick()
		var swinging: bool = stage.players[0].move != null and stage.players[0].is_attacking()
		from_pad = from_pad or (tick < 30 and swinging)
		from_keys = from_keys or (tick >= 40 and swinging)
	_check(from_pad and from_keys and stage.shows_of(1) == MotionPrompt.Shows.BOTH, "who holds the pad they sat with and the keyboard too")
	stage.free()


## Someone who chose on the menu with the keyboard and plays on a pad is one player: the pad
## sits first on the select. A first press of A only sits, so it starts no fight before the
## others have sat; the next one picks.
func _test_one_player_picks_with_the_device_they_play_on() -> void:
	PocStage.mode = PocStage.Mode.MELEE
	var select: CharacterSelect = (load(SELECT) as PackedScene).instantiate()
	root.add_child(select)
	current_scene = select
	select._unhandled_input(_button(5, JOY_BUTTON_A))
	_check(select.seats.size() == 1 and not select.seats[0].confirmed and PocStage.seat_devices.is_empty(), "a first press of A sits its pad and picks nothing")
	select._unhandled_input(_button(5, JOY_BUTTON_A))
	_check(PocStage.seat_devices == PackedInt32Array([5]) and PocStage.seat_characters == ([Roster.JEANNE] as Array[CharacterData]), "the next picks Jeanne and starts, with that pad as player 1 (%s)" % [PocStage.seat_devices])
	PocStage.seat_devices = PackedInt32Array()
	PocStage.seat_characters = []
	current_scene = null
	select.free()
