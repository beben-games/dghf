class_name Fighter
extends Body
## A full fighter: a Body with a state machine, a move list, cancels, a jump,
## a guard and a dodge. Driven one tick at a time by whoever owns the clock. It
## reads a PlayerInput and never a device, so an AI or a replay can drive it too.
##
## Position is x, a lane, and a height above the ground (docs/architecture.md,
## section 2, still proposed). Being hit is the Body's business.

# Tuning, in pixels and ticks. Starting points to tune by playing.
@export var walk_speed: float = 7.0
@export var jump_speed: float = 30.0
## How much a direction held in a jump changes its speed along the lane each tick, in pixels
## per tick (issue #196). It steers up to a walk's speed; a jump out of a run keeps the run's.
@export var air_steer: float = 0.35
## Ticks the other way must be held before the fighter turns around. A quick tap, as in
## a motion input, does not turn it, so a motion read relative to the facing holds up.
@export var turn_ticks: int = 4
## Where the fighter can be hit while crouching, relative to the feet.
@export var crouch_hurt_box: Rect2 = Rect2(-55.0, -160.0, 110.0, 160.0)

@export_group("Dodge")
## How long a dodge lasts, in ticks. The last ticks after the invincible ones are the recovery.
@export var dodge_ticks: int = 16
## The ticks of the dodge during which nothing can hit the fighter (the first tick is 1).
@export var dodge_invincible_from: int = 2
@export var dodge_invincible_to: int = 11
## Pixels per tick while the invincible part lasts; the recovery slides to a stop.
@export var dodge_speed: float = 18.0
## Pixels per tick of the run that follows while the dodge button is held (issue #80, spike).
@export var run_speed: float = 12.0
## What the dash does to each enemy it goes through, once a dash (issue #239, the fast one):
## with one, the dash passes (see `passing`). None, and the crowd holds a dash as it holds a walk.
@export var dash_hit: HitBox

## How long the mana bar shows that a spell fell back, in ticks.
const MANA_SHORT_TICKS: int = 24
## How long a fighter stays marked after a hit cut a spell short before it left (see `spell_cut_ticks`).
const SPELL_CUT_TICKS: int = 50

@export_group("Mana")
## The mana bar (issue #60): hits pay, spells cost. 0 means no bar: every move is free, as for a dummy or a test.
@export var max_mana: int = 0
## One point of mana every this many ticks, by itself, while the fighter is not dead; 0 for
## none (issue #238, the caster's bar).
@export var mana_regen_every: int = 0

@export_group("Guard")
## The guard bar (issue #72): a blocked hit drains it by its damage, hits landed refill it, and
## at zero the guard breaks. 0 means no bar: the guard never breaks, as for a dummy or a test.
@export var max_guard: int = 0
## Guard a hit landed pays back.
@export var guard_per_hit: int = 15
## Ticks without taking or blocking a hit before the bar trickles back, by `guard_regen` every
## `guard_regen_every` ticks.
@export var guard_regen_delay: int = 60
@export var guard_regen: int = 1
@export var guard_regen_every: int = 4
## Below this the guard can't be raised: a broken guard has to come back first.
@export var guard_floor: int = 25
## The upward speed the breaking hit gives the fighter when it has no launch of its own.
@export var break_launch: float = 22.0
## A tank's guard taunts (issue #72, Ben): while held, the crowd nearby fights this fighter and comes to its lane.
@export var taunts: bool = false
## Share of a blocked hit's knockback that pushes the blocker back.
@export var block_pushback: float = 0.6
## Share of a blocked hit's hitstop that both fighters freeze for (at least 2 ticks).
@export var block_hitstop: float = 0.5

var input: PlayerInput
var projectiles: Projectiles
## Tried in order, so put moves with a motion before plain button moves.
var moves: Array[Move] = []

var mana: int = 0
## Ticks since the bar last refilled a point by itself (issue #238). Each fighter's own, and
## only counted by one whose `mana_regen_every` is over 0.
var mana_regen_ticks: int = 0
var guard: int = 0
## Ticks left showing that a spell fell back to its light version for want of mana (issue #60).
var mana_short_ticks: int = 0
## Ticks left of the mark a hit leaves when it ends a spell before anything left her hand, for
## the stage to say so over her head. Ben, twice on 2026-12-31: "the sword doesn't render": two
## of his three heavy fireballs were hit out of their wind-up, and nothing said so. Not part of
## the fight: nothing reads it but the stage's display.
var spell_cut_ticks: int = 0
## A buff a move gave (issue #239, `Move.buff_ticks`): the ticks it has left, and while it has
## any, what this fighter's hits and its walk, run and dash are multiplied by.
var buff_left: int = 0
var buff_damage: float = 1.0
var buff_speed: float = 1.0
## The enemies the dash being played has gone through, so each is hit once a dash. Kept by Combat.
var pass_targets: Array[Body] = []

var _blockstun: int = 0  # ticks left held in the guard by a blocked hit
var _quiet_ticks: int = 0  # ticks since the fighter last took or blocked a hit
var _turning: int = 0  # ticks the other way has been held
## The way the current dodge goes: 1 right, -1 left; and whether it was the neutral step back.
var dodge_direction: int = 1
var _dodge_back: bool = false
## Ticks since the swing being played landed, frozen ones included; 0 until it has.
var _landed_ticks: int = 0


func setup(player_input: PlayerInput, lanes: PackedFloat32Array, start_lane: int, start_x: float) -> void:
	input = player_input
	place_on(lanes, start_lane, start_x)
	mana = max_mana
	mana_regen_ticks = 0
	guard = max_guard
	buff_left = 0


## A clean hit pays mana and guard back.
func on_hit_landed(hit: HitBox) -> void:
	gain_mana(hit.mana)
	gain_guard(guard_per_hit)


func gain_mana(amount: int) -> void:
	mana = clampi(mana + amount, 0, max_mana)


func gain_guard(amount: int) -> void:
	guard = clampi(guard + amount, 0, max_guard)


## Whether the guard can be raised: with a bar, only from the floor up.
func can_guard() -> bool:
	return max_guard == 0 or guard >= guard_floor


## Reads the input first: a frozen fighter still records it. The guard bar
## trickles back after a quiet moment, frozen or not.
func tick() -> void:
	input.tick()
	_landed_ticks = _landed_ticks + 1 if swing_landed else 0
	_quiet_ticks += 1
	mana_short_ticks = maxi(mana_short_ticks - 1, 0)
	spell_cut_ticks = maxi(spell_cut_ticks - 1, 0)
	buff_left = maxi(buff_left - 1, 0)
	if max_guard > 0 and _quiet_ticks > guard_regen_delay and _quiet_ticks % guard_regen_every == 0:
		gain_guard(guard_regen)
	# Mana that refills by itself (issue #238), frozen or not, as the guard bar does.
	if mana_regen_every > 0 and state != State.DEAD:
		mana_regen_ticks += 1
		if mana_regen_ticks >= mana_regen_every:
			mana_regen_ticks = 0
			gain_mana(1)
	super()


func _tick_frozen() -> void:
	input.hold_presses()


func _tick_state() -> void:
	match state:
		State.IDLE, State.WALK:
			_tick_standing()
		State.CROUCH:
			_tick_crouch()
		State.JUMP:
			_tick_jump()
		State.ATTACK:
			_tick_attack()
		State.AIR_ATTACK:
			_tick_air_attack()
		State.BLOCK:
			_tick_block()
		State.DODGE:
			_tick_dodge()
		_:
			super()


## Playing a move, on the ground or in the air.
func is_attacking() -> bool:
	return (state == State.ATTACK or state == State.AIR_ATTACK) and move != null


## Off the ground under its own power: jumping, with or without an air move.
func is_jumping() -> bool:
	return state == State.JUMP or state == State.AIR_ATTACK


## Where the fighter can be hit this tick, in screen space: shorter while crouching.
func hurt_rect() -> Rect2:
	return _faced(crouch_hurt_box if state == State.CROUCH else hurt_box)


## In the invincible ticks of a dodge, or of a move that has some (a rising uppercut's start-up).
func is_invincible() -> bool:
	if is_attacking() and move_frame >= move.invincible_from and move_frame <= move.invincible_to:
		return true
	return state == State.DODGE and state_ticks >= dodge_invincible_from and state_ticks <= dodge_invincible_to


## In a dash that passes (issue #239): one with a hit of its own, during its invincible ticks.
## The fighter is then no wall to the crowd, and each enemy it goes through takes `dash_hit`.
func passing() -> bool:
	return dash_hit != null and state == State.DODGE and state_ticks >= dodge_invincible_from and state_ticks <= dodge_invincible_to


## `hit` as this fighter deals it now: itself, or under a buff a copy that does `buff_damage`
## times its damage, rounded (issue #239).
func buffed(hit: HitBox) -> HitBox:
	if buff_left <= 0 or buff_damage == 1.0 or hit == null:
		return hit
	var stronger: HitBox = hit.duplicate()
	stronger.damage = roundi(hit.damage * buff_damage)
	return stronger


## A walk's, a run's or a dash's `speed` as it is now: `buff_speed` times it under a buff.
func _paced(speed: float) -> float:
	return speed * buff_speed if buff_left > 0 else speed


## Whether a hit pushing in `direction` is stopped by the guard: the fighter is
## blocking and faces the hit. Hits from behind are never blocked.
func blocks(direction: int) -> bool:
	return state == State.BLOCK and facing == -direction


func taunting() -> bool:
	return taunts and state == State.BLOCK


## A guarded hit is stopped while the bar can take its damage; the one that would empty it breaks through.
func blocks_hit(hit: HitBox, direction: int) -> bool:
	return blocks(direction) and not hit.breaks_guard and not hit.grab and not hit.unblockable and (max_guard == 0 or guard > hit.damage)


## Called by Combat for a hit the guard stopped: no damage, blockstun and a push instead; the bar pays.
func take_block(hit: HitBox, direction: int) -> void:
	_quiet_ticks = 0
	if max_guard > 0:
		guard -= hit.damage
	hitstop = blocked_hitstop(hit)
	_blockstun = maxi(_blockstun, hit.blockstun)
	_knock_speed = direction * hit.knockback * block_pushback
	state_ticks = 0


## A hit on a raised guard that the bar can't take is the break (issue #72): the
## bar empties and the hit lands in full, as a launcher.
func take_hit(hit: HitBox, direction: int) -> void:
	_quiet_ticks = 0
	if state == State.BLOCK and max_guard > 0 and facing == -direction and not hit.grab and not hit.unblockable:
		guard = 0
		just_broke = true
		var breaking: HitBox = hit.duplicate()
		breaking.launch = maxf(hit.launch, break_launch)
		super(breaking, direction)
		return
	# A spell that has not sent everything yet: `move_frame` passes a projectile's frame on the
	# tick it leaves, and a spell of several (the heavy missiles) sends them `projectile_interval` apart.
	var sending: bool = is_attacking() and move != null and move.projectile_frame >= 0 \
			and move_frame <= move.projectile_frame + (maxi(move.projectile_count, 1) - 1) * move.projectile_interval
	super(hit, direction)
	if sending:
		spell_cut_ticks = SPELL_CUT_TICKS


## The freeze a blocked hit gives both fighters: shorter than a clean hit's.
func blocked_hitstop(hit: HitBox) -> int:
	return maxi(2, int(hit.hitstop * block_hitstop))


## Gets a downed fighter up (issue #240): from DEAD only, with `amount` of health, at least 1
## and never over its most, through the get-up every knockdown ends in, so nothing can hit it
## until it stands. Whoever raises it says how much: the stage, or a heal.
func raise_up(amount: int) -> void:
	if state != State.DEAD:
		return
	health = clampi(amount, 1, maxi(max_health, 1))
	move = null
	hitstop = 0
	height = 0.0
	vertical_speed = 0.0
	_knock_speed = 0.0
	_blockstun = 0
	_enter(State.GETUP)


func _tick_standing() -> void:
	var direction: int = int(input.held(Buttons.RIGHT)) - int(input.held(Buttons.LEFT))
	if direction != 0 and direction != facing:
		_turning += 1
		if _turning >= turn_ticks:
			facing = direction
	else:
		_turning = 0
	if _try_dodge():
		return
	if input.held(Buttons.GUARD) and can_guard():
		_blockstun = 0
		_knock_speed = 0.0
		_enter(State.BLOCK)
		return
	if _try_moves(false):
		return
	if input.pressed(Buttons.LANE_UP) and lane > 0:
		input.consume(Buttons.LANE_UP)
		start_lane_change(lane - 1)
	elif input.pressed(Buttons.LANE_DOWN) and lane < lane_y.size() - 1:
		input.consume(Buttons.LANE_DOWN)
		start_lane_change(lane + 1)
	elif _wants_jump():
		_start_jump(direction)
	elif input.held(Buttons.DOWN):
		_enter(State.CROUCH)
	elif direction != 0:
		x = clampf(x + direction * _paced(walk_speed), bounds.x, bounds.y)
		if state != State.WALK:
			_enter(State.WALK)
	elif state != State.IDLE:
		_enter(State.IDLE)


func _tick_crouch() -> void:
	# A motion such as down, down-forward, forward passes through a crouch,
	# so moves must be able to start from here.
	if _try_dodge() or _try_moves(false):
		return
	if not input.held(Buttons.DOWN):
		_enter(State.IDLE)


func _tick_jump() -> void:
	_try_moves(true)
	_steer()
	if _fall():
		move = null
		_enter(State.IDLE)


## An air move follows the jump's arc. Landing ends it, and if it ends first
## the jump carries on.
func _tick_air_attack() -> void:
	var cancelled: bool = _try_moves(true)
	_steer()
	if _fall():
		move = null
		_enter(State.IDLE)
		return
	if cancelled:
		return
	move_frame += 1
	if move_frame >= move.total_frames:
		move = null
		_enter(State.JUMP)


## A direction held in a jump steers it (issue #196): towards a walk's speed that way, a little
## each tick. A jump already faster that way, out of a run, keeps its speed. Nothing held
## leaves the jump as it is. She does not turn round in the air.
func _steer() -> void:
	var direction: int = int(input.held(Buttons.RIGHT)) - int(input.held(Buttons.LEFT))
	if direction == 0 or _air_speed * direction >= _paced(walk_speed):
		return
	_air_speed = move_toward(_air_speed, direction * _paced(walk_speed), air_steer)


## One tick of the jump's arc. True on the tick it lands.
func _fall() -> bool:
	height += vertical_speed
	vertical_speed -= gravity
	x = clampf(x + _air_speed, bounds.x, bounds.y)
	if height > 0.0:
		return false
	height = 0.0
	vertical_speed = 0.0
	return true


func _tick_attack() -> void:
	# A landed hit frees you (issue #80, spike): once the swing has landed, anything can
	# follow. A whiff keeps to the move's own cancel windows, and so does a blocked swing
	# (issue #105): it has touched, which opens the windows that ask for a hit, not landed.
	# A move that ends its string (issue #142) keeps that freedom to movement: its landed
	# hit opens the jump, the dash and the hop, while moves stay with its windows and
	# walking off waits for its end, or a light pressed while walking would follow at once.
	var free: bool = swing_landed
	var free_to_attack: bool = free and not move.ends_string
	if _try_moves(false, free_to_attack):
		return
	if _wants_jump() and (free or move.can_cancel_into_id(Move.JUMP, move_frame, _swing_touched())):
		move = null
		_start_jump(int(input.held(Buttons.RIGHT)) - int(input.held(Buttons.LEFT)))
		return
	if free:
		if _try_dodge():
			move = null
			return
		if input.pressed(Buttons.LANE_UP) and lane > 0:
			input.consume(Buttons.LANE_UP)
			move = null
			start_lane_change(lane - 1)
			return
		if input.pressed(Buttons.LANE_DOWN) and lane < lane_y.size() - 1:
			input.consume(Buttons.LANE_DOWN)
			move = null
			start_lane_change(lane + 1)
			return
		var walk: int = int(input.held(Buttons.RIGHT)) - int(input.held(Buttons.LEFT))
		if free_to_attack and walk != 0 and (not _string_goes_on() or _pressed_since_landing(Buttons.RIGHT if walk > 0 else Buttons.LEFT)):
			move = null
			_enter(State.WALK)
			return
	if move.projectile_frame >= 0 and move_frame == move.projectile_frame:
		_pay_on_release()
	if projectiles != null and move.projectile_frame >= 0:
		# Several projectiles leave one after the other, projectile_interval ticks apart.
		for i in maxi(move.projectile_count, 1):
			if move_frame == move.projectile_frame + i * move.projectile_interval:
				var offset: Vector2 = move.projectile_offset * depth_scale
				offset.x *= facing
				projectiles.spawn_from(move, position + offset, lane, team, facing, depth_scale, i, self)
	if move.rise > 0.0 and move_frame == move.rise_frame:
		vertical_speed = move.rise
		_air_speed = facing * move.rise_forward
	if height > 0.0 or vertical_speed > 0.0:
		_fall()  # a rising move follows its arc; landing just carries on with the move's recovery
	else:
		x = clampf(x + facing * move.travel_speed(move_frame), bounds.x, bounds.y)
	move_frame += 1
	if move_frame >= move.total_frames:
		move = null
		# A rising move that is still in the air when it ends falls as a jump.
		_enter(State.JUMP if height > 0.0 else State.IDLE)


## Whether any hitbox of the current move is out on this frame.
func _boxes_active() -> bool:
	for box in move.hit_boxes:
		if box.active_on(move_frame):
			return true
	return false


## Holding the guard. A blocked hit holds the fighter in it for its blockstun
## and slides it back; letting go after that stands the fighter up.
func _tick_block() -> void:
	x = clampf(x + _knock_speed, bounds.x, bounds.y)
	_knock_speed *= knockback_friction
	if _blockstun > 0:
		_blockstun -= 1
	elif _try_dodge():
		return
	elif not input.held(Buttons.GUARD):
		_enter(State.IDLE)


## A dash along the lane: the held direction, or a step back when neutral.
## Invincible in the middle, vulnerable while it slides to a stop.
func _try_dodge() -> bool:
	if not input.pressed(Buttons.DODGE):
		return false
	input.consume(Buttons.DODGE)
	var direction: int = int(input.held(Buttons.RIGHT)) - int(input.held(Buttons.LEFT))
	dodge_direction = direction if direction != 0 else -facing
	_dodge_back = direction == 0
	pass_targets.clear()
	_knock_speed = 0.0
	_enter(State.DODGE)
	Sounds.play(&"dash")
	return true


## The dash: invincible at the start, then a run for as long as the button is
## held (issue #80, spike), with a running attack on light or heavy; letting go
## slides to a stop. The neutral step back never runs.
func _tick_dodge() -> void:
	if _try_moves(false, false, true):
		return
	if state_ticks <= dodge_invincible_to:
		x = clampf(x + dodge_direction * _paced(dodge_speed), bounds.x, bounds.y)
	elif input.held(Buttons.DODGE) and not _dodge_back:
		facing = dodge_direction
		if _wants_jump():
			# A jump out of the run keeps the run's speed (issue #196).
			_start_jump(dodge_direction)
			_air_speed = dodge_direction * _paced(run_speed)
			return
		x = clampf(x + dodge_direction * _paced(run_speed), bounds.x, bounds.y)
		return
	else:
		# The recovery: a quick slide to a stop.
		var left: float = clampf(float(dodge_ticks - state_ticks) / maxf(dodge_ticks - dodge_invincible_to, 1.0), 0.0, 1.0)
		x = clampf(x + dodge_direction * _paced(dodge_speed) * 0.5 * left, bounds.x, bounds.y)
	if state_ticks >= dodge_ticks:
		_enter(State.IDLE)


## Starts `candidate` by name rather than by a press (a boss's brain, a test),
## under the same rules: the cancel windows unless a landed hit (not a blocked
## one) frees the fighter, the mana bar, the fall-backs. False when it can't start now.
func start_move(candidate: Move) -> bool:
	if candidate == null or candidate.air or is_jumping():
		return false
	if state != State.IDLE and state != State.WALK and state != State.ATTACK and state != State.CROUCH:
		return false
	var free: bool = state == State.ATTACK and swing_landed and not (move != null and move.ends_string)
	if not _can_start(candidate, free):
		return false
	var chosen: Move = _affordable(candidate, free)
	if chosen == null:
		return false
	_pay_at_start(chosen)
	_start_buff(chosen)
	move = chosen
	move_frame = 0
	start_swing()
	_enter(State.ATTACK)
	_sound_of_starting(chosen)
	return true


## In the wind-up of a telegraphed move (issue #67), before its first hit frame: the tell.
func telegraphing() -> bool:
	if not is_attacking() or not move.telegraphed or move.hit_boxes.is_empty():
		return move != null and move.telegraphed and is_attacking() and move.projectile_frame >= 0 and move_frame < move.projectile_frame
	return move_frame < move.hit_boxes[0].first_frame


## A move that sends something out is paid for when that leaves (Ben, 2026-12-31: "Pay on
## release"), so a spell cut short in its wind-up costs nothing. The bar must still hold its
## price to start it. Any other priced move is paid for as it starts.
func _pay_at_start(chosen: Move) -> void:
	if chosen.projectile_frame < 0:
		mana -= chosen.mana_cost


## A move that gives a buff (issue #239) gives it as it starts, with its price: a hit that
## cuts the move short does not take it back. One started again while it runs starts it over.
func _start_buff(chosen: Move) -> void:
	if chosen.buff_ticks <= 0:
		return
	buff_left = chosen.buff_ticks
	buff_damage = chosen.buff_damage
	buff_speed = chosen.buff_speed


## The other half: called on the tick the move's first projectile leaves. The cast's sound is
## heard here too, not at the start, so a cast cut short is not heard as one that left.
func _pay_on_release() -> void:
	mana = maxi(mana - move.mana_cost, 0)
	if not move.telegraphed:
		Sounds.play(&"fireball")


## A move starts with the spear's swing. Two that send something do not: a telegraphed one (the
## boss's shot) sounds its cast at once, as its warning, and one that sends on its first tick
## sounds its cast then.
func _sound_of_starting(chosen: Move) -> void:
	if chosen.projectile_frame < 0:
		Sounds.play(&"swing")
	elif chosen.telegraphed:
		Sounds.play(&"fireball")
	elif chosen.projectile_frame > 0:
		Sounds.play(&"swing")


## `candidate`, or the move it falls back to when the bar can't pay for it (a
## heavy spell's light version, and the super's heavy fireball, then its light),
## or null when nothing affordable can start now.
func _affordable(candidate: Move, free: bool = false) -> Move:
	var chosen: Move = candidate
	while max_mana > 0 and chosen.mana_cost > mana:
		chosen = _move_by_id(chosen.fallback)
		if chosen == null or chosen.air != candidate.air or not _can_start(chosen, free):
			return null
	return chosen


func move_by_id(id: StringName) -> Move:
	return _move_by_id(id)


func _move_by_id(id: StringName) -> Move:
	if id.is_empty():
		return null
	for candidate in moves:
		if candidate.id == id:
			return candidate
	return null


## Starts the first move whose input is there, among air moves or ground moves,
## or running attacks during a dash. During a move, only the moves its cancel
## windows allow right now can start, unless `free` (a landed hit, issue #80; a
## blocked one does not free, issue #105).
func _try_moves(in_air: bool, free: bool = false, dashing: bool = false) -> bool:
	for candidate in moves:
		if candidate.air != in_air or candidate.from_dash != dashing or not _can_start(candidate, free):
			continue
		var asked_by: int = _asked_by(candidate)
		if asked_by != 0:
			var chosen: Move = _affordable(candidate, free)
			if chosen == null:
				continue  # can't pay and nothing to fall back on: a move further down the list may answer the same press
			if not candidate.motion.is_empty():
				input.use_motion(input.press_age(asked_by))
			input.consume(asked_by)
			_pay_at_start(chosen)
			_start_buff(chosen)
			if chosen != candidate:
				mana_short_ticks = MANA_SHORT_TICKS
			move = chosen
			move_frame = 0
			start_swing()
			_enter(State.AIR_ATTACK if in_air else State.ATTACK)
			_sound_of_starting(chosen)
			return true
	return false


## The button whose waiting press asks for `candidate`, or 0 for none: the move's own
## button after its motion, or the Special button (issue #96), after the same motion for
## a heavy spell, or alone with the stick where a light spell wants it. The stick is read
## as of the tick the button went down, however long the press waited (issue #106).
func _asked_by(candidate: Move) -> int:
	if input.pressed(candidate.button) and CommandReader.matches(input, candidate.motion, facing, candidate.motion_window, input.press_age(candidate.button)):
		return candidate.button
	if candidate.special == Move.Special.NONE or not input.pressed(Buttons.SPECIAL):
		return 0
	var age: int = input.press_age(Buttons.SPECIAL)
	if candidate.special == Move.Special.MOTION:
		# A motion begun inside its window, so a held direction never turns Special into a heavy spell.
		if CommandReader.matches(input, candidate.motion, facing, candidate.motion_window, age, true):
			return Buttons.SPECIAL
	elif candidate.special == Move.Special.ANY or Move.special_pick(input.direction(facing, age)) == candidate.special:
		return Buttons.SPECIAL
	return 0


func _wants_jump() -> bool:
	return input.held(Buttons.UP) or input.pressed(Buttons.JUMP)


## Leaves the ground. `direction` is the way the jump drifts: -1, 0 or 1.
func _start_jump(direction: int) -> void:
	input.consume(Buttons.JUMP)
	vertical_speed = jump_speed
	_air_speed = direction * _paced(walk_speed)
	_enter(State.JUMP)


## Whether the move being played could still be followed by the next move of its string:
## a follow-up in her list that one of its cancel windows lets start on this frame.
func _string_goes_on() -> bool:
	for candidate in moves:
		if candidate.follow_up and move.can_cancel_into(candidate, move_frame, _swing_touched()):
			return true
	return false


## Whether the direction on `bit` went down after the swing landed. While a string can go
## on, only such a press walks her off the landed hit (issue #142): a stick held toward
## the enemy since before the hit means the fight goes on, and must not end the string
## on the first free tick, before the next press of light has a chance.
func _pressed_since_landing(bit: int) -> bool:
	return input.press_age(bit) < _landed_ticks


## Whether `candidate` can start now. `free` is the freedom of a landed hit (issue #80):
## any move, outside the windows. A follow-up never has it (issue #142): it only starts
## through a cancel window of the move being played, so it follows the move before it in
## its string and never itself.
func _can_start(candidate: Move, free: bool = false) -> bool:
	if move == null:
		return not candidate.follow_up
	if free and not candidate.follow_up:
		return true
	return move.can_cancel_into(candidate, move_frame, _swing_touched())


## Whether the current move has touched anyone, landed or blocked: what a cancel
## window that asks for a hit goes by.
func _swing_touched() -> bool:
	return not swing_targets.is_empty()
