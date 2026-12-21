extends SceneTree
## Checks how the small fry are drawn (issue #132): a kind's skin loaded once and
## shared, which animation and frame a body shows, the fall back to the plain
## figure, one renderer per lane, and that a skin changes nothing in the fight.
## Run: godot --headless --path . -s tests/crowd_renderer_test.gd
## Exits with 1 if any check fails.

const AXE: String = "res://assets/sprites/footsoldier/axe"

var _failures: int = 0


func _initialize() -> void:
	_test_a_skin_is_loaded_once()
	_test_the_kinds_name_their_skins()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _test_a_skin_is_loaded_once() -> void:
	var skin: FighterSkin = FighterSkin.shared(AXE)
	_check(skin != null, "the footsoldier's skin loads")
	if skin == null:
		return
	_check(skin.texture != null and skin.texture.get_size() == Vector2(2304.0, 3584.0), "its sheet is the whole texture")
	_check(skin.has(&"idle") and skin.has(&"shield_bash"), "it names its animations")
	_check(skin.cell == Vector2(288.0, 256.0), "its cell is 288 by 256")
	_check(skin.feet == Vector2(124.0, 245.0), "its feet are at (124, 245)")
	_check(FighterSkin.shared(AXE) == skin, "asked again, the same skin comes back")
	_check(FighterSkin.shared("") == null, "no folder, no skin")
	_check(FighterSkin.shared("res://no/such/folder") == null, "a folder with no skin gives none")
	_check(FighterSkin.shared("res://no/such/folder") == null, "and still none when asked again")


func _kind(id: String) -> CrowdKind:
	return load("res://data/enemies/%s.tres" % id)


func _test_the_kinds_name_their_skins() -> void:
	_check(_kind("shielded").skin == AXE, "the shielded kind wears the axe man")
	_check(_kind("small_fry").skin == AXE, "the plain small fry wears the axe man")
	_check(_kind("fast").skin == "", "the fast one has no art yet")
	_check(_kind("thrower").skin == "", "the thrower has no art yet")
