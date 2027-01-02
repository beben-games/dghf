extends SceneTree
## Checks the caster prototype (issue #238): its file and its six moves with the numbers of
## docs/design/2027-01-01-coop-and-two-characters.md, and the three things a move or a
## fighter could not say before it: a hit that heals, mana that refills by itself, and bursts
## that leave a step further each. "Caster" is a working label, not a name. The last test
## holds a solo Jeanne's fight to what it was before any of this.
## Run: godot --headless --path . -s tests/caster_test.gd --quit-after 8000
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const LANES: PackedFloat32Array = [900.0, 950.0, 1000.0]
const DEPTHS: PackedFloat32Array = [0.8, 1.0, 1.2]
const L: int = Buttons.LEFT
const R: int = Buttons.RIGHT
const D: int = Buttons.DOWN
const A: int = Buttons.LIGHT
const H: int = Buttons.HEAVY
const S: int = Buttons.SPECIAL
const QCF: Array[int] = [D, D, D | R, D | R, R]
const CASTER_MOVES: Array[StringName] = [
	&"caster_tempest", &"caster_blast", &"caster_storm", &"caster_heal", &"caster_repel", &"caster_bolt",
]
const SPELLS: Array[String] = ["blast", "storm", "heal", "tempest"]

## A solo Jeanne's fight (`_jeanne_fight`), as the stage hashed it on the commit before the
## caster (1913f39): every hundredth tick, and the 600 ticks together. A change that is meant
## to alter her fight, the crowd or the level changes these too: the test prints what it got.
const JEANNE_MARKS: Array[int] = [1420370919, 2804337663, 2554592979, 2650745722, 2624460815, 3393877282]
const JEANNE_ALL: int = 94980071

var _failures: int = 0
var _combat: Combat
var _projectiles: Projectiles
var _made: Array[Fighter] = []
var _ticks: int = 0
## Where each burst was first seen, along the lane, and on which tick.
var _burst_x: Array[float] = []
var _burst_on: Array[int] = []


func _initialize() -> void:
	_tests()


func _tests() -> void:
	await process_frame
	PocStage.log_runs = false
	_test_the_file()
	_test_the_roster_and_the_select()
	_test_each_input_is_its_move()
	_test_the_bolt()
	_test_the_blast()
	_test_the_blast_from_a_side_lane()
	_test_repel_drops_a_spell_for_nothing()
	_test_the_storm()
	_test_the_tempest()
	_test_the_heal()
	_test_a_heal_is_for_its_own_team()
	_test_a_box_that_heals()
	_test_mana_refills()
	_test_two_casters_heal_each_other()
	_free_all()
	_test_the_stage_seats_two_casters()
	_test_a_solo_jeanne_fights_as_before()
	PocStage.mode = PocStage.Mode.BOSS_FIGHT
	PocStage.story = false
	PocStage.seat_devices = PackedInt32Array()
	PocStage.seat_characters = []
	PocStage.replay = null
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _free_all() -> void:
	for fighter in _made:
		fighter.free()
	_made.clear()
	if _projectiles != null:
		_projectiles.free()
	_projectiles = null
	_combat = null


## An empty fight, with room for a spell that reaches a screen away.
func _clear() -> void:
	_free_all()
	_projectiles = Projectiles.new()
	_projectiles.bounds = Vector2(-4000.0, 8000.0)
	_combat = Combat.new()
	_combat.projectiles = _projectiles
	_ticks = 0
	_burst_x.clear()
	_burst_on.clear()


func _fighter(x: float, team: int, lane: int, samples: Array, character: CharacterData = null) -> Fighter:
	var fighter := Fighter.new()
	fighter.team = team
	fighter.bounds = Vector2(0.0, 4000.0)
	if character != null:
		character.apply(fighter)
	fighter.projectiles = _projectiles
	fighter.setup(PlayerInput.new(_made.size() + 1, InputSource.Scripted.new(PackedInt32Array(samples))), LANES, lane, x)
	_combat.fighters.append(fighter)
	_made.append(fighter)
	return fighter


## A caster with a full bar, fed `samples` one a tick.
func _caster(x: float, samples: Array = [], lane: int = 1) -> Fighter:
	return _fighter(x, 1, lane, samples, Roster.CASTER)


## Someone with nothing to do but stand there: 200 health, no moves.
func _body(x: float, team: int, lane: int = 1, samples: Array = []) -> Fighter:
	var body := _fighter(x, team, lane, samples)
	body.max_health = 200
	body.health = 200
	return body


func _run(ticks: int) -> void:
	for i in ticks:
		_ticks += 1
		for fighter in _combat.fighters:
			fighter.tick()
		_projectiles.tick(_combat.fighters)
		_combat.resolve()
		for k in _projectiles.count():
			var at: float = snappedf(_projectiles.rect(k).get_center().x, 0.01)
			if _projectiles.kind(k) == Projectiles.Kind.BURST and not _burst_x.has(at):
				_burst_x.append(at)
				_burst_on.append(_ticks)


func _move(id: String) -> Move:
	return load("res://data/moves/caster/%s.tres" % id)


## `count` places along a lane: the first `first` pixels from `from`, each `step` further.
func _steps(from: float, first: float, step: float, count: int) -> Array[float]:
	var places: Array[float] = []
	for i in count:
		places.append(snappedf(from + first + i * step, 0.01))
	return places


func _name_of(fighter: Fighter) -> StringName:
	return fighter.move.id if fighter.move != null else &"nothing"


func _test_the_file() -> void:
	var caster: CharacterData = Roster.CASTER
	_check(caster.id == &"caster" and caster.display_name == "Caster" and caster.playable, "the caster can be picked, under its working label")
	_check(caster.skin == "res://assets/sprites/hauviette/village_green" and caster.portrait == null, "with a skin of its own (issue #255) and no portrait yet (%s)" % caster.skin)
	var skin: FighterSkin = FighterSkin.shared(caster.skin)
	_check(skin != null, "the skin loads")
	if skin != null:
		var lacking := PackedStringArray()
		for state: StringName in [&"idle", &"walk", &"crouch", &"jump", &"land", &"block", &"dodge", &"hurt", &"launched", &"knockdown", &"getup"]:
			if not skin.has(state):
				lacking.append(state)
		for move: Move in caster.moves:
			if not skin.has(move.id):
				lacking.append(move.id)
		_check(lacking.is_empty(), "with every state and an animation of its own for each move (lacking: %s)" % [lacking])
	var tint: Color = caster.figure_color
	_check(tint.a == 1.0 and tint.b > tint.r and tint.r > tint.g, "in violet (%s)" % tint)
	_check(not PocStage.PLAYER_COLORS.has(tint), "which is no player's colour")
	_check(caster.max_health == 70 and caster.max_guard == 60 and not caster.taunts, "health 70, guard bar 60, no taunt")
	_check(caster.walk_speed == 5.5 and caster.run_speed == 9.0 and caster.lane_change_ticks == 12, "walk 5.5, run 9, a lane change of 12 ticks")
	_check(caster.max_mana == 100 and caster.mana_regen_every == 5 and caster.starts_full, "mana 100 that refills a point every 5 ticks, and starts full")
	var ids: Array[StringName] = []
	for move in caster.moves:
		ids.append(move.id)
	_check(ids == CASTER_MOVES, "its six moves, the super first and the plain buttons last (%s)" % [ids])
	var bolt: Move = _move("bolt")
	_check(bolt.projectile_hit.damage == 8 and bolt.projectile_frame == 9 and bolt.total_frames == 26 and bolt.mana_cost == 0, "the bolt: 8 damage, out on tick 9 of 26, free")
	_check(bolt.projectile_kind == Projectiles.Kind.FIREBALL and bolt.projectile_lane_reach == 0 and not bolt.projectile_all_lanes, "a shot along its lane")
	var repel: Move = _move("repel")
	_check(repel.projectile_hit.damage == 6 and repel.projectile_frame == 4 and repel.total_frames == 30 and repel.mana_cost == 0, "the repel: 6 damage, out on tick 4 of 30, free")
	_check(repel.projectile_kind == Projectiles.Kind.BURST and repel.projectile_offset.x == 0.0 and repel.projectile_lane_reach == 1, "a burst around the caster, its lane and the lanes beside")
	var blast: Move = _move("blast")
	var hers: Move = load("res://data/moves/poc/blast_heavy.tres")
	_check(blast.projectile_hit.damage == 60 and blast.projectile_hit.damage == 2 * hers.projectile_hit.damage, "the blast: 60 damage, twice Jeanne's")
	_check(blast.projectile_frame == 40 and blast.mana_cost == 35 and blast.projectile_offset.x == 450.0, "after 40 ticks, 450 pixels ahead, for 35 mana")
	_check(is_equal_approx(blast.projectile_size, 1.2 * hers.projectile_size), "a fifth wider than her heavy blast (%.1f against %.1f)" % [blast.projectile_size, hers.projectile_size])
	_check(blast.projectile_hit.launch > 0.0 and not blast.projectile_hit.grounded_only and blast.projectile_lane_reach == 1, "it launches, in the air too, its lane and the lanes beside")
	var storm: Move = _move("storm")
	_check(storm.projectile_hit.damage == 35 and storm.projectile_frame == 30 and storm.mana_cost == 35, "the storm: 35 damage a bolt, after 30 ticks, 35 mana")
	_check(storm.projectile_count == 5 and storm.projectile_interval == 8 and storm.projectile_offset.x == 250.0 and storm.projectile_step == 170.0, "five bolts, one every 8 ticks, from 250 ahead and 170 further each")
	_check(storm.projectile_lane_reach == 1 and not storm.projectile_hit.grounded_only, "the same lanes, in the air too")
	var heal: Move = _move("heal")
	_check(heal.projectile_hit.heals and heal.projectile_hit.damage == 35 and heal.projectile_frame == 30 and heal.mana_cost == 50, "the heal: 35 health, after 30 ticks, 50 mana")
	_check(heal.projectile_kind == Projectiles.Kind.BURST and heal.projectile_offset.x == 0.0 and heal.projectile_lane_reach == 1, "a burst around the caster, the same lanes")
	var tempest: Move = _move("tempest")
	_check(tempest.projectile_hit.damage == 50 and tempest.projectile_count == 12 and tempest.mana_cost == 100, "the tempest: twelve bolts of 50, for the whole bar")
	_check(tempest.motion == PackedInt32Array([2, 3, 6, 2, 3, 6]) and tempest.button == H, "on the fireball motion twice, then heavy")
	_check(tempest.projectile_step * tempest.projectile_count == 1920.0 and tempest.projectile_lane_reach == 1, "across the width of a screen, the same lanes")
	for move in caster.moves:
		_check(move.projectile_hit.mana == 0, "%s pays no mana: the bar fills by itself" % move.id)
		_check(move.projectile_art == &"" and move.projectile_hit.impact_art == &"", "%s has no art of its own" % move.id)
	for id in SPELLS:
		var spell: Move = _move(id)
		_check(spell.can_cancel_into_id(&"caster_repel", 0, false) and spell.can_cancel_into_id(&"caster_repel", spell.projectile_frame - 1, false), "the %s can be cut into the repel all through its wind-up, on a whiff" % id)
		_check(not spell.can_cancel_into_id(&"caster_repel", spell.projectile_frame, false), "and no longer once it leaves")
	# What every move and hit had before says nothing new.
	var plain_hit := HitBox.new()
	var plain_move := Move.new()
	_check(not plain_hit.heals and plain_move.projectile_step == 0.0, "a hit heals nobody and a move's projectiles leave from one place unless they say so")
	for move in Roster.JEANNE.moves:
		var heals: bool = move.projectile_hit != null and move.projectile_hit.heals
		for box in move.hit_boxes:
			heals = heals or box.heals
		_check(not heals and move.projectile_step == 0.0, "%s is as it was" % move.id)


func _test_the_roster_and_the_select() -> void:
	_check(Roster.ALL.size() >= 2 and Roster.ALL[0] == Roster.JEANNE and Roster.ALL[1] == Roster.CASTER, "the caster is second in the roster, after Jeanne")
	_check(Roster.by_id(&"caster") == Roster.CASTER, "and found by its id")
	_check(Roster.first_free([Roster.JEANNE]) == Roster.CASTER, "who joins a fight Jeanne is in is the caster")
	var select: CharacterSelect = (load("res://scenes/main/character_select/character_select.tscn") as PackedScene).instantiate()
	root.add_child(select)
	_check(select.is_lit(1) and select.character_at(1) == Roster.CASTER, "the select's second cell is the caster's, and lit")
	select.move(1, 0)
	_check(select.name_shown() == "Caster", "under its working label (%s)" % select.name_shown())
	select.free()


func _test_each_input_is_its_move() -> void:
	var asks: Dictionary[StringName, Array] = {
		&"caster_bolt": [A],
		&"caster_repel": [H],
		&"caster_blast": [S],
		&"caster_storm": [R, R, R | S],
		&"caster_heal": [D, D, D | S],
		&"caster_tempest": QCF + QCF + [R | H],
	}
	for id: StringName in asks:
		_clear()
		var caster := _caster(600.0, asks[id])
		_run(asks[id].size() + 1)
		_check(_name_of(caster) == id, "%s starts the %s (got %s)" % [asks[id], id, _name_of(caster)])
	_clear()
	var back := _caster(600.0, [L, L | S])
	_run(3)
	_check(_name_of(back) == &"caster_storm" and back.facing == 1, "Special with back is the storm too, cast the way the caster faces (got %s)" % _name_of(back))
	_clear()
	var dry := _caster(600.0, QCF + QCF + [R | H])
	dry.mana = 90
	_run(12)
	_check(_name_of(dry) == &"caster_repel", "without the whole bar, the super's heavy is the repel (got %s)" % _name_of(dry))
	_clear()
	var short := _caster(600.0, [S])
	short.mana = 34
	_run(3)
	_check(short.move == null, "a blast the bar can't pay does not start")


func _test_the_bolt() -> void:
	_clear()
	var caster := _caster(600.0, [A])
	var first := _body(1000.0, 2)
	var behind_it := _body(1200.0, 2)
	var beside := _body(1000.0, 2, 0)
	_run(9)
	_check(_projectiles.count() == 0, "the bolt has not left after 9 ticks")
	_run(2)
	_check(_projectiles.count() == 1 and _projectiles.kind(0) == Projectiles.Kind.FIREBALL, "it is out on tick 9 of the move")
	_run(60)
	_check(first.health == 200 - 8 and first.hits_taken == 1, "the first body in its lane takes 8 (health %d)" % first.health)
	_check(behind_it.hits_taken == 0 and beside.hits_taken == 0, "the one behind it and the lane beside take nothing")
	_check(caster.mana == caster.max_mana, "and it is free")


func _test_the_blast() -> void:
	_clear()
	# The one in the air jumps four ticks before the blast leaves, and is well off the ground when it does.
	var jump: Array = []
	jump.resize(37)
	jump.fill(0)
	jump.append(Buttons.JUMP)
	var caster := _caster(600.0, [S])
	var ahead := _body(1300.0, 2)
	var up := _body(1050.0, 2, 0)
	var down := _body(900.0, 2, 2)
	var in_the_air := _body(1050.0, 2, 1, jump)
	var behind := _body(480.0, 2)
	_run(41)
	_check(_name_of(caster) == &"caster_blast" and _projectiles.count() == 0 and caster.mana == 100, "after 40 ticks of wind-up nothing has left and nothing is paid")
	_check(in_the_air.is_off_the_ground(), "one body is in the air as the blast comes")
	_run(1)
	_check(_projectiles.count() == 1 and _projectiles.kind(0) == Projectiles.Kind.BURST, "then the blast leaves")
	_check(is_equal_approx(_projectiles.rect(0).get_center().x, 600.0 + 450.0), "centred 450 pixels ahead (%.0f)" % _projectiles.rect(0).get_center().x)
	_check(caster.mana == 65, "and 35 mana is taken as it leaves (%d)" % caster.mana)
	_check(in_the_air.hits_taken == 1 and in_the_air.health == 140 and in_the_air.state == Body.State.LAUNCHED, "it hits the body in the air for 60 (health %d, %s)" % [in_the_air.health, Body.STATE_NAMES[in_the_air.state]])
	_run(20)
	for body: Fighter in [ahead, up, down]:
		_check(body.hits_taken == 1 and body.health == 140, "a body in lane %d, %d pixels ahead, takes 60 once (health %d, %d hits)" % [body.lane, int(body.x) - 600, body.health, body.hits_taken])
		_check(body.state == Body.State.LAUNCHED or body.state == Body.State.KNOCKDOWN, "and is launched (%s)" % Body.STATE_NAMES[body.state])
	_check(behind.hits_taken == 0, "the one behind the caster is out of it")
	_check(in_the_air.hits_taken == 1, "and nobody takes it twice")


func _test_the_blast_from_a_side_lane() -> void:
	_clear()
	var caster := _caster(600.0, [S], 0)
	var own := _body(1050.0, 2, 0)
	var beside := _body(1050.0, 2, 1)
	var far := _body(1050.0, 2, 2)
	_run(70)
	_check(own.health == 140 and beside.health == 140, "from the back lane the blast hits its lane and the middle one")
	_check(far.hits_taken == 0 and far.health == 200, "and not the front lane, two lanes away")
	_check(caster.mana > 65 and caster.mana < 100, "the bar has begun to fill again (%d)" % caster.mana)


func _test_repel_drops_a_spell_for_nothing() -> void:
	_clear()
	var samples: Array = [S]
	samples.resize(20)
	for i in range(1, 20):
		samples[i] = 0
	samples.append(H)
	var caster := _caster(600.0, samples)
	var close := _body(720.0, 2)
	var close_behind := _body(480.0, 2, 0)
	var where_the_blast_was_going := _body(1250.0, 2)
	_run(20)
	_check(_name_of(caster) == &"caster_blast", "the caster is winding up a blast")
	_run(2)
	_check(_name_of(caster) == &"caster_repel", "heavy in the wind-up starts the repel (got %s)" % _name_of(caster))
	_run(5)
	_check(_projectiles.count() == 1 and is_equal_approx(_projectiles.rect(0).get_center().x, 600.0), "whose burst is out four ticks later, around the caster")
	_run(50)
	_check(caster.mana == 100, "the blast it dropped cost nothing (%d)" % caster.mana)
	_check(where_the_blast_was_going.hits_taken == 0, "and never left")
	_check(close.health == 200 - 6 and close.x > 720.0 + 100.0, "the one in front takes 6 and is pushed well away (health %d, at %d)" % [close.health, int(close.x)])
	_check(close_behind.health == 200 - 6 and close_behind.x < 480.0 - 100.0, "and the one behind, in the lane beside, is pushed the other way (at %d)" % int(close_behind.x))
	_check(caster.spell_cut_ticks == 0, "nothing says a hit cut the spell: the caster did")


func _test_the_storm() -> void:
	_clear()
	var caster := _caster(600.0, [R, R, R | S])
	var under_the_second := _body(611.0 + 250.0 + 170.0, 2)
	var in_the_lane_beside := _body(611.0 + 250.0 + 3 * 170.0, 2, 2)
	_run(33)
	_check(_burst_x.is_empty() and caster.mana == 100, "the storm winds up for 30 ticks, unpaid")
	_run(60)
	# The two ticks of forward before the press walked the caster a little.
	_check(_burst_x == _steps(caster.x, 250.0, 170.0, 5), "five bolts fall, the first 250 pixels ahead and each 170 further (%s from %.1f)" % [_burst_x, caster.x])
	var every_eight: bool = _burst_on.size() == 5
	for i in range(1, _burst_on.size()):
		every_eight = every_eight and _burst_on[i] - _burst_on[i - 1] == 8
	_check(every_eight and _burst_on[0] == 34, "one every 8 ticks from the 30th of the move (%s)" % [_burst_on])
	_check(under_the_second.hits_taken == 1 and under_the_second.health == 200 - 35, "a body where the second falls takes its 35, once (health %d, %d hits)" % [under_the_second.health, under_the_second.hits_taken])
	_check(in_the_lane_beside.health == 200 - 35, "and so does one in the lane beside, under the fourth")
	_check(caster.mana > 65 - 2 and caster.mana < 100, "the five cost 35 together, taken once (%d)" % caster.mana)
	# Facing left, they march left.
	_clear()
	var left := _caster(2000.0, [L, L | S])
	left.facing = -1
	_run(95)
	_check(left.x < 2000.0 and _burst_x == _steps(left.x, -250.0, -170.0, 5), "a caster facing left sends them left (%s from %.1f)" % [_burst_x, left.x])
	# In a lane drawn smaller, the whole spell is smaller with its caster, as every offset is.
	_clear()
	var small := _caster(600.0, [R, R, R | S], 0)
	small.set_lanes(LANES, DEPTHS)
	_run(95)
	_check(_burst_x == _steps(small.x, 200.0, 136.0, 5), "in a lane at four fifths of the size, the steps are four fifths too (%s from %.1f)" % [_burst_x, small.x])


func _test_the_tempest() -> void:
	_clear()
	var caster := _caster(100.0, QCF + QCF + [R | H])
	var bodies: Array[Fighter] = [_body(400.0, 2), _body(1100.0, 2, 0), _body(1900.0, 2, 2)]
	var behind := _body(0.0, 2)
	_run(12)
	_check(_name_of(caster) == &"caster_tempest" and caster.mana == 100, "the super starts on a full bar, unpaid while it winds up")
	_run(140)
	_check(caster.move == null, "and is over")
	var step: float = _move("tempest").projectile_step
	var even: bool = _burst_x.size() == 12
	for i in range(1, _burst_x.size()):
		even = even and is_equal_approx(_burst_x[i] - _burst_x[i - 1], step)
	_check(even, "twelve bolts, each a step further than the last (%s)" % [_burst_x])
	_check(_burst_x.size() == 12 and _burst_x[0] > caster.x and _burst_x[11] - _burst_x[0] == 1760.0, "from the caster across the width of a screen")
	for body in bodies:
		_check(body.hits_taken >= 1 and body.health <= 200 - 50, "a body %d pixels ahead in lane %d takes a bolt's 50 (health %d)" % [int(body.x) - 100, body.lane, body.health])
	_check(behind.hits_taken == 0, "the one behind the caster takes nothing")
	# 152 ticks in, the bar emptied 29 ticks after the start and has had time for a few points.
	_check(caster.mana < 30, "it took the whole bar as the first bolt left (%d)" % caster.mana)


func _test_the_heal() -> void:
	_clear()
	var caster := _caster(600.0, [D, D, D | S])
	caster.health = 30
	var ally := _body(700.0, 1)
	ally.health = 40
	var nearly_full := _body(500.0, 1, 2)
	nearly_full.health = 190
	var enemy := _body(650.0, 2)
	enemy.health = 20
	var down := _body(640.0, 1)
	down.health = 0
	down.state = Body.State.DEAD
	var too_far := _body(1200.0, 1)
	too_far.health = 40
	_run(33)
	_check(_name_of(caster) == &"caster_heal" and caster.mana == 100 and caster.health == 30, "the heal winds up for 30 ticks, unpaid")
	_run(1)
	_check(caster.mana == 50, "50 mana as it leaves (%d)" % caster.mana)
	_check(is_equal_approx(_projectiles.rect(0).get_center().x, 600.0), "a burst around the caster")
	_run(30)
	_check(caster.health == 65, "the caster gets 35 back (health %d)" % caster.health)
	_check(ally.health == 75, "and so does an ally in reach (health %d)" % ally.health)
	_check(nearly_full.health == 200, "never over the maximum, in the lane beside (health %d)" % nearly_full.health)
	_check(enemy.health == 20 and enemy.hits_taken == 0 and enemy.state == Body.State.IDLE, "an enemy in the middle of it gets nothing and feels nothing (health %d)" % enemy.health)
	_check(too_far.health == 40, "nor does an ally out of reach")
	_check(down.health == 0 and down.state == Body.State.DEAD, "one who is down stays down: raising them is another piece's")
	_check(ally.hits_taken == 0 and ally.state == Body.State.IDLE and ally.hitstop == 0 and ally.combo_hits == 0, "a heal is no hit: no stun, no freeze, nothing counted")
	_check(caster.hits_taken == 0 and _combat.combo_of(caster) == 0 and _combat.shake == 0.0, "no combo and no shake for it either")
	# The far lane from a side lane is out of it, and a second cast heals again.
	_clear()
	caster = _caster(600.0, [D, D, D | S], 0)
	var beside := _body(650.0, 1, 1)
	beside.health = 100
	var far := _body(650.0, 1, 2)
	far.health = 100
	_run(70)
	_check(beside.health == 135 and far.health == 100, "from the back lane it reaches the middle lane and not the front one (%d, %d)" % [beside.health, far.health])
	# An ally knocked down, or in a dash's invincible ticks, is healed all the same.
	_clear()
	caster = _caster(600.0, [D, D, D | S])
	var floored := _body(700.0, 1)
	floored.health = 40
	floored.knockdown_ticks = 200
	floored.state = Body.State.KNOCKDOWN
	_run(70)
	_check(floored.health == 75 and not floored.can_be_hit(), "an ally on the floor, whom no hit reaches, is healed (health %d)" % floored.health)


func _test_a_heal_is_for_its_own_team() -> void:
	_clear()
	var player := _body(700.0, 1)
	player.health = 40
	var enemy := _body(640.0, 2)
	enemy.health = 20
	# The same heal, sent by the other team and by nobody in particular.
	_projectiles.spawn_from(_move("heal"), Vector2(600.0, LANES[1] - 130.0), 1, 2, 1, 1.0)
	_run(30)
	_check(enemy.health == 55 and player.health == 40, "a heal of the other team heals its own and not the players (%d, %d)" % [enemy.health, player.health])


## A move's own box can heal too: the rule is the hit's, wherever the hit is.
func _test_a_box_that_heals() -> void:
	_clear()
	var box := HitBox.new()
	box.first_frame = 2
	box.last_frame = 6
	box.rect = Rect2(-300.0, -260.0, 600.0, 260.0)
	box.damage = 10
	box.hitstun = 30
	box.hitstop = 8
	box.knockback = 12.0
	box.heals = true
	var mend := Move.new()
	mend.id = &"test_mend"
	mend.total_frames = 12
	mend.hit_boxes = [box]
	var healer := _fighter(600.0, 1, 1, [A])
	healer.moves = [mend]
	healer.max_health = 100
	healer.health = 50
	var ally := _body(700.0, 1)
	ally.health = 50
	var other_lane := _body(700.0, 1, 0)
	other_lane.health = 50
	var enemy := _body(520.0, 2)
	_run(14)
	_check(ally.health == 60 and healer.health == 60, "a move's box that heals gives its damage back to an ally in it, and to its user, once (%d, %d)" % [ally.health, healer.health])
	_check(other_lane.health == 50, "in its own lane only, as a move's box hits")
	_check(enemy.health == 200 and enemy.hits_taken == 0 and enemy.state == Body.State.IDLE, "and does nothing to an enemy standing in it")
	_check(ally.state == Body.State.IDLE and healer.hitstop == 0 and not healer.swing_landed, "with no stun or freeze for anyone")


func _test_mana_refills() -> void:
	_clear()
	var caster := _caster(600.0)
	var jeanne := _fighter(900.0, 1, 1, [], Roster.JEANNE)
	caster.mana = 0
	jeanne.mana = 0
	_run(4)
	_check(caster.mana == 0, "no point before the fifth tick")
	_run(1)
	_check(caster.mana == 1, "the caster's mana refills a point on the fifth tick (%d)" % caster.mana)
	_run(45)
	_check(caster.mana == 10, "a point every 5 ticks (%d after 50)" % caster.mana)
	_check(jeanne.mana == 0, "Jeanne's bar does not fill by itself (%d)" % jeanne.mana)
	_run(480)
	_check(caster.mana == 100, "to the maximum and no further (%d)" % caster.mana)
	caster.mana = 50
	caster.health = 0
	caster.state = Body.State.DEAD
	_run(50)
	_check(caster.mana == 50, "one who is down gets nothing (%d)" % caster.mana)
	# A fight with no such fighter hashes without the clock; one with it, with.
	var bodies: Array[Body] = [jeanne]
	var before: int = StateHash.of(bodies, null)
	jeanne.mana_regen_ticks = 3
	_check(StateHash.of(bodies, null) == before, "the refill's clock is no part of the state of a fighter who has none")
	jeanne.mana_regen_ticks = 0
	caster.state = Body.State.IDLE
	bodies = [caster]
	before = StateHash.of(bodies, null)
	caster.mana_regen_ticks = (caster.mana_regen_ticks + 1) % 5
	_check(StateHash.of(bodies, null) != before, "and is part of a caster's")


## Two players as the same character (the plan's review focus 5): each its own bar and its
## own refill, and one heal reaches both.
func _test_two_casters_heal_each_other() -> void:
	_clear()
	var one := _caster(600.0, [D, D, D | S])
	var two := _caster(760.0)
	one.health = 20
	two.health = 20
	two.mana = 10
	_run(34)
	_check(one.mana == 50 and two.mana == 10 + 6, "the heal is paid by the one who cast it; the other's bar only fills (%d, %d)" % [one.mana, two.mana])
	_run(30)
	_check(one.health == 55 and two.health == 55, "and it heals them both (%d, %d)" % [one.health, two.health])
	_check(one.mana == 56 and two.mana == 22, "each bar goes on filling from where it was (%d, %d)" % [one.mana, two.mana])
	# Down, one stops filling; the other does not.
	two.state = Body.State.DEAD
	_run(50)
	_check(one.mana == 66 and two.mana == 22, "one down, the other still fills (%d, %d)" % [one.mana, two.mana])
	_check(one.moves == two.moves and one.mana_regen_ticks != -1, "they share one list of moves and nothing else")


func _scripted(samples: Array) -> InputSource:
	return InputSource.Scripted.new(PackedInt32Array(samples))


func _stage(mode: PocStage.Mode, devices: Dictionary[int, InputSource] = {}) -> PocStage:
	PocStage.mode = mode
	PocStage.story = false
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	stage.device_sources = devices
	root.add_child(stage)
	return stage


func _test_the_stage_seats_two_casters() -> void:
	PocStage.seat_devices = PackedInt32Array([7, 8])
	PocStage.seat_characters = [Roster.CASTER, Roster.CASTER]
	var stage := _stage(PocStage.Mode.MELEE, {7: _scripted([0, 0, S]), 8: _scripted([])})
	var one: Fighter = stage.players[0]
	var two: Fighter = stage.players[1]
	_check(stage.character_of(1) == Roster.CASTER and stage.character_of(2) == Roster.CASTER, "two players may both be the caster")
	_check(one.mana == 100 and two.mana == 100, "a caster starts the level with a full bar, where Jeanne starts at none (%d, %d)" % [one.mana, two.mana])
	_check(one.max_health == 70 and one.health == 70 and one.max_guard == 60 and not one.taunts and one.walk_speed == 5.5, "with the caster's numbers")
	_check(stage.views[0].skin == FighterSkin.shared(Roster.CASTER.skin) and stage.views[0].skin != null and stage.views[0].body_color == Roster.CASTER.figure_color, "in the caster's own skin, its violet kept for the plain figure")
	_check(stage.views[1].body_color != Roster.CASTER.figure_color and stage.views[1].tag_color == PocStage.PLAYER_COLORS[1], "the second leaning to its player's colour")
	for i in 50:
		stage.tick()
	# Out on tick 44, and two points back by tick 50.
	_check(one.mana == 65 + 2 and two.mana == 100, "one casts a blast and pays for it alone: each their own bar (%d, %d)" % [one.mana, two.mana])
	for i in 70:
		stage.tick()
	var hashed: int = stage.state_hash()
	var recorded: Replay = stage.recorded()
	stage.free()
	_check(recorded.characters == ({1: "caster", 2: "caster"} as Dictionary[int, String]), "a replay keeps that both were casters (%s)" % [recorded.characters])
	PocStage.replay = Replay.from_text(recorded.to_text())
	stage = _stage(PocStage.Mode.MELEE)
	for i in 120:
		stage.tick()
	_check(stage.character_of(1) == Roster.CASTER and stage.state_hash() == hashed, "and played back, the same fight to the tick")
	stage.free()
	PocStage.replay = null


func _hold(samples: PackedInt32Array, mask: int, ticks: int) -> void:
	for i in ticks:
		samples.append(mask)


## Ten seconds of a solo Jeanne in the level: walks, the light string, a heavy, the three
## light spells, a jump with an air light, a dash, lane changes and a held guard, twice over.
func _jeanne_fight() -> PackedInt32Array:
	var samples := PackedInt32Array()
	for round in 2:
		_hold(samples, R, 30)
		for i in 3:
			_hold(samples, A, 2)
			_hold(samples, 0, 12)
		_hold(samples, H, 2)
		_hold(samples, 0, 34)
		_hold(samples, D, 2)
		_hold(samples, D | S, 2)
		_hold(samples, 0, 28)
		_hold(samples, R, 3)
		_hold(samples, R | S, 2)
		_hold(samples, 0, 36)
		_hold(samples, S, 2)
		_hold(samples, 0, 38)
		_hold(samples, Buttons.JUMP, 2)
		_hold(samples, 0, 8)
		_hold(samples, A, 2)
		_hold(samples, 0, 30)
		_hold(samples, L | Buttons.DODGE, 2)
		_hold(samples, 0, 20)
		_hold(samples, Buttons.LANE_UP, 2)
		_hold(samples, 0, 14)
		_hold(samples, Buttons.LANE_DOWN, 2)
		_hold(samples, 0, 14)
		_hold(samples, Buttons.GUARD, 30)
		_hold(samples, 0, 6)
	return samples


## The rule every piece of the plan keeps: one player as Jeanne fights exactly as before, so
## the kept replays match without being blessed.
func _test_a_solo_jeanne_fights_as_before() -> void:
	PocStage.seat_devices = PackedInt32Array([7])
	PocStage.seat_characters = [Roster.JEANNE]
	var stage := _stage(PocStage.Mode.MELEE, {7: InputSource.Scripted.new(_jeanne_fight())})
	var all: Array[int] = []
	var marks: Array[int] = []
	for tick in 600:
		stage.tick()
		all.append(stage.state_hash())
		if (tick + 1) % 100 == 0:
			marks.append(stage.state_hash())
	stage.free()
	for i in marks.size():
		_check(marks[i] == JEANNE_MARKS[i], "a solo Jeanne's fight is what it was on tick %d (%d, was %d)" % [(i + 1) * 100, marks[i], JEANNE_MARKS[i]])
	_check(hash(all) == JEANNE_ALL, "and on every one of its 600 ticks (%d, was %d; marks now %s)" % [hash(all), JEANNE_ALL, marks])
