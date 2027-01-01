class_name CrowdKind
extends Resource
## A kind of small fry, as data (issue #61): what a crowd body is when it is
## revived as this kind. The body stays the same pooled CrowdBody; the kind
## gives it its health, speed, look, reach, shield and moves. Files live in
## data/enemies/.

enum Look { PLAIN, FAST, SHIELD, THROWER }

@export var id: StringName = &"small_fry"
@export var max_health: int = 30
@export var walk_speed: float = 4.0
## The plain figure's colour, and its drawn size against the plain small fry.
@export var body_color: Color = Color(0.55, 0.42, 0.3)
@export var scale: float = 1.0
@export var look: Look = Look.PLAIN
## The folder of this kind's art: a sheet and its skin.json, in the player's format (issue #132).
## Every body of the kind draws from it. Empty, or without the animation asked for, the plain
## figure is drawn.
@export_dir var skin: String = ""

@export_group("Fighting")
## The usual swing.
@export var attack: Move
## An occasional second move, used one swing in `special_one_in` (0 never): the shield bash.
## A red mark shows over its wind-up when its hit breaks a guard.
@export var special: Move
@export var special_one_in: int = 0
## How close it walks before it stops and swings. A thrower's is long.
@export var reach: float = 170.0
## A thrower backs off when the target is nearer than this. 0 never backs off.
@export var keep_away: float = 0.0
## How fast it backs off, in pixels a tick. 0: at its walk speed.
@export var back_off_speed: float = 0.0
## The most ground it gives before it holds it, in pixels (issue #97). 0: no limit, it backs
## off for as long as the target comes on.
@export var back_off_step: float = 0.0
## Ticks it holds its ground once the step is given, before it may give another. As many
## ticks without backing off give it a whole step again. 0: it never holds, so the step is
## no limit.
@export var back_off_rest: int = 0
## A shield that stops hits from the front, drained by their damage until it breaks. 0 none.
@export var shield: int = 0
## The kind a body of this kind becomes when its shield breaks (issue #167): its moves, speed,
## reach and art from then on. The body keeps its health and its place. Null: it stays this kind.
@export var broken: CrowdKind


## Its health against more players (issue #249): `factor` times what is written, rounded to the
## nearest whole, a half rounding up. A factor of 1 is what is written.
func health_for(factor: float) -> int:
	if is_equal_approx(factor, 1.0):
		return max_health
	return int(floor(max_health * factor + 0.5))
