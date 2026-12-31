extends SceneTree
## Checks the level's dialogue (issue #176): the intro's lines and the victory line as data,
## the box that shows them (a player's portrait on the left, anyone else's on the right), the
## three men who stand in front of Jeanne from the first tick, and that the fight waits while
## a box shows without playing any differently for it.
## Run: godot --headless --path . -s tests/level_dialogue_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"

var _failures: int = 0


func _initialize() -> void:
	_tests()


func _tests() -> void:
	await process_frame
	PocStage.log_runs = false
	_test_the_lines_are_data()
	_test_the_box()
	_test_three_men_stand_there()
	_test_the_fight_waits_for_the_intro()
	_test_esc_skips_it()
	_test_r_and_the_other_modes_have_none()
	_test_the_victory_line()
	_test_a_replay_plays_the_same()
	PocStage.story = false
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _stage(mode: PocStage.Mode, story: bool) -> PocStage:
	PocStage.mode = mode
	PocStage.story = story
	PocStage.replay = null
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(stage)
	stage.players[0].input.source = stage.session.source(1, InputSource.new())
	return stage


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	return event


func _test_the_lines_are_data() -> void:
	var level: Level = PocStage.MELEE_LEVEL
	var intro: Dialogue = level.intro
	var outro: Dialogue = level.outro
	_check(intro != null and intro.size() >= 4 and intro.size() <= 8, "the level opens on a short dialogue")
	_check(outro != null and outro.size() == 1, "and closes on one line")
	if intro == null or outro == null:
		return
	var jeanne: int = 0
	var others: Dictionary[StringName, bool] = {}
	for i in intro.size():
		var who: CharacterData = intro.speaker_at(i)
		_check(who != null and who.display_name != "" and who.portrait != null and who.portrait.get_size() == Vector2(256.0, 256.0), "line %d has a speaker with a name and a portrait of 256 by 256" % (i + 1))
		_check(intro.line_at(i).strip_edges() != "", "line %d says something" % (i + 1))
		if who == null:
			continue
		if who.playable:
			jeanne += 1
			_check(who.id == &"jeanne", "the player who speaks is Jeanne")
		else:
			others[who.id] = true
			_check(who.stands_as != null, "%s is one of the level's enemies" % who.display_name)
	_check(jeanne >= 2 and others.size() == 3, "Jeanne and three of the enemies speak (%d lines of hers, %d of them)" % [jeanne, others.size()])
	_check(outro.speaker_at(0) != null and outro.speaker_at(0).id == &"jeanne", "the victory line is Jeanne's")
	_check(level.greeters.size() == 3 and level.greeters_at.size() == 3, "three men greet her, each with a place")
	for who in level.greeters:
		_check(others.has(who.id), "%s, who stands there, speaks" % who.display_name)


func _test_the_box() -> void:
	var box := DialogueBox.new()
	root.add_child(box)
	_check(not box.showing, "a box shows nothing until it is given a dialogue")
	var ended: Array[bool] = []
	box.finished.connect(func() -> void: ended.append(true))
	var intro: Dialogue = PocStage.MELEE_LEVEL.intro
	box.start(intro)
	_check(box.showing and box.index == 0 and box.speaker() == intro.speaker_at(0) and box.line() == intro.line_at(0), "it opens on the first line")
	var screen := Rect2(Vector2.ZERO, Vector2(1920.0, 1080.0))
	for i in intro.size():
		var who: CharacterData = box.speaker()
		var portrait: Rect2 = box.portrait_rect()
		var text: Rect2 = box.text_rect()
		_check(portrait.size == Vector2(256.0, 256.0) and screen.encloses(portrait) and screen.encloses(text) and not portrait.intersects(text), "line %d: the portrait at its own size beside the text, on the screen" % (i + 1))
		if who.playable:
			_check(portrait.end.x <= text.position.x, "line %d: a player's portrait is left of the text" % (i + 1))
		else:
			_check(portrait.position.x >= text.end.x, "line %d: an NPC's portrait is right of the text" % (i + 1))
		# The fighters stand on the lanes, at the bottom of the screen: the box stays clear of them.
		_check(maxf(portrait.end.y, text.end.y) < PocStage.FRONT_LANE_Y - 100.0 - 260.0, "line %d: the box is above the fighters' heads" % (i + 1))
		_check(ended.is_empty(), "line %d: not over yet" % (i + 1))
		box.advance()
	_check(not box.showing and ended.size() == 1, "after the last line the box closes and says so, once")
	box.advance()
	_check(ended.size() == 1, "a closed box does nothing more")
	box.start(intro)
	box.advance()
	box.skip()
	_check(not box.showing and ended.size() == 2, "skipping closes it from any line")
	box.start(null)
	_check(not box.showing and ended.size() == 2, "no dialogue, no box")
	box.free()


func _test_three_men_stand_there() -> void:
	var level: Level = PocStage.MELEE_LEVEL
	for story: bool in [false, true]:
		var stage: PocStage = _stage(PocStage.Mode.MELEE, story)
		var men: Array[CrowdBody] = stage.crowd.alive()
		_check(men.size() == 3, "three men stand in the level before its first tick (story %s: %d)" % [story, men.size()])
		for i in mini(men.size(), 3):
			_check(men[i].kind == level.greeters[i].stands_as and is_equal_approx(men[i].x, level.greeters_at[i].x) and men[i].lane == int(level.greeters_at[i].y) and men[i].facing == -1, "man %d is of his kind, in his place, facing her (story %s)" % [i + 1, story])
			_check(men[i].x > stage.players[0].x + 200.0 and men[i].x < 1920.0 - 100.0, "man %d is in front of her, on the screen" % (i + 1))
		var kinds: Array = men.map(func(man: CrowdBody) -> StringName: return man.kind.id)
		_check(kinds == [&"shielded", &"small_fry", &"fast"], "an axe man with his shield, a plain man and a knife man (%s)" % [kinds])
		stage.dialogue_box.skip()
		stage.tick()
		_check(stage.crowd.count() == 13 and stage._arenas.waves_sent == 1, "the first wave walks in on the first tick, to the three (%d standing)" % stage.crowd.count())
		stage.free()


func _test_the_fight_waits_for_the_intro() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE, true)
	var intro: Dialogue = PocStage.MELEE_LEVEL.intro
	_check(stage.talking() and stage.dialogue_box.dialogue == intro and stage.dialogue_box.index == 0, "a level entered with its story opens on its intro")
	var hash_before: int = stage.state_hash()
	for i in 30:
		stage._physics_process(1.0 / 60.0)
	_check(stage._tick == 0 and stage.state_hash() == hash_before, "nothing ticks while a box shows")
	# Keys that are not the dialogue's do nothing while it shows.
	stage._unhandled_input(_key(KEY_TAB))
	stage._unhandled_input(_key(KEY_R))
	stage._unhandled_input(_key(KEY_F6))
	_check(not stage._paused and stage.talking() and stage.dialogue_box.index == 0 and stage.crowd.count() == 3, "the pause menu and the test keys wait too")
	# The light button, the jump button and Enter each give the next line.
	stage._unhandled_input(_key(KEY_J))
	_check(stage.dialogue_box.index == 1, "player 1's light button gives the next line")
	stage._unhandled_input(_key(KEY_SPACE))
	_check(stage.dialogue_box.index == 2, "the jump button too")
	stage._unhandled_input(_key(KEY_ENTER))
	_check(stage.dialogue_box.index == 3, "and Enter")
	var released := _key(KEY_J)
	released.pressed = false
	stage._unhandled_input(released)
	var echo := _key(KEY_J)
	echo.echo = true
	stage._unhandled_input(echo)
	_check(stage.dialogue_box.index == 3, "a key let go, or held down, gives nothing")
	for i in range(3, intro.size()):
		_check(stage.talking() and stage._tick == 0, "still waiting on line %d" % (i + 1))
		stage._unhandled_input(_key(KEY_J))
	_check(not stage.talking(), "the last line dismissed, the box is gone")
	stage._physics_process(1.0 / 60.0)
	_check(stage._tick == 1, "and the fight's first tick comes")
	stage.free()


func _test_esc_skips_it() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE, true)
	stage._unhandled_input(_key(KEY_J))
	stage._unhandled_input(_key(KEY_ESCAPE))
	_check(not stage.talking(), "Esc dismisses every line")
	stage._physics_process(1.0 / 60.0)
	_check(stage._tick == 1 and not stage._paused, "and the fight starts, unpaused")
	stage.free()


func _test_r_and_the_other_modes_have_none() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE, true)
	stage.dialogue_box.skip()
	for i in 20:
		stage.tick()
	stage.debug_key(KEY_R)
	_check(not stage.talking(), "after R nobody speaks")
	_check(stage.crowd.count() == 3, "and the three men are there again (%d)" % stage.crowd.count())
	stage.free()
	for mode: PocStage.Mode in [PocStage.Mode.BOSS_FIGHT, PocStage.Mode.SANDBOX]:
		stage = _stage(mode, true)
		_check(not stage.talking() and stage.crowd.count() == 0, "the %s has no dialogue and no men standing" % PocStage.Mode.keys()[mode])
		stage.free()
	stage = _stage(PocStage.Mode.MELEE, false)
	_check(not stage.talking(), "a level nobody entered from the select has none either")
	stage.free()


## Walks the level to its clear, the crowd cleared now and then, as the level's own test does.
func _clear(stage: PocStage) -> void:
	var player: Fighter = stage.players[0]
	player.input.source = stage.session.source(1, InputSource.Held.new(Buttons.RIGHT))
	var t: int = 0
	while t < 4000 and not stage._arenas.done:
		t += 1
		if t % 150 == 0:
			stage.crowd.clear()
		stage.tick()
	player.input.source = stage.session.source(1, InputSource.new())


func _test_the_victory_line() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE, true)
	stage.dialogue_box.skip()
	_clear(stage)
	_check(stage._arenas.done and not stage.talking(), "the level is cleared")
	stage._physics_process(1.0 / 60.0)
	_check(stage.talking() and stage.dialogue_box.dialogue == PocStage.MELEE_LEVEL.outro, "on the clear, the victory line shows")
	_check(stage._message.visible and stage._message.text == "LEVEL CLEAR" and not stage._results.visible, "over LEVEL CLEAR, before the results")
	var at: int = stage._tick
	for i in 10:
		stage._physics_process(1.0 / 60.0)
	_check(stage._tick == at, "and the level waits")
	stage._unhandled_input(_key(KEY_J))
	_check(not stage.talking(), "dismissed")
	for i in 5:
		stage._physics_process(1.0 / 60.0)
	_check(stage._tick == at + 5 and stage._results.visible and not stage.talking(), "the results come, and the line is not said twice")
	# The level again, and its clear again: the line again.
	stage.debug_key(KEY_R)
	_clear(stage)
	stage._physics_process(1.0 / 60.0)
	_check(stage.talking(), "cleared again after R, the line shows again")
	stage.free()
	# Without its story, a level says nothing at its clear; nor does a level everyone fell in.
	stage = _stage(PocStage.Mode.MELEE, false)
	_clear(stage)
	stage._physics_process(1.0 / 60.0)
	_check(stage._arenas.done and not stage.talking(), "a level without its story clears in silence")
	stage.free()


## A run with its dialogue shown, fought a little, plays back to the same state, and the
## playback shows no dialogue.
func _test_a_replay_plays_the_same() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE, true)
	for i in 20:
		stage._physics_process(1.0 / 60.0)
	stage.dialogue_box.skip()
	stage.players[0].input.source = stage.session.source(1, InputSource.Held.new(Buttons.RIGHT | Buttons.LIGHT))
	for i in 400:
		stage._physics_process(1.0 / 60.0)
	_check(stage._tick == 400, "400 ticks fought after the intro")
	var played: Replay = stage.recorded()
	stage.free()
	PocStage.story = true
	PocStage.replay = played
	var again: PocStage = (load(STAGE) as PackedScene).instantiate()
	root.add_child(again)
	_check(not again.talking(), "a replay being played back shows no dialogue")
	again.free()
	var session: ReplaySession = ReplayRunner.run(played, root)
	_check(session.diverged_at == -1, "and plays to the same state (diverged at %d)" % session.diverged_at)
	PocStage.replay = null
