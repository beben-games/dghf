class_name Prop
extends Body
## A thing on the stage that is not a fighter (issue #64): a barrel that
## breaks in three states under anyone's hits, or the health pickup it drops.
## A Body of team 3, so hits from either side land on it, with no health of
## its own: a barrel counts hits, a potion can't be hit. Pooled by Props.

enum Kind { BARREL, HEALTH }

## Ticks a broken barrel lies there before it goes.
const GONE_AFTER: int = 90

## The barrel's art: a cell a state in a row (whole, cracked, broken), each standing on the
## same pixel of its cell. Made by tools/art/prop_sheet.py.
const BARREL_SHEET: String = "res://assets/sprites/props/barrel_states.png"
const BARREL_CELL: Vector2 = Vector2(128.0, 128.0)
const BARREL_FEET: Vector2 = Vector2(64.0, 120.0)

## Hits a barrel takes: whole, cracked, broken.
@export var barrel_hits: int = 2

var kind: Kind = Kind.BARREL
## Hits left before a barrel breaks.
var hits_left: int = 0
## Whether this barrel has dropped its potion yet.
var dropped: bool = false
## Whether a player has taken this potion.
var taken: bool = false
## Ticks since the barrel broke.
var broken_ticks: int = 0

static var _flash_shader: Shader
static var _barrel_sheet: Texture2D


## The barrel's sheet, loaded once for every barrel.
static func barrel_sheet() -> Texture2D:
	if _barrel_sheet == null:
		_barrel_sheet = load(BARREL_SHEET)
	return _barrel_sheet


func _ready() -> void:
	if _flash_shader == null:
		_flash_shader = Shader.new()
		_flash_shader.code = FighterView.FLASH_SHADER
	var flash := ShaderMaterial.new()
	flash.shader = _flash_shader
	material = flash


## Brings a pooled prop back as `new_kind` on a lane at an x.
func revive(lanes: PackedFloat32Array, scales: PackedFloat32Array, start_lane: int, start_x: float, new_kind: Kind) -> void:
	kind = new_kind
	team = 3
	hurt_box = Rect2(-40.0, -110.0, 80.0, 110.0)
	state = State.IDLE
	previous_state = State.IDLE
	state_ticks = 0
	height = 0.0
	hitstop = 0
	flash_ticks = 0
	hits_left = barrel_hits
	dropped = false
	taken = false
	broken_ticks = 0
	move = null
	facing = 1
	place_on(lanes, start_lane, start_x)
	set_lanes(lanes, scales)
	modulate.a = 1.0
	visible = true


func is_barrel() -> bool:
	return kind == Kind.BARREL


func broken() -> bool:
	return is_barrel() and state == State.DEAD


## The cell of the barrel's sheet this prop shows. Without area for the pickup, which is not in it.
func art_region() -> Rect2:
	if not is_barrel():
		return Rect2()
	var number: int = 2 if broken() else (1 if hits_left < barrel_hits else 0)
	return Rect2(Vector2(BARREL_CELL.x * number, 0.0), BARREL_CELL)


## A barrel that has lain broken long enough, or a potion that was taken: the pool takes it back.
func is_done() -> bool:
	if is_barrel():
		return broken() and broken_ticks >= GONE_AFTER
	return taken


## Not a fighter: no combo count, no pay, and missiles pass it by.
func fights() -> bool:
	return false


## Only a whole or cracked barrel can be hit.
func can_be_hit() -> bool:
	return is_barrel() and state != State.DEAD


## A hit knocks the barrel to its next state; the last one breaks it. No knockback, no launch.
func take_hit(hit: HitBox, _direction: int) -> void:
	hits_left -= 1
	hitstop = hit.hitstop
	flash_ticks = hit.hitstop + 2
	if hits_left <= 0:
		hits_left = 0
		previous_state = state
		state = State.DEAD
		state_ticks = 0
		broken_ticks = 0
		Sounds.play(&"barrel")
	else:
		Sounds.play(&"hit")


func _tick_state() -> void:
	if state == State.DEAD:
		broken_ticks += 1


func _physics_process(_delta: float) -> void:
	(material as ShaderMaterial).set_shader_parameter(&"flash", 1.0 if flash_ticks > 0 else 0.0)
	queue_redraw()


## The barrel from its sheet, on a shadow. The pickup is still the drawn placeholder (a red
## potion that bobs) until its art is picked.
func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, 46.0 if is_barrel() else 22.0, Color(0.0, 0.0, 0.0, 0.3))
	draw_set_transform(Vector2.ZERO)
	if not is_barrel():
		var bob: float = sin(state_ticks * 0.1) * 4.0
		draw_rect(Rect2(-14.0, -44.0 + bob, 28.0, 36.0), Color(0.85, 0.2, 0.25))
		draw_rect(Rect2(-7.0, -58.0 + bob, 14.0, 16.0), Color(0.75, 0.7, 0.6))
		draw_rect(Rect2(-9.0, -40.0 + bob, 6.0, 20.0), Color(1.0, 0.6, 0.65))
		return
	if broken():
		modulate.a = clampf(1.0 - float(broken_ticks - GONE_AFTER / 2) / (GONE_AFTER / 2.0), 0.0, 1.0)
	draw_texture_rect_region(barrel_sheet(), Rect2(-BARREL_FEET, BARREL_CELL), art_region())
