extends SceneTree
## Checks that a build packs the game and nothing else (issue #134). The presets in
## export_presets.cfg export every resource Godot knows, minus `exclude_filter`, so a
## folder nobody listed there ships: the art pipeline's working folders did, with thousands
## of images nobody had reviewed. Every folder at the top of the project must be either one
## of the game's, named in GAME below, or left out by both presets.
## Run: godot --headless --path . -s tests/export_filter_test.gd
## Exits with 1 if any check fails.

const PRESETS: String = "res://export_presets.cfg"

## The folders the running game is made of. A new one is added here on purpose.
const GAME: Array[String] = ["assets", "data", "scenes", "systems"]

## Left out of every build, whether or not this machine has them: most are git-ignored and
## exist only where the work happens, so a fresh clone can't find them by looking.
const NEVER: Array[String] = [
	"art", "reports", "tools", "research_notes", "meetings-raw",
	"local", "builds", "tests", "docs", "scripts",
]

## Reachable from the game or the docs, so they stay in a build (and `tools/*` must not
## take `scenes/tools/` with it).
const KEPT: Array[String] = [
	"scenes/main/main.tscn", "scenes/main/character_select/character_select.tscn", "scenes/tools/skin_select/skin_select.gd",
	"data/characters/jeanne.tres", "data/dialogues/camp_intro.tres", "assets/ui/portraits/jeanne_portrait.png",
	"scenes/tools/move_preview/move_preview.tscn", "scenes/stress_test/stress_test.tscn",
	"assets/sprites/footsoldier/axe/skin.json", "data/enemies/shielded.tres",
	"systems/combat/effects.gd",
]

var _failures: int = 0


func _initialize() -> void:
	var presets := ConfigFile.new()
	_check(presets.load(PRESETS) == OK, "%s loads" % PRESETS)
	var seen: int = 0
	for section: String in presets.get_sections():
		if not presets.has_section_key(section, "exclude_filter"):
			continue
		seen += 1
		var preset: String = presets.get_value(section, "name", section)
		var filters: PackedStringArray = _filters(presets.get_value(section, "exclude_filter", ""))
		for folder: String in NEVER:
			_check(_left_out(folder + "/any/depth/file.png", filters),
					"%s leaves out %s/" % [preset, folder])
		for folder: String in _folders_here():
			if folder in GAME:
				continue
			_check(_left_out(folder + "/any/depth/file.png", filters),
					"%s leaves out %s/, a folder of this machine that is not one of the game's" % [preset, folder])
		for path: String in KEPT:
			_check(not _left_out(path, filters), "%s keeps %s" % [preset, path])
	_check(seen >= 2, "both presets were read (%d)" % seen)
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _filters(text: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for part: String in text.split(","):
		if not part.strip_edges().is_empty():
			out.append(part.strip_edges())
	return out


## The export's own test: a file is left out when its path, with or without res://,
## matches a filter, where * also spans folders.
func _left_out(path: String, filters: PackedStringArray) -> bool:
	for filter: String in filters:
		if path.matchn(filter) or ("res://" + path).matchn(filter):
			return true
	return false


## The folders at the top of the project that an export walks: not the hidden ones, and
## not one with a .gdignore, which Godot skips altogether.
func _folders_here() -> Array[String]:
	var out: Array[String] = []
	for folder: String in DirAccess.get_directories_at("res://"):
		if folder.begins_with(".") or FileAccess.file_exists("res://%s/.gdignore" % folder):
			continue
		out.append(folder)
	return out
