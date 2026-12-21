extends SceneTree
## Checks that the quick search for carried launches does exactly what the plain one does
## (issue #116). A launched body bowls over the small fry it flies into (issue #95);
## Combat finds them among the bodies listed in the cells around the flier, so a tick
## costs in line with the crowd and not with the fliers times the crowd. Here a Combat
## that resolves the carries both ways runs fights built to make many of them: heavy
## blasts, the super and heavy fireballs cast into dense piles in every lane, a boss and
## big dummies that fly too, barrels in the way, hurt boxes of several widths, piles
## against the stage's walls, ten lanes, a stage far from zero. Each time somebody is in
## the air, the carries are resolved the quick way, everything is put back, and they are
## resolved the plain way, every flier against every body: the same bodies must have been
## carried by the same fliers in the same order, with the same sparks and sounds, and
## every body and the combo counts left the same to the last bit. A few set pieces then
## cover what a fight does not: a body drawn far from where it stands and carried twice
## in one pass, a box wider than all the cells, and boxes that are nowhere at all.
## Run: godot --headless --path . -s tests/carries_linear_test.gd --quit-after 8000
## Exits with 1 if any check fails.

const LANES: PackedFloat32Array = [900.0, 950.0, 1000.0]
const SCALES: PackedFloat32Array = [0.8, 1.0, 1.2]
const KINDS: Array[CrowdKind] = [
	preload("res://data/enemies/small_fry.tres"), preload("res://data/enemies/fast.tres"),
	preload("res://data/enemies/shielded.tres"), preload("res://data/enemies/thrower.tres"),
]
const HOLDS: Array[int] = [
	0, 0, Buttons.LEFT, Buttons.RIGHT, Buttons.LEFT, Buttons.RIGHT, Buttons.GUARD,
	Buttons.LEFT | Buttons.DODGE, Buttons.RIGHT | Buttons.DODGE,
]
const TAPS: Array[int] = [0, Buttons.LIGHT, Buttons.LIGHT, Buttons.HEAVY, Buttons.LANE_UP, Buttons.LANE_DOWN]
## What the test casts for the players, from the moves' own data: the pile clearers.
const SPELLS: Array[Move] = [
	preload("res://data/moves/poc/blast_heavy.tres"), preload("res://data/moves/poc/super_fireball.tres"),
	preload("res://data/moves/poc/blast_heavy.tres"), preload("res://data/moves/poc/fireball_heavy.tres"),
	preload("res://data/moves/poc/blast_light.tres"), preload("res://data/moves/poc/missiles_heavy.tres"),
]
const BLAST: Move = preload("res://data/moves/poc/blast_heavy.tres")
## The small fry's own hurt box, then wider, narrower and lopsided ones: a lopsided box
## moves a long way when a hit turns the body round.
const PLAIN_BOX: Rect2 = Rect2(-55.0, -260.0, 110.0, 260.0)
const BOXES: Array[Rect2] = [
	PLAIN_BOX, PLAIN_BOX, PLAIN_BOX, Rect2(-170.0, -260.0, 340.0, 260.0), Rect2(-22.0, -260.0, 44.0, 260.0),
	Rect2(-20.0, -260.0, 190.0, 260.0), Rect2(-150.0, -200.0, 170.0, 200.0),
]
## A launch a carry does not reach (the Captain's): a body with it takes a carry standing,
## so a second flier can carry it again on the same tick.
const UNLIFTED: float = 20.0

var _failures: int = 0
var _ear: Ear


## Hit sparks that only remember where they were asked for, in order.
class Marks:
	extends HitSparks

	var at: PackedVector2Array = PackedVector2Array()
	var sizes: PackedFloat32Array = PackedFloat32Array()

	func spawn(where: Vector2, size: float, _blocked: bool = false) -> void:
		at.append(where)
		sizes.append(size)

	func forget() -> void:
		at.clear()
		sizes.clear()


## A Sounds that only remembers the cues it was asked for, in order. Never in the tree.
class Ear:
	extends Sounds

	var heard: Array[StringName] = []

	func _play(cue: StringName) -> void:
		heard.append(cue)


## A Combat that resolves the carries both ways and counts what differs.
class BothWays:
	extends Combat

	## Resolves with somebody flying, the carries the plain way landed in them, the
	## resolves with several carries, and the times a body was carried again by another
	## flier in the resolve it had just been carried in.
	var passes: int = 0
	var carries: int = 0
	var busy_passes: int = 0
	var carried_again: int = 0
	## Resolves where the quick way gave up and ran the plain one.
	var fell_back: int = 0
	var wrong: int = 0
	var first_wrong: String = ""
	var marks := Marks.new()
	var ear: Ear

	var _plain_runs: int = 0
	var _names: Dictionary[Script, Array] = {}

	func _init() -> void:
		sparks = marks

	func _resolve_carries() -> void:
		# With nobody flying fast and unfrozen there is nothing for the plain way to do, and
		# the quick way must do nothing either: every carry leaves a spark and a sound.
		var someone_flies: bool = false
		for body in fighters:
			if body.state == Body.State.LAUNCHED and body.hitstop == 0 and absf(body.flight_speed()) >= carry_min_speed:
				someone_flies = true
				break
		marks.forget()
		ear.heard.clear()
		if not someone_flies:
			super()
			if not marks.at.is_empty() or not ear.heard.is_empty():
				_differs("a carry landed with nobody flying")
			return
		passes += 1
		var before: Array = _everything()
		_plain_runs = 0
		super()
		if _plain_runs > 0:
			fell_back += 1
		var quick: Array = _everything()
		var quick_pairs: PackedInt32Array = _pairs(before)
		var quick_marks: PackedByteArray = var_to_bytes([marks.at, marks.sizes])
		var quick_heard: Array[StringName] = ear.heard.duplicate()
		_put_back(before)
		marks.forget()
		ear.heard.clear()
		_resolve_carries_pairwise()
		var pairs: PackedInt32Array = _pairs(before)
		@warning_ignore("integer_division")
		var landed: int = pairs.size() / 2
		carries += landed
		if landed > 1:
			busy_passes += 1
			for i in landed:
				for j in i:
					if pairs[j * 2 + 1] == pairs[i * 2 + 1]:
						carried_again += 1
						break
		if quick_pairs != pairs:
			_differs("the fliers and whom they carried, in order: quick %s, plain %s" % [quick_pairs, pairs])
		elif quick_marks != var_to_bytes([marks.at, marks.sizes]):
			_differs("the sparks: quick %s, plain %s" % [bytes_to_var(quick_marks), [marks.at, marks.sizes]])
		elif quick_heard != ear.heard:
			_differs("the sounds: quick %s, plain %s" % [quick_heard, ear.heard])
		else:
			_compare(quick)

	func _resolve_carries_pairwise() -> void:
		_plain_runs += 1
		super()

	func _differs(what: String) -> void:
		wrong += 1
		if first_wrong.is_empty():
			first_wrong = "resolve %d, %s" % [_tick, what]

	## The names of everything a body's scripts keep, the same list for every body of a kind.
	func _names_of(body: Body) -> Array:
		var script: Script = body.get_script()
		if not _names.has(script):
			var names: Array[StringName] = []
			for property in body.get_property_list():
				if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
					names.append(StringName(property.name))
			_names[script] = names
		return _names[script]

	## Everything a carry could change: the shake, the combo counts, and for every body
	## where it is drawn and all its scripts keep.
	func _everything() -> Array:
		var all: Array = [shake, _combo.duplicate(), _last_hit.duplicate()]
		for body in fighters:
			var kept: Array = [body.position, body.scale, body.z_index]
			for name: StringName in _names_of(body):
				var value: Variant = body.get(name)
				var type: int = typeof(value)
				if type == TYPE_ARRAY or type == TYPE_DICTIONARY or type >= TYPE_PACKED_BYTE_ARRAY:
					value = value.duplicate()
				kept.append(value)
			all.append(kept)
		return all

	func _put_back(all: Array) -> void:
		shake = all[0]
		_combo = all[1].duplicate()
		_last_hit = all[2].duplicate()
		for i in fighters.size():
			var body: Body = fighters[i]
			var kept: Array = all[3 + i]
			body.position = kept[0]
			body.scale = kept[1]
			body.z_index = kept[2]
			var names: Array = _names_of(body)
			for n in names.size():
				var value: Variant = kept[3 + n]
				var type: int = typeof(value)
				if type == TYPE_ARRAY or type == TYPE_DICTIONARY or type >= TYPE_PACKED_BYTE_ARRAY:
					value = value.duplicate()
				body.set(names[n], value)

	## Who carried whom since `before`, as pairs of numbers in `fighters`, flier then
	## carried: the fliers in the order they are looked at, each one's carries in the
	## order it landed them. Read from what each body's `carried` list gained.
	func _pairs(before: Array) -> PackedInt32Array:
		var pairs := PackedInt32Array()
		for i in fighters.size():
			var had: Array = before[3 + i][3 + _names_of(fighters[i]).find(&"carried")]
			var has: Array[Body] = fighters[i].carried
			var from: int = had.size() if has.size() >= had.size() and has.slice(0, had.size()) == had else 0
			for j in range(from, has.size()):
				pairs.append(i)
				pairs.append(fighters.find(has[j]))
		return pairs

	## Whether everything is now as it was in `quick`, taken after the quick way. Compared
	## as bytes: a number to its last bit (a NaN equals itself, 0.0 is not -0.0), an object
	## as which object it is.
	func _compare(quick: Array) -> void:
		var plain: Array = _everything()
		if var_to_bytes(quick) == var_to_bytes(plain):
			return
		for i in plain.size():
			for n in plain[i].size() if i >= 3 else 1:
				var was: Variant = quick[i][n] if i >= 3 else quick[i]
				var now: Variant = plain[i][n] if i >= 3 else plain[i]
				if var_to_bytes(was) == var_to_bytes(now):
					continue
				var what: String = ["the shake", "the combo counts", "the combos' last hits"][i] if i < 3 else "body %d's %s" % [
					i - 3, ["position", "scale", "z_index"][n] if n < 3 else String(_names_of(fighters[i - 3])[n - 3]),
				]
				_differs("%s: quick %s, plain %s" % [what, was, now])
				return


## What a fight is made of.
class Fight:
	var players: int = 1
	var bodies: int = 120
	var ticks: int = 300
	var stage: Vector2 = Vector2(0.0, 1920.0)
	var lanes: int = 3
	## Ticks between two spells cast for a player.
	var cast_every: int = 20
	## A boss (larger, lifted only by the heavy spells), big dummies and barrels among the crowd.
	var boss: bool = false
	var dummies: int = 0
	var barrels: int = 0
	## Small fry get hurt boxes of several widths and shapes.
	var odd_boxes: bool = false
	## One small fry in this many takes a carry standing. 0 for none.
	var unlifted_one_in: int = 0
	## Now and then a third of the crowd and the first player are put against a wall, and a blast cast there.
	var to_the_walls: bool = false
	## The hitstop a carry gives: 0 lets a carried body carry the next on the same tick.
	var carry_hitstop: int = 3
	## The fewest carries, and resolves with several, for the fight to count as a check.
	# Floors, far under today's counts (150 to 700 carries, 30 to 100 busy resolves): they say
	# the fight was not empty, and must not fail when a change to the fight moves the counts.
	var least_carries: int = 60
	var least_busy: int = 12


func _initialize() -> void:
	_ear = Ear.new()
	Sounds._instance = _ear
	_test_a_knight_casting_into_a_pile()
	_test_three_players_a_boss_dummies_and_barrels()
	_test_boxes_of_every_width_and_bodies_that_stay_standing()
	_test_piles_against_the_walls()
	_test_ten_lanes()
	_test_a_stage_far_from_zero()
	_test_a_carry_that_does_not_freeze()
	_test_a_body_drawn_far_from_where_it_stands()
	_test_a_box_wider_than_all_the_cells()
	_test_a_body_nowhere_means_the_plain_way()
	_test_a_body_left_nowhere_by_a_carry()
	_test_a_flier_left_nowhere_by_a_carry()
	Sounds._instance = null
	_ear.free()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _combat() -> BothWays:
	var combat := BothWays.new()
	combat.ear = _ear
	return combat


## One fight, the carries resolved both ways: players fed inputs drawn from `fight_seed`,
## small fry all over the stage, the dead replaced, and a spell cast for a player every
## few ticks. Returns its Combat for more checks.
func _fight(what: String, fight_seed: int, fight: Fight) -> BothWays:
	var rng := RandomNumberGenerator.new()
	rng.seed = fight_seed
	var lanes := PackedFloat32Array()
	var scales := PackedFloat32Array()
	for i in fight.lanes:
		lanes.append(LANES[i] if fight.lanes == 3 else 880.0 + 14.0 * i)
		scales.append(SCALES[i] if fight.lanes == 3 else 0.8 + 0.045 * i)
	var low: float = fight.stage.x
	var high: float = fight.stage.y
	var width: float = high - low
	# The carry's hit is one resource shared by every Combat: changed for this fight only.
	var carry: HitBox = Combat.CARRY
	var carry_hitstop: int = carry.hitstop
	carry.hitstop = fight.carry_hitstop
	var projectiles := Projectiles.new()
	projectiles.bounds = fight.stage
	var combat: BothWays = _combat()
	combat.projectiles = projectiles
	var players: Array[Body] = []
	for p in fight.players:
		var player := Fighter.new()
		player.max_health = 0 if p == 0 else 150
		player.taunts = p == 0
		player.bounds = Vector2(low + 120.0, high - 120.0)
		player.moves = [load("res://data/moves/poc/light.tres"), load("res://data/moves/poc/heavy.tres")]
		player.projectiles = projectiles
		var samples := PackedInt32Array()
		while samples.size() < fight.ticks:
			var held: int = HOLDS[rng.randi_range(0, HOLDS.size() - 1)]
			var tap: int = TAPS[rng.randi_range(0, TAPS.size() - 1)]
			var every: int = rng.randi_range(8, 30)
			for i in rng.randi_range(10, 70):
				samples.append(held | (tap if i % every == 0 else 0))
		player.setup(PlayerInput.new(p + 1, InputSource.Scripted.new(samples)), lanes, rng.randi_range(0, fight.lanes - 1), low + rng.randf_range(width * 0.3, width * 0.7))
		player.set_lanes(lanes, scales)
		players.append(player)
	# The boss goes before the crowd in the order of the bodies, the dummies and barrels after.
	var big: Array[Body] = []
	if fight.boss:
		var boss: Fighter = _big(lanes, scales, fight, rng)
		boss.size = 1.3
		boss.launch_resist = UNLIFTED
		boss.set_lanes(lanes, scales)
		big.append(boss)
	var others: Array[Body] = []
	for i in fight.dummies:
		others.append(_big(lanes, scales, fight, rng))
	var barrels: Array[Prop] = []
	for i in fight.barrels:
		var barrel := Prop.new()
		barrel.bounds = fight.stage
		barrels.append(barrel)
		others.append(barrel)
	var crowd := CrowdDirector.new()
	crowd.capacity = fight.bodies
	crowd.setup(lanes, scales, fight.stage)
	crowd.targets = players
	crowd.projectiles = projectiles
	var bodies: Array[Body] = []
	for t in fight.ticks:
		while crowd.count() < fight.bodies:
			var x: float = low + rng.randf_range(10.0, width - 10.0)
			var body: CrowdBody = crowd.spawn(rng.randi_range(0, fight.lanes - 1), x, 1 if x < low + width * 0.5 else -1, KINDS[rng.randi_range(0, KINDS.size() - 1)])
			if body == null:
				break
			# A pooled body keeps what it was given the last time: set both every time.
			body.hurt_box = BOXES[rng.randi_range(0, BOXES.size() - 1)] if fight.odd_boxes else PLAIN_BOX
			body.launch_resist = UNLIFTED if fight.unlifted_one_in > 0 and rng.randi_range(1, fight.unlifted_one_in) == 1 else 0.0
		if t % 120 == 0:
			for barrel in barrels:
				barrel.revive(lanes, scales, rng.randi_range(0, fight.lanes - 1), low + rng.randf_range(200.0, width - 200.0), Prop.Kind.BARREL)
		var caster: Fighter = players[rng.randi_range(0, players.size() - 1)] as Fighter
		if fight.to_the_walls and t % 90 == 30:
			# A third of the crowd and the first player against a wall, by their `x` alone as
			# the spacing moves them: they are drawn where they were until they next move.
			@warning_ignore("integer_division")
			var right_wall: bool = (t / 90) % 2 == 0
			var alive: Array[CrowdBody] = crowd.alive()
			for i in alive.size():
				if i % 3 == 0:
					alive[i].x = high - rng.randf_range(0.0, 280.0) if right_wall else low + rng.randf_range(0.0, 280.0)
			caster = players[0] as Fighter
			caster.x = high - 330.0 if right_wall else low + 330.0
			_cast(BLAST, caster, projectiles)
		elif t % fight.cast_every == fight.cast_every - 1:
			_cast(SPELLS[rng.randi_range(0, SPELLS.size() - 1)], caster, projectiles)
		for player in players:
			player.tick()
		for body in big:
			body.tick()
		for body in others:
			body.tick()
		crowd.tick()
		bodies.clear()
		bodies.append_array(players)
		bodies.append_array(big)
		bodies.append_array(crowd.alive())
		bodies.append_array(others)
		combat.fighters = bodies
		projectiles.tick(bodies)
		combat.resolve()
	_check(combat.wrong == 0, "%s: the quick search lands the carries the plain one lands (%d of %d resolves differ; the first: %s)" % [what, combat.wrong, combat.passes, combat.first_wrong])
	_check(combat.carries >= fight.least_carries, "%s: the fight is full of carries (%d, at least %d wanted)" % [what, combat.carries, fight.least_carries])
	_check(combat.busy_passes >= fight.least_busy, "%s: and of resolves with several at once (%d, at least %d wanted)" % [what, combat.busy_passes, fight.least_busy])
	_check(combat.fell_back == 0, "%s: the quick search never fell back on the plain one (%d times)" % [what, combat.fell_back])
	print("%s: %d carries in %d resolves with somebody flying, %d with several, %d bodies carried twice in one" % [what, combat.carries, combat.passes, combat.busy_passes, combat.carried_again])
	carry.hitstop = carry_hitstop
	for player in players:
		player.free()
	for body in big:
		body.free()
	for body in others:
		body.free()
	crowd.free()
	projectiles.free()
	combat.marks.free()
	return combat


## A full fighter of the crowd's team standing somewhere on the stage: a big dummy.
func _big(lanes: PackedFloat32Array, scales: PackedFloat32Array, fight: Fight, rng: RandomNumberGenerator) -> Fighter:
	var dummy := Fighter.new()
	dummy.team = 2
	dummy.bounds = fight.stage
	dummy.setup(PlayerInput.new(0, InputSource.new()), lanes, rng.randi_range(0, fight.lanes - 1), fight.stage.x + rng.randf_range(0.3, 0.7) * (fight.stage.y - fight.stage.x))
	dummy.set_lanes(lanes, scales)
	return dummy


## Sends out what `move` describes from where `caster` stands, as the fighter would.
func _cast(move: Move, caster: Fighter, projectiles: Projectiles) -> void:
	for i in maxi(move.projectile_count, 1):
		var offset: Vector2 = move.projectile_offset * caster.depth_scale
		offset.x *= caster.facing
		projectiles.spawn_from(move, Vector2(caster.x, caster.position.y) + offset, caster.lane, caster.team, caster.facing, caster.depth_scale, i, caster)


func _test_a_knight_casting_into_a_pile() -> void:
	_fight("a knight casting into a pile", 11, Fight.new())


func _test_three_players_a_boss_dummies_and_barrels() -> void:
	var fight := Fight.new()
	fight.players = 3
	fight.bodies = 180
	fight.stage = Vector2(0.0, 3840.0)
	fight.cast_every = 8
	fight.boss = true
	fight.dummies = 3
	fight.barrels = 8
	_fight("three players, a boss, dummies and barrels", 23, fight)


func _test_boxes_of_every_width_and_bodies_that_stay_standing() -> void:
	var fight := Fight.new()
	fight.players = 2
	fight.bodies = 150
	fight.stage = Vector2(0.0, 2400.0)
	fight.boss = true
	fight.dummies = 2
	fight.barrels = 4
	fight.odd_boxes = true
	fight.unlifted_one_in = 3
	var combat: BothWays = _fight("boxes of every width, bodies that stay standing", 37, fight)
	_check(combat.carried_again >= 20, "boxes of every width: bodies that stay standing are carried again by the next flier on the same tick (%d times)" % combat.carried_again)


func _test_piles_against_the_walls() -> void:
	var fight := Fight.new()
	fight.bodies = 140
	fight.ticks = 330
	fight.odd_boxes = true
	fight.unlifted_one_in = 4
	fight.to_the_walls = true
	_fight("piles against the walls", 41, fight)


## More lanes than the search keeps lists for: lanes 8 and 9 share those of lanes 0 and 1.
func _test_ten_lanes() -> void:
	var fight := Fight.new()
	fight.players = 2
	fight.bodies = 200
	fight.lanes = 10
	fight.stage = Vector2(0.0, 1400.0)
	fight.cast_every = 6
	fight.odd_boxes = true
	fight.unlifted_one_in = 4
	_fight("ten lanes", 53, fight)


## Left of zero, and across the place where the cells run out and start again
## (256 cells of 128 pixels: 32,768).
func _test_a_stage_far_from_zero() -> void:
	var fight := Fight.new()
	fight.bodies = 110
	fight.odd_boxes = true
	fight.unlifted_one_in = 4
	fight.stage = Vector2(-1300.0, 620.0)
	_fight("a stage left of zero", 61, fight)
	fight.stage = Vector2(31800.0, 33700.0)
	_fight("a stage where the cells start again", 67, fight)


## With no freeze, a carried body is a flier at once: one later in the order carries
## the next in the same resolve.
func _test_a_carry_that_does_not_freeze() -> void:
	var fight := Fight.new()
	fight.bodies = 130
	fight.odd_boxes = true
	fight.unlifted_one_in = 5
	fight.carry_hitstop = 0
	_fight("a carry that does not freeze", 71, fight)


## The pieces of a set piece: a Combat that resolves both ways, a knight for the credit,
## and small fry made by hand, freed together.
var _made: Array[Body] = []
var _set_combat: BothWays
var _knight: Fighter


func _set_piece() -> void:
	_set_combat = _combat()
	_knight = Fighter.new()
	_knight.setup(PlayerInput.new(1, InputSource.new()), LANES, 1, 200.0)
	_knight.set_lanes(LANES, SCALES)
	_made = [_knight]


func _resolve_set_piece(what: String, carries: int, fell_back: int = 0) -> void:
	_set_combat.fighters = _made
	_set_combat.resolve()
	_check(_set_combat.wrong == 0, "%s: the quick search lands the carries the plain one lands (%s)" % [what, _set_combat.first_wrong])
	_check(_set_combat.carries == carries, "%s: %d carries land (%d)" % [what, carries, _set_combat.carries])
	_check(_set_combat.fell_back == fell_back, "%s: the quick search fell back on the plain one %d times (%d)" % [what, fell_back, _set_combat.fell_back])


func _end_set_piece() -> void:
	for body in _made:
		body.free()
	_made.clear()
	_set_combat.marks.free()


## A small fry of the crowd's team standing in the middle lane at `x`.
func _small_fry(x: float, unlifted: bool = false) -> CrowdBody:
	var body := CrowdBody.new()
	body.team = 2
	body.bounds = Vector2(-1.0e9, 1.0e9)
	body.revive(LANES, SCALES, 1, x, -1, KINDS[0])
	body.launch_resist = UNLIFTED if unlifted else 0.0
	_made.append(body)
	return body


## One launched by the knight a tick ago, flying along the lane at `speed` a tick.
func _flier(x: float, speed: float) -> CrowdBody:
	var body: CrowdBody = _small_fry(x)
	var launch := HitBox.new()
	launch.launch = 24.0
	launch.knockback = absf(speed)
	launch.hitstop = 0
	body.hit_by = _knight
	body.take_hit(launch, 1 if speed > 0.0 else -1)
	body.tick()
	return body


## The spacing moves a body's `x` and leaves it drawn where it was; a hit draws it at its
## `x`. Here one stands 400 pixels from where it is drawn: the first flier meets it where
## it is drawn, and the second where the hit put it.
func _test_a_body_drawn_far_from_where_it_stands() -> void:
	_set_piece()
	var first: CrowdBody = _flier(950.0, 12.0)
	var second: CrowdBody = _flier(1360.0, 12.0)
	var standing: CrowdBody = _small_fry(1000.0, true)
	standing.x = 1400.0
	_resolve_set_piece("a body drawn far from where it stands", 2)
	_check(standing.hits_taken == 2 and first.carried == [standing] and second.carried == [standing], "a body drawn far from where it stands: both fliers carry it (%d hits)" % standing.hits_taken)
	_check(standing.position.x == 1400.0, "and the hit draws it where it stands (%d)" % int(standing.position.x))
	_end_set_piece()


## A hurt box 40,000 pixels wide touches more cells than there are: a flier at either end
## still finds it.
func _test_a_box_wider_than_all_the_cells() -> void:
	_set_piece()
	var wide: CrowdBody = _small_fry(20000.0, true)
	wide.hurt_box = Rect2(-20000.0, -260.0, 40000.0, 260.0)
	var near: CrowdBody = _flier(500.0, 12.0)
	var far: CrowdBody = _flier(39000.0, -12.0)
	_resolve_set_piece("a box wider than all the cells", 2)
	_check(wide.hits_taken == 2 and near.carried == [wide] and far.carried == [wide], "a box wider than all the cells: a flier at each end carries it (%d hits)" % wide.hits_taken)
	_end_set_piece()


## A body whose box is at no number has no cell to be listed in: the plain way runs.
func _test_a_body_nowhere_means_the_plain_way() -> void:
	for nowhere: float in [NAN, INF, -INF, 1.0e30]:
		_set_piece()
		var lost: CrowdBody = _small_fry(1700.0)
		lost.position.x = nowhere
		var flier: CrowdBody = _flier(950.0, 12.0)
		var standing: CrowdBody = _small_fry(1000.0)
		# Drawn at no number, a body is in every flier's way: that is the plain rule's answer too.
		var carries: int = 2 if is_nan(nowhere) else 1
		_resolve_set_piece("a body drawn at %s" % nowhere, carries, 1)
		_check(standing.hits_taken == 1 and flier.carried.has(standing), "a body drawn at %s: the flier still carries the one in its way" % nowhere)
		_end_set_piece()


## A body that stands at no number but is still drawn somewhere has a cell until a carry
## draws it where it stands. From then on it is offered to every flier, as the plain way
## checks it against every flier.
func _test_a_body_left_nowhere_by_a_carry() -> void:
	_set_piece()
	var first: CrowdBody = _flier(950.0, 12.0)
	var second: CrowdBody = _flier(3000.0, 12.0)
	var lost: CrowdBody = _small_fry(1000.0, true)
	lost.x = NAN
	_resolve_set_piece("a body left nowhere by a carry", 2)
	_check(lost.hits_taken == 2 and first.carried == [lost] and second.carried == [lost], "a body left nowhere by a carry: both fliers carry it, as in the plain way (%d hits)" % lost.hits_taken)
	_check(is_nan(lost.position.x), "and it is drawn nowhere")
	_end_set_piece()


## The same, when the carry does not freeze and the body it leaves nowhere flies: its own
## box has no cell, so it is checked against everybody, as the plain way does.
func _test_a_flier_left_nowhere_by_a_carry() -> void:
	var carry: HitBox = Combat.CARRY
	var carry_hitstop: int = carry.hitstop
	carry.hitstop = 0
	_set_piece()
	var first: CrowdBody = _flier(950.0, 12.0)
	var lost: CrowdBody = _small_fry(1000.0)
	lost.x = NAN
	var bystander: CrowdBody = _small_fry(4000.0, true)
	_resolve_set_piece("a flier left nowhere by a carry", 2)
	_check(lost.state == Body.State.LAUNCHED and first.carried == [lost], "a flier left nowhere by a carry: the first flier launches it")
	_check(bystander.hits_taken == 1 and lost.carried == [bystander], "and it carries a body far away on the same tick, as in the plain way (%d hits)" % bystander.hits_taken)
	_end_set_piece()
	carry.hitstop = carry_hitstop
