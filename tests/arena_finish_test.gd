extends SceneTree
## Checks the finish on an arena's last enemy (issue #224): which blow is one, that the game
## plays it slowly without changing a tick, that it shakes harder, and that a headless run
## (a test, a replay's check) is not slowed.
## Run: godot --headless --path . -s tests/arena_finish_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"

var _failures: int = 0


func _initialize() -> void:
	_stage_tests()


## The stage needs the tree running for its _ready, so this waits for the first frame.
func _stage_tests() -> void:
	await process_frame
	_test_the_last_enemy_of_an_arena_is_a_finish()
	_test_a_finish_plays_the_same_ticks_later()
	_test_the_levels_last_is_longer()
	PocStage.mode = PocStage.Mode.SANDBOX
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _stage() -> PocStage:
	PocStage.mode = PocStage.Mode.MELEE
	PocStage.replay = null
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	stage.players[0].input.source = stage.session.source(1, InputSource.new())
	for i in 3:
		stage._physics_process(1.0 / 60.0)
	return stage


## The locked arena with `standing` plain small fry left in front of the player, and its waves
## all sent or not.
func _leave(stage: PocStage, standing: int, waves_all_sent: bool = true) -> Array[CrowdBody]:
	stage.crowd.clear()
	stage._arenas.waves_sent = stage._arenas.wave_count() if waves_all_sent else 1
	var left: Array[CrowdBody] = []
	for i in standing:
		left.append(stage.crowd.spawn(stage.players[0].lane, stage.players[0].x + 300.0 + 80.0 * i, -1))
	return left


func _kill(stage: PocStage, body: CrowdBody) -> void:
	var blow: HitBox = (load("res://data/moves/poc/heavy.tres") as Move).hit_boxes[0]
	body.health = 1
	stage._combat._land(body, blow, 1, body.position, stage.players[0], &"heavy")


func _test_the_last_enemy_of_an_arena_is_a_finish() -> void:
	var stage: PocStage = _stage()
	_check(stage._arenas.locked and stage._arenas.wave_count() >= 2, "(the first arena is locked, and has more than one wave)")
	_check(not stage.finish_slows, "a headless run is not slowed: a test steps the stage a call a tick")
	# With a wave still to come, the last man standing is not the arena's last.
	var men: Array[CrowdBody] = _leave(stage, 1, false)
	_kill(stage, men[0])
	_check(men[0].is_dying() and stage.finishes == 0, "with a wave still to come, the last man standing is no finish")
	# With every wave sent: not while another stands, then on the last.
	men = _leave(stage, 2)
	_kill(stage, men[0])
	_check(stage.finishes == 0, "nor is a man who falls while another stands")
	var barrel: Prop = null
	for prop in stage.props.alive():
		if prop.is_barrel():
			barrel = prop
			break
	if barrel != null:
		barrel.hits_left = 1
		stage._combat._land(barrel, (load("res://data/moves/poc/heavy.tres") as Move).hit_boxes[0], 1, barrel.position, stage.players[0], &"heavy")
		_check(stage.finishes == 0, "nor a barrel broken")
	_kill(stage, men[1])
	_check(stage.finishes == 1, "the blow that fells the last one, the other already falling, is the finish (%d)" % stage.finishes)
	stage._combat._land(men[1], (load("res://data/moves/poc/heavy.tres") as Move).hit_boxes[0], 1, men[1].position, stage.players[0], &"heavy")
	_check(stage.finishes == 1, "once: a blow on a man already falling is not another")
	# It shakes harder than the blow itself does.
	stage._physics_process(1.0 / 60.0)
	var blow_shake: float = (load("res://data/moves/poc/heavy.tres") as Move).hit_boxes[0].shake
	_check(stage._shake >= PocStage.FINISH_SHAKE * 0.79 and PocStage.FINISH_SHAKE > blow_shake and stage.camera.offset != Vector2.ZERO, "and shakes the screen harder than a heavy does (%.1f against %.1f)" % [stage._shake, blow_shake])
	stage.free()


## Slowed, the game plays one tick every few frames for a moment, and the ticks are the ones it
## would have played: two stages given the same blows end on the same state, one slowed.
func _test_a_finish_plays_the_same_ticks_later() -> void:
	var slowed: PocStage = _stage()
	var plain: PocStage = _stage()
	slowed.finish_slows = true
	for stage: PocStage in [slowed, plain]:
		var men: Array[CrowdBody] = _leave(stage, 1)
		_kill(stage, men[0])
	_check(slowed._finish_frames == PocStage.FINISH_FRAMES and plain._finish_frames == 0, "the first arena's finish lasts %d frames (%d)" % [PocStage.FINISH_FRAMES, slowed._finish_frames])
	var before: int = slowed._tick
	for i in PocStage.FINISH_FRAMES:
		slowed._physics_process(1.0 / 60.0)
	var played: int = slowed._tick - before
	_check(played == PocStage.FINISH_FRAMES / PocStage.FINISH_EVERY, "during it one frame in %d plays a tick (%d ticks in %d frames)" % [PocStage.FINISH_EVERY, played, PocStage.FINISH_FRAMES])
	before = slowed._tick
	for i in 10:
		slowed._physics_process(1.0 / 60.0)
	_check(slowed._tick - before == 10, "and after it every frame does again")
	for i in played + 10:
		plain._physics_process(1.0 / 60.0)
	# The man's flight and fall are in those ticks. A whole fight played through a finish is what
	# the kept replays check (tests/replays/): this is the small case.
	_check(plain.state_hash() == slowed.state_hash(), "after as many ticks, the stage that was slowed and the one that was not are in the same state")
	# Paused, nothing is played and nothing is used up.
	var men: Array[CrowdBody] = _leave(slowed, 1)
	slowed._arenas.locked = true
	_kill(slowed, men[0])
	var frames: int = slowed._finish_frames
	slowed.frozen = true
	for i in 5:
		slowed._physics_process(1.0 / 60.0)
	_check(frames > 0 and slowed._finish_frames == frames, "a frozen fight keeps its finish for when it goes on (%d)" % slowed._finish_frames)
	slowed.frozen = false
	slowed.debug_key(KEY_R)
	_check(slowed.finishes == 0 and slowed._finish_frames == 0 and slowed._finish_shake == 0.0, "starting over forgets a finish under way (%d frames left)" % slowed._finish_frames)
	var before_r: int = slowed._tick
	for i in 6:
		slowed._physics_process(1.0 / 60.0)
	_check(slowed._tick - before_r == 6, "and the level started again plays a tick a frame")
	slowed.free()
	plain.free()


func _test_the_levels_last_is_longer() -> void:
	var stage: PocStage = _stage()
	stage.finish_slows = true
	stage._arenas.index = stage._arenas.arenas.size() - 1
	var men: Array[CrowdBody] = _leave(stage, 1)
	_kill(stage, men[0])
	_check(stage._finish_frames == PocStage.LEVEL_FINISH_FRAMES and PocStage.LEVEL_FINISH_FRAMES > PocStage.FINISH_FRAMES, "the last arena's finish is the level's, and longer (%d)" % stage._finish_frames)
	stage.free()
