class_name CrowdRenderer
extends Node2D
## Draws every small fry standing in one lane (issue #132,
## docs/design/2026-12-20-crowd-sheet-renderer.md). The bodies keep the fight and
## draw nothing; the director has one of these per lane, so a lane's crowd is
## one node drawing from the sheet its kind shares, like Projectiles and
## HitSparks draw their pools. A kind with no skin, or a skin without the
## animation asked for, gets the plain figure.
##
## The white flash of a hit is a second renderer under each one, `flash_pass`,
## that draws again only the bodies flashing, through the flash shader. So the
## main pass needs no shader and nothing is set per body.

const SKIN_TONE := Color(0.88, 0.72, 0.58)
const STEEL := Color(0.78, 0.8, 0.84)
const MARK := Color(1.0, 0.25, 0.2)
## Shown for a dead body in place of its ticks: far past the end of any animation.
const HELD: int = 1 << 20
## How tall a man stands, feet to the top of his head, in his sheet's pixels: the four kinds'
## idle frames measure 220 to 230. The plain figure's hood is at 206.
const HEAD: float = 226.0
const HEAD_PLAIN: float = 206.0
## The taunt's mark floats this far over a standing head, from the head to the mark's foot:
## clear of a walking head too, which bobs up to 235. Over a telegraph's red mark, it sits this
## far over that instead.
const TAUNT_MARK_GAP: float = 10.0

## Whose living bodies are drawn, and which lane's.
var director: CrowdDirector
var lane: int = 0
var flash_pass: bool = false

static var _flash_material: ShaderMaterial
static var _shadow: ImageTexture


## A renderer for one lane of `crowd`, with its flash pass under it. Front lanes draw over back ones.
static func for_lane(crowd: CrowdDirector, of_lane: int) -> CrowdRenderer:
	var renderer := CrowdRenderer.new()
	renderer.director = crowd
	renderer.lane = of_lane
	renderer.z_index = of_lane
	var flash := CrowdRenderer.new()
	flash.director = crowd
	flash.lane = of_lane
	flash.flash_pass = true
	if _flash_material == null:
		var shader := Shader.new()
		shader.code = FighterView.FLASH_SHADER
		_flash_material = ShaderMaterial.new()
		_flash_material.shader = shader
		_flash_material.set_shader_parameter(&"flash", 1.0)
	flash.material = _flash_material
	renderer.add_child(flash)
	return renderer


## A white disc every shadow is drawn from, squashed and darkened. One texture, so a lane's
## shadows are one batch: a circle drawn per body is a draw call per body.
static func shadow_texture() -> Texture2D:
	if _shadow == null:
		var side: int = 128
		var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
		var centre := Vector2(side, side) / 2.0
		for y in side:
			for x in side:
				if (Vector2(x + 0.5, y + 0.5) - centre).length() <= side / 2.0:
					image.set_pixel(x, y, Color.WHITE)
		_shadow = ImageTexture.create_from_image(image)
	return _shadow


## The art a body draws from: its kind's, shared by every body of the kind. Null for the plain figure.
static func skin_of(body: CrowdBody) -> FighterSkin:
	if body.kind == null:
		return null
	if body.kind.broken != null:
		# The kind it becomes when its shield breaks: asked for now, so that break loads nothing.
		FighterSkin.shared(body.kind.broken.skin)
	return FighterSkin.shared(body.kind.skin)


## The name of the animation a body shows, as a skin.json names them.
static func animation_of(body: CrowdBody) -> StringName:
	match body.state:
		Body.State.IDLE, Body.State.WALK:
			# Frozen on its feet with the shield up: a hit was just blocked.
			if body.hitstop > 0 and body.shield > 0:
				return &"block"
			return &"walk" if body.state == Body.State.WALK else &"idle"
		Body.State.LANE_CHANGE:
			return &"walk"
		Body.State.ATTACK:
			return body.move.animation if body.move != null else &"idle"
		Body.State.HITSTUN:
			return &"hurt"
		Body.State.LAUNCHED:
			return &"burn_launched" if body.is_burning() else &"launched"
		Body.State.KNOCKDOWN, Body.State.DEAD:
			return &"burn_down" if body.is_burning() else &"knockdown"
		Body.State.GETUP:
			return &"getup"
	return &"idle"


## The region of `skin`'s sheet a body shows now. Without area when the skin has no such
## animation: the plain figure is drawn instead.
static func region_of(body: CrowdBody, skin: FighterSkin) -> Rect2:
	var animation: StringName = animation_of(body)
	if skin == null or not skin.has(animation):
		return Rect2()
	match body.state:
		Body.State.ATTACK:
			if body.move != null:
				# The middle of the tick, so a rounding error can't show the frame before: a
				# sheet baked on its move's ticks has its full reach on the hit tick.
				return skin.region(animation, 0, (body.move_frame + 0.5) / body.move.total_frames)
		Body.State.GETUP:
			return skin.region(animation, 0, float(body.state_ticks) / maxi(body.getup_ticks, 1))
		Body.State.LAUNCHED:
			if body.is_burning():
				# On the fire's own ticks: a hit in the air starts the state's again.
				return skin.region(animation, body.burn_ticks)
		Body.State.DEAD:
			# Its ticks started again when it died: hold the end, don't fall twice.
			return skin.region(animation, HELD)
	return skin.region(animation, body.state_ticks)


## How solid a body is drawn: a dead one fades over the second half of its time on the ground.
static func fade_of(body: CrowdBody) -> float:
	if body.state != Body.State.DEAD:
		return 1.0
	@warning_ignore("integer_division")
	var half: int = body.knockdown_ticks / 2
	return clampf(1.0 - float(body.state_ticks - half) / maxf(body.knockdown_ticks / 2.0, 1.0), 0.0, 1.0)


func _physics_process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if director == null:
		return
	var bodies: Array[CrowdBody] = []
	for body in director.alive():
		if body.lane == lane and (not flash_pass or body.flash_ticks > 0):
			bodies.append(body)
	if bodies.is_empty():
		return
	if not flash_pass:
		# Every shadow first, so the sprites after them share one texture in a row.
		for body in bodies:
			_draw_shadow(body)
	var marked: Array[CrowdBody] = []
	for body in bodies:
		var skin: FighterSkin = skin_of(body)
		var region: Rect2 = region_of(body, skin)
		if region.has_area():
			_draw_sprite(body, skin, region)
			if body.telegraphing():
				marked.append(body)
		else:
			_draw_figure(body)
			draw_set_transform_matrix(Transform2D.IDENTITY)
	if not flash_pass:
		for body in marked:
			_draw_mark(body, skin_of(body))
	# The taunt's marks last, all from one sheet: at most one batch a lane, over its bodies.
	var marks: Array[Rect2] = taunt_mark_rects()
	if not marks.is_empty():
		var sheet: EffectSheet = director.taunt_mark
		var frame: Rect2 = sheet.region(taunt_mark_frame(sheet))
		for rect in marks:
			draw_texture_rect_region(sheet.texture, rect, frame)


## Where this renderer draws the taunt's mark now: one rectangle for each body of its lane that
## wears one. None on the flash pass (a mark is not part of the man, and does not flash), none
## for a crowd with no mark, and none while nobody taunts.
func taunt_mark_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if flash_pass or director == null or director.taunt_mark == null or not director.taunted():
		return rects
	for body in director.alive():
		if body.lane == lane and wears_taunt_mark(body):
			rects.append(taunt_mark_rect(body, director.taunt_mark))
	return rects


## Whether the taunt's mark is drawn over `body` (issue #63): it answers a taunt, and it is on
## its feet. Over a man on the ground or in the air it would float over nothing.
func wears_taunt_mark(body: CrowdBody) -> bool:
	if director.taunt_mark == null:
		return false
	match body.state:
		Body.State.LAUNCHED, Body.State.KNOCKDOWN, Body.State.GETUP, Body.State.DEAD:
			return false
	return director.answers_taunt(body)


## The frame of the mark shown now, on the crowd's own clock: every mark shows the same one.
func taunt_mark_frame(sheet: EffectSheet) -> int:
	@warning_ignore("integer_division")
	return (director.ticks() / sheet.ticks) % sheet.frames


## Where the mark is drawn for `body`: its anchor over the middle of the man, its foot a little
## over his head. The mark keeps its own size in every lane, on whole pixels: it is 29 pixels
## wide, and at a lane's 0.8 or 1.2 its petals came apart. Only its height over the feet
## follows the lane. The sheet's sparkle drifts off to the left, so it is mirrored (a negative
## width) when the player he answers is on his right: it drifts to her.
func taunt_mark_rect(body: CrowdBody, sheet: EffectSheet) -> Rect2:
	var size: float = body.depth_scale
	var tall: float = body.kind.scale if body.kind != null else 1.0
	var plain: bool = skin_of(body) == null
	var head: float = (HEAD_PLAIN if plain else HEAD) * tall
	if body.telegraphing():
		# Over the red mark, whose top is 33 pixels over his sheet's cell (44 over the plain hood).
		head = (HEAD_PLAIN + 44.0 if plain else skin_of(body).feet.y + 33.0) * tall
	var flip: bool = body.target != null and body.target.x > body.x
	var anchor_x: float = sheet.cell.x - sheet.anchor.x if flip else sheet.anchor.x
	var corner: Vector2 = (body.position + Vector2(-anchor_x, -(head + TAUNT_MARK_GAP) * size - sheet.cell.y)).floor()
	var rect := Rect2(corner, sheet.cell)
	if flip:
		rect.size.x = -rect.size.x
	return rect


## The colour a body's art is multiplied by: its lane's shade, and a dead body's fade.
func _tone(body: CrowdBody) -> Color:
	var shade: float = 1.0 if flash_pass else body.shade
	return Color(shade, shade, shade, fade_of(body))


## An ellipse on the ground under the body: it says which lane it is in, and where it will land.
func _draw_shadow(body: CrowdBody) -> void:
	var shrink: float = clampf(1.0 - body.height / 900.0, 0.5, 1.0)
	var ground: Vector2 = body.position + Vector2(0.0, body.height * body.depth_scale)
	var radius: Vector2 = Vector2(50.0, 15.0) * shrink * body.depth_scale
	draw_texture_rect(shadow_texture(), Rect2(ground - radius, radius * 2.0), false, Color(0.0, 0.0, 0.0, 0.35 * fade_of(body)))


## One cell of the kind's sheet, its feet pixel on the body's position, mirrored by its facing.
func _draw_sprite(body: CrowdBody, skin: FighterSkin, region: Rect2) -> void:
	var size: float = body.depth_scale * body.kind.scale
	var flip: bool = (body.facing < 0) != skin.faces_left
	var feet_x: float = skin.cell.x - skin.feet.x if flip else skin.feet.x
	var target := Rect2(body.position + Vector2(-feet_x, -skin.feet.y) * size, skin.cell * size)
	if flip:
		# A negative width draws the region mirrored, in the same place.
		target.size.x = -target.size.x
	draw_texture_rect_region(skin.texture, target, region, _tone(body))


## The tell of a telegraphed move over a body drawn from a sheet: a red mark above its cell.
func _draw_mark(body: CrowdBody, skin: FighterSkin) -> void:
	var size: float = body.depth_scale * body.kind.scale
	var tip: Vector2 = body.position + Vector2(0.0, -(skin.feet.y + 5.0)) * size
	draw_colored_polygon(PackedVector2Array([tip + Vector2(-14.0, -28.0) * size, tip + Vector2(14.0, -28.0) * size, tip]), MARK)


## Draws in the body's own space: its feet at the origin, its lane's size, then the pose given.
func _pose(body: CrowdBody, pose: Transform2D = Transform2D.IDENTITY) -> void:
	draw_set_transform_matrix(Transform2D(0.0, Vector2(body.depth_scale, body.depth_scale), 0.0, body.position) * pose)


## The plain figure: about 190 pixels tall, a hood and a club; the kinds vary
## it (a slighter figure with a knife, a shield, a sling and a rock). The
## wind-up of an attack leans back, the swing leans in; the telegraph of a
## special raises a red mark over the head.
func _draw_figure(body: CrowdBody) -> void:
	var kind: CrowdKind = body.kind
	var state: Body.State = body.state
	var tone: Color = _tone(body)
	var f: float = body.facing
	var back: float = -f
	var lean: float = 0.0
	var size: float = kind.scale if kind != null else 1.0
	var look: CrowdKind.Look = kind.look if kind != null else CrowdKind.Look.PLAIN
	var swinging: bool = state == Body.State.ATTACK and body.move != null
	var pose := Transform2D.IDENTITY
	match state:
		Body.State.ATTACK:
			if swinging:
				var t: float = float(body.move_frame) / body.move.total_frames
				lean = f * (-0.25 if t < 0.45 else 0.3)
			if body.telegraphing():
				lean = f * -0.4
		Body.State.HITSTUN:
			lean = back * 0.3
		Body.State.LAUNCHED:
			lean = back * minf(0.3 + body.state_ticks * 0.08, 1.4)
		Body.State.KNOCKDOWN, Body.State.DEAD:
			pose = Transform2D(back * PI / 2.0, Vector2(size, size), 0.0, Vector2(0.0, -30.0))
		Body.State.GETUP:
			var left: float = 1.0 - float(body.state_ticks) / body.getup_ticks
			pose = Transform2D(back * PI / 2.0 * left, Vector2(size, size), 0.0, Vector2(0.0, -30.0 * left))
	if lean != 0.0 or (size != 1.0 and state != Body.State.KNOCKDOWN and state != Body.State.DEAD and state != Body.State.GETUP):
		pose = Transform2D(lean, Vector2(size, size), 0.0, Vector2.ZERO)
	_pose(body, pose)
	var body_color: Color = body.body_color * tone
	var dark: Color = body.body_color.darkened(0.35) * tone
	var skin_tone: Color = SKIN_TONE * tone
	var steel: Color = STEEL * tone
	var stride: float = sin(body.state_ticks * 0.4) * 14.0 if state == Body.State.WALK else 0.0
	var slim: float = 0.75 if look == CrowdKind.Look.FAST else 1.0
	draw_rect(Rect2(-24.0 * slim + stride, -90.0, 20.0 * slim, 90.0), dark)
	draw_rect(Rect2(4.0 * slim - stride, -90.0, 20.0 * slim, 90.0), dark)
	draw_rect(Rect2(-30.0 * slim, -165.0, 60.0 * slim, 78.0), body_color)
	draw_rect(Rect2(-20.0, -200.0, 40.0, 38.0), skin_tone)
	draw_rect(Rect2(-24.0, -206.0, 48.0, 14.0), dark)  # hood
	var t_swing: float = float(body.move_frame) / body.move.total_frames if swinging else 0.0
	match look:
		CrowdKind.Look.FAST:
			# A knife: short, quick.
			var knife := Rect2(22.0, -140.0, 36.0 + 50.0 * sin(t_swing * PI), 8.0)
			draw_rect(_faced_rect(knife, f), steel)
		CrowdKind.Look.SHIELD:
			# The shield in front, raised high through the bash's wind-up; dented away as it drains.
			var raised: float = -40.0 if body.telegraphing() else 0.0
			var left: float = float(body.shield) / maxf(kind.shield, 1.0) if kind != null else 0.0
			var board := Rect2(26.0, -185.0 + raised, 16.0, 40.0 + 60.0 * left)
			draw_rect(_faced_rect(board, f), STEEL.darkened(0.15) * tone)
			var club := Rect2(26.0, -150.0, 60.0 + 70.0 * sin(t_swing * PI), 12.0)
			draw_rect(_faced_rect(club, f), dark.lightened(0.2))
		CrowdKind.Look.THROWER:
			# A rock in hand until it leaves, and a sling.
			var thrown: bool = swinging and body.move.projectile_frame >= 0 and body.move_frame >= body.move.projectile_frame
			var arm := Rect2(20.0, -150.0 - 60.0 * sin(t_swing * PI), 40.0, 10.0)
			draw_rect(_faced_rect(arm, f), skin_tone)
			if not thrown:
				draw_circle(Vector2(50.0 * f, arm.position.y + 4.0), 12.0, Color(0.5, 0.48, 0.45) * tone)
		_:
			var club := Rect2(26.0, -150.0, 60.0 + 70.0 * sin(t_swing * PI), 12.0)
			draw_rect(_faced_rect(club, f), dark.lightened(0.2))
	if body.telegraphing() and not flash_pass:
		# The tell: a red mark over the head.
		draw_colored_polygon(PackedVector2Array([Vector2(-14.0, -250.0), Vector2(14.0, -250.0), Vector2(0.0, -222.0)]), MARK)


static func _faced_rect(rect: Rect2, f: float) -> Rect2:
	if f < 0.0:
		rect.position.x = -rect.position.x - rect.size.x
	return rect
