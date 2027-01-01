class_name Move
extends Resource
## A move as data (docs/architecture.md, section 3). Durations are in ticks.
## This is the first slice: hurtbox changes come later.

## The id a cancel window lists to allow a jump.
const JUMP: StringName = &"jump"

## How the Special button starts a move (issue #96), beside the move's own button.
## NONE: it doesn't. MOTION: after the move's motion, Special in place of its button
## (a heavy spell). NEUTRAL, SIDE, DOWN: Special alone, with the stick there as the
## button goes down, and no motion (a light spell). ANY: Special alone, wherever the stick
## is, for a character with one move on the button (issue #239: the fast one's pierce, which
## a player on the move would otherwise never get).
enum Special { NONE, MOTION, NEUTRAL, SIDE, DOWN, ANY }

## The name other moves use for this one in their cancel windows.
@export var id: StringName = &""
## The skin animation to show while the move plays.
@export var animation: StringName = &""
@export var total_frames: int = 1

@export_group("Input")
## The Buttons bit that starts the move.
@export var button: int = Buttons.LIGHT
## Stick motion needed before the button, in numpad notation relative to the
## way the fighter faces. Empty means the button alone.
@export var motion: PackedInt32Array = PackedInt32Array()
## Ticks the whole motion may take. Shorter is stricter: a heavy special can ask for a cleaner input.
@export var motion_window: int = 24
## Whether the Special button starts the move too, and how (issue #96).
@export var special: Special = Special.NONE
## An air move starts during a jump and ends on landing. Other moves start on the ground.
@export var air: bool = false
## A follow-up never starts on its own, only as a cancel from another move.
@export var follow_up: bool = false
## The move ends its string (issue #142): a landed hit of it frees the fighter into
## movement (a jump, a hop, a dash), not into another move and not into walking off.
## Moves go through its cancel windows, as after a whiff.
@export var ends_string: bool = false
## A running attack: only starts during a dash (issue #80, spike).
@export var from_dash: bool = false
## Telegraphed (issue #67): the wind-up before the first hit frame shows a tell, for the player to read.
@export var telegraphed: bool = false

@export_group("Hits")
@export var hit_boxes: Array[HitBox] = []

@export_group("Cost")
## Mana the move costs (issue #60): the bar must hold it to start, and it is taken as the move's
## first projectile leaves, or at the start for a move that sends nothing. A fighter that can't
## pay does `fallback` instead.
@export var mana_cost: int = 0
## The id of the move to do instead when the fighter can't pay: a heavy spell's light version. Empty for none.
@export var fallback: StringName = &""

@export_group("Buff")
## A buff the move gives its user as it starts (issue #239, the fast one's super): for
## `buff_ticks` ticks the user's hits do `buff_damage` times their damage, and it walks, runs
## and dashes `buff_speed` times as fast. 0 ticks is no buff.
@export var buff_ticks: int = 0
@export var buff_damage: float = 1.0
@export var buff_speed: float = 1.0

@export_group("Movement")
## Frames during which nothing can hit the user (a rising uppercut's start-up). Last below first means none.
@export var invincible_from: int = 1
@export var invincible_to: int = 0
## On `rise_frame` the user leaves the ground at this upward speed (a rising uppercut), drifting
## `rise_forward` pixels a tick. The move keeps playing in the air and after landing; if it ends
## before the landing, the fall carries on as a jump.
@export var rise: float = 0.0
@export var rise_frame: int = 0
@export var rise_forward: float = 0.0
## Pixels a tick, at full speed, the user moves forward during the move (a running attack,
## an enemy's chop). The player's standing lights have none (Ben, 2026-12-31). Eased (issue #80, Ben's quirk): it rises over the hit frames
## and settles to nothing over `travel_settle` frames after them, so the fighter never
## starts or stops in one tick. A running attack sets `travel_ease_in` false to keep the
## run's pace into the hit.
@export var travel: float = 0.0
@export var travel_settle: int = 0
@export var travel_ease_in: bool = true

@export_group("Cancels")
## When this move can be cut short, and by which moves.
@export var cancels: Array[CancelWindow] = []

@export_group("Projectile")
## Frame on which a projectile leaves, or -1 for none.
@export var projectile_frame: int = -1
## Where it starts, relative to the feet, for a fighter facing right.
@export var projectile_offset: Vector2 = Vector2.ZERO
@export var projectile_speed: float = 0.0  # pixels per tick
## What the projectile does to a target. Its damage, hitstun, hitstop, knockback,
## launch and shake are used. The projectile has its own shape, so the rectangle
## and the frames are not.
@export var projectile_hit: HitBox
## How large the projectile is, against the plain fireball. 2 is twice as wide and tall.
@export var projectile_size: float = 1.0
## A piercing projectile goes through everything it hits, hitting each body once.
@export var projectile_pierce: bool = false
## A fireball flies along the lane; a burst grows around the point it leaves from and
## hits the lanes its move says (`projectile_lane_reach`); a missile homes on the nearest
## enemy, across lanes.
@export var projectile_kind: Projectiles.Kind = Projectiles.Kind.FIREBALL
## Ticks it lasts, or 0 for until it leaves the screen.
@export var projectile_lifetime: int = 0
## Hits in every lane, wherever it leaves from (the super's sweep, a homing missile).
@export var projectile_all_lanes: bool = false
## How many lanes to each side of its own it also hits (issue #227): 1 is the lane it leaves
## from and the lanes beside it, so all three only from the middle one. An area spell's rule.
@export var projectile_lane_reach: int = 0
## How hard a missile turns toward its target each tick (pixels a tick of speed change). 0 flies straight.
@export var projectile_homing: float = 0.0
## How many leave, one every `projectile_interval` ticks from `projectile_frame`, fanned out
## vertically by `projectile_spread` pixels a tick each.
@export var projectile_count: int = 1
@export var projectile_spread: float = 0.0
@export var projectile_interval: int = 0
## How much further along the lane each one leaves than the one before, the way the user
## faces (issue #238, the caster's storm): the second `projectile_step` pixels past
## `projectile_offset`, the third twice that. Pixels for a full-size fighter, as the offset is.
@export var projectile_step: float = 0.0
## Ticks a missile flies straight before it starts to home, so a fan opens before it closes in.
@export var projectile_homing_delay: int = 0
## Ticks a burst takes to reach its full size: 1 is full from its first tick (a shove, issue #94).
## 0 means over the first 60 percent of its life, as the blasts grew before.
@export var projectile_grow: int = 0
## The sheet in assets/vfx it is drawn from (issue #63), read by Vfx. None, or one that is not
## there, draws the plain shape of its kind.
@export var projectile_art: StringName = &""
## How large that sheet is drawn, against its own pixels, before the lane's depth. Its own
## number, apart from `projectile_size`, which is how far the projectile reaches.
@export var projectile_art_scale: float = 1.0
## Over 0, a burst's sheet is laid on the ground (issue #227): as wide as it is upright, and
## only as deep as the lanes the burst reaches, so it is not drawn over a lane it does not
## hit. The number is the share of the sheet's cell height that lies on the ground at its
## widest (0.74 for the round sun): that much of it is made as deep as the lanes, around the
## sheet's anchor. 0 draws the sheet upright.
@export var projectile_art_flat: float = 0.0
## The frame of a burst's sheet on which it is at its full size (issue #227). Over 0, the
## sheet is on that frame by the tick the burst's hit reaches its full size, so the fire is
## where it hits, and no sooner than a few ticks in, so it is seen to spread; its other frames
## take the rest of the burst's life. 0 spreads the whole sheet evenly over that life.
@export var projectile_art_full_frame: int = 0


## Where the stick is for the Special button, from a numpad direction relative to the
## fighter: DOWN for the three downward ones (down wins over a side, so the blast comes
## out of a walk), SIDE for forward and back, NEUTRAL otherwise. Up counts for nothing:
## it is the jump.
static func special_pick(direction: int) -> Special:
	if direction <= 3:
		return Special.DOWN
	return Special.NEUTRAL if direction % 3 == 2 else Special.SIDE


## How far the user moves on `frame` of this move: the travel eased over the hit frames and
## the settle after them. 0 outside that window or for a move that does not travel.
func travel_speed(frame: int) -> float:
	if travel <= 0.0 or hit_boxes.is_empty():
		return 0.0
	var from: int = hit_boxes[0].first_frame
	var to: int = hit_boxes[0].last_frame
	for box in hit_boxes:
		from = mini(from, box.first_frame)
		to = maxi(to, box.last_frame)
	if frame < from or frame > to + travel_settle:
		return 0.0
	if frame <= to:
		if not travel_ease_in:
			return travel
		return travel * sin(0.5 * PI * float(frame - from + 1) / float(to - from + 1))
	return travel * cos(0.5 * PI * float(frame - to) / float(travel_settle + 1))


## Whether `other` can start now, cutting this move short on `frame`. `has_hit` is whether
## this move has touched anyone, landed or blocked.
func can_cancel_into(other: Move, frame: int, has_hit: bool) -> bool:
	return can_cancel_into_id(other.id, frame, has_hit)


func can_cancel_into_id(other_id: StringName, frame: int, has_hit: bool) -> bool:
	for window in cancels:
		if window.allows(other_id, frame, has_hit):
			return true
	return false
