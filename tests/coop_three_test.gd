extends SceneTree
## Three players, each on a device of their own and each the next character of the roster,
## play the level from scripted pads (issues #236 to #241): nothing breaks, the fight is the
## same twice over, and what it recorded plays back to the same fight, characters, a late
## joiner and a raise included.
## Run: godot --headless --path . -s tests/coop_three_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const TICKS: int = 2400

var _failures: int = 0


## A player who keeps busy, the same way every run: walks at the fight, swings, guards a
## while, dashes, changes lane and casts, on a rhythm of its own.
class Busy:
	extends InputSource
	var _tick: int = 0
	var _pace: int = 0

	func _init(late: int) -> void:
		_tick = late * 7
		_pace = 11 + late * 2

	func sample(_player: int) -> int:
		_tick += 1
		var beat: int = _tick % 600
		var held: int = Buttons.RIGHT if beat < 330 else Buttons.LEFT
		if beat >= 400 and beat < 470:
			return Buttons.GUARD
		if _tick % 197 == 0:
			return held | Buttons.DODGE
		if _tick % 131 == 0:
			return Buttons.LANE_UP if (_tick / 131) % 2 == 0 else Buttons.LANE_DOWN
		if _tick % 173 == 0:
			return held | Buttons.SPECIAL
		if _tick % 241 == 0:
			return Buttons.DOWN | Buttons.SPECIAL
		if _tick % 89 == 0:
			return held | Buttons.HEAVY
		if _tick % _pace == 0:
			return held | Buttons.LIGHT
		return held if beat % 40 < 26 else 0


func _initialize() -> void:
	_tests()


func _tests() -> void:
	await process_frame
	PocStage.log_runs = false
	var first: Dictionary = _play(3, false)
	var second: Dictionary = _play(3, false)
	_check(first["hashes"] == second["hashes"], "three players as three characters play the same fight twice over")
	var who: Array = first["who"]
	var expected: Array = []
	for i in 3:
		expected.append(Roster.ALL[i % Roster.ALL.size()].id)
	_check(who == expected, "each the next character of the roster (%s)" % [who])
	var replay: Replay = Replay.from_text((first["replay"] as Replay).to_text())
	_check(replay != null and replay.seated == 3, "their session is kept with its three seats")
	if replay != null:
		var session: ReplaySession = ReplayRunner.run(replay, root)
		_check(session.diverged_at == -1 and session.checked > 30, "and plays back to the same fight on every check (differs at %d, %d checks)" % [session.diverged_at, session.checked])
	# Two seated, and a third device that presses a while into the fight.
	var late: Dictionary = _play(2, true)
	_check((late["who"] as Array).size() == 3, "a device that presses during the fight joins (%s)" % [late["who"]])
	replay = Replay.from_text((late["replay"] as Replay).to_text())
	if replay != null:
		var session: ReplaySession = ReplayRunner.run(replay, root)
		_check(session.diverged_at == -1, "and a session with a late joiner plays back to the same fight (differs at %d)" % session.diverged_at)
	PocStage.mode = PocStage.Mode.BOSS_FIGHT
	PocStage.seat_devices = PackedInt32Array()
	PocStage.seat_characters = []
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


## Plays the level with `seated` players from its first tick, and, with `joiner`, one more
## device that presses from tick 300. Returns the fight's hash every 60 ticks, who played
## and what the session recorded.
func _play(seated: int, joiner: bool) -> Dictionary:
	PocStage.mode = PocStage.Mode.MELEE
	PocStage.story = false
	PocStage.replay = null
	var devices: PackedInt32Array = PackedInt32Array()
	var picks: Array[CharacterData] = []
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	stage.frozen = true
	for i in seated:
		devices.append(20 + i)
		picks.append(Roster.ALL[i % Roster.ALL.size()])
		stage.device_sources[20 + i] = Busy.new(i)
	if joiner:
		var samples: PackedInt32Array = PackedInt32Array()
		samples.resize(300)
		var busy := Busy.new(5)
		for i in TICKS - 300:
			samples.append(busy.sample(0))
		stage.device_sources[29] = InputSource.Scripted.new(samples)
	PocStage.seat_devices = devices
	PocStage.seat_characters = picks
	root.add_child(stage)
	var hashes: PackedInt64Array = PackedInt64Array()
	for tick in TICKS:
		stage.tick()
		if tick % 60 == 59:
			hashes.append(stage.state_hash())
	var who: Array = []
	for i in stage.players.size():
		who.append(stage.character_of(i + 1).id)
	var result: Dictionary = {"hashes": hashes, "who": who, "replay": stage.recorded()}
	stage.free()
	return result
