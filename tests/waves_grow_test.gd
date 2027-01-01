extends SceneTree
## Checks that a level's waves grow with the number of players (issue #241): a wave holds 1.5
## times its enemies of each kind with two players and twice with three, counted when it is
## sent; one player has every wave as written; a wave never asks the crowd for more bodies than
## its pool has free; the log says what was sent; and a player who joins changes the next wave.
## Run: godot --headless --path . -s tests/waves_grow_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const LEVEL: String = "res://data/levels/melee.tres"
## The level's six waves by kind, as written, and what each becomes at 1.5: a half rounds up.
const WRITTEN: Array[Array] = [[8, 2], [6, 3, 1, 2], [7, 3, 1, 1], [8, 3, 2, 2], [6, 4, 2, 2], [10, 4, 3, 3]]
const AT_ONE_AND_A_HALF: Array[Array] = [[12, 3], [9, 5, 2, 3], [11, 5, 2, 2], [12, 5, 3, 3], [9, 6, 3, 3], [15, 6, 5, 5]]
const AT_TWO: Array[Array] = [[16, 4], [12, 6, 2, 4], [14, 6, 2, 2], [16, 6, 4, 4], [12, 8, 4, 4], [20, 8, 6, 6]]

var _failures: int = 0
var _folder: String = ""


func _initialize() -> void:
	_tests()


## The stage needs the tree running for its _ready, so this waits for the first frame.
func _tests() -> void:
	await process_frame
	_folder = OS.get_temp_dir().path_join("dghf_waves_grow_test_%d" % OS.get_process_id())
	PocStage.log_runs = false
	_test_a_wave_grows_by_kind()
	_test_the_factor_is_by_players()
	_test_one_player_has_each_wave_as_written()
	_test_three_players_have_each_wave_twice()
	_test_a_wave_asks_for_no_more_than_the_pool_has_free()
	_test_the_sandbox_wave_and_a_plain_count_do_not_grow()
	_test_the_log_has_what_was_sent()
	_test_a_player_who_joins_changes_the_next_wave()
	PocStage.log_runs = false
	PocStage.log_folder = RunLog.FOLDER
	PocStage.profile_path = Profile.PATH
	PocStage.mode = PocStage.Mode.BOSS_FIGHT
	PocStage.story = false
	PocStage.seat_devices = PackedInt32Array()
	PocStage.seat_characters = []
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


## The level's six waves, in the order they are sent.
func _waves() -> Array[WaveData]:
	var level: Level = load(LEVEL)
	var out: Array[WaveData] = []
	for arena in level.arenas:
		for wave in arena.waves:
			out.append(wave)
	return out


## A stage with `seated` players in from the first tick, each on a device that holds nothing.
func _stage(mode: PocStage.Mode, seated: int) -> PocStage:
	PocStage.mode = mode
	PocStage.story = false
	PocStage.replay = null
	var devices: Dictionary[int, InputSource] = {}
	var seats := PackedInt32Array()
	for i in seated:
		devices[7 + i] = InputSource.Scripted.new(PackedInt32Array())
		seats.append(7 + i)
	PocStage.seat_devices = seats
	PocStage.seat_characters = []
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	stage.device_sources = devices
	root.add_child(stage)
	return stage


## How many of each kind stand in the crowd, leaving out `but`.
func _standing(stage: PocStage, but: Array[CrowdBody] = []) -> Dictionary:
	var kinds: Dictionary = {}
	for body in stage.crowd.alive():
		if not but.has(body):
			kinds[body.kind.id] = kinds.get(body.kind.id, 0) + 1
	return kinds


## `counts` of a wave's kinds, as `_standing` says them.
func _by_kind(wave: WaveData, counts: Array) -> Dictionary:
	var kinds: Dictionary = {}
	for i in wave.kinds.size():
		kinds[wave.kinds[i].id] = counts[i]
	return kinds


func _test_a_wave_grows_by_kind() -> void:
	var waves: Array[WaveData] = _waves()
	_check(waves.size() == 6, "the level has six waves (%d)" % waves.size())
	for i in waves.size():
		var wave: WaveData = waves[i]
		_check(Array(wave.counts) == WRITTEN[i], "wave %d is written as %s (%s)" % [i + 1, WRITTEN[i], wave.counts])
		var half: WaveData = wave.grown(1.5)
		_check(Array(half.counts) == AT_ONE_AND_A_HALF[i], "wave %d at 1.5 is %s, kind by kind, a half rounding up (%s)" % [i + 1, AT_ONE_AND_A_HALF[i], half.counts])
		var twice: WaveData = wave.grown(2.0)
		_check(Array(twice.counts) == AT_TWO[i], "wave %d at 2 is %s (%s)" % [i + 1, AT_TWO[i], twice.counts])
		_check(half.kinds == wave.kinds and twice.kinds == wave.kinds, "wave %d grown has the same kinds, in the same order" % (i + 1))
		_check(half != wave and twice != wave and Array(wave.counts) == WRITTEN[i], "and the level's own wave %d is left as written" % (i + 1))
		_check(wave.grown(1.0) == wave, "wave %d at 1 is the wave itself" % (i + 1))
	var last: WaveData = waves[5].grown(2.0)
	_check(last.total() == 40, "the largest wave with three players is 40 (%d)" % last.total())
	var counts: Dictionary = {}
	for i in last.total():
		var kind: CrowdKind = last.kind_at(i)
		if kind != null:
			counts[kind.id] = counts.get(kind.id, 0) + 1
	_check(counts == _by_kind(last, AT_TWO[5]), "every body of a grown wave gets its kind, in the grown counts (%s)" % [counts])
	_check(last.kind_at(0).id != last.kind_at(1).id or last.kind_at(1).id != last.kind_at(2).id, "and they are mixed from the start")


func _test_the_factor_is_by_players() -> void:
	_check(PocStage.WAVE_FACTORS == ([1.0, 1.5, 2.0] as Array[float]), "a wave is as written for one player, 1.5 times for two and twice for three (%s)" % [PocStage.WAVE_FACTORS])
	var stage := _stage(PocStage.Mode.MELEE, 1)
	_check(stage.players.size() == 1 and stage.wave_factor() == 1.0, "one player: 1")
	stage.join(PlayerInput.new(2, InputSource.new()))
	_check(stage.wave_factor() == 1.5, "two players: 1.5 (%.2f)" % stage.wave_factor())
	stage.join(PlayerInput.new(3, InputSource.new()))
	_check(stage.wave_factor() == 2.0, "three players: 2 (%.2f)" % stage.wave_factor())
	stage.players[1].state = Fighter.State.DEAD
	stage.players[1].health = 0
	_check(stage.wave_factor() == 2.0, "a player who is down still counts (%.2f)" % stage.wave_factor())
	stage.free()


func _test_one_player_has_each_wave_as_written() -> void:
	var stage := _stage(PocStage.Mode.MELEE, 1)
	var greeters: Array[CrowdBody] = stage.crowd.alive().duplicate()
	stage.tick()
	var waves: Array[WaveData] = _waves()
	_check(_standing(stage, greeters) == _by_kind(waves[0], WRITTEN[0]), "one player: the level's first wave arrives as written (%s)" % [_standing(stage, greeters)])
	for i in waves.size():
		stage.crowd.clear()
		stage._spawn_level_wave(waves[i])
		_check(_standing(stage) == _by_kind(waves[i], WRITTEN[i]), "one player: wave %d is sent as written (%s)" % [i + 1, _standing(stage)])
	stage.free()


func _test_three_players_have_each_wave_twice() -> void:
	var stage := _stage(PocStage.Mode.MELEE, 3)
	_check(stage.players.size() == 3, "three players are in from the first tick (%d)" % stage.players.size())
	var greeters: Array[CrowdBody] = stage.crowd.alive().duplicate()
	stage.tick()
	var waves: Array[WaveData] = _waves()
	_check(_standing(stage, greeters) == _by_kind(waves[0], AT_TWO[0]), "three players: the level's first wave arrives twice as big (%s)" % [_standing(stage, greeters)])
	for i in waves.size():
		stage.crowd.clear()
		stage._spawn_level_wave(waves[i])
		_check(_standing(stage) == _by_kind(waves[i], AT_TWO[i]), "three players: wave %d is sent twice as big (%s)" % [i + 1, _standing(stage)])
	stage.free()
	stage = _stage(PocStage.Mode.MELEE, 2)
	for i in waves.size():
		stage.crowd.clear()
		stage._spawn_level_wave(waves[i])
		_check(_standing(stage) == _by_kind(waves[i], AT_ONE_AND_A_HALF[i]), "two players: wave %d is sent 1.5 times as big (%s)" % [i + 1, _standing(stage)])
	stage.free()


func _test_a_wave_asks_for_no_more_than_the_pool_has_free() -> void:
	var stage := _stage(PocStage.Mode.MELEE, 3)
	var crowd: CrowdDirector = stage.crowd
	var last: WaveData = _waves()[5]
	crowd.clear()
	_check(crowd.capacity == 48 and crowd.free_count() == 48, "the pool holds 48, all free when nobody stands (%d)" % crowd.free_count())
	# The four left of the wave before: 44 free, and the wave of 40 fits.
	for i in 4:
		crowd.spawn(1, 900.0 + 40.0 * i, -1)
	_check(crowd.free_count() == 44, "four standing leave 44 free (%d)" % crowd.free_count())
	stage._spawn_level_wave(last)
	_check(crowd.count() == 44 and crowd.free_count() == 4, "three players, a wave of 40 with 44 free: 40 arrive (%d standing)" % crowd.count())
	# Only 30 free: 30 arrive and nothing more is asked of the pool.
	crowd.clear()
	for i in 18:
		crowd.spawn(1, 900.0 + 40.0 * i, -1)
	var before: Array[CrowdBody] = crowd.alive().duplicate()
	_check(crowd.free_count() == 30, "eighteen standing leave 30 free (%d)" % crowd.free_count())
	stage._spawn_level_wave(last)
	_check(crowd.count() == 48 and crowd.free_count() == 0, "with 30 free: 30 arrive (%d standing)" % crowd.count())
	var sent: Dictionary = _standing(stage, before)
	_check(sent.size() == 4, "and the 30 are still a mix of the wave's four kinds (%s)" % [sent])
	# A full pool: nothing arrives.
	stage._spawn_level_wave(last)
	_check(crowd.count() == 48, "with none free, none arrive (%d standing)" % crowd.count())
	stage.free()


func _test_the_sandbox_wave_and_a_plain_count_do_not_grow() -> void:
	var stage := _stage(PocStage.Mode.SANDBOX, 3)
	_check(stage.players.size() == 3 and stage.wave_factor() == 2.0, "three players in the sandbox")
	stage.crowd.clear()
	stage.debug_key(KEY_F6)
	_check(stage.crowd.count() == 10, "F6 sends its ten, however many play (%d)" % stage.crowd.count())
	stage.crowd.clear()
	stage._spawn_level_wave(10)
	_check(stage.crowd.count() == 10, "a wave that is a plain count is sent as it is (%d)" % stage.crowd.count())
	stage.free()


func _test_the_log_has_what_was_sent() -> void:
	PocStage.log_runs = true
	PocStage.log_folder = _folder.path_join("three")
	PocStage.profile_path = _folder.path_join("three_save/profile.json")
	var stage := _stage(PocStage.Mode.MELEE, 3)
	var run: RunLog = stage.run_log
	if run == null:
		_check(false, "a level has a log")
		stage.free()
		PocStage.log_runs = false
		return
	stage.tick()
	var waves: Array[Dictionary] = _lines(run.path).filter(func(line: Dictionary) -> bool: return line["e"] == "wave")
	_check(waves.size() == 1, "the first tick logs the first wave (%d)" % waves.size())
	if waves.size() == 1:
		_check(waves[0]["wave"] == 1 and waves[0]["of"] == 6 and waves[0]["kinds"] == {"small_fry": 16.0, "fast": 4.0}, "three players: the log's wave line has the grown counts, 16 plain and 4 fast (%s)" % waves[0])
	_check(stage.wave_line() == "Wave 1 of 6", "and the wave is still the first of six (%s)" % stage.wave_line())
	stage.free()
	PocStage.log_folder = _folder.path_join("one")
	PocStage.profile_path = _folder.path_join("one_save/profile.json")
	stage = _stage(PocStage.Mode.MELEE, 1)
	run = stage.run_log
	stage.tick()
	waves = _lines(run.path).filter(func(line: Dictionary) -> bool: return line["e"] == "wave")
	_check(waves.size() == 1 and waves[0]["kinds"] == {"small_fry": 8.0, "fast": 2.0}, "one player: the log's wave line is as before, 8 plain and 2 fast (%s)" % [waves])
	stage.free()
	PocStage.log_runs = false


func _test_a_player_who_joins_changes_the_next_wave() -> void:
	var stage := _stage(PocStage.Mode.MELEE, 1)
	var waves: Array[WaveData] = _waves()
	var greeters: Array[CrowdBody] = stage.crowd.alive().duplicate()
	stage.tick()
	_check(_standing(stage, greeters) == _by_kind(waves[0], WRITTEN[0]), "alone, the first wave is as written (%s)" % [_standing(stage, greeters)])
	var standing: int = stage.crowd.count()
	stage.join(PlayerInput.new(2, InputSource.new()))
	for i in 5:
		stage.tick()
	_check(stage.players.size() == 2 and stage.crowd.count() == standing, "a second player joins: the wave already sent stays as it was (%d standing, %d before)" % [stage.crowd.count(), standing])
	# The wave is beaten; the next comes after the gap, counted for two.
	stage.crowd.clear()
	var t: int = 0
	while stage.crowd.count() == 0 and t < 400:
		stage.tick()
		t += 1
	_check(stage._arenas.waves_sent == 2 and _standing(stage) == _by_kind(waves[1], AT_ONE_AND_A_HALF[1]), "the next wave is 1.5 times as big: 9, 5, 2 and 3 (%s)" % [_standing(stage)])
	stage.free()
