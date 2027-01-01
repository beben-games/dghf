extends SceneTree
## Benchmark of the stage as it is drawn (issue #139): the real stage of the
## sandbox, with its camp, its fighter and a full crowd fighting back, in a
## window. Each frame plays one tick of the stage and draws it, with vertical
## sync off, so a frame's time is what one tick of the game costs to play and
## draw: compare it with the 16.7 ms a tick has. crowd_draw_bench.gd measures
## the crowd alone, without a stage.
##
## Run: godot --path . -s scenes/stress_test/stage_draw_bench.gd -- 0 48
## After the "--": the body counts to measure (0 and 48, the crowd's pool, when
## left out),
## --plain for the stage without the camp's art: the flat ground and sky it
## falls back to, for comparison,
## --frames=N for how many frames are measured (600), after 120 of warm-up,
## --players=N for that many players (1 to 3, issue #237), each the next
## character of the roster, each swinging and casting on their own.
##
## The players stand in the middle of the first screen and can't die; the small
## fry come at them from both sides and every one that dies is replaced.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const TICK_BUDGET_MS: float = 1000.0 / 60.0
const WARM_UP: int = 120
const DEFAULT_COUNTS: Array[int] = [0, 48]

var _counts: Array[int] = []
var _frames: int = 600
var _plain: bool = false
var _players: int = 1
var _kinds: Array[CrowdKind] = []

var _run: int = -1
var _frame: int = 0
var _last_usec: int = 0
var _frame_usec: int = 0
var _worst_usec: int = 0
var _logic_usec: int = 0
var _draw_calls: int = 0
var _spawned: int = 0
var _stage: PocStage
## Whether the stage, once it is ready, was set up for the run.
var _prepared: bool = false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--plain":
			_plain = true
		elif arg.begins_with("--players="):
			_players = clampi(arg.trim_prefix("--players=").to_int(), 1, PocStage.MAX_PLAYERS)
		elif arg.begins_with("--frames="):
			_frames = maxi(arg.trim_prefix("--frames=").to_int(), 1)
		elif arg.is_valid_int():
			_counts.append(arg.to_int())
	if _counts.is_empty():
		_counts = DEFAULT_COUNTS
	for id: String in ["small_fry", "shielded", "fast", "thrower"]:
		_kinds.append(load("res://data/enemies/%s.tres" % id))
	if _plain:
		CampArt.tiles = ""
		CampArt.backgrounds = ""
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("The stage's drawing benchmark: %d frames a run, %d player%s, %s, %s, %s" % [
		_frames, _players, "" if _players == 1 else "s", "the plain ground and sky" if _plain else "the camp's art", OS.get_processor_name(), RenderingServer.get_video_adapter_name(),
	])
	print("bodies | frames a second | frame ms | worst frame ms | of a tick | logic ms | draw calls")
	_next_run()


func _process(_delta: float) -> bool:
	if _stage == null or not _stage.is_node_ready():
		return false
	if not _prepared:
		_prepared = true
		for player in _stage.players:
			player.max_health = 0  # they can't die, so the fight lasts
		_stage.debug_key(KEY_F5)  # the crowd fights back
	var now: int = Time.get_ticks_usec()
	if _frame > WARM_UP:
		_frame_usec += now - _last_usec
		_worst_usec = maxi(_worst_usec, now - _last_usec)
	_last_usec = now
	_frame += 1
	if _frame > WARM_UP + _frames:
		_report()
		_next_run()
		return false
	_stage.tick()
	while _stage.crowd.count() < _counts[_run] and _spawn() != null:
		pass
	if _frame > WARM_UP:
		_logic_usec += Time.get_ticks_usec() - now
		_draw_calls = maxi(_draw_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	return false


## A body walking in from one side of the first screen or the other, in the next lane and of the next kind.
func _spawn() -> CrowdBody:
	_spawned += 1
	var from_left: bool = _spawned % 2 == 0
	var x: float = 20.0 + 37.0 * (_spawned % 23) if from_left else 1900.0 - 37.0 * (_spawned % 23)
	return _stage.crowd.spawn(_spawned % 3, x, 1 if from_left else -1, _kinds[_spawned % _kinds.size()])


func _report() -> void:
	var frame_ms: float = _frame_usec / 1000.0 / _frames
	print("%d | %.0f | %.2f | %.2f | %.0f%% | %.2f | %d" % [
		_counts[_run], 1000.0 / frame_ms, frame_ms, _worst_usec / 1000.0, frame_ms / TICK_BUDGET_MS * 100.0,
		_logic_usec / 1000.0 / _frames, _draw_calls,
	])


## Frees the last stage and builds the next, or quits after the last count.
func _next_run() -> void:
	if _stage != null:
		_stage.queue_free()
		_stage = null
	_run += 1
	if _run >= _counts.size():
		quit(0)
		return
	_frame = 0
	_frame_usec = 0
	_worst_usec = 0
	_logic_usec = 0
	_draw_calls = 0
	_spawned = 0
	PocStage.mode = PocStage.Mode.SANDBOX
	PocStage.replay = null
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	# The bench plays the ticks itself, one a frame.
	stage.frozen = true
	if _players > 1:
		# Made-up devices, one a player, each the next character of the roster.
		var devices: PackedInt32Array = PackedInt32Array()
		var who: Array[CharacterData] = []
		for i in _players:
			devices.append(90 + i)
			who.append(Roster.ALL[i % Roster.ALL.size()])
			stage.device_sources[90 + i] = Busy.new(i)
		PocStage.seat_devices = devices
		PocStage.seat_characters = who
	root.add_child(stage)
	_stage = stage
	_prepared = false


## A player who keeps busy: a light attack every 14 ticks, a heavy every 90 and a Special
## every 150, each player a few ticks after the one before.
class Busy:
	extends InputSource
	var _tick: int = 0

	func _init(late: int) -> void:
		_tick = late * 5

	func sample(_player: int) -> int:
		_tick += 1
		if _tick % 150 == 0:
			return Buttons.SPECIAL
		if _tick % 90 == 0:
			return Buttons.HEAVY
		return Buttons.LIGHT if _tick % 14 == 0 else 0
