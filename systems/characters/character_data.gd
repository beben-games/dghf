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
