class_name EffectSheet
extends RefCounted
## The art of an effect: equal frames in one row (a skin's own, named in its
## skin.json, issue #104) or in a grid (the game's, read by Vfx from PixelLab's
## data, issue #63). Effects plays one once; a projectile may loop one.

var texture: Texture2D
var cell: Vector2 = Vector2.ZERO
var frames: int = 1
## Frames in a row of the sheet. 0 means every frame is in one row.
var columns: int = 0
## A looping sheet starts again after its last frame; another holds it.
var loop: bool = false
## Ticks each frame stays.
var ticks: int = 3
## The point of a frame that sits where the effect is started, for an effect that points right.
var anchor: Vector2 = Vector2.ZERO


## Reads one entry of a skin.json's "effects" from the skin's folder. Null if it can't be read.
static func load_from(folder: String, data: Dictionary) -> EffectSheet:
	var texture_read: Texture2D = FighterSkin.load_texture(folder.path_join(data.get("sheet", "")))
	if texture_read == null:
		push_warning("Skin %s: the effect sheet %s can't be read." % [folder, data.get("sheet", "")])
		return null
	var sheet := EffectSheet.new()
	sheet.texture = texture_read
	sheet.cell = Vector2(data["cell"][0], data["cell"][1])
	sheet.frames = int(data.get("frames", 1))
	sheet.ticks = maxi(int(data.get("ticks", 3)), 1)
	sheet.anchor = Vector2(data["anchor"][0], data["anchor"][1])
	return sheet


## Reads `<path>.png` with `<path>.json`, the pair PixelLab's effects generator writes: every
## frame's rectangle, its length in milliseconds, and the anchor. Null if either is missing or
## can't be read, without an engine error for a pair that simply is not there.
static func from_vfx(path: String) -> EffectSheet:
	var json_path: String = path + ".json"
	if not FileAccess.file_exists(json_path):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if not data is Dictionary or not data.get("frames") is Array or (data["frames"] as Array).is_empty():
		push_warning("Effect %s: its data can't be read." % path)
		return null
	var texture_read: Texture2D = FighterSkin.load_texture(path + ".png")
	if texture_read == null:
		push_warning("Effect %s: its sheet can't be read." % path)
		return null
	var first: Dictionary = data["frames"][0]
	var sheet := EffectSheet.new()
	sheet.texture = texture_read
	sheet.cell = Vector2(first["frame"]["w"], first["frame"]["h"])
	sheet.frames = (data["frames"] as Array).size()
	sheet.columns = maxi(int(texture_read.get_width() / sheet.cell.x), 1)
	# The game runs 60 ticks a second.
	sheet.ticks = maxi(roundi(float(first.get("duration", 50)) * 60.0 / 1000.0), 1)
	var anchor_read: Dictionary = (data.get("meta", {}) as Dictionary).get("anchor", {})
	sheet.anchor = Vector2(anchor_read.get("x", sheet.cell.x / 2.0), anchor_read.get("y", sheet.cell.y / 2.0))
	return sheet


## How long the effect plays once, in ticks.
func duration() -> int:
	return frames * ticks


## Where frame `frame` is on the sheet.
func region(frame: int) -> Rect2:
	var per_row: int = columns if columns > 0 else frames
	@warning_ignore("integer_division")
	return Rect2(Vector2((frame % per_row) * cell.x, (frame / per_row) * cell.y), cell)


## The frame shown `age` ticks after the start.
func frame_at(age: int) -> int:
	@warning_ignore("integer_division")
	var frame: int = age / ticks
	return frame % frames if loop else mini(frame, frames - 1)
