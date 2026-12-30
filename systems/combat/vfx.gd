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
