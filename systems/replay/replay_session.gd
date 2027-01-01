class_name ReplaySession
extends RefCounted
## What a stage keeps for its session (issue #120): it records a Replay as the
## fight goes, or plays one back and checks the fight against it. The stage
## asks it for every player's input source, tells it each tick, and gives it two
## ways back in: `state`, which returns the fight's StateHash, and `press`,
## which presses a debug key.

## The session as recorded, or the replay being played.
var replay: Replay
var playing: bool = false
## Playing with this set rewrites the replay's checks from this run in place of
## checking them: for a recording made before the game was changed on purpose.
var bless: bool = false
## Playing: the tick of the first check that differed, or -1 while all agree.
var diverged_at: int = -1
## Playing: how many checks were made, the last one included.
var checked: int = 0
## Playing: true once the last recorded tick was played.
var over: bool = false

var state: Callable
var press: Callable

var _tapes: Dictionary[int, Array] = {}  # player -> the Taped sources made for it, oldest first
var _next_key: int = 0
var _notice: String = ""
var _notice_until: int = 0


## A session that records, in `mode` with `random_seed`.
static func recording(mode: int, random_seed: int) -> ReplaySession:
	var session := ReplaySession.new()
	session.replay = Replay.new()
	session.replay.mode = mode
	session.replay.random_seed = random_seed
	return session


## A session that plays `recorded` back.
static func playback(recorded: Replay, rewrite: bool = false) -> ReplaySession:
	var session := ReplaySession.new()
	session.replay = recorded
	session.playing = true
	session.bless = rewrite
	if rewrite:
		recorded.checks = PackedInt64Array()
	return session


## The source player `player` reads: `live` with everything it gives kept, or
## the recorded samples when playing.
func source(player: int, live: InputSource) -> InputSource:
	if playing:
		return InputSource.Scripted.new(replay.inputs.get(player, PackedInt32Array()))
	var taped := Taped.new(live)
	if not _tapes.has(player):
		_tapes[player] = []
	_tapes[player].append(taped)
	return taped


## Recording: a debug key that changes the fight was pressed after tick `tick`.
func key(tick: int, keycode: int) -> void:
	if not playing:
		replay.keys.append(tick)
		replay.keys.append(keycode)


## Before tick `tick + 1` is played: presses the keys recorded after tick `tick`.
func before_tick(tick: int) -> void:
	if not playing:
		return
	while _next_key < replay.keys.size() and replay.keys[_next_key] <= tick:
		press.call(replay.keys[_next_key + 1])
		_next_key += 2


## After tick `tick` was played: the check that is due, kept or compared.
func after_tick(tick: int) -> void:
	if playing and over:
		return
	if tick % Replay.EVERY == 0:
		var now: int = state.call()
		if not playing or bless:
			replay.checks.append(now)
		else:
			@warning_ignore("integer_division")
			var at: int = tick / Replay.EVERY - 1
			checked += 1
			if diverged_at < 0 and (at >= replay.checks.size() or replay.checks[at] != now):
				_differs(tick)
	if playing and tick >= replay.ticks:
		before_tick(tick)  # the keys pressed after the last tick
		var last: int = state.call()
		over = true
		checked += 1
		if bless:
			replay.end = last
		elif diverged_at < 0 and last != replay.end:
			_differs(tick)
		if diverged_at < 0:
			say("REPLAY OVER: the fight matched the recording on all %d checks" % checked, tick, 1 << 30)


func _differs(tick: int) -> void:
	diverged_at = tick
	say("REPLAY: the fight stopped matching the recording by tick %d" % tick, tick, 1 << 30)


## Recording: the session so far, after `tick` ticks. The session goes on.
func so_far(tick: int) -> Replay:
	var out := Replay.new()
	out.mode = replay.mode
	out.random_seed = replay.random_seed
	out.ticks = tick
	out.characters = replay.characters.duplicate()
	out.seated = replay.seated
	out.keys = replay.keys.duplicate()
	out.checks = replay.checks.duplicate()
	out.end = state.call()
	out.engine = Engine.get_version_info()["string"]
	out.machine = "%s %s" % [OS.get_name(), Engine.get_architecture_name()]
	for player: int in _tapes:
		var samples: PackedInt32Array = PackedInt32Array()
		for taped: Taped in _tapes[player]:
			samples.append_array(taped.samples)
		out.inputs[player] = samples
	return out


## A line for the stage to show until tick `tick + ticks`.
func say(what: String, tick: int, ticks: int = 300) -> void:
	_notice = what
	_notice_until = tick + ticks


## What to show on tick `tick`: the last line said, or "REPLAY" while one plays, or "".
func notice(tick: int) -> String:
	if _notice != "" and tick < _notice_until:
		return _notice
	return "REPLAY, tick %d of %d" % [tick, replay.ticks] if playing else ""


## A source that keeps what another one gives.
class Taped:
	extends InputSource

	var live: InputSource
	var samples: PackedInt32Array = PackedInt32Array()

	func _init(live_source: InputSource) -> void:
		live = live_source

	func sample(player: int) -> int:
		var mask: int = live.sample(player)
		samples.append(mask)
		return mask
