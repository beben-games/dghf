extends SceneTree
## Checks how the small fry are drawn (issue #132): a kind's skin loaded once and
## shared, which animation and frame a body shows, the fall back to the plain
## figure, one renderer per lane, and that a skin changes nothing in the fight.
## Run: godot --headless --path . -s tests/crowd_renderer_test.gd
## Exits with 1 if any check fails.

const AXE: String = "res://assets/sprites/footsoldier/axe"
const AXE_BARE: String = "res://assets/sprites/footsoldier/axe_bare"
const HOOD: String = "res://assets/sprites/footsoldier/hood"
const KNIFE: String = "res://assets/sprites/footsoldier/knife"
const STONE: String = "res://assets/sprites/footsoldier/stone"
const LANES: PackedFloat32Array = [900.0, 950.0, 1000.0]
const SCALES: PackedFloat32Array = [0.8, 1.0, 1.2]
const CELL := Vector2(288.0, 256.0)

var _failures: int = 0
var _draws: int = 0


func _initialize() -> void:
	_test_a_skin_is_loaded_once()
	_test_the_kinds_name_their_skins()
	_test_the_animation_follows_the_state()
	_test_every_kind_has_a_burning_death()
	_test_a_burning_body_shows_its_burning_death()
	_test_a_broken_shield_shows_the_man_without_it()
	_test_a_kind_without_art_keeps_the_figure()
	_test_one_renderer_per_lane()
	_test_the_fade()
	_test_the_shadows_share_one_texture()
	_test_the_fight_is_the_same_without_skins()
	_test_a_sheet_on_disk_is_read_from_its_file()
	_drawn_tests()


## Drawing needs the tree running, so this waits for the first frame.
func _drawn_tests() -> void:
	await process_frame
	await _test_every_state_draws()
	print("%d failed" % _failures if _failures else "all passed")
	quit(1 if _failures else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED: " + what)


func _test_a_skin_is_loaded_once() -> void:
	var skin: FighterSkin = FighterSkin.shared(AXE)
	_check(skin != null, "the footsoldier's skin loads")
	if skin == null:
		return
	_check(skin.texture != null and skin.texture.get_size() == Vector2(2304.0, 3584.0), "its sheet is the whole texture")
	_check(skin.has(&"idle") and skin.has(&"shield_bash"), "it names its animations")
	_check(skin.cell == Vector2(288.0, 256.0), "its cell is 288 by 256")
	_check(skin.feet == Vector2(124.0, 245.0), "its feet are at (124, 245)")
	_check(FighterSkin.shared(AXE) == skin, "asked again, the same skin comes back")
	_check(FighterSkin.shared("") == null, "no folder, no skin")
	_check(FighterSkin.shared("res://no/such/folder") == null, "a folder with no skin gives none")
	_check(FighterSkin.shared("res://no/such/folder") == null, "and still none when asked again")


func _kind(id: String) -> CrowdKind:
	return load("res://data/enemies/%s.tres" % id)


func _test_the_kinds_name_their_skins() -> void:
	_check(_kind("shielded").skin == AXE, "the shielded kind wears the axe man")
	_check(_kind("small_fry").skin == HOOD, "the plain small fry wears the hooded footsoldier, who carries no shield")
	var hood := FighterSkin.shared(HOOD)
	_check(hood != null and hood.has(&"jab") and not hood.has(&"block"), "the hooded footsoldier has the plain kind's moves and no block")
	_check(_kind("fast").skin == KNIFE, "the fast one wears the knife man")
	var knife := FighterSkin.shared(KNIFE)
	_check(knife != null, "the knife man's sheet loads")
	if knife != null:
		for animation: StringName in [&"idle", &"walk", &"jab", &"hurt", &"launched", &"knockdown", &"getup"]:
			_check(knife.has(animation), "the knife man has %s" % animation)
		_check(not knife.has(&"block") and not knife.has(&"rock"), "and neither a block nor a throw: he carries a dagger and nothing else")
		# His stab reaches past the 256 pixel canvas he was drawn on, so his cell is wider than the others'.
		_check(knife.cell == Vector2(296.0, 256.0) and knife.feet == Vector2(118.0, 245.0), "his cell is 296 by 256 with the feet at 118, 245 (%s, %s)" % [knife.cell, knife.feet])
	_check(_kind("thrower").skin == STONE, "the thrower wears the stone thrower")
	var stone := FighterSkin.shared(STONE)
	_check(stone != null, "the stone thrower's sheet loads")
	if stone != null:
		for animation: StringName in [&"idle", &"walk", &"rock", &"hurt", &"launched", &"knockdown", &"getup"]:
			_check(stone.has(animation), "the stone thrower has %s" % animation)
		_check(not stone.has(&"jab") and not stone.has(&"block"), "and neither a jab nor a block: he only throws")
		_check(stone.cell == Vector2(296.0, 256.0) and stone.feet == Vector2(124.0, 245.0), "his cell is 296 by 256 with the feet at 124, 245 (%s, %s)" % [stone.cell, stone.feet])
		# The bake gives the throw a frame for every tick of its move, the arm out on the tick the rock leaves.
		var rock: Move = load("res://data/moves/crowd/rock.tres")
		var crowd: CrowdDirector = _one("thrower")
		var body: CrowdBody = crowd.alive()[0]
		body.state = Body.State.ATTACK
		body.move = rock
		body.move_frame = rock.projectile_frame - 1
		var before: Rect2 = CrowdRenderer.region_of(body, stone)
		body.move_frame = rock.projectile_frame
		var at: Rect2 = CrowdRenderer.region_of(body, stone)
		_check(before.has_area() and at.has_area() and before != at, "his arm comes out on the tick the rock leaves, not before")
		crowd.free()


## The sheet region of cell `number` in the footsoldier's sheet, 8 columns wide.
func _cell(number: int) -> Rect2:
	@warning_ignore("integer_division")
	return Rect2(Vector2(number % 8, number / 8) * CELL, CELL)


## A director with one body of `kind` standing in the middle lane.
func _one(kind: String) -> CrowdDirector:
	var crowd := CrowdDirector.new()
	crowd.setup(LANES, SCALES, Vector2(0.0, 1920.0))
	crowd.spawn(1, 960.0, 1, _kind(kind))
	return crowd


func _test_the_animation_follows_the_state() -> void:
	var crowd: CrowdDirector = _one("shielded")
	var body: CrowdBody = crowd.alive()[0]
	var skin: FighterSkin = CrowdRenderer.skin_of(body)
	_check(skin == FighterSkin.shared(AXE), "a shielded body draws from the axe man's shared skin")
	_check(CrowdRenderer.animation_of(body) == &"idle", "standing is idle")
	body.state = Body.State.WALK
	_check(CrowdRenderer.animation_of(body) == &"walk", "walking is walk")
	body.hitstop = 5
	_check(CrowdRenderer.animation_of(body) == &"block", "frozen by a hit its shield took, it shows the block")
	body.shield = 0
	_check(CrowdRenderer.animation_of(body) == &"walk", "with no shield left there is no block to show")
	body.hitstop = 0
	body.state = Body.State.HITSTUN
	_check(CrowdRenderer.animation_of(body) == &"hurt", "hitstun is hurt")
	body.state_ticks = 500
	_check(CrowdRenderer.region_of(body, skin) == _cell(54), "a long stun holds the last frame of hurt")
	body.state_ticks = 0
	body.state = Body.State.LAUNCHED
	_check(CrowdRenderer.animation_of(body) == &"launched", "in the air it is launched")
	body.state = Body.State.KNOCKDOWN
	_check(CrowdRenderer.animation_of(body) == &"knockdown", "on the ground it is knockdown")
	body.state = Body.State.DEAD
	_check(CrowdRenderer.animation_of(body) == &"knockdown", "dead, it still lies there")
	body.state_ticks = 0
	_check(CrowdRenderer.region_of(body, skin) == _cell(64), "and lies flat from its first dead tick: the fall is not played again")
	body.state = Body.State.LANE_CHANGE
	_check(CrowdRenderer.animation_of(body) == &"walk", "hopping a lane is a walk")
	body.state = Body.State.GETUP
	_check(CrowdRenderer.animation_of(body) == &"getup", "getting up is getup")
	_check(CrowdRenderer.region_of(body, skin) == _cell(65), "a get-up starts on its first frame")
	body.state_ticks = body.getup_ticks
	_check(CrowdRenderer.region_of(body, skin) == _cell(76), "and ends on its last, never past it")
	body.state = Body.State.ATTACK
	body.move = load("res://data/moves/crowd/jab.tres")
	body.move_frame = 0
	_check(CrowdRenderer.animation_of(body) == &"jab", "an attack shows its move's animation")
	_check(CrowdRenderer.region_of(body, skin) == _cell(16), "the jab starts on its first frame")
	body.move_frame = 16
	_check(CrowdRenderer.region_of(body, skin) == _cell(21), "on the jab's hit tick the full reach is shown")
	body.move_frame = 33
	_check(CrowdRenderer.region_of(body, skin) == _cell(28), "the jab's last tick is its last frame")
	body.move = load("res://data/moves/crowd/shield_bash.tres")
	body.move_frame = 36
	_check(CrowdRenderer.animation_of(body) == &"shield_bash", "the bash shows the bash")
	_check(CrowdRenderer.region_of(body, skin) == _cell(37), "on the bash's hit tick the shield is out")
	crowd.free()


## Each of the four kinds burns in its own frames (issue #63): thrown back in the fire, then a
## heap of ash on the ground.
func _test_every_kind_has_a_burning_death() -> void:
	for id: String in ["small_fry", "fast", "shielded", "thrower"]:
		var skin: FighterSkin = FighterSkin.shared(_kind(id).skin)
		for animation: StringName in [&"burn_launched", &"burn_down"]:
			_check(skin.has(animation), "%s has %s" % [id, animation])
			if skin.has(animation):
				_check(not skin.animations[String(animation)].get("loop", true), "%s's %s plays once" % [id, animation])
		if skin.has(&"burn_down"):
			var crowd: CrowdDirector = _one(id)
			_check(skin.duration(&"burn_down") <= crowd.alive()[0].knockdown_ticks, "%s is ash before a body that lies there dies" % id)
			crowd.free()


## The frame of `skin`'s sheet that is number `index` of `animation`.
func _frame(skin: FighterSkin, animation: StringName, index: int) -> Rect2:
	var frames: Array = skin.animations[String(animation)]["frames"]
	var number: int = int(frames[index])
	@warning_ignore("integer_division")
	return Rect2(Vector2(number % skin.columns, number / skin.columns) * skin.cell, skin.cell)


## A body on fire flies and lies in its burning frames. The fire runs on its own ticks, so a
## second hit in the air does not light it again.
func _test_a_burning_body_shows_its_burning_death() -> void:
	var crowd: CrowdDirector = _one("small_fry")
	var body: CrowdBody = crowd.alive()[0]
	var skin: FighterSkin = CrowdRenderer.skin_of(body)
	body.state = Body.State.LAUNCHED
	_check(CrowdRenderer.animation_of(body) == &"launched", "thrown and not on fire, it is launched")
	body.burn_ticks = 0
	_check(CrowdRenderer.animation_of(body) == &"burn_launched", "thrown on fire, it flies burning")
	_check(CrowdRenderer.region_of(body, skin) == _frame(skin, &"burn_launched", 0), "from the frame it catches fire on")
	body.burn_ticks = 500
	body.state_ticks = 0
	_check(CrowdRenderer.region_of(body, skin) == _frame(skin, &"burn_launched", -1), "hit again in the air it stays the charred shape: the fire is not lit twice")
	body.state = Body.State.KNOCKDOWN
	_check(CrowdRenderer.animation_of(body) == &"burn_down", "on the ground it burns down")
	_check(CrowdRenderer.region_of(body, skin) == _frame(skin, &"burn_down", 0), "from the frame it lands on")
	body.state = Body.State.DEAD
	body.state_ticks = 0
	_check(CrowdRenderer.animation_of(body) == &"burn_down", "dead, it is still the burning death")
	_check(CrowdRenderer.region_of(body, skin) == _frame(skin, &"burn_down", -1), "and is the heap of ash from its first dead tick, not the fall again")
	crowd.free()


## A body whose shield has broken is another kind (issue #167), with its own art: the same man
## without the shield, on the same cell and feet, so the change moves nothing (issue #63).
func _test_a_broken_shield_shows_the_man_without_it() -> void:
	var broken: CrowdKind = _kind("shielded").broken
	_check(broken != null and broken.skin == AXE_BARE, "the kind a shielded man becomes wears the axe man without his shield")
	var whole: FighterSkin = FighterSkin.shared(AXE)
	var bare: FighterSkin = FighterSkin.shared(AXE_BARE)
	_check(bare != null, "his sheet loads")
	if bare == null or broken == null:
		return
	_check(bare.cell == whole.cell and bare.feet == whole.feet, "on the same cell and feet as the one with the shield")
	for animation: StringName in [&"idle", &"walk", &"jab", &"overhead_chop", &"hurt", &"launched", &"knockdown", &"getup", &"burn_launched", &"burn_down"]:
		_check(bare.has(animation), "he has %s" % animation)
	_check(not bare.has(&"block") and not bare.has(&"shield_bash"), "and no block or bash: there is nothing to do them with")
	_check(broken.special.animation == &"overhead_chop", "his second move plays the overhead chop")
	var crowd: CrowdDirector = _one("shielded")
	var body: CrowdBody = crowd.alive()[0]
	FighterSkin._shared.erase(AXE_BARE)
	_check(CrowdRenderer.skin_of(body) == whole, "with his shield he is drawn with it")
	_check(FighterSkin._shared.has(AXE_BARE), "and drawing him loads the sheet without it, before any shield breaks")
	bare = FighterSkin.shared(AXE_BARE)
	var heavy: HitBox = load("res://data/moves/poc/heavy.tres").hit_boxes[0].duplicate()
	heavy.damage = 50
	body.health = 400
	body.take_hit(heavy, -body.facing)
	_check(body.state == Body.State.LAUNCHED and CrowdRenderer.skin_of(body) == bare and CrowdRenderer.region_of(body, bare).has_area(), "thrown by the blow that broke it, he is drawn without it")
	body.burn_ticks = 0
	_check(CrowdRenderer.animation_of(body) == &"burn_launched" and CrowdRenderer.region_of(body, bare).has_area(), "and burning")
	body.burn_ticks = -1
	for state: Body.State in [Body.State.IDLE, Body.State.WALK, Body.State.HITSTUN, Body.State.KNOCKDOWN, Body.State.GETUP]:
		body.state = state
		body.height = 0.0
		_check(CrowdRenderer.region_of(body, bare).has_area(), "drawn from his sheet in %s" % Body.STATE_NAMES[state])
	for move: Move in [broken.attack, broken.special]:
		body.state = Body.State.ATTACK
		body.move = move
		body.move_frame = move.hit_boxes[0].first_frame
		_check(CrowdRenderer.skin_of(body) == bare and CrowdRenderer.region_of(body, bare).has_area(), "his %s is drawn from his sheet" % move.id)
	crowd.free()
	crowd = _one("small_fry")
	_check(CrowdRenderer.skin_of(crowd.alive()[0]) == FighterSkin.shared(HOOD), "a kind that never had a shield keeps its one sheet")
	crowd.free()


func _test_a_kind_without_art_keeps_the_figure() -> void:
	# Every kind has art now, so a kind without any is made here.
	var bare: CrowdKind = _kind("thrower").duplicate()
	bare.skin = ""
	var crowd := CrowdDirector.new()
	crowd.setup(LANES, SCALES, Vector2(0.0, 1920.0))
	var body: CrowdBody = crowd.spawn(1, 960.0, 1, bare)
	_check(CrowdRenderer.skin_of(body) == null, "a kind that names no skin has none")
	crowd.free()
	crowd = _one("shielded")
	body = crowd.alive()[0]
	var skin: FighterSkin = CrowdRenderer.skin_of(body)
	body.state = Body.State.ATTACK
	body.move = load("res://data/moves/crowd/rock.tres")
	body.move_frame = 3
	_check(not CrowdRenderer.region_of(body, skin).has_area(), "a move the sheet has no animation for gives no region: the figure is drawn")
	# The same pooled body, back as a kind with no art.
	crowd.clear()
	var again: CrowdBody = crowd.spawn(1, 960.0, 1, bare)
	_check(again == body, "the pool hands the same body back")
	_check(CrowdRenderer.skin_of(again) == null, "revived as a kind with no art, it has no skin")
	crowd.free()


func _test_one_renderer_per_lane() -> void:
	var crowd := CrowdDirector.new()
	crowd.setup(LANES, SCALES, Vector2(0.0, 1920.0))
	_check(crowd.renderers.size() == 3, "three lanes, three renderers")
	for i in crowd.renderers.size():
		var renderer: CrowdRenderer = crowd.renderers[i]
		_check(renderer.lane == i and renderer.z_index == i and not renderer.flash_pass, "renderer %d draws lane %d, at its depth" % [i, i])
		_check(renderer.director == crowd, "it reads the director's bodies")
		var flash: CrowdRenderer = renderer.get_child(0) as CrowdRenderer if renderer.get_child_count() == 1 else null
		_check(flash != null and flash.flash_pass and flash.lane == i and flash.material != null, "with one pass under it for the white flash")
	for body in crowd.get_children():
		if body is CrowdBody:
			_check((body as CrowdBody).material == null, "a body carries no material of its own")
			break
	crowd.set_lanes(PackedFloat32Array([900.0, 1000.0]), PackedFloat32Array([0.9, 1.1]))
	_check(crowd.renderers.size() == 2, "two lanes, two renderers")
	_check(crowd.renderers[1].lane == 1, "the second draws lane 1")
	crowd.free()


func _test_the_fade() -> void:
	var crowd: CrowdDirector = _one("shielded")
	var body: CrowdBody = crowd.alive()[0]
	_check(CrowdRenderer.fade_of(body) == 1.0, "a living body is solid")
	body.state = Body.State.DEAD
	body.state_ticks = 0
	_check(CrowdRenderer.fade_of(body) == 1.0, "a body that just died is solid")
	body.state_ticks = body.knockdown_ticks * 3 / 4
	_check(is_equal_approx(CrowdRenderer.fade_of(body), 0.5), "three quarters through, it is half gone")
	body.state_ticks = body.knockdown_ticks
	_check(CrowdRenderer.fade_of(body) == 0.0, "at the end it is gone")
	crowd.free()


## 400 ticks of one knight who swings against twelve bodies of the four kinds, hashed every tick.
func _hashes(with_skins: bool) -> PackedInt64Array:
	var projectiles := Projectiles.new()
	var combat := Combat.new()
	combat.projectiles = projectiles
	var player := Fighter.new()
	player.max_health = 100
	player.bounds = Vector2(120.0, 1800.0)
	player.moves = [load("res://data/moves/poc/light.tres"), load("res://data/moves/poc/heavy.tres")]
	player.projectiles = projectiles
	var samples := PackedInt32Array()
	samples.resize(400)
	for i in 400:
		samples[i] = Buttons.LIGHT if i % 20 == 0 else (Buttons.HEAVY if i % 47 == 0 else 0)
	player.setup(PlayerInput.new(1, InputSource.Scripted.new(samples)), LANES, 1, 960.0)
	player.set_lanes(LANES, SCALES)
	var crowd := CrowdDirector.new()
	crowd.setup(LANES, SCALES, player.bounds)
	crowd.targets = [player]
	crowd.projectiles = projectiles
	var names: Array[String] = ["small_fry", "fast", "shielded", "thrower"]
	for i in 12:
		var kind: CrowdKind = _kind(names[i % 4])
		if not with_skins:
			kind = kind.duplicate()
			kind.skin = ""
		crowd.spawn(i % 3, 300.0 + 110.0 * i, 1 if i < 6 else -1, kind)
	var out := PackedInt64Array()
	var bodies: Array[Body] = []
	for t in 400:
		player.tick()
		crowd.tick()
		bodies.clear()
		bodies.append(player)
		bodies.append_array(crowd.alive())
		combat.fighters = bodies
		projectiles.tick(bodies)
		combat.resolve()
		out.append(StateHash.of(bodies, projectiles))
	player.free()
	crowd.free()
	projectiles.free()
	return out


func _test_the_fight_is_the_same_without_skins() -> void:
	var drawn: PackedInt64Array = _hashes(true)
	var plain: PackedInt64Array = _hashes(false)
	_check(drawn.size() == 400 and drawn == plain, "a skin changes nothing in the fight: 400 ticks hash the same with and without")


## A circle drawn per body is a draw call per body: 500 of them took 14 ms of a frame.
func _test_the_shadows_share_one_texture() -> void:
	var shadow: Texture2D = CrowdRenderer.shadow_texture()
	_check(shadow != null and CrowdRenderer.shadow_texture() == shadow, "every shadow is drawn from the same texture")
	if shadow == null:
		return
	var image: Image = shadow.get_image()
	var size: Vector2i = image.get_size()
	_check(image.get_pixel(size.x / 2, size.y / 2).a == 1.0, "it is solid in the middle")
	_check(image.get_pixel(0, 0).a == 0.0 and image.get_pixel(size.x - 1, size.y - 1).a == 0.0, "and clear in the corners: a disc")
	var soft: int = 0
	for y in size.y:
		for x in size.x:
			var a: float = image.get_pixel(x, y).a
			if a > 0.0 and a < 1.0:
				soft += 1
	_check(soft == 0, "with a hard edge, like the rest of the art")


## Run from the project, the PNG is there and is what is read: a sheet baked again shows at
## the next run, without waiting for Godot to import it, and a pull that brings a new sheet
## shows it before the import has run. Only a built game, which has no PNG, loads the import.
func _test_a_sheet_on_disk_is_read_from_its_file() -> void:
	var sheet: Texture2D = FighterSkin.load_texture(AXE + "/sheet.png")
	_check(sheet is ImageTexture, "a sheet whose file is on disk is read from the file, not from its import")
	_check(sheet != null and sheet.get_size() == Vector2(2304.0, 3584.0), "and is the whole sheet")
	_check(FighterSkin.load_texture("res://no/such/sheet.png") == null, "no file and no import gives no texture")


func _count_draw() -> void:
	_draws += 1


## The renderers' own drawing, run for real: every kind, facing both ways, in every state a
## body can be given, with the flash and the freeze, at a tick far past any animation. A
## script error in a draw stops that lane's whole draw, and the test run reads the output
## for one, so this fails on it.
func _test_every_state_draws() -> void:
	var crowd := CrowdDirector.new()
	crowd.setup(LANES, SCALES, Vector2(0.0, 1920.0))
	root.add_child(crowd)
	for renderer in crowd.renderers:
		renderer.draw.connect(_count_draw)
		(renderer.get_child(0) as CanvasItem).draw.connect(_count_draw)
	var bodies: Array[CrowdBody] = []
	for id: String in ["small_fry", "shielded", "fast", "thrower"]:
		for face: int in [1, -1]:
			bodies.append(crowd.spawn(bodies.size() % 3, 200.0 + 180.0 * bodies.size(), face, _kind(id)))
	var ticks: Array[int] = [0, 7, 40, 100000]
	for state: Body.State in Body.State.values():
		for variant in ticks.size():
			for body in bodies:
				body.state = state
				body.state_ticks = ticks[variant]
				body.height = 120.0 if variant == 1 else 0.0
				body.hitstop = 5 if variant == 2 else 0
				body.flash_ticks = 3 if variant >= 2 else 0
				# An attack with no move, then its first, a middle and its last tick, and one past it.
				body.move = null
				body.move_frame = 0
				if state == Body.State.ATTACK and variant > 0:
					body.move = body.kind.special if body.kind.special != null and variant == 2 else body.attack
					body.move_frame = [0, 0, 16, body.move.total_frames][variant]
			await physics_frame
			await process_frame
	_check(_draws >= Body.State.size() * ticks.size(), "the renderers drew on every frame (%d draws)" % _draws)
	# Lanes changed under living bodies: each is still drawn by exactly one renderer.
	for body in bodies:
		body.state = Body.State.IDLE
		body.move = null
		body.lane = mini(body.lane, 1)
	crowd.set_lanes(PackedFloat32Array([900.0, 1000.0]), PackedFloat32Array([0.9, 1.1]))
	var before: int = _draws
	for renderer in crowd.renderers:
		renderer.draw.connect(_count_draw)
	await physics_frame
	await process_frame
	for body in bodies:
		var drawing: int = 0
		for renderer in crowd.renderers:
			if renderer.lane == body.lane:
				drawing += 1
		_check(drawing == 1, "after the lanes change, a body in lane %d is drawn by one renderer" % body.lane)
	_check(_draws > before, "and the new renderers draw")
	crowd.queue_free()
	await process_frame
