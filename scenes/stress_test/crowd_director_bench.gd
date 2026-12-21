extends SceneTree
## Benchmark of the real crowd (issue #107): the CrowdDirector, its CrowdBody pool, Combat
## and Projectiles, ticked headless with scripted players and N small fry. Nothing is
## drawn: it measures the logic of a tick, and prints a hash of everything that happened
## so two builds can be compared. The same arguments give the same run on every machine.
##
## Run: godot --headless --path . -s scenes/stress_test/crowd_director_bench.gd --quit-after 100000 -- 48 100 200 300 500
## After the "--": the body counts to measure (48, 100, 200, 300 and 500 when left out),
## --ticks=N (600), and --seed=N (0).
##
## Seed 0 is one knight who stands in the middle and swings, with the bodies walking in
## from both sides, and nobody replaced. Any other seed is a different fight made from
## that number: one to three players who walk, hop lanes, guard (the first one taunts),
## dodge and swing, bodies spawned all over the stage, and every body that dies replaced.
##
## The hash folds in every tick: where each player and each living body is, its lane,
## height, state, health and facing, and what the director has told it. An equal hash
## means the crowd did the same thing on every tick, not only that it ended the same.

const LANES: PackedFloat32Array = [900.0, 950.0, 1000.0]
const SCALES: PackedFloat32Array = [0.8, 1.0, 1.2]
const STAGE: Vector2 = Vector2(0.0, 5760.0)
const PLAYER_BOUNDS: Vector2 = Vector2(120.0, 5640.0)
const TICK_BUDGET_MS: float = 1000.0 / 60.0
const DEFAULT_COUNTS: Array[int] = [48, 100, 200, 300, 500]
const KINDS: Array[CrowdKind] = [
	preload("res://data/enemies/small_fry.tres"), preload("res://data/enemies/fast.tres"),
	preload("res://data/enemies/shielded.tres"), preload("res://data/enemies/thrower.tres"),
]
## What a seeded player may hold for a while: nothing, walking, the guard, a dodge.
const HOLDS: Array[int] = [
	0, 0, Buttons.LEFT, Buttons.RIGHT, Buttons.LEFT, Buttons.RIGHT, Buttons.GUARD, Buttons.GUARD,
	Buttons.LEFT | Buttons.DODGE, Buttons.RIGHT | Buttons.DODGE,
]
## And what it may tap every few ticks meanwhile.
const TAPS: Array[int] = [0, Buttons.LIGHT, Buttons.LIGHT, Buttons.HEAVY, Buttons.LANE_UP, Buttons.LANE_DOWN]


func _initialize() -> void:
	var counts: Array[int] = []
	var ticks: int = 600
	var run_seed: int = 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ticks="):
			ticks = arg.trim_prefix("--ticks=").to_int()
		elif arg.begins_with("--seed="):
			run_seed = arg.trim_prefix("--seed=").to_int()
		elif arg.is_valid_int():
			counts.append(arg.to_int())
	if counts.is_empty():
		counts = DEFAULT_COUNTS
	print("The crowd director's benchmark: %d ticks a run, seed %d, %s" % [ticks, run_seed, OS.get_processor_name()])
	print("bodies | players ms | director ms | projectiles ms | combat ms | total ms | worst tick ms | of a tick | alive at end | kills | hits on players | state hash")
	for n in counts:
		_run(n, ticks, run_seed)
	quit(0)


## One fight of `n` bodies for `ticks` ticks, timed, and its line of the table.
func _run(n: int, ticks: int, run_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	var projectiles := Projectiles.new()
	projectiles.bounds = STAGE
	var combat := Combat.new()
	combat.projectiles = projectiles
	var players: Array[Body] = []
	var player_count: int = 1 if run_seed == 0 else 1 + run_seed % 3
	for p in player_count:
		var player := Fighter.new()
		# The first can't die, so the fight lasts; the others can, so the crowd loses a target.
		player.max_health = 0 if p == 0 else 300
		player.taunts = p == 0 and run_seed != 0
		player.bounds = PLAYER_BOUNDS
		player.moves = [load("res://data/moves/poc/light.tres"), load("res://data/moves/poc/heavy.tres")]
		player.projectiles = projectiles
		var samples: PackedInt32Array = _swings(ticks) if run_seed == 0 else _inputs(ticks, rng)
		var start_x: float = 2880.0 if run_seed == 0 else rng.randf_range(1400.0, 4400.0)
		player.setup(PlayerInput.new(p + 1, InputSource.Scripted.new(samples)), LANES, 1 if run_seed == 0 else rng.randi_range(0, 2), start_x)
		player.set_lanes(LANES, SCALES)
		players.append(player)
	var crowd := CrowdDirector.new()
	crowd.capacity = n
	crowd.setup(LANES, SCALES, STAGE)
	crowd.targets = players
	crowd.projectiles = projectiles
	for i in n:
		if run_seed == 0:
			var from_left: bool = i % 2 == 0
			@warning_ignore("integer_division")
			var x: float = 2880.0 + (-1.0 if from_left else 1.0) * (300.0 + 30.0 * (i / 2))
			crowd.spawn(i % 3, clampf(x, 10.0, 5750.0), 1 if from_left else -1, KINDS[i % 4])
		else:
			_spawn_anywhere(crowd, rng)

	var players_usec: int = 0
	var director_usec: int = 0
	var projectiles_usec: int = 0
	var combat_usec: int = 0
	var worst_usec: int = 0
	var kills: int = 0
	var state_hash: int = run_seed
	var bodies: Array[Body] = []
	for t in ticks:
		var before: int = crowd.count()
		var t0: int = Time.get_ticks_usec()
		for player in players:
			player.tick()
		var t1: int = Time.get_ticks_usec()
		crowd.tick()
		var t2: int = Time.get_ticks_usec()
		bodies.clear()
		bodies.append_array(players)
		bodies.append_array(crowd.alive())
		combat.fighters = bodies
		projectiles.tick(bodies)
		var t3: int = Time.get_ticks_usec()
		combat.resolve()
		var t4: int = Time.get_ticks_usec()
		players_usec += t1 - t0
		director_usec += t2 - t1
		projectiles_usec += t3 - t2
		combat_usec += t4 - t3
		worst_usec = maxi(worst_usec, t4 - t0)
		# Outside the clock: the count of the dead, the replacements, and the hash.
		kills += before - crowd.count()
		if run_seed != 0:
			while crowd.count() < n and _spawn_anywhere(crowd, rng) != null:
				pass
		state_hash = _fold(state_hash, players, crowd, projectiles)

	var hits_on_players: int = 0
	for player in players:
		hits_on_players += player.hits_taken
	var total_ms: float = (players_usec + director_usec + projectiles_usec + combat_usec) / 1000.0 / ticks
	print("%d | %.3f | %.3f | %.3f | %.3f | %.3f | %.2f | %.0f%% | %d | %d | %d | %d" % [
		n, players_usec / 1000.0 / ticks, director_usec / 1000.0 / ticks, projectiles_usec / 1000.0 / ticks,
		combat_usec / 1000.0 / ticks, total_ms, worst_usec / 1000.0, total_ms / TICK_BUDGET_MS * 100.0,
		crowd.count(), kills, hits_on_players, state_hash,
	])
	for player in players:
		player.free()
	crowd.free()
	projectiles.free()


## Seed 0's knight: a light every 20 ticks, a heavy every 47.
func _swings(ticks: int) -> PackedInt32Array:
	var samples := PackedInt32Array()
	samples.resize(ticks)
	for i in ticks:
		samples[i] = Buttons.LIGHT if i % 20 == 0 else (Buttons.HEAVY if i % 47 == 0 else 0)
	return samples


## A seeded player's inputs: something held for a while, with something tapped now and then.
func _inputs(ticks: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	var samples := PackedInt32Array()
	samples.resize(ticks)
	var i: int = 0
	while i < ticks:
		var held: int = HOLDS[rng.randi_range(0, HOLDS.size() - 1)]
		var tap: int = TAPS[rng.randi_range(0, TAPS.size() - 1)]
		var every: int = rng.randi_range(8, 30)
		var until: int = mini(i + rng.randi_range(10, 70), ticks)
		while i < until:
			samples[i] = held | (tap if i % every == 0 else 0)
			i += 1
	return samples


## One body of a kind, a lane and a place all drawn from `rng`, facing the middle of the stage.
func _spawn_anywhere(crowd: CrowdDirector, rng: RandomNumberGenerator) -> CrowdBody:
	var x: float = rng.randf_range(STAGE.x + 10.0, STAGE.y - 10.0)
	var spawn_lane: int = rng.randi_range(0, LANES.size() - 1)
	var kind: CrowdKind = KINDS[rng.randi_range(0, KINDS.size() - 1)]
	return crowd.spawn(spawn_lane, x, 1 if x < (STAGE.x + STAGE.y) * 0.5 else -1, kind)


## This tick's state folded into the hash so far: the players, then the living bodies in
## the order the director ticks them.
func _fold(so_far: int, players: Array[Body], crowd: CrowdDirector, projectiles: Projectiles) -> int:
	var state: Array = [so_far, crowd.count(), projectiles.count()]
	for player in players:
		state.append_array([player.x, player.lane, player.height, player.state, player.health, player.facing, player.hits_taken])
	for body in crowd.alive():
		state.append_array([
			body.x, body.lane, body.height, body.state, body.health, body.facing, body.shield,
			body.wanted_direction, body.has_token, body.rest, body.side, body.flank_lane, body.blocked, body.taunt_wait,
			players.find(body.target),
		])
	return hash(state)
