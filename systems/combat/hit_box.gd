class_name HitBox
extends Resource
## One hitbox of a move: where it is and on which frames it is active.

## First and last frame of the move on which the box can hit (frame 0 is the first).
@export var first_frame: int = 0
@export var last_frame: int = 0
## Relative to the fighter's feet, for a fighter facing right. Up is negative y.
@export var rect: Rect2 = Rect2()
## Where the weapon's point is when this box hits, relative to the feet, for a fighter facing
## right (issue #104): the impact is drawn there, kept on the half of the target that faces the
## attacker. Zero draws it at the middle of where the box and the target overlap, which on a
## tall box is well below a levelled spear.
@export var impact: Vector2 = Vector2.ZERO
## The sheet in assets/vfx played where this hit lands (issue #63), read by Vfx: a sword of
## flame's fire, a dart's light. None plays the blood burst on a body that fights.
@export var impact_art: StringName = &""
## A hit of fire (issue #63): a body it kills, or reaches already dying, dies its burning death
## if its art has one. A kill by it then shows no blood death.
@export var burns: bool = false
@export var damage: int = 0
@export var hitstun: int = 0  # ticks
@export var hitstop: int = 0  # ticks
## Ticks a blocking target is held in its guard by this hit. Blocked hits do no damage.
@export var blockstun: int = 0
## Speed the target is pushed away at, in pixels per tick. On the ground it fades out.
@export var knockback: float = 0.0
## Upward speed given to the target, in pixels per tick. Above 0 the hit launches.
@export var launch: float = 0.0
## Screen shake in pixels. Leave at 0 for all but heavy hits.
@export var shake: float = 0.0
## Mana the hit pays its attacker when it lands (issue #60). A blocked hit pays nothing.
@export var mana: int = 0
## A guard breaker (issue #61): no guard or shield stops it, and a raised guard breaks.
@export var breaks_guard: bool = false
## A grab (issue #67): no guard stops it (and none breaks); the target is held for `hitstun`
## ticks where it stands, then thrown with `launch` and `knockback`.
@export var grab: bool = false
## A shove (issue #94): no guard or shield stops it, and none breaks. The target takes the
## hit as it stands and keeps its guard bar or its shield.
@export var unblockable: bool = false
## A hit that runs over the ground (issue #227, Jeanne's blast): it passes under a target that
## is in the air, launched or jumping, and hits it only once it is back on its feet.
@export var grounded_only: bool = false
## A hit that heals (issue #238, the caster's heal): it lands on its sender's own team, the
## sender included, on anyone who is not dead, and gives its `damage` back as health, up to
## the maximum. It is no hit otherwise: no stun, freeze, push, launch, combo count or shake,
## and it does nothing to the other team.
@export var heals: bool = false
## The push goes away from the attacker, whichever way the attacker faces (issue #142): a
## swing that reaches behind sends a body there backward. Without it, the way the attacker faces.
@export var away: bool = false
## The most targets the box lands on in one swing, the nearest to the attacker along the lane
## first (issue #239, the fast one's strikes); a blocked hit is one of them. 0 is everyone it
## reaches.
@export var max_targets: int = 0
## A move hits each target once per group: boxes in different groups are separate hits
## (a spinning kick that hits twice has two boxes in groups 0 and 1).
@export var group: int = 0


func active_on(frame: int) -> bool:
	return frame >= first_frame and frame <= last_frame
