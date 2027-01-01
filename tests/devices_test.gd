extends SceneTree
## Checks how devices become players (issue #236): a source reads one device, a seat gives
## nothing until a device sits, and on the stage the first free device to press, the keyboard
## included, is the next free player whatever its number, as pads arrive over Parsec.
## Run: godot --headless --path . -s tests/devices_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const A: int = Buttons.LIGHT
const R: int = Buttons.RIGHT
const KB: int = Devices.KEYBOARD

var _failures: int = 0
var _made: Array[Node] = []


func _initialize() -> void:
	_test_a_source_reads_one_device()
	_test_merged_reads_all()
	_test_a_seat_waits_for_a_device()
	_test_the_lobby_seats_the_lowest_free_player()
	_stage_tests()


func _stage_tests() -> void:
	await process_frame
	_test_devices_join_in_the_order_they_press()
	_test_a_device_held_from_the_start_waits_for_a_fresh_press()
	_test_two_devices_on_one_tick()
	_test_a_device_that_goes_quiet()
	_test_a_device_that_is_gone()
	_test_nobody_joins_a_fight_that_is_over()
	_test_the_select_seats_player_one()
	_test_without_the_select_player_one_has_the_pair()
	_test_a_replay_reads_no_device()
	_test_a_player_is_shown_their_own_device()
	for node in _made:
		node.free()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _repeat(mask: int, ticks: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(ticks)
	out.fill(mask)
	return out


func _scripted(samples: Array) -> InputSource:
	return InputSource.Scripted.new(PackedInt32Array(samples))


func _stage(mode: PocStage.Mode, devices: Dictionary[int, InputSource]) -> PocStage:
	PocStage.mode = mode
	PocStage.story = false
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	stage.device_sources = devices
	_made.append(stage)
	return stage


func _kinds(action: String) -> Dictionary:
	var seen: Dictionary = {"keys": 0, "pad": 0, "devices": {}}
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			seen["keys"] += 1
		else:
			seen["pad"] += 1
			seen["devices"][event.device] = true
	return seen


func _test_a_source_reads_one_device() -> void:
	InputSource.Device.new(KB)
	InputSource.Device.new(3)
	var keyboard: Dictionary = _kinds("kb_light")
	_check(keyboard["keys"] >= 1 and keyboard["pad"] == 0, "the keyboard's light is a key and no pad's button (%s)" % [keyboard])
	var pad: Dictionary = _kinds("pad3_light")
	_check(pad["keys"] == 0 and pad["pad"] == 1 and pad["devices"].keys() == [3], "pad 3's light is that pad's button and no key (%s)" % [pad])
	var trigger: Dictionary = _kinds("pad3_special")
	_check(trigger["pad"] == 1 and trigger["devices"].keys() == [3], "and its Special is its own trigger (%s)" % [trigger])
	_check(Devices.label(KB) == "keyboard" and Devices.label(3) == "pad", "the log's names for them")
	var source := InputSource.Device.new(3)
	Input.action_press("pad3_light")
	_check(source.sample(1) == A and source.sample(2) == A, "the source gives its device's buttons whoever asks")
	_check(InputSource.Device.new(KB).sample(1) == 0, "and the keyboard's source nothing of the pad's")
	Input.action_release("pad3_light")


func _test_merged_reads_all() -> void:
	var both := InputSource.Merged.new([_scripted([A, 0, 0]), _scripted([0, R, 0])] as Array[InputSource])
	_check(both.sample(1) == A and both.sample(1) == R and both.sample(1) == 0, "several sources together give the buttons of each")


func _test_a_seat_waits_for_a_device() -> void:
	var seat := InputSource.Seat.new()
	_check(seat.sample(2) == 0 and not seat.taken() and seat.device == Devices.NONE, "an empty seat gives nothing")
	seat.sit(5, _scripted([R, A]), A)
	_check(seat.taken() and seat.device == 5, "a device sits")
	_check(seat.sample(2) == A, "its first sample is what it was seen with, not a second read")
	_check(seat.sample(2) == R and seat.sample(2) == A, "then what the device gives")


func _test_the_lobby_seats_the_lowest_free_player() -> void:
	var lobby := Lobby.new()
	var seats: Array[InputSource.Seat] = []
	for player in [2, 3]:
		var seat := InputSource.Seat.new()
		seats.append(seat)
		lobby.add(player, seat, seat)
	_check(lobby.tick().is_empty(), "nobody joins from empty seats")
	_check(lobby.seat(7, _scripted([]), A) == 2, "the first device sits as player 2")
	_check(lobby.seat(KB, _scripted([]), A) == 3, "the next as player 3")
	_check(lobby.seat(1, _scripted([]), A) == 0, "a third finds no seat")
	var joined: Array[PlayerInput] = lobby.tick()
	_check(joined.size() == 2 and joined[0].player == 2 and joined[1].player == 3, "both join on the tick, lowest first")
	_check(not joined[0].pressed(A), "with the joining press swallowed")
	var closed := Lobby.new()
	closed.add(2, _scripted([A, A]))
	_check(closed.tick(false).is_empty() and closed.waiting() == [2], "a closed lobby reads its inputs and lets nobody in")
	_check(closed.tick().size() == 1, "and opens again")


func _test_devices_join_in_the_order_they_press() -> void:
	# Pad 5 presses light on its tenth tick, pad 8 on its twentieth: over Parsec a guest's
	# pad can carry any number.
	var stage := _stage(PocStage.Mode.SANDBOX, {
		5: _scripted(_repeat(0, 9) + [A, A, 0] + _repeat(R, 30)),
		8: _scripted(_repeat(0, 19) + [A, 0]),
	})
	_check(stage.players.size() == 1 and stage.device_of(1) == Devices.NONE, "without the select player 1 holds the pair")
	for i in 9:
		stage.tick()
	_check(stage.players.size() == 1, "nobody joins before a press")
	stage.tick()
	_check(stage.players.size() == 2 and stage.device_of(2) == 5, "pad 5's press is player 2 (%d players, device %d)" % [stage.players.size(), stage.device_of(2)])
	var two: Fighter = stage.players[1]
	for i in 4:
		stage.tick()
	_check(two.state != Fighter.State.ATTACK, "the joining press swings nothing (%s)" % Fighter.STATE_NAMES[two.state])
	var x_then: float = two.x
	for i in 6:
		stage.tick()
	_check(stage.players.size() == 3 and stage.device_of(3) == 8, "pad 8's press is player 3 (%d players, device %d)" % [stage.players.size(), stage.device_of(3)])
	for i in 10:
		stage.tick()
	_check(two.x > x_then, "and pad 5 goes on driving player 2 (%.0f from %.0f)" % [two.x, x_then])
	_check(stage.players[2].input.player == 3 and stage.players[1].input.player == 2, "each with its player's number")


func _test_a_device_held_from_the_start_waits_for_a_fresh_press() -> void:
	# A stick off centre or a trigger resting when the fight starts must not join by itself.
	var stage := _stage(PocStage.Mode.SANDBOX, {4: _scripted(_repeat(R, 30) + [0, 0, A, 0])})
	for i in 30:
		stage.tick()
	_check(stage.players.size() == 1, "a pad leaning since before it was seen joins nobody (%d players)" % stage.players.size())
	for i in 3:
		stage.tick()
	_check(stage.players.size() == 2 and stage.device_of(2) == 4, "once it has come to rest, its next press joins")


func _test_two_devices_on_one_tick() -> void:
	var stage := _stage(PocStage.Mode.SANDBOX, {6: _scripted([0, A, 0]), 2: _scripted([0, A, 0])})
	stage.tick()
	stage.tick()
	_check(stage.players.size() == 3, "two devices pressing on one tick both join (%d players)" % stage.players.size())
	_check(stage.device_of(2) == 2 and stage.device_of(3) == 6, "each on its own seat, the lower device first (%d, %d)" % [stage.device_of(2), stage.device_of(3)])


func _test_a_device_that_goes_quiet() -> void:
	# Parsec drops a guest: the pad gives nothing more. The fighter stands, the fight goes on.
	var stage := _stage(PocStage.Mode.SANDBOX, {3: _scripted([0, A, 0, R, R, R])})
	for i in 200:
		stage.tick()
	_check(stage.players.size() == 2 and stage.players[1].state == Fighter.State.IDLE, "its fighter stands where it was left")
	# The same pad back under another number is a new device: it joins the seat that is free.
	stage.device_sources[9] = _scripted([0, A, 0])
	for i in 3:
		stage.tick()
	_check(stage.players.size() == 3 and stage.device_of(3) == 9, "a pad that comes back under another number takes the free seat")
	stage.device_sources[11] = _scripted([0, A, 0])
	for i in 3:
		stage.tick()
	_check(stage.players.size() == 3, "and with every seat taken, a further device joins nobody")


## A pad that is unplugged, or a guest Parsec drops and brings back: the pad is gone from the
## machine, and returns under whatever number is free. Its player is taken over by the next
## device that presses, before anyone new joins.
func _test_a_device_that_is_gone() -> void:
	PocStage.mode = PocStage.Mode.SANDBOX
	PocStage.story = false
	PocStage.seat_devices = PackedInt32Array([2, 3])
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	stage.device_sources = {2: _scripted([]), 3: _scripted([0, 0, R, R])}
	root.add_child(stage)
	_made.append(stage)
	for i in 5:
		stage.tick()
	_check(stage.players.size() == 2 and stage.device_of(2) == 3 and stage._lost.is_empty(), "(two seated players, each with their pad)")
	stage.device_sources.erase(3)
	for i in 5:
		stage.tick()
	_check(stage.players.size() == 2 and stage.device_of(2) == Devices.NONE and stage._lost == ([2] as Array[int]), "a player whose pad is gone has no device, and their fighter stays")
	_check(stage.players[1].state == Fighter.State.IDLE, "standing")
	var was_x: float = stage.players[1].x
	stage.device_sources[9] = _scripted([0, R, R, R, R, R, R])
	for i in 6:
		stage.tick()
	_check(stage.players.size() == 2 and stage.device_of(2) == 9 and stage._lost.is_empty(), "the next pad that presses, whatever its number, is theirs again: nobody new joins (%d players)" % stage.players.size())
	_check(stage.players[1].x > was_x, "and it moves their fighter, from its first press (%.0f from %.0f)" % [stage.players[1].x, was_x])
	_check(stage.shows_of(2) == MotionPrompt.Shows.PAD, "shown a pad's buttons")
	stage.device_sources[3] = _scripted([0, A, 0])
	for i in 3:
		stage.tick()
	_check(stage.players.size() == 3 and stage.device_of(3) == 3, "with nobody waiting for a device, a pad that presses joins as a new player")
	# Two gone, one back: the lower player first.
	stage.device_sources.erase(9)
	stage.device_sources.erase(3)
	stage.tick()
	_check(stage._lost == ([2, 3] as Array[int]), "(two players without a device)")
	stage.device_sources[5] = _scripted([0, A, 0])
	for i in 3:
		stage.tick()
	_check(stage.device_of(2) == 5 and stage._lost == ([3] as Array[int]), "of two players without a device, the lower takes the first pad back")
	# Player 1's keyboard and first pad: a first pad that was never there is nothing lost.
	PocStage.seat_devices = PackedInt32Array()
	var alone := _stage(PocStage.Mode.SANDBOX, {KB: _scripted([])})
	for i in 3:
		alone.tick()
	_check(alone._lost.is_empty() and alone.device_of(1) == Devices.NONE, "a lone player with the keyboard and no pad has lost nothing")
	# A device that was never among those there (a tool's made-up pad) is held, not lost.
	PocStage.seat_devices = PackedInt32Array([KB, 6])
	var made_up: PocStage = (load(STAGE) as PackedScene).instantiate()
	made_up.device_sources = {KB: _scripted([])}
	root.add_child(made_up)
	_made.append(made_up)
	for i in 3:
		made_up.tick()
	_check(made_up._lost.is_empty() and made_up.device_of(2) == 6, "a device never seen there is not gone")


func _test_nobody_joins_a_fight_that_is_over() -> void:
	var stage := _stage(PocStage.Mode.MELEE, {3: _scripted(_repeat(0, 5) + [A, 0, 0, A, 0])})
	stage.players[0].health = 0
	stage.players[0].state = Fighter.State.DEAD
	_check(stage.fight_over(), "everyone is down")
	for i in 12:
		stage.tick()
	_check(stage.players.size() == 1, "a press after everyone is down joins nobody (%d players)" % stage.players.size())


func _test_the_select_seats_player_one() -> void:
	PocStage.seat_devices = PackedInt32Array([2])
	var stage := _stage(PocStage.Mode.SANDBOX, {KB: _scripted([0, A, 0]), 2: _scripted(_repeat(A, 5))})
	_check(stage.device_of(1) == 2, "the device that picked on the select is player 1's (%d)" % stage.device_of(1))
	_check(PocStage.seat_devices.is_empty(), "and the pick is used once")
	for i in 3:
		stage.tick()
	_check(stage.players.size() == 2 and stage.device_of(2) == KB, "so the keyboard is free, and joins as player 2")
	var select: CharacterSelect = (load("res://scenes/main/character_select/character_select.tscn") as PackedScene).instantiate()
	var press := InputEventJoypadButton.new()
	press.device = 4
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	_check(Devices.of_event(press) == 4, "a pad's press names its pad")
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	_check(Devices.of_event(key) == KB, "and a key the keyboard")
	select.free()


func _test_without_the_select_player_one_has_the_pair() -> void:
	PocStage.seat_devices = PackedInt32Array()
	var stage := _stage(PocStage.Mode.SANDBOX, {KB: _scripted([0, A, 0]), 0: _scripted([0, A, 0]), 1: _scripted([0, A, 0])})
	for i in 3:
		stage.tick()
	_check(stage.players.size() == 2 and stage.device_of(2) == 1, "the keyboard and pad 0 are player 1's already; pad 1 joins (%d players)" % stage.players.size())


func _test_a_player_is_shown_their_own_device() -> void:
	var piece := MotionPrompt.Piece
	var shows := MotionPrompt.Shows
	var both: Array = PocStage.lesson_pieces(PocStage.LESSON_RUN, 1)
	var keys: Array = PocStage.lesson_pieces(PocStage.LESSON_RUN, 1, shows.KEYS)
	var pad: Array = PocStage.lesson_pieces(PocStage.LESSON_RUN, 1, shows.PAD)
	_check(both.has([piece.KEY, "Shift"]) and both.has([piece.PAD, "RT"]) and both.size() == 10, "a lesson names the key and the pad's button for a player who holds both")
	_check(keys == [[piece.WORDS, "Run:"], [piece.KEY, "Shift"], [piece.WORDS, "+"], [piece.ARROW, 1], [piece.WORDS, "then"], [piece.KEY, "J"]], "the keys alone for the keyboard's player (%s)" % [keys])
	_check(pad == [[piece.WORDS, "Run:"], [piece.PAD, "RT"], [piece.WORDS, "+"], [piece.ARROW, 1], [piece.WORDS, "then"], [piece.PAD, "X"]], "and the pad's buttons alone for a pad's (%s)" % [pad])
	_check(PocStage.lesson_pieces(PocStage.LESSON_GUARD, 1, shows.PAD) == [[piece.WORDS, "Guard: hold"], [piece.PAD, "B"]], "the guard's lesson too")
	var prompt := MotionPrompt.new()
	var wide: float = prompt._width()
	prompt.set_shows(shows.KEYS)
	var with_keys: float = prompt._width()
	_check(with_keys == prompt.cap_rect().end.x and with_keys < wide, "the spell prompt ends at its key for the keyboard's player")
	prompt.set_shows(shows.PAD)
	_check(prompt.button_rect().position.x == prompt.cap_rect().position.x and prompt._width() < wide, "and has the pad's button in the key's place for a pad's")
	prompt.visible = true
	prompt.set_shows(shows.PAD)
	_check(prompt.visible, "asking for what is shown already changes nothing")
	prompt.set_shows(shows.BOTH)
	_check(not prompt.visible, "a change hides it until it is shown again, laid out anew")
	prompt.free()
	PocStage.seat_devices = PackedInt32Array([KB])
	var stage := _stage(PocStage.Mode.MELEE, {KB: _scripted([]), 2: _scripted([0, A, 0])})
	for i in 4:
		stage.tick()
	_check(stage.players.size() == 2 and stage.shows_of(1) == shows.KEYS and stage.shows_of(2) == shows.PAD, "in a fight, the keyboard's player is shown keys and a pad's player buttons")
	_check(stage.head_prompts[0].shows == shows.KEYS and stage.head_prompts[1].shows == shows.PAD and stage.mana_prompts[1].shows == shows.PAD, "on their own prompts")
	_check(stage.head_prompts[0].visible and stage.head_prompts[0].line == PocStage.lesson_pieces(PocStage.LESSON_GUARD, 1, shows.KEYS), "the level's first lesson reaches the keyboard's player with its key alone (%s)" % [stage.head_prompts[0].line])
	PocStage.seat_devices = PackedInt32Array()
	var alone := _stage(PocStage.Mode.MELEE, {KB: _scripted([]), 0: _scripted([])})
	alone.tick()
	_check(alone.shows_of(1) == shows.BOTH and alone.head_prompts[0].line == PocStage.lesson_pieces(PocStage.LESSON_GUARD, 1), "a player who holds the keyboard and a pad is shown both, as before")


func _test_a_replay_reads_no_device() -> void:
	var recorded := Replay.new()
	recorded.mode = PocStage.Mode.SANDBOX
	recorded.ticks = 10
	recorded.inputs = {1: PackedInt32Array(_repeat(0, 10)), 2: PackedInt32Array(_repeat(0, 10))}
	PocStage.replay = recorded
	var stage := _stage(PocStage.Mode.SANDBOX, {3: _scripted([0, A, 0])})
	for i in 5:
		stage.tick()
	_check(stage.players.size() == 1, "while a replay plays, a live device joins nobody")
	PocStage.replay = null
