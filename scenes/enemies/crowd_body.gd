class_name CrowdBody
extends Body
## A small-fry enemy: the crowd body of docs/architecture.md, section 4. A Body
## with one or two simple moves and no input buffer or move list. The director
## tells it what to do (walk, wait, attack); it only knows how. Pooled: a dead
## one is reset and reused, never freed, as whatever kind of small fry is
## wanted (issue #61, a CrowdKind: health, speed, look, reach, shield, moves).
## It draws nothing: the director's CrowdRenderer of its lane draws it (issue #132).

## The push a broken shield's hit gives when it has no launch of its own.
const SHIELD_BREAK_LAUNCH: float = 18.0

@export var walk_speed: float = 4.0
## The one attack, as move data like a fighter's.
@export var attack: Move
## The plain figure's colour.
@export var body_color: Color = Color(0.55, 0.42, 0.3)

## What this body is right now. Null means the plain small fry with the values above.
var kind: CrowdKind
## The kind it arrived as: a man whose shield broke is of another kind, and still counts as this
## one in a run's log (issue #172). Nothing in the fight reads it.
var arrived_as: CrowdKind
## How much its kind's health is grown for the players in the fight, said as it is brought from
## the pool (issue #249). It is kept through a change of kind, so a broken shield keeps its top.
var health_factor: float = 1.0
## The shield left: blocks hits from the front while it is more than their damage.
var shield: int = 0
## Where a thrower's rocks go. Set by the director.
var projectiles: Projectiles

## Set by the director each think: where to walk (0 to stand), and whether to swing, and with what.
var wanted_direction: int = 0
var wants_attack: bool = false
## Set with `wanted_direction` when the walk is a thrower giving ground (issue #97): it goes at
## its back-off speed and counts against its step.
var backing_off: bool = false
## The ground given in this step back, and the ticks since it last gave any.
var backed: float = 0.0
var stood: int = 0
var use_special: bool = false
## True while the director has handed it an attack token.
var has_token: bool = false
## Ticks until this body may attack again, set by the director after a swing.
var rest: int = 0
## Which think turn this body is on: it thinks when the director's tick matches.
var think_slot: int = 0
## The side of the target this body tries to stand on: 1 for its right, -1 for its left, 0 not chosen yet.
var side: int = 0
## Going round through a side lane (issue #75): the lane it took, or -1; where it is heading, as a
## side of the target and a distance from it; and how long a player's wall has held it on its way.
var flank_lane: int = -1
var flank_side: int = 0
var flank_dist: float = 0.0
var blocked: int = 0
## Ticks before this body answers a taunt by hopping a lane (issue #72): -1 means not rolled yet.
var taunt_wait: int = -1
## Ticks the target has been in another lane, counted by the director.
var off_lane_ticks: int = 0
## The player this body fights, picked by the director among its targets (issue #59). Null until it thinks.
var target: Body

## How dark its lane draws it: 1 is unchanged. Read by the renderer.
var shade: float = 1.0


## Makes this body a `new_kind` of small fry: its top health, speed, colour and moves. The health
## it has left is not touched: a body whose shield breaks keeps it (issue #167).
func apply_kind(new_kind: CrowdKind) -> void:
	kind = new_kind
	if kind == null:
		return
	max_health = kind.health_for(health_factor)
	walk_speed = kind.walk_speed
	body_color = kind.body_color
	attack = kind.attack


## How close it walks before it swings, and how near is too near for it.
func reach() -> float:
	return kind.reach if kind != null else 170.0


func keep_away() -> float:
	return kind.keep_away if kind != null else 0.0


## Whether it may give ground now: a kind with a step gives that much, then holds it for its rest.
func may_back_off() -> bool:
	return kind == null or kind.back_off_step <= 0.0 or backed < kind.back_off_step


## Its usual attack is thrown.
func throws() -> bool:
	return attack != null and attack.projectile_frame >= 0


## In its throw, or handed the token for it and about to start: what the director's thrower
## tokens count. A thrower knocked out of his throw gives his token back on the director's next
## tick, as any body hit in its swing does (issue #200).
func throwing() -> bool:
	return throws() and (state == State.ATTACK or (has_token and wants_attack))


## Brings a pooled body back to life on a lane, as `new_kind` (null for the plain small fry),
## with `health` times its kind's health: 1 unless said, whatever it had before.
func revive(lanes: PackedFloat32Array, scales: PackedFloat32Array, start_lane: int, start_x: float, face: int, new_kind: CrowdKind = null, health: float = 1.0) -> void:
	health_factor = health
	apply_kind(new_kind)
	arrived_as = kind
	state = State.IDLE
	previous_state = State.IDLE
	state_ticks = 0
	burn_ticks = -1
	height = 0.0
	vertical_speed = 0.0
	hitstop = 0
	flash_ticks = 0
	juggle_hits = 0
	combo_hits = 0
	combo_damage = 0
	move = null
	rest = 0
	has_token = false
	wants_attack = false
	use_special = false
	wanted_direction = 0
	backing_off = false
	backed = 0.0
	stood = 0
	off_lane_ticks = 0
	side = 0
	flank_lane = -1
	flank_side = 0
	flank_dist = 0.0
	blocked = 0
	taunt_wait = -1
	target = null
	hit_by = null
	carried.clear()
	shield = kind.shield if kind != null else 0
	facing = face
	place_on(lanes, start_lane, start_x)
	set_lanes(lanes, scales)
	visible = true


## Its kind's art has the two halves of a burning death: thrown back in the fire, then ash.
func can_burn() -> bool:
	var skin: FighterSkin = FighterSkin.shared(kind.skin) if kind != null else null
	return skin != null and skin.has(&"burn_launched") and skin.has(&"burn_down")


## Dead and finished lying there: the director can take it back.
func is_done() -> bool:
	return state == State.DEAD and state_ticks >= knockdown_ticks


## Small fry are bowled over by a body launched into them (issue #95).
func can_be_carried() -> bool:
	return true


## A shield stops hits from the front while the body stands or walks.
func blocks(direction: int) -> bool:
	return shield > 0 and (state == State.IDLE or state == State.WALK) and facing == -direction


## The shield holds a hit it can take; a heavier one, or a guard breaker, goes through.
func blocks_hit(hit: HitBox, direction: int) -> bool:
	return blocks(direction) and not hit.breaks_guard and not hit.grab and not hit.unblockable and shield > hit.damage


## A blocked hit drains the shield and nudges the body back.
func take_block(hit: HitBox, direction: int) -> void:
	shield -= hit.damage
	hitstop = blocked_hitstop(hit)
	flash_ticks = 2
	x = clampf(x + direction * hit.knockback * 0.5, bounds.x, bounds.y)
	_place()


## A hit on a raised shield that it can't take breaks it: the hit lands in full and launches.
func take_hit(hit: HitBox, direction: int) -> void:
	if blocks(direction) and not hit.grab and not hit.unblockable:
		shield = 0
		just_broke = true
		if kind != null and kind.broken != null:
			# From this tick it is the kind without the shield: its moves, its speed, its art.
			apply_kind(kind.broken)
		var breaking: HitBox = hit.duplicate()
		breaking.launch = maxf(hit.launch, SHIELD_BREAK_LAUNCH)
		super(breaking, direction)
		return
	super(hit, direction)


## In the telegraph of a guard breaker: the wind-up before its first hit frame, for the player to
## read. A second move that a guard holds shows no mark: the mark means "do not block this".
func telegraphing() -> bool:
	if state != State.ATTACK or move == null or move.hit_boxes.is_empty():
		return false
	return move != attack and move.hit_boxes[0].breaks_guard and move_frame < move.hit_boxes[0].first_frame


func _tick_state() -> void:
	rest = maxi(rest - 1, 0)
	if backed > 0.0:
		# Ground held for the kind's rest gives it a whole step again.
		stood += 1
		if kind == null or stood >= kind.back_off_rest:
			backed = 0.0
			stood = 0
	match state:
		State.IDLE, State.WALK:
			if wants_attack and attack != null:
				wants_attack = false
				move = kind.special if use_special and kind != null and kind.special != null else attack
				use_special = false
				move_frame = 0
				start_swing()
				_enter(State.ATTACK)
				# A thrower's wind-up is a swing too: the cast's sound is kept for what a player sends.
				Sounds.play(&"swing")
			elif wanted_direction != 0:
				facing = wanted_direction
				# Its pace first: the last tick of a step back clears `wanted_direction`.
				var way: int = wanted_direction
				var pace: float = _back_off() if backing_off else walk_speed
				x = clampf(x + way * pace, bounds.x, bounds.y)
				if state != State.WALK:
					_enter(State.WALK)
			elif state != State.IDLE:
				_enter(State.IDLE)
		State.ATTACK:
			if projectiles != null and move.projectile_frame == move_frame:
				var offset: Vector2 = move.projectile_offset * depth_scale
				offset.x *= facing
				projectiles.spawn_from(move, position + offset, lane, team, facing, depth_scale, 0, self)
			x = clampf(x + facing * move.travel_speed(move_frame), bounds.x, bounds.y)
			move_frame += 1
			if move_frame >= move.total_frames:
				move = null
				_enter(State.IDLE)
		_:
			super()


## How far it backs off this tick: its back-off speed, and no further than what is left of its
## step. The tick that gives the last of the step is the last it walks. Against the stage's edge
## the step is spent without ground to give, so a cornered thrower turns and throws.
func _back_off() -> float:
	var pace: float = walk_speed
	if kind == null:
		return pace
	if kind.back_off_speed > 0.0:
		pace = kind.back_off_speed
	if kind.back_off_step > 0.0:
		pace = minf(pace, kind.back_off_step - backed)
		backed += pace
		stood = 0
		if backed >= kind.back_off_step:
			wanted_direction = 0
			backing_off = false
	return pace


## Darkens the figure, for back lanes. 1 is unchanged.
func set_shade(new_shade: float) -> void:
	shade = new_shade
