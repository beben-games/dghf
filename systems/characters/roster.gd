class_name Roster
extends RefCounted
## The characters a player can be (issue #237), in the order of the select's cells. Who the
## game's three characters are is open (issues #33 and #98): beside Jeanne, what is listed
## here are prototypes to play, under working labels.

const JEANNE: CharacterData = preload("res://data/characters/jeanne.tres")
## A prototype (issue #238): slow, fragile, spells that hit hard and wide, a heal. "Caster" is
## a working label for its files and its cell, not a name.
const CASTER: CharacterData = preload("res://data/characters/caster.tres")
## The fast one's prototype (issue #239). "Striker" is a working label.
const STRIKER: CharacterData = preload("res://data/characters/striker.tres")
const ALL: Array[CharacterData] = [JEANNE, CASTER, STRIKER]


## The character with that id, or Jeanne for one nobody knows (a replay from another build).
static func by_id(id: StringName) -> CharacterData:
	for character in ALL:
		if character.id == id:
			return character
	return JEANNE


## The first character, in the roster's order, that nobody in `taken` plays: who a player
## that joins in the middle of a fight is. Jeanne when every one is taken.
static func first_free(taken: Array[CharacterData]) -> CharacterData:
	for character in ALL:
		if character.playable and not taken.has(character):
			return character
	return JEANNE
