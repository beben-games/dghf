class_name Effects
extends Node2D
## One-shot sheet effects: a thrust's streak (issue #104), a hit's impact
## (issue #63). Each plays once where
## it was started and then goes, whatever its owner does next, and the stage
## draws this node over every fighter, so a streak shows across the enemies it
## passes through. One pooled system with plain arrays and one draw call site,
## never a node per effect (docs/architecture.md, section 7).

## A blast can land on a whole wave at once, each hit with its impact and some with a death.
const CAPACITY: int = 128

var _count: int = 0
var _sheet: Array[EffectSheet] = []
var _at: PackedVector2Array = PackedVector2Array()
var _facing: PackedInt32Array = PackedInt32Array()
var _scale: PackedFloat32Array = PackedFloat32Array()
var _age: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_sheet.resize(CAPACITY)
	_at.resize(CAPACITY)
	_facing.resize(CAPACITY)
	_scale.resize(CAPACITY)
	_age.resize(CAPACITY)


func count() -> int:
	return _count


## Starts `sheet` with its anchor at `at`, pointing the way `facing` does (1 right, -1 left).
func spawn(sheet: EffectSheet, at: Vector2, facing: int, size: float = 1.0) -> void:
	if _count == CAPACITY or sheet == null:
		return
	_sheet[_count] = sheet
	_at[_count] = at
	_facing[_count] = facing
	_scale[_count] = size
	_age[_count] = 0
	_count += 1


func tick() -> void:
	var i: int = 0
	while i < _count:
		_age[i] += 1
		if _age[i] >= _sheet[i].duration():
			# Fill the hole with the last one: order doesn't matter.
			_count -= 1
			_sheet[i] = _sheet[_count]
			_at[i] = _at[_count]
			_facing[i] = _facing[_count]
			_scale[i] = _scale[_count]
			_age[i] = _age[_count]
			_sheet[_count] = null
		else:
			i += 1
	queue_redraw()


## Where effect `i` is drawn, in this node's space. A negative width is a mirrored draw.
func rect_of(i: int) -> Rect2:
	var sheet: EffectSheet = _sheet[i]
	var size: Vector2 = sheet.cell * _scale[i]
	if _facing[i] >= 0:
		return Rect2(_at[i] - sheet.anchor * _scale[i], size)
	var left: float = _at[i].x - (sheet.cell.x - sheet.anchor.x) * _scale[i]
	return Rect2(Vector2(left, _at[i].y - sheet.anchor.y * _scale[i]), Vector2(-size.x, size.y))


func sheet_of(i: int) -> EffectSheet:
	return _sheet[i]


## The part of its sheet effect `i` shows now.
func region_of(i: int) -> Rect2:
	return _sheet[i].region(_sheet[i].frame_at(_age[i]))


func _draw() -> void:
	for i in _count:
		draw_texture_rect_region(_sheet[i].texture, rect_of(i), region_of(i))
