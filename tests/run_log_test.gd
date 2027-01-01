extends SceneTree
## Checks the log of a run and the master log (issue #172), on their own, without a stage: the
## lines a run writes and when, the counts of each stretch, the frame rate, and what the
## profile keeps from run to run.
## Run: godot --headless --path . -s tests/run_log_test.gd
## Exits with 1 if any check fails.

var _failures: int = 0
var _folder: String = ""


func _initialize() -> void:
	_folder = OS.get_temp_dir().path_join("dghf_run_log_test_%d" % OS.get_process_id())
	_test_a_run_writes_its_lines_as_it_goes()
	_test_two_runs_in_one_second_have_a_file_each()
	_test_a_stretch_counts_what_happened_in_it()
	_test_the_frame_rate_of_a_stretch()
	_test_the_end_closes_the_file()
	_test_the_players_are_counted_not_numbered()
	_test_a_folder_that_cannot_be_written()
	_test_a_built_game_keeps_its_logs_beside_itself()
	_test_the_devices_a_player_used()
	_test_the_build_is_read_from_beside_the_game()
	_test_the_profile_adds_up_the_runs()
	_test_what_sets_a_best()
	_test_the_profile_keeps_the_last_runs_only()
	_test_a_profile_it_cannot_read_is_left_alone()
	_test_a_profile_left_half_way_is_picked_up()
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
		_check(data is Dictionary, "every line is a JSON object (%s)" % line)
		if data is Dictionary:
			out.append(data)
	return out


func _start(sub: String, tick: int = 0) -> RunLog:
	return RunLog.start(_folder.path_join(sub), "2026-12-30_21-05-09", tick, {"mode": "melee", "level": "res://data/levels/melee.tres", "build": "dev"})


func _players(health: int = 100) -> Array[Dictionary]:
	return [{"player": 1, "health": health, "mana": 40, "guard": 100}]


func _test_a_run_writes_its_lines_as_it_goes() -> void:
	var run: RunLog = _start("lines", 300)
	_check(run != null, "a run opens its file")
	if run == null:
		return
	_check(run.path == _folder.path_join("lines/2026-12-30_21-05-09_melee.jsonl"), "named for the moment and the mode (%s)" % run.path)
	run.player(300, 1, "keyboard", "auburn_lys")
	run.arena(310, 1, 2)
	run.wave(310, 1, 4, {"small_fry": 8, "fast": 2}, 0, _players())
	run.kill(420, "small_fry", "light_1", false, 1)
	# Read while the run is still going: what is written is on the disk.
	var lines: Array[Dictionary] = _lines(run.path)
	_check(lines.size() == 5, "five lines so far, each on the disk when it happened (%d)" % lines.size())
	if lines.size() < 5:
		return
	var names: Array = lines.map(func(line: Dictionary) -> String: return line["e"])
	_check(names == ["run_start", "player", "arena", "wave", "kill"], "in the order they happened (%s)" % [names])
	var first: Dictionary = lines[0]
	_check(first["version"] == RunLog.VERSION and first["t"] == 300 and first["mode"] == "melee" and first["build"] == "dev", "the first line has the log's version, the tick the run starts on, and what it was given (%s)" % first)
	_check(lines[1] == {"t": 300.0, "e": "player", "player": 1.0, "device": "keyboard", "skin": "auburn_lys"}, "a player's line (%s)" % lines[1])
	_check(lines[2]["arena"] == 1 and lines[2]["of"] == 2, "an arena's line says which, of how many")
	_check(lines[3]["wave"] == 1 and lines[3]["of"] == 4 and lines[3]["kinds"] == {"small_fry": 8.0, "fast": 2.0} and lines[3]["standing"] == 0, "a wave's line says which, its kinds and how many still stood (%s)" % lines[3])
	_check(lines[4] == {"t": 420.0, "e": "kill", "kind": "small_fry", "by": "light_1", "burned": false, "player": 1.0}, "a kill's line (%s)" % lines[4])
	var text: String = FileAccess.get_file_as_string(run.path)
	_check(text.begins_with("{\"t\":300,\"e\":\"run_start\""), "a line starts with its tick and its name (%s)" % text.left(40))


func _test_two_runs_in_one_second_have_a_file_each() -> void:
	var first: RunLog = _start("twice")
	var second: RunLog = _start("twice")
	_check(first != null and second != null and first.path != second.path, "two runs in the same second have a file each")
	_check(second != null and second.path.ends_with("_melee_2.jsonl"), "the second is numbered (%s)" % (second.path if second != null else ""))
	_check(first != null and first.replay_path() == first.path.trim_suffix(".jsonl") + ".replay.json", "the replay goes beside the log, under the same name")


func _test_a_stretch_counts_what_happened_in_it() -> void:
	var run: RunLog = _start("stretch")
	run.player(0, 1, "keyboard", "")
	run.wave(10, 1, 2, {"small_fry": 2}, 0, _players())
	# The first wave's fight: two hits landed, one taken, one blocked, two moves, a kill.
	run.started(1, "light_1")
	run.started(1, "light_1")
	run.started(1, "fireball")
	run.hit(1, 0, true, 12)
	run.hit(1, 0, true, 9)
	run.hit(0, 1, true, 8, "small_fry", "jab")
	run.hit(0, 1, false, 0, "shielded", "bash")
	run.kill(200, "small_fry", "light_1", false, 1)
	run.wave(250, 2, 2, {"fast": 1}, 1, _players(92))
	# The second wave's fight: one more hit, and it is over.
	run.hit(1, 0, true, 5)
	run.kill(300, "fast", "thrown_body", true, 1)
	run.arena_clear(310, 1, _players(92))
	var lines: Array[Dictionary] = _lines(run.path)
	var first: Dictionary = lines[2].get("stretch", {})
	var second: Dictionary = lines[4].get("stretch", {})
	var last: Dictionary = lines[6].get("stretch", {})
	_check(first.get("ticks") == 10 and (first.get("players") as Array).size() == 1, "the first wave's line closes the stretch before it: 10 ticks, one player (%s)" % first)
	var one: Dictionary = (second.get("players", [{}]) as Array)[0]
	_check(second.get("ticks") == 240, "the second wave's line closes the first wave's stretch: 240 ticks")
	_check(one.get("health") == 92 and one.get("mana") == 40 and one.get("guard") == 100, "with the player's health, mana and guard at its end (%s)" % one)
	_check(one.get("hits") == 2 and one.get("damage") == 21, "the hits landed and their damage (%s)" % one)
	_check(one.get("hits_taken") == 1 and one.get("damage_taken") == 8 and one.get("blocked") == 1, "the hits taken, their damage, and the hits blocked")
	var taken: Dictionary = one.get("taken", {})
	_check(taken.get("small_fry.jab") == {"hits": 1.0, "damage": 8.0, "blocked": 0.0} and taken.get("shielded.bash") == {"hits": 0.0, "damage": 0.0, "blocked": 1.0} and taken.size() == 2, "and what each was taken from: the enemy's kind and its blow, landed or blocked (%s)" % taken)
	_check(one.get("kills") == 1 and one.get("moves") == {"light_1": 2.0, "fireball": 1.0}, "the kills, and each move started with its count (%s)" % [one.get("moves")])
	var two: Dictionary = (last.get("players", [{}]) as Array)[0]
	_check(last.get("ticks") == 60 and two.get("hits") == 1 and two.get("damage") == 5 and two.get("hits_taken") == 0 and two.get("moves") == {}, "the next stretch counts from nothing (%s)" % two)
	_check(two.get("taken") == {}, "and has taken nothing yet (%s)" % [two.get("taken")])
	# A blow with no name for its enemy is still counted, under "unknown".
	run.hit(0, 1, true, 4, "", "shot")
	run.hit(0, 1, true, 6, "small_fry", "jab")
	var summary: Dictionary = run.finish(400, "clear", {"ticks": 400, "hits_taken": [1], "best_combo": 3}, _players(92))
	var all: Dictionary = (summary.get("players", [{}]) as Array)[0]
	_check((all.get("taken") as Dictionary).get("small_fry.jab") == {"hits": 2, "damage": 14, "blocked": 0} and (all.get("taken") as Dictionary).get("unknown.shot") == {"hits": 1, "damage": 4, "blocked": 0}, "the summary adds up what was taken from each (%s)" % [all.get("taken")])
	_check(all.get("hits") == 3 and all.get("damage") == 26 and all.get("kills") == 2 and all.get("moves") == {"light_1": 2, "fireball": 1}, "the summary adds the stretches up (%s)" % all)
	_check(summary.get("kills") == {"small_fry": 1, "fast": 1}, "with the kills by kind (%s)" % [summary.get("kills")])
	_check(summary.get("ticks") == 400 and summary.get("results") == {"ticks": 400, "hits_taken": [1], "best_combo": 3}, "the run's length and the results screen's numbers")


func _test_the_frame_rate_of_a_stretch() -> void:
	var run: RunLog = _start("frames")
	for i in 120:
		run.frame(1.0 / 60.0)
	for i in 30:
		run.frame(1.0 / 30.0)
	for i in 60:
		run.frame(1.0 / 60.0)
	run.wave(240, 1, 1, {}, 0, _players())
	var stretch: Dictionary = _lines(run.path)[1].get("stretch", {})
	_check(is_equal_approx(float(stretch.get("fps", 0.0)), 52.5), "the stretch's frame rate is its frames over its seconds: 210 in 4 (%s)" % [stretch.get("fps")])
	_check(int(stretch.get("fps_low", 0)) == 30, "and its lowest second (%s)" % [stretch.get("fps_low")])
	run.wave(300, 2, 2, {}, 0, _players())
	var none: Dictionary = _lines(run.path)[2].get("stretch", {})
	_check(none.get("fps") == null and none.get("fps_low") == null, "a stretch with no frame drawn says nothing of the frame rate (%s)" % none)
	var summary: Dictionary = run.finish(300, "menu", {}, _players())
	_check(int(summary.get("fps_low", 0)) == 30 and is_equal_approx(float(summary.get("fps", 0.0)), 52.5), "the summary has the run's")


func _test_the_end_closes_the_file() -> void:
	var run: RunLog = _start("end", 1000)
	run.key(1010, "F7")
	run.shield_broken(1020, "shielded", "heavy", 1)
	run.guard_broken(1030, 1, "shielded", "shield_bash")
	run.barrel(1040, 1)
	run.pickup(1050, 1, 60, 100)
	run.down(1060, 1, "thrower", "shot", 812.4, 2)
	_check(not run.ended and run.test_key, "a test key marks the run")
	var summary: Dictionary = run.finish(1060, "down", {"ticks": 60, "hits_taken": [4], "best_combo": 2}, _players(0))
	_check(run.ended, "the run has ended")
	run.kill(1070, "small_fry", "light_1", false, 1)
	run.finish(1080, "quit", {}, _players(0))
	var lines: Array[Dictionary] = _lines(run.path)
	var names: Array = lines.map(func(line: Dictionary) -> String: return line["e"])
	_check(names == ["run_start", "key", "shield_broken", "guard_broken", "barrel", "pickup", "down", "run_end"], "one line each, and nothing after the end (%s)" % [names])
	if lines.size() < 8:
		return
	_check(lines[1]["key"] == "F7", "the key's line names it")
	_check(lines[2]["kind"] == "shielded" and lines[2]["by"] == "heavy" and lines[2]["player"] == 1, "a broken shield: whose, by what, by whom")
	_check(lines[3]["player"] == 1 and lines[3]["kind"] == "shielded" and lines[3]["by"] == "shield_bash", "a broken guard: whose, by which kind and move")
	_check(lines[5]["before"] == 60 and lines[5]["after"] == 100, "a pickup: the health before and after")
	_check(lines[6]["kind"] == "thrower" and lines[6]["by"] == "shot" and lines[6]["x"] == 812 and lines[6]["lane"] == 2, "a player down: by what, and where (%s)" % lines[6])
	var last: Dictionary = lines[7]
	_check(last["t"] == 1060 and last["how"] == "down" and last["test_key"] == true, "the last line says how it ended and that a test key was used")
	_check(last["ticks"] == 60, "the run's own clock starts at its first tick (%s)" % [last.get("ticks")])
	_check(last["shields_broken"] == 1 and last["guards_broken"] == 1 and last["barrels"] == 1 and last["pickups"] == 1 and last["downs"] == 1, "and counts the rest (%s)" % last)
	_check(summary.get("how") == "down" and summary.get("players_most") == 1, "the summary is handed back for the profile")


## Player 1 and the third pad are two players, not three.
func _test_the_players_are_counted_not_numbered() -> void:
	var run: RunLog = _start("counted")
	run.player(0, 1, "keyboard or pad 1", "")
	run.player(40, 3, "pad 3", "")
	var states: Array[Dictionary] = [{"player": 1, "health": 100, "mana": 0, "guard": 100}, {"player": 3, "health": 100, "mana": 0, "guard": 100}]
	var summary: Dictionary = run.finish(100, "menu", {}, states)
	_check(summary.get("players_most") == 2, "the run had two players (%s)" % [summary.get("players_most")])


func _test_a_folder_that_cannot_be_written() -> void:
	# A file stands where the folder should be.
	DirAccess.make_dir_recursive_absolute(_folder)
	var blocker: String = _folder.path_join("not_a_folder")
	FileAccess.open(blocker, FileAccess.WRITE).store_string("x")
	var run: RunLog = RunLog.start(blocker, "2026-12-30_21-05-09", 0, {"mode": "melee"})
	_check(run == null, "no log, and no error")


## Issue #185: the logs of a built game are found without a path.
func _test_a_built_game_keeps_its_logs_beside_itself() -> void:
	var temp: String = _folder.path_join("Temp")
	var beside: String = _folder.path_join("built")
	DirAccess.make_dir_recursive_absolute(beside)
	var runs: String = RunLog.folder_in(beside, true, temp)
	_check(runs == beside.path_join("runs"), "a built game's logs go in a runs folder beside it (%s)" % runs)
	_check(DirAccess.dir_exists_absolute(beside.path_join("runs")), "and the folder is there from the start, to be found")
	_check(DirAccess.get_files_at(beside.path_join("runs")).is_empty() and not FileAccess.file_exists(beside.path_join("runs/.write_check")), "with nothing left in it by the check that it can be written")
	var run: RunLog = RunLog.start(runs, "2026-12-31_10-00-00", 0, {"mode": "melee"})
	_check(run != null and run.path == beside.path_join("runs/2026-12-31_10-00-00_melee.jsonl"), "and a run's log is written there")
	_check(RunLog.folder_in(beside, false, temp) == RunLog.FOLDER, "a game run from the project keeps its logs outside the repository (%s)" % RunLog.folder_in(beside, false, temp))
	# A file stands where the game's folder should be: nothing can be written beside the game.
	var blocker: String = _folder.path_join("built_not_a_folder")
	FileAccess.open(blocker, FileAccess.WRITE).store_string("x")
	_check(RunLog.folder_in(blocker, true, temp) == RunLog.FOLDER, "a built game that cannot write beside itself falls back to its own data folder (%s)" % RunLog.folder_in(blocker, true, temp))
	# A game started from inside its zip: Windows unpacks the executable alone into the
	# temporary folder, which it clears. Its runs are kept where they will still be.
	var unpacked: String = temp.path_join("Temp1_dghf.zip")
	DirAccess.make_dir_recursive_absolute(unpacked)
	_check(RunLog.folder_in(unpacked, true, temp) == RunLog.FOLDER, "a built game in the temporary folder keeps its runs in its own data folder (%s)" % RunLog.folder_in(unpacked, true, temp))
	_check(RunLog.folder_in(unpacked, true, temp.to_upper().replace("/", "\\") + "\\") == RunLog.FOLDER, "however Windows spells that folder")
	_check(not DirAccess.dir_exists_absolute(unpacked.path_join("runs")), "and makes no folder there")
	var alike: String = _folder.path_join("Temporary")
	DirAccess.make_dir_recursive_absolute(alike)
	_check(RunLog.folder_in(alike, true, temp) == alike.path_join("runs"), "a folder whose name only starts the same is not the temporary one (%s)" % RunLog.folder_in(alike, true, temp))
	if _a_folder_can_be_locked():
		# A folder that only lets itself be read, as a game put in a system folder is.
		var locked: String = _folder.path_join("built_read_only")
		DirAccess.make_dir_recursive_absolute(locked)
		FileAccess.set_unix_permissions(locked, 0x16d)  # r-x r-x r-x
		_check(RunLog.folder_in(locked, true, temp) == RunLog.FOLDER, "and so does one in a folder it may only read (%s)" % RunLog.folder_in(locked, true, temp))
		FileAccess.set_unix_permissions(locked, 0x1ed)  # rwx r-x r-x, so the test can clear it
		# The runs folder is there, and nothing can be written in it.
		var full: String = _folder.path_join("built_runs_read_only")
		DirAccess.make_dir_recursive_absolute(full.path_join("runs"))
		FileAccess.set_unix_permissions(full.path_join("runs"), 0x16d)
		_check(RunLog.folder_in(full, true, temp) == RunLog.FOLDER, "and one whose runs folder takes no file (%s)" % RunLog.folder_in(full, true, temp))
		FileAccess.set_unix_permissions(full.path_join("runs"), 0x1ed)


## Whether this machine and this user can be kept from writing in a folder: not on Windows,
## whose folders take no such permission here, and not as root, whom it does not stop.
func _a_folder_can_be_locked() -> bool:
	if OS.get_name() == "Windows":
		return false
	var locked: String = _folder.path_join("lock_check")
	DirAccess.make_dir_recursive_absolute(locked)
	FileAccess.set_unix_permissions(locked, 0x16d)
	var file: FileAccess = FileAccess.open(locked.path_join("x"), FileAccess.WRITE)
	var stopped: bool = file == null
	file = null
	FileAccess.set_unix_permissions(locked, 0x1ed)
	return stopped


## Issue #185: the log says what the player held, which "keyboard or pad 1" could not.
func _test_the_devices_a_player_used() -> void:
	var run: RunLog = _start("devices")
	run.player(0, 1, "keyboard or pad 1", "auburn_lys")
	run.player(0, 2, "pad 2", "auburn_lys")
	run.used(1, "pad")
	run.used(1, "keyboard")
	run.used(1, "pad")
	var states: Array[Dictionary] = [{"player": 1, "health": 100, "mana": 0, "guard": 100}, {"player": 2, "health": 100, "mana": 0, "guard": 100}]
	var summary: Dictionary = run.finish(60, "menu", {}, states)
	var last: Dictionary = _lines(run.path)[-1]
	_check(last["players"][0].get("devices") == ["keyboard", "pad"], "the run's last line names what player 1 used, once each, in order (%s)" % [last["players"][0].get("devices")])
	_check(last["players"][1].get("devices") == [], "and nothing for a player who pressed nothing (%s)" % [last["players"][1].get("devices")])
	_check(summary["players"][0].get("devices") == ["keyboard", "pad"], "the summary handed back says the same")
	run.used(1, "pad")
	_check(_lines(run.path).size() == 4, "nothing is written once the run has ended")


func _test_the_build_is_read_from_beside_the_game() -> void:
	var beside: String = _folder.path_join("game")
	DirAccess.make_dir_recursive_absolute(beside)
	_check(RunLog.build_in(beside) == "dev", "a game with no version file beside it is a dev one")
	FileAccess.open(beside.path_join("version.txt"), FileAccess.WRITE).store_string("fcc9e8a\n")
	_check(RunLog.build_in(beside) == "fcc9e8a", "the build's version is read from the file beside the game (%s)" % RunLog.build_in(beside))


func _run(how: String, ticks: int, more: Dictionary = {}) -> Dictionary:
	var run: Dictionary = {"file": "a.jsonl", "mode": "melee", "level": "res://data/levels/melee.tres", "how": how, "ticks": ticks, "results": {"ticks": ticks, "hits_taken": [3], "best_combo": 5}, "players_most": 1, "test_key": false, "build": "dev", "kills": {"small_fry": 10, "fast": 2}, "downs": 0}
	run.merge(more, true)
	return run


func _test_the_profile_adds_up_the_runs() -> void:
	var path: String = _folder.path_join("save/profile.json")
	_check(Profile.record(path, _run("clear", 5000), "2026-12-30T21:00:00") == OK, "the first run makes the profile")
	_check(Profile.record(path, _run("down", 1200, {"downs": 1, "kills": {"small_fry": 4}, "file": "b.jsonl"}), "2026-12-30T22:00:00") == OK, "the second is added")
	var profile: Dictionary = Profile.read(path)
	_check(profile.get("version") == Profile.VERSION and profile.get("made") == "2026-12-30T21:00:00" and profile.get("changed") == "2026-12-30T22:00:00", "it says when it was made and last changed (%s, %s)" % [profile.get("made"), profile.get("changed")])
	var totals: Dictionary = (profile.get("totals", {}) as Dictionary).get("melee", {})
	_check(totals.get("runs") == 2 and totals.get("ends") == {"clear": 1, "down": 1}, "the runs and how they ended, per mode (%s)" % totals)
	_check(totals.get("ticks") == 6200 and totals.get("downs") == 1 and totals.get("kills") == {"small_fry": 14, "fast": 2}, "the ticks played, the times down, the kills by kind")
	var runs: Array = profile.get("runs", [])
	_check(runs.size() == 2 and runs[0]["file"] == "a.jsonl" and runs[1]["file"] == "b.jsonl" and runs[1]["how"] == "down" and runs[1]["ticks"] == 1200, "both runs are listed, newest last (%s)" % [runs])
	_check(runs.size() == 2 and runs[0]["hits_taken"] == 3 and runs[0]["best_combo"] == 5 and runs[0]["build"] == "dev" and runs[0]["players"] == 1, "each with its results, its build and its players")


func _test_what_sets_a_best() -> void:
	var path: String = _folder.path_join("bests/profile.json")
	var level: String = "res://data/levels/melee.tres"
	Profile.record(path, _run("clear", 5000), "a")
	Profile.record(path, _run("clear", 4000, {"results": {"ticks": 4000, "hits_taken": [7], "best_combo": 4}}), "b")
	var solo: Dictionary = ((Profile.read(path).get("bests", {}) as Dictionary).get(level, {}) as Dictionary).get("1", {})
	_check(solo.get("clears") == 2 and solo.get("ticks") == 4000 and solo.get("best_combo") == 5 and solo.get("hits_taken") == 3, "the fastest clear, the best combo and the fewest hits, each from the run that had it (%s)" % solo)
	# A run where a test key changed the fight, a run that was not cleared, a sandbox run, a clear by two.
	Profile.record(path, _run("clear", 100, {"test_key": true, "results": {"ticks": 100, "hits_taken": [0], "best_combo": 99}}), "c")
	Profile.record(path, _run("down", 50, {"results": {"ticks": 50, "hits_taken": [1], "best_combo": 8}}), "d")
	Profile.record(path, _run("menu", 900, {"mode": "sandbox", "level": "sandbox"}), "e")
	Profile.record(path, _run("clear", 3000, {"players_most": 2, "results": {"ticks": 3000, "hits_taken": [2, 4], "best_combo": 6}}), "f")
	var profile: Dictionary = Profile.read(path)
	var bests: Dictionary = (profile.get("bests", {}) as Dictionary).get(level, {})
	solo = bests.get("1", {})
	_check(solo.get("ticks") == 4000 and solo.get("hits_taken") == 3 and solo.get("clears") == 2, "a run with a test key sets no best, and a run that was not cleared sets no time (%s)" % solo)
	_check(solo.get("best_combo") == 8, "a combo counts in a run that went down (%s)" % [solo.get("best_combo")])
	var duo: Dictionary = bests.get("2", {})
	_check(duo.get("ticks") == 3000 and duo.get("hits_taken") == 6 and duo.get("clears") == 1, "two players have bests of their own, their hits added up (%s)" % duo)
	var totals: Dictionary = profile.get("totals", {})
	_check((totals.get("melee", {}) as Dictionary).get("runs") == 5 and not totals.has("sandbox"), "the run with a test key counts in the totals; the sandbox counts nowhere (%s)" % [totals.keys()])
	_check(not (profile.get("bests", {}) as Dictionary).has("sandbox"), "and sets no best")
	var runs: Array = profile.get("runs", [])
	_check(runs.size() == 6 and runs[2]["test_key"] == true and runs[4]["mode"] == "sandbox", "but both are listed, the first marked (%d runs)" % runs.size())


func _test_the_profile_keeps_the_last_runs_only() -> void:
	var path: String = _folder.path_join("many/profile.json")
	for i in Profile.KEEP + 5:
		Profile.record(path, _run("down", 100, {"file": "%d.jsonl" % i}), "t")
	var profile: Dictionary = Profile.read(path)
	var runs: Array = profile.get("runs", [])
	_check(runs.size() == Profile.KEEP and runs[0]["file"] == "5.jsonl" and runs[-1]["file"] == "%d.jsonl" % (Profile.KEEP + 4), "the list keeps the last %d" % Profile.KEEP)
	_check(((profile.get("totals", {}) as Dictionary).get("melee", {}) as Dictionary).get("runs") == Profile.KEEP + 5, "the totals keep counting")


func _test_a_profile_it_cannot_read_is_left_alone() -> void:
	var path: String = _folder.path_join("other/profile.json")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var newer: String = "{\"version\": 99, \"totals\": {\"melee\": {\"runs\": 7}}}"
	FileAccess.open(path, FileAccess.WRITE).store_string(newer)
	_check(Profile.record(path, _run("clear", 5000), "a") != OK, "a profile of another version takes no run")
	_check(FileAccess.get_file_as_string(path) == newer, "and is not written over")
	FileAccess.open(path, FileAccess.WRITE).store_string("not json {")
	_check(Profile.record(path, _run("clear", 5000), "a") != OK and FileAccess.get_file_as_string(path) == "not json {", "nor is a file that is not a profile")


## A save stopped between taking the old profile away and putting the new one in its place
## leaves only the new one, beside: the next run goes on from it, not from nothing.
func _test_a_profile_left_half_way_is_picked_up() -> void:
	var path: String = _folder.path_join("half/profile.json")
	Profile.record(path, _run("clear", 5000), "a")
	Profile.record(path, _run("down", 700), "b")
	DirAccess.rename_absolute(path, path + ".new")
	_check((Profile.read(path).get("runs", []) as Array).size() == 2, "the profile beside is read when the profile is missing")
	_check(Profile.record(path, _run("clear", 4000), "c") == OK, "and the next run is added to it")
	var profile: Dictionary = Profile.read(path)
	_check(FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".new"), "which puts it back in its place")
	_check(((profile.get("totals", {}) as Dictionary).get("melee", {}) as Dictionary).get("runs") == 3 and profile.get("made") == "a", "with every run it had (%s)" % [(profile.get("runs", []) as Array).size()])
