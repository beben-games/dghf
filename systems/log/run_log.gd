class_name RunLog
extends RefCounted
## The log of one run (issue #172, docs/design/2026-12-30-run-log.md): a file with a JSON
## object a line, written as the run goes, so that a play session can be read afterwards
## without asking the player. Each line has `t`, the stage's tick, and `e`, the event's name.
##
## It is told what happened in plain values and knows nothing of the stage or of a body: the
## stage does the telling. It only reads. Nothing in the fight asks it anything, it is not
## part of the fight's state, and a run plays the same with and without it.
##
## Every line is on the disk when it is written, so a run that is quit or that crashes leaves
## what happened up to then: a file without `run_end` is the sign of it. A log that cannot
## be written is no log (`start` gives null), never an error.

## The file format. Raised when a line's meaning changes.
const VERSION: int = 1
## Where a run from the game goes: outside the repository.
const FOLDER: String = "user://runs"
## What is counted for each player, in a stretch and in the run.
const COUNTS: Array[String] = ["hits_taken", "damage_taken", "blocked", "hits", "damage", "kills"]
## The name a hit is counted under when its enemy or its blow cannot be named.
const UNKNOWN: String = "unknown"

var path: String = ""
## The last line is written: the run takes nothing more.
var ended: bool = false
## A test key changed the fight (more enemies, a mana refill): the run sets no best.
var test_key: bool = false

var _file: FileAccess
var _start_tick: int = 0
## The stretch being played: from the last wave to arrive or arena cleared (or the start).
var _stretch_tick: int = 0
var _stretch: Dictionary[int, Dictionary] = {}
var _run: Dictionary[int, Dictionary] = {}
## The players seen, by number: player 1 and the third pad are two players.
var _players_seen: Dictionary[int, bool] = {}
var _kills: Dictionary = {}
## What each player held during the run, by number: {"keyboard": true, "pad": true}.
var _devices: Dictionary[int, Dictionary] = {}
var _tally: Dictionary = {"shields_broken": 0, "guards_broken": 0, "barrels": 0, "pickups": 0, "downs": 0}
## The frames drawn: [frames, seconds, lowest one-second reading or -1] of the stretch and of
## the run, and the second being counted.
var _stretch_frames: Array = [0, 0.0, -1.0]
var _run_frames: Array = [0, 0.0, -1.0]
var _second_frames: int = 0
var _second_time: float = 0.0


## Opens a run's file in `folder`, named `<stamp>_<mode>.jsonl`, and writes its first line:
## the format's version, `tick` (the stage's tick the run starts on) and what `header` says of
## the game, the machine and the mode. Null when the file cannot be written.
static func start(folder: String, stamp: String, tick: int, header: Dictionary) -> RunLog:
	if FileAccess.file_exists(folder) or DirAccess.make_dir_recursive_absolute(folder) != OK:
		return null
	var name: String = "%s_%s" % [stamp, header.get("mode", "run")]
	var at: String = folder.path_join(name + ".jsonl")
	var number: int = 1
	while FileAccess.file_exists(at):
		number += 1
		at = folder.path_join("%s_%d.jsonl" % [name, number])
	var file: FileAccess = FileAccess.open(at, FileAccess.WRITE)
	if file == null:
		return null
	var run := RunLog.new()
	run.path = at
	run._file = file
	run._start_tick = tick
	run._stretch_tick = tick
	var first: Dictionary = {"version": VERSION}
	first.merge(header)
	run._write(tick, "run_start", first)
	return run


## The build's version: what scripts/build.sh wrote beside the game, or "dev" for a game run
## from the project.
static func build_in(folder: String) -> String:
	var at: String = folder.path_join("version.txt")
	if not FileAccess.file_exists(at):
		return "dev"
	var text: String = FileAccess.get_file_as_string(at).strip_edges()
	return text if text != "" else "dev"


## Where a game whose executable is in `beside` keeps its runs (issue #185). A built game
## keeps them in a `runs` folder beside itself, made at once so that it is there to be found;
## one that cannot write there (a read-only folder), one started from the temporary folder,
## and a game run from the project, keep them in the game's own data folder.
static func folder_in(beside: String, built: bool, temp: String = OS.get_temp_dir()) -> String:
	# In the temporary folder, `temp`, the game was started from inside its zip (Windows
	# unpacks the executable alone there) and what it writes beside itself is cleared.
	if not built or _inside(beside, temp):
		return FOLDER
	var runs: String = beside.path_join("runs")
	if not DirAccess.dir_exists_absolute(runs):
		# Asked of the folder itself, which answers without an engine error when it cannot.
		var game: DirAccess = DirAccess.open(beside) if DirAccess.dir_exists_absolute(beside) else null
		if game == null or FileAccess.file_exists(runs) or game.make_dir("runs") != OK:
			return FOLDER
	# A folder that is there is not yet one that takes a file.
	var probe: String = runs.path_join(".write_check")
	var file: FileAccess = FileAccess.open(probe, FileAccess.WRITE)
	if file == null:
		return FOLDER
	file = null  # closes it
	DirAccess.remove_absolute(probe)
	return runs


## Whether `folder` is `of` or under it, however the system spells either.
static func _inside(folder: String, of: String) -> bool:
	var outer: String = _spelled(of)
	return outer != "/" and _spelled(folder).begins_with(outer)


static func _spelled(path: String) -> String:
	return path.replace("\\", "/").simplify_path().trim_suffix("/").to_lower() + "/"


static func folder() -> String:
	return folder_in(OS.get_executable_path().get_base_dir(), OS.has_feature("template"))


## A player's `device` ("keyboard" or "pad") gave a fighter's button during the run. Kept,
## not written: the run's last line names each player's devices.
func used(number: int, device: String) -> void:
	if ended:
		return
	if not _devices.has(number):
		_devices[number] = {}
	_devices[number][device] = true


static func build() -> String:
	return build_in(OS.get_executable_path().get_base_dir())


## The machine, for the frame rates to mean something: the system, the processor, the
## graphics card and the window. No name, no folder, nothing that says whose it is.
static func system() -> Dictionary:
	var window: Vector2i = DisplayServer.window_get_size()
	return {
		"os": OS.get_name(), "os_version": OS.get_version(), "processor": OS.get_processor_name(),
		"cores": OS.get_processor_count(), "graphics": RenderingServer.get_video_adapter_name(),
		"window": [window.x, window.y],
	}


## Where the session's replay goes: beside the log, under the same name.
func replay_path() -> String:
	return path.trim_suffix(".jsonl") + ".replay.json"


## A player is in the fight: at the start, or joining.
func player(tick: int, number: int, device: String, skin: String, character: String = "") -> void:
	_players_seen[number] = true
	var line: Dictionary = {"player": number, "device": device, "skin": skin}
	if character != "":
		line["character"] = character
	_write(tick, "player", line)


## The camera locks in an arena.
func arena(tick: int, number: int, of: int) -> void:
	_write(tick, "arena", {"arena": number, "of": of})


## A wave arrives: which of the level's, its enemies by kind, how many still stood. It closes
## the stretch before it; `players` is each player's {player, health, mana, guard} now.
func wave(tick: int, number: int, of: int, kinds: Dictionary, standing: int, players: Array[Dictionary]) -> void:
	_write(tick, "wave", {"wave": number, "of": of, "kinds": kinds, "standing": standing, "stretch": _close_stretch(tick, players)})


## An arena's last enemy fell. It closes the stretch before it.
func arena_clear(tick: int, number: int, players: Array[Dictionary]) -> void:
	_write(tick, "arena_clear", {"arena": number, "stretch": _close_stretch(tick, players)})


## A test key that changes the fight was pressed.
func key(tick: int, name: String) -> void:
	if ended:
		return
	test_key = true
	_write(tick, "key", {"key": name})


## A hit was settled, `by` a player and `on` a player (0: not a player): it landed for
## `damage`, or it was blocked. Counted, not written: a line a hit would be thousands a run.
## A hit on a player is also counted under what gave it (issue #222): `kind`, the enemy's, and
## `move`, the name of its blow.
func hit(by: int, on: int, landed: bool, damage: int, kind: String = "", move: String = "") -> void:
	if ended:
		return
	if by > 0 and landed:
		_add(by, "hits", 1)
		_add(by, "damage", damage)
	if on > 0:
		if landed:
			_add(on, "hits_taken", 1)
			_add(on, "damage_taken", damage)
		else:
			_add(on, "blocked", 1)
		_took(on, kind, move, landed, damage)


## A player started a move or a spell.
func started(number: int, move: String) -> void:
	if ended:
		return
	for counts: Dictionary in [_counts(_stretch, number), _counts(_run, number)]:
		var moves: Dictionary = counts["moves"]
		moves[move] = int(moves.get(move, 0)) + 1


## An enemy died: the kind it arrived as, what did it, whether it burned, which player's it is.
func kill(tick: int, kind: String, by: String, burned: bool, number: int) -> void:
	if ended:
		return
	_kills[kind] = int(_kills.get(kind, 0)) + 1
	if number > 0:
		_add(number, "kills", 1)
	_write(tick, "kill", {"kind": kind, "by": by, "burned": burned, "player": number})


func shield_broken(tick: int, kind: String, by: String, number: int) -> void:
	_count(tick, "shield_broken", "shields_broken", {"kind": kind, "by": by, "player": number})


## A player's guard broke, to a move of an enemy of that kind.
func guard_broken(tick: int, number: int, kind: String, by: String) -> void:
	_count(tick, "guard_broken", "guards_broken", {"player": number, "kind": kind, "by": by})


## A player went down, to a move of an enemy of that kind, there.
func down(tick: int, number: int, kind: String, by: String, x: float, lane: int) -> void:
	_count(tick, "down", "downs", {"player": number, "kind": kind, "by": by, "x": int(x), "lane": lane})


## A downed player got up (issue #240): raised `by` a player (0: nobody), and `how`: "guard",
## an ally's held guard; "arena", the clear of an arena; "heal", an ally's healing spell.
func raise(tick: int, number: int, by: int, how: String) -> void:
	_write(tick, "raise", {"player": number, "by": by, "how": how})


func barrel(tick: int, number: int) -> void:
	_count(tick, "barrel", "barrels", {"player": number})


func pickup(tick: int, number: int, before: int, after: int) -> void:
	_count(tick, "pickup", "pickups", {"player": number, "before": before, "after": after})


## A frame was drawn, `delta` seconds after the one before.
func frame(delta: float) -> void:
	if ended:
		return
	_second_frames += 1
	_second_time += delta
	var reading: float = -1.0
	if _second_time >= 1.0:
		reading = _second_frames / _second_time
		_second_frames = 0
		_second_time = 0.0
	for frames: Array in [_stretch_frames, _run_frames]:
		frames[0] += 1
		frames[1] += delta
		if reading >= 0.0 and (frames[2] < 0.0 or reading < frames[2]):
			frames[2] = reading


## The run ends: `how` is clear, down, again, menu or quit, `results` the results screen's
## numbers. Writes the last line, which closes the last stretch and adds the run up, and
## hands that summary back for the profile. Nothing is written after it.
func finish(tick: int, how: String, results: Dictionary, players: Array[Dictionary]) -> Dictionary:
	if ended:
		return {}
	var stretch: Dictionary = _close_stretch(tick, players)
	var summary: Dictionary = {"how": how, "test_key": test_key, "ticks": tick - _start_tick, "results": results}
	summary["players"] = _player_lines(_run, players)
	for line: Dictionary in summary["players"]:
		var held: Array = (_devices.get(int(line.get("player", 0)), {}) as Dictionary).keys()
		held.sort()
		line["devices"] = held
	summary["players_most"] = _players_seen.size()
	summary["kills"] = _kills
	summary.merge(_tally)
	_add_frames(summary, _run_frames)
	var last: Dictionary = summary.duplicate()
	last["stretch"] = stretch
	_write(tick, "run_end", last)
	ended = true
	_file = null  # closes it
	return summary


func _count(tick: int, event: String, tally: String, data: Dictionary) -> void:
	if ended:
		return
	_tally[tally] = int(_tally[tally]) + 1
	_write(tick, event, data)


## What a player took, under what gave it: "small_fry.jab" holds the hits that landed, their
## damage, and the ones blocked. A blow nobody can be named for goes under "unknown".
func _took(number: int, kind: String, move: String, landed: bool, damage: int) -> void:
	var from: String = "%s.%s" % [kind if kind != "" else UNKNOWN, move if move != "" else UNKNOWN]
	for counts: Dictionary in [_counts(_stretch, number), _counts(_run, number)]:
		var taken: Dictionary = counts["taken"]
		if not taken.has(from):
			taken[from] = {"hits": 0, "damage": 0, "blocked": 0}
		var entry: Dictionary = taken[from]
		if landed:
			entry["hits"] = int(entry["hits"]) + 1
			entry["damage"] = int(entry["damage"]) + damage
		else:
			entry["blocked"] = int(entry["blocked"]) + 1


func _counts(of: Dictionary[int, Dictionary], number: int) -> Dictionary:
	if not of.has(number):
		var counts: Dictionary = {"moves": {}, "taken": {}}
		for what in COUNTS:
			counts[what] = 0
		of[number] = counts
	return of[number]


func _add(number: int, what: String, amount: int) -> void:
	for counts: Dictionary in [_counts(_stretch, number), _counts(_run, number)]:
		counts[what] = int(counts[what]) + amount


## Each player's line: where they stand now, then what was counted for them.
func _player_lines(of: Dictionary[int, Dictionary], players: Array[Dictionary]) -> Array:
	var lines: Array = []
	for state in players:
		_players_seen[int(state.get("player", 0))] = true
		var line: Dictionary = state.duplicate()
		var counts: Dictionary = _counts(of, int(state.get("player", 0)))
		for what in COUNTS:
			line[what] = counts[what]
		line["moves"] = (counts["moves"] as Dictionary).duplicate()
		line["taken"] = (counts["taken"] as Dictionary).duplicate(true)
		lines.append(line)
	return lines


## The stretch that ends on `tick`, and a new one starts.
func _close_stretch(tick: int, players: Array[Dictionary]) -> Dictionary:
	var stretch: Dictionary = {"ticks": tick - _stretch_tick, "players": _player_lines(_stretch, players)}
	_add_frames(stretch, _stretch_frames)
	_stretch_tick = tick
	_stretch = {}
	_stretch_frames = [0, 0.0, -1.0]
	return stretch


## The frame rate: the frames over their seconds, and the lowest second (the average, when no
## whole second was counted). Nothing when no frame was drawn.
func _add_frames(to: Dictionary, frames: Array) -> void:
	if int(frames[0]) == 0 or float(frames[1]) <= 0.0:
		return
	var average: float = int(frames[0]) / float(frames[1])
	to["fps"] = snappedf(average, 0.1)
	to["fps_low"] = int(frames[2]) if float(frames[2]) >= 0.0 else int(average)


func _write(tick: int, event: String, data: Dictionary) -> void:
	if ended or _file == null:
		return
	var line: Dictionary = {"t": tick, "e": event}
	line.merge(data)
	_file.store_line(JSON.stringify(line, "", false))
	_file.flush()
