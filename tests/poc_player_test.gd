extends SceneTree
## Checks the proof-of-concept fighter by feeding it scripted inputs, tick by tick.
## Run: godot --headless --path . -s tests/poc_player_test.gd
## Exits with 1 if any check fails.

const LANES: PackedFloat32Array = [760.0, 880.0, 1000.0]
const L: int = Buttons.LEFT
const R: int = Buttons.RIGHT
const U: int = Buttons.UP
const D: int = Buttons.DOWN
const A: int = Buttons.LIGHT

var _failures: int = 0
var _projectiles: Projectiles


func _initialize() -> void:
	_test_walk()
	_test_jump()
	_test_steering_in_the_air()
	_test_a_jump_out_of_a_run_keeps_its_speed()
	_test_crouch()
	_test_lane_change()
	_test_light_attack()
	_test_fireball()
	_test_fireball_facing_left()
	_test_buffered_press()
	_test_skin_timing()
	_test_moving_the_lanes()
	_test_lane_depth()
	_test_skin_from_a_folder_outside_the_project()
	_test_skin_named_on_the_command_line()
	_test_skin_select()
	_test_the_default_skin()
	_test_skin_effect()
	_test_blade_trail_goes_with_her()
	_test_a_skin_s_own_animation_for_a_move()
	_test_jeanne_s_running_attacks_and_casts()
	_projectiles.free()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


## A fighter in the middle lane at x 960 that will receive `samples`, one per tick.
func _fighter(samples: Array) -> Fighter:
	if _projectiles != null:
		_projectiles.free()
	var fighter := Fighter.new()
	fighter.bounds = Vector2(120.0, 1800.0)
	fighter.moves = [load("res://data/moves/poc/fireball.tres"), load("res://data/moves/poc/light_2.tres"), load("res://data/moves/poc/light.tres")]
	_projectiles = Projectiles.new()
	fighter.projectiles = _projectiles
	fighter.setup(PlayerInput.new(1, InputSource.Scripted.new(PackedInt32Array(samples))), LANES, 1, 960.0)
	return fighter


func _run(fighter: Fighter, ticks: int) -> void:
	for i in ticks:
		fighter.tick()
		_projectiles.tick()


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _repeat(mask: int, ticks: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(ticks)
	out.fill(mask)
	return out


func _test_walk() -> void:
	var f := _fighter(_repeat(R, 30) + _repeat(0, 2) + _repeat(L, 5))
	_run(f, 30)
	_check(f.state == Fighter.State.WALK, "walking right is the walk state")
	_check(is_equal_approx(f.x, 960.0 + 30 * f.walk_speed), "30 ticks right moves 30 walk steps")
	_run(f, 2)
	_check(f.state == Fighter.State.IDLE, "releasing the stick returns to idle")
	_run(f, 5)
	_check(f.facing == -1, "walking left faces left")
	f.free()


func _test_jump() -> void:
	var f := _fighter([U])
	_run(f, 1)
	_check(f.state == Fighter.State.JUMP, "up starts a jump")
	var peak: float = 0.0
	var ticks: int = 0
	while f.state == Fighter.State.JUMP and ticks < 200:
		_run(f, 1)
		peak = maxf(peak, f.height)
		ticks += 1
	_check(peak > 200.0, "the jump clears 200 pixels (got %.0f)" % peak)
	_check(ticks < 60, "the jump lands within a second (took %d ticks)" % ticks)
	_check(f.height == 0.0 and f.state == Fighter.State.IDLE, "landing returns to idle on the ground")
	_check(f.previous_state == Fighter.State.JUMP, "after landing, the state before idle is the jump")
	f.free()


## Where a fighter fed `samples` lands, and the fastest it moved along the lane on the way.
func _landing(samples: Array) -> Dictionary:
	var f := _fighter(samples)
	var jumped: bool = false
	var fastest: float = 0.0
	var start: float = f.x
	var ticks: int = 0
	while ticks < 300 and not (jumped and f.state != Fighter.State.JUMP):
		var before: float = f.x
		_run(f, 1)
		if f.state == Fighter.State.JUMP:
			if not jumped:
				start = before
			jumped = true
			fastest = maxf(fastest, absf(f.x - before))
		ticks += 1
	var out: Dictionary = {"jumped": jumped, "travel": f.x - start, "fastest": fastest}
	f.free()
	return out


## Issue #196: a direction held in the air steers the jump, up to a walk's speed.
func _test_steering_in_the_air() -> void:
	var straight: Dictionary = _landing([U] + _repeat(0, 60))
	_check(straight["jumped"] and straight["travel"] == 0.0, "a jump with nothing held goes straight up and down")
	var forward: Dictionary = _landing(_repeat(U | R, 2) + _repeat(0, 60))
	var probe := _fighter([])
	var walk: float = probe.walk_speed
	probe.free()
	_check(forward["travel"] > 150.0 and is_equal_approx(forward["fastest"], walk), "a jump started with forward held, then let go, drifts at a walk's speed all the way, as before (%.0f)" % forward["travel"])
	var steered: Dictionary = _landing([U] + _repeat(R, 60))
	_check(steered["travel"] > 80.0 and steered["travel"] < forward["travel"], "forward held after a straight take-off carries her forward, less far than a jump that left forward (%.0f against %.0f)" % [steered["travel"], forward["travel"]])
	_check(steered["fastest"] <= walk + 0.001, "and never faster than a walk (%.2f)" % steered["fastest"])
	var pulled: Dictionary = _landing(_repeat(U | R, 2) + _repeat(L, 60))
	_check(pulled["travel"] < forward["travel"] - 60.0, "back held in a forward jump shortens it (%.0f against %.0f)" % [pulled["travel"], forward["travel"]])
	# She does not turn round in the air.
	var f := _fighter(_repeat(U | R, 2) + _repeat(L, 20))
	_run(f, 15)
	_check(f.state == Fighter.State.JUMP and f.facing == 1, "she keeps facing the way she left")
	f.free()


func _test_a_jump_out_of_a_run_keeps_its_speed() -> void:
	# Dash right and keep it held to run, then up.
	var run_up: Array[int] = _repeat(R | Buttons.DODGE, 24)
	var f := _fighter(run_up + _repeat(R | Buttons.DODGE | U, 2) + _repeat(0, 60))
	_run(f, 24)
	_check(f.state == Fighter.State.DODGE, "the dash held is a run")
	var run: float = f.run_speed
	_run(f, 1)
	_check(f.state == Fighter.State.JUMP, "up in a run is a jump")
	var before: float = f.x
	_run(f, 1)
	_check(is_equal_approx(f.x - before, run), "that keeps the run's speed (%.1f a tick)" % (f.x - before))
	f.free()
	var running: Dictionary = _landing(run_up + _repeat(R | Buttons.DODGE | U, 2) + _repeat(0, 60))
	var walking: Dictionary = _landing(_repeat(U | R, 2) + _repeat(0, 60))
	_check(running["travel"] > walking["travel"] * 1.5, "so it carries much further than a walking jump (%.0f against %.0f)" % [running["travel"], walking["travel"]])
	var held: Dictionary = _landing(run_up + _repeat(R | Buttons.DODGE | U, 2) + _repeat(R, 60))
	_check(is_equal_approx(held["fastest"], run), "forward held in it neither slows nor speeds it (%.2f)" % held["fastest"])
	# The dash's first, invincible ticks are not a run: no jump out of them.
	f = _fighter([R | Buttons.DODGE, R | Buttons.DODGE | U, R | Buttons.DODGE | U])
	_run(f, 3)
	_check(f.state == Fighter.State.DODGE, "up in the dash's first ticks does not jump")
	f.free()
	# The step back, the dash with no direction, is held past its invincible ticks with up.
	f = _fighter([Buttons.DODGE] + _repeat(Buttons.DODGE | U, 14))
	var jumped: bool = false
	for i in 14:
		_run(f, 1)
		jumped = jumped or f.state == Fighter.State.JUMP
	_check(not jumped and f.state == Fighter.State.DODGE and f.state_ticks > f.dodge_invincible_to, "up held through the step back does not jump out of it")
	f.free()


func _test_crouch() -> void:
	var f := _fighter(_repeat(D, 5))
	_run(f, 5)
	_check(f.state == Fighter.State.CROUCH, "down crouches")
	_run(f, 1)
	_check(f.state == Fighter.State.IDLE, "releasing down stands up")
	f.free()


func _test_lane_change() -> void:
	var f := _fighter([Buttons.LANE_DOWN] + _repeat(0, 20) + [Buttons.LANE_DOWN] + _repeat(0, 20) + [Buttons.LANE_UP])
	_run(f, 1)
	_check(f.state == Fighter.State.LANE_CHANGE and f.lane == 2, "lane down heads for the front lane")
	_run(f, 20)
	_check(f.state == Fighter.State.IDLE and f.position.y == LANES[2], "the change ends on the front lane's line")
	_run(f, 21)
	_check(f.lane == 2 and f.state == Fighter.State.IDLE, "there is no lane below the front one")
	_run(f, 1)
	_check(f.lane == 1, "lane up goes back to the middle")
	f.free()


func _test_light_attack() -> void:
	var f := _fighter([A])
	_run(f, 1)
	_check(f.state == Fighter.State.ATTACK and f.move.animation == &"light", "attack alone is the light attack")
	_check(f.active_hit_rects().is_empty(), "the hitbox is not out on the first frame")
	_run(f, 9)
	var rects: Array[Rect2] = f.active_hit_rects()
	_check(rects.size() == 1 and rects[0].position.x > f.x, "the hitbox is out in front on frame 9")
	_run(f, 18)
	_check(f.state == Fighter.State.IDLE, "the light attack ends after its 27 frames")
	f.free()


func _test_fireball() -> void:
	var f := _fighter(_repeat(D, 3) + _repeat(D | R, 3) + _repeat(R, 2) + [R | A])
	_run(f, 9)
	_check(f.state == Fighter.State.ATTACK and f.move.animation == &"fireball", "down, down-forward, forward and attack is the fireball")
	_run(f, 20)
	_check(_projectiles.count() == 1, "the fireball spawns one projectile")
	_run(f, 200)
	_check(_projectiles.count() == 0, "the projectile is recycled once off screen")
	f.free()


func _test_fireball_facing_left() -> void:
	var f := _fighter(_repeat(L, 4) + _repeat(0, 30) + _repeat(D, 3) + _repeat(D | L, 3) + _repeat(L, 2) + [L | A])
	_run(f, 43)
	_check(f.move != null and f.move.animation == &"fireball", "the motion mirrors when facing left")
	# The same stick path while facing right is a backward motion: no fireball.
	var g := _fighter(_repeat(D, 3) + _repeat(D | L, 3) + [A])
	_run(g, 7)
	_check(g.move != null and g.move.animation == &"light", "a quarter circle backward gives the plain attack")
	f.free()
	g.free()


func _test_buffered_press() -> void:
	# A lane change takes 10 ticks. Attack is pressed 4 ticks before it ends.
	var f := _fighter([Buttons.LANE_DOWN] + _repeat(0, 5) + [A])
	_run(f, 7)
	_check(f.state == Fighter.State.LANE_CHANGE, "the attack is pressed during the lane change")
	_run(f, 5)
	_check(f.state == Fighter.State.ATTACK, "a press just before a lane change ends comes out when it ends")
	f.free()


func _test_skin_timing() -> void:
	var skin := FighterSkin.new()
	skin.cell = Vector2(100.0, 50.0)
	skin.columns = 4
	skin.animations = {"land": {"frames": [5, 6], "ticks": 4, "loop": false}}
	_check(skin.duration(&"land") == 8, "an animation lasts its frames times its ticks")
	_check(skin.region(&"land", 0).position == Vector2(100.0, 50.0), "frame 5 of a 4-column sheet is the second cell of the second row")
	_check(skin.region(&"land", 100).position == Vector2(200.0, 50.0), "an animation that doesn't loop holds its last frame")


## A built game loads its skin from a folder beside the executable, by its path on disk.
func _test_skin_from_a_folder_outside_the_project() -> void:
	var folder: String = OS.get_user_data_dir().path_join("test_skin")
	DirAccess.make_dir_recursive_absolute(folder)
	_check(FighterSkin.load_from(folder) == null, "a folder with no skin gives no skin")
	Image.create_empty(8, 4, false, Image.FORMAT_RGBA8).save_png(folder.path_join("sheet.png"))
	var json := FileAccess.open(folder.path_join("skin.json"), FileAccess.WRITE)
	json.store_string('{"sheet": "sheet.png", "cell": [4, 4], "feet": [2, 4], "columns": 2, "animations": {"idle": {"frames": [0, 1], "ticks": 6, "loop": true}}}')
	json.close()
	var skin: FighterSkin = FighterSkin.load_from(folder)
	_check(skin != null and skin.has(&"idle") and skin.texture.get_width() == 8, "a skin loads from a folder outside the project")
	DirAccess.remove_absolute(folder.path_join("sheet.png"))
	DirAccess.remove_absolute(folder.path_join("skin.json"))
	DirAccess.remove_absolute(folder)


func _test_skin_named_on_the_command_line() -> void:
	_check(PocStage.skin_folder(PackedStringArray(["--benchmark"])) == "", "no --skin argument names no folder")
	_check(PocStage.skin_folder(PackedStringArray(["--skin=art/work/skins/jeanne/black_lys"])) == "res://art/work/skins/jeanne/black_lys", "a --skin path is inside the project")
	_check(PocStage.skin_folder(PackedStringArray(["--skin=/tmp/a_skin"])) == "/tmp/a_skin", "an absolute --skin path is kept")



## The debug select screen (issue #104) finds skin folders, and its pick is the skin the stage loads.
func _test_skin_select() -> void:
	var root: String = OS.get_user_data_dir().path_join("test_skins")
	var folder: String = root.path_join("jeanne").path_join("b_version")
	for made in [folder, root.path_join("jeanne").path_join("a_version"), root.path_join("empty")]:
		DirAccess.make_dir_recursive_absolute(made)
	for made in [folder, root.path_join("jeanne").path_join("a_version")]:
		Image.create_empty(8, 4, false, Image.FORMAT_RGBA8).save_png(made.path_join("sheet.png"))
		var json := FileAccess.open(made.path_join("skin.json"), FileAccess.WRITE)
		json.store_string('{"sheet": "sheet.png", "cell": [4, 4], "feet": [2, 4], "columns": 2, "animations": {"idle": {"frames": [0, 1], "ticks": 6, "loop": true}}}')
		json.close()
	var found: PackedStringArray = SkinSelect.folders_in(root)
	_check(found.size() == 2 and found[0].ends_with("a_version") and found[1] == folder, "the select screen lists the folders that hold a skin, sorted")
	_check(SkinSelect.folders_in(root, 1).is_empty(), "the search stops at its depth")
	# A fresh clone has no art/work/skins and no local/skins: no skins there, and no engine
	# error, which scripts/test.sh would read as a failure (issue #153).
	_check(SkinSelect.folders_in(root.path_join("no_such_folder")).is_empty(), "a root that is not there holds no skins")
	_check(SkinSelect.title("res://art/work/skins/jeanne/black_lys") == "jeanne/black_lys", "a skin is named by its path below the root")
	var stage := PocStage.new()
	PocStage.skin_choice = folder
	var picked: FighterSkin = stage._find_skin()
	_check(picked != null and picked.texture.get_width() == 8, "the stage loads the skin picked on the select screen")
	PocStage.skin_choice = PocStage.NO_SKIN
	_check(stage._find_skin() == null, "picking the plain figure gives no skin")
	PocStage.skin_choice = ""
	stage.free()
	for made in [folder, root.path_join("jeanne").path_join("a_version")]:
		DirAccess.remove_absolute(made.path_join("sheet.png"))
		DirAccess.remove_absolute(made.path_join("skin.json"))
		DirAccess.remove_absolute(made)
	DirAccess.remove_absolute(root.path_join("jeanne"))
	DirAccess.remove_absolute(root.path_join("empty"))
	DirAccess.remove_absolute(root)



## Jeanne's auburn skin is what the game shows when nothing else is picked (Ben, 2026-12-20,
## issue #104): it is in the game's assets, has every animation the player's states and moves
## ask for, and both the stage and the select screen start from it.
func _test_the_default_skin() -> void:
	var skin: FighterSkin = FighterSkin.shared(PocStage.DEFAULT_SKIN)
	_check(skin != null, "the default skin is in the game's assets")
	if skin == null:
		return
	var asked: Array[StringName] = [&"idle", &"walk", &"crouch", &"block", &"jump", &"land", &"dodge", &"hurt", &"launched", &"knockdown", &"getup"]
	for file in DirAccess.get_files_at("res://data/moves/poc"):
		if file.ends_with(".tres"):
			var move := load("res://data/moves/poc".path_join(file)) as Move
			if not asked.has(move.animation):
				asked.append(move.animation)
	var lacking: Array[StringName] = asked.filter(func(animation: StringName) -> bool: return not skin.has(animation))
	_check(lacking.is_empty(), "the default skin has every animation the player asks for (lacking: %s)" % [lacking])
	_check(not skin.effects.is_empty(), "the default skin carries its thrust's streak")
	for cut: String in ["heavy", "air_light", "air_heavy"]:
		var trail: Dictionary = skin.animations[cut].get("effect", {})
		_check(bool(trail.get("follow", false)) and skin.effects.has(String(trail.get("name", ""))), "her %s is a cut whose trail is built on the blade's path and goes with her" % cut)
	_check(not skin.animations["light"]["effect"].get("follow", false), "a thrust's streak stays where it was started")
	var stage := PocStage.new()
	PocStage.skin_choice = ""
	_check(stage._find_skin() == skin, "with nothing picked, the stage's player wears the default skin")
	PocStage.skin_choice = PocStage.NO_SKIN
	_check(stage._find_skin() == null, "the plain figure can still be picked over the default")
	PocStage.skin_choice = ""
	stage.free()
	var listed := PackedStringArray(["res://assets/sprites/footsoldier/axe", PocStage.DEFAULT_SKIN, "res://local/skins/player", ""])
	_check(SkinSelect.first_choice(listed, "") == 1, "the select screen opens on the default skin, wherever it is in the list")
	_check(SkinSelect.first_choice(listed, "res://local/skins/player") == 2, "back from a fight, the select screen is on the skin that was picked")
	_check(SkinSelect.first_choice(listed, PocStage.NO_SKIN) == 3, "back from a fight as the plain figure, the screen is on it")
	_check(SkinSelect.first_choice(PackedStringArray(["res://local/skins/player", ""]), "") == 0, "without the default skin the screen opens on its first entry")


## A skin's effect (issue #104) starts once a swing, on its frame, at the weapon's point, and plays
## to its end whatever the fighter does next.
func _test_skin_effect() -> void:
	var folder: String = OS.get_user_data_dir().path_join("test_skin_effect")
	DirAccess.make_dir_recursive_absolute(folder)
	Image.create_empty(8, 4, false, Image.FORMAT_RGBA8).save_png(folder.path_join("sheet.png"))
	Image.create_empty(60, 10, false, Image.FORMAT_RGBA8).save_png(folder.path_join("fx_streak.png"))
	var json := FileAccess.open(folder.path_join("skin.json"), FileAccess.WRITE)
	json.store_string('{"sheet": "sheet.png", "cell": [4, 4], "feet": [2, 4], "columns": 2, "effects": {"streak": {"sheet": "fx_streak.png", "cell": [20, 10], "frames": 3, "ticks": 2, "anchor": [0, 5]}}, "animations": {"idle": {"frames": [0], "ticks": 6, "loop": true}, "light": {"frames": [0, 0, 0, 1, 1, 1, 1, 1, 1], "ticks": 3, "loop": false, "effect": {"name": "streak", "from": 3, "at": [150, -140]}}}}')
	json.close()
	var skin: FighterSkin = FighterSkin.load_from(folder)
	_check(skin != null and skin.effects.has("streak") and skin.effects["streak"].duration() == 6, "a skin loads its effect sheets")
	var fighter := _fighter([A] + _repeat(0, 40) + [A] + _repeat(0, 40))
	var view := FighterView.new()
	view.skin = skin
	view.effects = Effects.new()
	fighter.add_child(view)
	view._fighter = fighter  # the test runs outside the tree, where the view would find it itself
	var started_on: int = -1
	var most: int = 0
	for tick in 30:
		fighter.tick()
		view._start_effect()
		if view.effects.count() > 0 and started_on < 0:
			started_on = fighter.move_frame
			_check(view.effects.rect_of(0).position.is_equal_approx(fighter.position + Vector2(150.0, -145.0)), "the effect's anchor is on the weapon's point")
		most = maxi(most, view.effects.count())
		view.effects.tick()
	_check(started_on == 9, "the effect starts when the animation reaches its frame (move frame %d)" % started_on)
	_check(most == 1 and view.effects.count() == 0, "one effect a swing, gone once it has played")
	fighter.facing = -1
	for tick in 40:
		fighter.tick()
		view._start_effect()
		if view.effects.count() > 0:
			var rect: Rect2 = view.effects.rect_of(0)
			_check(rect.size.x < 0.0 and is_equal_approx(rect.position.x, fighter.position.x - 150.0 - 20.0), "facing left the effect is mirrored in front of the fighter (%s, fighter at %s facing %d)" % [rect, fighter.position, fighter.facing])
			break
		view.effects.tick()
	_check(view.effects.count() == 1, "the next swing starts its own effect")
	view.effects.free()
	fighter.free()
	for file in ["sheet.png", "fx_streak.png", "skin.json"]:
		DirAccess.remove_absolute(folder.path_join(file))


## A blade's trail (issue #104; Ben, 2026-12-31: a slash lies where the spear's blade goes) is an
## effect that says `follow`: it goes with the fighter while the swing it belongs to lasts, so it
## stays on the blade of a body that moves or falls, and stays where it was once the swing is over.
func _test_blade_trail_goes_with_her() -> void:
	var folder: String = OS.get_user_data_dir().path_join("test_skin_trail")
	DirAccess.make_dir_recursive_absolute(folder)
	Image.create_empty(8, 4, false, Image.FORMAT_RGBA8).save_png(folder.path_join("sheet.png"))
	Image.create_empty(120, 30, false, Image.FORMAT_RGBA8).save_png(folder.path_join("fx_trail.png"))
	var json := FileAccess.open(folder.path_join("skin.json"), FileAccess.WRITE)
	json.store_string('{"sheet": "sheet.png", "cell": [4, 4], "feet": [2, 4], "columns": 2, "effects": {"trail": {"sheet": "fx_trail.png", "cell": [40, 30], "frames": 3, "ticks": 4, "anchor": [-10, 28]}}, "animations": {"idle": {"frames": [0], "ticks": 6, "loop": true}, "light": {"frames": [0, 0, 0, 1, 1, 1, 1, 1, 1], "ticks": 3, "loop": false, "effect": {"name": "trail", "from": 3, "at": [0, 0], "follow": true}}}}')
	json.close()
	var skin: FighterSkin = FighterSkin.load_from(folder)
	var fighter := _fighter([A] + _repeat(0, 60))
	var view := FighterView.new()
	view.skin = skin
	view.effects = Effects.new()
	fighter.add_child(view)
	view._fighter = fighter
	var started: bool = false
	var after_the_swing: Vector2 = Vector2.INF
	for tick in 60:
		fighter.tick()
		view._start_effect()
		view.effects.tick()
		if view.effects.count() == 0:
			if started:
				break
			continue
		if not started:
			started = true
			_check(view.effects.rect_of(0).position.is_equal_approx(fighter.position + Vector2(10.0, -28.0)), "the trail starts with its feet point on hers (%s, her %s)" % [view.effects.rect_of(0), fighter.position])
			fighter.position += Vector2(30.0, -12.0)  # she is carried on, as a jump carries her
			_check(view.effects.rect_of(0).position.is_equal_approx(fighter.position + Vector2(10.0, -28.0)), "it is where she is the moment she has moved, never a tick behind")
			view.effects.tick()
			_check(view.effects.rect_of(0).position.is_equal_approx(fighter.position + Vector2(10.0, -28.0)), "and goes with her while the swing lasts (%s, her %s)" % [view.effects.rect_of(0), fighter.position])
			var before: Vector2 = view.effects.rect_of(0).position
			fighter.move = null  # the swing is over: she is hit out of it, or it is cancelled
			fighter.state = Fighter.State.IDLE
			view._start_effect()
			fighter.position += Vector2(-80.0, 0.0)
			view.effects.tick()
			after_the_swing = view.effects.rect_of(0).position
			_check(after_the_swing.is_equal_approx(before), "once the swing is over the trail stays where it was (%s, was %s)" % [after_the_swing, before])
	_check(started, "the trail was started")
	_check(view.effects.count() == 0, "and is gone once it has played")
	# Cancelled into another move, she is still attacking: the trail of the swing she left stays behind.
	var chained := _fighter([A] + _repeat(0, 60))
	var chained_view := FighterView.new()
	chained_view.skin = skin
	chained_view.effects = Effects.new()
	chained.add_child(chained_view)
	chained_view._fighter = chained
	for tick in 60:
		chained.tick()
		chained_view._start_effect()
		if chained_view.effects.count() == 1:
			break
	_check(chained_view.effects.count() == 1 and chained.is_attacking(), "(a second swing has its trail out)")
	var left_at: Vector2 = chained_view.effects.rect_of(0).position
	chained.move = load("res://data/moves/poc/heavy.tres") as Move
	chained.move_frame = 0
	chained_view._start_effect()
	chained.position += Vector2(60.0, 0.0)
	_check(chained.is_attacking() and chained_view.effects.rect_of(0).position.is_equal_approx(left_at), "a swing cancelled into another move leaves its trail where it was (%s, was %s)" % [chained_view.effects.rect_of(0).position, left_at])
	chained_view.effects.free()
	chained.free()
	# Two at once: when the first ends, the one that takes its place in the pool still goes with its body.
	var short := EffectSheet.new()
	short.cell = Vector2(8.0, 8.0)
	short.frames = 1
	short.ticks = 2
	var long := EffectSheet.new()
	long.cell = Vector2(8.0, 8.0)
	long.frames = 1
	long.ticks = 20
	var body := Node2D.new()
	body.position = Vector2(200.0, 300.0)
	var pool := Effects.new()
	pool.spawn(short, Vector2(10.0, 10.0), 1)
	pool.spawn(long, body.position, 1, 1.0, body)
	for tick in 3:
		pool.tick()
	_check(pool.count() == 1 and pool.sheet_of(0) == long, "(the short one has ended, the long one is left)")
	body.position = Vector2(260.0, 280.0)
	_check(pool.rect_of(0).position.is_equal_approx(body.position), "the one left still goes with its body")
	pool.tick()
	body.free()
	_check(pool.rect_of(0).position.is_equal_approx(Vector2(260.0, 280.0)), "and stays where it last was if its body is gone (%s)" % pool.rect_of(0).position)
	pool.tick()
	_check(pool.rect_of(0).position.is_equal_approx(Vector2(260.0, 280.0)), "tick after tick")
	pool.free()
	# The thrust's streak, which does not say `follow`, stays where it was started (the test above).
	var loose := Effects.new()
	loose.spawn(skin.effects["trail"], Vector2(100.0, 100.0), 1)
	var there: Vector2 = loose.rect_of(0).position
	fighter.position += Vector2(50.0, 0.0)
	loose.tick()
	_check(loose.rect_of(0).position.is_equal_approx(there), "an effect started without a body to follow never moves")
	loose.free()
	view.effects.free()
	fighter.free()
	for file in ["sheet.png", "fx_trail.png", "skin.json"]:
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func _test_moving_the_lanes() -> void:
	var f := _fighter([])
	f.set_lanes(PackedFloat32Array([900.0, 950.0, 1000.0]))
	_check(f.position.y == 950.0, "a standing fighter moves with its lane")
	var g := _fighter([Buttons.LANE_DOWN] + _repeat(0, 20))
	_run(g, 3)
	g.set_lanes(PackedFloat32Array([900.0, 950.0, 1000.0]))
	_run(g, 10)
	_check(g.position.y == 1000.0, "a fighter changing lane ends on the moved lane")
	f.free()
	g.free()


func _test_lane_depth() -> void:
	var f := _fighter([Buttons.LANE_UP] + _repeat(0, 20))
	f.set_lanes(PackedFloat32Array([900.0, 950.0, 1000.0]), PackedFloat32Array([0.8, 1.0, 1.2]))
	_check(f.depth_scale == 1.0 and f.scale == Vector2.ONE, "the middle lane is full size")
	var standing: Rect2 = f.hurt_rect()
	_run(f, 5)
	_check(f.state == Fighter.State.LANE_CHANGE and f.height > 0.0, "a lane change hops off the ground")
	_check(f.depth_scale < 1.0 and f.depth_scale > 0.8, "and shrinks on the way to the back lane")
	_run(f, 6)
	_check(f.state == Fighter.State.IDLE and f.height == 0.0, "it lands on the back lane after its 10 ticks")
	_check(is_equal_approx(f.depth_scale, 0.8) and f.scale == Vector2(0.8, 0.8), "at the back lane's size")
	_check(is_equal_approx(f.hurt_rect().size.y, standing.size.y * 0.8), "the hurtbox shrinks with the fighter")
	_check(f.hurt_rect().end.y == f.position.y, "and stays on the ground")
	f.free()


## A skin can carry an animation for one move, named like the move (issue #104): the view shows it
## in place of the animation the move names, and its effect with it. A skin without one shows the
## move's animation as before, so no skin has to change.
func _test_a_skin_s_own_animation_for_a_move() -> void:
	var dash: Move = load("res://data/moves/poc/dash_light.tres")
	_check(dash.id == &"dash_light" and dash.animation == &"light", "the running light still names the light's animation")
	var folder: String = OS.get_user_data_dir().path_join("test_skin_own_animation")
	DirAccess.make_dir_recursive_absolute(folder)
	Image.create_empty(8, 4, false, Image.FORMAT_RGBA8).save_png(folder.path_join("sheet.png"))
	Image.create_empty(60, 10, false, Image.FORMAT_RGBA8).save_png(folder.path_join("fx_streak.png"))
	var json := FileAccess.open(folder.path_join("skin.json"), FileAccess.WRITE)
	json.store_string('{"sheet": "sheet.png", "cell": [4, 4], "feet": [2, 4], "columns": 2, "effects": {"streak": {"sheet": "fx_streak.png", "cell": [20, 10], "frames": 3, "ticks": 2, "anchor": [0, 5]}}, "animations": {"idle": {"frames": [0], "ticks": 6, "loop": true}, "light": {"frames": [0], "ticks": 3, "loop": false}}}')
	json.close()
	var skin: FighterSkin = FighterSkin.load_from(folder)
	var fighter := _fighter([])
	var view := FighterView.new()
	view.skin = skin
	view.effects = Effects.new()
	fighter.add_child(view)
	view._fighter = fighter  # the test runs outside the tree, where the view would find it itself
	fighter.state = Fighter.State.ATTACK
	fighter.move = dash
	fighter.move_frame = 6
	_check(view.move_animation(dash) == &"light" and view._animation() == &"light", "a skin without a running light shows the light the move names")
	view._start_effect()
	_check(view.effects.count() == 0, "and no effect, since its light has none")
	skin.animations["dash_light"] = {"frames": [1, 1], "ticks": 3, "loop": false, "effect": {"name": "streak", "from": 0, "at": [150, -140]}}
	_check(view.move_animation(dash) == &"dash_light" and view._animation() == &"dash_light", "a skin with an animation named like the move shows that one")
	view._effect_move = null  # a new swing
	view._start_effect()
	_check(view.effects.count() == 1, "and starts the effect that animation names")
	view.skin = null
	_check(view.move_animation(dash) == &"light", "without a skin it is the name the move gives")
	view.effects.free()
	fighter.free()
	for file in ["sheet.png", "fx_streak.png", "skin.json"]:
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


## Step 5 of the first level slice (issue #104): Jeanne's running light and heavy and three of her
## spells have animations of their own, each timed against its move. Ben's picks of 2026-12-30:
## arms thrown wide for the blast, the spear up and forward for the missiles, a long wind-up for
## the super, a rising thrust for the running heavy.
func _test_jeanne_s_running_attacks_and_casts() -> void:
	var skin: FighterSkin = FighterSkin.shared(PocStage.DEFAULT_SKIN)
	if skin == null:
		_check(false, "the default skin is in the game's assets")
		return
	# The move, and the tick its animation must have reached its moment by: the hit, or the release.
	var moments: Dictionary = {"dash_light": 4, "dash_heavy": 8, "blast_heavy": 12, "missiles_light": 12, "missiles_heavy": 18, "super_fireball": 28}
	for name: String in moments:
		var move: Move = load("res://data/moves/poc/%s.tres" % name)
		_check(skin.has(move.id), "Jeanne has an animation of her own for %s" % name)
		if not skin.has(move.id):
			continue
		var frames: Array = skin.animations[name]["frames"]
		_check(frames.size() == move.total_frames and int(skin.animations[name]["ticks"]) == 1, "%s has a frame for every tick of its move (%d for %d)" % [name, frames.size(), move.total_frames])
		var tick: int = moments[name]
		_check(frames.size() > tick and frames[tick] != frames[tick - 1], "%s reaches its moment on tick %d, not before" % [name, tick])
		_check(frames[0] != frames[tick], "%s starts from her stance" % name)
	# The light blast is out on its first tick, so it opens on the pose the heavy one winds up to.
	_check(skin.has(&"blast_light"), "Jeanne has an animation of her own for blast_light")
	if skin.has(&"blast_light") and skin.has(&"blast_heavy"):
		_check(skin.animations["blast_light"]["frames"][0] == skin.animations["blast_heavy"]["frames"][12], "the light blast opens on the pose the heavy one reaches as its fire appears")
	if skin.has(&"dash_light"):
		_check(skin.animations["dash_light"].has("effect"), "the running light keeps the thrust's streak")
	# The two fireballs keep the pose they had: it points where the sword of flame goes.
	_check(not skin.has(&"fireball_heavy"), "the fireballs share the fireball's pose")
	# Frames are stored once and the sheet is wider, so it stays within what older graphics hardware reads.
	var size: Vector2 = skin.texture.get_size()
	_check(maxf(size.x, size.y) <= 4096.0, "Jeanne's sheet is within 4,096 pixels a side (%s)" % size)

