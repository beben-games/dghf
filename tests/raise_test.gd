extends SceneTree
## Checks that a downed player can be raised (issue #240): an ally beside them in their lane
## who holds the guard for two seconds gets them up with three tenths of their health, the
## hold starting over when the ally lets go, moves off or is hit; the clear of an arena gets
## everyone up; nobody gets up once the fight is over; the log has a line a raise; and a fight
## of one player is the fight it was.
## Run: godot --headless --path . -s tests/raise_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const R: int = Buttons.RIGHT
const L: int = Buttons.LEFT
const A: int = Buttons.LIGHT
const H: int = Buttons.HEAVY
const G: int = Buttons.GUARD
const DEAD: Fighter.State = Fighter.State.DEAD
const GETUP: Fighter.State = Fighter.State.GETUP
## The stage's hash after each hundred ticks of `_solo_script` played by one player in the
## level, on the code as it was before issue #240 (commit 1913f39).
const SOLO_HASHES: Array[int] = [4069920107, 2580584054, 281520665, 2658852633, 1692013524, 2018253311]

var _failures: int = 0
var _folder: String = ""
## What the two seated players hold: a test sets each one's `mask` between ticks.
var _pads: Array[InputSource.Held] = []
var _made: Array[Node] = []


func _initialize() -> void:
	_test_a_fighter_is_raised_from_dead_only()
	_test_the_log_has_a_line_a_raise()
	_stage_tests()


## The stage needs the tree running for its _ready, so these wait for the first frame.
func _stage_tests() -> void:
	await process_frame
	_folder = OS.get_temp_dir().path_join("dghf_raise_test_%d" % OS.get_process_id())
	_test_a_held_guard_raises()
	_test_letting_go_starts_over()
	_test_a_hit_starts_over_and_a_blocked_one_does_not()
	_test_out_of_reach_or_in_another_lane()
	_test_what_is_shown()
	_test_a_third_player_can_be_the_one()
	_test_an_arena_cleared_raises()
	_test_raised_outside_the_view()
	_test_a_raise_and_a_clear_on_one_tick()
	_test_nobody_is_raised_once_the_level_is_cleared()
	_test_nobody_is_raised_once_everyone_is_down()
	_test_starting_over_forgets_the_hold()
	_test_the_casters_heal_raises()
	_test_a_solo_fight_is_the_fight_it_was()
	_free_stages()
	PocStage.log_runs = false
	PocStage.log_folder = RunLog.FOLDER
	PocStage.profile_path = Profile.PATH
	PocStage.mode = PocStage.Mode.BOSS_FIGHT
	PocStage.seat_devices = PackedInt32Array()
	_empty(_folder)
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _repeat(mask: int, ticks: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(ticks)
	out.fill(mask)
	return out


func _free_stages() -> void:
	for node in _made:
		node.free()
	_made.clear()


func _empty(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for sub in DirAccess.get_directories_at(folder):
		_empty(folder.path_join(sub))
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func _lines(path: String, event: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line in FileAccess.get_file_as_string(path).split("\n", false):
		var data: Variant = JSON.parse_string(line)
		if data is Dictionary and data["e"] == event:
			out.append(data)
	return out


## A stage in `mode` with `seats` players in from its first tick, each on a made-up pad that
## holds what the test says (`_pads`). With `logged`, it writes a run's log in the test's folder.
func _stage(mode: PocStage.Mode, seats: int = 2, logged: String = "") -> PocStage:
	PocStage.mode = mode
	PocStage.story = false
	PocStage.replay = null
	PocStage.log_runs = logged != ""
	PocStage.log_folder = _folder.path_join(logged if logged != "" else "none")
	PocStage.profile_path = _folder.path_join("save/profile.json")
	# One stage at a time: the one before is done with.
	_free_stages()
	_pads.clear()
	var devices: Dictionary[int, InputSource] = {}
	var seated := PackedInt32Array()
	for i in seats:
		_pads.append(InputSource.Held.new(0))
		devices[7 + i] = _pads[i]
		seated.append(7 + i)
	PocStage.seat_devices = seated
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	stage.device_sources = devices
	root.add_child(stage)
	_made.append(stage)
	return stage


## Puts `fighter` down for good at `at_x` in `lane`, as the blow that empties its health would.
func _down(stage: PocStage, fighter: Fighter, at_x: float, lane: int = -1) -> void:
	fighter.health = 0
	fighter.state = DEAD
	fighter.move = null
	fighter.x = at_x
	if lane >= 0:
		fighter.lane = lane
	fighter.set_lanes(stage.lanes(), stage.scales())


## Whether `head` tells an ally to hold the guard.
func _asks(head: MotionPrompt) -> bool:
	return head.visible and head.word == PocStage.RAISE_PROMPT


func _ticks(stage: PocStage, ticks: int) -> void:
	for i in ticks:
		stage.tick()


## A light blow landed on `target` by nobody, from the front (its guard takes it) or from behind.
func _strike(stage: PocStage, target: Fighter, from_behind: bool) -> bool:
	var blow: HitBox = (load("res://data/moves/poc/light.tres") as Move).hit_boxes[0]
	return stage._combat._land(target, blow, target.facing if from_behind else -target.facing, target.position, null, &"light")


## The level with its first arena locked, every wave of it sent, and one man left standing far
## from the players, who does nothing: the arena is cleared on the tick after he is taken away.
func _level_with_one_man_left(seats: int = 2, logged: String = "", arenas: int = 0) -> PocStage:
	var stage: PocStage = _stage(PocStage.Mode.MELEE, seats, logged)
	stage.tick()
	if arenas > 0:
		stage._arenas.arenas.resize(arenas)
	stage.crowd.clear()
	stage.crowd.passive = true
	stage._arenas.waves_sent = stage._arenas.wave_count()
	stage.crowd.spawn(0, stage.players[0].x + 700.0, -1)
	return stage


func _test_a_fighter_is_raised_from_dead_only() -> void:
	var lanes := PackedFloat32Array([900.0, 950.0, 1000.0])
	var fighter := Fighter.new()
	fighter.max_health = 100
	fighter.setup(PlayerInput.new(1, InputSource.new()), lanes, 1, 600.0)
	fighter.health = 40
	fighter.raise_up(30)
	_check(fighter.state == Fighter.State.IDLE and fighter.health == 40, "a fighter on its feet is not raised")
	fighter.health = 0
	fighter.state = Fighter.State.KNOCKDOWN
	fighter.raise_up(30)
	_check(fighter.state == Fighter.State.KNOCKDOWN and fighter.health == 0, "nor one still falling")
	fighter.state = DEAD
	fighter.raise_up(30)
	_check(fighter.state == GETUP and fighter.health == 30, "a dead one gets up with the health it is given (%s, %d)" % [Fighter.STATE_NAMES[fighter.state], fighter.health])
	_check(not fighter.can_be_hit() and not fighter.is_dying(), "and cannot be hit while it does")
	for i in fighter.getup_ticks - 1:
		fighter.tick()
	_check(fighter.state == GETUP and not fighter.can_be_hit(), "until it stands")
	fighter.tick()
	_check(fighter.state == Fighter.State.IDLE and fighter.can_be_hit(), "after a get-up's ticks, as from any knockdown")
	fighter.health = 0
	fighter.state = DEAD
	fighter.raise_up(0)
	_check(fighter.state == GETUP and fighter.health == 1, "raised with nothing, it has 1")
	fighter.state = DEAD
	fighter.raise_up(500)
	_check(fighter.health == 100, "and never more than its most")
	fighter.free()


func _test_the_log_has_a_line_a_raise() -> void:
	var folder: String = OS.get_temp_dir().path_join("dghf_raise_test_log_%d" % OS.get_process_id())
	var run: RunLog = RunLog.start(folder, "stamp", 0, {"mode": "melee"})
	_check(run != null, "(a log in the test's folder)")
	if run == null:
		return
	run.raise(40, 2, 1, "guard")
	run.raise(90, 3, 0, "arena")
	run.raise(95, 2, 3, "heal")
	var raises: Array[Dictionary] = _lines(run.path, "raise")
	_check(raises.size() == 3, "a line a raise (%d)" % raises.size())
	if raises.size() == 3:
		_check(raises[0] == {"t": 40.0, "e": "raise", "player": 2.0, "by": 1.0, "how": "guard"}, "who was raised, by whom and how (%s)" % [raises[0]])
		_check(raises[1]["by"] == 0 and raises[1]["how"] == "arena" and raises[2]["how"] == "heal", "an arena's clear is nobody's; a heal is its caster's")
	run.finish(100, "clear", {}, [])
	run.raise(120, 2, 1, "guard")
	_check(_lines(run.path, "raise").size() == 3, "and nothing after the run has ended")
	_empty(folder)


func _test_a_held_guard_raises() -> void:
	var stage: PocStage = _stage(PocStage.Mode.SANDBOX)
	_check(stage.players.size() == 2, "(two players are in the fight)")
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	_check(PocStage.RAISE_REACH == 150.0 and PocStage.RAISE_TICKS == 120 and PocStage.RAISE_HEALTH_TENTHS == 3, "150 pixels, 120 ticks, three tenths")
	_down(stage, two, one.x + 150.0)
	_ticks(stage, 30)
	_check(two.state == DEAD and stage.raise_progress(2) == 0, "an ally who stands there without guarding raises nobody")
	var quiet: int = stage.state_hash()
	stage._raise_ticks[2] = 50
	_check(stage.state_hash() != quiet, "a raise under way is part of the fight's state")
	stage._raise_ticks.clear()
	_check(stage.state_hash() == quiet, "and none is not")
	_pads[0].mask = G
	_ticks(stage, 119)
	_check(one.state == Fighter.State.BLOCK, "(the ally holds its guard)")
	_check(two.state == DEAD and stage.raise_progress(2) == 119, "after 119 ticks of held guard the other is still down (%d)" % stage.raise_progress(2))
	_check(stage.raise_progress(1) == 0 and stage.raise_progress(3) == 0, "nobody else is being raised")
	stage.tick()
	_check(two.state == GETUP and two.health == 30, "on the 120th they get up with 30 of their 100 (%s, %d)" % [Fighter.STATE_NAMES[two.state], two.health])
	_check(not two.can_be_hit() and stage.raise_progress(2) == 0, "nothing can hit them until they stand, and the hold is spent")
	_ticks(stage, two.getup_ticks)
	_check(two.state == Fighter.State.IDLE and two.can_be_hit() and two.health == 30, "then they are in the fight again")
	_check(not stage.fight_over(), "which goes on")


func _test_letting_go_starts_over() -> void:
	var stage: PocStage = _stage(PocStage.Mode.SANDBOX)
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	_down(stage, two, one.x - 60.0)
	_pads[0].mask = G
	_ticks(stage, 60)
	_check(stage.raise_progress(2) == 60, "60 ticks held (%d)" % stage.raise_progress(2))
	_pads[0].mask = 0
	stage.tick()
	_check(stage.raise_progress(2) == 0, "letting go loses them")
	_pads[0].mask = G
	_ticks(stage, 119)
	_check(two.state == DEAD and stage.raise_progress(2) == 119, "the hold starts over: 119 more ticks and still down (%d)" % stage.raise_progress(2))
	stage.tick()
	_check(two.state == GETUP, "and up on the 120th")
	# Walking off while holding cannot be done: the guard stands still. Pushed out of reach, it ends.
	_down(stage, two, one.x - 60.0)
	_ticks(stage, 40)
	_check(stage.raise_progress(2) == 40, "(a second hold)")
	one.x += 200.0
	stage.tick()
	_check(stage.raise_progress(2) == 0, "an ally moved out of reach loses the hold")


func _test_a_hit_starts_over_and_a_blocked_one_does_not() -> void:
	var stage: PocStage = _stage(PocStage.Mode.SANDBOX)
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	_down(stage, two, one.x + 50.0)
	_pads[0].mask = G
	_ticks(stage, 60)
	var guard_before: int = one.guard
	_check(not _strike(stage, one, false) and one.guard < guard_before, "(a blow on the ally's guard is blocked)")
	stage.tick()
	_check(stage.raise_progress(2) == 61 and one.hits_taken == 0, "a blocked hit does not stop the hold (%d)" % stage.raise_progress(2))
	_ticks(stage, 20)
	_check(stage.raise_progress(2) == 81, "which goes on through the block's freeze (%d)" % stage.raise_progress(2))
	_check(_strike(stage, one, true) and one.hits_taken == 1, "(a blow from behind lands)")
	stage.tick()
	_check(stage.raise_progress(2) == 0 and two.state == DEAD, "a hit on the ally starts the hold over (%d)" % stage.raise_progress(2))
	var waited: int = 0
	while one.state != Fighter.State.BLOCK and waited < 120:
		stage.tick()
		waited += 1
	_check(one.state == Fighter.State.BLOCK and stage.raise_progress(2) == 1, "from nothing, once the ally guards again (%d)" % stage.raise_progress(2))
	_ticks(stage, 118)
	_check(two.state == DEAD, "119 ticks of the new hold: still down")
	stage.tick()
	_check(two.state == GETUP, "120: up")


func _test_out_of_reach_or_in_another_lane() -> void:
	var stage: PocStage = _stage(PocStage.Mode.SANDBOX)
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	_down(stage, two, one.x + 151.0)
	_pads[0].mask = G
	_ticks(stage, 130)
	_check(two.state == DEAD and stage.raise_progress(2) == 0, "a guard held 151 pixels away raises nobody")
	_down(stage, two, one.x - 151.0)
	_ticks(stage, 130)
	_check(two.state == DEAD and stage.raise_progress(2) == 0, "on either side")
	_down(stage, two, one.x, 0)
	_ticks(stage, 130)
	_check(one.lane == 1 and two.state == DEAD and stage.raise_progress(2) == 0, "nor one held on the same spot in another lane")
	_down(stage, two, one.x - 150.0, 1)
	_ticks(stage, 120)
	_check(two.state == GETUP, "(at 150 pixels in the same lane it does)")
	# The one who is down cannot raise themselves, whatever their pad holds.
	_down(stage, two, one.x + 400.0)
	_pads[0].mask = 0
	_pads[1].mask = G
	_ticks(stage, 130)
	_check(two.state == DEAD and stage.raise_progress(2) == 0, "and nobody raises themselves")


func _test_what_is_shown() -> void:
	var stage: PocStage = _stage(PocStage.Mode.SANDBOX)
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	var head: MotionPrompt = stage.head_prompts[1]
	stage.tick()
	_check(stage.views[1].raise_share < 0.0, "a player on their feet has no ring")
	_down(stage, two, one.x + 300.0)
	stage.tick()
	_check(stage.views[1].raise_share == 0.0, "a downed player has a ring, empty")
	_check(not _asks(head), "and no prompt while no ally is in reach")
	_down(stage, two, one.x + 80.0)
	stage.tick()
	_check(_asks(head), "with an ally in reach who does not guard, the prompt shows over them")
	# The line is for the ally who can raise them, a pad's player here: the pad's button alone.
	_check(head.line == PocStage.raise_pieces(MotionPrompt.Shows.PAD) and head.line == [[MotionPrompt.Piece.WORDS, "Hold guard:"], [MotionPrompt.Piece.PAD, "B"]], "it says to hold the guard, with the button of the ally who can (%s)" % [head.line])
	_check(PocStage.raise_pieces().size() == 4, "and with the key and the button for an ally who holds both")
	_check(absf(head.position.x + head.size.x / 2.0 - two.position.x) < 1.0 and head.position.y + head.size.y < two.position.y, "over the one who is down (%s, they lie at %s)" % [head.position, two.position])
	_pads[0].mask = G
	_ticks(stage, 30)
	_check(not _asks(head), "it goes once the ally holds the guard")
	_check(absf(stage.views[1].raise_share - 0.25) < 0.001, "and the ring fills with the hold (%.3f)" % stage.views[1].raise_share)
	_check(stage.views[0].raise_share < 0.0, "the ally has none")
	_ticks(stage, 90)
	_check(two.state == GETUP and stage.views[1].raise_share < 0.0 and not _asks(head), "raised, the ring is gone")
	# With everyone down there is nobody to tell.
	_down(stage, two, one.x + 80.0)
	_pads[0].mask = 0
	stage.tick()
	_check(_asks(head), "(the prompt again)")
	_down(stage, one, one.x)
	stage.tick()
	_check(stage.fight_over() and not _asks(head) and stage.views[1].raise_share < 0.0, "once the fight is over, neither shows")


func _test_a_third_player_can_be_the_one() -> void:
	var stage: PocStage = _stage(PocStage.Mode.SANDBOX, 3)
	_check(stage.players.size() == 3, "(three players)")
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	var three: Fighter = stage.players[2]
	_down(stage, one, two.x - 80.0)
	three.x = two.x + 100.0
	_pads[2].mask = G
	_ticks(stage, 60)
	_check(stage.raise_progress(1) == 0, "an ally guarding out of reach does nothing, with another standing in reach (%d)" % stage.raise_progress(1))
	_pads[1].mask = G
	_ticks(stage, 60)
	_check(stage.raise_progress(1) == 60, "the one in reach holds (%d)" % stage.raise_progress(1))
	# Two down and one to raise them both, standing between them.
	_down(stage, three, two.x + 80.0)
	_ticks(stage, 59)
	_check(one.state == DEAD and three.state == DEAD and stage.raise_progress(3) == 59, "one guard raises everyone in its reach, each on their own count (%d, %d)" % [stage.raise_progress(1), stage.raise_progress(3)])
	stage.tick()
	_check(one.state == GETUP and three.state == DEAD and stage.raise_progress(3) == 60, "the first is up first")
	_ticks(stage, 60)
	_check(three.state == GETUP and three.health == 30, "then the other")


func _test_an_arena_cleared_raises() -> void:
	var stage: PocStage = _level_with_one_man_left(3, "arena")
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	var three: Fighter = stage.players[2]
	_down(stage, two, one.x + 500.0, 2)
	_down(stage, three, one.x - 400.0, 0)
	var lay_at: float = two.x
	_ticks(stage, 30)
	_check(stage._arenas.locked and two.state == DEAD and three.state == DEAD, "while the arena holds, the downed stay down")
	stage.crowd.clear()
	stage.tick()
	_check(stage._arenas.cleared == 1 and not stage.fight_over(), "(the arena is cleared, and the level goes on)")
	_check(two.state == GETUP and three.state == GETUP and two.health == 30 and three.health == 30, "every downed player gets up with three tenths (%s, %s)" % [Fighter.STATE_NAMES[two.state], Fighter.STATE_NAMES[three.state]])
	_check(two.x == lay_at and two.lane == 2, "where they lie (at %.0f, lay at %.0f)" % [two.x, lay_at])
	var raises: Array[Dictionary] = _lines(stage.run_log.path, "raise")
	_check(raises.size() == 2 and raises[0]["how"] == "arena" and raises[0]["by"] == 0 and raises[0]["player"] == 2 and raises[1]["player"] == 3, "the log has a line for each, as the arena's (%s)" % [raises])
	_ticks(stage, two.getup_ticks)
	_check(two.state == Fighter.State.IDLE and three.state == Fighter.State.IDLE, "and they stand")


## A player left down outside the view gets up at its edge: the screen holds every living
## player in, as it always has, and the one raised is living again.
func _test_raised_outside_the_view() -> void:
	var stage: PocStage = _level_with_one_man_left()
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	_down(stage, two, 200.0)
	_pads[0].mask = R
	_ticks(stage, 400)
	_check(two.x == 200.0 and stage.camera.left() > two.x + 100.0, "(the ally walked on, and the view left the downed behind: it starts at %.0f)" % stage.camera.left())
	stage.crowd.clear()
	stage.tick()
	_check(two.state == GETUP and two.x == stage.camera.left() + PocStage.MARGIN, "raised by the arena's clear, they get up at the view's edge (at %.0f)" % two.x)
	_check(one.x > two.x and stage.camera.left() == two.x - PocStage.MARGIN, "and the view does not jump back for them")


## The plan's review focus 4: the hold ends on the tick the arena is cleared. One get-up.
func _test_a_raise_and_a_clear_on_one_tick() -> void:
	var stage: PocStage = _level_with_one_man_left(2, "both")
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	_down(stage, two, one.x + 70.0)
	_pads[0].mask = G
	_ticks(stage, 119)
	_check(two.state == DEAD and stage.raise_progress(2) == 119 and stage._arenas.locked, "(119 ticks held, the arena not cleared yet)")
	stage.crowd.clear()
	stage.tick()
	_check(stage._arenas.cleared == 1, "(the arena is cleared on the hold's last tick)")
	_check(two.state == GETUP and two.state_ticks == 0 and two.health == 30, "they get up")
	var raises: Array[Dictionary] = _lines(stage.run_log.path, "raise")
	_check(raises.size() == 1 and raises[0]["how"] == "guard" and raises[0]["by"] == 1 and raises[0]["player"] == 2, "once, by the ally who held (%s)" % [raises])
	_ticks(stage, two.getup_ticks - 1)
	_check(two.state == GETUP, "in one get-up's time")
	stage.tick()
	_check(two.state == Fighter.State.IDLE and two.health == 30 and _lines(stage.run_log.path, "raise").size() == 1, "not two")


func _test_nobody_is_raised_once_the_level_is_cleared() -> void:
	# The level with one arena: its clear is the level's, and the fight is over.
	var stage: PocStage = _level_with_one_man_left(2, "last", 1)
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	_down(stage, two, one.x + 70.0)
	_pads[0].mask = G
	_ticks(stage, 119)
	_check(two.state == DEAD and stage.raise_progress(2) == 119, "(119 ticks held in the level's last arena)")
	stage.crowd.clear()
	stage.tick()
	_check(stage._arenas.done and stage.fight_over(), "(the level is cleared on the hold's last tick)")
	_check(two.state == DEAD and stage.raise_progress(2) == 0, "the fight is over: nobody is raised, by the hold or by the clear")
	_ticks(stage, 200)
	_check(two.state == DEAD and two.health == 0 and stage.raise_progress(2) == 0, "nor by a guard held afterwards")
	_check(_lines(stage.run_log.path, "raise").is_empty(), "and the log has no raise")


func _test_nobody_is_raised_once_everyone_is_down() -> void:
	# The ally is felled on the tick their hold would have ended.
	var stage: PocStage = _stage(PocStage.Mode.SANDBOX)
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	_down(stage, two, one.x + 70.0)
	_pads[0].mask = G
	_ticks(stage, 119)
	one.health = 1
	_check(_strike(stage, one, true) and one.is_dying(), "(the ally takes its last blow from behind, 119 ticks into the hold)")
	stage.tick()
	_check(two.state == DEAD and stage.raise_progress(2) == 0, "the hold is lost with the ally")
	var waited: int = 0
	while one.state != DEAD and waited < 300:
		stage.tick()
		waited += 1
	_check(one.state == DEAD and stage.fight_over(), "(the ally is down: everyone is)")
	_ticks(stage, 200)
	_check(two.state == DEAD and one.state == DEAD, "and nobody gets up")
	# Everyone down in an arena with nobody left in it: it is not cleared, and raises nobody.
	var level: PocStage = _level_with_one_man_left()
	_down(level, level.players[0], level.players[0].x)
	_down(level, level.players[1], level.players[1].x)
	level.crowd.clear()
	_ticks(level, 30)
	_check(level.fight_over() and level._arenas.cleared == 0 and level.players[0].state == DEAD and level.players[1].state == DEAD, "a level everyone fell in stays lost")
	# The last one standing falls for good while the other is being raised by a third.
	var three: PocStage = _stage(PocStage.Mode.SANDBOX, 3)
	_down(three, three.players[1], three.players[0].x + 70.0)
	_pads[0].mask = G
	_ticks(three, 119)
	_down(three, three.players[2], three.players[2].x)
	three.tick()
	_check(three.players[1].state == GETUP and not three.fight_over(), "an ally who falls elsewhere on the hold's last tick changes nothing: the fight was not over")


func _test_starting_over_forgets_the_hold() -> void:
	var stage: PocStage = _stage(PocStage.Mode.SANDBOX)
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	_down(stage, two, one.x + 70.0)
	_pads[0].mask = G
	_ticks(stage, 60)
	_check(stage.raise_progress(2) == 60, "(a hold under way)")
	stage.debug_key(KEY_R)
	_check(stage.raise_progress(2) == 0 and two.state == Fighter.State.IDLE and two.health == 100, "R puts everyone back on their feet, and no hold is left")


## What one player presses for 600 ticks of the level: guard, the light string, a heavy, a lane
## change, a dash back with a running attack, a jump with an air light, then strings.
func _solo_script() -> PackedInt32Array:
	var s: Array = []
	s += _repeat(0, 30) + _repeat(G, 90)
	for i in 6:
		s += [A] + _repeat(0, 11)
	s += _repeat(R, 40) + [H] + _repeat(0, 35) + _repeat(G, 60)
	s += [Buttons.LANE_UP] + _repeat(0, 14) + _repeat(L | Buttons.DODGE, 30) + [L | A] + _repeat(0, 30)
	s += [Buttons.JUMP] + _repeat(R, 8) + [A] + _repeat(R, 30)
	for i in 8:
		s += [A] + _repeat(0, 9) + [A] + _repeat(0, 9) + [H] + _repeat(0, 24)
	return PackedInt32Array(s)


func _test_a_solo_fight_is_the_fight_it_was() -> void:
	PocStage.mode = PocStage.Mode.MELEE
	PocStage.story = false
	PocStage.log_runs = false
	PocStage.replay = null
	PocStage.seat_devices = PackedInt32Array([7])
	_free_stages()
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	stage.device_sources = {7: InputSource.Scripted.new(_solo_script())}
	root.add_child(stage)
	_made.append(stage)
	var hashes: Array[int] = []
	for i in 600:
		stage.tick()
		if (i + 1) % 100 == 0:
			hashes.append(stage.state_hash())
	_check(stage.players.size() == 1 and stage.players[0].hits_taken > 0 and stage.crowd.count() < 13, "(one player fought the level's first wave for 600 ticks)")
	_check(hashes == SOLO_HASHES, "a solo fight hashes as it did before a raise existed (%s)" % [hashes])


## The caster's heal (issue #238) raises a downed player it touches, with the heal's amount,
## and the log says who did it.
func _test_the_casters_heal_raises() -> void:
	PocStage.mode = PocStage.Mode.SANDBOX
	PocStage.story = false
	PocStage.replay = null
	PocStage.log_runs = true
	PocStage.log_folder = _folder.path_join("heal")
	PocStage.profile_path = _folder.path_join("save/profile.json")
	_free_stages()
	var hand := InputSource.Held.new(0)
	PocStage.seat_devices = PackedInt32Array([7, 8])
	PocStage.seat_characters = [Roster.CASTER, Roster.JEANNE]
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	stage.frozen = true
	stage.device_sources = {7: hand, 8: InputSource.Held.new(0)}
	root.add_child(stage)
	_made.append(stage)
	var caster: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	stage.tick()
	_down(stage, two, caster.x + 120.0)
	hand.mask = Buttons.DOWN | Buttons.SPECIAL
	stage.tick()
	hand.mask = 0
	_ticks(stage, 29)
	_check(two.state == DEAD, "(the heal winds up: still down)")
	_ticks(stage, 12)
	_check(two.state != DEAD and two.health == 35, "the caster's heal gets a downed player up with the heal's 35 (state %d, health %d)" % [two.state, two.health])
	_check(caster.mana < caster.max_mana, "(and cost its mana: %d)" % caster.mana)
	var raised: Array[Dictionary] = _lines(stage.run_log.path, "raise")
	_check(raised.size() == 1 and raised[0].get("how", "") == "heal" and int(raised[0].get("by", 0)) == 1 and int(raised[0].get("player", 0)) == 2, "and the log says player 1's heal raised player 2 (%s)" % [raised])
	PocStage.log_runs = false
