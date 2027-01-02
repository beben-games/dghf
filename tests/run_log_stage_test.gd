extends SceneTree
## Checks that the stage tells a run's log what happens (issue #172): a level from its start
## to its clear, R and a closed window, the boss, the test keys, a second player, and what is
## left afterwards: the profile and the replay beside the log. Only a run that was asked for
## is logged, and a logged run plays as an unlogged one.
## Run: godot --headless --path . -s tests/run_log_stage_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const LEVEL: String = "res://data/levels/melee.tres"

var _failures: int = 0
var _folder: String = ""


func _initialize() -> void:
	_stage_tests()


## The stage needs the tree running for its _ready, so this waits for the first frame.
func _stage_tests() -> void:
	await process_frame
	_folder = OS.get_temp_dir().path_join("dghf_run_log_stage_test_%d" % OS.get_process_id())
	_test_a_stage_nobody_asked_writes_nothing()
	_test_a_level_is_logged_from_its_start_to_its_clear()
	_test_r_ends_a_run_and_starts_another()
	_test_the_boss_knocked_out_is_a_clear()
	_test_a_test_key_marks_the_run()
	_test_a_test_key_that_outlives_r_marks_the_next_run()
	_test_down_with_the_boss_is_down()
	_test_a_second_player_has_a_line()
	_test_the_log_says_what_was_held()
	_test_the_log_says_what_each_player_held()
	_test_the_stage_logs_where_the_game_says()
	_test_the_key_that_opens_the_folder()
	_test_a_folder_that_cannot_be_written()
	await _test_the_menu_asks_for_a_log()
	PocStage.log_runs = false
	PocStage.log_folder = RunLog.FOLDER
	PocStage.profile_path = Profile.PATH
	PocStage.mode = PocStage.Mode.SANDBOX
	_empty(_folder)
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _empty(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for sub in DirAccess.get_directories_at(folder):
		_empty(folder.path_join(sub))
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func _lines(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line in FileAccess.get_file_as_string(path).split("\n", false):
		var data: Variant = JSON.parse_string(line)
		if data is Dictionary:
			out.append(data)
	return out


func _named(lines: Array[Dictionary], event: String) -> Array[Dictionary]:
	return lines.filter(func(line: Dictionary) -> bool: return line["e"] == event)


## A stage as the menu starts one, its logs in a folder of this test's.
func _logged(mode: PocStage.Mode, sub: String) -> PocStage:
	PocStage.log_runs = true
	PocStage.log_folder = _folder.path_join(sub)
	PocStage.profile_path = _folder.path_join(sub + "_save/profile.json")
	return _stage(mode)


func _stage(mode: PocStage.Mode) -> PocStage:
	PocStage.mode = mode
	PocStage.replay = null
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	stage.players[0].input.source = stage.session.source(1, InputSource.new())
	return stage


func _pad_button(pad: int, index: JoyButton) -> InputEventJoypadButton:
	var button := InputEventJoypadButton.new()
	button.device = pad
	button.button_index = index
	button.pressed = true
	return button


func _pad_stick(pad: int, axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var stick := InputEventJoypadMotion.new()
	stick.device = pad
	stick.axis = axis
	stick.axis_value = value
	return stick


func _a_key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	return key


## The devices of each player in the `run_end` line of the log at `path`.
func _held(path: String) -> Array:
	var ends: Array[Dictionary] = _named(_lines(path), "run_end")
	if ends.is_empty():
		return [null]
	return (ends[0]["players"] as Array).map(func(line: Dictionary) -> Variant: return line.get("devices"))


## Issue #185: the run's last line says whether player 1 held the keyboard, a pad, or both.
func _test_the_log_says_what_was_held() -> void:
	var stage: PocStage = _logged(PocStage.Mode.MELEE, "devices")
	var path: String = stage.run_log.path
	stage._unhandled_input(_a_key(KEY_J))
	stage.debug_key(KEY_R)
	_check(_held(path) == [["keyboard"]], "a run played on the keyboard says so (%s)" % [_held(path)])
	path = stage.run_log.path
	stage._unhandled_input(_pad_button(0, JOY_BUTTON_X))
	stage._unhandled_input(_a_key(KEY_F1))
	stage.debug_key(KEY_R)
	_check(_held(path) == [["pad"]], "the next, played on the pad, names the pad alone: a key that is no fighter's button does not count (%s)" % [_held(path)])
	path = stage.run_log.path
	stage._unhandled_input(_pad_stick(0, JOY_AXIS_LEFT_X, 0.2))
	stage._unhandled_input(_pad_stick(0, JOY_AXIS_RIGHT_X, 0.9))
	stage._unhandled_input(_pad_button(0, JOY_BUTTON_START))
	stage._unhandled_input(_pad_button(0, JOY_BUTTON_START))
	stage.debug_key(KEY_R)
	_check(_held(path) == [[]], "a stick that barely leans, the right stick and Start are nothing held (%s)" % [_held(path)])
	path = stage.run_log.path
	stage._unhandled_input(_pad_stick(0, JOY_AXIS_LEFT_Y, -0.9))
	stage.debug_key(KEY_R)
	_check(_held(path) == [["pad"]], "the left stick pushed is the pad (%s)" % [_held(path)])
	path = stage.run_log.path
	stage._unhandled_input(_pad_stick(0, JOY_AXIS_TRIGGER_LEFT, 0.9))
	stage._unhandled_input(_a_key(KEY_A))
	stage.end_run("menu")
	_check(_held(path) == [["keyboard", "pad"]], "a trigger and a key are both (%s)" % [_held(path)])
	stage.free()


## Each pad is its own player's: the pad that joined as player 2 says nothing of player 1.
func _test_the_log_says_what_each_player_held() -> void:
	var stage: PocStage = _logged(PocStage.Mode.MELEE, "devices_two")
	var path: String = stage.run_log.path
	stage.device_sources = {1: InputSource.Scripted.new(PackedInt32Array([0, Buttons.LIGHT, 0]))}
	stage.tick()
	stage.tick()
	_check(stage.players.size() == 2 and stage.device_of(2) == 1, "pad 1 joined as player 2")
	stage._unhandled_input(_pad_button(1, JOY_BUTTON_X))
	stage._unhandled_input(_pad_stick(1, JOY_AXIS_LEFT_X, 0.9))
	stage._unhandled_input(_pad_button(2, JOY_BUTTON_X))
	stage.end_run("menu")
	_check(_held(path) == [[], ["pad"]], "the second pad is player 2's, and a pad nobody plays on is nobody's (%s)" % [_held(path)])
	stage.free()


## Issue #185: the stage takes its folder from the log, which knows a built game from the project.
func _test_the_stage_logs_where_the_game_says() -> void:
	_check(RunLog.folder() == RunLog.FOLDER, "run from the project, the logs go outside the repository (%s)" % RunLog.folder())
	var script: GDScript = load("res://scenes/levels/poc_stage/poc_stage.gd")
	_check("static var log_folder: String = RunLog.folder()" in script.source_code, "and the stage starts on the folder the log picks")


func _test_a_stage_nobody_asked_writes_nothing() -> void:
	PocStage.log_runs = false
	PocStage.log_folder = _folder.path_join("unasked")
	PocStage.profile_path = _folder.path_join("unasked_save/profile.json")
	var stage: PocStage = _stage(PocStage.Mode.MELEE)
	for i in 30:
		stage.tick()
	stage.debug_key(KEY_R)
	_check(stage.run_log == null, "a stage a test starts has no log")
	stage.free()
	_check(not DirAccess.dir_exists_absolute(_folder.path_join("unasked")) and not FileAccess.file_exists(PocStage.profile_path), "and writes no file")


func _test_a_level_is_logged_from_its_start_to_its_clear() -> void:
	var stage: PocStage = _logged(PocStage.Mode.MELEE, "level")
	var player: Fighter = stage.players[0]
	var run: RunLog = stage.run_log
	_check(run != null and run.path.begins_with(PocStage.log_folder) and run.path.ends_with("_melee.jsonl"), "a run the menu starts has a log, named for its mode")
	if run == null:
		stage.free()
		return
	stage.tick()
	var lines: Array[Dictionary] = _lines(run.path)
	var names: Array = lines.map(func(line: Dictionary) -> String: return line["e"])
	_check(names == ["run_start", "player", "arena", "wave"], "the start, the player, then the first arena and its first wave (%s)" % [names])
	if lines.size() < 4:
		stage.free()
		return
	var start: Dictionary = lines[0]
	_check(start["t"] == 0 and start["mode"] == "melee" and start["level"] == LEVEL and start["title"] == PocStage.MELEE_LEVEL.title, "the start names the mode and the level, by its file and its title (%s)" % start)
	_check(start["build"] == "dev" and start.has("seed") and str(start.get("engine", "")) != "", "the build, the replay's seed and the engine")
	var system: Dictionary = start.get("system", {})
	_check(system.has("os") and system.has("processor") and system.has("graphics") and system.has("window"), "and the machine: system, processor, graphics card, window (%s)" % [system.keys()])
	_check(lines[1]["player"] == 1 and lines[1]["device"] == "keyboard or pad 1" and lines[1]["skin"] == "auburn_lys", "player 1, on the keyboard or the first pad, in the default skin (%s)" % lines[1])
	_check(lines[2]["t"] == 1 and lines[2]["arena"] == 1 and lines[2]["of"] == 3, "arena 1 of 3 locks on the first tick")
	_check(lines[3]["wave"] == 1 and lines[3]["of"] == 6 and lines[3]["kinds"] == {"small_fry": 8.0, "fast": 2.0} and lines[3]["standing"] == 3, "wave 1 of 6: 8 plain and 2 fast, with the three who greet her standing (%s)" % lines[3])

	# A real light on a man with 1 health left: a move started, a hit landed, a kill.
	stage.crowd.passive = true
	stage.crowd.clear()
	var foe: CrowdBody = stage.crowd.spawn(player.lane, player.x + 100.0, -1)
	foe.health = 1
	player.input.source = stage.session.source(1, InputSource.Held.new(Buttons.LIGHT))
	for i in 40:
		stage.tick()
	player.input.source = stage.session.source(1, InputSource.new())
	var kills: Array[Dictionary] = _named(_lines(run.path), "kill")
	_check(kills.size() == 1 and kills[0]["kind"] == "small_fry" and kills[0]["by"] == "light" and kills[0]["burned"] == false and kills[0]["player"] == 1, "the light that kills a plain man is a kill line: his kind, the move, the player (%s)" % [kills])
	var dealt: int = 1

	# The rest through the one place a hit lands or is blocked.
	var full: int = player.health
	var jab: HitBox = (load("res://data/moves/crowd/jab.tres") as Move).hit_boxes[0]
	var thug: CrowdBody = stage.crowd.spawn(player.lane, player.x + 300.0, -1)
	stage._combat._land(player, jab, -1, player.position, thug, &"jab")
	player.state = Fighter.State.BLOCK
	player.facing = 1
	stage._combat._land(player, jab, -1, player.position, thug, &"jab")
	var breaker: HitBox = jab.duplicate()
	breaker.breaks_guard = true
	stage._combat._land(player, breaker, -1, player.position, thug, &"shield_bash")
	var taken: int = full - player.health
	var broken: Array[Dictionary] = _named(_lines(run.path), "guard_broken")
	_check(broken.size() == 1 and broken[0]["player"] == 1 and broken[0]["kind"] == "small_fry" and broken[0]["by"] == "shield_bash", "a guard broken: whose, by which kind and move (%s)" % [broken])

	var shielded: CrowdBody = stage.crowd.spawn(player.lane, player.x + 400.0, -1, PocStage.KIND_SHIELDED)
	var before: int = shielded.health
	stage._combat._land(shielded, breaker, 1, shielded.position, player, &"heavy")
	dealt += before - shielded.health
	var shields: Array[Dictionary] = _named(_lines(run.path), "shield_broken")
	_check(shields.size() == 1 and shields[0]["kind"] == "shielded" and shields[0]["by"] == "heavy" and shields[0]["player"] == 1, "a shield broken: whose, by what, by whom (%s)" % [shields])
	_check(shielded.kind.id == &"shielded_broken", "(the man is of the kind without a shield from then on)")
	shielded.health = 1
	dealt += 1
	stage._combat._land(shielded, (load("res://data/moves/poc/heavy.tres") as Move).hit_boxes[0], 1, shielded.position, player, &"heavy")
	kills = _named(_lines(run.path), "kill")
	_check(shielded.is_dying() and kills.size() == 2 and kills[1]["kind"] == "shielded", "killed afterwards, he is a kill of the kind he arrived as (%s)" % [kills])

	var barrel: Prop = null
	for prop in stage.props.alive():
		if prop.is_barrel():
			barrel = prop
			break
	barrel.hits_left = 1
	stage._combat._land(barrel, jab, 1, barrel.position, player, &"light")
	var barrels: Array[Dictionary] = _named(_lines(run.path), "barrel")
	_check(barrels.size() == 1 and barrels[0]["player"] == 1, "a barrel broken, by whom (%s)" % [barrels])
	player.health = 50
	player.lane = barrel.lane
	player.x = barrel.x
	stage.props.tick(stage.players)
	var pickups: Array[Dictionary] = _named(_lines(run.path), "pickup")
	_check(pickups.size() == 1 and pickups[0]["player"] == 1 and pickups[0]["before"] == 50 and pickups[0]["after"] == 50 + stage.props.heal, "what it dropped, picked up: the health before and after (%s)" % [pickups])
	player.health = full
	_check(_lines(run.path).filter(func(line: Dictionary) -> bool: return line["e"] in ["hit", "block"]).is_empty(), "a hit has no line of its own")

	# On to the clear, as the level's own test does: the crowd cleared now and then, walking right.
	player.setup(player.input, stage.lanes(), player.lane, player.x)
	player.input.source = stage.session.source(1, InputSource.Held.new(Buttons.RIGHT))
	var t: int = 0
	while t < 4000 and not stage._arenas.done:
		t += 1
		if t % 150 == 0:
			stage.crowd.clear()
		stage.tick()
	_check(stage._arenas.done, "the level is cleared (after %d more ticks)" % t)
	var results: Dictionary = stage.results()
	var end_tick: int = stage._tick
	var lines_at_end: int = _lines(run.path).size()
	for i in 30:
		stage.tick()
	stage._combat._land(thug, jab, 1, thug.position, player, &"light")
	lines = _lines(run.path)
	_check(run.ended and lines.size() == lines_at_end, "the run has ended, and nothing is written after it")
	var waves: Array[Dictionary] = _named(lines, "wave")
	_check(waves.map(func(line: Dictionary) -> int: return int(line["wave"])) == [1, 2, 3, 4, 5, 6], "the six waves, numbered through the level (%s)" % [waves.map(func(line: Dictionary) -> int: return int(line["wave"]))])
	_check(_named(lines, "arena").map(func(line: Dictionary) -> int: return int(line["arena"])) == [1, 2, 3] and _named(lines, "arena_clear").map(func(line: Dictionary) -> int: return int(line["arena"])) == [1, 2, 3], "the three arenas, locked and cleared")
	if waves.size() >= 2:
		var one: Dictionary = ((waves[1].get("stretch", {}) as Dictionary).get("players", [{}]) as Array)[0]
		_check(one.get("hits") == 3 and one.get("damage") == dealt and one.get("kills") == 2, "the second wave's line counts the first wave's fight: 3 hits landed on men (not the barrel's), their damage, 2 kills (%s)" % one)
		_check(one.get("hits_taken") == 2 and one.get("blocked") == 1 and one.get("damage_taken") == taken, "2 hits taken, 1 blocked, the health they cost")
		var from: Dictionary = one.get("taken", {})
		var from_hits: int = 0
		var from_damage: int = 0
		var from_blocked: int = 0
		for entry: Dictionary in from.values():
			from_hits += int(entry["hits"])
			from_damage += int(entry["damage"])
			from_blocked += int(entry["blocked"])
		_check(from_hits == 2 and from_blocked == 1 and from_damage == taken, "each counted under the enemy and the blow it came from, adding up to the same (%s)" % from)
		_check(int((from.get("small_fry.jab", {}) as Dictionary).get("blocked", 0)) == 1 and int((from.get("small_fry.shield_bash", {}) as Dictionary).get("hits", 0)) == 1, "the jab blocked and the bash that broke the guard, by name (%s)" % from)
		_check(one.get("moves") == {"light": 1.0}, "and the one move started (%s)" % [one.get("moves")])
	var last: Dictionary = lines[-1]
	_check(last["e"] == "run_end" and last["how"] == "clear" and last["test_key"] == false and last["t"] == end_tick, "the last line: cleared, on the tick it was, with no test key (%s, %s, tick %s)" % [last["e"], last.get("how"), last["t"]])
	_check(int((last.get("results", {}) as Dictionary).get("ticks", -1)) == int(results["ticks"]) and int((last["results"] as Dictionary).get("best_combo", -1)) == int(results["best_combo"]), "with the results screen's numbers")
	_check(last.get("kills") == {"small_fry": 1.0, "shielded": 1.0} and last.get("barrels") == 1 and last.get("pickups") == 1 and last.get("shields_broken") == 1 and last.get("guards_broken") == 1, "and the run's counts (%s)" % [last.get("kills")])
	var text: String = FileAccess.get_file_as_string(run.path)
	var home: String = OS.get_environment("HOME")
	_check(home == "" or not home in text, "nothing in the log names the player's folder")

	var profile: Dictionary = Profile.read(PocStage.profile_path)
	var runs: Array = profile.get("runs", [])
	_check(runs.size() == 1 and runs[0]["how"] == "clear" and runs[0]["level"] == LEVEL and runs[0]["file"] == run.path.get_file() and runs[0]["build"] == "dev", "the profile lists the run, by its file (%s)" % [runs])
	var best: Dictionary = ((profile.get("bests", {}) as Dictionary).get(LEVEL, {}) as Dictionary).get("1", {})
	_check(best.get("clears") == 1 and best.get("ticks") == int(results["ticks"]), "and has the level's first best, for one player (%s)" % best)
	var replay: Replay = Replay.load_from(run.replay_path())
	_check(replay != null and replay.ticks == end_tick, "the session's replay is beside the log")
	stage.free()
	_check(_lines(run.path).size() == lines_at_end, "closing the stage after the end adds nothing")


func _test_r_ends_a_run_and_starts_another() -> void:
	var stage: PocStage = _logged(PocStage.Mode.MELEE, "again")
	stage.players[0].input.source = stage.session.source(1, InputSource.Held.new(Buttons.RIGHT))
	for i in 200:
		stage.tick()
	var first: RunLog = stage.run_log
	stage.debug_key(KEY_R)
	var second: RunLog = stage.run_log
	_check(first != null and first.ended and second != null and second != first and second.path != first.path, "R ends the run and starts another, in a file of its own")
	if first == null or second == null or second == first:
		stage.free()
		return
	var last: Dictionary = _lines(first.path)[-1]
	var start: Dictionary = _lines(second.path)[0]
	_check(last["e"] == "run_end" and last["how"] == "again" and last["t"] == 200 and last["ticks"] == 200, "the first ends with `again` on tick 200")
	_check(start["e"] == "run_start" and start["t"] == 200 and _lines(second.path)[1]["e"] == "player", "the second starts there, with its player")
	for i in 100:
		stage.tick()
	stage.free()
	last = _lines(second.path)[-1]
	_check(second.ended and last["e"] == "run_end" and last["how"] == "quit", "a stage that is closed ends its run with `quit`")
	_check(last["t"] == 300 and last["ticks"] == 100, "the run's own clock starts at its first tick (%s)" % [last.get("ticks")])
	_check(_named(_lines(second.path), "wave").size() == 1 and _named(_lines(second.path), "arena").size() == 1, "and its arena and its wave are logged again")
	var runs: Array = Profile.read(PocStage.profile_path).get("runs", [])
	_check(runs.size() == 2 and runs[0]["how"] == "again" and runs[1]["how"] == "quit", "the profile lists both")

	# The replays beside them, played back with no log: the fight is the same with and without.
	var files: int = DirAccess.get_files_at(PocStage.log_folder).size()
	var one: Replay = Replay.load_from(first.replay_path())
	var two: Replay = Replay.load_from(second.replay_path())
	_check(one != null and one.ticks == 200 and ReplayRunner.run(one, root).diverged_at == -1, "the first run's replay plays back to its end, unlogged, as it was played logged")
	_check(two != null and two.ticks == 300 and ReplayRunner.run(two, root).diverged_at == -1, "the second's holds the session up to its end, R included, and plays back too")
	_check(DirAccess.get_files_at(PocStage.log_folder).size() == files, "a replay being played back writes no log")


func _test_the_boss_knocked_out_is_a_clear() -> void:
	var stage: PocStage = _logged(PocStage.Mode.BOSS_FIGHT, "boss")
	var run: RunLog = stage.run_log
	if run == null:
		_check(false, "the boss fight has a log")
		stage.free()
		return
	for i in PocStage.INTRO_TICKS + 5:
		stage.tick()
	stage.boss.health = 1
	stage._combat._land(stage.boss, (load("res://data/moves/poc/heavy.tres") as Move).hit_boxes[0], 1, stage.boss.position, stage.players[0], &"heavy")
	var t: int = 0
	while t < 600 and not stage.fight_over():
		t += 1
		stage.tick()
	stage.tick()
	var lines: Array[Dictionary] = _lines(run.path)
	var kills: Array[Dictionary] = _named(lines, "kill")
	_check(lines[0]["mode"] == "boss_fight" and lines[0]["level"] == "res://data/bosses/captain.tres", "the boss fight is known by the boss's file (%s)" % [lines[0].get("level")])
	_check(kills.size() == 1 and kills[0]["kind"] == "captain" and kills[0]["by"] == "heavy" and kills[0]["player"] == 1, "the boss's fall is a kill of its own kind (%s)" % [kills])
	_check(run.ended and lines[-1]["e"] == "run_end" and lines[-1]["how"] == "clear", "and the boss knocked out is a clear (%s)" % [lines[-1].get("how")])
	stage.free()


func _test_a_test_key_marks_the_run() -> void:
	var stage: PocStage = _logged(PocStage.Mode.SANDBOX, "keys")
	var player: Fighter = stage.players[0]
	var run: RunLog = stage.run_log
	if run == null:
		_check(false, "the sandbox has a log")
		stage.free()
		return
	for i in 10:
		stage.tick()
	stage.debug_key(KEY_F7)
	stage.debug_key(KEY_1)
	stage.debug_key(KEY_F12)
	var keys: Array[Dictionary] = _named(_lines(run.path), "key")
	_check(keys.size() == 2 and keys[0]["key"] == "F7" and keys[0]["t"] == 10 and keys[1]["key"] == "1", "a key that changes the fight has a line; one that only shows something has none (%s)" % [keys])
	# Down, to a stone thrower's stone.
	var thrower: CrowdBody = stage.crowd.spawn(player.lane, player.x + 500.0, -1, PocStage.KIND_THROWER)
	player.health = 1
	stage._combat._land(player, (load("res://data/moves/crowd/jab.tres") as Move).hit_boxes[0], -1, player.position, thrower, &"shot")
	var downs: Array[Dictionary] = _named(_lines(run.path), "down")
	_check(downs.size() == 1 and downs[0]["player"] == 1 and downs[0]["kind"] == "thrower" and downs[0]["by"] == "shot" and downs[0]["lane"] == player.lane and downs[0].has("x"), "a player down: by which kind and move, and where (%s)" % [downs])
	var t: int = 0
	while t < 600 and not run.ended:
		t += 1
		stage.tick()
	var last: Dictionary = _lines(run.path)[-1]
	_check(run.ended and last["how"] == "down" and last["test_key"] == true and last["downs"] == 1, "everyone down ends the run with `down`, marked for its test keys (%s)" % [last.get("how")])
	var profile: Dictionary = Profile.read(PocStage.profile_path)
	_check((profile.get("runs", []) as Array).size() == 1 and (profile.get("totals", {}) as Dictionary).is_empty() and (profile.get("bests", {}) as Dictionary).is_empty(), "the sandbox's run is listed and counts nowhere")
	stage.free()


## F8's triple guard is the one thing a test key changes that R does not put back.
func _test_a_test_key_that_outlives_r_marks_the_next_run() -> void:
	var stage: PocStage = _logged(PocStage.Mode.MELEE, "tank")
	for i in 5:
		stage.tick()
	stage.debug_key(KEY_F8)
	stage.debug_key(KEY_R)
	var second: RunLog = stage.run_log
	stage.tick()
	_check(stage.players[0].max_guard == PocStage.TANK_GUARD, "(after R the guard is still the tank's)")
	stage.free()
	if second == null:
		_check(false, "the second run has a log")
		return
	var lines: Array[Dictionary] = _lines(second.path)
	var keys: Array[Dictionary] = _named(lines, "key")
	_check(keys.size() == 1 and keys[0]["key"] == "F8" and keys[0]["t"] == lines[0]["t"], "the run after R says the tank's guard is on, from its start (%s)" % [keys])
	_check(lines[-1]["test_key"] == true, "and is marked")


## Both go down on the same tick: the screen says DOWN, and so does the log.
func _test_down_with_the_boss_is_down() -> void:
	var stage: PocStage = _logged(PocStage.Mode.BOSS_FIGHT, "trade")
	var run: RunLog = stage.run_log
	for i in PocStage.INTRO_TICKS + 5:
		stage.tick()
	stage.boss.state = Fighter.State.DEAD
	stage.players[0].state = Fighter.State.DEAD
	stage.tick()
	_check(stage._message.text.begins_with("DOWN"), "(the screen says DOWN: %s)" % stage._message.text)
	_check(run != null and run.ended and _lines(run.path)[-1]["how"] == "down", "the log says what the screen says")
	stage.free()


func _test_a_second_player_has_a_line() -> void:
	var stage: PocStage = _logged(PocStage.Mode.MELEE, "two")
	var run: RunLog = stage.run_log
	for i in 20:
		stage.tick()
	stage.join(PlayerInput.new(2, InputSource.new()))
	stage.tick()
	stage.free()
	if run == null:
		_check(false, "a level has a log")
		return
	var lines: Array[Dictionary] = _lines(run.path)
	var players: Array[Dictionary] = _named(lines, "player")
	_check(players.size() == 2 and players[1]["player"] == 2 and players[1]["device"] == "pad" and players[1]["t"] == 20, "a player who joins has a line, with their pad (%s)" % [players])
	_check(lines[-1]["players_most"] == 2 and ((lines[-1]["stretch"] as Dictionary)["players"] as Array).size() == 2, "and counts in the run from then on")
	_check((Profile.read(PocStage.profile_path).get("runs", [{}]) as Array)[0].get("players") == 2, "the profile says the run had two players")


func _test_the_key_that_opens_the_folder() -> void:
	var stage: PocStage = _logged(PocStage.Mode.MELEE, "open")
	stage.tick()
	_check(stage.logs_folder_to_open() == "", "in a fight, O opens nothing")
	stage.debug_key(KEY_TAB)
	_check(stage.logs_folder_to_open() == ProjectSettings.globalize_path(PocStage.log_folder), "under the pause menu it opens the folder of the logs (%s)" % stage.logs_folder_to_open())
	_check("O:" in stage._pause_label.text and "log" in stage._pause_label.text.to_lower(), "and the pause menu says so")
	stage.debug_key(KEY_TAB)
	stage.free()


func _test_a_folder_that_cannot_be_written() -> void:
	DirAccess.make_dir_recursive_absolute(_folder)
	var blocker: String = _folder.path_join("not_a_folder")
	FileAccess.open(blocker, FileAccess.WRITE).store_string("x")
	PocStage.log_runs = true
	PocStage.log_folder = blocker
	PocStage.profile_path = _folder.path_join("blocked_save/profile.json")
	var stage: PocStage = _stage(PocStage.Mode.MELEE)
	_check(stage.run_log == null, "no log")
	_check("log" in stage.session.notice(stage._tick).to_lower(), "the stage says so once (%s)" % stage.session.notice(stage._tick))
	for i in 60:
		stage.tick()
	stage.debug_key(KEY_R)
	stage.tick()
	_check(stage._arenas.locked, "and the run plays on")
	stage.free()
	_check(not FileAccess.file_exists(PocStage.profile_path), "with no log there is no line in the profile")


## Last, since it leaves the menu: the scene the menu goes to is closed once it has opened.
func _test_the_menu_asks_for_a_log() -> void:
	PocStage.log_runs = false
	PocStage.log_folder = _folder.path_join("menu")
	PocStage.profile_path = _folder.path_join("menu_save/profile.json")
	var menu: Node = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	_check(not PocStage.log_runs, "showing the menu asks for nothing")
	menu.call("_pick")  # the list of Solo (issue #261)
	menu.call("_start")
	_check(PocStage.log_runs, "a run started from the menu is logged")
	menu.free()
	await process_frame
	await process_frame
	if current_scene != null:
		current_scene.free()
