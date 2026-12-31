class_name Level
extends Resource
## A level as data (issue #62): a stage of some width with arenas along it,
## each a list of waves. The melee is the first one, data/levels/melee.tres.

@export var title: String = ""
@export var stage_width: float = 5760.0
@export var arenas: Array[ArenaData] = []
## Said when the level is entered from the character select, before its first tick, and at
## its clear, before the results (issue #176). Neither is part of the fight.
@export var intro: Dialogue
@export var outro: Dialogue
## Enemies who stand in the level from its first tick, where the intro finds them: who each
## is (the kind is the character's `stands_as`), and the x and lane of each.
@export var greeters: Array[CharacterData] = []
@export var greeters_at: Array[Vector2] = []
