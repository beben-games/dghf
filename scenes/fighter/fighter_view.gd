class_name FighterView
extends Node2D
## Draws a Fighter. With a skin it shows the sheet's frames. Without one it
## draws a plain figure, so the game always runs with no art at all.
## Add it as a child of the Fighter.

const SKIN_TONE := Color(0.9, 0.75, 0.6)
const STEEL := Color(0.8, 0.82, 0.86)
## The glow of a buff (issue #239): its colour, and the ticks before the buff's end during
## which it blinks, so the player sees it run out.
const GLOW := Color(1.0, 0.8, 0.35)
const GLOW_ENDING: int = 60

## Turns everything this view draws white, for the flash when a hit lands.
const FLASH_SHADER: String = "shader_type canvas_item;
uniform float flash = 0.0;
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash);
}"

static var _flash_shader: Shader

var skin: FighterSkin
var show_boxes: bool = false
## The plain figure's colour, to tell fighters apart.
var body_color: Color = Color(0.35, 0.55, 0.85)
## Darkens the whole fighter, for lanes further back. 1 is unchanged.
var shade: float = 1.0
## Colours a skin to tell players apart (issue #59); the plain figure has body_color for that. White leaves a skin as drawn.
var tint: Color = Color.WHITE
## A short text floating over the head, such as P2. Empty for none.
var tag: String = ""
## The tag's colour: the player's (issue #237), when the figure is in its character's. Left
## clear, the tag is drawn in the figure's colour, lightened.
var tag_color: Color = Color(0.0, 0.0, 0.0, 0.0)
## Where the skin's one-shot effects are played (issue #104). Null plays none.
var effects: Effects
## The effect of a guard that taunts (issue #63): one sheet shown over and over while the
## guard is held, in front of the fighter only, since her guard stops nothing from behind. Its
## anchor sits on `taunt_at`, the point of her shield from her feet when she faces right. Null
## draws none.
var taunt_effect: EffectSheet
var taunt_at: Vector2 = Vector2.ZERO
## The layer the taunt's effect is drawn on, over every body and effect on the stage: the
## crowd a taunt draws in stands in front of her, and would hide it.
const TAUNT_Z: int = 6
var taunt_layer: TauntLayer

var _taunt_ticks: int = 0  # how long the taunt's effect has been showing

## The ring over a downed fighter (issue #240): how far their raise has got, 0 to 1, as the
## stage says each tick. It fills from the top, clockwise. Under 0 there is no ring.
var raise_share: float = -1.0
## Where the ring sits from the feet, over the fallen body and under the tag, and its size.
const RAISE_RING_AT: Vector2 = Vector2(0.0, -180.0)
const RAISE_RING_RADIUS: float = 42.0
const RAISE_RING_WIDTH: float = 12.0
const RAISE_RING_INK: Color = Color(1.0, 0.95, 0.7)

var _effect_move: Move  # the swing whose effect was last looked at, and the frame it was on
var _effect_frame: int = -1
var _effect_started: bool = false
var _effect_follows: bool = false  # the effect last started goes with the fighter

@onready var _fighter: Fighter = get_parent()


func _ready() -> void:
	if _flash_shader == null:
		_flash_shader = Shader.new()
		_flash_shader.code = FLASH_SHADER
	var flash := ShaderMaterial.new()
	flash.shader = _flash_shader
	material = flash
	taunt_layer = TauntLayer.new()
	taunt_layer.view = self
	taunt_layer.z_index = TAUNT_Z
	add_child(taunt_layer)


func _physics_process(_delta: float) -> void:
	(material as ShaderMaterial).set_shader_parameter(&"flash", 1.0 if _fighter.flash_ticks > 0 else 0.0)
	# Half transparent while a dodge can't be hit, so the player sees the window.
	var t: Color = tint if skin != null else Color.WHITE
	modulate = Color(t.r * shade, t.g * shade, t.b * shade, 0.45 if _fighter.is_invincible() else 1.0)
	_start_effect()
	tick_taunt()
	taunt_layer.queue_redraw()
	queue_redraw()


## Starts the effect the skin names for the attack being played, once a swing, on the tick its
## animation reaches the effect's frame. The effect then lives in `effects`, so cancelling the
## attack or a hit's freeze doesn't cut it, and the stage draws it over the enemies it crosses.
## One that says `follow`, a blade's trail, goes with the fighter while that swing lasts.
func _start_effect() -> void:
	if skin == null or effects == null or not _fighter.is_attacking():
		_let_go()
		_effect_move = null
		return
	if _fighter.move != _effect_move or _fighter.move_frame < _effect_frame:
		_let_go()
		_effect_started = false  # a new swing
	_effect_move = _fighter.move
	_effect_frame = _fighter.move_frame
	var animation: StringName = move_animation(_fighter.move)
	if _effect_started or not skin.has(animation):
		return
	var spec: Dictionary = skin.animations[String(animation)].get("effect", {})
	if spec.is_empty() or not skin.effects.has(spec["name"]):
		return
	if skin.index_at(animation, float(_fighter.move_frame) / _fighter.move.total_frames) < int(spec["from"]):
		return
	_effect_started = true
	var way: int = _fighter.facing
	var forward: float = float(spec["at"][0]) * (-1.0 if skin.faces_left else 1.0)
	# The fighter's own position: effects share the stage's space with the hit boxes and the sparks.
	# A blade's trail says `follow`: it goes with her until the swing is over.
	_effect_follows = bool(spec.get("follow", false))
	effects.spawn(skin.effects[spec["name"]], _fighter.position + Vector2(forward * way, float(spec["at"][1])) * _fighter.depth_scale, way, _fighter.depth_scale, _fighter if _effect_follows else null)


## The swing is over, or another has begun: the trail that went with it stays where it is.
func _let_go() -> void:
	if _effect_follows and effects != null:
		effects.let_go(_fighter)
	_effect_follows = false


## Whether the taunt's effect is drawn now: the fighter's guard taunts, and there is a sheet.
func shows_taunt() -> bool:
	return _fighter.taunting() and taunt_effect != null


## One tick of the effect: it runs while it shows, and a guard raised again starts it again.
func tick_taunt() -> void:
	_taunt_ticks = _taunt_ticks + 1 if shows_taunt() else 0


## The frame of its sheet the effect shows now.
func taunt_frame() -> int:
	@warning_ignore("integer_division")
	return (_taunt_ticks / taunt_effect.ticks) % taunt_effect.frames


## Where the effect is drawn, in this view's space: its anchor on her shield, the sheet
## reaching forward from there. Facing left it is mirrored about her feet (a negative width
## is a mirrored draw, and the rectangle's position is then its left edge).
func taunt_rect() -> Rect2:
	var corner: Vector2 = taunt_at - taunt_effect.anchor
	if _fighter.facing < 0:
		return Rect2(Vector2(-corner.x - taunt_effect.cell.x, corner.y), Vector2(-taunt_effect.cell.x, taunt_effect.cell.y))
	return Rect2(corner, taunt_effect.cell)


## Draws the effect on `layer`, a child of this view, so in this view's space.
func draw_taunt_on(layer: CanvasItem) -> void:
	if shows_taunt():
		layer.draw_texture_rect_region(taunt_effect.texture, taunt_rect(), taunt_effect.region(taunt_frame()))


## The taunt's effect alone, on a layer of its own over the crowd.
class TauntLayer:
	extends Node2D

	var view: FighterView

	func _draw() -> void:
		view.draw_taunt_on(self)


func _draw() -> void:
	_draw_shadow()
	if glows():
		_draw_glow()
	if skin != null and skin.has(_animation()):
		_draw_skin()
	else:
		_draw_figure()
	draw_set_transform(Vector2.ZERO)
	if _fighter.telegraphing():
		# The tell of a telegraphed move (issue #67): a red mark over the head.
		draw_colored_polygon(PackedVector2Array([Vector2(-18.0, -340.0), Vector2(18.0, -340.0), Vector2(0.0, -304.0)]), Color(1.0, 0.25, 0.2))
	if not tag.is_empty():
		var at := Vector2(-60.0, -310.0 + sin(_fighter.state_ticks * 0.1) * 4.0)
		draw_string_outline(ThemeDB.fallback_font, at, tag, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 34, 8, Color.BLACK)
		draw_string(ThemeDB.fallback_font, at, tag, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 34, (tag_color if tag_color.a > 0.0 else body_color).lightened(0.4))
	if raise_share >= 0.0:
		# A dark track, then what is held of the raise (issue #240).
		draw_arc(RAISE_RING_AT, RAISE_RING_RADIUS, 0.0, TAU, 40, Color(0.0, 0.0, 0.0, 0.8), RAISE_RING_WIDTH + 8.0)
		draw_arc(RAISE_RING_AT, RAISE_RING_RADIUS, 0.0, TAU, 40, Color(0.25, 0.25, 0.3), RAISE_RING_WIDTH)
		if raise_share > 0.0:
			draw_arc(RAISE_RING_AT, RAISE_RING_RADIUS, -PI / 2.0, -PI / 2.0 + TAU * minf(raise_share, 1.0), 40, RAISE_RING_INK, RAISE_RING_WIDTH)
	if show_boxes:
		draw_circle(Vector2.ZERO, 6.0, Color.YELLOW)
		if _fighter.can_be_hit():
			draw_rect(_local(_fighter.hurt_rect()), Color(0.2, 0.5, 1.0), false, 3.0)
		for rect in _fighter.active_hit_rects():
			draw_rect(_local(rect), Color(1.0, 0.1, 0.1, 0.35))
			draw_rect(_local(rect), Color(1.0, 0.1, 0.1), false, 3.0)


## A screen-space box in this view's coordinates, which are scaled with the fighter.
func _local(rect: Rect2) -> Rect2:
	var s: float = _fighter.depth_scale
	return Rect2((rect.position - _fighter.position) / s, rect.size / s)


## An ellipse on the ground under the fighter. With lanes close together it
## is what says which lane a fighter is in, and where a jump will land.
func _draw_shadow() -> void:
	var shrink: float = clampf(1.0 - _fighter.height / 900.0, 0.5, 1.0)
	draw_set_transform(Vector2(0.0, _fighter.height), 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, 70.0 * shrink, Color(0.0, 0.0, 0.0, 0.35))
	draw_set_transform(Vector2.ZERO)


## Whether the fighter is shown glowing (issue #239): while a buff of its lasts.
func glows() -> bool:
	return _fighter.buff_left > 0


## A warm light behind the fighter, beating, for as long as its buff lasts: soft rings, taller
## than wide, around its middle. In the buff's last second it blinks. Only drawing.
func _draw_glow() -> void:
	var left: int = _fighter.buff_left
	@warning_ignore("integer_division")
	if left <= GLOW_ENDING and (left / 6) % 2 == 0:
		return
	var beat: float = 0.5 + 0.5 * sin(left * 0.3)
	draw_set_transform(Vector2(0.0, -140.0), 0.0, Vector2(0.62, 1.0))
	for ring in 4:
		draw_circle(Vector2.ZERO, 130.0 + 24.0 * ring + 12.0 * beat, Color(GLOW, 0.16))
	draw_set_transform(Vector2.ZERO)


## The animation a move shows. A skin can carry one for that move alone, named like the move
## (Jeanne's running light is `dash_light`, issue #104); without it, it is the one the move names,
## which several moves share. So a skin gains an animation without the move files changing.
func move_animation(move: Move) -> StringName:
	if skin != null and move.id != &"" and skin.has(move.id):
		return move.id
	return move.animation


## The skin animation name for the fighter's state.
func _animation() -> StringName:
	match _fighter.state:
		Fighter.State.WALK, Fighter.State.LANE_CHANGE:
			return &"walk"
		Fighter.State.CROUCH:
			return &"crouch"
		Fighter.State.JUMP:
			return &"jump"
		Fighter.State.ATTACK, Fighter.State.AIR_ATTACK:
			return move_animation(_fighter.move)
		Fighter.State.HITSTUN:
			return &"hurt"
		Fighter.State.LAUNCHED:
			return &"launched"
		Fighter.State.KNOCKDOWN, Fighter.State.DEAD:
			return &"knockdown"
		Fighter.State.GETUP:
			return &"getup"
		Fighter.State.BLOCK:
			return &"block"
		Fighter.State.DODGE:
			return &"dodge"
	if _is_landing():
		return &"land"
	return &"idle"


## Just back on the ground after a jump, and still standing there. This is only
## a look: the fighter is already idle and can act at once, which ends it.
func _is_landing() -> bool:
	return (
		_fighter.state == Fighter.State.IDLE
		and _fighter.previous_state in [Fighter.State.JUMP, Fighter.State.AIR_ATTACK]
		and skin != null and skin.has(&"land")
		and _fighter.state_ticks < skin.duration(&"land")
	)


func _draw_skin() -> void:
	var progress: float = -1.0
	if _fighter.is_attacking():
		progress = float(_fighter.move_frame) / _fighter.move.total_frames
	elif _fighter.state == Fighter.State.JUMP:
		# Rising, then falling: follow the vertical speed across the animation.
		progress = clampf(0.5 - _fighter.vertical_speed / (2.0 * _fighter.jump_speed), 0.0, 0.999)
	var region: Rect2 = skin.region(_animation(), _fighter.state_ticks, progress)
	var flip: bool = (_fighter.facing < 0) != skin.faces_left
	var feet_x: float = skin.cell.x - skin.feet.x if flip else skin.feet.x
	var target := Rect2(Vector2(-feet_x, -skin.feet.y), skin.cell)
	if flip:
		# A negative width draws the region mirrored, in the same place.
		target.size.x = -target.size.x
	draw_texture_rect_region(skin.texture, target, region)


## The plain figure: about 280 pixels tall, facing by `facing`.
func _draw_figure() -> void:
	var f: float = _fighter.facing
	var state: Fighter.State = _fighter.state
	var crouched: bool = state == Fighter.State.CROUCH
	var airborne: bool = _fighter.is_jumping()
	var leg: float = 60.0 if crouched or airborne else 130.0
	_tilt_figure()
	var torso_top: float = -leg - 100.0
	var stride: float = sin(_fighter.state_ticks * 0.35) * 22.0 if state in [Fighter.State.WALK, Fighter.State.LANE_CHANGE] else 0.0
	# legs
	draw_rect(Rect2(-34.0 + stride, -leg, 28.0, leg), body_color.darkened(0.35))
	draw_rect(Rect2(6.0 - stride, -leg, 28.0, leg), body_color.darkened(0.35))
	# torso and head
	draw_rect(Rect2(-40.0, torso_top, 80.0, 100.0), body_color)
	draw_rect(Rect2(-24.0, torso_top - 50.0, 48.0, 48.0), SKIN_TONE)
	draw_rect(_faced(Rect2(20.0, torso_top - 34.0, 12.0, 10.0), f), SKIN_TONE.darkened(0.2))  # nose
	# arm and sword
	var arm := Rect2(10.0, torso_top + 24.0, 50.0, 18.0)
	var sword := Rect2(50.0, torso_top - 40.0, 10.0, 80.0)
	if state == Fighter.State.BLOCK:
		# The sword held upright in front, the arm bent.
		arm = Rect2(10.0, torso_top + 10.0, 36.0, 18.0)
		sword = Rect2(44.0, torso_top - 70.0, 12.0, 130.0)
	elif _fighter.is_attacking():
		var t: float = float(_fighter.move_frame) / _fighter.move.total_frames
		var reach: float = sin(t * PI)
		arm = Rect2(10.0, torso_top + 24.0, 50.0 + 60.0 * reach, 18.0)
		if _fighter.move.projectile_frame >= 0:
			sword = Rect2(arm.end.x - 8.0, torso_top - 10.0, 10.0, 90.0)
		else:
			sword = Rect2(arm.end.x - 6.0, torso_top + 26.0, 150.0 * reach + 20.0, 12.0)
	draw_rect(_faced(arm, f), SKIN_TONE)
	draw_rect(_faced(sword, f), STEEL)


## Leans the plain figure back when it is hit, and lays it down when it falls.
## A hit turns the fighter to face it, so "back" is away from `facing`.
func _tilt_figure() -> void:
	var back: float = -_fighter.facing
	var ticks: float = _fighter.state_ticks
	match _fighter.state:
		Fighter.State.DODGE:
			# Leaning into the dash.
			draw_set_transform(Vector2.ZERO, _fighter.dodge_direction * 0.35)
		Fighter.State.HITSTUN:
			draw_set_transform(Vector2.ZERO, back * 0.3)
		Fighter.State.LAUNCHED:
			draw_set_transform(Vector2.ZERO, back * minf(0.3 + ticks * 0.08, 1.4))
		Fighter.State.KNOCKDOWN, Fighter.State.DEAD:
			draw_set_transform(Vector2(0.0, -40.0), back * PI / 2.0)
		Fighter.State.GETUP:
			var left: float = 1.0 - ticks / _fighter.getup_ticks
			draw_set_transform(Vector2(0.0, -40.0 * left), back * PI / 2.0 * left)


static func _faced(rect: Rect2, facing: float) -> Rect2:
	if facing < 0.0:
		rect.position.x = -rect.position.x - rect.size.x
	return rect
