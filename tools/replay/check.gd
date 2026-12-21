extends SceneTree
## Plays replay files without a window and says whether the fight still matches
## each recording (issue #120).
## Run: godot --headless --path . -s tools/replay/check.gd -- <file> [<file> ...]
##      ... -- --bless <file>   rewrites the file's checks from this run, for a
##                              recording made before the game was changed on purpose
## Or: scripts/replay.sh --check <file>. Exits with 1 if a fight differs or a file can't be read.


func _initialize() -> void:
	_go()


func _go() -> void:
	await process_frame
	var bless: bool = false
	var files: PackedStringArray = PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg == "--bless":
			bless = true
		else:
			files.append(arg)
	if files.is_empty():
		printerr("No replay file given. Usage: tools/replay/check.gd -- [--bless] <file> ...")
		quit(1)
		return
	var bad: int = 0
	for path in files:
		var why: Array = []
		var replay: Replay = Replay.load_from(path, why)
		if replay == null:
			bad += 1
			print("UNREAD   %s: %s" % [path, why[0] if not why.is_empty() else "?"])
			continue
		var session: ReplaySession = ReplayRunner.run(replay, root, bless)
		var what: String = "%s, %d ticks (%.0f s), recorded with Godot %s on %s" % [Replay.MODES[replay.mode], replay.ticks, replay.ticks / 60.0, replay.engine, replay.machine]
		if bless:
			var failed: Error = replay.save(path)
			if failed != OK:
				bad += 1
			print("%s  %s: %s" % ["BLESSED " if failed == OK else "UNSAVED ", path, what])
		elif session.diverged_at >= 0:
			bad += 1
			print("DIFFERS  %s: the fight stopped matching the recording by tick %d (%.0f s). %s" % [path, session.diverged_at, session.diverged_at / 60.0, what])
		else:
			print("ok       %s: %d checks. %s" % [path, session.checked, what])
	quit(1 if bad > 0 else 0)
