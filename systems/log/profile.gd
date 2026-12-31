class_name Profile
extends RefCounted
## The master log (issue #172, docs/design/2026-12-30-run-log.md): one file that is kept from
## run to run, and the first piece of the savegame. It has the totals of every run, the bests
## of each level, and a line for each of the last runs. A run is added when it ends.
##
## One profile for now: when a new save starts a new one, and whether there are save slots,
## is open, for the team.

## The file format. A file of another version is left alone, not guessed at.
const VERSION: int = 1
const PATH: String = "user://save/profile.json"
## How many runs are listed. The totals and the bests count every run.
const KEEP: int = 200
## A mode whose runs are listed but count in no total and set no best.
const UNCOUNTED: String = "sandbox"
## What the profile being written is called until it takes the old one's place.
const NEW: String = ".new"


## The profile at `path`, with whole numbers as whole numbers. Empty when there is none or
## it cannot be read.
static func read(path: String) -> Dictionary:
	var at: String = _where(path)
	if at == "":
		return {}
	# Parsed this way, a file that is not JSON is an answer, not an error on the console.
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(at)) != OK or not json.data is Dictionary:
		return {}
	return _whole(json.data)


## Adds a run, as RunLog.finish sums it up with `file`, `mode`, `level` and `build` added, and
## writes the profile. `now` is the moment, as text. A file that is there but is not a
## profile of this version is left as it is, and the run is not added.
static func record(path: String, run: Dictionary, now: String) -> Error:
	var profile: Dictionary = {"version": VERSION, "made": now, "changed": now, "totals": {}, "bests": {}, "runs": []}
	if _where(path) != "":
		profile = read(path)
		if profile.get("version") != VERSION or not (profile.get("totals") is Dictionary and profile.get("bests") is Dictionary and profile.get("runs") is Array):
			return ERR_FILE_UNRECOGNIZED
	profile["changed"] = now
	var results: Dictionary = run.get("results", {})
	var hits_taken: int = 0
	for hits: Variant in results.get("hits_taken", []):
		hits_taken += int(hits)
	var mode: String = run.get("mode", "")
	var runs: Array = profile["runs"]
	runs.append({
		"file": run.get("file", ""), "mode": mode, "level": run.get("level", ""), "how": run.get("how", ""),
		"ticks": int(run.get("ticks", 0)), "hits_taken": hits_taken, "best_combo": int(results.get("best_combo", 0)),
		"players": int(run.get("players_most", 1)), "test_key": bool(run.get("test_key", false)), "build": run.get("build", ""),
	})
	while runs.size() > KEEP:
		runs.pop_front()
	if mode != UNCOUNTED:
		_add_totals(_in(profile["totals"], mode), run)
		if not run.get("test_key", false):
			_set_bests(_in(_in(profile["bests"], run.get("level", mode)), str(int(run.get("players_most", 1)))), run, hits_taken)
	return _save(path, profile)


## The file the profile is in: `path`, or the one written beside it when a save was stopped
## after the old profile was taken away and before the new one took its place. "" for none.
static func _where(path: String) -> String:
	if FileAccess.file_exists(path):
		return path
	return path + NEW if FileAccess.file_exists(path + NEW) else ""


static func _in(of: Dictionary, key: String) -> Dictionary:
	if not of.get(key) is Dictionary:
		of[key] = {}
	return of[key]


static func _add_totals(totals: Dictionary, run: Dictionary) -> void:
	totals["runs"] = int(totals.get("runs", 0)) + 1
	var ends: Dictionary = _in(totals, "ends")
	var how: String = run.get("how", "")
	ends[how] = int(ends.get(how, 0)) + 1
	totals["ticks"] = int(totals.get("ticks", 0)) + int(run.get("ticks", 0))
	totals["downs"] = int(totals.get("downs", 0)) + int(run.get("downs", 0))
	var kills: Dictionary = _in(totals, "kills")
	var killed: Dictionary = run.get("kills", {})
	for kind: String in killed:
		kills[kind] = int(kills.get(kind, 0)) + int(killed[kind])


## The best combo counts in any run; the time and the hits taken only in a run that was cleared.
static func _set_bests(bests: Dictionary, run: Dictionary, hits_taken: int) -> void:
	var results: Dictionary = run.get("results", {})
	bests["best_combo"] = maxi(int(bests.get("best_combo", 0)), int(results.get("best_combo", 0)))
	if run.get("how", "") != "clear":
		return
	var ticks: int = int(results.get("ticks", run.get("ticks", 0)))
	bests["ticks"] = mini(int(bests.get("ticks", ticks)), ticks)
	bests["hits_taken"] = mini(int(bests.get("hits_taken", hits_taken)), hits_taken)
	bests["clears"] = int(bests.get("clears", 0)) + 1


## Written beside the profile first, then put in its place: a write that is cut short leaves
## the profile as it was, and a save stopped between the two steps leaves the new one beside,
## where the next read finds it.
static func _save(path: String, profile: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var beside: String = path + NEW
	var file: FileAccess = FileAccess.open(beside, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(profile, "  ", false))
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(beside, path)


## JSON reads every number as a decimal: whole ones are whole again, all the way down.
static func _whole(value: Variant) -> Variant:
	if value is float and value == floorf(value):
		return int(value)
	if value is Dictionary:
		for key: Variant in value:
			value[key] = _whole(value[key])
	elif value is Array:
		for i in (value as Array).size():
			value[i] = _whole(value[i])
	return value
