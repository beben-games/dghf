extends SceneTree
## Checks that a level's enemies have more health with more players (issue #249): 1.25 times
## their kind's with two players in the fight and 1.5 times with three, a half rounding up,
## counted when the enemy appears; one player meets every enemy as written; an enemy already up
## keeps what it has when a player joins; a shield man whose shield breaks keeps his top health;
## and the sandbox's own spawns, and a body the pool gives out again, are not grown.
## Run: godot --headless --path . -s tests/enemy_health_grows_test.gd
## Exits with 1 if any check fails.

const STAGE: String = "res://scenes/levels/poc_stage/poc_stage.tscn"
const KINDS: Array[String] = ["fast", "thrower", "small_fry", "shielded"]
## Each kind's health as written, with two players and with three.
const WRITTEN: Array[int] = [15, 20, 30, 40]
const WITH_TWO: Array[int] = [19, 25, 38, 50]
const WITH_THREE: Array[int] = [23, 30, 45, 60]

var _failures: int = 0


func _initialize() -> void:
	_tests()


## The stage needs the tree running for its _ready, so this waits for the first frame.
func _tests() -> void:
	await process_frame
	PocStage.log_runs = false
	_test_a_kind_says_its_health_for_a_factor()
	_test_the_factor_is_by_players()
	for seated in [1, 2, 3]:
		_test_the_levels_enemies_have_their_health(seated)
	_test_an_enemy_already_up_keeps_its_health()
	_test_a_broken_shield_keeps_the_top_health()
	_test_the_sandbox_and_the_pool_are_not_grown()
	PocStage.mode = PocStage.Mode.BOSS_FIGHT
	PocStage.story = false
	PocStage.seat_devices = PackedInt32Array()
	PocStage.seat_characters = []
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _kind(file: String) -> CrowdKind:
	return load("res://data/enemies/%s.tres" % file)


## A stage with `seated` players in from the first tick, each on a device that holds nothing.
func _stage(mode: PocStage.Mode, seated: int) -> PocStage:
	PocStage.mode = mode
	PocStage.story = false
	PocStage.replay = null
	var devices: Dictionary[int, InputSource] = {}
	var seats := PackedInt32Array()
	for i in seated:
		devices[7 + i] = InputSource.Scripted.new(PackedInt32Array())
		seats.append(7 + i)
	PocStage.seat_devices = seats
	PocStage.seat_characters = []
	var stage: PocStage = (load(STAGE) as PackedScene).instantiate()
	stage.device_sources = devices
	root.add_child(stage)
	return stage


## Whether every body of `bodies` has `factor` times its kind's health, whole and on top.
func _all_have(bodies: Array[CrowdBody], factor: float) -> bool:
	for body in bodies:
		var wanted: int = body.arrived_as.health_for(factor)
		if body.health != wanted or body.max_health != wanted:
			printerr("  %s has %d of %d, wanted %d" % [body.kind.id, body.health, body.max_health, wanted])
			return false
	return not bodies.is_empty()


func _test_a_kind_says_its_health_for_a_factor() -> void:
	for i in KINDS.size():
		var kind: CrowdKind = _kind(KINDS[i])
		_check(kind.max_health == WRITTEN[i] and kind.health_for(1.0) == WRITTEN[i], "%s has %d as written" % [KINDS[i], WRITTEN[i]])
		_check(kind.health_for(1.25) == WITH_TWO[i], "%s at 1.25 has %d, a half rounding up (%d)" % [KINDS[i], WITH_TWO[i], kind.health_for(1.25)])
		_check(kind.health_for(1.5) == WITH_THREE[i], "%s at 1.5 has %d (%d)" % [KINDS[i], WITH_THREE[i], kind.health_for(1.5)])
	_check(_kind("shielded_broken").health_for(1.5) == 60, "a shield man without his shield grows as with it")


func _test_the_factor_is_by_players() -> void:
	_check(PocStage.HEALTH_FACTORS == ([1.0, 1.25, 1.5] as Array[float]), "the factors are 1, 1.25 and 1.5")
	for seated in [1, 2, 3]:
		var stage := _stage(PocStage.Mode.MELEE, seated)
		_check(stage.health_factor() == PocStage.HEALTH_FACTORS[seated - 1], "%d in the fight: health times %s (%s)" % [seated, PocStage.HEALTH_FACTORS[seated - 1], stage.health_factor()])
		stage.free()


## The men who wait at the level's start, and its first wave.
func _test_the_levels_enemies_have_their_health(seated: int) -> void:
	var stage := _stage(PocStage.Mode.MELEE, seated)
	var factor: float = PocStage.HEALTH_FACTORS[seated - 1]
	var greeters: Array[CrowdBody] = stage.crowd.alive().duplicate()
	_check(_all_have(greeters, factor), "%d playing: the men who wait have %s times their health" % [seated, factor])
	stage.tick()
	var all: Array[CrowdBody] = stage.crowd.alive().duplicate()
	_check(all.size() > greeters.size() and _all_have(all, factor), "%d playing: so has everyone of the first wave" % seated)
	stage.free()


func _test_an_enemy_already_up_keeps_its_health() -> void:
	var stage := _stage(PocStage.Mode.MELEE, 1)
	stage.tick()
	var first: Array[CrowdBody] = stage.crowd.alive().duplicate()
	stage.join(PlayerInput.new(2, InputSource.new()))
	for i in 5:
		stage.tick()
	_check(stage.players.size() == 2 and _all_have(first, 1.0), "a second player joins: the enemies already up keep their health")
	# The wave is beaten; the next comes after the gap, with two players' health.
	stage.crowd.clear()
	var t: int = 0
	while stage.crowd.count() == 0 and t < 400:
		stage.tick()
		t += 1
	_check(_all_have(stage.crowd.alive().duplicate(), 1.25), "the next wave has 1.25 times its health")
	stage.free()


func _test_a_broken_shield_keeps_the_top_health() -> void:
	var stage := _stage(PocStage.Mode.MELEE, 3)
	stage.crowd.clear()
	var shielded: CrowdKind = _kind("shielded")
	var body: CrowdBody = stage.crowd.spawn(1, 900.0, -1, shielded, stage.health_factor())
	_check(body.health == 60 and body.max_health == 60, "a shield man with three playing has 60 (%d of %d)" % [body.health, body.max_health])
	body.health = 41
	body.apply_kind(shielded.broken)
	_check(body.kind == shielded.broken and body.health == 41 and body.max_health == 60, "his shield broken, he keeps his health and its top (%d of %d)" % [body.health, body.max_health])
	stage.free()


func _test_the_sandbox_and_the_pool_are_not_grown() -> void:
	var stage := _stage(PocStage.Mode.SANDBOX, 3)
	_check(stage.players.size() == 3 and stage.health_factor() == 1.5, "three players in the sandbox")
	stage.crowd.clear()
	stage.debug_key(KEY_F6)
	_check(_all_have(stage.crowd.alive().duplicate(), 1.0), "F6 sends its ten with their health as written")
	stage.crowd.clear()
	stage._spawn_level_wave(10)
	_check(_all_have(stage.crowd.alive().duplicate(), 1.0), "a wave that is a plain count is sent as it is")
	# Every body of the pool, grown once, then given out again with nothing said.
	stage.crowd.clear()
	var grown: Array[CrowdBody] = []
	while stage.crowd.free_count() > 0:
		grown.append(stage.crowd.spawn(1, 900.0, -1, _kind("small_fry"), 1.5))
	_check(_all_have(grown, 1.5), "the whole pool grown has 45 each")
	stage.crowd.clear()
	var again: Array[CrowdBody] = []
	while stage.crowd.free_count() > 0:
		again.append(stage.crowd.spawn(1, 900.0, -1, _kind("small_fry")))
	_check(_all_have(again, 1.0), "and given out again with nothing said, 30 each")
	stage.free()
