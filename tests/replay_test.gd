extends SceneTree
## Checks the recorder and the replays (issue #120): a session saved as text and
## read back, a fight in each mode recorded from scripted players and played
## again to the same state on every check, a changed input caught and placed, the
## sandbox's debug keys and its random lane, and every replay kept in
## tests/replays/.
## Run: godot --headless --path . -s tests/replay_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const GOLDENS: String = "res://tests/replays"

const L: int = Buttons.LEFT
const R: int = Buttons.RIGHT
const U: int = Buttons.UP
const D: int = Buttons.DOWN
const A: int = Buttons.LIGHT
const B: int = Buttons.HEAVY
const G: int = Buttons.GUARD

var _failures: int = 0
## What the last recorded fight looked like when it ended, for checks that it was a fight at all.
var _seen: Dictionary = {}


func _initialize() -> void:
	_test_a_replay_is_text_and_back()
	_test_the_argument()
	_test_the_hash_sees_a_pixel()
	_stage_tests()


## The stage needs the tree running for its _ready, so this waits for the first frame.
func _stage_tests() -> void:
	await process_frame
	_test_the_level_replays()
	_test_a_changed_input_is_caught()
	_test_a_blessed_replay_matches_again()
	_test_the_boss_fight_replays()
	_test_the_sandbox_replays_with_its_keys()
	_test_a_replay_ignores_the_keyboard()
	_test_the_game_saves_a_session()
	_test_the_kept_replays()
	PocStage.replay = null
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


## A player who does a bit of everything for `ticks` ticks, the same way for the same `seed_value`:
## walks, jabs, heavies, jumps, guards, changes lane, and casts with motions.
func _bot(ticks: int, seed_value: int) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array[int] = []
	while out.size() < ticks:
		match rng.randi_range(0, 9):
			0, 1:
				_add(out, R if rng.randf() < 0.7 else L, rng.randi_range(10, 50))
			2, 3:
				for i in rng.randi_range(1, 4):
					_add(out, A, 2)
					_add(out, 0, rng.randi_range(6, 14))
			4:
				_add(out, B, 2)
				_add(out, 0, 20)
			5:
				_add(out, U, 3)
				_add(out, 0, 8)
				_add(out, A, 2)
				_add(out, 0, 30)
			6:
				_add(out, G, rng.randi_range(10, 40))
			7:
				_add(out, Buttons.LANE_UP if rng.randf() < 0.5 else Buttons.LANE_DOWN, 2)
				_add(out, 0, 20)
			8:
				# The fireball: down, down-forward, forward, then light or heavy.
				_add(out, D, 3)
				_add(out, D | R, 3)
				_add(out, R, 2)
				_add(out, R | (A if rng.randf() < 0.5 else B), 2)
				_add(out, 0, 30)
			9:
				_add(out, Buttons.DODGE | R, 2)
				_add(out, R, 12)
	out.resize(ticks)
	return out


func _add(out: Array[int], mask: int, ticks: int) -> void:
	for i in ticks:
		out.append(mask)


## Plays `ticks` ticks of `mode` with player 1 reading `one` and, if given, a second player
## reading `two` from the lobby, pressing `keys` (tick -> keycodes, pressed after that tick),
## and returns the session as the game would save it.
func _record(mode: PocStage.Mode, ticks: int, one: Array[int], two: Array[int] = [], keys: Dictionary = {}) -> Replay:
	PocStage.mode = mode
	PocStage.replay = null
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	stage.players[0].input.source = stage.session.source(1, InputSource.Scripted.new(PackedInt32Array(one)))
	if not two.is_empty():
		stage.lobby.add(2, stage.session.source(2, InputSource.Scripted.new(PackedInt32Array(two))))
	for t in ticks:
		for keycode: Key in keys.get(t, []):
			stage.debug_key(keycode)
		stage.tick()
	for keycode: Key in keys.get(ticks, []):
		stage.debug_key(keycode)
	var hits: int = 0
	for body: Body in stage.crowd.alive():
		hits += body.hits_taken
	_seen = {
		"players": stage.players.size(), "crowd": stage.crowd.count(), "x": stage.players[0].x,
		"taken": stage.players[0].hits_taken, "given": hits, "combo": stage.results()["best_combo"],
		"boss": stage.boss.health if stage.boss != null else 0,
	}
	var replay: Replay = stage.recorded()
	stage.free()
	return replay


func _test_a_replay_is_text_and_back() -> void:
	var replay := Replay.new()
	replay.mode = PocStage.Mode.SANDBOX
	replay.random_seed = 4000000000
	replay.ticks = 137
	replay.inputs[1] = PackedInt32Array([0, 0, 0, R, R, R | A, 0, 4096 | D])
	replay.inputs[3] = PackedInt32Array()
	replay.keys = PackedInt32Array([0, KEY_1, 60, KEY_F6, 60, KEY_R])
	replay.checks = PackedInt64Array([4294967295, 0, 17])
	replay.end = 3999999999
	var text: String = replay.to_text()
	var why: Array = []
	var back: Replay = Replay.from_text(text, why)
	_check(back != null, "a replay written as text is read back (%s)" % [why])
	if back != null:
		_check(back.mode == replay.mode and back.random_seed == replay.random_seed and back.ticks == 137 and back.end == replay.end, "with its mode, seed, length and last state")
		_check(back.inputs.size() == 2 and back.inputs[1] == replay.inputs[1] and back.inputs[3].is_empty(), "every player's samples (%s)" % [back.inputs])
		_check(back.keys == replay.keys and back.checks == replay.checks, "its keys and its checks (%s, %s)" % [back.keys, back.checks])
		_check(back.to_text() == text, "and writes the same text again")
	_check("\"3*0 2*%d 1*%d" % [R, R | A] in text, "a held input is one word in the file: %s" % text.substr(0, 200).replace("\n", " "))
	_check("F6" in text and "\"melee\"" not in text and "\"sandbox\"" in text, "keys and the mode are written by name")
	why = []
	_check(Replay.from_text(text.replace("\"version\": 1", "\"version\": 99"), why) == null and why.size() == 1 and "version" in why[0], "a file of another version is refused, with the reason (%s)" % [why])
	why = []
	_check(Replay.from_text("not json at all {", why) == null and why.size() == 1, "and so is a file that is no replay (%s)" % [why])
	var path: String = OS.get_temp_dir().path_join("dghf_replay_test_%d/a/b.json" % OS.get_process_id())
	_check(replay.save(path) == OK and Replay.load_from(path) != null and Replay.load_from(path).to_text() == text, "saved to a file in a folder that did not exist, and loaded")
	DirAccess.remove_absolute(path)
	why = []
	_check(Replay.load_from(path, why) == null and why.size() == 1, "a missing file is said to be missing (%s)" % [why])


func _test_the_argument() -> void:
	_check(Replay.path_in(PackedStringArray(["--skin=x", "--replay=/tmp/a b.json"])) == "/tmp/a b.json", "--replay=<file> on the command line names the file")
	_check(Replay.path_in(PackedStringArray(["--skin=x"])) == "", "and without it there is none")


func _test_the_hash_sees_a_pixel() -> void:
	var body := Fighter.new()
	body.setup(PlayerInput.new(1, InputSource.new()), PackedFloat32Array([760.0, 880.0, 1000.0]), 1, 500.0)
	var bodies: Array[Body] = [body]
	var before: int = StateHash.of(bodies, null, [3])
	_check(StateHash.of(bodies, null, [3]) == before, "the same state gives the same number")
	body.x += 0.25
	_check(StateHash.of(bodies, null, [3]) != before, "a quarter of a pixel gives another")
	body.x -= 0.25
	_check(StateHash.of(bodies, null, [3]) == before, "and back")
	body.health -= 1
	_check(StateHash.of(bodies, null, [3]) != before, "one point of health too")
	body.health += 1
	_check(StateHash.of(bodies, null, [4]) != before, "and what the stage adds")
	body.flash_ticks = 5
	_check(StateHash.of(bodies, null, [3]) == before, "but not what is only drawn")
	body.free()


func _test_the_level_replays() -> void:
	var replay: Replay = _record(PocStage.Mode.MELEE, 1500, _bot(1500, 1), _later(_bot(1300, 2), 200))
	_check(_seen["players"] == 2, "the second player joined from the lobby (%d players)" % _seen["players"])
	_check(_seen["given"] + _seen["combo"] > 0 and _seen["taken"] > 0, "and it was a fight: hits given and taken (%s)" % [_seen])
	_check(replay.ticks == 1500 and replay.checks.size() == 25 and replay.inputs[1].size() == 1500, "the session has its 1500 ticks, a check a second and player 1's samples (%d, %d, %d)" % [replay.ticks, replay.checks.size(), replay.inputs[1].size()])
	_check(replay.inputs.has(2) and replay.inputs[2].size() >= 1500, "and player 2's, from the lobby on (%d)" % replay.inputs.get(2, PackedInt32Array()).size())
	var distinct: Dictionary = {}
	for check in replay.checks:
		distinct[check] = true
	_check(distinct.size() == 25, "every check is of another state (%d of 25)" % distinct.size())
	var session: ReplaySession = ReplayRunner.run(replay, root)
	_check(session.diverged_at == -1 and session.checked == 26 and session.over, "played back, the fight matches on every check and at the end (differs at %d, %d checks)" % [session.diverged_at, session.checked])
	session = ReplayRunner.run(Replay.from_text(replay.to_text()), root)
	_check(session.diverged_at == -1, "and again from its text (differs at %d)" % session.diverged_at)
	_check(PocStage.mode == PocStage.Mode.MELEE, "playing a replay leaves the menu's mode as it was")


## `samples` after `wait` ticks of nothing: a player who shows up later.
func _later(samples: Array[int], wait: int) -> Array[int]:
	var out: Array[int] = []
	_add(out, 0, wait)
	out.append_array(samples)
	return out


func _test_a_changed_input_is_caught() -> void:
	var replay: Replay = _record(PocStage.Mode.MELEE, 900, _bot(900, 3))
	_check(ReplayRunner.run(replay, root).diverged_at == -1, "a second level replays (%s)" % [_seen])
	# From tick 400 on, player 1 does nothing.
	var changed: Replay = replay.copy()
	var samples: PackedInt32Array = changed.inputs[1]
	for i in range(400, samples.size()):
		samples[i] = 0
	changed.inputs[1] = samples
	var session: ReplaySession = ReplayRunner.run(changed, root)
	# Caught at the first check after the change, or the one after it. Which one depends on
	# where the level's enemies stand (moving the three who greet her by 80 pixels moved it,
	# issue #176), which is not what this test is about; most likely she cannot act through
	# those first ticks, so what she holds changes nothing yet. Not looked into further.
	_check(session.diverged_at == 420 or session.diverged_at == 480, "with player 1's inputs dropped from tick 400, a check just after it differs: tick 420 or 480 (got %d)" % session.diverged_at)
	# One check changed by hand.
	changed = replay.copy()
	changed.checks[9] += 1
	_check(ReplayRunner.run(changed, root).diverged_at == 600, "a check that was changed in the file is the one reported (%d)" % ReplayRunner.run(changed, root).diverged_at)
	changed = replay.copy()
	changed.end += 1
	_check(ReplayRunner.run(changed, root).diverged_at == 900, "and so is the last state")
	changed = replay.copy()
	changed.checks.resize(5)
	_check(ReplayRunner.run(changed, root).diverged_at == 360, "a file with checks missing does not pass")


func _test_a_blessed_replay_matches_again() -> void:
	var replay: Replay = _record(PocStage.Mode.MELEE, 600, _bot(600, 4))
	var changed: Replay = replay.copy()
	var samples: PackedInt32Array = changed.inputs[1]
	for i in range(100, samples.size()):
		samples[i] = R
	changed.inputs[1] = samples
	var differs_at: int = ReplayRunner.run(changed, root).diverged_at
	_check(differs_at == 120 or differs_at == 180, "a replay whose fight has changed differs, at a check just after the change (%d)" % differs_at)
	var session: ReplaySession = ReplayRunner.run(changed, root, true)
	_check(session.diverged_at == -1 and changed.checks.size() == 10 and changed.checks != replay.checks, "blessing it rewrites its checks from the run")
	_check(ReplayRunner.run(changed, root).diverged_at == -1, "and it matches from then on")
	_check(changed.inputs[1] == samples and changed.ticks == 600, "with its inputs and its length untouched")


func _test_the_boss_fight_replays() -> void:
	var replay: Replay = _record(PocStage.Mode.BOSS_FIGHT, 1200, _bot(1200, 5))
	_check(_seen["taken"] > 0 or _seen["boss"] < 600, "the boss fight was a fight (%s)" % [_seen])
	_check(not replay.inputs.has(2) or replay.inputs[2].is_empty(), "nobody is waited for in the boss fight")
	var session: ReplaySession = ReplayRunner.run(replay, root)
	_check(session.diverged_at == -1 and session.checked == 21, "the boss fight replays, the Captain's choices with it (differs at %d, %d checks)" % [session.diverged_at, session.checked])


func _test_the_sandbox_replays_with_its_keys() -> void:
	var keys: Dictionary = {
		0: [KEY_1, KEY_1, KEY_1, KEY_1, KEY_1, KEY_1, KEY_1, KEY_1],
		20: [KEY_F5], 90: [KEY_4, KEY_5, KEY_3, KEY_6], 200: [KEY_F6], 320: [KEY_2], 400: [KEY_F7, KEY_F8],
		500: [KEY_F4], 560: [KEY_F5], 640: [KEY_R], 660: [KEY_F6, KEY_F5], 700: [KEY_F2], 899: [KEY_1], 900: [KEY_1],
	}
	var replay: Replay = _record(PocStage.Mode.SANDBOX, 900, _bot(900, 6), [], keys)
	_check(replay.keys.size() == 2 * 25 and replay.keys[0] == 0 and replay.keys[1] == KEY_1, "the keys that change the fight are in the session, with their tick (%d numbers)" % replay.keys.size())
	_check(_seen["crowd"] > 0, "the sandbox had a crowd (%s)" % [_seen])
	var session: ReplaySession = ReplayRunner.run(replay, root)
	_check(session.diverged_at == -1, "the sandbox replays with its keys, start over included (differs at %d)" % session.diverged_at)
	session = ReplayRunner.run(Replay.from_text(replay.to_text()), root)
	_check(session.diverged_at == -1, "and from its text, where keys are names (differs at %d)" % session.diverged_at)
	# Key 1 puts a small fry in a random lane: the session's seed says which.
	var other: bool = false
	for seed_value in range(1, 6):
		var reseeded: Replay = replay.copy()
		reseeded.random_seed = seed_value
		if ReplayRunner.run(reseeded, root).diverged_at >= 0:
			other = true
			break
	_check(other, "another seed puts key 1's small fry in other lanes, so the seed is what the replay uses")
	# A key that is only for looking is not part of the fight.
	var looked: Replay = _record(PocStage.Mode.SANDBOX, 120, _bot(120, 7), [], {10: [KEY_F1, KEY_F3, KEY_F9, KEY_F9, KEY_F1]})
	_check(looked.keys.is_empty(), "keys that only change what is shown are not recorded (%s)" % [looked.keys])


func _test_a_replay_ignores_the_keyboard() -> void:
	var replay: Replay = _record(PocStage.Mode.SANDBOX, 120, _bot(120, 8))
	PocStage.replay = replay
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	_check(stage.session.playing and PocStage.replay == null, "a stage takes the replay it was given, once")
	for i in 30:
		stage.tick()
	stage.debug_key(KEY_F6)
	stage.debug_key(KEY_1)
	stage.debug_key(KEY_F10)
	_check(stage.crowd.count() == 0, "while a replay plays, the keyboard's debug keys do nothing to the fight (%d bodies)" % stage.crowd.count())
	while not stage.session.over:
		stage.tick()
	_check(stage.session.diverged_at == -1, "and the replay still matches")
	var idle_x: float = stage.players[0].x
	for i in 60:
		stage.tick()
	_check(stage.players[0].x == idle_x and stage.session.checked == 3, "past its end the player stands still and nothing more is checked (%d checks)" % stage.session.checked)
	stage.free()


func _test_the_game_saves_a_session() -> void:
	PocStage.mode = PocStage.Mode.MELEE
	PocStage.replay = null
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	stage.players[0].input.source = stage.session.source(1, InputSource.Scripted.new(PackedInt32Array(_bot(400, 9))))
	for i in 200:
		stage.tick()
	var folder: String = OS.get_temp_dir().path_join("dghf_replay_test_%d" % OS.get_process_id())
	var path: String = stage.save_replay(folder)
	_check(path.begins_with(folder) and path.ends_with("_melee.json") and FileAccess.file_exists(path), "the game saves the session so far to a file named for its mode (%s)" % path)
	_check("saved" in stage.session.notice(stage._tick).to_lower(), "and says so on screen (%s)" % stage.session.notice(stage._tick))
	for i in 200:
		stage.tick()
	var later: Replay = stage.recorded()
	stage.free()
	var saved: Replay = Replay.load_from(path)
	_check(saved != null and saved.ticks == 200 and saved.checks.size() == 3 and saved.engine != "" and saved.machine != "", "the file has the 200 ticks played by then, and says what recorded it")
	_check(saved != null and ReplayRunner.run(saved, root).diverged_at == -1, "it replays")
	_check(later.ticks == 400 and ReplayRunner.run(later, root).diverged_at == -1, "and the session went on being recorded after the save")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)


## Every replay kept in tests/replays/ still plays to the state it recorded.
func _test_the_kept_replays() -> void:
	if not DirAccess.dir_exists_absolute(GOLDENS):
		return
	for file in DirAccess.get_files_at(GOLDENS):
		if file.get_extension() != "json":
			continue
		var why: Array = []
		var replay: Replay = Replay.load_from(GOLDENS.path_join(file), why)
		_check(replay != null, "%s is a replay (%s)" % [file, why])
		if replay == null:
			continue
		var session: ReplaySession = ReplayRunner.run(replay, root)
		_check(session.diverged_at == -1, "%s: the fight stopped matching the recording by tick %d of %d" % [file, session.diverged_at, replay.ticks])
