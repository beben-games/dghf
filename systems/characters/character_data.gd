class_name CharacterData
extends Resource
## Someone with a name and a face (issues #175 and #176): a fighter the character select
## shows, or whoever speaks in a dialogue. One file each in data/characters/.

@export var id: StringName = &""
## The name shown under the select's grid and over this character's lines.
@export var display_name: String = ""
## Head and shoulders, 256 by 256. A fighter's faces right, anyone else's left: a player's
## portrait is drawn at the left of a dialogue's box and an NPC's at the right, unmirrored.
@export var portrait: Texture2D
## Can be picked on the character select.
@export var playable: bool = false
## The folder of the skin a player wears as this character ("" for one nobody plays).
@export_dir var skin: String = ""
## For one of a level's enemies who speaks: the kind of enemy who stands there as them.
@export var stands_as: CrowdKind

@export_group("Fighter")
## What a player fights with as this character (issue #237): its moves, in the order the
## fighter tries them (a move with a motion before the plain button), and its numbers. The
## defaults are Jeanne's.
@export var moves: Array[Move] = []
@export var max_health: int = 100
@export var max_mana: int = 100
## One point of mana every this many ticks, by itself; 0 for none (issue #238).
@export var mana_regen_every: int = 0
## Starts a level with a full mana bar, where a bar that hits fill starts empty.
@export var starts_full: bool = false
@export var max_guard: int = 100
## Its guard draws the crowd in (issue #72).
@export var taunts: bool = false
@export var walk_speed: float = 7.0
@export var run_speed: float = 12.0
@export var jump_speed: float = 30.0
@export var lane_change_ticks: int = 10
@export var dodge_ticks: int = 16
@export var dodge_invincible_to: int = 11
@export var dodge_speed: float = 18.0
## What its dash does to each enemy it goes through (issue #239): with one, the dash passes
## through the crowd. None, as for Jeanne, and the crowd holds the dash as it holds a walk.
@export var dash_hit: HitBox
## The plain figure's colour, for a character with no skin. Left clear, the figure is drawn
## in its player's colour.
@export var figure_color: Color = Color(0.0, 0.0, 0.0, 0.0)


## Gives `fighter` this character's moves and numbers. Its health and bars are not refilled:
## `Fighter.setup` does that.
func apply(fighter: Fighter) -> void:
	fighter.moves = moves
	fighter.max_health = max_health
	fighter.max_mana = max_mana
	fighter.mana_regen_every = mana_regen_every
	fighter.max_guard = max_guard
	fighter.taunts = taunts
	fighter.walk_speed = walk_speed
	fighter.run_speed = run_speed
	fighter.jump_speed = jump_speed
	fighter.lane_change_ticks = lane_change_ticks
	fighter.dodge_ticks = dodge_ticks
	fighter.dodge_invincible_to = dodge_invincible_to
	fighter.dodge_speed = dodge_speed
	fighter.dash_hit = dash_hit


func has_move(id: StringName) -> bool:
	for move in moves:
		if move.id == id:
			return true
	return false
