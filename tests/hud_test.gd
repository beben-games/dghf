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
	_test_the_prompt_shows_the_spell_that_can_be_paid()
	_test_the_prompt_is_over_her_head_until_the_spell_is_cast()
	_test_the_prompt_picks_the_dearest_spell()
	_test_the_level_teaches_the_guard_and_the_running_attack()
	_test_a_lesson_gives_way_after_a_while()
	_test_a_lesson_is_each_players_own()
	_test_a_player_low_on_health_is_warned()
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


func _ticks(stage: PocStage, ticks: int) -> void:
	for i in ticks:
		stage._physics_process(1.0 / 60.0)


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
	_check(stage.wave_line() == "Wave 1 of 6" and stage._wave_label.visible and stage._wave_label.text == "Wave 1 of 6", "the line counts the level's waves (%s)" % stage.wave_line())
	_check(stage._wave_label.position.y >= _rect(stage.bar_frames[0]).end.y, "under the bars")
	stage._arenas.waves_sent = 2
	_check(stage.wave_line() == "Wave 2 of 6", "the second wave of the first arena is the level's second")
	stage._arenas.index = 1
	stage._arenas.cleared = 1
	stage._arenas.waves_sent = 1
	_check(stage.wave_line() == "Wave 3 of 6", "the first wave of the second arena is the level's third (%s)" % stage.wave_line())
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


## Issue #201: under the bars, the motion of the dearest spell the player can pay for.
func _test_the_prompt_shows_the_spell_that_can_be_paid() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE)
	var player: Fighter = stage.players[0]
	_check(stage.mana_prompts.size() == 1, "one prompt for the one player")
	if stage.mana_prompts.is_empty():
		stage.free()
		return
	var prompt: MotionPrompt = stage.mana_prompts[0]
	_check(player.mana == 0 and not prompt.visible, "a level starts with no mana, and no prompt")
	player.mana = 29
	stage._physics_process(1.0 / 60.0)
	_check(not prompt.visible, "one short of a heavy spell, still none")
	player.mana = 30
	stage._physics_process(1.0 / 60.0)
	_check(prompt.visible and prompt.motion == PackedInt32Array([2, 3, 6]) and prompt.word == "Spell", "at a heavy spell's price it shows the fireball's motion (%s, %s)" % [prompt.word, prompt.motion])
	# Heavy, the button he casts heavy spells with, and never a lone capital I (Ben's run of
	# 2026-12-31: a dozen double motions ended on light under "+ I or (LT)").
	var heavy_keys: Array[String] = []
	var heavy_pads: Array[int] = []
	InputSource.Device.register(0)
	for event in InputMap.action_get_events("kb_heavy") + InputMap.action_get_events("pad0_heavy"):
		if event is InputEventKey:
			heavy_keys.append(OS.get_keycode_string((event as InputEventKey).physical_keycode if (event as InputEventKey).keycode == KEY_NONE else (event as InputEventKey).keycode))
		elif event is InputEventJoypadButton:
			heavy_pads.append((event as InputEventJoypadButton).button_index)
	_check(heavy_keys.has(prompt.key) and heavy_pads.has(JOY_BUTTON_Y) and prompt.pad == "Y", "and the heavy button by the key and the pad button it is on (%s %s; keys %s)" % [prompt.key, prompt.pad, heavy_keys])
	_check(prompt.key != "I" and prompt.pad != "I", "with no lone capital I in it")
	# The pad's button is drawn as a button, as the key is drawn as a key (Ben, 2026-12-31: "let's
	# draw xbox controller buttons like we drew keyboard keys"): a round one in its own colour.
	var cap: Rect2 = prompt.cap_rect()
	var button: Rect2 = prompt.button_rect()
	_check(is_equal_approx(button.size.x, button.size.y) and is_equal_approx(button.size.y, cap.size.y), "the pad's button is a round one as tall as the key's cap (%s, cap %s)" % [button.size, cap.size])
	_check(button.position.x > cap.end.x and button.end.x <= prompt.size.x + 0.5 and is_equal_approx(button.get_center().y, cap.get_center().y), "after the key, on its line, inside the prompt (%s, cap %s, width %.0f)" % [button, cap, prompt.size.x])
	_check(MotionPrompt.PAD_INKS.has(prompt.pad) and MotionPrompt.PAD_INKS["Y"] != MotionPrompt.PAD_INKS["X"], "in the colour of that button, each of the four its own")
	_check((load("res://data/moves/poc/super_fireball.tres") as Move).button == Buttons.HEAVY and (load("res://data/moves/poc/fireball_heavy.tres") as Move).button == Buttons.HEAVY, "which is the button both spells it shows are on")
	var font: Font = ThemeDB.fallback_font
	var parts: float = 0.0
	for text: String in [prompt.word, MotionPrompt.PLUS, MotionPrompt.OR]:
		parts += font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, prompt.font_size).x
	_check(prompt.size.x >= parts + prompt.drawn.size() * prompt.arrow + cap.size.x + button.size.x, "and it is wide enough for its words, its arrows, the key's cap and the pad's button (%.0f for %.0f)" % [prompt.size.x, parts + prompt.drawn.size() * prompt.arrow + cap.size.x + button.size.x])
	player.mana = 100
	stage._physics_process(1.0 / 60.0)
	_check(prompt.visible and prompt.motion == PackedInt32Array([2, 3, 6, 2, 3, 6]) and prompt.word == "Super", "a full bar shows the super's (%s, %s)" % [prompt.word, prompt.motion])
	_check(prompt.twice and prompt.drawn == PackedInt32Array([2, 3, 6]), "drawn as the fireball's motion, twice (%s)" % prompt.drawn)
	player.facing = -1
	stage._physics_process(1.0 / 60.0)
	_check(prompt.facing == -1, "the arrows follow the way she faces")
	# It sits under the player's frame, inside its width, and the wave line keeps its place.
	var frame: Rect2 = _rect(stage.bar_frames[0])
	var box: Rect2 = Rect2(prompt.position, prompt.size)
	_check(box.position.y >= frame.end.y and box.position.x >= frame.position.x and box.end.x <= frame.end.x + 0.5, "under its player's frame, inside its width (%s)" % box)
	_check(box.end.y <= stage._readout.position.y, "over the test readout's line")
	stage._wave_label.text = "Wave 4 of 6"
	var wave_end: float = stage._wave_label.position.x + stage._wave_label.get_minimum_size().x
	_check(box.position.x >= wave_end, "to the right of the wave line (%d against %d)" % [int(box.position.x), int(wave_end)])
	player.mana = 10
	stage._physics_process(1.0 / 60.0)
	_check(not prompt.visible, "spent, it goes")
	# Nothing to cast with: a player who is down, or a fight that is over.
	player.mana = 100
	stage._physics_process(1.0 / 60.0)
	_check(prompt.visible, "with mana again, it is back")
	stage._arenas.done = true
	stage._physics_process(1.0 / 60.0)
	_check(not prompt.visible, "a cleared level shows none")
	stage._arenas.done = false
	stage._physics_process(1.0 / 60.0)
	_check(prompt.visible, "(back in the fight, it shows)")
	player.health = 0
	stage._physics_process(1.0 / 60.0)
	_check(not prompt.visible, "and neither does a player who is down")
	stage.free()


## The prompt over her head (Ben, 2026-12-31: "I did not see the prompt"): the same line,
## bigger, in the world over the player, until they have cast that kind of spell once.
func _test_the_prompt_is_over_her_head_until_the_spell_is_cast() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE)
	var player: Fighter = stage.players[0]
	_check(stage.head_prompts.size() == 1, "one prompt over the one player's head")
	if stage.head_prompts.is_empty():
		stage.free()
		return
	var head: MotionPrompt = stage.head_prompts[0]
	var under: MotionPrompt = stage.mana_prompts[0]
	# The level's lessons (issue #223) are learnt here, so that the spell's prompt has her head
	# to itself: they have a test of their own.
	for lesson in PocStage.LESSONS:
		stage._spells_cast[0][lesson] = true
	stage._physics_process(1.0 / 60.0)
	_check(not head.visible, "none with no mana")
	player.mana = 30
	stage._physics_process(1.0 / 60.0)
	_check(head.visible and head.word == "Spell" and head.motion == under.motion, "at a heavy spell's price it shows what the one under the bars shows (%s, %s)" % [head.word, head.motion])
	_check(head.arrow > under.arrow * 1.3 and head.font_size > under.font_size, "bigger (arrows of %d against %d)" % [int(head.arrow), int(under.arrow)])
	_check(head.get_parent() == stage and head.z_index > player.z_index + 3, "drawn in the world, over every body and effect")
	var box: Rect2 = Rect2(head.position, head.size)
	var head_top: float = player.position.y - 230.0 * player.depth_scale
	_check(absf(box.get_center().x - player.position.x) < 1.0 and box.end.y < head_top and box.end.y > head_top - 60.0, "centred on her, just over her head (%s, she is at %s)" % [box, player.position])
	# At the screen's edge it stays on the screen.
	var was: float = player.x
	player.x = stage.camera.left() + 10.0
	stage._physics_process(1.0 / 60.0)
	_check(head.position.x >= stage.camera.left(), "at the screen's edge it stays on the screen (%d against %d)" % [int(head.position.x), int(stage.camera.left())])
	player.x = was
	# A light spell is free, so it teaches nothing about mana; a heavy one does.
	_check(player.start_move(load("res://data/moves/poc/fireball.tres")), "(she casts the light fireball)")
	stage._physics_process(1.0 / 60.0)
	_check(head.visible, "a free spell leaves it there")
	player.move = null
	player.state = Fighter.State.IDLE
	player.mana = 60
	# A heavy spell she is knocked out of before it leaves teaches nothing either (Ben's run of
	# 2026-12-31: hit on tick 19 of the heavy fireball's 22, he saw no sword and lost the prompt).
	var heavy_fireball: Move = load("res://data/moves/poc/fireball_heavy.tres")
	_check(player.start_move(heavy_fireball), "(she starts the heavy fireball)")
	_ticks(stage, heavy_fireball.projectile_frame - 2)
	_check(head.visible, "during the wind-up it is still there")
	player.move = null
	player.state = Fighter.State.IDLE
	player.mana = 60
	stage._physics_process(1.0 / 60.0)
	_check(head.visible, "and a spell cut short before it left leaves it there")
	# Hit out of the wind-up for real, she is told so where she is looking (Ben, twice on
	# 2026-12-31: "the sword doesn't render". Two of his three heavy fireballs never left).
	_check(player.start_move(heavy_fireball), "(she starts the heavy fireball again)")
	_ticks(stage, 8)
	player.take_hit(HitBox.new(), -player.facing)
	stage._physics_process(1.0 / 60.0)
	_check(head.visible and head.note == PocStage.SPELL_CUT and head.motion.is_empty(), "a spell cut short by a hit says so over her head (%s)" % head.note)
	_check(absf(head.position.x + head.size.x / 2.0 - player.position.x) < 1.0 and head.size.x > 40.0, "centred over her, as wide as its word (%.0f)" % head.size.x)
	_ticks(stage, Fighter.SPELL_CUT_TICKS + 1)
	_check(head.visible and head.note.is_empty() and head.word == "Spell", "for a moment, then the prompt is back (%s)" % head.word)
	# Starting over clears it with everything else.
	player.move = null
	player.state = Fighter.State.IDLE
	player.hitstop = 0
	player.mana = 60
	_check(player.start_move(heavy_fireball), "(she starts it once more)")
	_ticks(stage, 4)
	player.take_hit(HitBox.new(), -player.facing)
	stage._physics_process(1.0 / 60.0)
	_check(head.note == PocStage.SPELL_CUT, "(cut short again)")
	stage._start_over()
	for lesson in PocStage.LESSONS:
		stage._spells_cast[0][lesson] = true  # (starting over forgets the lessons too)
	stage._physics_process(1.0 / 60.0)
	_check(player.spell_cut_ticks == 0 and not (head.visible and not head.note.is_empty()), "starting over takes the word away")
	player.move = null
	player.state = Fighter.State.IDLE
	player.hitstop = 0
	player.mana = 60
	stage._physics_process(1.0 / 60.0)
	_check(player.start_move(heavy_fireball), "(she casts the heavy fireball)")
	_ticks(stage, heavy_fireball.projectile_frame + 2)
	_check(not head.visible and under.visible, "once a heavy spell has left her hand it goes, and the one under the bars stays (%d mana)" % player.mana)
	player.move = null
	player.state = Fighter.State.IDLE
	player.mana = 40
	stage._physics_process(1.0 / 60.0)
	_check(not head.visible, "and it does not come back for the next heavy spell")
	# With no prompt due any more, the word still shows when she is cut short, and then goes.
	_check(player.start_move(heavy_fireball), "(another heavy fireball)")
	_ticks(stage, 4)
	player.take_hit(HitBox.new(), -player.facing)
	stage._physics_process(1.0 / 60.0)
	_check(head.visible and head.note == PocStage.SPELL_CUT, "cut short with no prompt due, the word shows")
	_ticks(stage, Fighter.SPELL_CUT_TICKS + 1)
	_check(not head.visible, "and goes, leaving nothing over her")
	# Not over a player who is down.
	player.spell_cut_ticks = Fighter.SPELL_CUT_TICKS
	var health: int = player.health
	player.health = 0
	player.state = Fighter.State.DEAD
	stage._update_head_prompt(0)
	_check(not (head.visible and not head.note.is_empty()), "a player who is down has no word over her")
	player.health = health
	player.state = Fighter.State.IDLE
	player.spell_cut_ticks = 0
	player.move = null
	player.hitstop = 0
	player.mana = 40
	stage._physics_process(1.0 / 60.0)
	player.mana = 100
	stage._physics_process(1.0 / 60.0)
	_check(head.visible and head.word == "Super", "a full bar brings it back for the super, which she has not cast (%s)" % head.word)
	var super_fireball: Move = load("res://data/moves/poc/super_fireball.tres")
	# Nobody near to cut it short: this far into the level the wave has reached her.
	stage.crowd.clear()
	player.hitstop = 0
	_check(player.start_move(super_fireball), "(she casts the super)")
	_ticks(stage, super_fireball.projectile_frame + 2)
	_check(player.mana == 0, "(and it left: the bar is empty, %d)" % player.mana)
	player.move = null
	player.state = Fighter.State.IDLE
	player.mana = 100
	stage._physics_process(1.0 / 60.0)
	_check(not head.visible and under.visible and under.word == "Super", "and once cast, the super's goes too")
	# In the back and the front lanes it keeps to her head, which is lower or higher on screen.
	player.mana = 100
	stage._spells_cast[0].clear()
	for to_lane in [0, 2]:
		player.start_lane_change(to_lane)
		for i in 40:
			player.mana = 100
			stage._physics_process(1.0 / 60.0)
		var over: float = player.position.y - (head.position.y + head.size.y)
		_check(head.visible and absf(over - PocStage.HEAD_PROMPT_OVER * player.depth_scale) < 6.0, "in lane %d it sits %d over her feet, her height at that lane's size (scale %.2f)" % [to_lane, int(over), player.depth_scale])
	# Starting over (R) starts it again, as the level does.
	player.move = null
	player.state = Fighter.State.IDLE
	_check(player.start_move(super_fireball), "(she casts the super again)")
	_ticks(stage, super_fireball.projectile_frame + 2)
	_check(stage._spells_cast[0].has("Super"), "(and it is counted)")
	stage.debug_key(KEY_R)
	player.mana = 100
	stage._physics_process(1.0 / 60.0)
	_check(head.visible, "after starting over, the prompt over her head is back")
	# With company everyone wears a tag: the prompt sits over it, not on it.
	stage.join(PlayerInput.new(2, InputSource.new()))
	player.mana = 100
	stage._physics_process(1.0 / 60.0)
	var tag_top: float = player.position.y - 340.0 * player.depth_scale
	_check(head.visible and head.position.y + head.size.y <= tag_top, "over a player's tag, not on it (its foot at %d, the tag's top at %d)" % [int(head.position.y + head.size.y), int(tag_top)])
	# It never outlives the one under the bars.
	stage._spells_cast[0].clear()
	stage._physics_process(1.0 / 60.0)
	_check(head.visible, "(forgotten, it shows again)")
	player.health = 0
	stage._physics_process(1.0 / 60.0)
	_check(not head.visible, "a player who is down has none")
	stage.free()


## The level teaches two things besides the spells, where the player is looking (issue #223,
## from Ben's runs of 2026-12-31: 0 to 2 hits blocked a run, and no running attack): the guard
## as the first wave walks in, and the running attack when a stone thrower is on the screen.
func _test_the_level_teaches_the_guard_and_the_running_attack() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE)
	var player: Fighter = stage.players[0]
	var head: MotionPrompt = stage.head_prompts[0]
	var piece := MotionPrompt.Piece
	_check(stage.crowd.count() > 0 and head.visible and head.word == PocStage.LESSON_GUARD, "as the first wave walks in, the guard is over her head (%s, %d standing)" % [head.word, stage.crowd.count()])
	_check(head.line == [[piece.WORDS, "Guard: hold"], [piece.KEY, "K"], [piece.WORDS, "or"], [piece.PAD, "B"]], "its key as a key and the pad's button as a button (%s)" % [head.line])
	_check(head.size.x > 100.0 and absf(head.position.x + head.size.x / 2.0 - player.position.x) < 1.0 and head.position.y + head.size.y < player.position.y - 230.0 * player.depth_scale, "as wide as its pieces, centred on her, over her head (%s at %s)" % [head.size, head.position])
	# The spell's prompt waits its turn over her head, and shows under the bars meanwhile.
	player.mana = 30
	stage._physics_process(1.0 / 60.0)
	_check(head.word == PocStage.LESSON_GUARD and stage.mana_prompts[0].visible and stage.mana_prompts[0].word == "Spell", "a spell she can pay for waits under the bars while the lesson shows (%s)" % head.word)
	# A tap is not the guard learnt; the guard held is.
	player.input.source = stage.session.source(1, InputSource.Held.new(Buttons.GUARD))
	_ticks(stage, PocStage.GUARD_LEARNT_TICKS / 2)
	_check(player.state == Fighter.State.BLOCK and head.word == PocStage.LESSON_GUARD, "a guard held for a moment leaves it there (%s)" % Fighter.STATE_NAMES[player.state])
	# Taps do not add up: let go, then held again for as long, it is still not learnt.
	for tap in 3:
		player.input.source = stage.session.source(1, InputSource.new())
		_ticks(stage, 6)
		player.input.source = stage.session.source(1, InputSource.Held.new(Buttons.GUARD))
		_ticks(stage, PocStage.GUARD_LEARNT_TICKS / 2)
	_check(not stage._spells_cast[0].has(PocStage.LESSON_GUARD) and head.word == PocStage.LESSON_GUARD, "three more such taps do not add up to the guard learnt")
	_ticks(stage, PocStage.GUARD_LEARNT_TICKS)
	_check(head.word != PocStage.LESSON_GUARD, "held for a third of a second, it is learnt and goes (%s)" % head.word)
	_check(head.visible and head.word == "Spell" and head.line.is_empty(), "and the spell's prompt has its place (%s)" % head.word)
	player.input.source = stage.session.source(1, InputSource.new())
	_ticks(stage, 30)
	# A stone thrower on the screen: the running attack, pointing at him.
	for body in stage.crowd.alive():
		_check(body.kind.id != PocStage.THROWER, "(the first wave has no thrower)")
	var thrower: CrowdBody = stage.crowd.spawn(player.lane, player.x + 500.0, -1, PocStage.KIND_THROWER)
	stage._physics_process(1.0 / 60.0)
	_check(head.visible and head.word == PocStage.LESSON_RUN, "a stone thrower on the screen brings the running attack (%s)" % head.word)
	_check(head.line == PocStage.lesson_pieces(PocStage.LESSON_RUN, 1) and head.line.has([piece.KEY, "Shift"]) and head.line.has([piece.PAD, "RT"]) and head.line.has([piece.ARROW, 1]), "run towards him, then attack: the keys, the trigger and an arrow his way (%s)" % [head.line])
	thrower.x = player.x - 500.0
	stage._physics_process(1.0 / 60.0)
	_check(head.line.has([piece.ARROW, -1]), "behind her, the arrow points behind (%s)" % [head.line])
	thrower.x = stage.camera.right() + 300.0
	stage._physics_process(1.0 / 60.0)
	_check(head.word != PocStage.LESSON_RUN, "off the screen, there is nobody to run at (%s)" % head.word)
	thrower.x = player.x + 500.0
	stage._physics_process(1.0 / 60.0)
	_check(head.word == PocStage.LESSON_RUN, "(back on it, the lesson is back)")
	player.move = null
	player.state = Fighter.State.IDLE
	_check(player.start_move(load("res://data/moves/poc/dash_light.tres")), "(she does a running light)")
	stage._physics_process(1.0 / 60.0)
	_check(head.word != PocStage.LESSON_RUN, "once she has done a running attack it goes (%s)" % head.word)
	_ticks(stage, 90)
	_check(head.word != PocStage.LESSON_RUN, "and does not come back")
	# R starts the level again, and its lessons with it.
	stage.debug_key(KEY_R)
	_ticks(stage, 3)
	_check(head.visible and head.word == PocStage.LESSON_GUARD, "the level started again teaches again (%s)" % head.word)
	stage.free()
	# Outside the level nothing is taught: the sandbox is a tool.
	var sandbox: PocStage = _stage(PocStage.Mode.SANDBOX)
	sandbox.crowd.spawn(1, sandbox.players[0].x + 400.0, -1, PocStage.KIND_THROWER)
	_ticks(sandbox, 3)
	_check(not PocStage.LESSONS.has(sandbox.head_prompts[0].word) or not sandbox.head_prompts[0].visible, "the sandbox teaches nothing (%s)" % sandbox.head_prompts[0].word)
	sandbox.free()


## A lesson nobody takes gives way after ten seconds on the screen: the spell's prompt shares
## its place, and a player who never guards must still be told of the spells.
func _test_a_lesson_gives_way_after_a_while() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE, 0)
	var player: Fighter = stage.players[0]
	var head: MotionPrompt = stage.head_prompts[0]
	var shown: int = 0
	for i in PocStage.LESSON_TICKS + 120:
		player.health = player.max_health  # she stands there, and is kept alive
		stage._physics_process(1.0 / 60.0)
		if head.visible and head.word == PocStage.LESSON_GUARD:
			shown += 1
		if stage.crowd.count() == 0:
			break
	_check(shown == PocStage.LESSON_TICKS, "shown for %d ticks and no more (%d)" % [PocStage.LESSON_TICKS, shown])
	_check(not stage._spells_cast[0].has(PocStage.LESSON_GUARD), "(it was not learnt)")
	stage.free()


## Each player has their own lessons: one who has learnt the guard still sees the other taught.
func _test_a_lesson_is_each_players_own() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE)
	stage._spells_cast[0][PocStage.LESSON_GUARD] = true
	stage.join(PlayerInput.new(2, InputSource.new()))
	stage._physics_process(1.0 / 60.0)
	_check(stage.head_prompts.size() == 2 and not (stage.head_prompts[0].visible and stage.head_prompts[0].word == PocStage.LESSON_GUARD) and stage.head_prompts[1].visible and stage.head_prompts[1].word == PocStage.LESSON_GUARD, "player 2, who joins, is taught the guard; player 1, who knows it, is not")
	stage.free()


## A player at or under three tenths of their health is warned (issue #225): the bar and the
## body pulse towards red, and a cue sounds once as they drop under the line.
func _test_a_player_low_on_health_is_warned() -> void:
	var stage: PocStage = _stage(PocStage.Mode.MELEE)
	var player: Fighter = stage.players[0]
	var bar: ColorRect = stage.health_bars[0]
	var own: Color = PocStage.PLAYER_COLORS[0]
	var sounds: Sounds = Sounds.instance()
	var reddest: float = 0.0
	player.health = 31
	for i in 60:
		stage._physics_process(1.0 / 60.0)
		player.health = 31
		reddest = maxf(reddest, absf(bar.color.r - own.r))
	_check(not stage.low_health(player) and reddest == 0.0 and stage.views[0].tint == Color.WHITE, "over three tenths of her health nothing pulses")
	_check(sounds != null and not sounds.played.has(PocStage.LOW_HEALTH_CUE), "and nothing sounds")
	var body_reddest: float = 0.0
	var calmest: float = 1.0
	for i in 60:
		player.health = 30
		stage._physics_process(1.0 / 60.0)
		reddest = maxf(reddest, bar.color.r - own.r)
		calmest = minf(calmest, bar.color.r - own.r)
		body_reddest = maxf(body_reddest, 1.0 - stage.views[0].tint.g)
	_check(stage.low_health(player) and reddest > 0.4 and calmest < 0.05, "at three tenths the bar pulses between her colour and red (%.2f to %.2f)" % [calmest, reddest])
	_check(body_reddest > 0.2 and body_reddest < 0.5, "and so does she, less (%.2f)" % body_reddest)
	_check(sounds.played.count(PocStage.LOW_HEALTH_CUE) == 1, "the cue sounds once as she drops under the line, not every tick (%d)" % sounds.played.count(PocStage.LOW_HEALTH_CUE))
	# A bowl of gruel takes her back over the line; dropping under it again warns again.
	player.health = 55
	stage._physics_process(1.0 / 60.0)
	_check(bar.color.is_equal_approx(own) and stage.views[0].tint == Color.WHITE, "healed over the line, the bar and she have their own colours back")
	player.health = 20
	stage._physics_process(1.0 / 60.0)
	_check(sounds.played.count(PocStage.LOW_HEALTH_CUE) == 2, "and under it again, the cue again")
	# Down, or with the level cleared, there is nothing to warn of.
	stage._arenas.done = true
	stage._physics_process(1.0 / 60.0)
	_check(not stage.low_health(player) and bar.color.is_equal_approx(own), "a cleared level warns of nothing")
	stage._arenas.done = false
	player.health = 0
	stage._physics_process(1.0 / 60.0)
	_check(not stage.low_health(player) and stage.views[0].tint == Color.WHITE, "nor is a player who is down warned")
	# A fighter with no health to lose (the benchmark's) is never low.
	player.max_health = 0
	_check(not stage.low_health(player), "a fighter with no health to lose is never low")
	stage.free()
	# Each player is warned for themselves, in their own colour.
	var two: PocStage = _stage(PocStage.Mode.MELEE)
	two.join(PlayerInput.new(2, InputSource.new()))
	two.players[1].health = 10
	var second_reddest: float = 0.0
	for i in 60:
		two.players[0].health = 100
		two.players[1].health = 10
		two._physics_process(1.0 / 60.0)
		second_reddest = maxf(second_reddest, two.health_bars[1].color.r - PocStage.PLAYER_COLORS[1].r)
	_check(second_reddest > 0.4 and two.health_bars[0].color.is_equal_approx(PocStage.PLAYER_COLORS[0]), "player 2's bar pulses, player 1's does not (%.2f)" % second_reddest)
	var own_tint: Color = Color.WHITE.lerp(PocStage.PLAYER_COLORS[1], PocStage.SKIN_TINT)
	_check(two.views[0].tint == Color.WHITE, "(player 1 is not tinted by it)")
	two.players[1].health = 100
	two._physics_process(1.0 / 60.0)
	_check(two.views[1].tint.is_equal_approx(own_tint) and not own_tint.is_equal_approx(Color.WHITE) and two.health_bars[1].color.is_equal_approx(PocStage.PLAYER_COLORS[1]), "healed, player 2 has their own tint and their own bar's colour back, not player 1's (%s)" % two.views[1].tint)
	two.free()


func _test_the_prompt_picks_the_dearest_spell() -> void:
	var cheap := Move.new()
	cheap.mana_cost = 30
	cheap.motion = PackedInt32Array([2, 3, 6])
	var second := Move.new()
	second.mana_cost = 30
	second.motion = PackedInt32Array([6, 3])
	var dear := Move.new()
	dear.mana_cost = 100
	dear.motion = PackedInt32Array([2, 3, 6, 2, 3, 6])
	var free := Move.new()
	free.motion = PackedInt32Array([2, 2])
	var no_motion := Move.new()
	no_motion.mana_cost = 10
	var moves: Array[Move] = [free, no_motion, dear, second, cheap]
	_check(MotionPrompt.pick(moves, 0, 100) == null, "nothing to pay with, nothing shown")
	_check(MotionPrompt.pick(moves, 20, 100) == null, "a priced move without a motion is not shown")
	_check(MotionPrompt.pick(moves, 60, 100) == second, "of the spells at one price, the first in her list")
	_check(MotionPrompt.pick(moves, 100, 100) == dear, "the dearest she can pay")
	_check(MotionPrompt.pick(moves, 100, 0) == null, "a fighter with no bar has no prompt")
