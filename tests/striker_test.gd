extends SceneTree
## Checks the fast one's prototype (issue #239, docs/design/2027-01-01-coop-and-two-characters.md):
## its file and its moves hold the note's numbers, a hit lands on its nearest targets only when
## its box says how many, its dash passes through the crowd and hits each enemy crossed once,
## its pierce breaks a shield its heavy is held by, its super is a buff that runs out, two
## players as the same character each keep their own, and one Jeanne alone fights as before.
## "Striker" is a working label, not a name.
## Run: godot --headless --path . -s tests/striker_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const STRIKER: CharacterData = preload("res://data/characters/striker.tres")
const SHIELDED: CrowdKind = preload("res://data/enemies/shielded.tres")
const LANES: PackedFloat32Array = [760.0, 880.0, 1000.0]
const SCALES: PackedFloat32Array = [1.0, 1.0, 1.0]
const BOUNDS := Vector2(120.0, 1800.0)
const L: int = Buttons.LEFT
const R: int = Buttons.RIGHT
const D: int = Buttons.DOWN
const U: int = Buttons.UP
const A: int = Buttons.LIGHT
const H: int = Buttons.HEAVY
const G: int = Buttons.GUARD
const X: int = Buttons.DODGE
const S: int = Buttons.SPECIAL
const MOVES: Array[StringName] = [
	&"striker_frenzy", &"striker_pierce", &"striker_light_4", &"striker_light_3", &"striker_light_2", &"striker_light_1",
	&"striker_heavy", &"striker_air_light", &"striker_dash_light",
]
## What `state_hash()` gave every 100 ticks of `_jeanne_fight` on the level, one Jeanne alone,
## on the commit before this piece (1913f39).
const JEANNE_HASHES: Array[int] = [1128382172, 1982210404, 1302395471, 863279053, 1171263216, 4254654055]

var _failures: int = 0
var _combat: Combat
var _projectiles: Projectiles
var _crowd: CrowdDirector
var _players: Array[Fighter] = []
var _others: Array[Fighter] = []
## The buttons each fighter made here holds: a test sets the mask tick by tick.
var _hands: Dictionary[Fighter, InputSource.Held] = {}


func _initialize() -> void:
	_tests()


func _tests() -> void:
	await process_frame
	PocStage.log_runs = false
	_test_the_file()
	_test_the_moves()
	_test_the_roster()
	_test_the_heavy_hits_the_nearer_of_two()
	_test_a_light_hits_two_of_three()
	_test_the_string()
	_test_a_box_that_names_no_number_hits_everyone()
	_test_the_dash_passes_and_hits_each_once()
	_test_a_jeanne_dash_is_held()
	_test_the_dash_hits_no_big_body()
	_test_the_run_lesson_fits_the_character()
	_test_the_heavy_is_held_by_a_shield()
	_test_the_pierce_breaks_a_shield()
	_test_the_pierce_costs_its_mana()
	_test_the_pierce_comes_out_on_the_move()
	_test_the_frenzy()
	_test_the_frenzy_is_on_the_dash_too()
	_test_the_frenzy_by_its_motion()
	_test_the_hash_has_a_buff_only_while_it_runs()
	_test_two_strikers_keep_their_own()
	_test_a_striker_on_the_level_replays()
	_test_one_jeanne_alone_fights_as_before()
	_free_all()
	PocStage.mode = PocStage.Mode.BOSS_FIGHT
	PocStage.story = false
	PocStage.replay = null
	PocStage.seat_devices = PackedInt32Array()
	PocStage.seat_characters = []
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _free_all() -> void:
	for body in _players:
		body.free()
	for body in _others:
		body.free()
	_players.clear()
	_others.clear()
	_hands.clear()
	if _crowd != null:
		_crowd.free()
	_crowd = null
	if _projectiles != null:
		_projectiles.free()
	_projectiles = null
	_combat = null


## Starts a new fight with nobody in it, and a crowd that stands where it is put.
func _clear() -> void:
	_free_all()
	_projectiles = Projectiles.new()
	_combat = Combat.new()
	_combat.projectiles = _projectiles
	_crowd = CrowdDirector.new()
	_crowd.setup(LANES, SCALES, BOUNDS)
	_crowd.passive = true


## A player at `x` on the middle lane as `character`, facing right, whose buttons the test holds.
func _player(character: CharacterData, x: float) -> Fighter:
	var fighter := Fighter.new()
	fighter.team = 1
	fighter.bounds = BOUNDS
	character.apply(fighter)
	fighter.projectiles = _projectiles
	var hands := InputSource.Held.new(0)
	fighter.setup(PlayerInput.new(_players.size() + 1, hands), LANES, 1, x)
	_hands[fighter] = hands
	_players.append(fighter)
	_crowd.targets.append(fighter)
	return fighter


## A body of the other team that stands still at `x` with its back to a wall there, and
## health to spare.
func _dummy(x: float, health: int = 2000) -> Fighter:
	var dummy := Fighter.new()
	dummy.team = 2
	dummy.bounds = Vector2(BOUNDS.x, x)
	dummy.max_health = health
	dummy.setup(PlayerInput.new(0, InputSource.new()), LANES, 1, x)
	dummy.facing = -1
	_others.append(dummy)
	return dummy


## One tick in the stage's order: the players, the others, the crowd, then the hits.
func _tick() -> void:
	for player in _players:
		player.tick()
	for other in _others:
		other.tick()
	_crowd.tick()
	var bodies: Array[Body] = []
	bodies.append_array(_players)
	bodies.append_array(_others)
	bodies.append_array(_crowd.alive())
	_combat.fighters = bodies
	_projectiles.tick(bodies)
	_combat.resolve()


func _run(ticks: int) -> void:
	for i in ticks:
		_tick()


## `fighter` holds `mask` for one tick, lets go, and `ticks` more go by.
func _press(fighter: Fighter, mask: int, ticks: int) -> void:
	_hands[fighter].mask = mask
	_tick()
	_hands[fighter].mask = 0
	_run(ticks)


## Runs one tick for each of `masks`, `fighter` holding that tick's buttons, then lets go.
func _feed(fighter: Fighter, masks: Array) -> void:
	for mask: int in masks:
		_hands[fighter].mask = mask
		_tick()
	_hands[fighter].mask = 0


func _repeat(mask: int, ticks: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(ticks)
	out.fill(mask)
	return out


func _add(out: Array[int], mask: int, ticks: int) -> void:
	for i in ticks:
		out.append(mask)


func _move_id(fighter: Fighter) -> StringName:
	return fighter.move.id if fighter.move != null else &"nothing"


func _move(id: StringName) -> Move:
	for move in STRIKER.moves:
		if move.id == id:
			return move
	return null


func _stage(mode: PocStage.Mode, devices: Dictionary[int, InputSource] = {}) -> PocStage:
	PocStage.mode = mode
	PocStage.story = false
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	stage.device_sources = devices
	root.add_child(stage)
	return stage


func _test_the_file() -> void:
	_check(STRIKER.id == &"striker" and STRIKER.display_name == "Striker" and STRIKER.playable, "the fast one's file: its id, its working label, and it can be picked")
	_check(STRIKER.skin == "res://assets/sprites/jean_de_metz/blue_cape" and STRIKER.portrait == null, "with a skin of its own (issue #255) and no portrait yet (%s)" % STRIKER.skin)
	var skin: FighterSkin = FighterSkin.shared(STRIKER.skin)
	_check(skin != null, "the skin loads")
	if skin != null:
		var lacking := PackedStringArray()
		for state: StringName in [&"idle", &"walk", &"crouch", &"jump", &"land", &"block", &"dodge", &"hurt", &"launched", &"knockdown", &"getup"]:
			if not skin.has(state):
				lacking.append(state)
		for move: Move in STRIKER.moves:
			if not skin.has(move.id) and not skin.has(move.animation):
				lacking.append(move.id)
		_check(lacking.is_empty(), "with every state and an animation for each move (lacking: %s)" % [lacking])
		_check(skin.has(&"striker_light_2") and skin.has(&"striker_pierce") and skin.has(&"striker_dash_light"), "the second light, the pierce and the running strike have one of their own")
	_check(STRIKER.max_health == 85 and STRIKER.max_guard == 80 and not STRIKER.taunts, "health 85, guard bar 80, no taunt")
	_check(STRIKER.walk_speed == 9.0 and STRIKER.run_speed == 15.0 and STRIKER.jump_speed == 34.0 and STRIKER.lane_change_ticks == 4, "walk 9, run 15, jump 34, a lane change of 4 ticks")
	_check(STRIKER.dodge_ticks == 12 and STRIKER.dodge_invincible_to < STRIKER.dodge_ticks, "a dash of 12 ticks (invincible to %d)" % STRIKER.dodge_invincible_to)
	_check(STRIKER.max_mana == 100 and STRIKER.mana_regen_every == 0 and not STRIKER.starts_full, "mana 100, paid by hits as Jeanne's is")
	_check(STRIKER.dash_hit != null and STRIKER.dash_hit.damage == 12 and STRIKER.dash_hit.hitstun > 0 and STRIKER.dash_hit.launch == 0.0, "its dash hits for 12 and a short stun")
	var colour: Color = STRIKER.figure_color
	var own: bool = colour.a == 1.0
	for taken: Color in PocStage.PLAYER_COLORS:
		own = own and not colour.is_equal_approx(taken)
	_check(own, "its figure has a colour that is no player's (%s)" % colour)
	# Not the tell's red, and not violet, which is the caster's: more green in it than either has.
	_check(colour.g > colour.r and colour.g > 0.6, "neither red nor violet (%s)" % colour)
	_check(Roster.JEANNE.dash_hit == null, "Jeanne's dash has no hit")


func _test_the_moves() -> void:
	var ids: Array[StringName] = []
	for move in STRIKER.moves:
		ids.append(move.id)
	_check(ids == MOVES, "its nine moves, the super and the spell first, the string's last strike before its first (%s)" % [ids])
	if ids != MOVES:
		return
	var damages: Array[int] = []
	var well_timed: bool = true
	for n in range(1, 5):
		var light: Move = _move(StringName("striker_light_%d" % n))
		damages.append(light.hit_boxes[0].damage)
		well_timed = well_timed and light.total_frames == 16 and light.hit_boxes[0].first_frame == 4 and light.hit_boxes[0].max_targets == 2 and light.button == A
		well_timed = well_timed and light.follow_up == (n > 1)
	_check(damages == [7, 7, 7, 12], "the string does 7, 7, 7 and 12 (%s)" % [damages])
	_check(well_timed, "each strike hits on tick 4 of 16, two targets at most, and only the first starts on its own")
	var heavy: Move = _move(&"striker_heavy")
	_check(heavy.hit_boxes[0].damage == 36 and heavy.hit_boxes[0].first_frame == 9 and heavy.total_frames == 26 and heavy.hit_boxes[0].max_targets == 1 and heavy.button == H, "the heavy: 36 on one target, on tick 9 of 26")
	var running: Move = _move(&"striker_dash_light")
	_check(running.from_dash and running.hit_boxes[0].damage == 14 and running.travel > 0.0, "the running strike: 14, out of the dash, moving")
	var air: Move = _move(&"striker_air_light")
	_check(air.air and air.hit_boxes[0].damage == 12, "the air strike: 12")
	var pierce: Move = _move(&"striker_pierce")
	_check(pierce.hit_boxes[0].damage == 90 and pierce.hit_boxes[0].first_frame == 10 and pierce.hit_boxes[0].max_targets == 1, "the pierce: 90 on one target after 10 ticks")
	_check(pierce.mana_cost == 30 and pierce.special == Move.Special.ANY and not pierce.hit_boxes[0].breaks_guard, "for 30 mana, on Special wherever the stick is, and a shield's own rule decides")
	var frenzy: Move = _move(&"striker_frenzy")
	_check(frenzy.mana_cost == 100 and frenzy.buff_ticks == 480 and frenzy.buff_damage == 1.6 and frenzy.buff_speed == 1.3, "the frenzy: 100 mana for 480 ticks of 1.6 times the damage and 1.3 times the speed")
	_check(frenzy.motion == PackedInt32Array([2, 3, 6, 2, 3, 6]) and frenzy.button == H and frenzy.hit_boxes.is_empty() and frenzy.projectile_frame < 0, "on the fireball motion twice then heavy, and it hits nobody")
	# Nothing of Jeanne's says any of it.
	var plain: bool = true
	for move in Roster.JEANNE.moves:
		plain = plain and move.buff_ticks == 0 and move.buff_damage == 1.0 and move.buff_speed == 1.0
		for box in move.hit_boxes:
			plain = plain and box.max_targets == 0
	_check(plain, "none of Jeanne's moves has a buff or a number of targets")


func _test_the_roster() -> void:
	_check(Roster.ALL.has(STRIKER) and Roster.ALL.find(STRIKER) > Roster.ALL.find(Roster.JEANNE) and Roster.ALL[0] == Roster.JEANNE, "the fast one is in the roster, after Jeanne")
	_check(Roster.by_id(&"striker") == STRIKER, "under its id")
	var taken: Array[CharacterData] = [Roster.JEANNE]
	_check(Roster.first_free(taken) != Roster.JEANNE, "and someone who joins a fight Jeanne is in is not a second Jeanne")


func _test_the_heavy_hits_the_nearer_of_two() -> void:
	_clear()
	var striker := _player(STRIKER, 600.0)
	# The further one first: it is the nearest that counts, not the first listed.
	var far := _dummy(790.0)
	var near := _dummy(740.0)
	_press(striker, H, 30)
	_check(near.health == 2000 - 36 and near.hits_taken == 1, "the heavy lands on the nearer of two stacked bodies, for 36 (%d)" % (2000 - near.health))
	_check(far.health == 2000 and far.hits_taken == 0, "and not on the other, on any of its ticks (%d)" % (2000 - far.health))


func _test_a_light_hits_two_of_three() -> void:
	_clear()
	var striker := _player(STRIKER, 600.0)
	var far := _dummy(760.0)
	var near := _dummy(700.0)
	var mid := _dummy(730.0)
	_press(striker, A, 20)
	_check(near.health == 1993 and mid.health == 1993, "a strike of the string lands on the two nearest of three, for 7 each (%d, %d)" % [2000 - near.health, 2000 - mid.health])
	_check(far.health == 2000, "and never on the third (%d)" % (2000 - far.health))


func _test_the_string() -> void:
	_clear()
	var striker := _player(STRIKER, 600.0)
	var target := _dummy(730.0)
	var started: Array[StringName] = []
	var last: Move = null
	var last_frame: int = 0
	var presses: int = 0
	for tick in 90:
		# Light on the first tick, then once for each strike that has landed: four in all.
		var fresh: bool = striker.move != last or striker.move_frame < last_frame
		if striker.move != null and fresh:
			started.append(striker.move.id)
		last = striker.move
		last_frame = striker.move_frame
		var wants: bool = presses < 4 and _hands[striker].mask == 0 and (tick == 0 or (striker.swing_landed and presses == started.size()))
		_hands[striker].mask = A if wants else 0
		if wants:
			presses += 1
		_tick()
	_hands[striker].mask = 0
	_check(started == [&"striker_light_1", &"striker_light_2", &"striker_light_3", &"striker_light_4"], "light four times is the string (%s)" % [started])
	_check(2000 - target.health == 33, "7, 7, 7 and 12: 33 in all (%d)" % (2000 - target.health))
	_check(striker.mana > 0, "and its hits pay mana (%d)" % striker.mana)


func _test_a_box_that_names_no_number_hits_everyone() -> void:
	_clear()
	var jeanne := _player(Roster.JEANNE, 600.0)
	var one := _dummy(790.0)
	var two := _dummy(740.0)
	var three := _dummy(765.0)
	_press(jeanne, A, 30)
	_check(one.hits_taken == 1 and two.hits_taken == 1 and three.hits_taken == 1, "Jeanne's light still lands on everyone it reaches")


## Three small fry in the striker's lane, a step apart, standing still.
func _three_small_fry() -> Array[CrowdBody]:
	var fry: Array[CrowdBody] = []
	for x: float in [600.0, 690.0, 780.0]:
		fry.append(_crowd.spawn(1, x, -1))
	return fry


func _test_the_dash_passes_and_hits_each_once() -> void:
	_clear()
	var striker := _player(STRIKER, 500.0)
	striker.mana = 0
	var fry := _three_small_fry()
	_run(3)
	var passed: bool = false
	var hit_in_it: bool = false
	_hands[striker].mask = R | X
	for tick in STRIKER.dodge_ticks + 1:
		_tick()
		_hands[striker].mask = 0
		passed = passed or striker.passing()
		hit_in_it = hit_in_it or striker.hits_taken > 0
	var far_side: bool = true
	var once: bool = true
	for body in fry:
		far_side = far_side and striker.x > body.x
		once = once and body.hits_taken == 1 and body.health == 30 - 12
	_check(passed and not striker.passing() and striker.state != Fighter.State.DODGE, "the fast one's dash passes while it can't be hit, and is over in 12 ticks")
	_check(far_side, "a dash through three small fry ends on their far side (at %.0f, they at %.0f, %.0f, %.0f)" % [striker.x, fry[0].x, fry[1].x, fry[2].x])
	_check(once, "each one crossed took one hit of 12 (%d, %d, %d)" % [30 - fry[0].health, 30 - fry[1].health, 30 - fry[2].health])
	_check(_combat.combo_of(striker) == 3 and striker.mana > 0, "credited to the fast one: three hits in its combo, and their mana (%d)" % striker.mana)
	_check(not hit_in_it, "and nothing touched it on the way")
	_hands[striker].mask = L | X
	for tick in STRIKER.dodge_ticks + 1:
		_tick()
		_hands[striker].mask = 0
	var back: bool = true
	var twice: bool = true
	for body in fry:
		back = back and striker.x < body.x
		twice = twice and body.hits_taken == 2 and body.health == 30 - 24
	_check(back, "a dash back at once ends where it came from (at %.0f, they at %.0f, %.0f, %.0f)" % [striker.x, fry[0].x, fry[1].x, fry[2].x])
	_check(twice, "and each took a second hit, one a dash (%d, %d, %d)" % [30 - fry[0].health, 30 - fry[1].health, 30 - fry[2].health])
	# Standing again, it is a wall like any player.
	_run(20)
	var apart: bool = true
	for body in fry:
		apart = apart and absf(body.x - striker.x) >= _crowd.wall_gap - 0.5
	_check(apart, "once it stands it is a wall again: nobody within the wall's gap")


## The boss and the big dummies are not of the crowd: a dash goes by them as anyone's does,
## and lands nothing. Dashing back and forth through the boss would never let it act.
func _test_the_dash_hits_no_big_body() -> void:
	_clear()
	var striker := _player(STRIKER, 500.0)
	var big := _dummy(620.0)
	_run(3)
	_hands[striker].mask = R | X
	for tick in STRIKER.dodge_ticks + 1:
		_tick()
		_hands[striker].mask = 0
	_check(big.hits_taken == 0 and big.health == big.max_health, "a dash by a big body lands nothing on it (%d hits)" % big.hits_taken)
	_check(_combat.combo_of(striker) == 0, "and counts for nothing")


## The level's lesson on the running attack is learnt with any attack from a run, and is
## not shown to a character that has none.
func _test_the_run_lesson_fits_the_character() -> void:
	_clear()
	PocStage.mode = PocStage.Mode.MELEE
	PocStage.story = false
	PocStage.replay = null
	PocStage.seat_devices = PackedInt32Array([7, 8])
	PocStage.seat_characters = [STRIKER, Roster.CASTER]
	var stage: PocStage = (load("res://scenes/levels/poc_stage/poc_stage.tscn") as PackedScene).instantiate()
	stage.frozen = true
	var hand := InputSource.Held.new(0)
	stage.device_sources = {7: hand, 8: InputSource.Held.new(0)}
	root.add_child(stage)
	stage._spells_cast[0][PocStage.LESSON_GUARD] = true
	stage._spells_cast[1][PocStage.LESSON_GUARD] = true
	stage.tick()
	var thrower: CrowdBody = stage.crowd.spawn(1, stage.players[0].x + 500.0, -1, load("res://data/enemies/thrower.tres"))
	_check(thrower != null, "(a stone thrower is on the screen)")
	stage.tick()
	_check(stage.head_prompts[0].visible and stage.head_prompts[0].word == PocStage.LESSON_RUN, "the fast one is taught the running attack (%s)" % stage.head_prompts[0].word)
	_check(not (stage.head_prompts[1].visible and stage.head_prompts[1].word == PocStage.LESSON_RUN), "the caster, who has none, is not")
	hand.mask = R | X
	stage.tick()
	hand.mask = R
	var learnt: bool = false
	for tick in 30:
		hand.mask = (R | Buttons.LIGHT) if tick == 3 else R
		stage.tick()
		learnt = learnt or (stage.players[0].move != null and stage.players[0].move.id == &"striker_dash_light")
	_check(learnt, "(the fast one's running strike came out)")
	_check(stage.head_prompts[0].word != PocStage.LESSON_RUN or not stage.head_prompts[0].visible, "its own running strike is the lesson learnt (%s)" % stage.head_prompts[0].word)
	stage.free()


func _test_a_jeanne_dash_is_held() -> void:
	_clear()
	var jeanne := _player(Roster.JEANNE, 500.0)
	var fry := _three_small_fry()
	_run(3)
	var passed: bool = false
	_hands[jeanne].mask = R | X
	for tick in Roster.JEANNE.dodge_ticks + 1:
		_tick()
		_hands[jeanne].mask = 0
		passed = passed or jeanne.passing()
	var held: bool = true
	var untouched: bool = true
	for body in fry:
		held = held and body.x >= jeanne.x + _crowd.wall_gap - 0.5
		untouched = untouched and body.hits_taken == 0
	_check(not passed and jeanne.x > 600.0, "Jeanne's dash never passes (she is at %.0f)" % jeanne.x)
	_check(held, "the same three are still in front of her, held at her wall (%.0f, %.0f, %.0f)" % [fry[0].x, fry[1].x, fry[2].x])
	_check(untouched, "and her dash hit none of them")


func _test_the_heavy_is_held_by_a_shield() -> void:
	_clear()
	var striker := _player(STRIKER, 600.0)
	var guard: CrowdBody = _crowd.spawn(1, 760.0, -1, SHIELDED)
	_press(striker, H, 30)
	_check(guard.health == 40 and guard.hits_taken == 0 and guard.shield == 40 - 36, "a shield in front holds the heavy (36): no health lost, the shield at %d" % guard.shield)
	_check(guard.kind == SHIELDED, "and it is still a shield")


func _test_the_pierce_breaks_a_shield() -> void:
	_clear()
	var striker := _player(STRIKER, 600.0)
	var guard: CrowdBody = _crowd.spawn(1, 760.0, -1, SHIELDED)
	_press(striker, S, 9)
	_check(_move_id(striker) == &"striker_pierce" and guard.hits_taken == 0, "Special alone is the pierce, and nothing lands in its first ten ticks")
	_run(6)
	_check(guard.shield == 0 and guard.kind == SHIELDED.broken, "from the front it breaks the shield")
	_check(guard.health == 0 and guard.hits_taken == 1, "and lands in full (%d left)" % guard.health)
	_clear()
	striker = _player(STRIKER, 600.0)
	var far := _dummy(790.0)
	var near := _dummy(740.0)
	_press(striker, S, 30)
	_check(2000 - near.health == 90 and far.health == 2000, "the pierce does 90 to the nearest target and nothing to the one behind (%d, %d)" % [2000 - near.health, 2000 - far.health])


## Special with the stick held anywhere is the pierce: a player on the move gets it too.
func _test_the_pierce_comes_out_on_the_move() -> void:
	for held: int in [0, R, L, D]:
		_clear()
		var striker := _player(STRIKER, 500.0)
		striker.mana = 100
		_run(2)
		_hands[striker].mask = held
		_run(3)
		_hands[striker].mask = held | S
		_run(2)
		_check(striker.move != null and striker.move.id == &"striker_pierce", "Special with the stick at %d is the pierce" % held)


func _test_the_pierce_costs_its_mana() -> void:
	_clear()
	var striker := _player(STRIKER, 600.0)
	_dummy(740.0)
	_press(striker, S, 2)
	_check(striker.mana == 70, "the pierce costs 30 (%d left of 100)" % striker.mana)
	_clear()
	striker = _player(STRIKER, 600.0)
	var target := _dummy(740.0)
	striker.mana = 29
	_press(striker, S, 30)
	_check(target.health == 2000 and striker.mana == 29, "and does not start on a bar that can't pay it")


func _test_the_frenzy() -> void:
	_clear()
	var striker := _player(STRIKER, 600.0)
	var target := _dummy(740.0)
	# In the tree, so the view finds its fighter.
	root.add_child(striker)
	var view := FighterView.new()
	striker.add_child(view)
	_check(striker.buff_left == 0 and not view.glows(), "no buff to begin with, and no glow")
	_check(striker.start_move(_move(&"striker_frenzy")), "(the frenzy starts)")
	_check(striker.mana == 0 and striker.buff_left == 480 and striker.buff_damage == 1.6 and striker.buff_speed == 1.3, "the frenzy takes the whole bar and starts its buff on its first frame (%d left)" % striker.buff_left)
	_check(view.glows(), "the figure glows")
	var ticks: int = 0
	while striker.state != Fighter.State.IDLE and ticks < 100:
		_tick()
		ticks += 1
	_press(striker, A, 20)
	ticks += 21
	_check(2000 - target.health == 11, "a light of 7 does 11: 1.6 times, rounded (%d)" % (2000 - target.health))
	_press(striker, H, 30)
	ticks += 31
	_check(2000 - target.health == 11 + 58, "a heavy of 36 does 58 (%d)" % (2000 - target.health - 11))
	# Walking away from the dummy: 1.3 times the walk.
	while striker.state != Fighter.State.IDLE and ticks < 200:
		_tick()
		ticks += 1
	var from: float = striker.x
	_feed(striker, _repeat(L, 10))
	ticks += 10
	_check(is_equal_approx(from - striker.x, 10.0 * 9.0 * 1.3), "it walks at 1.3 times its 9 (%.2f a tick)" % ((from - striker.x) / 10.0))
	_run(479 - ticks)
	_check(striker.buff_left == 1 and view.glows(), "on its 479th tick the buff still runs")
	_tick()
	_check(striker.buff_left == 0 and not view.glows(), "and after 480 it is over, glow and all")
	from = striker.x
	_feed(striker, _repeat(L, 10))
	_check(is_equal_approx(from - striker.x, 10.0 * 9.0), "the walk is 9 again (%.2f)" % ((from - striker.x) / 10.0))
	striker.x = 600.0
	_feed(striker, _repeat(R, 6))
	striker.x = 600.0
	var before: int = target.health
	_press(striker, A, 20)
	_check(before - target.health == 7, "and a light does 7 (%d)" % (before - target.health))
	view.free()


func _test_the_frenzy_is_on_the_dash_too() -> void:
	_clear()
	var plain := _player(STRIKER, 400.0)
	_hands[plain].mask = R | X
	_tick()
	_hands[plain].mask = 0
	_run(STRIKER.dodge_ticks)
	var plain_went: float = plain.x - 400.0
	_clear()
	var striker := _player(STRIKER, 400.0)
	var fry: CrowdBody = _crowd.spawn(1, 560.0, -1)
	striker.buff_left = 200
	striker.buff_damage = 1.6
	striker.buff_speed = 1.3
	_hands[striker].mask = R | X
	_tick()
	_hands[striker].mask = 0
	_run(STRIKER.dodge_ticks)
	_check(is_equal_approx(striker.x - 400.0, plain_went * 1.3), "a dash under the buff goes 1.3 times as far (%.1f against %.1f)" % [striker.x - 400.0, plain_went])
	_check(30 - fry.health == 19 and fry.hits_taken == 1, "and its hit of 12 does 19 (%d)" % (30 - fry.health))


func _test_the_frenzy_by_its_motion() -> void:
	_clear()
	var striker := _player(STRIKER, 600.0)
	var twice: Array[int] = []
	for i in 2:
		twice.append_array(_repeat(D, 3) + _repeat(D | R, 3) + _repeat(R, 2))
	twice.append(H)
	_feed(striker, twice)
	_check(_move_id(striker) == &"striker_frenzy" and striker.buff_left > 0, "the fireball motion twice, then heavy, is the frenzy (%s)" % _move_id(striker))
	_clear()
	striker = _player(STRIKER, 600.0)
	striker.mana = 99
	_feed(striker, twice)
	_check(striker.buff_left == 0 and striker.mana == 99, "which a bar short of full does not start")


func _test_the_hash_has_a_buff_only_while_it_runs() -> void:
	_clear()
	var striker := _player(STRIKER, 600.0)
	var bodies: Array[Body] = [striker]
	var plain: int = StateHash.of(bodies, null)
	# What a move left behind once its ticks are over counts for nothing.
	striker.buff_damage = 1.6
	striker.buff_speed = 1.3
	_check(StateHash.of(bodies, null) == plain, "a buff that is over is not in the fight's hash")
	striker.buff_left = 5
	var running: int = StateHash.of(bodies, null)
	striker.buff_left = 4
	_check(running != plain and StateHash.of(bodies, null) != running, "one that runs is, with the ticks it has left")


func _test_two_strikers_keep_their_own() -> void:
	var frenzy: Array[int] = [0, 0]
	for i in 2:
		frenzy.append_array(_repeat(D, 3) + _repeat(D | R, 3) + _repeat(R, 2))
	frenzy.append(H)
	PocStage.seat_devices = PackedInt32Array([7, 8])
	PocStage.seat_characters = [STRIKER, STRIKER]
	var stage := _stage(PocStage.Mode.SANDBOX, {7: InputSource.Scripted.new(PackedInt32Array(frenzy)), 8: InputSource.Scripted.new(PackedInt32Array())})
	_check(stage.players.size() == 2 and stage.character_of(1) == STRIKER and stage.character_of(2) == STRIKER, "two players sit as the fast one")
	if stage.players.size() < 2:
		stage.free()
		return
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	_check(one.dash_hit != null and two.dash_hit != null and one.walk_speed == 9.0 and two.max_health == 85, "each built from its file")
	_check(stage.views[0].skin == FighterSkin.shared(STRIKER.skin) and stage.views[0].skin != null and stage.views[0].body_color == STRIKER.figure_color and stage.views[1].body_color != STRIKER.figure_color, "in the fast one's own skin, its colour kept for the plain figure, the second leaning to its player's")
	for i in frenzy.size() + 1:
		stage.tick()
	_check(one.buff_left > 0 and one.mana == 0, "the first starts the frenzy (%d ticks left)" % one.buff_left)
	_check(two.buff_left == 0 and two.mana == two.max_mana, "the second has no buff and its whole bar")
	_check(stage.views[0].glows() and not stage.views[1].glows(), "only the first glows")
	_check(one.buffed(STRIKER.dash_hit).damage == 19 and two.buffed(STRIKER.dash_hit) == STRIKER.dash_hit and STRIKER.dash_hit.damage == 12, "the first's hits are stronger, the second's and the file's are as written")
	# Each its own dash: both cross the same enemy, and each hits it once.
	while one.state != Fighter.State.IDLE:
		stage.tick()
	one.x = 800.0
	two.x = 800.0
	two.lane = one.lane
	two.set_lanes(stage.lanes(), stage.scales())
	var body: CrowdBody = stage.crowd.spawn(one.lane, 930.0, -1, SHIELDED.broken)
	for fighter: Fighter in [one, two]:
		fighter.facing = 1
		fighter.dodge_direction = 1
		fighter._enter(Fighter.State.DODGE)
		fighter.pass_targets.clear()
	for i in 12:
		stage.tick()
	_check(body.hits_taken == 2 and 40 - body.health == 19 + 12, "two of them dashing through one enemy hit it once each, 19 and 12 (%d hits, %d)" % [body.hits_taken, 40 - body.health])
	stage.free()


## The fast one's round, over and over: a dash into the crowd, the string, a dash back, the
## heavy, then the frenzy's motion, which is the frenzy once hits have filled the bar. Every
## fourth round, the one after the frenzy, has the pierce.
func _striker_fight(ticks: int) -> Array[int]:
	var out: Array[int] = []
	_add(out, R, 40)
	var rounds: int = 0
	while out.size() < ticks:
		_add(out, R | X, 2)
		_add(out, 0, 12)
		for i in 4:
			_add(out, A, 2)
			_add(out, 0, 9)
		_add(out, L | X, 2)
		_add(out, 0, 12)
		_add(out, H, 2)
		_add(out, 0, 26)
		if rounds % 4 == 3:
			_add(out, S, 2)
			_add(out, 0, 34)
		for i in 2:
			_add(out, D, 3)
			_add(out, D | R, 3)
			_add(out, R, 2)
		_add(out, H, 2)
		_add(out, 0, 24)
		rounds += 1
	return out


func _test_a_striker_on_the_level_replays() -> void:
	PocStage.replay = null
	PocStage.seat_devices = PackedInt32Array([7])
	PocStage.seat_characters = [STRIKER]
	var stage := _stage(PocStage.Mode.MELEE, {7: InputSource.Scripted.new(PackedInt32Array(_striker_fight(700)))})
	var striker: Fighter = stage.players[0]
	var buffed: bool = false
	var passed: bool = false
	var pierced: bool = false
	for i in 700:
		stage.tick()
		buffed = buffed or striker.buff_left > 0
		passed = passed or striker.passing()
		pierced = pierced or _move_id(striker) == &"striker_pierce"
	_check(passed and buffed and pierced, "a fast one alone on the level dashes through the crowd, fills its bar, starts its frenzy and its pierce (%s, %s, %s)" % [passed, buffed, pierced])
	_check(striker.health > 0, "and is still standing (%d)" % striker.health)
	var recorded: Replay = stage.recorded()
	stage.free()
	_check(recorded.characters == {1: "striker"}, "the session records who it was (%s)" % [recorded.characters])
	var again: ReplaySession = ReplayRunner.run(Replay.from_text(recorded.to_text()), root)
	_check(again.diverged_at == -1 and again.checked > 0, "and it plays back the same, buff and passes included (%d checks)" % again.checked)
	PocStage.replay = null


## Thirty seconds of everything Jeanne does: walking, her string, dashes into the crowd and
## back, a heavy, her guard, a spell, a lane change and a jump with an air attack.
func _jeanne_fight() -> Array[int]:
	var out: Array[int] = []
	while out.size() < 600:
		_add(out, R, 30)
		for i in 3:
			_add(out, A, 2)
			_add(out, 0, 10)
		_add(out, R | X, 2)
		_add(out, R, 14)
		_add(out, H, 2)
		_add(out, 0, 24)
		_add(out, L | X, 2)
		_add(out, 0, 18)
		_add(out, G, 20)
		_add(out, S, 2)
		_add(out, 0, 30)
		_add(out, Buttons.LANE_DOWN, 2)
		_add(out, 0, 12)
		_add(out, U, 3)
		_add(out, A, 2)
		_add(out, 0, 28)
	return out


func _test_one_jeanne_alone_fights_as_before() -> void:
	PocStage.replay = null
	var stage := _stage(PocStage.Mode.MELEE)
	stage.players[0].input.source = InputSource.Scripted.new(PackedInt32Array(_jeanne_fight()))
	var seen: Array[int] = []
	for t in 600:
		stage.tick()
		if (t + 1) % 100 == 0:
			seen.append(stage.state_hash())
	_check(stage.players[0].hits_taken > 0 and stage.crowd.count() > 0, "(the scripted fight is a fight)")
	stage.free()
	_check(seen == JEANNE_HASHES, "one Jeanne alone on the level hashes as before this piece, every 100 ticks of 600 (%s)" % [seen])
