extends SceneTree
## Checks the two tools for looking at a fight closely (issue #122): the freeze
## and the step of one tick, and the strip that shows each player's inputs as
## the game read them. Neither is part of a recording.
## Run: godot --headless --path . -s tests/tick_step_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"

const L: int = Buttons.LEFT
const R: int = Buttons.RIGHT
const U: int = Buttons.UP
const D: int = Buttons.DOWN
const A: int = Buttons.LIGHT
const B: int = Buttons.HEAVY
const G: int = Buttons.GUARD

var _failures: int = 0


func _initialize() -> void:
	_test_the_strip_counts_what_is_held()
	_test_the_strip_names_what_it_shows()
	_stage_tests()


## The stage needs the tree running for its _ready, so this waits for the first frame.
func _stage_tests() -> void:
	await process_frame
	_test_the_freeze_and_the_step()
	_test_they_are_not_recorded_and_a_replay_takes_them()
	_test_the_stage_shows_the_strip()
	PocStage.replay = null
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _stage(mode: PocStage.Mode, samples: Array = []) -> PocStage:
	PocStage.mode = mode
	PocStage.replay = null
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	stage.players[0].input.source = stage.session.source(1, InputSource.Scripted.new(PackedInt32Array(samples)))
	return stage


func _repeat(mask: int, ticks: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(ticks)
	out.fill(mask)
	return out


func _test_the_strip_counts_what_is_held() -> void:
	var strip := InputStrip.new()
	_check(strip.columns() == 0, "a new strip watches nobody")
	for mask: int in [0, 0, 0, R, R, R | A, R | A, R | A, 0, D]:
		strip.read(0, mask)
	_check(strip.columns() == 1, "reading a player's input gives it a column")
	_check(strip.rows(0) == [[D, 1], [0, 1], [R | A, 3], [R, 2], [0, 3]], "an input held is one row with its ticks, newest first (%s)" % [strip.rows(0)])
	strip.read(2, A)
	_check(strip.columns() == 3 and strip.rows(1).is_empty() and strip.rows(2) == [[A, 1]], "each player has its own column (%s)" % [strip.rows(2)])
	# More rows than it keeps: the oldest go.
	for i in 40:
		strip.read(0, A if i % 2 == 0 else 0)
	_check(strip.rows(0).size() == InputStrip.ROWS and strip.rows(0)[0] == [0, 1] and strip.rows(0)[1] == [A, 1], "it keeps the newest %d rows (%d)" % [InputStrip.ROWS, strip.rows(0).size()])
	for i in 5000:
		strip.read(0, G)
	_check(strip.rows(0)[0] == [G, 5000] and strip.rows(0).size() == InputStrip.ROWS, "a long hold is still one row (%s)" % [strip.rows(0)[0]])
	strip.clear()
	_check(strip.columns() == 0, "and it can be emptied")
	strip.free()


func _test_the_strip_names_what_it_shows() -> void:
	_check(InputStrip.arrow(0) == Vector2i.ZERO and InputStrip.arrow(R) == Vector2i(1, 0) and InputStrip.arrow(L | U) == Vector2i(-1, -1) and InputStrip.arrow(D | R | A) == Vector2i(1, 1), "the stick as it was pushed: right is +x, down is +y on screen")
	_check(InputStrip.arrow(L | R) == Vector2i.ZERO, "left and right together are no direction")
	_check(InputStrip.buttons(R | D) == PackedStringArray(), "directions are not buttons")
	_check(InputStrip.buttons(A | B) == PackedStringArray(["L", "H"]), "light and heavy are L and H (%s)" % [InputStrip.buttons(A | B)])
	_check(InputStrip.buttons(G | Buttons.DODGE | Buttons.JUMP) == PackedStringArray(["G", "D", "J"]), "guard, dash and jump are G, D and J (%s)" % [InputStrip.buttons(G | Buttons.DODGE | Buttons.JUMP)])
	_check(InputStrip.buttons(Buttons.LANE_UP | Buttons.LANE_DOWN) == PackedStringArray(["LU", "LD"]), "the lane changes are LU and LD (%s)" % [InputStrip.buttons(Buttons.LANE_UP | Buttons.LANE_DOWN)])
	# Every button the game has gets a label, and no two share one: a button added later shows up too.
	var seen: Dictionary = {}
	for bit: int in Buttons.NAMES:
		if bit & (L | R | U | D):
			continue
		var names: PackedStringArray = InputStrip.buttons(bit)
		_check(names.size() == 1 and names[0] != "" and not seen.has(names[0]), "the button %s has a label of its own (%s)" % [Buttons.NAMES[bit], names])
		if names.size() == 1:
			seen[names[0]] = true


func _test_the_freeze_and_the_step() -> void:
	var stage: PocStage = _stage(PocStage.Mode.SANDBOX, _repeat(R, 400))
	for i in 10:
		stage._physics_process(1.0 / 60.0)
	_check(stage._tick == 10 and not stage.frozen, "the fight runs")
	var x: float = stage.players[0].x
	stage.debug_key(KEY_P)
	for i in 30:
		stage._physics_process(1.0 / 60.0)
	_check(stage.frozen and stage._tick == 10 and stage.players[0].x == x, "P freezes it: no tick is played (tick %d)" % stage._tick)
	_check("FROZEN" in stage._label.text and "10" in stage._label.text and not stage._pause_label.visible, "the top line says so, with the tick, and the pause menu stays away (%s)" % stage._label.text.get_slice("\n", 0))
	stage.debug_key(KEY_N)
	_check(stage._tick == 11 and stage.players[0].x > x and stage.frozen, "N plays exactly one tick, with what is held on it (tick %d)" % stage._tick)
	for i in 4:
		stage.debug_key(KEY_N)
	for i in 30:
		stage._physics_process(1.0 / 60.0)
	_check(stage._tick == 15, "and one more each time, and no more (tick %d)" % stage._tick)
	_check("15" in stage._label.text, "the tick on the top line follows (%s)" % stage._label.text.get_slice("\n", 0))
	stage.debug_key(KEY_P)
	for i in 5:
		stage._physics_process(1.0 / 60.0)
	_check(not stage.frozen and stage._tick == 20 and "FROZEN" not in stage._label.text, "P again lets it go on (tick %d)" % stage._tick)
	# N while it runs: freezes on the next tick.
	stage.debug_key(KEY_N)
	_check(stage.frozen and stage._tick == 21, "N while the fight runs plays one tick and freezes (tick %d)" % stage._tick)
	# Under the pause menu nothing moves.
	stage.debug_key(KEY_TAB)
	stage.debug_key(KEY_N)
	_check(stage._tick == 21, "with the pause menu up, N plays nothing (tick %d)" % stage._tick)
	stage.debug_key(KEY_TAB)
	stage.debug_key(KEY_P)
	stage._physics_process(1.0 / 60.0)
	_check(stage._tick == 22, "and the fight goes on after both")
	# Starting over leaves the freeze alone but the fight is a fight again.
	stage.debug_key(KEY_P)
	stage.debug_key(KEY_R)
	_check(stage.frozen, "starting over does not unfreeze")
	stage.free()


func _test_they_are_not_recorded_and_a_replay_takes_them() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE, _repeat(R, 60) + _repeat(A, 2) + _repeat(0, 10) + _repeat(R | A, 2) + _repeat(R, 200))
	for i in 100:
		stage._physics_process(1.0 / 60.0)
	stage.debug_key(KEY_H)
	stage.debug_key(KEY_P)
	for i in 20:
		stage._physics_process(1.0 / 60.0)
		stage.debug_key(KEY_N)
	stage.debug_key(KEY_P)
	stage.debug_key(KEY_H)
	for i in 100:
		stage._physics_process(1.0 / 60.0)
	var replay: Replay = stage.recorded()
	stage.free()
	_check(replay.keys.is_empty(), "the freeze, the step and the strip's key are not in a recording (%s)" % [replay.keys])
	_check(replay.ticks == 220 and replay.inputs[1].size() == 220, "the ticks stepped are ticks like the others (%d)" % replay.ticks)
	_check(ReplayRunner.run(replay, root).diverged_at == -1, "and the session replays")
	# While a replay plays, they still work, and the replay still matches.
	PocStage.replay = replay
	stage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	for i in 50:
		stage._physics_process(1.0 / 60.0)
	stage.debug_key(KEY_P)
	stage._physics_process(1.0 / 60.0)
	_check(stage.frozen and stage._tick == 50, "a replay can be frozen")
	_check("FROZEN" in stage._label.text and "REPLAY" in stage._label.text, "the top line says both (%s)" % stage._label.text.get_slice("\n", 0))
	stage.debug_key(KEY_N)
	stage.debug_key(KEY_H)
	_check(stage._tick == 51 and stage.strip.visible, "stepped, and its inputs shown")
	_check(stage.strip.rows(0)[0][0] == R, "the strip shows what the recording holds (%s)" % [stage.strip.rows(0)[0]])
	stage.debug_key(KEY_P)
	for i in 1000:  # bounded: a replay left frozen must fail here, not hang
		if stage.session.over:
			break
		stage._physics_process(1.0 / 60.0)
	_check(stage.session.over and stage.session.diverged_at == -1, "and the replay matches to the end (tick %d of %d)" % [stage._tick, replay.ticks])
	stage.free()


func _test_the_stage_shows_the_strip() -> void:
	var samples: Array = _repeat(0, 5) + _repeat(R, 20) + _repeat(R | A, 3) + _repeat(0, 12)
	var stage: PocStage = _stage(PocStage.Mode.SANDBOX, samples)
	_check(stage.strip != null and not stage.strip.visible, "the strip is there and hidden")
	for i in 40:
		stage.tick()
	_check(stage.strip.rows(0) == [[0, 12], [R | A, 3], [R, 20], [0, 5]], "hidden, it still follows player 1 (%s)" % [stage.strip.rows(0)])
	stage.debug_key(KEY_H)
	_check(stage.strip.visible, "H shows it")
	# A second player joins from the lobby and gets a column.
	stage.lobby.add(2, stage.session.source(2, InputSource.Scripted.new(PackedInt32Array(_repeat(G, 4) + _repeat(L, 8)))))
	for i in 10:
		stage.tick()
	_check(stage.players.size() == 2 and stage.strip.columns() == 2, "a player who joins gets a column (%d)" % stage.strip.columns())
	# The lobby read the first sample, the press that joined; the fighter read the ten after it.
	_check(stage.strip.rows(1) == [[L, 7], [G, 3]], "with what the game read from them since (%s)" % [stage.strip.rows(1)])
	_check(stage.strip.rows(0)[0] == [0, 22], "and player 1's goes on (%s)" % [stage.strip.rows(0)[0]])
	stage.debug_key(KEY_H)
	_check(not stage.strip.visible, "H hides it again")
	_check("P:" in PocStage.PAUSE_HELP and "N:" in PocStage.PAUSE_HELP and "H:" in PocStage.PAUSE_HELP, "the pause menu lists the three keys")
	stage.free()
