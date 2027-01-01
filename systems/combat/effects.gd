class_name Effects
extends Node2D
## One-shot sheet effects: a thrust's streak and a blade's trail (issue #104), a
## hit's impact (issue #63). Each plays once and then goes, whatever its owner
## does next: where it was started, or, for a trail, with the body it was
## started on until that body's swing is over. The stage draws this node over
## every fighter, so a streak shows across the enemies it passes through. One pooled system with plain arrays and one draw call site,
## never a node per effect (docs/architecture.md, section 7).

## A blast can land on a whole wave at once, each hit with its impact and some with a death.
const CAPACITY: int = 128

var _count: int = 0
var _sheet: Array[EffectSheet] = []
var _at: PackedVector2Array = PackedVector2Array()
var _facing: PackedInt32Array = PackedInt32Array()
var _scale: PackedFloat32Array = PackedFloat32Array()
var _age: PackedInt32Array = PackedInt32Array()
## The body an effect goes with, and where it sits from that body: a blade's trail stays on the
## blade of a fighter who moves or falls during the swing (issue #104). Null for the others.
var _follow: Array[Node2D] = []
var _offset: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	_sheet.resize(CAPACITY)
	_at.resize(CAPACITY)
	_facing.resize(CAPACITY)
	_scale.resize(CAPACITY)
	_age.resize(CAPACITY)
	_follow.resize(CAPACITY)
	_offset.resize(CAPACITY)


func count() -> int:
	return _count


## Starts `sheet` with its anchor at `at`, pointing the way `facing` does (1 right, -1 left).
## With `follow` it keeps its place from that body until `let_go`, and stays where it is after.
func spawn(sheet: EffectSheet, at: Vector2, facing: int, size: float = 1.0, follow: Node2D = null) -> void:
	if _count == CAPACITY or sheet == null:
		return
	_follow[_count] = follow
	_offset[_count] = at - follow.position if follow != null else Vector2.ZERO
	_sheet[_count] = sheet
	_at[_count] = at
	_facing[_count] = facing
	_scale[_count] = size
	_age[_count] = 0
	_count += 1


## The effects that go with `body` stay where they are from now on: its swing is over.
func let_go(body: Node2D) -> void:
	for i in _count:
		if _follow[i] == body:
			_at[i] = at_of(i)
			_follow[i] = null


func tick() -> void:
	var i: int = 0
	while i < _count:
		# Kept each tick, so an effect whose body is gone stays where it last was.
		if is_instance_valid(_follow[i]):
			_at[i] = _follow[i].position + _offset[i]
		_age[i] += 1
		if _age[i] >= _sheet[i].duration():
			# Fill the hole with the last one: order doesn't matter.
			_count -= 1
			_sheet[i] = _sheet[_count]
			_at[i] = _at[_count]
			_facing[i] = _facing[_count]
			_scale[i] = _scale[_count]
			_age[i] = _age[_count]
			_follow[i] = _follow[_count]
			_offset[i] = _offset[_count]
			_sheet[_count] = null
			_follow[_count] = null
		else:
			i += 1
	queue_redraw()


## Where effect `i`'s anchor is now: where it was started, or where the body it goes with has
## taken it. Read when it is drawn, so a trail is never a tick behind the blade it is on.
func at_of(i: int) -> Vector2:
	if is_instance_valid(_follow[i]):
		return _follow[i].position + _offset[i]
	return _at[i]


## Where effect `i` is drawn, in this node's space. A negative width is a mirrored draw.
func rect_of(i: int) -> Rect2:
	var sheet: EffectSheet = _sheet[i]
	var size: Vector2 = sheet.cell * _scale[i]
	var at: Vector2 = at_of(i)
	if _facing[i] >= 0:
		return Rect2(at - sheet.anchor * _scale[i], size)
	var left: float = at.x - (sheet.cell.x - sheet.anchor.x) * _scale[i]
	return Rect2(Vector2(left, at.y - sheet.anchor.y * _scale[i]), Vector2(-size.x, size.y))


func sheet_of(i: int) -> EffectSheet:
	return _sheet[i]


## The part of its sheet effect `i` shows now.
func region_of(i: int) -> Rect2:
	return _sheet[i].region(_sheet[i].frame_at(_age[i]))


func _draw() -> void:
	for i in _count:
		draw_texture_rect_region(_sheet[i].texture, rect_of(i), region_of(i))
