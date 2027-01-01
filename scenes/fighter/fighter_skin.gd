class_name FighterSkin
extends RefCounted
## A fighter's art: one sprite sheet of equal cells and a skin.json that names
## the animations. Loaded from a folder at run time, so art can be swapped by
## replacing files. The format is described in docs/design/2026-10-04-poc-1080p-player.md.

var texture: Texture2D
var cell: Vector2 = Vector2.ZERO
## The point of a cell that sits on the fighter's position: the feet.
var feet: Vector2 = Vector2.ZERO
var columns: int = 1
var faces_left: bool = false
## name -> {"frames": Array of cell numbers, "ticks": ticks per frame, "loop": bool}
## An attack may add "effect": {"name": one of `effects`, "from": the index in "frames" it starts
## on, "at": where its anchor goes, relative to the feet, for the way the sheet faces} (issue #104),
## and "follow": true for one that goes with the fighter while the swing lasts: a blade's trail.
var animations: Dictionary = {}
## name -> the sheet of a one-shot effect this skin plays over an animation.
var effects: Dictionary[String, EffectSheet] = {}

## The skins asked for through `shared`, by folder. A folder with no skin is kept too, as null.
static var _shared: Dictionary[String, FighterSkin] = {}


## The skin in `folder`, loaded the first time and the same one after that: what many bodies
## of one kind draw from (issue #132). Null for no folder, or a folder with no readable skin.
static func shared(folder: String) -> FighterSkin:
	if folder.is_empty():
		return null
	if not _shared.has(folder):
		_shared[folder] = load_from(folder)
		if _shared[folder] == null:
			push_warning("No skin in %s: the plain figure is drawn." % folder)
	return _shared[folder]


## A sheet as a texture. A PNG that is there as a file is read as it is now: a sheet baked
## again shows at the next run without waiting for Godot to import it, and a folder hidden
## from the importer, or beside a built game, works the same way. A built game has no PNG
## for the project's own art, only what the importer made of it, so that is loaded when
## there is no file. Null if neither works.
static func load_texture(path: String) -> Texture2D:
	if FileAccess.file_exists(path):
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			return ImageTexture.create_from_image(image)
	if path.begins_with("res://") and ResourceLoader.exists(path, "Texture2D"):
		return load(path) as Texture2D
	return null


## Returns null if the folder has no skin, or the skin can't be read.
static func load_from(folder: String) -> FighterSkin:
	var json_path: String = folder.path_join("skin.json")
	if not FileAccess.file_exists(json_path):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if not data is Dictionary:
		push_warning("Skin %s: skin.json is not valid." % folder)
		return null
	var sheet_texture: Texture2D = load_texture(folder.path_join(data.get("sheet", "sheet.png")))
	if sheet_texture == null:
		push_warning("Skin %s: the sheet can't be read." % folder)
		return null
	var skin := FighterSkin.new()
	skin.texture = sheet_texture
	skin.cell = Vector2(data["cell"][0], data["cell"][1])
	skin.feet = Vector2(data["feet"][0], data["feet"][1])
	skin.columns = int(data["columns"])
	skin.faces_left = data.get("faces", "right") == "left"
	skin.animations = data["animations"]
	var sheets: Dictionary = data.get("effects", {})
	for effect_name: String in sheets:
		var sheet: EffectSheet = EffectSheet.load_from(folder, sheets[effect_name])
		if sheet != null:
			skin.effects[effect_name] = sheet
	return skin


func has(animation: StringName) -> bool:
	return animations.has(String(animation))


## The frame of `animation` shown when it is `progress` (0 to 1) through: an index into its "frames".
func index_at(animation: StringName, progress: float) -> int:
	var frames: Array = animations[String(animation)]["frames"]
	return mini(int(progress * frames.size()), frames.size() - 1)


## How long an animation plays once through, in ticks.
func duration(animation: StringName) -> int:
	var entry: Dictionary = animations[String(animation)]
	return (entry["frames"] as Array).size() * int(entry.get("ticks", 6))


## The sheet region for an animation. `ticks` is how long it has played.
## With `progress` from 0 to 1 the frame follows that instead, which is how a
## move of any length shows its whole animation.
func region(animation: StringName, ticks: int, progress: float = -1.0) -> Rect2:
	var entry: Dictionary = animations[String(animation)]
	var frames: Array = entry["frames"]
	var index: int
	if progress >= 0.0:
		index = index_at(animation, progress)
	else:
		@warning_ignore("integer_division")
		index = ticks / int(entry.get("ticks", 6))
		index = index % frames.size() if entry.get("loop", true) else mini(index, frames.size() - 1)
	var number: int = int(frames[index])
	@warning_ignore("integer_division")
	return Rect2(Vector2(number % columns, number / columns) * cell, cell)
