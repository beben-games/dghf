class_name EffectSheet
extends RefCounted
## The art of a one-shot effect (issue #104): one row of equal frames, played
## once by Effects. A skin carries its own, named in its skin.json.

var texture: Texture2D
var cell: Vector2 = Vector2.ZERO
var frames: int = 1
## Ticks each frame stays.
var ticks: int = 3
## The point of a frame that sits where the effect is started, for an effect that points right.
var anchor: Vector2 = Vector2.ZERO


## Reads one entry of a skin.json's "effects" from the skin's folder. Null if it can't be read.
static func load_from(folder: String, data: Dictionary) -> EffectSheet:
	var image := Image.new()
	# Read the bytes ourselves: the folder may be hidden from Godot's importer.
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(folder.path_join(data.get("sheet", "")))
	if bytes.is_empty() or image.load_png_from_buffer(bytes) != OK:
		push_warning("Skin %s: the effect sheet %s can't be read." % [folder, data.get("sheet", "")])
		return null
	var sheet := EffectSheet.new()
	sheet.texture = ImageTexture.create_from_image(image)
	sheet.cell = Vector2(data["cell"][0], data["cell"][1])
	sheet.frames = int(data.get("frames", 1))
	sheet.ticks = maxi(int(data.get("ticks", 3)), 1)
	sheet.anchor = Vector2(data["anchor"][0], data["anchor"][1])
	return sheet


## How long the effect plays, in ticks.
func duration() -> int:
	return frames * ticks
