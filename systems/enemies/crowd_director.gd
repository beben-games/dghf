class_name CrowdDirector
extends Node2D
## Owns the crowd (docs/architecture.md, section 6): a pool of CrowdBody nodes
## it spawns from and takes back, their thinking in turns, the attack tokens
## that let only a few swing at once, and the spacing that keeps them from
## standing in one another. Tick it after the players and before Combat.
## With several players (issue #59) each body fights the nearest living one and
## the tokens are counted per player. Players are walls in their lane (issue
## #75): bodies go round through the other lanes, never through a player.
## A tick costs in line with the number of bodies, not its square (issue #107):
## the counts a think asks for are kept as the bodies move instead of recounted,
## and the spacing looks only at the bodies standing next to each one. Measure
## it with scenes/stress_test/crowd_director_bench.gd.

## The spacing's cells never number more than this along a lane, however wide the stage.
const MAX_CELLS: int = 1024
## What a body is counted as for one target while the crowd thinks (issue #107), packed in
## one number: which side of the target it stands on in the target's lane, whether it holds
## a token on it, whether it is going round behind a player, and from COUNT_LANE up the
## lane it crowds plus one (0 when it is not within crowd_width of the target).
const COUNT_RIGHT: int = 1
const COUNT_LEFT: int = 2
const COUNT_TOKEN: int = 4
const COUNT_ROUND: int = 8
const COUNT_THROWER: int = 16
const COUNT_LANE: int = 32

## How many bodies the pool holds. Never more than this on stage.
@export var capacity: int = 48
## Ticks between two thinks of the same body; bodies take turns.
@export var think_every: int = 6
## How many may attack the same player at the same time.
@export var attack_tokens: int = 3
## How many throwers may be in their throw at the same player at the same time (issue #97):
## the other tokens stay for the bodies that come close.
@export var thrower_tokens: int = 1
## How close a body walks before it stops and waits, in pixels.
@export var reach: float = 170.0
## The gap bodies keep between each other along a lane.
@export var spacing: float = 90.0
## Ticks a body waits after a swing before it may swing again, between these two.
@export var rest_min: int = 40
@export var rest_max: int = 90
## Ticks the target has to be in another lane before a body follows it there (issue #49).
@export var lane_follow_ticks: int = 45
## How many bodies may crowd the target's lane near it; the rest wait in the lanes beside.
@export var max_per_lane: int = 6
## How far from the target's x a body counts as crowding its lane.
@export var crowd_width: float = 500.0
## How many bodies may stand on one side of the target in its lane before the next one goes around.
@export var max_per_side: int = 3
## A body switches to another player when that one is this much nearer, in pixels.
@export var retarget_margin: float = 300.0
## Players are walls in their lane (issue #75): a body stops this far from one it can't pass.
@export var wall_gap: float = 70.0
## How far past the target a body walks along a side lane before it comes back in on the other side.
@export var flank_past: float = 220.0
## Ticks a body has to be held by a wall on its way before it goes round through another lane.
@export var blocked_ticks: int = 20
## A taunting player (a tank holding its guard, issue #72) draws every body within this range.
@export var taunt_range: float = 900.0
## Taunted bodies converge rather than all hop at once: each waits its own time before each hop,
## between these two; and some, stragglers, wait between the long two instead.
@export var taunt_wait_min: int = 10
@export var taunt_wait_max: int = 50
@export var straggler_chance: float = 0.2
@export var straggler_wait_min: int = 180
@export var straggler_wait_max: int = 360
## After a taunt ends the pile stays put this long before the crowd spreads out again (Ben, after
## playing), and at any time only this many bodies are going round behind a player.
@export var taunt_linger: int = 180
@export var max_flanking: int = 2

var lane_y: PackedFloat32Array = PackedFloat32Array()
var lane_scale: PackedFloat32Array = PackedFloat32Array()
var bounds: Vector2 = Vector2(0.0, 1920.0)
## Who the crowd fights: the players. Set by the stage. Each body picks the nearest living one.
var targets: Array[Body] = []
## Passive bodies stand where they are and never think: for a sandbox where enemies wait to be hit.
var passive: bool = false
## What a body is when spawned with no kind given: the plain small fry (issue #61).
var default_kind: CrowdKind = preload("res://data/enemies/small_fry.tres")
## Where throwers' rocks go. Set by the stage.
var projectiles: Projectiles

## What draws the bodies: one per lane, in the order of the lanes.
var renderers: Array[CrowdRenderer] = []
## The mark drawn over a body that answers a taunt (issue #63): one sheet for the whole crowd,
## drawn by the lanes' renderers. Null draws none.
var taunt_mark: EffectSheet

var _pool: Array[CrowdBody] = []
var _alive: Array[CrowdBody] = []
var _tick: int = 0
## The last tick each player was taunting, for the linger.
var _last_taunt: Dictionary[Body, int] = {}
var _taunted: bool = false
var _rng := RandomNumberGenerator.new()

## The counts a think asks for, per target in the order of `targets`. They are right for the
## body that is thinking: the bodies ticked before it as they are now, the others as they
## were when the tick began, and the thinker itself left out (it is added as it is now).
var _near: PackedInt32Array = PackedInt32Array()  # per target and lane: bodies within crowd_width
var _right: PackedInt32Array = PackedInt32Array()  # per target: of those in its lane, on its right
var _left: PackedInt32Array = PackedInt32Array()  # and on its left
var _tokens: PackedInt32Array = PackedInt32Array()  # per target: tokens held on it, and swings at it
var _throwers: PackedInt32Array = PackedInt32Array()  # per target: throwers in their throw at it
var _going_round: int = 0
var _counted_as: PackedInt32Array = PackedInt32Array()  # per body and target: what it is counted as
var _counted_to: int = 0  # the bodies before this one are counted as they are now
var _count_lanes: int = 0
var _target_x: PackedFloat64Array = PackedFloat64Array()  # where each target is this tick
var _target_lane: PackedInt32Array = PackedInt32Array()
## Who is thinking: its place in `_alive` (-1 outside a think), the target it picked, that
## target's place in `targets`, and whether the counts have been brought up to it yet.
var _thinker: int = -1
var _asked: Body
var _asked_slot: int = -1
var _thinker_counted: bool = false

## The spacing's neighbour search: per lane and cell of the stage, the bodies standing in
## it as a linked list, lowest-numbered first.
var _cell_head: PackedInt32Array = PackedInt32Array()
var _cell_next: PackedInt32Array = PackedInt32Array()
var _cell_of: PackedInt32Array = PackedInt32Array()  # the cell each body is in, -1 when it takes no part
var _spaced_x: PackedFloat64Array = PackedFloat64Array()  # each body's x while the spacing runs
## The walls as the spacing needs them: where each is, and per body and wall the side the
## body is held on, 0 when the wall does not hold it.
var _wall_x: PackedFloat64Array = PackedFloat64Array()
var _held_side: PackedInt32Array = PackedInt32Array()
var _sides: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_rng.seed = 7


func setup(lanes: PackedFloat32Array, scales: PackedFloat32Array, stage_bounds: Vector2) -> void:
	lane_y = lanes
	lane_scale = scales
	bounds = stage_bounds
	for i in capacity:
		var body := CrowdBody.new()
		body.team = 2
		body.apply_kind(default_kind)
		body.bounds = bounds
		body.think_slot = i % think_every
		body.visible = false
		add_child(body)
		_pool.append(body)
	_build_renderers()


## One renderer per lane, each with its flash pass (issue #132): they draw the bodies, back to front.
func _build_renderers() -> void:
	for renderer in renderers:
		remove_child(renderer)
		renderer.free()
	renderers.clear()
	for i in lane_y.size():
		var renderer: CrowdRenderer = CrowdRenderer.for_lane(self, i)
		add_child(renderer)
		renderers.append(renderer)


## The bodies alive right now, in the order they are ticked.
func alive() -> Array[CrowdBody]:
	return _alive


## How many ticks the crowd has lived: the clock its renderers animate the taunt's mark on.
func ticks() -> int:
	return _tick


## Whether `body` answers a taunt right now: the player it is after holds a guard that taunts.
## That is all the fight itself asks before it sends a body into her lane and piles it on her
## side (`_think`, `_wall_holds`); the taunt's range only chooses between players, when a body
## picks its target. Read from what the fight already keeps, for drawing (the mark over its
## head, issue #63): nothing is stored, and the fight does not ask.
func answers_taunt(body: CrowdBody) -> bool:
	var target: Body = body.target
	return not passive and target != null and target.taunting()


## Whether any player was taunting when the crowd last ticked: lets the renderers skip their
## look for marks on every frame nobody taunts.
func taunted() -> bool:
	return _taunted


func count() -> int:
	return _alive.size()


## How many bodies the pool has free: the most a wave can bring (issue #241).
func free_count() -> int:
	return _pool.size()


## Brings one body from the pool to a lane at an x, facing `face`, as `kind` (the plain
## small fry when left out), with `health` times its kind's health (issue #249: a level grows
## it for the players in the fight). Null if the pool is empty.
func spawn(spawn_lane: int, at_x: float, face: int, kind: CrowdKind = null, health: float = 1.0) -> CrowdBody:
	if _pool.is_empty():
		return null
	var body: CrowdBody = _pool.pop_back()
	body.bounds = bounds
	body.projectiles = projectiles
	body.revive(lane_y, lane_scale, spawn_lane, at_x, face, kind if kind != null else default_kind, health)
	_alive.append(body)
	return body


## Takes every body back.
func clear() -> void:
	for body in _alive:
		body.visible = false
		_pool.append(body)
	_alive.clear()


## Where the bodies may stand. The stage moves it with the camera: a little
## past the view on each side, so a wave can walk in from off screen but
## nobody wanders far.
func set_bounds(stage_bounds: Vector2) -> void:
	bounds = stage_bounds
	for body in _alive:
		body.bounds = bounds


func set_lanes(lanes: PackedFloat32Array, scales: PackedFloat32Array) -> void:
	lane_y = lanes
	lane_scale = scales
	for body in _alive:
		body.set_lanes(lanes, scales)
	if renderers.size() != lane_y.size():
		_build_renderers()


func tick() -> void:
	_tick += 1
	var walls: Array[Body] = _walls()
	var sides: PackedInt32Array = _sides_of(walls)
	_taunted = false
	for wall in walls:
		if wall.taunting():
			_last_taunt[wall] = _tick
			_taunted = true
	var thinking: bool = not targets.is_empty() and not passive
	if thinking:
		_count_crowd()
	for i in _alive.size():
		var body: CrowdBody = _alive[i]
		if body.state == Body.State.ATTACK and body.move_frame >= body.move.total_frames - 1 and body.has_token:
			# The swing is over: the token goes back, and the body rests.
			body.has_token = false
			body.rest = _rng.randi_range(rest_min, rest_max)
		elif body.has_token and body.state != Body.State.ATTACK and not (body.wants_attack and (body.state == Body.State.IDLE or body.state == Body.State.WALK)):
			# Knocked out of its swing, or before it began (issue #200): the token goes back
			# at once, for another body or for this one when it is on its feet again. No rest:
			# it has not had its swing.
			body.has_token = false
			body.wants_attack = false
		if body.target != null:
			body.off_lane_ticks = body.off_lane_ticks + 1 if body.lane != body.target.lane else 0
		if body.taunt_wait > 0:
			body.taunt_wait -= 1
		if thinking and _tick % think_every == body.think_slot:
			_thinker = i
			_thinker_counted = false
			_think(body)
			_thinker = -1
			_asked = null
		body.tick()
	_keep_apart(walls, sides)
	_hold_at_walls(walls, sides)
	# The dead go back to the pool once they have lain there a moment.
	var i: int = _alive.size() - 1
	while i >= 0:
		var body: CrowdBody = _alive[i]
		if body.is_done():
			body.visible = false
			body.has_token = false
			_alive.remove_at(i)
			_pool.append(body)
		i -= 1


## One body's decision: whom to fight, then where to go and whether to swing.
func _think(body: CrowdBody) -> void:
	if body.state != Body.State.IDLE and body.state != Body.State.WALK:
		return
	body.wanted_direction = 0
	body.backing_off = false
	body.wants_attack = false
	var target: Body = _pick_target(body)
	if target == null:
		# The fight is over: stand where you are.
		body.flank_lane = -1
		return
	if target != body.target:
		body.target = target
		body.side = 0
		body.off_lane_ticks = 0
		body.flank_lane = -1
	_asked = target
	_asked_slot = targets.find(target)
	var gap: float = target.x - body.x
	if body.lane != target.lane:
		# Taunted: into the target's lane, one hop at a time, cap or no cap, each body after its
		# own wait, so the crowd converges rather than jumps. A body going round behind gives it
		# up; one going round another player in its way carries on.
		if not target.taunting():
			body.taunt_wait = -1
		elif body.flank_lane < 0 or body.flank_dist == flank_past:
			if body.taunt_wait < 0:
				body.taunt_wait = _taunt_wait()
			elif body.taunt_wait == 0:
				body.flank_lane = -1
				body.taunt_wait = -1
				body.start_lane_change(body.lane + (1 if target.lane > body.lane else -1))
				return
			# Meanwhile, close in along this lane.
			if absf(gap) > body.reach():
				body.wanted_direction = 1 if gap > 0.0 else -1
			if absf(gap) > 10.0:
				body.facing = 1 if gap > 0.0 else -1
			return
		if body.flank_lane >= 0:
			_flank(body, target)
			return
		# Follow across lanes after a moment, one lane at a time, unless the target's lane is full.
		# Meanwhile shadow the target's x from this lane.
		if body.off_lane_ticks >= lane_follow_ticks and _in_target_lane(target) < max_per_lane:
			body.start_lane_change(body.lane + (1 if target.lane > body.lane else -1))
			return
		if absf(gap) > body.reach():
			body.wanted_direction = 1 if gap > 0.0 else -1
		if absf(gap) > 10.0:
			body.facing = 1 if gap > 0.0 else -1
		return
	# In the target's lane. A body keeps to the side of the target it arrived on. When that side
	# is full and the other has room, or a player's wall has held it on its way for a while, it
	# goes round through a side lane (issue #75): never through a player.
	body.flank_lane = -1
	var here: int = 1 if body.x > target.x else -1
	if body.side == 0:
		body.side = here
	var goal_side: int = here
	var goal_dist: float = body.reach()
	# A taunting target is piled on from this side, and stays piled on for a while after the
	# taunt ends: no going round behind it. Otherwise only a few go round at a time.
	var piled: bool = target.taunting() or _tick - _last_taunt.get(target, -100000) < taunt_linger
	if not piled and _flanking_round() < max_flanking and _on_side(target, here) > max_per_side and _on_side(target, -here) < max_per_side and _room(target, -here):
		goal_side = -here
		goal_dist = flank_past
	if goal_side != here or body.blocked >= blocked_ticks:
		var side_lane: int = _flank_lane(target)
		if side_lane >= 0:
			body.side = goal_side
			body.flank_side = goal_side
			body.flank_dist = goal_dist
			body.flank_lane = side_lane
			body.blocked = 0
			body.start_lane_change(side_lane)
			return
	if absf(gap) > body.reach():
		body.wanted_direction = 1 if gap > 0.0 else -1
		return
	if body.keep_away() > 0.0 and absf(gap) < body.keep_away() and body.may_back_off() and _room(target, here):
		# A thrower keeps its distance, a step at a time (issue #97).
		body.wanted_direction = here
		body.backing_off = true
		return
	body.facing = 1 if gap > 0.0 else -1
	if body.rest == 0 and not body.has_token and _tokens_on(target) < attack_tokens and (not body.throws() or _throwers_on(target) < thrower_tokens) and target.can_be_hit():
		body.has_token = true
		body.wants_attack = true
		# Now and then the kind's special instead of its usual swing (the shield bash).
		body.use_special = body.kind != null and body.kind.special != null and body.kind.special_one_in > 0 and _rng.randi_range(1, body.kind.special_one_in) == 1


## Along the side lane to the goal, which follows the target, then back into the
## target's lane when it has room; waiting beside the target meanwhile.
func _flank(body: CrowdBody, target: Body) -> void:
	var goal_x: float = clampf(target.x + body.flank_side * body.flank_dist, bounds.x, bounds.y)
	var to_goal: float = goal_x - body.x
	if absf(to_goal) > 12.0:
		body.wanted_direction = 1 if to_goal > 0.0 else -1
		body.facing = body.wanted_direction
		return
	body.facing = 1 if target.x > body.x else -1
	# Back in when the lane has room, or when the side it is heading for has: a pile past the
	# cap on one side (after a taunt) must not keep the far side empty.
	if _in_target_lane(target) < max_per_lane or _on_side(target, body.flank_side) < max_per_side:
		body.flank_lane = -1
		body.start_lane_change(body.lane + (1 if target.lane > body.lane else -1))


## How many bodies are going round behind a player right now.
func _flanking_round() -> int:
	var n: int = 0
	if _thinker >= 0:
		if not _thinker_counted:
			_count_up_to_thinker()
		var me: CrowdBody = _alive[_thinker]
		n = _going_round
		if me.flank_lane >= 0 and me.flank_dist == flank_past:
			n += 1
		return n
	for body in _alive:
		if body.flank_lane >= 0 and body.flank_dist == flank_past:
			n += 1
	return n


## How long a body waits before its next hop toward a taunting target: a short while, or a
## long one for a straggler.
func _taunt_wait() -> int:
	if _rng.randf() < straggler_chance:
		return _rng.randi_range(straggler_wait_min, straggler_wait_max)
	return _rng.randi_range(taunt_wait_min, taunt_wait_max)


## The lane beside the target's with the most room, or -1 when both are full.
func _flank_lane(target: Body) -> int:
	var best: int = -1
	var fewest: int = max_per_lane
	for side_lane in [target.lane - 1, target.lane + 1]:
		if side_lane < 0 or side_lane >= lane_y.size():
			continue
		var n: int = _in_lane_near(side_lane, target)
		if n < fewest:
			fewest = n
			best = side_lane
	return best


## The living players: nobody walks through them in their lane (issue #75). One in a dash
## that passes (issue #239) is no wall while it does: it goes through the crowd, and whoever
## it leaves behind is on its other side when it stands again.
func _walls() -> Array[Body]:
	var walls: Array[Body] = []
	for wall in targets:
		if wall.state != Body.State.DEAD and not _passing(wall):
			walls.append(wall)
	return walls


func _passing(wall: Body) -> bool:
	var fighter: Fighter = wall as Fighter
	return fighter != null and fighter.passing()


## Which side of each wall every body is on, before it moves: 1 right, -1 left, 0 when the
## wall is not in its lane or the body is in the air. One entry per body and wall.
func _sides_of(walls: Array[Body]) -> PackedInt32Array:
	var sides: PackedInt32Array = _sides
	if sides.size() != _alive.size() * walls.size():
		sides.resize(_alive.size() * walls.size())
	for i in _alive.size():
		var body: CrowdBody = _alive[i]
		for j in walls.size():
			var wall: Body = walls[j]
			var on_feet: bool = body.state != Body.State.LAUNCHED and body.state != Body.State.DEAD and body.state != Body.State.LANE_CHANGE
			sides[i * walls.size() + j] = (1 if body.x >= wall.x else -1) if on_feet and _wall_holds(wall, body) else 0
	return sides


## After everyone has moved: a body that crossed a wall, or came closer than
## wall_gap, is put back a step short of it. One walking into the wall counts
## how long it has been held, so it can go round.
func _hold_at_walls(walls: Array[Body], sides: PackedInt32Array) -> void:
	for i in _alive.size():
		var body: CrowdBody = _alive[i]
		var held: bool = false
		for j in walls.size():
			var side: int = sides[i * walls.size() + j]
			if side == 0 or body.state == Body.State.LAUNCHED or body.state == Body.State.DEAD or body.state == Body.State.LANE_CHANGE:
				continue
			var wall: Body = walls[j]
			if not _wall_holds(wall, body):
				continue
			var gap: float = (body.x - wall.x) * side
			if gap < wall_gap:
				body.x = clampf(wall.x + side * wall_gap, bounds.x, bounds.y)
			# Standing at a wall it wants to walk through: held, unless the wall is the player it is
			# after, which is where it wants to be.
			if gap <= wall_gap + 0.5 and body.wanted_direction == -side and wall != body.target:
				held = true
		body.blocked = body.blocked + 1 if held else 0


## Whether `wall` holds `body`: in its lane, or in every lane while it taunts the body
## (issue #72), so a crowd converging on a tank stays on its side of it.
func _wall_holds(wall: Body, body: CrowdBody) -> bool:
	return body.lane == wall.lane or (wall.taunting() and body.target == wall)


## The nearest taunting player in range, else the living target nearest to
## `body`, unless the one it has is still close to as near: the crowd does not
## flicker between two players standing together. Null when everyone is down.
func _pick_target(body: CrowdBody) -> Body:
	var best: Body = null
	var best_gap: float = INF
	for candidate in targets:
		if candidate.state == Body.State.DEAD:
			continue
		var gap: float = absf(candidate.x - body.x)
		if candidate.taunting() and gap <= taunt_range and (best == null or not best.taunting() or gap < best_gap):
			best = candidate
			best_gap = gap
		elif gap < best_gap and (best == null or not best.taunting()):
			best = candidate
			best_gap = gap
	if best != null and best.taunting():
		return best
	var current: Body = body.target
	if best == null or current == null or current.state == Body.State.DEAD:
		return best
	return current if absf(current.x - body.x) <= best_gap + retarget_margin else best


## How many bodies hold an attack token on `target`, or are swinging at it.
func _tokens_on(target: Body) -> int:
	var n: int = 0
	if _counts_serve(target):
		var me: CrowdBody = _alive[_thinker]
		n = _tokens[_asked_slot]
		if me.target == target and (me.has_token or me.state == Body.State.ATTACK):
			n += 1
		return n
	for body in _alive:
		if body.target == target and (body.has_token or body.state == Body.State.ATTACK):
			n += 1
	return n


## How many throwers are in their throw at `target`, or about to start it.
func _throwers_on(target: Body) -> int:
	var n: int = 0
	if _counts_serve(target):
		var me: CrowdBody = _alive[_thinker]
		n = _throwers[_asked_slot]
		if me.target == target and me.throwing():
			n += 1
		return n
	for body in _alive:
		if body.target == target and body.throwing():
			n += 1
	return n


## How many bodies stand on `side` of the target in its lane, near it.
func _on_side(target: Body, side: int) -> int:
	var n: int = 0
	if _counts_serve(target):
		var me: CrowdBody = _alive[_thinker]
		if side > 0:
			n = _right[_asked_slot]
		elif side < 0:
			n = _left[_asked_slot]
		if me.lane == target.lane and (me.x - target.x) * side > 0.0 and absf(me.x - target.x) < crowd_width:
			n += 1
		return n
	for body in _alive:
		if body.lane == target.lane and (body.x - target.x) * side > 0.0 and absf(body.x - target.x) < crowd_width:
			n += 1
	return n


## Whether there is stage on `side` of the target for a body to stand on.
func _room(target: Body, side: int) -> bool:
	var there: float = target.x + side * reach
	return there > bounds.x and there < bounds.y


## How many bodies are in the target's lane within crowd_width of it.
func _in_target_lane(target: Body) -> int:
	return _in_lane_near(target.lane, target)


## How many bodies are in `which_lane` within crowd_width of the target.
func _in_lane_near(which_lane: int, target: Body) -> int:
	var n: int = 0
	if which_lane >= 0 and which_lane < _count_lanes and _counts_serve(target):
		var me: CrowdBody = _alive[_thinker]
		n = _near[_asked_slot * _count_lanes + which_lane]
		if me.lane == which_lane and absf(me.x - target.x) < crowd_width:
			n += 1
		return n
	for body in _alive:
		if body.lane == which_lane and absf(body.x - target.x) < crowd_width:
			n += 1
	return n


## The counts above, kept instead of recounted (issue #107). A think asks them several
## times, and counting the whole crowd each time made a tick cost the square of the crowd.
## Only the body being ticked changes while the bodies take their turns, and the targets
## have moved already, so: count everybody once as the tick begins, and before a body
## that asks, bring the count up to date for the bodies ticked since the last one who
## asked. The body that asks is taken out and added as it stands when it asks, so the
## answer is the one a full recount would give at that moment.
func _count_crowd() -> void:
	var slots: int = targets.size()
	_count_lanes = lane_y.size()
	if _near.size() != slots * _count_lanes:
		_near.resize(slots * _count_lanes)
	if _right.size() != slots:
		_right.resize(slots)
		_left.resize(slots)
		_tokens.resize(slots)
		_throwers.resize(slots)
		_target_x.resize(slots)
		_target_lane.resize(slots)
	_near.fill(0)
	_right.fill(0)
	_left.fill(0)
	_tokens.fill(0)
	_throwers.fill(0)
	_going_round = 0
	for slot in slots:
		_target_x[slot] = targets[slot].x
		_target_lane[slot] = targets[slot].lane
	if _counted_as.size() < _alive.size() * slots:
		_counted_as.resize(_alive.size() * slots)
	_counted_as.fill(0)
	_counted_to = 0
	_recount(_alive.size())
	_counted_to = 0


## Counts the bodies from the last one counted up to number `up_to` as they are now.
func _recount(up_to: int) -> void:
	var slots: int = targets.size()
	for i in range(_counted_to, up_to):
		var body: CrowdBody = _alive[i]
		var x: float = body.x
		var lane: int = body.lane
		var token: bool = body.has_token or body.state == Body.State.ATTACK
		var thrower: bool = body.throwing()
		var going_round: bool = body.flank_lane >= 0 and body.flank_dist == flank_past
		for slot in slots:
			var now: int = 0
			var from_target: float = x - _target_x[slot]
			if absf(from_target) < crowd_width:
				if lane >= 0 and lane < _count_lanes:
					now = (lane + 1) * COUNT_LANE
				if lane == _target_lane[slot]:
					if from_target > 0.0:
						now |= COUNT_RIGHT
					elif from_target < 0.0:
						now |= COUNT_LEFT
			if token and body.target == targets[slot]:
				now |= COUNT_TOKEN
				if thrower:
					now |= COUNT_THROWER
			if going_round and slot == 0:
				now |= COUNT_ROUND
			var before: int = _counted_as[i * slots + slot]
			if now != before:
				if before != 0:
					_count(slot, before, -1)
				if now != 0:
					_count(slot, now, 1)
				_counted_as[i * slots + slot] = now
	_counted_to = maxi(_counted_to, up_to)


## Adds `by` to every count that `counted` stands for, for the target in `slot`.
func _count(slot: int, counted: int, by: int) -> void:
	if counted >= COUNT_LANE:
		@warning_ignore("integer_division")
		_near[slot * _count_lanes + counted / COUNT_LANE - 1] += by
	if counted & COUNT_RIGHT != 0:
		_right[slot] += by
	elif counted & COUNT_LEFT != 0:
		_left[slot] += by
	if counted & COUNT_TOKEN != 0:
		_tokens[slot] += by
	if counted & COUNT_THROWER != 0:
		_throwers[slot] += by
	if counted & COUNT_ROUND != 0:
		_going_round += by


## Brings the counts up to the body that is thinking, and takes that body out of them.
func _count_up_to_thinker() -> void:
	_recount(_thinker)
	var slots: int = targets.size()
	for slot in slots:
		var before: int = _counted_as[_thinker * slots + slot]
		if before != 0:
			_count(slot, before, -1)
			_counted_as[_thinker * slots + slot] = 0
	_thinker_counted = true


## Whether the kept counts answer a question about `target`: a body is thinking, and
## `target` is the one it picked among the director's targets. Brings them up to date.
func _counts_serve(target: Body) -> bool:
	if _thinker < 0 or _asked_slot < 0 or target != _asked:
		return false
	if not _thinker_counted:
		_count_up_to_thinker()
	return true


## Bodies in the same lane that stand too close push each other apart a little,
## so a crowd spreads along the lane instead of stacking in one spot.
##
## The rule is the one of `_keep_apart_pairwise` below, body by body in the order they
## are ticked, each against every later one. This finds the same pairs in the same order
## without looking at the whole crowd (issue #107): the bodies are sorted into cells a
## little wider than `spacing` along each lane, lowest-numbered first in each cell, and a
## body only looks in its own cell and the two beside it, since nobody further off can be
## within `spacing`. A pushed body is moved to its new cell at once, and a body that is
## pushed into another cell while it looks carries on from there, so however far a pass
## moves a body, each pair meets exactly as it would have. A body's turn done, it leaves
## its cell: no later body looks back at it.
func _keep_apart(walls: Array[Body], sides: PackedInt32Array) -> void:
	var n: int = _alive.size()
	if n < 2 or not spacing > 0.0:
		return
	var lanes: int = lane_y.size()
	var wall_count: int = walls.size()
	var low: float = bounds.x
	var high: float = bounds.y
	# The cells: wider than the spacing by a pixel, so rounding never puts two bodies that
	# are within it more than one cell apart; clamped at both ends, so a body outside the
	# bounds is in the end cell. With no stage to speak of, one cell a lane.
	var width: float = high - low
	var cells: int = 1
	var per_px: float = 0.0
	if width > 0.0 and width < 1.0e7:
		var cell_width: float = maxf(spacing + 1.0, width / MAX_CELLS)
		cells = int(width / cell_width) + 2
		per_px = 1.0 / cell_width
	var top: float = float(cells - 1)
	if _cell_head.size() != lanes * cells:
		_cell_head.resize(lanes * cells)
	_cell_head.fill(n)  # `n` ends a list: higher than any body's number
	if _cell_next.size() < n:
		_cell_next.resize(n)
		_cell_of.resize(n)
		_spaced_x.resize(n)
	if wall_count > 0:
		if _held_side.size() < n * wall_count:
			_held_side.resize(n * wall_count)
		if _wall_x.size() != wall_count:
			_wall_x.resize(wall_count)
		for w in wall_count:
			_wall_x[w] = walls[w].x
	# Into the cells, highest-numbered first, so each list runs from the lowest up.
	var i: int = n - 1
	while i >= 0:
		var body: CrowdBody = _alive[i]
		var state: Body.State = body.state
		if state == Body.State.LAUNCHED or state == Body.State.DEAD:
			_cell_of[i] = -1
		else:
			var lane: int = body.lane
			if lane < 0 or lane >= lanes:
				# A body outside the lanes has no cell: the plain way, which needs none.
				_keep_apart_pairwise(walls, sides)
				return
			var x: float = body.x
			var cell: int = lane * cells + int(clampf((x - low) * per_px, 0.0, top))
			_spaced_x[i] = x
			_cell_of[i] = cell
			_cell_next[i] = _cell_head[cell]
			_cell_head[cell] = i
			# Which walls hold it, once: neither its lane nor its target changes in here.
			for w in wall_count:
				var side: int = sides[i * wall_count + w]
				_held_side[i * wall_count + w] = side if side != 0 and _wall_holds(walls[w], body) else 0
		i -= 1

	for a in n:
		var cell_a: int = _cell_of[a]
		if cell_a < 0:
			continue
		# `a` is the lowest-numbered body left in its cell. Out it goes.
		_cell_head[cell_a] = _cell_next[a]
		var row: int = cell_a - cell_a % cells
		# The next body to look at in the cell before, its own and the cell after.
		var before: int = _cell_head[cell_a - 1] if cell_a > row else n
		var here: int = _cell_head[cell_a]
		var after: int = _cell_head[cell_a + 1] if cell_a < row + cells - 1 else n
		if before == n and here == n and after == n:
			continue
		var ax: float = _spaced_x[a]
		var moved: bool = false
		while true:
			# The lowest-numbered of the three, as the plain way would meet them.
			var b: int = before
			if here < b:
				b = here
			if after < b:
				b = after
			if b == n:
				break
			if b == before:
				before = _cell_next[b]
			elif b == here:
				here = _cell_next[b]
			else:
				after = _cell_next[b]
			var bx: float = _spaced_x[b]
			var gap: float = bx - ax
			if absf(gap) < spacing:
				var push: float = (spacing - absf(gap)) * 0.25
				var sign_gap: float = 1.0 if gap >= 0.0 else -1.0
				# A push never carries a body past a wall: the one at the wall stays, and the
				# crowd behind it spreads back over the next ticks.
				ax = clampf(ax - sign_gap * push, low, high)
				bx = clampf(bx + sign_gap * push, low, high)
				for w in wall_count:
					var side: int = _held_side[a * wall_count + w]
					if side != 0 and (ax - _wall_x[w]) * side < wall_gap:
						ax = clampf(_wall_x[w] + side * wall_gap, low, high)
					side = _held_side[b * wall_count + w]
					if side != 0 and (bx - _wall_x[w]) * side < wall_gap:
						bx = clampf(_wall_x[w] + side * wall_gap, low, high)
				moved = true
				_spaced_x[b] = bx
				_alive[b].x = bx
				# Both are inside the bounds now, so their cells need no clamping.
				var cell_b: int = row + int((bx - low) * per_px)
				if cell_b != _cell_of[b]:
					_change_cell(b, cell_b)
				var cell_now: int = row + int((ax - low) * per_px)
				if cell_now != cell_a:
					# Pushed into another cell: look around that one, from `b` on.
					cell_a = cell_now
					before = _first_after(cell_a - 1, b) if cell_a > row else n
					here = _first_after(cell_a, b)
					after = _first_after(cell_a + 1, b) if cell_a < row + cells - 1 else n
		if moved:
			_alive[a].x = ax


## The lowest-numbered body in `cell` numbered above `b`, or the number that ends a list.
func _first_after(cell: int, b: int) -> int:
	var at: int = _cell_head[cell]
	while at <= b:
		at = _cell_next[at]
	return at


## Moves body `b` to another cell's list, keeping the list lowest-numbered first.
func _change_cell(b: int, to: int) -> void:
	var from: int = _cell_of[b]
	var at: int = _cell_head[from]
	if at == b:
		_cell_head[from] = _cell_next[b]
	else:
		while _cell_next[at] != b:
			at = _cell_next[at]
		_cell_next[at] = _cell_next[b]
	at = _cell_head[to]
	if at > b:
		_cell_next[b] = at
		_cell_head[to] = b
	else:
		while _cell_next[at] < b:
			at = _cell_next[at]
		_cell_next[b] = _cell_next[at]
		_cell_next[at] = b
	_cell_of[b] = to


## The spacing rule, plainly: every pair of living bodies, in the order they are ticked.
## What `_keep_apart` must do to the crowd, exactly. It costs the square of the crowd, so
## it only runs when a body is in no lane, and in the test that compares the two.
func _keep_apart_pairwise(walls: Array[Body], sides: PackedInt32Array) -> void:
	for i in _alive.size():
		var a: CrowdBody = _alive[i]
		if a.state == Body.State.LAUNCHED or a.state == Body.State.DEAD:
			continue
		for j in range(i + 1, _alive.size()):
			var b: CrowdBody = _alive[j]
			if b.lane != a.lane or b.state == Body.State.LAUNCHED or b.state == Body.State.DEAD:
				continue
			var gap: float = b.x - a.x
			if absf(gap) < spacing:
				var push: float = (spacing - absf(gap)) * 0.25
				var sign_gap: float = 1.0 if gap >= 0.0 else -1.0
				# A push never carries a body past a wall: the one at the wall stays, and the
				# crowd behind it spreads back over the next ticks.
				a.x = _short_of_walls(i, clampf(a.x - sign_gap * push, bounds.x, bounds.y), walls, sides)
				b.x = _short_of_walls(j, clampf(b.x + sign_gap * push, bounds.x, bounds.y), walls, sides)


## `x` for body number `i`, kept on its side of every wall that holds it, a step short.
func _short_of_walls(i: int, x: float, walls: Array[Body], sides: PackedInt32Array) -> float:
	var body: CrowdBody = _alive[i]
	for j in walls.size():
		var side: int = sides[i * walls.size() + j]
		if side == 0:
			continue
		var wall: Body = walls[j]
		if _wall_holds(wall, body) and (x - wall.x) * side < wall_gap:
			x = clampf(wall.x + side * wall_gap, bounds.x, bounds.y)
	return x
