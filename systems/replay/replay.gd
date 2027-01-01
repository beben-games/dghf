class_name Replay
extends RefCounted
## A play session as data (issue #120): where it started, what every player's
## input gave tick after tick, the debug keys pressed, and what the fight looked
## like every second. The fight is deterministic, so that is enough to play it
## again exactly: in a window to watch it, or headless as a test that says on
## which tick the game stopped matching the recording.
##
## Saved as a small JSON file, so it can be attached to an issue and read in a diff.

## The file format. A file of another version is refused, not guessed at.
const VERSION: int = 1
## Ticks between two checks of the fight's state: one a second.
const EVERY: int = 60
## Where a session saved from the game goes: outside the repository.
const FOLDER: String = "user://replays"

const MODES: Array[String] = ["boss_fight", "melee", "sandbox"]

## The stage's mode, as PocStage.Mode.
var mode: int = 0
## The seed of the stage's own random stream (the sandbox's random lane).
var random_seed: int = 0
## How many ticks were played when it was saved.
var ticks: int = 0
## What each player's input gave, by player index, in the order it was asked.
var inputs: Dictionary[int, PackedInt32Array] = {}
## Who each player is (issue #237), by player index, as a character's id. A player it does
## not name is Jeanne, as every player was when the first replays were kept.
var characters: Dictionary[int, String] = {}
## How many players are in the fight from its first tick: those seated on the character
## select. The others join when their input first shows a button.
var seated: int = 1
## The debug keys that change the fight, as pairs: the tick after which the key
## was pressed, then its keycode.
var keys: PackedInt32Array = PackedInt32Array()
## The fight's state on ticks EVERY, 2 x EVERY and so on, as StateHash gives it.
var checks: PackedInt64Array = PackedInt64Array()
## The fight's state when it was saved, after `ticks` ticks and every key.
var end: int = 0
## The engine and the machine it was recorded on. Told, not checked.
var engine: String = ""
var machine: String = ""


func to_text() -> String:
	var players: Dictionary = {}
	for player: int in inputs:
		players[str(player)] = _pack(inputs[player])
	var pressed: Array = []
	for i in range(0, keys.size() - 1, 2):
		pressed.append([keys[i], OS.get_keycode_string(keys[i + 1] as Key)])
	var who: Dictionary = {}
	for player: int in characters:
		who[str(player)] = characters[player]
	var data: Dictionary = {
		"version": VERSION, "engine": engine, "machine": machine,
		"mode": MODES[mode], "seed": random_seed, "ticks": ticks, "every": EVERY,
		"inputs": players, "keys": pressed, "checks": Array(checks), "end": end,
	}
	# Only when they say something: a session of one Jeanne is written as it always was.
	if seated > 1:
		data["seated"] = seated
	if not who.is_empty():
		data["characters"] = who
	return JSON.stringify(data, "\t", false) + "\n"


## The replay `text` describes, or null with the reason in `why` (an array that gets one line).
static func from_text(text: String, why: Array = []) -> Replay:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		why.append("not a replay file: %s" % (json.get_error_message() if json.get_error_message() != "" else "no object in it"))
		return null
	var data: Dictionary = json.data
	if int(data.get("version", 0)) != VERSION:
		why.append("a replay of version %s, and this game reads version %d" % [data.get("version", "none"), VERSION])
		return null
	if int(data.get("every", 0)) != EVERY or not MODES.has(data.get("mode", "")):
		why.append("a replay checked every %s ticks in mode %s: this game checks every %d, in %s" % [data.get("every", "?"), data.get("mode", "?"), EVERY, MODES])
		return null
	var replay := Replay.new()
	replay.engine = str(data.get("engine", ""))
	replay.machine = str(data.get("machine", ""))
	replay.mode = MODES.find(data["mode"])
	replay.random_seed = int(data.get("seed", 0))
	replay.ticks = int(data.get("ticks", 0))
	replay.end = int(data.get("end", 0))
	replay.seated = maxi(int(data.get("seated", 1)), 1)
	var who: Dictionary = data.get("characters", {})
	for player: String in who:
		replay.characters[int(player)] = str(who[player])
	var players: Dictionary = data.get("inputs", {})
	for player: String in players:
		replay.inputs[int(player)] = _unpack(str(players[player]))
	for pair: Array in data.get("keys", []):
		replay.keys.append(int(pair[0]))
		replay.keys.append(OS.find_keycode_from_string(str(pair[1])))
	for check: Variant in data.get("checks", []):
		replay.checks.append(int(check))
	return replay


func save(path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(to_text())
	return OK


static func load_from(path: String, why: Array = []) -> Replay:
	if not FileAccess.file_exists(path):
		why.append("no file at %s" % path)
		return null
	return from_text(FileAccess.get_file_as_string(path), why)


## The file a `--replay=<file>` argument names, or "" for none.
static func path_in(args: PackedStringArray) -> String:
	for arg in args:
		if arg.begins_with("--replay="):
			return arg.trim_prefix("--replay=")
	return ""


## A copy that shares nothing with this one.
func copy() -> Replay:
	return from_text(to_text())


## Samples as runs, "120*0 3*8 1*24": a held stick is one word however long it is held.
static func _pack(samples: PackedInt32Array) -> String:
	var words: PackedStringArray = PackedStringArray()
	var i: int = 0
	while i < samples.size():
		var run: int = 1
		while i + run < samples.size() and samples[i + run] == samples[i]:
			run += 1
		words.append("%d*%d" % [run, samples[i]])
		i += run
	return " ".join(words)


static func _unpack(text: String) -> PackedInt32Array:
	var samples: PackedInt32Array = PackedInt32Array()
	for word in text.split(" ", false):
		var parts: PackedStringArray = word.split("*")
		var mask: int = int(parts[1]) if parts.size() > 1 else int(parts[0])
		for i in (int(parts[0]) if parts.size() > 1 else 1):
			samples.append(mask)
	return samples
