extends SceneTree
## Checks the menu's list of levels: the level is the first choice and the one selected when
## the list opens, under the name Ben gave it on 2026-12-30, and each choice starts its own
## mode. The list is Solo's, behind the menu's first pick (issue #261; tests/solo_coop_test.gd).
## Run: godot --headless --path . -s tests/menu_test.gd
## Exits with 1 if any check fails.

const MENU: String = "res://scenes/main/main.tscn"
const LEVEL_NAME: String = "Test Level 1 - Domrémy"

var _failures: int = 0


func _initialize() -> void:
	_tests()


## The menu needs the tree running for its _ready, so this waits for the first frame.
func _tests() -> void:
	await process_frame
	var menu: Node = (load(MENU) as PackedScene).instantiate()
	root.add_child(menu)
	var choices: Array = menu.CHOICES
	var modes: Array = menu.MODES
	_check(choices.size() == 3 and modes.size() == 3, "three choices, a mode each")
	_check(choices[0] == LEVEL_NAME, "the level comes first, under its name (%s)" % choices[0])
	_check(modes[0] == PocStage.Mode.MELEE, "and starts the level")
	_check(menu._labels[0].text == "> Solo <", "the menu opens on Solo (%s)" % menu._labels[0].text)
	menu.call("_pick")
	_check(menu._choice == 0 and menu._labels[0].text == "> %s <" % LEVEL_NAME, "the level is the one selected when Solo's list opens (%s)" % menu._labels[0].text)
	_check(choices.has("Boss fight") and modes[choices.find("Boss fight")] == PocStage.Mode.BOSS_FIGHT, "the boss fight still starts the boss fight")
	_check(choices.has("Sandbox") and modes[choices.find("Sandbox")] == PocStage.Mode.SANDBOX, "and the sandbox the sandbox")
	var shown: String = ""
	for child in menu.get_children():
		if child is Label:
			shown += (child as Label).text + "\n"
	_check("Melee" not in shown and "melee" not in shown, "nothing on the menu still calls it the melee")
	menu.free()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)
