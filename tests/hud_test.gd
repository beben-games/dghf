extends SceneTree
## Checks what a level shows over the fight (issue #62, the bars tidied): each player's three
## bars in one frame in the top corner, the test readout hidden in a level and shown with F12,
## and the level's wave count on a line of its own.
## Run: godot --headless --path . -s tests/hud_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"

var _failures: int = 0


func _initialize() -> void:
	_stage_tests()


## The stage needs the tree running for its _ready, so this waits for the first frame.
func _stage_tests() -> void:
	await process_frame
	_test_the_bars_sit_in_the_corner_in_one_frame()
	_test_a_level_hides_the_test_readout()
	_test_the_wave_line()
	_test_two_players_have_a_frame_each()
	_test_a_maximum_of_zero_is_an_empty_bar()
	PocStage.mode = PocStage.Mode.SANDBOX
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _stage(mode: PocStage.Mode, ticks: int = 3) -> PocStage:
	PocStage.mode = mode
	PocStage.replay = null
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	stage.players[0].input.source = stage.session.source(1, InputSource.new())
	for i in ticks:
		stage._physics_process(1.0 / 60.0)
	return stage


func _rect(control: Control) -> Rect2:
	return Rect2(control.position, control.size)


## A bar's whole length, whatever is left of it: the bar's rectangle shrinks with its value.
func _full(bar: ColorRect) -> Rect2:
	return Rect2(bar.position, Vector2(PocStage.BAR_WIDTH, bar.size.y))


func _test_the_bars_sit_in_the_corner_in_one_frame() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE)
	_check(stage.bar_frames.size() == 1, "one frame for the one player")
	if stage.bar_frames.is_empty():
		stage.free()
		return
	var frame: Rect2 = _rect(stage.bar_frames[0])
	var health: Rect2 = _full(stage.health_bars[0])
	var mana: Rect2 = _full(stage.mana_bars[0])
	var guard: Rect2 = _full(stage.guard_bars[0])
	_check(frame.position.x <= 30.0 and frame.position.y <= 70.0, "the frame sits in the top left corner (%s)" % frame.position)
	_check(frame.encloses(health) and frame.encloses(mana) and frame.encloses(guard), "and holds the three bars")
	_check(health.end.y <= mana.position.y and mana.end.y <= guard.position.y, "health, then mana, then guard, none over another")
	_check(health.size.y >= 2.0 * mana.size.y and mana.size.y == guard.size.y, "the health bar is the tall one (%d against %d and %d)" % [int(health.size.y), int(mana.size.y), int(guard.size.y)])
	var help_bottom: float = stage._label.position.y + stage._label.get_minimum_size().y
	_check(help_bottom <= frame.position.y, "the line of help above does not run into it (%d against %d)" % [int(help_bottom), int(frame.position.y)])
	_check(not stage._health_tags[0].visible, "alone, a player has no tag")
	# The bars still follow their player.
	stage.players[0].health = 50
	stage._physics_process(1.0 / 60.0)
	_check(is_equal_approx(stage.health_bars[0].size.x, PocStage.BAR_WIDTH * 0.5), "half the health is half the bar")
	stage.free()


func _test_a_level_hides_the_test_readout() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE)
	_check(not stage._readout.visible, "a level does not show the test readout")
	_check(stage._label.visible and stage._label.text.begins_with(PocStage.HELP) and "\n" not in stage._label.text and "fps" not in stage._label.text, "its top line is the help alone (%s)" % stage._label.text)
	stage.debug_key(KEY_F12)
	stage._physics_process(1.0 / 60.0)
	_check(stage._readout.visible and "fps" in stage._readout.text and "lane" in stage._readout.text, "F12 shows it (%s)" % stage._readout.text)
	var lowest: float = maxf(_rect(stage.bar_frames[0]).end.y, stage._wave_label.position.y + stage._wave_label.get_minimum_size().y)
	_check(stage._readout.position.y >= lowest, "under the bars and the wave line, over neither")
	stage.debug_key(KEY_F12)
	stage._physics_process(1.0 / 60.0)
	_check(not stage._readout.visible, "and F12 again hides it")
	_check("F12" in PocStage.PAUSE_HELP, "the pause menu lists the key")
	stage.free()
	stage = _stage(PocStage.Mode.BOSS_FIGHT)
	_check(not stage._readout.visible, "the boss fight does not show it either")
	stage.free()
	stage = _stage(PocStage.Mode.SANDBOX)
	_check(stage._readout.visible and "fps" in stage._readout.text, "the sandbox shows it from the start")
	stage.debug_key(KEY_F12)
	stage._physics_process(1.0 / 60.0)
	_check(not stage._readout.visible, "and F12 hides it there")
	stage.free()


func _test_the_wave_line() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE, 30)
	_check(stage._arenas.locked and stage._arenas.waves_sent == 1, "the first arena locks and sends its first wave")
	_check(stage.wave_line() == "Wave 1 of 4" and stage._wave_label.visible and stage._wave_label.text == "Wave 1 of 4", "the line counts the level's waves (%s)" % stage.wave_line())
	_check(stage._wave_label.position.y >= _rect(stage.bar_frames[0]).end.y, "under the bars")
	stage._arenas.waves_sent = 2
	_check(stage.wave_line() == "Wave 2 of 4", "the second wave of the first arena is the level's second")
	stage._arenas.index = 1
	stage._arenas.cleared = 1
	stage._arenas.waves_sent = 1
	_check(stage.wave_line() == "Wave 3 of 4", "the first wave of the second arena is the level's third (%s)" % stage.wave_line())
	stage._arenas.waves_sent = 0
	_check(stage.wave_line() == "", "an arena that has locked and sent no wave yet shows no line (%s)" % stage.wave_line())
	stage._arenas.locked = false
	_check(stage.wave_line() == "", "between two arenas there is no line: GO points on")
	stage._physics_process(1.0 / 60.0)
	_check(not stage._wave_label.visible, "and the label hides")
	stage.free()
	stage = _stage(PocStage.Mode.SANDBOX)
	_check(stage.wave_line() == "" and not stage._wave_label.visible, "the sandbox has no waves to count")
	stage.free()


func _test_two_players_have_a_frame_each() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE)
	stage.join(PlayerInput.new(2, InputSource.new()))
	stage._physics_process(1.0 / 60.0)
	_check(stage.bar_frames.size() == 2 and stage.health_bars.size() == 2, "a frame and its bars each")
	if stage.bar_frames.size() < 2:
		stage.free()
		return
	var one: Rect2 = _rect(stage.bar_frames[0])
	var two: Rect2 = _rect(stage.bar_frames[1])
	_check(not one.intersects(two) and is_equal_approx(one.position.y, two.position.y), "side by side on one line")
	_check(two.encloses(_full(stage.health_bars[1])) and two.encloses(_full(stage.guard_bars[1])), "the second frame holds the second player's bars")
	for i in 2:
		var tag: Label = stage._health_tags[i]
		var frame: Rect2 = _rect(stage.bar_frames[i])
		_check(tag.visible and tag.text == "P%d" % (i + 1), "player %d has a tag" % (i + 1))
		_check(frame.has_point(tag.position) and tag.position.y + tag.get_minimum_size().y <= frame.end.y + 1.0, "inside its frame (%s in %s)" % [tag.position, frame])
	stage.free()


## A maximum of 0 is the fighters' own "none": no health to lose (Body.is_dying), spells for
## free, a block without a bar. The benchmarks give their knight no health that way, and the
## stage divided by it: a bar's length that is not a number, which the engine refuses with an
## error on every tick (issue #144). scripts/test.sh fails this test on that error line too.
func _test_a_maximum_of_zero_is_an_empty_bar() -> void:
	var stage: PocStage = _stage(PocStage.Mode.BOSS_FIGHT)
	var player: Fighter = stage.players[0]
	player.max_health = 0
	player.max_mana = 0
	player.max_guard = 0
	player.guard = 0
	stage.boss.max_health = 0
	stage._physics_process(1.0 / 60.0)
	_check(player.health == 100 and not player.is_dying(), "a player with no maximum health keeps what it had and can't die (%d)" % player.health)
	_check(stage.health_bars[0].size.x == 0.0, "its health bar is empty (%s)" % stage.health_bars[0].size.x)
	_check(stage.mana_bars[0].size.x == 0.0, "no maximum mana is an empty mana bar (%s)" % stage.mana_bars[0].size.x)
	_check(stage.guard_bars[0].size.x == 0.0, "no guard bar is an empty guard bar (%s)" % stage.guard_bars[0].size.x)
	_check(stage._boss_bar.visible and stage._boss_bar.size.x == 0.0, "and so is the bar of a boss with no maximum health (%s)" % stage._boss_bar.size.x)
	# The bars come back with their maximums.
	player.max_health = 100
	player.health = 25
	stage._physics_process(1.0 / 60.0)
	_check(is_equal_approx(stage.health_bars[0].size.x, PocStage.BAR_WIDTH * 0.25), "a quarter of the health is a quarter of the bar again (%s)" % stage.health_bars[0].size.x)
	stage.free()
