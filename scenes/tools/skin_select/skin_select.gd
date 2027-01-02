class_name SkinSelect
extends Node2D
## A debug screen to pick the player's skin before a fight (issue #104). It
## lists every skin folder found on this machine and plays the chosen one's
## animations, so baked skins can be compared and then played without a command
## line. Not the game's character select, which is scenes/main/character_select/
## (issue #175): since then the menu no longer leads here, and this is run by hand,
## `scripts/run.sh res://scenes/tools/skin_select/skin_select.tscn`, and starts the
## level with Jeanne in the skin it shows. The other characters wear their own (issue
## #255), and the plain figure is for everyone. Keys are read directly on purpose, as
## in the menu.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const MENU: String = "res://scenes/main/main.tscn"
const SCREEN := Vector2(1920.0, 1080.0)
## Where skins are looked for. Approved skins are under assets; baked ones
## waiting for a review and the local placeholder are git-ignored.
const ROOTS: Array[String] = ["res://assets/sprites", "res://art/work/skins", "res://local/skins"]
## A skin folder is at most this many folders below a root.
const DEPTH: int = 3
const PLAIN: String = "Plain figure (no skin)"
## The preview draws a cell this many times its size, feet on this point.
const PREVIEW_SCALE: float = 3.0
const PREVIEW_FEET := Vector2(1240.0, 900.0)
## A one-shot animation waits this many ticks before it plays again.
const REPLAY_GAP: int = 30

var _folders: PackedStringArray  # "" is the plain figure
var _skins: Array[FighterSkin] = []  # loaded as each is first shown
var _choice: int = 0
var _animations: PackedStringArray
var _animation: int = 0
var _ticks: int = 0
var _labels: Array[Label] = []
var _caption: Label


## Every folder under `root` that holds a skin.json, sorted, down to `depth` folders.
## A root that is not there holds none: the working folders are git-ignored, so a fresh
## clone has neither of them.
static func folders_in(root: String, depth: int = DEPTH) -> PackedStringArray:
	var found: PackedStringArray = []
	if FileAccess.file_exists(root.path_join("skin.json")):
		found.append(root)
	elif depth > 0 and DirAccess.dir_exists_absolute(root):
		var names: PackedStringArray = DirAccess.get_directories_at(root)
		names.sort()
		for folder in names:
			found.append_array(folders_in(root.path_join(folder), depth - 1))
	return found


## The skins this machine can show. Empty in a built game, which has one skin beside it.
static func folders() -> PackedStringArray:
	var found: PackedStringArray = []
	if OS.has_feature("template"):
		return found
	for root in ROOTS:
		found.append_array(folders_in(root))
	return found


## The entry the screen opens on: the last pick when coming back from a fight (`picked` is
## PocStage.skin_choice), otherwise the game's default skin, or the first entry without it.
static func first_choice(listed: PackedStringArray, picked: String) -> int:
	if picked == PocStage.NO_SKIN:
		return listed.size() - 1
	return maxi(listed.find(picked if picked != "" else PocStage.DEFAULT_SKIN), 0)


## A short name for a skin folder: the path below its root.
static func title(folder: String) -> String:
	for root in ROOTS:
		if folder.begins_with(root + "/"):
			return folder.trim_prefix(root + "/")
	return folder


func _ready() -> void:
	_folders = folders()
	_folders.append("")
	_skins.resize(_folders.size())
	_choice = first_choice(_folders, PocStage.skin_choice)
	var heading := _text(Vector2(120.0, 90.0), 64, "Pick a skin (debug)")
	heading.size.x = SCREEN.x
	for i in _folders.size():
		_labels.append(_text(Vector2(120.0, 240.0 + 64.0 * i), 40, ""))
	_caption = _text(Vector2(760.0, 930.0), 36, "")
	_caption.size.x = 960.0
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text(Vector2(120.0, 990.0), 26, "Up and down: the skin.    Left and right: the animation shown.    Enter or Space: fight.    Escape: back.\nJeanne wears the skin; the other characters keep their own. Attacks play at the sheet's own speed here; in the fight they follow the move's length.")
	_show_choice()


func _physics_process(_delta: float) -> void:
	_ticks += 1
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.15, 0.165, 0.21))
	var skin: FighterSkin = _skins[_choice]
	# The ground line, where the feet should stay.
	draw_line(PREVIEW_FEET + Vector2(-460.0, 0.0), PREVIEW_FEET + Vector2(460.0, 0.0), Color(1.0, 1.0, 1.0, 0.25), 2.0)
	if skin == null or _animations.is_empty():
		return
	var animation := StringName(_animations[_animation])
	var ticks: int = _ticks
	if not skin.animations[String(animation)].get("loop", true):
		ticks = _ticks % (skin.duration(animation) + REPLAY_GAP)
	var size: Vector2 = skin.cell * PREVIEW_SCALE
	draw_texture_rect_region(skin.texture, Rect2(PREVIEW_FEET - skin.feet * PREVIEW_SCALE, size), skin.region(animation, ticks))


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_UP, KEY_W:
			_choice = posmod(_choice - 1, _folders.size())
			_show_choice()
		KEY_DOWN, KEY_S:
			_choice = posmod(_choice + 1, _folders.size())
			_show_choice()
		KEY_LEFT, KEY_A:
			_show_animation(_animation - 1)
		KEY_RIGHT, KEY_D:
			_show_animation(_animation + 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
			PocStage.skin_choice = _folders[_choice] if _folders[_choice] != "" else PocStage.NO_SKIN
			# Run by hand since the character select took its place after the menu (issue #175):
			# it starts the level, whatever mode the stage was last in, without the level's story.
			PocStage.mode = PocStage.Mode.MELEE
			PocStage.story = false
			get_tree().change_scene_to_file(STAGE)
		KEY_ESCAPE:
			get_tree().change_scene_to_file(MENU)


func _show_choice() -> void:
	for i in _labels.size():
		var shown_name: String = title(_folders[i]) if _folders[i] != "" else PLAIN
		_labels[i].text = ("> %s" if i == _choice else "   %s") % shown_name
		_labels[i].add_theme_color_override("font_color", Color(1.0, 0.85, 0.3) if i == _choice else Color.WHITE)
	if _skins[_choice] == null and _folders[_choice] != "":
		_skins[_choice] = FighterSkin.load_from(_folders[_choice])
	var skin: FighterSkin = _skins[_choice]
	# Keep the animation being compared when the next skin has it too.
	var shown: String = _animations[_animation] if not _animations.is_empty() else "idle"
	_animations = PackedStringArray(skin.animations.keys()) if skin != null else PackedStringArray()
	_show_animation(maxi(_animations.find(shown), 0))


func _show_animation(index: int) -> void:
	_ticks = 0
	if _animations.is_empty():
		_animation = 0
		_caption.text = "The plain figure, drawn in code." if _folders[_choice] == "" else "This skin can't be read."
		return
	_animation = posmod(index, _animations.size())
	var skin: FighterSkin = _skins[_choice]
	var entry: Dictionary = skin.animations[_animations[_animation]]
	_caption.text = "%s    %d of %d    %d frames" % [_animations[_animation], _animation + 1, _animations.size(), (entry["frames"] as Array).size()]


func _text(at: Vector2, size: int, text: String) -> Label:
	var label := Label.new()
	label.position = at
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	add_child(label)
	return label
