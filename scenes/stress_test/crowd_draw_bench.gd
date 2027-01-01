extends SceneTree
## Benchmark of the crowd as it is drawn (issue #132): the real CrowdDirector with its
## renderers, Combat and Projectiles, in a window, with N small fry on a stage one
## screen wide so every body is on screen. Each frame plays one tick of the fight and
## redraws the crowd, with vertical sync off, so a frame's time is what one tick of the
## game costs to play and draw: compare it with the 16.7 ms a tick has.
##
## Run: godot --path . -s scenes/stress_test/crowd_draw_bench.gd -- 48 100 200 500
## After the "--": the body counts to measure (48, 100, 200 and 500 when left out),
## --figures to draw every body as the plain figure (no sheets), for comparison,
## --mixed for all four kinds as the game draws them today, some from a sheet and some as
## plain figures, --broken to add to them the men whose shield is already broken (issue #167),
## --taunt for a knight who holds a guard that taunts in place of swinging, so every body
## wears the taunt's mark (issue #63), --taunt=bare for the same fight with no mark drawn, to
## compare, --frames=N for how many frames are measured (600), after 120 of warm-up.
##
## One knight stands in the middle and swings (drawn by nothing: only the crowd is
## measured); the shielded and the plain small fry walk in from both sides, and every
## body that dies is replaced. Outside --mixed both wear the footsoldier's sheet here,
## whoever wears it in the game, so the run measures a crowd drawn from one sheet. The
## logic alone is crowd_director_bench.gd's job.

const LANES: PackedFloat32Array = [900.0, 950.0, 1000.0]
const SCALES: PackedFloat32Array = [0.8, 1.0, 1.2]
const STAGE: Vector2 = Vector2(0.0, 1920.0)
const TICK_BUDGET_MS: float = 1000.0 / 60.0
const WARM_UP: int = 120
const DEFAULT_COUNTS: Array[int] = [48, 100, 200, 500]
const SHEET: String = "res://assets/sprites/footsoldier/axe"

var _counts: Array[int] = []
var _frames: int = 600
var _figures: bool = false
var _mixed: bool = false
var _broken: bool = false
var _taunt: bool = false
var _mark: bool = false
var _kinds: Array[CrowdKind] = []

var _run: int = -1
var _frame: int = 0
var _last_usec: int = 0
var _frame_usec: int = 0
var _worst_usec: int = 0
var _logic_usec: int = 0
var _draw_calls: int = 0
var _spawned: int = 0

var _player: Fighter
var _crowd: CrowdDirector
var _projectiles: Projectiles
var _combat: Combat
var _bodies: Array[Body] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--figures":
			_figures = true
		elif arg == "--mixed":
			_mixed = true
		elif arg == "--broken":
			_broken = true
		elif arg == "--taunt" or arg == "--taunt=bare":
			_taunt = true
			_mark = arg == "--taunt"
		elif arg.begins_with("--frames="):
			_frames = maxi(arg.trim_prefix("--frames=").to_int(), 1)
		elif arg.is_valid_int():
			_counts.append(arg.to_int())
	if _counts.is_empty():
		_counts = DEFAULT_COUNTS
	var paths: Array[String] = ["res://data/enemies/small_fry.tres", "res://data/enemies/shielded.tres"]
	if _mixed:
		paths.append_array(["res://data/enemies/fast.tres", "res://data/enemies/thrower.tres"])
	for path: String in paths:
		var kind: CrowdKind = load(path)
		if not _mixed:
			kind = kind.duplicate()
			kind.skin = "" if _figures else SHEET
		_kinds.append(kind)
		if _mixed and _broken and kind.broken != null:
			_kinds.append(kind.broken)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("The crowd's drawing benchmark: %d frames a run, %s%s, %s, %s" % [
		_frames, ("a taunting guard with its mark on every body, " if _mark else "a taunting guard and no mark, ") if _taunt else "", "plain figures" if _figures else (("the four kinds and the broken shields, mixed" if _broken else "the four kinds, mixed") if _mixed else "sheets"), OS.get_processor_name(), RenderingServer.get_video_adapter_name(),
	])
	print("bodies | frames a second | frame ms | worst frame ms | of a tick | logic ms | draw calls")
	_next_run()


func _process(_delta: float) -> bool:
	if _crowd == null:
		return false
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
	_tick()
	if _frame > WARM_UP:
		_logic_usec += Time.get_ticks_usec() - now
		_draw_calls = maxi(_draw_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	for renderer in _crowd.renderers:
		renderer.queue_redraw()
		(renderer.get_child(0) as CanvasItem).queue_redraw()
	return false


## One tick of the fight, as the stage plays it, with the dead replaced.
func _tick() -> void:
	_player.tick()
	_crowd.tick()
	_bodies.clear()
	_bodies.append(_player)
	_bodies.append_array(_crowd.alive())
	_combat.fighters = _bodies
	_projectiles.tick(_bodies)
	_combat.resolve()
	while _crowd.count() < _counts[_run] and _spawn() != null:
		pass


## A body walking in from one side or the other, in the next lane and of the next kind.
func _spawn() -> CrowdBody:
	_spawned += 1
	var from_left: bool = _spawned % 2 == 0
	var x: float = 20.0 + 37.0 * (_spawned % 23) if from_left else 1900.0 - 37.0 * (_spawned % 23)
	return _crowd.spawn(_spawned % 3, x, 1 if from_left else -1, _kinds[_spawned % _kinds.size()])


func _report() -> void:
	var frame_ms: float = _frame_usec / 1000.0 / _frames
	print("%d | %.0f | %.2f | %.2f | %.0f%% | %.2f | %d" % [
		_counts[_run], 1000.0 / frame_ms, frame_ms, _worst_usec / 1000.0, frame_ms / TICK_BUDGET_MS * 100.0,
		_logic_usec / 1000.0 / _frames, _draw_calls,
	])


## Clears the last fight and sets up the next count, or quits after the last.
func _next_run() -> void:
	if _crowd != null:
		_crowd.queue_free()
		_player.free()
		_projectiles.free()
		_crowd = null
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
	var n: int = _counts[_run]
	_projectiles = Projectiles.new()
	_projectiles.bounds = STAGE
	_combat = Combat.new()
	_combat.projectiles = _projectiles
	_player = Fighter.new()
	_player.max_health = 0  # it can't die, so the fight lasts
	_player.bounds = Vector2(120.0, 1800.0)
	_player.moves = [load("res://data/moves/poc/light.tres"), load("res://data/moves/poc/heavy.tres")]
	_player.projectiles = _projectiles
	var samples := PackedInt32Array()
	samples.resize(WARM_UP + _frames + 2)
	for i in samples.size():
		samples[i] = Buttons.LIGHT if i % 20 == 0 else (Buttons.HEAVY if i % 47 == 0 else 0)
		if _taunt:
			samples[i] = Buttons.GUARD
	_player.setup(PlayerInput.new(1, InputSource.Scripted.new(samples)), LANES, 1, 960.0)
	_player.set_lanes(LANES, SCALES)
	_player.taunts = _taunt
	var crowd := CrowdDirector.new()
	crowd.capacity = n
	crowd.taunt_mark = Vfx.sheet(&"jeanne_taunt_mark") if _mark else null
	crowd.setup(LANES, SCALES, STAGE)
	crowd.targets = [_player]
	crowd.projectiles = _projectiles
	root.add_child(crowd)
	_crowd = crowd
	for i in n:
		_spawn()
