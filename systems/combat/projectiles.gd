class_name Projectiles
extends Node2D
## Everything a move sends out, in one pooled system: plain arrays and one
## draw call site, never a node per projectile. Three kinds: a fireball that
## flies along its lane, a burst that grows around a point and reaches its lane
## and as many beside it as its move says, and a missile that homes on the
## nearest enemy across lanes.

enum Kind { FIREBALL, BURST, MISSILE }

const CAPACITY: int = 64
const RADIUS: float = 34.0
## The fewest ticks a burst's sheet takes to reach its full-size frame, when its move names
## one: a burst that hits at full size at once is still seen to spread.
const SPREAD_LEAST: int = 4
## Where what lies on the ground is drawn: at the height of the stage's own drawing and of the
## back lane's bodies. The stage puts this node before everything that fights, so at that
## height the ground's layer comes after the stage's plain ground and lines, and before every
## body and its shadow. Lower, and a stage that paints its own ground would cover it.
const GROUND_Z: int = 0

var bounds: Vector2 = Vector2(0.0, 1920.0)  # they die outside this x range
## The screen y of each lane, from the stage: a fireball that hits in every lane is drawn once
## on each (issue #63). Empty draws it once, where it flies.
var lane_ys: PackedFloat32Array = PackedFloat32Array()
## How large a body is in each lane, from the stage: each of those is the size of its lane.
## Empty, or not one per lane, draws them all at the size of the lane it was cast in.
var lane_scales: PackedFloat32Array = PackedFloat32Array()

var _count: int = 0
var _kind: PackedInt32Array = PackedInt32Array()
var _x: PackedFloat32Array = PackedFloat32Array()
var _y: PackedFloat32Array = PackedFloat32Array()  # screen y of the centre
var _vx: PackedFloat32Array = PackedFloat32Array()
var _vy: PackedFloat32Array = PackedFloat32Array()
var _age: PackedInt32Array = PackedInt32Array()
var _life: PackedInt32Array = PackedInt32Array()  # ticks it lasts; 0 means until off screen
var _lane: PackedInt32Array = PackedInt32Array()
var _team: PackedInt32Array = PackedInt32Array()
var _hit: Array[HitBox] = []  # null for a projectile that can't hit
var _scale: PackedFloat32Array = PackedFloat32Array()  # drawn size: the move's size times the lane's depth
var _pierce: PackedByteArray = PackedByteArray()  # 1 for one that goes through what it hits
var _all_lanes: PackedByteArray = PackedByteArray()  # 1 for one that hits in every lane
var _lane_reach: PackedByteArray = PackedByteArray()  # lanes to each side of its own it also hits
var _homing: PackedFloat32Array = PackedFloat32Array()  # how hard a missile turns toward its target, 0 for none
var _homing_from: PackedInt32Array = PackedInt32Array()  # the age from which it turns
var _grow: PackedInt32Array = PackedInt32Array()  # ticks a burst takes to reach full size; 0 for 60% of its life
var _art_full: PackedInt32Array = PackedInt32Array()  # the frame of a burst's sheet shown when it is at full size; 0 for an even spread
var _target: Array[Body] = []  # what a missile homes on
var _owner: Array[Body] = []  # who sent it, for the combo count; null for nobody in particular
var _already_hit: Array[PackedInt64Array] = []  # the bodies a piercing one has hit, by instance id
var _art: Array[EffectSheet] = []  # the sheet it is drawn from (issue #63); null draws the plain shape
var _art_scale: PackedFloat32Array = PackedFloat32Array()  # how large the sheet is drawn, the lane's depth included
var _flat: PackedFloat32Array = PackedFloat32Array()  # over 0 for a burst whose sheet is laid on the ground: the share of it made as deep as its lanes


## A projectile that hits is seen (Ben, 2026-12-31: "the sword should always render if it's
## hitting enemies"). Sent into a body at arm's length it hits on the tick it appears and is
## spent before it is ever drawn: every missile of his run that evening, and two fire swords.
## One spent fewer than this many ticks after it appeared is drawn on until then, flying
## through what it hit and fading.
const SHOWN_AT_LEAST: int = 10
## What is only drawn. The fight never reads it, and neither does a replay's check.
var _shown: Array[Shown] = []
## The layer a burst laid on the ground is drawn on, under the bodies (issue #227). Everything
## else is drawn by this node itself, which the stage puts over them.
var ground: Node2D


## A spent projectile still being drawn.
class Shown:
	var kind: Kind
	var at: Vector2
	var velocity: Vector2
	var age: int
	var left: int
	var scale: float
	var art: EffectSheet
	var art_scale: float


func _init() -> void:
	ground = Node2D.new()
	ground.z_as_relative = false
	ground.z_index = GROUND_Z
	ground.draw.connect(_draw_ground)
	add_child(ground)
	for arr in [_kind, _age, _life, _lane, _team, _homing_from, _grow, _art_full]:
		arr.resize(CAPACITY)
	for arr in [_x, _y, _vx, _vy, _scale, _homing, _art_scale]:
		arr.resize(CAPACITY)
	_art.resize(CAPACITY)
	_flat.resize(CAPACITY)
	_hit.resize(CAPACITY)
	_target.resize(CAPACITY)
	_owner.resize(CAPACITY)
	_pierce.resize(CAPACITY)
	_all_lanes.resize(CAPACITY)
	_lane_reach.resize(CAPACITY)
	_already_hit.resize(CAPACITY)
	for i in CAPACITY:
		_already_hit[i] = PackedInt64Array()


func count() -> int:
	return _count


## Sends out projectile number `index` of what `move` describes from `at`, for
## a body of `team` in `lane` facing `facing` and drawn at `depth`. A move with
## several fans them out vertically by their index, and sends each a step further
## along the lane than the one before if it names a step (issue #238). `owner` is
## the body that sent it, credited with its hits.
func spawn_from(move: Move, at: Vector2, lane: int, team: int, facing: int, depth: float, index: int = 0, owner: Body = null) -> void:
	var n: int = maxi(move.projectile_count, 1)
	var vy: float = (index - (n - 1) / 2.0) * move.projectile_spread
	at.x += index * move.projectile_step * facing * depth
	spawn(at, move.projectile_speed * facing, lane, team, move.projectile_hit, depth * move.projectile_size,
			move.projectile_pierce, move.projectile_kind, move.projectile_lifetime, move.projectile_all_lanes,
			move.projectile_homing, vy, move.projectile_homing_delay, owner, move.projectile_grow,
			Vfx.sheet(move.projectile_art), move.projectile_art_scale * depth, move.projectile_lane_reach,
			move.projectile_art_flat, move.projectile_art_full_frame)


## `hit` is what it does to a target of another team in its lane, or null for none. `art` is
## the sheet it is drawn from, at `art_scale` times its own pixels; null draws the plain shape.
func spawn(at: Vector2, velocity_x: float, in_lane: int = 0, of_team: int = 0, hit: HitBox = null, size: float = 1.0,
		pierce: bool = false, kind: Kind = Kind.FIREBALL, life: int = 0, all_lanes: bool = false, homing: float = 0.0,
		velocity_y: float = 0.0, homing_delay: int = 0, owner: Body = null, grow: int = 0,
		art: EffectSheet = null, art_scale: float = 1.0, lane_reach: int = 0,
		flat: float = 0.0, art_full: int = 0) -> void:
	if _count == CAPACITY:
		return
	_kind[_count] = kind
	_x[_count] = at.x
	_y[_count] = at.y
	_vx[_count] = velocity_x
	_vy[_count] = velocity_y
	_age[_count] = 0
	_life[_count] = life
	_lane[_count] = in_lane
	_team[_count] = of_team
	_hit[_count] = hit
	_scale[_count] = size
	_pierce[_count] = 1 if pierce else 0
	_all_lanes[_count] = 1 if all_lanes else 0
	_lane_reach[_count] = clampi(lane_reach, 0, 255)
	_homing[_count] = homing
	_homing_from[_count] = homing_delay
	_grow[_count] = grow
	_target[_count] = null
	_owner[_count] = owner
	_already_hit[_count] = PackedInt64Array()
	_art[_count] = art
	_art_scale[_count] = art_scale
	_flat[_count] = flat
	_art_full[_count] = art_full
	_count += 1


## `bodies` are everyone on the stage this tick, for missiles to find a target.
func tick(bodies: Array[Body] = []) -> void:
	var i: int = 0
	while i < _count:
		if _homing[i] > 0.0 and _age[i] >= _homing_from[i]:
			_home(i, bodies)
		if _kind[i] != Kind.BURST:
			_x[i] += _vx[i]
			_y[i] += _vy[i]
		_age[i] += 1
		var gone: bool = _x[i] < bounds.x - RADIUS * 2.0 or _x[i] > bounds.y + RADIUS * 2.0
		if _life[i] > 0 and _age[i] >= _life[i]:
			gone = true
		if gone:
			remove(i)
		else:
			i += 1
	_tick_shown()
	queue_redraw()
	ground.queue_redraw()


## A missile keeps its speed and turns toward the nearest enemy body it can
## hit, preferring one no other missile of its side is already after, so a
## volley spreads over a crowd instead of piling on one body.
func _home(i: int, bodies: Array[Body]) -> void:
	var target: Body = _target[i]
	if target == null or not is_instance_valid(target) or not target.can_be_hit() or _already_hit[i].has(target.get_instance_id()):
		target = null
		var best: float = INF
		for body in bodies:
			if body.team == _team[i] or not body.fights() or not body.can_be_hit() or _already_hit[i].has(body.get_instance_id()):
				continue
			if not reaches_lane(i, body.lane):
				continue
			var d: float = Vector2(_x[i], _y[i]).distance_to(body.hurt_rect().get_center())
			# A body with a missile already on it, or still reeling from one, counts as far away.
			d += 600.0 * _missiles_after(body, i)
			if body.in_hit_reaction():
				d += 600.0
			if d < best:
				best = d
				target = body
		_target[i] = target
	if target == null:
		return
	var speed: float = Vector2(_vx[i], _vy[i]).length()
	var wanted: Vector2 = (target.hurt_rect().get_center() - Vector2(_x[i], _y[i])).normalized() * speed
	var v: Vector2 = Vector2(_vx[i], _vy[i]).move_toward(wanted, _homing[i])
	v = v.normalized() * speed
	_vx[i] = v.x
	_vy[i] = v.y


## How many other live missiles of projectile `i`'s team are heading for `body`.
func _missiles_after(body: Body, except: int) -> int:
	var n: int = 0
	for j in _count:
		if j != except and _team[j] == _team[except] and _target[j] == body:
			n += 1
	return n


## The box projectile `i` hits with, in screen space. A burst grows over its life.
func rect(i: int) -> Rect2:
	var r: float = radius(i)
	return Rect2(_x[i] - r, _y[i] - r, r * 2.0, r * 2.0)


func radius(i: int) -> float:
	var r: float = RADIUS * _scale[i]
	if _kind[i] == Kind.BURST:
		var grow: float = float(_grow[i]) if _grow[i] > 0 else _life[i] * 0.6
		if grow > 0.0:
			r *= minf(float(_age[i] + 1) / grow, 1.0)
	return r


## The ticks burst `i` takes to reach its full size, counted as `radius` does: it is there on
## the tick whose age is one less.
func _grow_ticks(i: int) -> int:
	return _grow[i] if _grow[i] > 0 else ceili(_life[i] * 0.6)


func lane(i: int) -> int:
	return _lane[i]


func kind(i: int) -> Kind:
	return _kind[i] as Kind


func team(i: int) -> int:
	return _team[i]


func hit(i: int) -> HitBox:
	return _hit[i]


## Whether projectile `i` hits a body standing in `in_lane`: every lane for some, and for the
## rest its own lane and as many to each side as its move says (issue #227).
func reaches_lane(i: int, in_lane: int) -> bool:
	return _all_lanes[i] == 1 or absi(in_lane - _lane[i]) <= _lane_reach[i]


## The body a missile is after, or null: a missile with a target hits only that target.
func target_of(i: int) -> Body:
	return _target[i] if _target[i] != null and is_instance_valid(_target[i]) else null


## The body that sent projectile `i`, or null.
func owner_of(i: int) -> Body:
	return _owner[i] if _owner[i] != null and is_instance_valid(_owner[i]) else null


## Whether projectile `i` goes on after a hit, and whether it has hit `body` already.
func pierces(i: int) -> bool:
	return _pierce[i] == 1


func has_hit(i: int, body: Node) -> bool:
	return _already_hit[i].has(body.get_instance_id())


func mark_hit(i: int, body: Node) -> void:
	_already_hit[i].append(body.get_instance_id())


## 1 if it flies right, -1 if left. A burst pushes away from its centre, so it says 1.
func direction(i: int) -> int:
	return 1 if _vx[i] >= 0.0 else -1


## Removes projectile `i`, which has hit and is done: if it has hardly been seen, it is drawn
## on for the rest of SHOWN_AT_LEAST ticks. A burst is never spent: it lasts its life.
func spend(i: int) -> void:
	if _age[i] < SHOWN_AT_LEAST and _kind[i] != Kind.BURST:
		if _shown.size() >= CAPACITY:
			_shown.remove_at(0)
		var shown := Shown.new()
		shown.kind = _kind[i] as Kind
		shown.at = Vector2(_x[i], _y[i])
		shown.velocity = Vector2(_vx[i], _vy[i])
		shown.age = _age[i]
		shown.left = SHOWN_AT_LEAST - _age[i]
		shown.scale = _scale[i]
		shown.art = _art[i]
		shown.art_scale = _art_scale[i]
		_shown.append(shown)
	remove(i)


## How many spent projectiles are still drawn.
func shown_count() -> int:
	return _shown.size()


func shown_art(k: int) -> EffectSheet:
	return _shown[k].art


## How solid spent projectile `k` is drawn: whole for the first half of its time, then fading.
func shown_alpha(k: int) -> float:
	return minf(1.0, _shown[k].left / (SHOWN_AT_LEAST * 0.5))


## Where spent projectile `k` is drawn: its sheet as `art_rects` places it (a missile's around
## the origin, turned by the drawing), or the square around its plain shape.
func shown_rects(k: int) -> Array[Rect2]:
	var shown: Shown = _shown[k]
	if shown.art == null:
		var r: float = RADIUS * shown.scale
		return [Rect2(shown.at - Vector2(r, r), Vector2(r, r) * 2.0)]
	var at: Vector2 = Vector2.ZERO if shown.kind == Kind.MISSILE else shown.at
	return [_sheet_rect(shown.art, at, shown.art_scale, shown.velocity.x < 0.0)]


func _tick_shown() -> void:
	var k: int = 0
	while k < _shown.size():
		var shown: Shown = _shown[k]
		shown.at += shown.velocity
		shown.age += 1
		shown.left -= 1
		if shown.left <= 0:
			_shown.remove_at(k)
		else:
			k += 1


func _draw_shown() -> void:
	for k in _shown.size():
		var shown: Shown = _shown[k]
		var tint := Color(1.0, 1.0, 1.0, shown_alpha(k))
		if shown.art == null:
			draw_circle(shown.at, RADIUS * shown.scale, Color(0.95, 0.45, 0.1, tint.a))
			continue
		@warning_ignore("integer_division")
		var region: Rect2 = shown.art.region((shown.age / shown.art.ticks) % shown.art.frames)
		if shown.kind == Kind.MISSILE:
			draw_set_transform(shown.at, _angle_of(shown.velocity))
		draw_texture_rect_region(shown.art.texture, shown_rects(k)[0], region, tint)
		if shown.kind == Kind.MISSILE:
			draw_set_transform(Vector2.ZERO)


func remove(i: int) -> void:
	# Fill the hole with the last one: order doesn't matter.
	_count -= 1
	for arr in [_kind, _age, _life, _lane, _team, _homing_from, _grow, _art_full]:
		arr[i] = arr[_count]
	for arr in [_x, _y, _vx, _vy, _scale, _homing, _art_scale]:
		arr[i] = arr[_count]
	_art[i] = _art[_count]
	_art[_count] = null
	_flat[i] = _flat[_count]
	_hit[i] = _hit[_count]
	_hit[_count] = null
	_target[i] = _target[_count]
	_target[_count] = null
	_owner[i] = _owner[_count]
	_owner[_count] = null
	_pierce[i] = _pierce[_count]
	_all_lanes[i] = _all_lanes[_count]
	_lane_reach[i] = _lane_reach[_count]
	_already_hit[i] = _already_hit[_count]
	_already_hit[_count] = PackedInt64Array()
	queue_redraw()
	ground.queue_redraw()


## The sheet projectile `i` is drawn from, or null for the plain shape.
func art_of(i: int) -> EffectSheet:
	return _art[i]


## The frame of its sheet projectile `i` shows now. A burst's frames are spread over its
## life, so the sheet ends as the burst does; what flies shows its sheet over and over.
func art_frame(i: int) -> int:
	var sheet: EffectSheet = _art[i]
	if _kind[i] == Kind.BURST and _life[i] > 0:
		var full: int = _art_full[i]
		if full > 0 and full < sheet.frames and _life[i] > SPREAD_LEAST:
			# Up to the full-size frame while the hit grows, then the rest over what is left of its life.
			var spread: int = clampi(_grow_ticks(i) - 1, SPREAD_LEAST, _life[i] - 1)
			if _age[i] < spread:
				@warning_ignore("integer_division")
				return _age[i] * full / spread
			@warning_ignore("integer_division")
			return mini(full + (_age[i] - spread) * (sheet.frames - full) / (_life[i] - spread), sheet.frames - 1)
		@warning_ignore("integer_division")
		return mini(_age[i] * sheet.frames / _life[i], sheet.frames - 1)
	@warning_ignore("integer_division")
	return (_age[i] / sheet.ticks) % sheet.frames


## How far a missile's sheet is turned, so it points along its flight; 0 for the rest. One
## flying left is mirrored first and turned from there, so it is never upside down.
func art_angle(i: int) -> float:
	if _kind[i] != Kind.MISSILE:
		return 0.0
	return _angle_of(Vector2(_vx[i], _vy[i]))


func _angle_of(v: Vector2) -> float:
	if v.is_zero_approx():
		return 0.0
	return v.angle() if v.x >= 0.0 else (-v).angle()


## Where projectile `i`'s sheet is drawn, its anchor on the projectile: once, or once per lane
## for a fireball that hits in every lane. A negative width is a mirrored draw, for one that
## flies left. A missile's is around the origin: the drawing moves there and turns.
func art_rects(i: int) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if _kind[i] == Kind.MISSILE:
		rects.append(_art_rect(i, Vector2.ZERO, _art_scale[i]))
	elif _kind[i] == Kind.FIREBALL and _all_lanes[i] == 1 and _lane[i] >= 0 and _lane[i] < lane_ys.size():
		var own: float = lane_scales[_lane[i]] if lane_scales.size() == lane_ys.size() else 0.0
		for k in lane_ys.size():
			var s: float = _art_scale[i] * lane_scales[k] / own if own > 0.0 else _art_scale[i]
			rects.append(_art_rect(i, Vector2(_x[i], _y[i] + lane_ys[k] - lane_ys[_lane[i]]), s))
	elif lies_on_the_ground(i):
		rects.append(_flat_rect(i))
	else:
		rects.append(_art_rect(i, Vector2(_x[i], _y[i]), _art_scale[i]))
	return rects


## Whether projectile `i` is a burst with a sheet that is laid on the ground: drawn as deep as
## its lanes, and under the bodies. Never without the stage's lanes.
func lies_on_the_ground(i: int) -> bool:
	return _kind[i] == Kind.BURST and _art[i] != null and _flat[i] > 0.0 and _in_the_lanes(i)


## What lies on the ground, drawn on the layer under the bodies.
func _draw_ground() -> void:
	for i in _count:
		if lies_on_the_ground(i):
			ground.draw_texture_rect_region(_art[i].texture, _flat_rect(i), _art[i].region(art_frame(i)))


## Whether the stage has said where the lanes are, and projectile `i` is in one of them.
func _in_the_lanes(i: int) -> bool:
	return _lane[i] >= 0 and _lane[i] < lane_ys.size()


## The first and the last lane projectile `i` hits.
func lanes_reached(i: int) -> Vector2i:
	if _all_lanes[i] == 1:
		return Vector2i(0, lane_ys.size() - 1)
	return Vector2i(maxi(_lane[i] - _lane_reach[i], 0), mini(_lane[i] + _lane_reach[i], lane_ys.size() - 1))


## A burst's sheet laid on the ground: as wide as upright, around its caster, and its ring
## from half a lane behind the first lane it reaches to half a lane in front of the last.
func _flat_rect(i: int) -> Rect2:
	var lanes: Vector2i = lanes_reached(i)
	var half_a_lane: float = (lane_ys[1] - lane_ys[0]) / 2.0 if lane_ys.size() > 1 else 25.0
	var width: float = _art[i].cell.x * _art_scale[i]
	var height: float = (lane_ys[lanes.y] - lane_ys[lanes.x] + 2.0 * half_a_lane) / _flat[i]
	var middle: float = (lane_ys[lanes.y] + lane_ys[lanes.x]) / 2.0
	var anchor: Vector2 = _art[i].anchor / _art[i].cell
	return Rect2(_x[i] - width * anchor.x, middle - height * anchor.y, width, height)


## Projectile `i`'s sheet at scale `s` with its anchor on `at`, mirrored if it flies left.
func _art_rect(i: int, at: Vector2, s: float) -> Rect2:
	return _sheet_rect(_art[i], at, s, _vx[i] < 0.0)


## `sheet` at scale `s` with its anchor on `at`, mirrored for what flies left.
func _sheet_rect(sheet: EffectSheet, at: Vector2, s: float, left: bool) -> Rect2:
	var size: Vector2 = sheet.cell * s
	if left:
		return Rect2(at + Vector2(-(sheet.cell.x - sheet.anchor.x) * s, -sheet.anchor.y * s), Vector2(-size.x, size.y))
	return Rect2(at - sheet.anchor * s, size)


func _draw_art(i: int) -> void:
	var sheet: EffectSheet = _art[i]
	var region: Rect2 = sheet.region(art_frame(i))
	if _kind[i] == Kind.MISSILE:
		draw_set_transform(Vector2(_x[i], _y[i]), art_angle(i))
	for target in art_rects(i):
		draw_texture_rect_region(sheet.texture, target, region)
	if _kind[i] == Kind.MISSILE:
		draw_set_transform(Vector2.ZERO)


## One drawing site for everything a move sends out. A projectile with a sheet is drawn from
## it; one without keeps the plain shape of its kind: a fireball with a short tail, a burst as
## a growing ring, a missile as a dart with a tail.
func _draw() -> void:
	_draw_shown()
	for i in _count:
		if lies_on_the_ground(i):
			continue  # drawn by the ground's layer, under the bodies
		if _art[i] != null:
			_draw_art(i)
			continue
		var centre := Vector2(_x[i], _y[i])
		match _kind[i]:
			Kind.FIREBALL:
				var back: float = -signf(_vx[i])
				var flicker: float = 1.0 + 0.12 * sin(_age[i] * 0.9)
				var r: float = RADIUS * _scale[i]
				for k in range(4, 0, -1):
					draw_circle(centre + Vector2(back * k * 20.0 * _scale[i], 0.0), r * (1.0 - k * 0.18), Color(0.85, 0.25, 0.08, 0.5))
				draw_circle(centre, r * flicker, Color(0.95, 0.45, 0.1))
				draw_circle(centre, r * 0.6 * flicker, Color(1.0, 0.85, 0.35))
			Kind.BURST:
				var r: float = radius(i)
				var fade: float = 1.0 - float(_age[i]) / maxi(_life[i], 1)
				# A burst that heals is green (issue #238), so it is told from one that hurts.
				var heals: bool = _hit[i] != null and _hit[i].heals
				draw_circle(centre, r, Color(0.4, 0.95, 0.5, 0.25 * fade) if heals else Color(1.0, 0.6, 0.2, 0.25 * fade))
				draw_arc(centre, r, 0.0, TAU, 48, Color(0.55, 1.0, 0.6, fade) if heals else Color(1.0, 0.85, 0.4, fade), 10.0)
				draw_arc(centre, r * 0.7, 0.0, TAU, 48, Color(1.0, 0.95, 0.8, fade * 0.6), 4.0)
			Kind.MISSILE:
				var v := Vector2(_vx[i], _vy[i])
				var dir: Vector2 = v.normalized() if v.length() > 0.0 else Vector2.RIGHT
				var r: float = RADIUS * 0.5 * _scale[i]
				for k in range(5, 0, -1):
					draw_circle(centre - dir * k * 14.0 * _scale[i], r * (1.0 - k * 0.15), Color(0.9, 0.5, 0.15, 0.4))
				draw_circle(centre, r, Color(1.0, 0.8, 0.3))
				draw_line(centre, centre + dir * r * 2.2, Color(1.0, 0.95, 0.7), r * 0.8)
