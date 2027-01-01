class_name Vfx
extends RefCounted
## The game's effect sheets by name (issue #63): `assets/vfx/<name>.png` with the
## data file PixelLab's effects generator wrote beside it. A move names its
## projectile's sheet and a hit its impact, so what a spell looks like is data.
## Each sheet is read once and kept; an unknown name is no sheet, without an
## error, and whoever asked draws its fallback.

const FOLDER: String = "res://assets/vfx"

static var _sheets: Dictionary[StringName, EffectSheet] = {}


## The sheet called `name`, or null for no name and for one that is not there.
static func sheet(name: StringName) -> EffectSheet:
	if name == &"":
		return null
	if not _sheets.has(name):
		_sheets[name] = EffectSheet.from_vfx(FOLDER.path_join(String(name)))
	return _sheets[name]


## Every sheet `moves` can show, each once: their projectiles' art, what those send out along
## their lanes, and their hits' impacts.
static func names_of(moves: Array[Move]) -> Array[StringName]:
	var names: Array[StringName] = []
	for move in moves:
		var named: Array[StringName] = [move.projectile_art, move.projectile_lane_art]
		if move.projectile_hit != null:
			named.append(move.projectile_hit.impact_art)
		for box in move.hit_boxes:
			named.append(box.impact_art)
		for name in named:
			if name != &"" and not names.has(name):
				names.append(name)
	return names


## Reads `names` now, so that the first time one is shown costs nothing: the largest sheet
## takes longer than a frame to read.
static func warm(names: Array[StringName]) -> void:
	for name in names:
		sheet(name)


## Whether `name` has been asked for since the start, or since `forget`.
static func is_read(name: StringName) -> bool:
	return _sheets.has(name)


## Drops every kept sheet, so the next ask reads its files again.
static func forget() -> void:
	_sheets.clear()
