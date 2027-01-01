extends SceneTree
## Checks that the crowd director's quick ways do exactly what the plain ways do (issue
## #107). The director keeps its counts as the bodies move and spaces each body against
## its neighbours only, so a tick costs in line with the crowd, not its square. Here a
## director that does everything both ways runs a few crowded fights: every count a
## think asks for is also counted over the whole crowd, and after every spacing pass the
## bodies are put back and spaced the plain way, every pair in turn. Any difference, of a
## count by one or of a body's x by the last bit, fails.
## Run: godot --headless --path . -s tests/crowd_linear_test.gd --quit-after 8000
## Exits with 1 if any check fails.

const LANES: PackedFloat32Array = [900.0, 950.0, 1000.0]
const SCALES: PackedFloat32Array = [0.8, 1.0, 1.2]
const KINDS: Array[CrowdKind] = [
	preload("res://data/enemies/small_fry.tres"), preload("res://data/enemies/fast.tres"),
	preload("res://data/enemies/shielded.tres"), preload("res://data/enemies/thrower.tres"),
]
const HOLDS: Array[int] = [
	0, Buttons.LEFT, Buttons.RIGHT, Buttons.LEFT, Buttons.RIGHT, Buttons.GUARD, Buttons.GUARD,
	Buttons.LEFT | Buttons.DODGE, Buttons.RIGHT | Buttons.DODGE,
]
const TAPS: Array[int] = [0, Buttons.LIGHT, Buttons.LIGHT, Buttons.HEAVY, Buttons.LANE_UP, Buttons.LANE_DOWN]

var _failures: int = 0


## A director that does everything both ways and counts what differs.
class BothWays:
	extends CrowdDirector

	var counts_asked: int = 0
	var counts_wrong: int = 0
	var pushes: int = 0
	var bodies_wrong: int = 0
	var worst: float = 0.0
	var plain_passes: int = 0

	func _tokens_on(target: Body) -> int:
		return _same(super(target), _plainly(func() -> int: return super._tokens_on(target)))

	func _throwers_on(target: Body) -> int:
		return _same(super(target), _plainly(func() -> int: return super._throwers_on(target)))

	func _on_side(target: Body, side: int) -> int:
		return _same(super(target, side), _plainly(func() -> int: return super._on_side(target, side)))

	func _in_lane_near(which_lane: int, target: Body) -> int:
		return _same(super(which_lane, target), _plainly(func() -> int: return super._in_lane_near(which_lane, target)))

	func _flanking_round() -> int:
		return _same(super(), _plainly(func() -> int: return super._flanking_round()))

	## The same question with no body thinking: the director counts the whole crowd.
	func _plainly(ask: Callable) -> int:
		var thinker: int = _thinker
		_thinker = -1
		var answer: int = ask.call()
		_thinker = thinker
		return answer

	func _same(quick: int, plain: int) -> int:
		counts_asked += 1
		if quick != plain:
			counts_wrong += 1
		return quick

	func _keep_apart(walls: Array[Body], sides: PackedInt32Array) -> void:
		var before := PackedFloat64Array()
		var quick := PackedFloat64Array()
		for body in _alive:
			before.append(body.x)
		super(walls, sides)
		for i in _alive.size():
			quick.append(_alive[i].x)
			if quick[i] != before[i]:
				pushes += 1
			_alive[i].x = before[i]
		_keep_apart_pairwise(walls, sides)
		for i in _alive.size():
			if _alive[i].x != quick[i]:
				bodies_wrong += 1
				worst = maxf(worst, absf(_alive[i].x - quick[i]))

	func _keep_apart_pairwise(walls: Array[Body], sides: PackedInt32Array) -> void:
		plain_passes += 1
		super(walls, sides)


func _initialize() -> void:
	_test_a_knight_in_a_pile()
	_test_three_players_and_a_crowd_that_keeps_coming()
	_test_a_stage_that_moves_under_the_crowd()
	_test_a_crowd_on_one_spot()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


## One fight, both ways: `player_count` players fed inputs drawn from `fight_seed`, `n`
## bodies all over a stage `width` wide, the dead replaced. `meddle` is called each tick
## with the director and the tick, to move the stage or the bodies about.
func _fight(what: String, fight_seed: int, player_count: int, n: int, ticks: int, width: float, meddle: Callable = Callable()) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = fight_seed
	var projectiles := Projectiles.new()
	projectiles.bounds = Vector2(0.0, width)
	var combat := Combat.new()
	combat.projectiles = projectiles
	var players: Array[Body] = []
	for p in player_count:
		var player := Fighter.new()
		player.max_health = 0 if p == 0 else 150
		player.taunts = p == 0
		player.bounds = Vector2(120.0, width - 120.0)
		player.moves = [load("res://data/moves/poc/light.tres"), load("res://data/moves/poc/heavy.tres")]
		player.projectiles = projectiles
		var samples := PackedInt32Array()
		while samples.size() < ticks:
			var held: int = HOLDS[rng.randi_range(0, HOLDS.size() - 1)]
			var tap: int = TAPS[rng.randi_range(0, TAPS.size() - 1)]
			var every: int = rng.randi_range(8, 30)
			for i in rng.randi_range(10, 70):
				samples.append(held | (tap if i % every == 0 else 0))
		player.setup(PlayerInput.new(p + 1, InputSource.Scripted.new(samples)), LANES, rng.randi_range(0, 2), rng.randf_range(width * 0.3, width * 0.7))
		player.set_lanes(LANES, SCALES)
		players.append(player)
	var crowd := BothWays.new()
	crowd.capacity = n
	crowd.setup(LANES, SCALES, Vector2(0.0, width))
	crowd.targets = players
	crowd.projectiles = projectiles
	var bodies: Array[Body] = []
	for t in ticks:
		while crowd.count() < n:
			var x: float = rng.randf_range(10.0, width - 10.0)
			if crowd.spawn(rng.randi_range(0, 2), x, 1 if x < width * 0.5 else -1, KINDS[rng.randi_range(0, KINDS.size() - 1)]) == null:
				break
		if meddle.is_valid():
			meddle.call(crowd, t)
		for player in players:
			player.tick()
		crowd.tick()
		bodies.clear()
		bodies.append_array(players)
		bodies.append_array(crowd.alive())
		combat.fighters = bodies
		projectiles.tick(bodies)
		combat.resolve()
	_check(crowd.counts_asked > ticks, "%s: the bodies ask for their counts while they think (%d times)" % [what, crowd.counts_asked])
	_check(crowd.counts_wrong == 0, "%s: every count kept is the count over the whole crowd (%d of %d differ)" % [what, crowd.counts_wrong, crowd.counts_asked])
	_check(crowd.pushes > ticks, "%s: the bodies push each other apart (%d pushes)" % [what, crowd.pushes])
	_check(crowd.bodies_wrong == 0, "%s: spacing among neighbours leaves every body where spacing every pair does (%d differ, by up to %f)" % [what, crowd.bodies_wrong, crowd.worst])
	_check(crowd.plain_passes == ticks, "%s: the quick spacing never fell back on the plain one (%d passes for %d ticks)" % [what, crowd.plain_passes, ticks])
	for player in players:
		player.free()
	crowd.free()
	projectiles.free()


func _test_a_knight_in_a_pile() -> void:
	_fight("a knight in a pile", 11, 1, 90, 500, 1920.0)


func _test_three_players_and_a_crowd_that_keeps_coming() -> void:
	_fight("three players", 23, 3, 150, 500, 5760.0)


## The stage moves the bounds with the camera, so bodies are left outside them, where
## the cells stop; and a stage of no width at all has one cell a lane.
func _test_a_stage_that_moves_under_the_crowd() -> void:
	_fight("a moving stage", 37, 2, 120, 400, 5760.0, func(crowd: CrowdDirector, t: int) -> void:
		if t % 50 == 0:
			@warning_ignore("integer_division")
			var left: float = 400.0 * ((t / 50) % 9)
			crowd.set_bounds(Vector2(left, left + 1920.0))
		if t == 300:
			crowd.set_bounds(Vector2(2000.0, 2000.0)))


## Many bodies on the same few spots, again and again, the middle one the knight's own x:
## the longest chains of pushes, each body carried through several cells in one pass, and
## bodies standing exactly on their target, on neither side of it.
func _test_a_crowd_on_one_spot() -> void:
	_fight("a crowd on one spot", 41, 1, 80, 300, 1920.0, func(crowd: CrowdDirector, t: int) -> void:
		if t % 40 == 0:
			var alive: Array[CrowdBody] = crowd.alive()
			for i in alive.size():
				if i % 3 != 2:
					alive[i].x = crowd.targets[0].x + 22.5 * (i % 5 - 2))
